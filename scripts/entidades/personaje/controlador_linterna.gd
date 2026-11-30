@tool
class_name ControladorLinterna
extends Node2D

## Controlador de linterna frontal desacoplada 360°, halo corporal aditivo y perturbación electromagnética (flicker).

signal monstruo_enfocado(distancia: float, en_rango_critico: bool)
signal flicker_actualizado(energia: float)
signal nota_revelada(nota: Node2D, distancia: float)

const CONFIG_DEFECTO_PATH := "res://recursos/iluminacion/config_iluminacion_defecto.tres"
const TEXTURA_CANONICA_PATH := "res://recursos/iluminacion/textura_luz_cono.png"
const TEXTURA_CONO_SIZE: float = 512.0
const TEXTURA_CONO_OFFSET_X: float = 256.0
const RADIO_TEXTURA_HALO: float = 128.0
const APERTURA_CANONICA: float = 60.0
const SUAVIZADO_CANONICO: float = 0.25
const DISTANCIA_RATON_MIN_SQ: float = 1.0
const VELOCIDAD_GIRO_MIN_SQ: float = 25.0

static var _config_fallback := ConfiguracionIluminacion.new()

@export var config: ConfiguracionIluminacion:
	set(val):
		if config != null and config.changed.is_connected(_aplicar_configuracion):
			config.changed.disconnect(_aplicar_configuracion)
		config = val
		if config != null:
			config.changed.connect(_aplicar_configuracion)
		_aplicar_configuracion()

@export var objetivo_monstruo: Node2D
@export var objetivo_nota: Node2D

@onready var linterna: PointLight2D = get_node_or_null("LinternaFrontal") as PointLight2D
@onready var halo: PointLight2D = get_node_or_null("HaloCorporal") as PointLight2D

var _padre_body: CharacterBody2D = null
var _tiempo_desde_raton: float = 999.0
var _modo_raton_activo: bool = false
var _flicker_t: float = 0.0
var _flicker_activo: bool = false

var _cos_semi_apertura: float = cos(deg_to_rad(APERTURA_CANONICA * 0.5))
var _apertura_cos_cache: float = APERTURA_CANONICA

var _textura_cache: Texture2D = null
var _apertura_cache: float = APERTURA_CANONICA
var _suavizado_cache: float = SUAVIZADO_CANONICO


func _ready() -> void:
	_padre_body = get_parent() as CharacterBody2D

	if config == null:
		if ResourceLoader.exists(CONFIG_DEFECTO_PATH):
			config = load(CONFIG_DEFECTO_PATH) as ConfiguracionIluminacion
		else:
			config = ConfiguracionIluminacion.new()

	_aplicar_configuracion()
	_resolver_objetivo_monstruo()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return

	if event is InputEventMouseMotion:
		var umbral: float = _cfg().umbral_movimiento_raton
		if event.relative.length_squared() >= umbral * umbral:
			_tiempo_desde_raton = 0.0
			_modo_raton_activo = true


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	_tiempo_desde_raton += delta
	if _tiempo_desde_raton > _cfg().tiempo_inactividad_raton:
		_modo_raton_activo = false

	_actualizar_orientacion(delta)
	_procesar_deteccion_y_flicker(delta)
	procesar_revelacion_notas()


func _cfg() -> ConfiguracionIluminacion:
	return config if config != null else _config_fallback


func _actualizar_cos_semi_apertura(apertura_grados: float) -> void:
	if not is_equal_approx(_apertura_cos_cache, apertura_grados):
		_apertura_cos_cache = apertura_grados
		_cos_semi_apertura = cos(deg_to_rad(apertura_grados * 0.5))


func _actualizar_orientacion(delta: float) -> void:
	if _modo_raton_activo:
		var dir_raton: Vector2 = get_global_mouse_position() - global_position
		if dir_raton.length_squared() > DISTANCIA_RATON_MIN_SQ:
			global_rotation = dir_raton.angle()
		return

	if _padre_body != null and _padre_body.velocity.length_squared() > VELOCIDAD_GIRO_MIN_SQ:
		var angulo_obj: float = _padre_body.velocity.angle()
		global_rotation = rotate_toward(global_rotation, angulo_obj, _cfg().velocidad_giro_teclado * delta)


## Evalúa analíticamente si un punto global o nodo está dentro del cono de luz.
func evaluar_posicion_en_haz(pos_objetivo: Vector2) -> Dictionary:
	var cfg := _cfg()
	_actualizar_cos_semi_apertura(cfg.apertura_grados)

	var en_arbol: bool = is_inside_tree()
	var pos_linterna: Vector2 = global_position if en_arbol else position
	var rot_linterna: float = global_rotation if en_arbol else rotation

	var delta_pos: Vector2 = pos_objetivo - pos_linterna
	var dist_sq: float = delta_pos.length_squared()
	if dist_sq > cfg.alcance_px * cfg.alcance_px:
		return {"en_haz": false, "distancia": sqrt(dist_sq), "en_rango_critico": false}

	var d: float = sqrt(dist_sq)
	var u_frente: Vector2 = Vector2.RIGHT.rotated(rot_linterna)
	var u_hacia: Vector2 = delta_pos / d if d > 0.001 else u_frente

	if u_frente.dot(u_hacia) >= _cos_semi_apertura:
		return {"en_haz": true, "distancia": d, "en_rango_critico": d < cfg.distancia_estres_px}

	return {"en_haz": false, "distancia": d, "en_rango_critico": false}


func _procesar_deteccion_y_flicker(delta: float) -> void:
	if linterna == null:
		linterna = get_node_or_null("LinternaFrontal") as PointLight2D
	if linterna == null:
		return

	_resolver_objetivo_monstruo()

	var cfg := _cfg()
	var enfocando_monstruo: bool = false

	if objetivo_monstruo != null and is_instance_valid(objetivo_monstruo) and objetivo_monstruo.visible:
		var pos_monstruo: Vector2 = objetivo_monstruo.global_position if objetivo_monstruo.is_inside_tree() else objetivo_monstruo.position
		var resultado := evaluar_posicion_en_haz(pos_monstruo)
		if resultado["en_haz"]:
			enfocando_monstruo = true
			monstruo_enfocado.emit(resultado["distancia"], resultado["en_rango_critico"])
			if resultado["en_rango_critico"]:
				_notificar_estres_camara(delta)

	if enfocando_monstruo or cfg.flicker_forzado_debug:
		_flicker_activo = true
		_flicker_t += delta * cfg.frecuencia_flicker
		# Ruido estocástico pseudo-armónico entre -1.0 y 1.0
		var ruido: float = (
			sin(_flicker_t * 1.7) * 0.5
			+ cos(_flicker_t * 2.3) * 0.3
			+ sin(_flicker_t * 5.1) * 0.2
		)
		var energia_flicker: float = cfg.energia_base * (1.0 + ruido * cfg.intensidad_flicker)
		linterna.energy = energia_flicker
		flicker_actualizado.emit(energia_flicker)
	elif _flicker_activo or not is_equal_approx(linterna.energy, cfg.energia_base):
		_flicker_activo = false
		linterna.energy = cfg.energia_base
		flicker_actualizado.emit(cfg.energia_base)


func _notificar_estres_camara(delta: float) -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var cam := viewport.get_camera_2d()
	if cam != null and cam.has_method("agregar_trauma"):
		cam.call("agregar_trauma", _cfg().tasa_estres_camara * delta)


## Evalúa analíticamente si alguna nota oculta se encuentra dentro del haz y la revela.
func procesar_revelacion_notas() -> void:
	if objetivo_nota != null and is_instance_valid(objetivo_nota):
		_intentar_revelar_nota(objetivo_nota)

	if not is_inside_tree():
		return

	var tree := get_tree()
	if tree == null:
		return

	for n in tree.get_nodes_in_group("notas"):
		if n is Node2D and n != objetivo_nota and is_instance_valid(n):
			_intentar_revelar_nota(n as Node2D)


func _intentar_revelar_nota(nota: Node2D) -> void:
	if nota.has_method("esta_revelada") and nota.call("esta_revelada"):
		return
	if nota.has_method("esta_recolectada") and nota.call("esta_recolectada"):
		return

	var pos_nota: Vector2 = nota.global_position if nota.is_inside_tree() else nota.position
	var resultado := evaluar_posicion_en_haz(pos_nota)
	if resultado.get("en_haz", false) and nota.has_method("revelar"):
		nota.call("revelar")
		nota_revelada.emit(nota, resultado.get("distancia", 0.0))


func _resolver_objetivo_monstruo() -> void:
	if objetivo_monstruo != null and is_instance_valid(objetivo_monstruo):
		return
	if not is_inside_tree():
		return

	var tree := get_tree()
	if tree != null:
		objetivo_monstruo = tree.get_first_node_in_group("monstruo") as Node2D


func _configurar_luz_base(luz: PointLight2D, color_luz: Color, energia: float) -> void:
	luz.color = color_luz
	luz.energy = energia
	luz.blend_mode = PointLight2D.BLEND_MODE_ADD
	luz.shadow_enabled = false
	luz.range_layer_min = 0
	luz.range_layer_max = 0


func _aplicar_configuracion() -> void:
	if config == null:
		return

	_actualizar_cos_semi_apertura(config.apertura_grados)

	if linterna != null:
		_configurar_luz_base(linterna, config.color_linterna, config.energia_base)
		linterna.offset = Vector2(TEXTURA_CONO_OFFSET_X, 0.0)
		linterna.texture_scale = config.alcance_px / TEXTURA_CONO_SIZE
		_aplicar_textura_linterna()

	if halo != null:
		_configurar_luz_base(halo, config.color_halo, config.energia_halo)
		# Radio efectivo: textura de 256x256 tiene radio 128px
		halo.texture_scale = config.radio_halo_px / RADIO_TEXTURA_HALO


func _aplicar_textura_linterna() -> void:
	var es_config_por_defecto: bool = (
		is_equal_approx(config.apertura_grados, APERTURA_CANONICA)
		and is_equal_approx(config.suavizado_borde, SUAVIZADO_CANONICO)
	)

	if es_config_por_defecto:
		var estaba_en_defecto: bool = (
			is_equal_approx(_apertura_cache, APERTURA_CANONICA)
			and is_equal_approx(_suavizado_cache, SUAVIZADO_CANONICO)
			and _textura_cache != null
		)
		if not estaba_en_defecto and ResourceLoader.exists(TEXTURA_CANONICA_PATH):
			_textura_cache = load(TEXTURA_CANONICA_PATH) as Texture2D
		elif linterna.texture == null and ResourceLoader.exists(TEXTURA_CANONICA_PATH):
			_textura_cache = load(TEXTURA_CANONICA_PATH) as Texture2D
		elif _textura_cache == null:
			_textura_cache = linterna.texture

		_apertura_cache = APERTURA_CANONICA
		_suavizado_cache = SUAVIZADO_CANONICO
		if _textura_cache != null and linterna.texture != _textura_cache:
			linterna.texture = _textura_cache
		return

	if (
		_textura_cache == null
		or not is_equal_approx(_apertura_cache, config.apertura_grados)
		or not is_equal_approx(_suavizado_cache, config.suavizado_borde)
	):
		_apertura_cache = config.apertura_grados
		_suavizado_cache = config.suavizado_borde
		_textura_cache = GeneradorLuzCono.generar_textura_cono(
			config.alcance_px,
			config.apertura_grados,
			config.suavizado_borde,
			int(TEXTURA_CONO_SIZE)
		)

	if linterna.texture != _textura_cache:
		linterna.texture = _textura_cache
