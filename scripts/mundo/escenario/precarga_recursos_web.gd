@tool
class_name PrecargaRecursosWeb
extends RefCounted

## Utilidad de precalentamiento (warmup) de shaders WebGL fuera de pantalla
## para evitar tirones (shader compilation stuttering) en exportaciones HTML5.


static var _shaders_precalentados: bool = false


static func esta_precalentado() -> bool:
	return _shaders_precalentados


static func resetear_estado_para_tests() -> void:
	_shaders_precalentados = false


func precalentar_recursos_web(
	nodo_padre: Node2D,
	catalogo: Array[PackedScene],
	forzar: bool = false,
	efecto_niebla: EfectoNieblaMutacion = null,
	frames_render: int = 2
) -> void:
	if nodo_padre == null or not nodo_padre.is_inside_tree() or catalogo.is_empty():
		return
	if not nodo_padre.is_visible_in_tree():
		return
	if _shaders_precalentados and not forzar:
		return
	_shaders_precalentados = true

	var contenedor_warmup := Node2D.new()
	contenedor_warmup.name = "WarmupSectores"
	contenedor_warmup.visible = true
	contenedor_warmup.modulate = Color(1.0, 1.0, 1.0, 0.01)
	contenedor_warmup.z_index = -4096
	contenedor_warmup.process_mode = Node.PROCESS_MODE_DISABLED
	nodo_padre.add_child(contenedor_warmup)

	for variante in catalogo:
		if variante != null:
			var inst := variante.instantiate() as Node2D
			if inst != null:
				contenedor_warmup.add_child(inst)

	var niebla_precalentada: bool = false
	if efecto_niebla != null and is_instance_valid(efecto_niebla) and not efecto_niebla.desactivado:
		if not efecto_niebla.visible and efecto_niebla.material_ctrl != null:
			efecto_niebla.visible = true
			efecto_niebla.material_ctrl.actualizar_densidad(0.01)
			niebla_precalentada = true

	var arbol := nodo_padre.get_tree()
	var total_frames: int = maxi(1, frames_render)
	if arbol != null:
		for _i in range(total_frames):
			await arbol.process_frame

	if niebla_precalentada and is_instance_valid(efecto_niebla):
		efecto_niebla.visible = false
		efecto_niebla.set_process(false)
		if efecto_niebla.material_ctrl != null:
			efecto_niebla.material_ctrl.actualizar_densidad(0.0)

	if is_instance_valid(contenedor_warmup):
		contenedor_warmup.queue_free()
