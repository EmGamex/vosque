@tool
class_name Nota
extends Area2D

## Entidad coleccionable Nota con baliza luminosa y recolección arcade fluida.

signal revelada(posicion_global: Vector2)
signal recolectada(posicion_global: Vector2)

enum Estado {
	OCULTA,
	REVELADA,
	RECOLECTADA,
}

const ENERGIA_BASE: float = 0.8
const AMPLITUD_PULSO: float = 0.15
const FRECUENCIA_HZ: float = 1.5
const FRECUENCIA_ANGULAR: float = TAU * FRECUENCIA_HZ # ~9.42478 rad/s
const AMPLITUD_FLOTACION: float = 4.0
const VELOCIDAD_FLOTACION: float = 2.5
const DURACION_FADE_REVELACION: float = 0.25
const PITCH_MIN_RECOLECCION: float = 0.96
const PITCH_MAX_RECOLECCION: float = 1.04
const DURACION_MIN_PARTICULAS: float = 0.4

@export var sfx_recoleccion: AudioStream = preload("res://sonido/sfx/gameplay/recolectar-nota.wav")

var _estado: Estado = Estado.OCULTA
var _tiempo: float = 0.0
var _tween_revelacion: Tween = null

@onready var _visual_papel: Sprite2D = get_node_or_null("VisualPapel") as Sprite2D
@onready var _collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var _luz_baliza: PointLight2D = get_node_or_null("LuzBaliza") as PointLight2D
@onready var _particulas_recogida: CPUParticles2D = get_node_or_null("ParticulasRecogida") as CPUParticles2D
@onready var _sfx_revelacion: AudioStreamPlayer2D = get_node_or_null("SfxRevelacion") as AudioStreamPlayer2D
@onready var _sfx_recoleccion: AudioStreamPlayer2D = get_node_or_null("SfxRecoleccion") as AudioStreamPlayer2D


func esta_revelada() -> bool:
	return _estado != Estado.OCULTA


func esta_recolectada() -> bool:
	return _estado == Estado.RECOLECTADA


func _ready() -> void:
	set_process(false)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	if _es_escena_editada():
		_aplicar_pose_editor()
		return

	_aplicar_estado_oculto_inicial()
	if _particulas_recogida != null:
		# Calentar el buffer de partículas para evitar microtirones al emitir
		_particulas_recogida.emitting = false
		_particulas_recogida.restart()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _estado != Estado.REVELADA:
		return
	_tiempo += delta
	if _visual_papel != null:
		_visual_papel.position.y = sin(_tiempo * VELOCIDAD_FLOTACION) * AMPLITUD_FLOTACION
	if _luz_baliza != null:
		_luz_baliza.energy = ENERGIA_BASE + sin(_tiempo * FRECUENCIA_ANGULAR) * AMPLITUD_PULSO


func revelar() -> void:
	if _estado != Estado.OCULTA:
		return
	_estado = Estado.REVELADA

	_establecer_visibilidad(true)
	_iniciar_fade_revelacion()

	if _luz_baliza != null:
		_luz_baliza.energy = ENERGIA_BASE

	if _sfx_revelacion != null and _sfx_revelacion.stream != null and is_inside_tree():
		_sfx_revelacion.play()

	set_process(true)

	revelada.emit(global_position)
	_verificar_solapamiento_jugador()


func recolectar() -> void:
	if _estado != Estado.REVELADA:
		return
	_estado = Estado.RECOLECTADA
	set_process(false)
	_detener_tween_revelacion()

	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", true)
	else:
		set_deferred("monitoring", false)

	# Apagar visuales y luz puntual antes de emitir la señal para respetar el presupuesto WebGL
	_establecer_visibilidad(false)
	recolectada.emit(global_position)

	var tiempo_espera: float = maxf(_reproducir_sfx_recoleccion(), _activar_particulas_recogida())
	_programar_liberacion(tiempo_espera)


func _es_escena_editada() -> bool:
	return Engine.is_editor_hint() and is_inside_tree() and get_tree() != null and get_tree().edited_scene_root == self


func _aplicar_pose_editor() -> void:
	if _visual_papel != null:
		_visual_papel.position.y = 0.0
	if _luz_baliza != null:
		_luz_baliza.energy = ENERGIA_BASE


func _aplicar_estado_oculto_inicial() -> void:
	_estado = Estado.OCULTA
	_establecer_visibilidad(false)
	if _visual_papel != null:
		_visual_papel.modulate.a = 0.0


func _establecer_visibilidad(activo: bool) -> void:
	if _visual_papel != null:
		_visual_papel.visible = activo
	if _luz_baliza != null:
		_luz_baliza.visible = activo


func _detener_tween_revelacion() -> void:
	if _tween_revelacion != null and _tween_revelacion.is_valid():
		_tween_revelacion.kill()
	_tween_revelacion = null


func _iniciar_fade_revelacion() -> void:
	if _visual_papel == null:
		return
	if not is_inside_tree():
		_visual_papel.modulate.a = 1.0
		return

	_visual_papel.modulate.a = 0.0
	_detener_tween_revelacion()
	_tween_revelacion = create_tween()
	_tween_revelacion.tween_property(_visual_papel, "modulate:a", 1.0, DURACION_FADE_REVELACION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _reproducir_sfx_recoleccion() -> float:
	if _sfx_recoleccion == null:
		return 0.0
	if sfx_recoleccion != null:
		_sfx_recoleccion.stream = sfx_recoleccion
	if _sfx_recoleccion.stream == null or not is_inside_tree():
		return 0.0

	_sfx_recoleccion.pitch_scale = randf_range(PITCH_MIN_RECOLECCION, PITCH_MAX_RECOLECCION)
	_sfx_recoleccion.play()
	return _sfx_recoleccion.stream.get_length() / maxf(_sfx_recoleccion.pitch_scale, 0.01)


func _activar_particulas_recogida() -> float:
	if _particulas_recogida == null:
		return 0.0
	_particulas_recogida.emitting = true
	return maxf(_particulas_recogida.lifetime, DURACION_MIN_PARTICULAS)


func _programar_liberacion(tiempo_espera: float) -> void:
	if tiempo_espera > 0.0 and is_inside_tree():
		var arbol := get_tree()
		if arbol != null:
			arbol.create_timer(tiempo_espera, false).timeout.connect(queue_free)
			return
	queue_free()


func _verificar_solapamiento_jugador() -> void:
	if not is_inside_tree():
		return
	for body in get_overlapping_bodies():
		if body is Node2D and _es_jugador(body as Node2D):
			recolectar()
			return


func _on_body_entered(body: Node2D) -> void:
	if _estado != Estado.REVELADA:
		return
	if _es_jugador(body):
		recolectar()


func _es_jugador(body: Node2D) -> bool:
	return body != null and (
		body is Personaje
		or body.is_in_group("jugador")
		or body.name.to_lower() == "personaje"
	)
