@tool
class_name ResolutorAtascamiento
extends RefCounted

## Administrador de validación física y desatasco de entidades (especialmente el Enemigo)
## tras las mutaciones espaciales del escenario.

const MASCARA_OBSTACULOS_SOLIDOS: int = 3 # Capas 1 (Mundo_Alto) y 2 (Obstaculos_Bajos)
const DISTANCIA_MINIMA_JUGADOR_PX: float = 600.0
const DISTANCIA_MINIMA_JUGADOR_SQ: float = DISTANCIA_MINIMA_JUGADOR_PX * DISTANCIA_MINIMA_JUGADOR_PX

var gestor_sectores: GestorSectores
var ultimo_marcador_desatasco: Vector2 = Vector2.INF


func _init(p_gestor_sectores: GestorSectores = null) -> void:
	gestor_sectores = p_gestor_sectores


func validar_y_reubicar_enemigo(
	enemigo: CharacterBody2D,
	pos_jugador: Vector2
) -> Dictionary:
	var res := {
		"reubicado": false,
		"pos_anterior": Vector2.ZERO,
		"pos_nueva": Vector2.ZERO,
		"sector": ""
	}

	if enemigo == null or not is_instance_valid(enemigo):
		return res

	if enemigo.get("hibernando") == true or enemigo.process_mode == Node.PROCESS_MODE_DISABLED:
		return res

	ultimo_marcador_desatasco = Vector2.INF

	if not verificar_solapamiento_solido(enemigo):
		return res

	var pos_enemigo: Vector2 = enemigo.global_position
	var sector_enemigo: String = gestor_sectores.obtener_cuadrante(pos_enemigo) if gestor_sectores != null else ""
	var punto_seguro: Vector2 = obtener_punto_seguro_en_sector(sector_enemigo, pos_enemigo, pos_jugador)

	if punto_seguro == pos_enemigo:
		return res

	enemigo.global_position = punto_seguro
	enemigo.velocity = Vector2.ZERO
	ultimo_marcador_desatasco = punto_seguro

	res["reubicado"] = true
	res["pos_anterior"] = pos_enemigo
	res["pos_nueva"] = punto_seguro
	res["sector"] = sector_enemigo
	return res


func verificar_solapamiento_solido(enemigo: CharacterBody2D) -> bool:
	if enemigo == null or not is_instance_valid(enemigo):
		return false

	if not enemigo.is_inside_tree():
		return false

	var world := enemigo.get_world_2d()
	if world == null:
		return false

	if PhysicsServer2D.body_get_space(enemigo.get_rid()).is_valid() and enemigo.test_move(enemigo.global_transform, Vector2.ZERO):
		return true

	var space_state := world.direct_space_state
	if space_state == null:
		return false

	var params := PhysicsPointQueryParameters2D.new()
	params.position = enemigo.global_position
	params.collision_mask = MASCARA_OBSTACULOS_SOLIDOS
	params.collide_with_bodies = true
	params.collide_with_areas = false
	params.exclude = [enemigo.get_rid()]

	return not space_state.intersect_point(params, 1).is_empty()


func obtener_punto_seguro_en_sector(
	sector: String,
	pos_referencia: Vector2,
	pos_jugador: Vector2 = Vector2.INF
) -> Vector2:
	if gestor_sectores == null:
		return pos_referencia

	var marcadores: Array[Marker2D] = gestor_sectores.obtener_marcadores_nota_sector(sector)
	var mejor_seguro: Vector2 = Vector2.INF
	var dist_seguro_min: float = INF
	var mejor_fallback: Vector2 = Vector2.INF
	var dist_fallback_min: float = INF
	var filtrar_jugador: bool = pos_jugador != Vector2.INF

	for marcador in marcadores:
		var pos: Vector2 = marcador.global_position
		var dist_sq: float = pos_referencia.distance_squared_to(pos)

		if dist_sq < dist_fallback_min:
			dist_fallback_min = dist_sq
			mejor_fallback = pos

		if filtrar_jugador and pos.distance_squared_to(pos_jugador) < DISTANCIA_MINIMA_JUGADOR_SQ:
			continue

		if dist_sq < dist_seguro_min:
			dist_seguro_min = dist_sq
			mejor_seguro = pos

	if mejor_seguro != Vector2.INF:
		return mejor_seguro
	if mejor_fallback != Vector2.INF:
		return mejor_fallback

	var nodo_sector: Node2D = gestor_sectores.obtener_nodo_sector(sector)
	return nodo_sector.global_position if nodo_sector != null else pos_referencia
