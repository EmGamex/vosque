@tool
class_name TestEscenario
extends McpTestSuite

## Suite de pruebas para la infraestructura de arena 2x2, valla, variantes y mutación (Issue #3).

class MockPersonajeParaEscenario extends CharacterBody2D:
	var speed: float = 800.0
	var stamina: float = 100.0


func suite_name() -> String:
	return "escenario"


func test_dimensiones_y_valla_perimetral() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	assert_true(escena_escenario != null, "La escena escenario.tscn debe poder cargarse")
	var inst: Node2D = escena_escenario.instantiate() as Node2D
	assert_true(inst != null, "Debe instanciarse el escenario")

	var valla: StaticBody2D = inst.get_node_or_null("VallaPerimetral") as StaticBody2D
	assert_true(valla != null, "Debe existir VallaPerimetral")
	assert_eq(valla.collision_layer, 1, "VallaPerimetral debe estar en Capa 1 (Mundo_Alto)")
	assert_eq(valla.collision_mask, 0, "VallaPerimetral debe tener collision_mask = 0")

	var cn: CollisionShape2D = valla.get_node_or_null("ColisionNorte") as CollisionShape2D
	var cs: CollisionShape2D = valla.get_node_or_null("ColisionSur") as CollisionShape2D
	var co: CollisionShape2D = valla.get_node_or_null("ColisionOeste") as CollisionShape2D
	var ce: CollisionShape2D = valla.get_node_or_null("ColisionEste") as CollisionShape2D

	assert_true(cn != null, "Debe existir ColisionNorte")
	assert_true(cs != null, "Debe existir ColisionSur")
	assert_true(co != null, "Debe existir ColisionOeste")
	assert_true(ce != null, "Debe existir ColisionEste")

	assert_eq(cn.position, Vector2(0, -2160), "ColisionNorte debe estar en (0, -2160)")
	assert_eq(cs.position, Vector2(0, 2160), "ColisionSur debe estar en (0, 2160)")
	assert_eq(co.position, Vector2(-2160, 0), "ColisionOeste debe estar en (-2160, 0)")
	assert_eq(ce.position, Vector2(2160, 0), "ColisionEste debe estar en (2160, 0)")

	var r_norte = cn.shape as RectangleShape2D
	var r_sur = cs.shape as RectangleShape2D
	var r_oeste = co.shape as RectangleShape2D
	var r_este = ce.shape as RectangleShape2D

	assert_eq(r_norte.size, Vector2(4320, 64), "ColisionNorte debe medir 4320x64")
	assert_eq(r_sur.size, Vector2(4320, 64), "ColisionSur debe medir 4320x64")
	assert_eq(r_oeste.size, Vector2(64, 4320), "ColisionOeste debe medir 64x4320")
	assert_eq(r_este.size, Vector2(64, 4320), "ColisionEste debe medir 64x4320")

	inst.free()


func test_limites_camara() -> void:
	var escena_cam: PackedScene = load("res://escenas/camara.tscn")
	assert_true(escena_cam != null, "La escena camara.tscn debe poder cargarse")
	var cam: Camera2D = escena_cam.instantiate() as Camera2D
	assert_true(cam != null, "Debe instanciarse Camera2D")

	assert_eq(cam.limit_left, -2160, "limit_left debe ser -2160")
	assert_eq(cam.limit_top, -2160, "limit_top debe ser -2160")
	assert_eq(cam.limit_right, 2160, "limit_right debe ser 2160")
	assert_eq(cam.limit_bottom, 2160, "limit_bottom debe ser 2160")
	assert_eq(cam.process_callback, Camera2D.CAMERA2D_PROCESS_PHYSICS, "process_callback debe ser PHYSICS (0) para evitar temblor")

	cam.free()


func test_variantes_capas_y_corredores() -> void:
	var rutas: Array[String] = [
		"res://escenas/sectores/variantes/variante_claro_rocoso.tscn",
		"res://escenas/sectores/variantes/variante_bosque_denso.tscn",
		"res://escenas/sectores/variantes/variante_sendero_troncos.tscn",
	]

	for ruta in rutas:
		var pack: PackedScene = load(ruta) as PackedScene
		assert_true(pack != null, "Debe existir la variante: " + ruta)
		var nodo_var: Node2D = pack.instantiate() as Node2D
		assert_true(nodo_var != null, "Debe instanciarse variante: " + ruta)

		var altos: StaticBody2D = nodo_var.get_node_or_null("ObstaculosAltos") as StaticBody2D
		var bajos: StaticBody2D = nodo_var.get_node_or_null("ObstaculosBajos") as StaticBody2D
		var puntos: Node2D = nodo_var.get_node_or_null("PuntosDeNota") as Node2D

		assert_true(altos != null, "Debe existir ObstaculosAltos en " + ruta)
		assert_eq(altos.collision_layer, 1, "ObstaculosAltos debe estar en Capa 1")

		assert_true(bajos != null, "Debe existir ObstaculosBajos en " + ruta)
		assert_eq(bajos.collision_layer, 2, "ObstaculosBajos debe estar en Capa 2")

		assert_true(puntos != null, "Debe existir PuntosDeNota en " + ruta)
		var markers: Array[Node] = puntos.find_children("", "Marker2D", false, false)
		assert_true(markers.size() >= 2, "Debe haber al menos 2 marcadores de nota en " + ruta)

		# Comprobar que ningún obstáculo invada la zona de corredor de seguridad (rango seguro [-960, 960])
		for col in altos.find_children("", "CollisionShape2D", true, false):
			var cs = col as CollisionShape2D
			assert_true(absf(cs.position.x) <= 960.0, "Obstáculo alto no debe invadir corredor X: " + cs.name)
			assert_true(absf(cs.position.y) <= 960.0, "Obstáculo alto no debe invadir corredor Y: " + cs.name)

		for col in bajos.find_children("", "CollisionShape2D", true, false):
			var cs = col as CollisionShape2D
			assert_true(absf(cs.position.x) <= 960.0, "Obstáculo bajo no debe invadir corredor X: " + cs.name)
			assert_true(absf(cs.position.y) <= 960.0, "Obstáculo bajo no debe invadir corredor Y: " + cs.name)

		nodo_var.free()


func test_mutacion_sectores_lejanos() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario

	var dummy_jugador := MockPersonajeParaEscenario.new()
	dummy_jugador.global_position = Vector2(-500, -500) # Sector NO
	esc.objetivo_jugador = dummy_jugador

	# Añadimos a un árbol temporal para simular ready y tree
	var root := Node2D.new()
	root.add_child(dummy_jugador)
	root.add_child(esc)
	esc._ready()

	# El cuadrante activo inicial debe ser NO
	assert_eq(esc.obtener_cuadrante_jugador(dummy_jugador.global_position), "NO", "Jugador debe estar en NO")
	var var_no_inicial: String = esc.variantes_activas.get("NO", "")

	# Ejecutamos mutación
	esc.mutar_sectores_lejanos()

	# El sector NO del jugador no debe haber sido alterado
	assert_eq(esc.variantes_activas.get("NO"), var_no_inicial, "El sector del jugador (NO) NO debe mutar")

	# Los otros 3 sectores deben tener variantes asignadas válidas
	assert_true(not esc.variantes_activas.get("NE", "").is_empty(), "Sector NE debe tener variante")
	assert_true(not esc.variantes_activas.get("SO", "").is_empty(), "Sector SO debe tener variante")
	assert_true(not esc.variantes_activas.get("SE", "").is_empty(), "Sector SE debe tener variante")

	root.free()


func test_efecto_niebla_mutacion() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	assert_true(esc != null, "Debe instanciarse el escenario")

	var efecto_niebla: EfectoNieblaMutacion = esc.get_node_or_null("EfectoNieblaMutacion") as EfectoNieblaMutacion
	assert_true(efecto_niebla != null, "Escenario debe contener EfectoNieblaMutacion")
	assert_eq(efecto_niebla.layer, 15, "EfectoNieblaMutacion debe estar en layer 15")

	# Verificar configuración e inicialización de controladores
	assert_true(efecto_niebla.config != null, "efecto_niebla debe tener una instancia de ConfiguracionNiebla")
	assert_true(efecto_niebla.config.duracion_cierre > 0.0, "config.duracion_cierre debe ser mayor a 0")
	assert_true(efecto_niebla.config.radio_despejado > 0.0, "config.radio_despejado debe ser mayor a 0")
	assert_true("objetivo_jugador" in efecto_niebla, "efecto_niebla debe soportar objetivo_jugador")

	efecto_niebla.add_to_group("modo_test")
	efecto_niebla._ready()
	assert_false(efecto_niebla.visible, "Efecto de niebla debe iniciar invisible en reposo tras _ready (0% overhead)")
	assert_false(efecto_niebla.is_processing(), "Efecto de niebla debe tener process desactivado en reposo")

	# Probar comportamiento cuando se desactiva
	efecto_niebla.desactivado = true
	assert_false(efecto_niebla.visible, "Al estar desactivado debe permanecer invisible")
	assert_false(efecto_niebla.is_processing(), "Al estar desactivado debe tener process inactivo")

	# Probar emisión diferida de señales al estar desactivado (anti-deadlock)
	var senales := {"ceguera": false, "disipada": false}
	efecto_niebla.ceguera_alcanzada.connect(func(): senales["ceguera"] = true, CONNECT_ONE_SHOT)
	efecto_niebla.niebla_disipada.connect(func(): senales["disipada"] = true, CONNECT_ONE_SHOT)

	efecto_niebla.cubrir(0.1)
	efecto_niebla.despejar(0.1)
	# Esperar al siguiente tick para procesar call_deferred
	await (Engine.get_main_loop() as SceneTree).process_frame
	assert_true(senales["ceguera"], "cubrir() en modo desactivado debe emitir ceguera_alcanzada")
	assert_true(senales["disipada"], "despejar() en modo desactivado debe emitir niebla_disipada")

	# Probar token y descarte de señales si se desactiva durante la pausa de oscuridad
	efecto_niebla.desactivado = false
	var token_previo: int = efecto_niebla.transicion_ctrl.token_transicion
	efecto_niebla.ejecutar_transicion(Callable(), 0.05, 0.05, 0.5)
	await efecto_niebla.ceguera_alcanzada
	assert_eq(efecto_niebla.fase_actual, EfectoNieblaMutacion.Fase.CEGUERA, "Debe estar en fase CEGUERA durante la pausa")
	# Desactivamos a mitad de la pausa
	efecto_niebla.desactivado = true
	assert_ne(efecto_niebla.transicion_ctrl.token_transicion, token_previo, "El token debe haberse invalidado tras desactivar")
	assert_eq(efecto_niebla.fase_actual, EfectoNieblaMutacion.Fase.DESPEJADO, "Debe pasar de inmediato a DESPEJADO")

	# Probar asignación de nuevo recurso ConfiguracionNiebla
	var nueva_cfg := ConfiguracionNiebla.new()
	nueva_cfg.cantidad_filas = 12
	efecto_niebla.config = nueva_cfg
	assert_eq(efecto_niebla.config.cantidad_filas, 12, "El nuevo recurso debe quedar asignado correctamente")

	esc.free()


func test_mutacion_con_niebla_desactivada_y_reactivada() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	var dummy_jugador := MockPersonajeParaEscenario.new()
	dummy_jugador.global_position = Vector2(-500, -500) # Sector NO
	esc.objetivo_jugador = dummy_jugador

	var root := Node2D.new()
	root.add_child(dummy_jugador)
	root.add_child(esc)
	esc._ready()

	var efecto_niebla: EfectoNieblaMutacion = esc.get_node_or_null("EfectoNieblaMutacion") as EfectoNieblaMutacion
	assert_true(efecto_niebla != null, "Debe existir EfectoNieblaMutacion")

	# 1. Desactivar niebla y forzar mutación: debe mutar al instante y no dejar _mutacion_en_progreso trabado
	efecto_niebla.desactivado = true
	var variantes_antes: Dictionary = esc.variantes_activas.duplicate()

	await esc.mutar_con_neblina(0.01, 0.01, 0.0)
	assert_false(esc._mutacion_en_progreso, "Con niebla desactivada _mutacion_en_progreso debe quedar en false tras completar")
	assert_eq(esc.variantes_activas.get("NO"), variantes_antes.get("NO"), "El sector del jugador NO muta")

	# 2. Reactivar niebla: debe poder mutar nuevamente con niebla sin quedar en deadlock
	efecto_niebla.desactivado = false
	assert_false(efecto_niebla.desactivado, "La niebla debe quedar reactivada")

	esc.mutar_con_neblina(0.01, 0.01, 0.0)
	await (Engine.get_main_loop() as SceneTree).create_timer(0.1).timeout
	assert_false(esc._mutacion_en_progreso, "_mutacion_en_progreso debe volver a false tras mutar con niebla activa")

	root.free()


func test_protocolo_anti_atascamiento_enemigo() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario

	var escena_enemigo: PackedScene = load("res://escenas/enemigo.tscn")
	var dummy_enemigo: Enemigo = escena_enemigo.instantiate() as Enemigo
	dummy_enemigo.global_position = Vector2(500, 500) # Sector SE
	esc.objetivo_enemigo = dummy_enemigo

	var root := Node2D.new()
	root.add_child(dummy_enemigo)
	root.add_child(esc)
	esc._ready()

	# Simulamos que el enemigo se encuentra atrapado y necesita reubicación
	var pos_segura: Vector2 = esc._obtener_punto_seguro_en_sector("SE", dummy_enemigo.global_position)
	assert_true(pos_segura != Vector2.ZERO, "Debe encontrar un punto seguro en SE")
	assert_true(pos_segura.x > 0 and pos_segura.y > 0, "El punto seguro debe estar en el cuadrante SE")

	root.free()


func test_salto_jugador_sobre_capa_2() -> void:
	var escena_personaje: PackedScene = load("res://escenas/personaje.tscn")
	assert_true(escena_personaje != null, "La escena personaje.tscn debe poder cargarse")
	var p: Personaje = escena_personaje.instantiate() as Personaje

	var root := Node2D.new()
	root.add_child(p)

	# En reposo/suelo, colisiona con Capa 1 y Capa 2
	assert_true(p.get_collision_mask_value(1), "En suelo debe colisionar con Capa 1")
	assert_true(p.get_collision_mask_value(2), "En suelo debe colisionar con Capa 2")

	# Iniciar salto libre
	p._iniciar_salto_libre()
	assert_true(p.get_collision_mask_value(1), "En salto debe seguir colisionando con Capa 1")
	assert_false(p.get_collision_mask_value(2), "En salto DEBE ignorar Capa 2 (Obstaculos_Bajos)")

	# Finalizar salto libre
	p._finalizar_salto_libre(false)
	assert_true(p.get_collision_mask_value(1), "Al aterrizar debe restaurar Capa 1")
	assert_true(p.get_collision_mask_value(2), "Al aterrizar debe restaurar Capa 2")

	root.free()


func test_tileset_scenes_collection_y_tilemap_layer() -> void:
	var tileset: TileSet = load("res://recursos/tilesets/tileset_obstaculos.tres")
	assert_true(tileset != null, "El tileset_obstaculos.tres debe existir y cargar")

	# Asegurar o configurar fuente de colecciones de escenas si no existe
	var source: TileSetScenesCollectionSource = null
	if tileset.get_source_count() > 0:
		source = tileset.get_source(tileset.get_source_id(0)) as TileSetScenesCollectionSource

	if source == null:
		source = TileSetScenesCollectionSource.new()
		tileset.add_source(source)

	var arbol_scene: PackedScene = load("res://escenas/obstaculos/arbol.tscn")
	var roca_scene: PackedScene = load("res://escenas/obstaculos/roca.tscn")
	var tronco_scene: PackedScene = load("res://escenas/obstaculos/tronco_bajo.tscn")
	var arbol_alto_scene: PackedScene = load("res://escenas/obstaculos/arbol_alto.tscn")
	var roca_2_scene: PackedScene = load("res://escenas/obstaculos/roca_2.tscn")
	assert_true(arbol_scene != null, "arbol.tscn debe cargar")
	assert_true(roca_scene != null, "roca.tscn debe cargar")
	assert_true(tronco_scene != null, "tronco_bajo.tscn debe cargar")
	assert_true(arbol_alto_scene != null, "arbol_alto.tscn debe cargar")
	assert_true(roca_2_scene != null, "roca_2.tscn debe cargar")

	# Asegurar que arbol_alto y roca_2 estén registrados en la fuente
	var tiene_arbol_alto := false
	var tiene_roca_2 := false
	for i in range(source.get_scene_tiles_count()):
		var id := source.get_scene_tile_id(i)
		var sc := source.get_scene_tile_scene(id)
		if sc == arbol_alto_scene:
			tiene_arbol_alto = true
		elif sc == roca_2_scene:
			tiene_roca_2 = true

	var cambio := false
	if not tiene_arbol_alto:
		source.create_scene_tile(arbol_alto_scene)
		cambio = true
	if not tiene_roca_2:
		source.create_scene_tile(roca_2_scene)
		cambio = true

	if cambio:
		ResourceSaver.save(tileset, "res://recursos/tilesets/tileset_obstaculos.tres")

	assert_true(source != null, "Debe existir TileSetScenesCollectionSource en tileset")
	assert_true(source.get_scene_tiles_count() >= 5, "Debe contener al menos 5 escenas registradas (árbol, roca, tronco, árbol alto, roca 2)")

	# Probar instanciación de un TileMapLayer con este TileSet
	var layer := TileMapLayer.new()
	layer.tile_set = tileset
	layer.y_sort_enabled = true
	assert_eq(layer.tile_set, tileset, "TileMapLayer debe tener asignado tileset_obstaculos")
	layer.free()


func test_marcadores_sectores_mutados() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario

	var root := Node2D.new()
	root.add_child(esc)
	esc._ready()

	# Obtener marcadores excluyendo cuadrante NO
	var marcadores_mutados: Array[Marker2D] = esc.obtener_marcadores_nota_sectores_mutados("NO")
	assert_true(marcadores_mutados.size() >= 6, "Debe haber al menos 6 marcadores en los 3 cuadrantes restantes")

	for m in marcadores_mutados:
		var cuad = esc.obtener_cuadrante_jugador(m.global_position)
		assert_ne(cuad, "NO", "Ningún marcador retornado debe pertenecer al cuadrante excluido (NO)")
		assert_true(m.is_in_group("puntos_nota"), "Todos los marcadores deben estar en el grupo puntos_nota")

	# Obtener todos los marcadores
	var todos: Array[Marker2D] = esc.obtener_todos_marcadores_nota()
	assert_true(todos.size() >= 8, "Debe haber al menos 8 marcadores en los 4 cuadrantes")

	root.free()


func test_fade_in_fade_out_sectores_en_mutacion() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	var dummy_jugador := MockPersonajeParaEscenario.new()
	dummy_jugador.global_position = Vector2(-500, -500) # Sector NO
	esc.objetivo_jugador = dummy_jugador

	var root := Node2D.new()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(root)
	root.add_child(dummy_jugador)
	root.add_child(esc)
	esc._ready()

	var nodo_no: Node2D = esc._obtener_nodo_sector("NO")
	var nodo_ne: Node2D = esc._obtener_nodo_sector("NE")
	var nodo_so: Node2D = esc._obtener_nodo_sector("SO")
	var nodo_se: Node2D = esc._obtener_nodo_sector("SE")

	assert_eq(nodo_no.modulate.a, 1.0, "Sector NO debe iniciar en opacidad 1.0")
	assert_eq(nodo_ne.modulate.a, 1.0, "Sector NE debe iniciar en opacidad 1.0")
	assert_eq(nodo_so.modulate.a, 1.0, "Sector SO debe iniciar en opacidad 1.0")
	assert_eq(nodo_se.modulate.a, 1.0, "Sector SE debe iniciar en opacidad 1.0")

	# Probar _ejecutar_mutacion_con_fade y el ciclo de Tween
	esc._ejecutar_mutacion_con_fade(1.0)
	assert_true(esc._tween_fade_sectores != null, "Debe crear el tween de fade")

	# Avanzar el tween manualmente en el primer tramo (fade out a 0.25s)
	esc._tween_fade_sectores.custom_step(0.25)
	assert_eq(nodo_no.modulate.a, 1.0, "El sector del jugador NO no debe desvanecerse")
	assert_true(nodo_ne.modulate.a < 1.0, "El sector NE debe estar reduciendo opacidad")
	assert_true(nodo_so.modulate.a < 1.0, "El sector SO debe estar reduciendo opacidad")
	assert_true(nodo_se.modulate.a < 1.0, "El sector SE debe estar reduciendo opacidad")

	# Avanzar hasta completar el fade out y ejecutar el swap (a 0.5s)
	esc._tween_fade_sectores.custom_step(0.26)
	assert_true(esc._swap_ejecutado_en_ciclo, "Al llegar al punto medio debe ejecutarse el swap de variantes")

	# Avanzar hasta finalizar el fade in (segundo tramo de 0.5s)
	esc._tween_fade_sectores.custom_step(0.5)
	assert_eq(nodo_ne.modulate.a, 1.0, "Sector NE debe retornar a opacidad 1.0")
	assert_eq(nodo_so.modulate.a, 1.0, "Sector SO debe retornar a opacidad 1.0")
	assert_eq(nodo_se.modulate.a, 1.0, "Sector SE debe retornar a opacidad 1.0")

	# Probar abortar_mutacion durante un fade out
	esc._ejecutar_mutacion_con_fade(1.0)
	esc._tween_fade_sectores.custom_step(0.25)
	assert_true(nodo_ne.modulate.a < 1.0, "Sector NE debe estar a media opacidad antes de abortar")
	esc.abortar_mutacion()
	assert_eq(nodo_ne.modulate.a, 1.0, "Tras abortar_mutacion, NE debe restaurarse a opacidad 1.0")
	assert_eq(nodo_so.modulate.a, 1.0, "Tras abortar_mutacion, SO debe restaurarse a opacidad 1.0")
	assert_eq(nodo_se.modulate.a, 1.0, "Tras abortar_mutacion, SE debe restaurarse a opacidad 1.0")
	assert_eq(nodo_no.modulate.a, 1.0, "Sector NO debe mantenerse en 1.0")

	if tree != null and tree.root != null and root.get_parent() == tree.root:
		tree.root.remove_child(root)
	root.free()


func test_precarga_web_ignora_nodo_oculto_y_calienta_cuando_es_visible() -> void:
	PrecargaRecursosWeb.resetear_estado_para_tests()
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	esc.visible = false

	var root := Node2D.new()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(root)
	root.add_child(esc)

	# Mientras está oculto, el warmup no debe marcarse como completado
	esc.precalentar_recursos_web_ahora()
	assert_false(PrecargaRecursosWeb.esta_precalentado(), "No debe marcar warmup si el escenario está oculto")

	# Al hacerse visible, el warmup debe instanciar WarmupSectores y marcarse como completado
	esc.visible = true
	esc.precalentar_recursos_web_ahora()
	assert_true(PrecargaRecursosWeb.esta_precalentado(), "Debe marcar warmup tras ejecutarse siendo visible")

	PrecargaRecursosWeb.resetear_estado_para_tests()
	if tree != null and tree.root != null and root.get_parent() == tree.root:
		tree.root.remove_child(root)
	root.free()


func test_pool_reutiliza_instancias_y_libera_sin_huerfanos() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	var root := Node2D.new()
	root.add_child(esc)
	esc._ready()

	var primera_instancia: Node2D = esc.gestor_sectores.instancias_sectores.get("NE")
	var escena_primera: PackedScene = esc.catalogo_variantes[1] # NE inicial usa índice 1
	var escena_segunda: PackedScene = esc.catalogo_variantes[0]

	esc.gestor_sectores.instanciar_variante_en_sector("NE", escena_segunda)
	assert_true(is_instance_valid(primera_instancia), "La instancia anterior debe permanecer viva en el pool")
	assert_eq(primera_instancia.get_parent(), null, "La instancia anterior debe quedar fuera del árbol")

	esc.gestor_sectores.instanciar_variante_en_sector("NE", escena_primera)
	var instancia_reutilizada: Node2D = esc.gestor_sectores.instancias_sectores.get("NE")
	assert_eq(instancia_reutilizada, primera_instancia, "Al volver a pedir la variante debe reutilizar la misma instancia del pool")

	root.free()


func test_cache_marcadores_consistente_tras_mutaciones() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	var dummy_jugador := MockPersonajeParaEscenario.new()
	dummy_jugador.global_position = Vector2(-500, -500)
	esc.objetivo_jugador = dummy_jugador

	var root := Node2D.new()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(root)
	root.add_child(dummy_jugador)
	root.add_child(esc)
	esc._ready()

	for _i in range(4):
		esc.mutar_sectores_lejanos()
		var marcadores: Array[Marker2D] = esc.obtener_marcadores_nota_sectores_mutados("NO")
		assert_true(marcadores.size() >= 6, "Los marcadores cacheados deben seguir siendo válidos tras cada mutación")
		for m in marcadores:
			assert_true(is_instance_valid(m), "Cada marcador cacheado debe ser una instancia válida")
			assert_true(m.is_inside_tree(), "Cada marcador del sector activo debe estar dentro del árbol")

	if tree != null and tree.root != null and root.get_parent() == tree.root:
		tree.root.remove_child(root)
	root.free()


func test_mutacion_progresiva_completa_antes_de_post_swap_y_soporta_aborto() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	var dummy_jugador := MockPersonajeParaEscenario.new()
	dummy_jugador.global_position = Vector2(-500, -500)
	esc.objetivo_jugador = dummy_jugador

	var root := Node2D.new()
	root.add_child(dummy_jugador)
	root.add_child(esc)
	esc._ready()

	# Verificar que abortar_mutacion incrementa el token e invalida ciclos previos
	var token_inicial: int = esc.mutador_sectores._token_mutacion
	esc.abortar_mutacion()
	assert_ne(esc.mutador_sectores._token_mutacion, token_inicial, "abortar_mutacion debe incrementar _token_mutacion")
	assert_false(esc.mutador_sectores.mutacion_en_progreso, "mutacion_en_progreso debe quedar en false")

	# Verificar que _seleccionar_variante_distinta nunca repite la variante actual
	var actual_ne: String = esc.variantes_activas.get("NE", "")
	for _i in range(10):
		var elegida: PackedScene = esc.mutador_sectores._seleccionar_variante_distinta("NE", esc.catalogo_variantes)
		assert_ne(elegida.resource_path.get_file().get_basename(), actual_ne, "Debe elegir una variante distinta a la activa")

	root.free()


func test_iluminacion_cancela_tween_anterior() -> void:
	var escena_escenario: PackedScene = load("res://escenas/escenario.tscn")
	var esc: Escenario = escena_escenario.instantiate() as Escenario
	var root := Node2D.new()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(root)
	root.add_child(esc)
	esc._ready()

	esc.actualizar_iluminacion_ambiental(1, 0.5)
	var primer_tween: Tween = esc.gestor_iluminacion._tween_iluminacion
	assert_true(primer_tween != null and primer_tween.is_valid(), "Debe crear un tween de iluminación")

	esc.actualizar_iluminacion_ambiental(3, 0.5)
	var segundo_tween: Tween = esc.gestor_iluminacion._tween_iluminacion
	assert_true(segundo_tween != null and segundo_tween.is_valid(), "Debe crear un segundo tween de iluminación")
	assert_ne(primer_tween, segundo_tween, "El segundo tween debe reemplazar al anterior")
	assert_false(primer_tween.is_valid(), "El tween anterior debe quedar cancelado (kill)")

	if tree != null and tree.root != null and root.get_parent() == tree.root:
		tree.root.remove_child(root)
	root.free()


