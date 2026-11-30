@tool
class_name ControladorMusica
extends Node

## Singleton Autoload GestorMusica (res://escenas/gestor_musica.tscn).
## Administra la máquina de estados musicales, transiciones inmediatas con
## AudioStreamInteractive, atenuación aditiva en pausa y efecto Nightmare Decay.

enum EstadoMusical {
	SILENCIO,
	MENU_TUTORIAL,
	SUPERVIVENCIA,
	GAME_OVER
}

# --- Constantes de Configuración por Defecto y API de Godot ---
const PARAM_SWITCH_TO_CLIP: StringName = &"parameters/switch_to_clip"
const BUS_MUSICA_DEFECTO: StringName = &"musica"
const PITCH_NORMAL: float = 1.0
const VOLUMEN_BASE_DEFECTO_DB: float = -8.0
const VELOCIDAD_SUAVIZADO_DEFECTO_DB: float = 12.0
const ATENUACION_CARGA_DB: float = -80.0
const VELOCIDAD_FADE_CARGA_DB: float = 160.0

@export var config: ConfiguracionMusica = preload("res://recursos/audio/config_musica_defecto.tres"):
	set(nueva_configuracion):
		if config != null and config.changed.is_connected(_aplicar_configuracion_en_vivo):
			config.changed.disconnect(_aplicar_configuracion_en_vivo)
		config = nueva_configuracion
		if config != null and not config.changed.is_connected(_aplicar_configuracion_en_vivo):
			config.changed.connect(_aplicar_configuracion_en_vivo)
		_aplicar_configuracion_en_vivo()

@onready var reproductor: AudioStreamPlayer = $ReproductorInteractivo

var estado_actual: EstadoMusical = EstadoMusical.SILENCIO
var clip_actual: StringName = &""

var _bus_index: int = -1
var _reverb_effect_index: int = -1
var _en_pausa: bool = false
var _volumen_actual_db: float = VOLUMEN_BASE_DEFECTO_DB
var _offset_usuario_db: float = 0.0
var _suspendido_por_carga: bool = false
var _en_fade_carga: bool = false
var _recuperando_fade_carga: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_actualizar_referencias_bus()

	if config != null and not config.changed.is_connected(_aplicar_configuracion_en_vivo):
		config.changed.connect(_aplicar_configuracion_en_vivo)

	_sincronizar_volumen_inmediato()

	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio != null:
		_asegurar_reproductor()
		reproductor_audio.pitch_scale = PITCH_NORMAL


func _process(delta: float) -> void:
	var objetivo := _calcular_volumen_objetivo()
	if is_equal_approx(_volumen_actual_db, objetivo):
		_recuperando_fade_carga = false
		set_process(false)
		return

	var velocidad_suavizado: float = VELOCIDAD_FADE_CARGA_DB if (_en_fade_carga or _recuperando_fade_carga) else (config.velocidad_suavizado_db if config != null else VELOCIDAD_SUAVIZADO_DEFECTO_DB)
	_volumen_actual_db = move_toward(_volumen_actual_db, objetivo, velocidad_suavizado * delta)
	_aplicar_volumen_bus(_volumen_actual_db)
	if is_equal_approx(_volumen_actual_db, objetivo):
		_recuperando_fade_carga = false
		set_process(false)


func reproducir_menu_o_tutorial() -> void:
	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio == null or config == null:
		return

	_aplicar_efectos_normales(reproductor_audio)

	# Continuidad no destructiva si ya está sonando el clip de menú/tutorial
	if reproductor_audio.playing and not reproductor_audio.stream_paused and (estado_actual == EstadoMusical.MENU_TUTORIAL or clip_actual == config.clip_menu_tutorial):
		estado_actual = EstadoMusical.MENU_TUTORIAL
		return

	_activar_clip(config.clip_menu_tutorial, EstadoMusical.MENU_TUTORIAL)


func transicionar_a_supervivencia() -> void:
	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio == null or config == null:
		return

	_aplicar_efectos_normales(reproductor_audio)

	if estado_actual == EstadoMusical.SUPERVIVENCIA and reproductor_audio.playing and not reproductor_audio.stream_paused:
		return

	_activar_clip(config.clip_supervivencia, EstadoMusical.SUPERVIVENCIA)


func establecer_pausa(en_pausa: bool) -> void:
	if _en_pausa == en_pausa:
		return
	_en_pausa = en_pausa
	set_process(true)


func establecer_volumen_base(vol_db: float, inmediato: bool = false) -> void:
	if config != null:
		config.volumen_base_db = vol_db
	if (inmediato or not _en_pausa) and not _en_fade_carga:
		_sincronizar_volumen_inmediato()


func establecer_offset_usuario_db(offset_db: float, inmediato: bool = false) -> void:
	_offset_usuario_db = offset_db
	if (inmediato or not _en_pausa) and not _en_fade_carga:
		_sincronizar_volumen_inmediato()


func get_offset_usuario_db() -> float:
	return _offset_usuario_db


func restaurar_volumen_predeterminado(inmediato: bool = true) -> void:
	establecer_offset_usuario_db(0.0, inmediato)


func detener_por_jumpscare() -> void:
	_limpiar_estado_carga()
	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio != null and not reproductor_audio.stream_paused:
		if reproductor_audio.playing:
			reproductor_audio.stream_paused = true
		else:
			reproductor_audio.stop()

	estado_actual = EstadoMusical.SILENCIO
	clip_actual = &""


func activar_modo_game_over() -> void:
	var estaba_en_fade_carga: bool = _en_fade_carga
	_limpiar_estado_carga()
	if estaba_en_fade_carga:
		_sincronizar_volumen_inmediato()
	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio == null or config == null:
		return

	estado_actual = EstadoMusical.GAME_OVER
	_asegurar_reproductor()
	reproductor_audio.pitch_scale = config.pitch_game_over
	_set_reverb_enabled(true)

	if reproductor_audio.stream_paused:
		# Si venía pausado del jumpscare, despausar en seco para continuar
		# exactamente en el compás y segundo donde quedó, sin reiniciar el clip.
		reproductor_audio.stream_paused = false
	elif not reproductor_audio.playing:
		# Fallback: si no estaba reproduciendo, iniciar supervivencia
		_activar_clip(config.clip_supervivencia, EstadoMusical.GAME_OVER)


## Inicia o finaliza el fade out/in de carga para transiciones iniciales en Web.
func establecer_fade_carga(activo: bool) -> void:
	if activo:
		_en_fade_carga = true
		_recuperando_fade_carga = false
	else:
		if _en_fade_carga:
			_recuperando_fade_carga = true
		_en_fade_carga = false
		establecer_suspension_carga(false)
	set_process(true)


## Suspende o reanuda temporalmente el stream sin alterar estado_actual ni clip_actual
## para evitar cortes de WebAudio durante la compilación inicial de shaders en WebGL.
func establecer_suspension_carga(suspendido: bool) -> void:
	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio == null:
		_suspendido_por_carga = false
		return

	if suspendido:
		if reproductor_audio.playing and not reproductor_audio.stream_paused:
			reproductor_audio.stream_paused = true
			_suspendido_por_carga = true
	else:
		if _suspendido_por_carga:
			_suspendido_por_carga = false
			if estado_actual != EstadoMusical.SILENCIO:
				reproductor_audio.stream_paused = false


func restaurar_parametros_normales() -> void:
	_en_pausa = false
	_limpiar_estado_carga()
	_sincronizar_volumen_inmediato()
	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio != null:
		reproductor_audio.stream_paused = false
	reproducir_menu_o_tutorial()


# --- Getters y Telemetría ---

func get_estado_actual() -> EstadoMusical:
	return estado_actual


func get_volumen_actual_db() -> float:
	return _volumen_actual_db


func is_en_pausa() -> bool:
	return _en_pausa


func get_clip_activo() -> StringName:
	return clip_actual


# --- Métodos Privados y Auxiliares ---

func _calcular_volumen_objetivo() -> float:
	if _en_fade_carga:
		return ATENUACION_CARGA_DB
	var base_db: float = config.volumen_base_db if config != null else VOLUMEN_BASE_DEFECTO_DB
	var objetivo: float = base_db + _offset_usuario_db
	if _en_pausa and config != null:
		objetivo += config.atenuacion_pausa_db
	return objetivo


func _limpiar_estado_carga() -> void:
	_en_fade_carga = false
	_recuperando_fade_carga = false
	_suspendido_por_carga = false


func _sincronizar_volumen_inmediato() -> void:
	_recuperando_fade_carga = false
	_volumen_actual_db = _calcular_volumen_objetivo()
	_aplicar_volumen_bus(_volumen_actual_db)
	set_process(false)


func _aplicar_volumen_bus(vol_db: float) -> void:
	var bus_idx := _obtener_bus_index()
	if bus_idx != -1:
		AudioServer.set_bus_volume_db(bus_idx, vol_db)


func _obtener_bus_index() -> int:
	if _bus_index == -1:
		_actualizar_referencias_bus()
	return _bus_index


func _actualizar_referencias_bus() -> void:
	var nombre_bus := config.nombre_bus if config != null else BUS_MUSICA_DEFECTO
	_bus_index = AudioServer.get_bus_index(nombre_bus)
	_reverb_effect_index = -1
	if _bus_index == -1:
		return
	for indice_efecto in AudioServer.get_bus_effect_count(_bus_index):
		if AudioServer.get_bus_effect(_bus_index, indice_efecto) is AudioEffectReverb:
			_reverb_effect_index = indice_efecto
			break


func _set_reverb_enabled(habilitado: bool) -> void:
	var bus_idx := _obtener_bus_index()
	if bus_idx == -1 or _reverb_effect_index == -1:
		return
	AudioServer.set_bus_effect_enabled(bus_idx, _reverb_effect_index, habilitado)


func _aplicar_efectos_normales(reproductor_audio: AudioStreamPlayer) -> void:
	if reproductor_audio.pitch_scale != PITCH_NORMAL:
		reproductor_audio.pitch_scale = PITCH_NORMAL
	_set_reverb_enabled(false)


func _activar_clip(nombre_clip: StringName, nuevo_estado: EstadoMusical) -> void:
	var reproductor_audio := _obtener_reproductor()
	if reproductor_audio == null:
		return
	_asegurar_reproductor(reproductor_audio)
	reproductor_audio.stream_paused = false
	_conmutar_clip(nombre_clip, reproductor_audio)
	estado_actual = nuevo_estado
	clip_actual = nombre_clip


func _obtener_reproductor() -> AudioStreamPlayer:
	if reproductor == null:
		reproductor = get_node_or_null("ReproductorInteractivo") as AudioStreamPlayer
	return reproductor


func _asegurar_reproductor(reproductor_audio: AudioStreamPlayer = null) -> void:
	if reproductor_audio == null:
		reproductor_audio = _obtener_reproductor()
	if reproductor_audio == null or config == null:
		return

	if config.stream_interactivo != null and reproductor_audio.stream != config.stream_interactivo:
		reproductor_audio.stream = config.stream_interactivo
	if not config.nombre_bus.is_empty() and reproductor_audio.bus != config.nombre_bus:
		reproductor_audio.bus = config.nombre_bus


func _conmutar_clip(nombre_clip: StringName, reproductor_audio: AudioStreamPlayer = null) -> void:
	if reproductor_audio == null:
		reproductor_audio = _obtener_reproductor()
	if reproductor_audio == null:
		return
	if not reproductor_audio.playing:
		reproductor_audio.play()
	if clip_actual != nombre_clip:
		reproductor_audio.set(PARAM_SWITCH_TO_CLIP, nombre_clip)


func _aplicar_configuracion_en_vivo() -> void:
	if not is_node_ready():
		return
	_actualizar_referencias_bus()
	var reproductor_audio := _obtener_reproductor()
	_asegurar_reproductor(reproductor_audio)
	if reproductor_audio != null and estado_actual == EstadoMusical.GAME_OVER and config != null:
		reproductor_audio.pitch_scale = config.pitch_game_over
	set_process(true)
