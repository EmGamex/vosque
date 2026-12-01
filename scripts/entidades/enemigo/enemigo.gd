@tool
class_name Enemigo
extends CharacterBody2D

## Enemigo perseguidor: sigue al jugador y dispara Game Over al contacto.

signal despertado(velocidad_inicial: float)
signal hibernado
signal jugador_capturado(posicion: Vector2)

# --- Constantes de Configuración y Físicas ---
const POSICION_HIBERNACION: Vector2 = Vector2(-99999.0, -99999.0)
const VELOCIDAD_MAXIMA: float = 920.0
const ACELERACION_CONSTANTE: float = 3500.0
const VELOCIDAD_DESPERTAR_DEFECTO: float = 500.0

const FACTOR_RALENTIZACION_NIEBLA: float = 0.5
const DURACION_RALENTIZACION_OSCURIDAD_DEFECTO: float = 0.4
const MASCARA_COLISION_ENTORNO: int = 1

const FLOTACION_AMPLITUD_DEFECTO: float = 8.0
const FLOTACION_DURACION_DEFECTO: float = 1.1
const FLOTACION_DURACION_MINIMA: float = 0.1
const FLOTACION_FACTOR_ARRANQUE: float = 0.5
const FLOTACION_DURACION_ARRANQUE_MINIMA: float = 0.05

# Radios de referencia para depuración visual y áreas físicas
const RADIO_COLISION_CUERPO: float = 42.0
const RADIO_AREA_CAPTURA: float = 56.0

const VELOCIDADES_MONSTRUO: Array[float] = [
	0.0,   # Nota 0 (Hibernación / Tutorial)
	500.0, # Nota 1 (Materialización y Despertar)
	580.0, # Nota 2
	620.0, # Nota 3
	680.0, # Nota 4
	730.0, # Nota 5
	770.0, # Nota 6
	800.0, # Nota 7 (Punto de inflexión: iguala caminata normal)
	840.0, # Nota 8
	880.0, # Nota 9
	920.0  # Nota 10+ (Tope máximo estricto)
]

# --- Propiedades Exportadas ---
@export var objetivo: Node2D
@export var hibernar_al_iniciar: bool = true

@export_group("Físicas de Persecución")
@export_range(50.0, 3000.0, 10.0, "suffix:px/s") var speed: float = VELOCIDAD_DESPERTAR_DEFECTO
@export_range(0.0, 10000.0, 50.0, "suffix:px/s²") var acceleration: float = ACELERACION_CONSTANTE

@export_group("Animación de Flotación")
@export var flotacion_activa: bool = true:
	set(value):
		if flotacion_activa == value:
			return
		flotacion_activa = value
		_actualizar_animacion_flotacion()
@export_range(0.0, 64.0, 0.5, "suffix:px") var amplitud_flotacion: float = FLOTACION_AMPLITUD_DEFECTO:
	set(value):
		if is_equal_approx(amplitud_flotacion, value):
			return
		amplitud_flotacion = value
		_actualizar_animacion_flotacion()
@export_range(0.1, 5.0, 0.05, "suffix:s") var duracion_flotacion: float = FLOTACION_DURACION_DEFECTO:
	set(value):
		var valor_seguro := maxf(value, FLOTACION_DURACION_MINIMA)
		if is_equal_approx(duracion_flotacion, valor_seguro):
			return
		duracion_flotacion = valor_seguro
		_actualizar_animacion_flotacion()
@export var transicion_flotacion: Tween.TransitionType = Tween.TRANS_SINE:
	set(value):
		if transicion_flotacion == value:
			return
		transicion_flotacion = value
		_actualizar_animacion_flotacion()
@export var easing_flotacion: Tween.EaseType = Tween.EASE_IN_OUT:
	set(value):
		if easing_flotacion == value:
			return
		easing_flotacion = value
		_actualizar_animacion_flotacion()
@export var previsualizar_flotacion_editor: bool = false:
	set(value):
		if previsualizar_flotacion_editor == value:
			return
		previsualizar_flotacion_editor = value
		_actualizar_animacion_flotacion()

# --- Estado Interno ---
var hibernando: bool = false
var ia_pausada: bool = false
var modulador_velocidad_niebla: float = 1.0
var _capturado: bool = false
var tiene_linea_vision: bool = true
var punto_impacto_local: Vector2 = Vector2.ZERO
var _tiempo_niebla_restante: float = 0.0
var _objetivo_en_area: Node2D = null
var _tween_flotacion: Tween = null
var _posicion_base_boceto_y: float = 0.0

var debug_dibujar_rayo: bool:
	get:
		return _depurador_visual.dibujar_activo if _depurador_visual != null else false
	set(val):
		if _depurador_visual != null:
			_depurador_visual.dibujar_activo = val

# --- Referencias de Nodos ---
@onready var _boceto_visual: Node2D = get_node_or_null("BocetoVisual") as Node2D
@onready var _area_captura: Area2D = get_node_or_null("AreaCaptura") as Area2D
@onready var _raycast_vision: RayCast2D = get_node_or_null("RayCastVision") as RayCast2D
@onready var _depurador_visual: DepuradorVisualEnemigo = get_node_or_null("DepuradorVisualEnemigo") as DepuradorVisualEnemigo


# --- Ciclo de Vida ---
func _ready() -> void:
	add_to_group("monstruo")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	if _boceto_visual != null:
		_posicion_base_boceto_y = _boceto_visual.position.y

	_resolver_objetivo()
	_conectar_area_captura()
	_configurar_raycast_vision()

	if (not Engine.is_editor_hint() or is_in_group("modo_test")) and hibernar_al_iniciar:
		hibernar()
	else:
		_actualizar_animacion_flotacion()


func _exit_tree() -> void:
	_detener_animacion_flotacion()


func _validate_property(property: Dictionary) -> void:
	if property.get("name", "") == "previsualizar_flotacion_editor":
		property["usage"] = int(property.get("usage", PROPERTY_USAGE_DEFAULT)) & ~PROPERTY_USAGE_STORAGE


func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE and Engine.is_editor_hint():
		_detener_animacion_flotacion()


func _physics_process(delta: float) -> void:
	_actualizar_temporizador_niebla(delta)

	if ia_pausada:
		velocity = Vector2.ZERO
		return
	if hibernando or _capturado or objetivo == null or not is_instance_valid(objetivo):
		return

	_actualizar_linea_vision()

	var velocidad_deseada: float = obtener_velocidad_efectiva()
	var direccion: Vector2 = global_position.direction_to(objetivo.global_position)
	velocity = velocity.move_toward(direccion * velocidad_deseada, acceleration * delta)

	move_and_slide()

	if _objetivo_en_area != null:
		if is_instance_valid(_objetivo_en_area):
			_intentar_capturar(_objetivo_en_area)
		else:
			_objetivo_en_area = null


func _resolver_objetivo() -> void:
	if objetivo != null:
		return
	if is_inside_tree():
		objetivo = get_tree().get_first_node_in_group("jugador") as Node2D
	if objetivo == null and get_parent() != null:
		objetivo = get_parent().get_node_or_null("personaje") as Node2D


func _conectar_area_captura() -> void:
	if _area_captura == null:
		return
	if not _area_captura.body_entered.is_connected(_on_body_entered):
		_area_captura.body_entered.connect(_on_body_entered)
	if not _area_captura.body_exited.is_connected(_on_body_exited):
		_area_captura.body_exited.connect(_on_body_exited)


func _configurar_raycast_vision() -> void:
	if _raycast_vision == null:
		_raycast_vision = RayCast2D.new()
		_raycast_vision.name = "RayCastVision"
		_raycast_vision.collision_mask = MASCARA_COLISION_ENTORNO
		_raycast_vision.collide_with_areas = false
		_raycast_vision.collide_with_bodies = true
		add_child(_raycast_vision)

	# Se actualiza bajo demanda con force_raycast_update(); desactivar el paso automático evita doble raycast.
	_raycast_vision.enabled = false
	_raycast_vision.add_exception(self)
	if objetivo != null:
		_raycast_vision.add_exception(objetivo)


# --- API Pública ---
func hibernar() -> void:
	hibernando = true
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	global_position = POSICION_HIBERNACION
	velocity = Vector2.ZERO
	speed = VELOCIDADES_MONSTRUO[0]
	acceleration = ACELERACION_CONSTANTE
	_tiempo_niebla_restante = 0.0
	modulador_velocidad_niebla = 1.0
	_objetivo_en_area = null
	_detener_animacion_flotacion()
	hibernado.emit()


func despertar(velocidad_inicial: float = VELOCIDAD_DESPERTAR_DEFECTO) -> void:
	hibernando = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	speed = velocidad_inicial
	acceleration = ACELERACION_CONSTANTE
	velocity = Vector2.ZERO
	_actualizar_animacion_flotacion()
	despertado.emit(velocidad_inicial)


func actualizar_dificultad(notas_recogidas: int) -> void:
	speed = obtener_velocidad_por_nota(notas_recogidas)
	acceleration = ACELERACION_CONSTANTE


static func obtener_velocidad_por_nota(notas: int) -> float:
	if notas <= 0:
		return VELOCIDADES_MONSTRUO[0]
	if notas >= VELOCIDADES_MONSTRUO.size():
		return VELOCIDADES_MONSTRUO[VELOCIDADES_MONSTRUO.size() - 1]
	return VELOCIDADES_MONSTRUO[notas]


func modular_velocidad_niebla(activa: bool) -> void:
	modulador_velocidad_niebla = FACTOR_RALENTIZACION_NIEBLA if activa else 1.0
	if not activa:
		_tiempo_niebla_restante = 0.0


func reducir_velocidad_oscuridad(duracion: float = DURACION_RALENTIZACION_OSCURIDAD_DEFECTO) -> void:
	if duracion <= 0.0:
		return
	modular_velocidad_niebla(true)
	_tiempo_niebla_restante = maxf(_tiempo_niebla_restante, duracion)


func obtener_velocidad_efectiva() -> float:
	return speed * modulador_velocidad_niebla


# --- Físicas y Percepción ---
func _actualizar_temporizador_niebla(delta: float) -> void:
	if _tiempo_niebla_restante <= 0.0:
		return
	_tiempo_niebla_restante -= delta
	if _tiempo_niebla_restante <= 0.0:
		modular_velocidad_niebla(false)


func _actualizar_linea_vision() -> void:
	if _raycast_vision == null or objetivo == null or not is_instance_valid(objetivo):
		tiene_linea_vision = false
		return

	var posicion_objetivo_local: Vector2 = to_local(objetivo.global_position)
	_raycast_vision.target_position = posicion_objetivo_local
	_raycast_vision.force_raycast_update()

	if _raycast_vision.is_colliding():
		var colisionador: Object = _raycast_vision.get_collider()
		# Si colisiona con el jugador, el camino hacia él está despejado
		if colisionador == objetivo or colisionador is Personaje:
			tiene_linea_vision = true
			punto_impacto_local = posicion_objetivo_local
		else:
			tiene_linea_vision = false
			punto_impacto_local = to_local(_raycast_vision.get_collision_point())
	else:
		tiene_linea_vision = true
		punto_impacto_local = posicion_objetivo_local


# --- Captura ---
func _es_objetivo_capturable(body: Node2D) -> bool:
	return body is Personaje or body == objetivo


func _on_body_entered(body: Node2D) -> void:
	if _es_objetivo_capturable(body):
		_objetivo_en_area = body
		_intentar_capturar(body)


func _on_body_exited(body: Node2D) -> void:
	if body == _objetivo_en_area:
		_objetivo_en_area = null


func _intentar_capturar(body: Node2D) -> void:
	if _capturado or hibernando or ia_pausada:
		return
	if not _es_objetivo_capturable(body):
		return
	if body.get("god_mode") == true:
		return

	_capturado = true
	velocity = Vector2.ZERO
	_detener_animacion_flotacion()
	var gestor_musica := get_node_or_null("/root/GestorMusica")
	if gestor_musica != null:
		gestor_musica.detener_por_jumpscare()
	jugador_capturado.emit(global_position)


# --- Animación de Flotación ---
func _debe_flotar() -> bool:
	if not flotacion_activa or amplitud_flotacion <= 0.0:
		return false
	if Engine.is_editor_hint() and not is_in_group("modo_test"):
		return previsualizar_flotacion_editor
	return not hibernando and not _capturado


func _actualizar_animacion_flotacion() -> void:
	if not is_node_ready():
		return
	if _debe_flotar():
		_iniciar_animacion_flotacion()
	else:
		_detener_animacion_flotacion()


func _iniciar_animacion_flotacion() -> void:
	if _boceto_visual == null or not is_inside_tree():
		return

	_detener_animacion_flotacion()
	var destino_superior: float = _posicion_base_boceto_y - amplitud_flotacion
	var duracion_inicial: float = maxf(duracion_flotacion * FLOTACION_FACTOR_ARRANQUE, FLOTACION_DURACION_ARRANQUE_MINIMA)

	_tween_flotacion = create_tween()
	_agregar_paso_flotacion(_tween_flotacion, destino_superior, duracion_inicial)
	_tween_flotacion.tween_callback(_iniciar_loop_flotacion)


func _iniciar_loop_flotacion() -> void:
	if _boceto_visual == null or not is_inside_tree() or not _debe_flotar():
		return

	var destino_superior: float = _posicion_base_boceto_y - amplitud_flotacion
	var destino_inferior: float = _posicion_base_boceto_y + amplitud_flotacion

	_tween_flotacion = create_tween()
	_tween_flotacion.set_loops()
	_agregar_paso_flotacion(_tween_flotacion, destino_inferior, duracion_flotacion)
	_agregar_paso_flotacion(_tween_flotacion, destino_superior, duracion_flotacion)


func _agregar_paso_flotacion(tween: Tween, destino_y: float, duracion: float) -> void:
	tween.tween_property(
		_boceto_visual,
		"position:y",
		destino_y,
		duracion
	).set_trans(transicion_flotacion).set_ease(easing_flotacion)


func _detener_animacion_flotacion() -> void:
	if _tween_flotacion != null and _tween_flotacion.is_valid():
		_tween_flotacion.kill()
	_tween_flotacion = null
	if _boceto_visual != null:
		_boceto_visual.position.y = _posicion_base_boceto_y
