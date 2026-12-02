@tool
class_name GestorIluminacionAmbiental
extends RefCounted

## Administrador del nodo CanvasModulate y transiciones de luz según la recolección de notas.

const RUTA_CONFIG_DEFECTO: String = "res://recursos/iluminacion/config_iluminacion_defecto.tres"

var _tween_iluminacion: Tween = null


func inicializar_iluminacion(
	modulador: CanvasModulate,
	config: ConfiguracionIluminacion
) -> ConfiguracionIluminacion:
	var cfg_efectiva: ConfiguracionIluminacion = config
	if cfg_efectiva == null:
		if ResourceLoader.exists(RUTA_CONFIG_DEFECTO):
			cfg_efectiva = load(RUTA_CONFIG_DEFECTO) as ConfiguracionIluminacion
		else:
			cfg_efectiva = ConfiguracionIluminacion.new()

	if modulador != null and cfg_efectiva != null:
		modulador.color = cfg_efectiva.calcular_color_ambiente(0)

	return cfg_efectiva


func actualizar_iluminacion_ambiental(
	nodo_contexto: Node2D,
	modulador: CanvasModulate,
	config: ConfiguracionIluminacion,
	notas_recolectadas: int,
	duracion_transicion: float = 1.0
) -> void:
	if modulador == null or config == null:
		return

	if _tween_iluminacion != null and _tween_iluminacion.is_valid():
		_tween_iluminacion.kill()
		_tween_iluminacion = null

	var color_objetivo: Color = config.calcular_color_ambiente(notas_recolectadas)
	if duracion_transicion > 0.0 and nodo_contexto != null and nodo_contexto.is_inside_tree():
		_tween_iluminacion = nodo_contexto.create_tween()
		_tween_iluminacion.tween_property(modulador, "color", color_objetivo, duracion_transicion)
	else:
		modulador.color = color_objetivo
