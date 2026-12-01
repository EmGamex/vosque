@tool
class_name GestorSectores
extends RefCounted

## Gestor de topología y ciclo de vida de los sectores 2x2 (NO, NE, SO, SE).
## Administra instancias, asignación de variantes y búsqueda de marcadores de nota.

const SECTORES: Array[String] = ["NO", "NE", "SO", "SE"]

var variantes_activas: Dictionary = {
	"NO": "",
	"NE": "",
	"SO": "",
	"SE": ""
}

var instancias_sectores: Dictionary = {
	"NO": null,
	"NE": null,
	"SO": null,
	"SE": null
}

var _pool_variantes: Dictionary = {
	"NO": {},
	"NE": {},
	"SO": {},
	"SE": {}
}

var _marcadores_por_instancia: Dictionary = {}

var nodo_no: Node2D
var nodo_ne: Node2D
var nodo_so: Node2D
var nodo_se: Node2D


func inicializar_nodos(no: Node2D, ne: Node2D, so: Node2D, se: Node2D) -> void:
	nodo_no = no
	nodo_ne = ne
	nodo_so = so
	nodo_se = se


func obtener_nodo_sector(sector: String) -> Node2D:
	match sector:
		"NO": return nodo_no
		"NE": return nodo_ne
		"SO": return nodo_so
		"SE": return nodo_se
	return null


func instanciar_variante_en_sector(sector: String, escena: PackedScene) -> Node2D:
	var nodo_padre: Node2D = obtener_nodo_sector(sector)
	if nodo_padre == null or escena == null:
		return null

	var anterior = instancias_sectores.get(sector)
	if anterior != null and is_instance_valid(anterior):
		if anterior.get_parent() == nodo_padre:
			nodo_padre.remove_child(anterior)

	var clave_variante: String = escena.resource_path
	if clave_variante.is_empty():
		clave_variante = str(escena.get_instance_id())

	var pool_sector: Dictionary = _pool_variantes.get(sector, {})
	if not _pool_variantes.has(sector):
		_pool_variantes[sector] = pool_sector

	var nueva_instancia: Node2D = null
	var en_pool = pool_sector.get(clave_variante)
	if en_pool != null and is_instance_valid(en_pool):
		nueva_instancia = en_pool as Node2D
		if nueva_instancia.get_parent() != null:
			nueva_instancia.get_parent().remove_child(nueva_instancia)
	else:
		nueva_instancia = escena.instantiate() as Node2D
		if nueva_instancia != null:
			pool_sector[clave_variante] = nueva_instancia
			_cachear_marcadores_instancia(nueva_instancia)

	if nueva_instancia == null:
		return null

	nodo_padre.add_child(nueva_instancia)
	instancias_sectores[sector] = nueva_instancia

	var nombre_variante: String = escena.resource_path.get_file().get_basename()
	if nombre_variante.is_empty():
		nombre_variante = nueva_instancia.name
	variantes_activas[sector] = nombre_variante

	return nueva_instancia


func _cachear_marcadores_instancia(instancia: Node2D) -> Array[Marker2D]:
	var resultado: Array[Marker2D] = []
	if instancia == null or not is_instance_valid(instancia):
		return resultado

	var puntos_nodo: Node = instancia.get_node_or_null("PuntosDeNota")
	if puntos_nodo != null:
		for child in puntos_nodo.get_children():
			if child is Marker2D and child.is_in_group("puntos_nota"):
				resultado.append(child as Marker2D)

	if resultado.is_empty():
		for child in instancia.find_children("", "Marker2D", true, false):
			if child is Marker2D and child.is_in_group("puntos_nota"):
				resultado.append(child as Marker2D)

	_marcadores_por_instancia[instancia.get_instance_id()] = resultado
	return resultado


func liberar_pool() -> void:
	for sector in _pool_variantes.keys():
		var pool_sector: Dictionary = _pool_variantes[sector]
		for clave in pool_sector.keys():
			var inst = pool_sector[clave]
			if inst != null and is_instance_valid(inst):
				if inst.get_parent() == null:
					inst.free()
		pool_sector.clear()
	_marcadores_por_instancia.clear()
	for sector in SECTORES:
		instancias_sectores[sector] = null


func inicializar_sectores_por_defecto(catalogo: Array[PackedScene]) -> void:
	if catalogo.is_empty():
		return

	for i in range(SECTORES.size()):
		var sector: String = SECTORES[i]
		var escena: PackedScene = catalogo[i % catalogo.size()]
		instanciar_variante_en_sector(sector, escena)


func obtener_cuadrante(pos_global: Vector2) -> String:
	var x_str: String = "E" if pos_global.x >= 0.0 else "O"
	var y_str: String = "S" if pos_global.y >= 0.0 else "N"
	return y_str + x_str


func obtener_marcadores_nota_sector(sector: String) -> Array[Marker2D]:
	var instancia: Node2D = instancias_sectores.get(sector)
	if instancia == null or not is_instance_valid(instancia):
		return []
	var id_inst: int = instancia.get_instance_id()
	if _marcadores_por_instancia.has(id_inst):
		var cacheados: Array[Marker2D] = _marcadores_por_instancia[id_inst]
		return cacheados.duplicate()
	return _cachear_marcadores_instancia(instancia).duplicate()


func obtener_marcadores_nota_sectores_mutados(cuadrante_excluido: String = "") -> Array[Marker2D]:
	var resultado: Array[Marker2D] = []
	for sector in SECTORES:
		if not cuadrante_excluido.is_empty() and sector == cuadrante_excluido:
			continue
		resultado.append_array(obtener_marcadores_nota_sector(sector))
	return resultado


func obtener_todos_marcadores_nota() -> Array[Marker2D]:
	return obtener_marcadores_nota_sectores_mutados("")
