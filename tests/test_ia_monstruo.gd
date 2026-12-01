@tool
class_name TestIaMonstruo
extends McpTestSuite

## Suite de pruebas para el ciclo de vida, hibernación, despertar y escalado del monstruo (Issue #11).

func suite_name() -> String:
	return "ia_monstruo"


func test_hibernacion_inicial_nota_0() -> void:
	var enemigo := Enemigo.new()
	enemigo.add_to_group("modo_test")
	enemigo.hibernar_al_iniciar = true
	enemigo._ready()

	assert_true(enemigo.hibernando, "El monstruo debe registrar estado hibernando = true")
	assert_false(enemigo.visible, "El monstruo debe tener visible = false durante Nota 0")
	assert_eq(enemigo.process_mode, Node.PROCESS_MODE_DISABLED, "El monstruo debe tener process_mode = DISABLED en motor")
	assert_eq(enemigo.global_position, Enemigo.POSICION_HIBERNACION, "El monstruo debe residir en coordenadas fuera de mapa (-99999, -99999)")
	assert_eq(enemigo.speed, 0.0, "En hibernación la velocidad debe ser 0.0")

	enemigo.free()


func test_despertar_nota_1() -> void:
	var enemigo := Enemigo.new()
	enemigo.hibernar()
	assert_true(enemigo.hibernando)

	var signal_detectada := [false]
	var vel_despertar := [0.0]
	enemigo.despertado.connect(func(vel: float):
		signal_detectada[0] = true
		vel_despertar[0] = vel
	)

	enemigo.despertar(500.0)

	assert_false(enemigo.hibernando, "Al despertar, hibernando debe ser false")
	assert_true(enemigo.visible, "Al despertar, visible debe restaurarse a true")
	assert_eq(enemigo.process_mode, Node.PROCESS_MODE_INHERIT, "Al despertar, process_mode debe ser INHERIT")
	assert_eq(enemigo.speed, 500.0, "La velocidad inicial al despertar en Nota 1 debe ser exactamente 500.0 px/s")
	assert_eq(enemigo.acceleration, Enemigo.ACELERACION_CONSTANTE, "La aceleración física debe ser fija en 3500.0 px/s²")
	assert_true(signal_detectada[0], "Debe emitirse la señal despertado")
	assert_eq(vel_despertar[0], 500.0, "La señal despertado debe llevar 500.0")

	enemigo.free()


func test_escalado_cuantitativo_tabla() -> void:
	var enemigo := Enemigo.new()

	var tabla_esperada: Array[float] = [
		0.0,   # Nota 0
		500.0, # Nota 1
		580.0, # Nota 2
		620.0, # Nota 3
		680.0, # Nota 4
		730.0, # Nota 5
		770.0, # Nota 6
		800.0, # Nota 7
		840.0, # Nota 8
		880.0, # Nota 9
		920.0  # Nota 10
	]

	for nota in range(tabla_esperada.size()):
		enemigo.actualizar_dificultad(nota)
		assert_eq(enemigo.speed, tabla_esperada[nota], "Nota %d debe dar velocidad %.1f" % [nota, tabla_esperada[nota]])
		assert_eq(enemigo.acceleration, 3500.0, "Aceleración debe permanecer fija en 3500 px/s²")

	# Notas 11, 15, 20 deben respetar tope estricto en 920.0 px/s
	for nota_alta in [11, 15, 25]:
		enemigo.actualizar_dificultad(nota_alta)
		assert_eq(enemigo.speed, Enemigo.VELOCIDAD_MAXIMA, "Nota %d debe congelarse en el tope 920.0" % nota_alta)

	enemigo.free()


func test_sprint_jugador_supera_tope_monstruo() -> void:
	var personaje := Personaje.new()
	var vel_sprint: float = personaje.sprint_speed
	var tope_monstruo: float = Enemigo.VELOCIDAD_MAXIMA

	assert_eq(vel_sprint, 1000.0, "La velocidad de sprint del jugador debe ser 1000.0 px/s")
	assert_eq(tope_monstruo, 920.0, "La velocidad máxima del monstruo debe ser 920.0 px/s")
	assert_true(vel_sprint > tope_monstruo, "El sprint del jugador debe ser estrictamente superior a la velocidad máxima del monstruo")
	assert_eq(vel_sprint - tope_monstruo, 80.0, "El margen de ventaja en sprint debe ser de exactamente +80 px/s")

	personaje.free()


func test_modulacion_velocidad_en_niebla() -> void:
	var enemigo := Enemigo.new()
	enemigo.despertar(800.0) # Nota 7 (800 px/s)

	assert_eq(enemigo.obtener_velocidad_efectiva(), 800.0, "Sin niebla cerrada, velocidad efectiva debe ser 100%")

	enemigo.modular_velocidad_niebla(true)
	assert_eq(enemigo.obtener_velocidad_efectiva(), 400.0, "Bajo oscuridad total, la velocidad debe reducirse al 50% (400 px/s)")

	enemigo.modular_velocidad_niebla(false)
	assert_eq(enemigo.obtener_velocidad_efectiva(), 800.0, "Al disiparse la oscuridad, debe recuperar el 100% (800 px/s)")

	enemigo.free()


func test_algoritmo_seleccion_spawn_seguro() -> void:
	var pos_jugador := Vector2(0, 0)
	var m_cercano := Marker2D.new()
	m_cercano.global_position = Vector2(400, 0) # 400 px (< 800 px)

	var m_lejano := Marker2D.new()
	m_lejano.global_position = Vector2(1200, 0) # 1200 px (>= 800 px)

	var candidatos: Array[Marker2D] = [m_cercano, m_lejano]

	var pos_elegida := Maain.seleccionar_posicion_spawn_monstruo(candidatos, pos_jugador, 800.0)
	assert_eq(pos_elegida, Vector2(1200, 0), "Debe seleccionar el marcador a >= 800 px y descartar el cercano")

	# Probar fallback cuando ninguno cumple distancia completa
	var candidatos_cortos: Array[Marker2D] = [m_cercano]
	var pos_fallback := Maain.seleccionar_posicion_spawn_monstruo(candidatos_cortos, pos_jugador, 800.0)
	assert_eq(pos_fallback, Vector2(400, 0), "Fallback 1 debe elegir el candidato de distancia máxima disponible")

	# Probar fallback sin candidatos (vector opuesto)
	var pos_vacio := Maain.seleccionar_posicion_spawn_monstruo([], Vector2(500, 0), 800.0)
	assert_true(pos_vacio.distance_to(Vector2(500, 0)) >= 800.0, "Fallback sin candidatos debe quedar a >= 800 px del jugador")

	m_cercano.free()
	m_lejano.free()


func test_director_orquestacion_despertar() -> void:
	var maain := Maain.new()
	maain.add_to_group("modo_test")
	var mock_jugador := CharacterBody2D.new()
	mock_jugador.name = "personaje"
	mock_jugador.global_position = Vector2(0, 0)
	maain.add_child(mock_jugador)

	var mock_enemigo := Enemigo.new()
	mock_enemigo.name = "Enemigo"
	maain.add_child(mock_enemigo)

	maain._ready()
	assert_true(mock_enemigo.hibernando, "Al inicio, el Game Director debe forzar hibernación del monstruo")
	assert_eq(mock_enemigo.process_mode, Node.PROCESS_MODE_DISABLED)

	# Simular recolección de Nota 1
	maain._on_nota_recolectada(Vector2(100, 100))
	assert_eq(maain.notas_recolectadas, 1)
	assert_false(mock_enemigo.hibernando, "En Nota 1, el monstruo debe despertar")
	assert_eq(mock_enemigo.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(mock_enemigo.speed, 500.0, "En Nota 1, la velocidad debe ser 500.0")

	# Simular recolección de Nota 2
	maain._on_nota_recolectada(Vector2(200, 200))
	assert_eq(maain.notas_recolectadas, 2)
	assert_eq(mock_enemigo.speed, 580.0, "En Nota 2, la velocidad debe ser 580.0")

	mock_jugador.free()
	mock_enemigo.free()
	maain.free()


func test_director_orquestacion_captura_y_game_over() -> void:
	var maain := Maain.new()
	maain.add_to_group("modo_test")

	var mock_jugador := CharacterBody2D.new()
	mock_jugador.name = "personaje"
	mock_jugador.velocity = Vector2(300, 300)
	maain.add_child(mock_jugador)

	var mock_enemigo := Enemigo.new()
	mock_enemigo.name = "Enemigo"
	mock_enemigo.hibernar_al_iniciar = false
	mock_enemigo.hibernando = false
	maain.add_child(mock_enemigo)

	maain._ready()
	mock_enemigo.hibernando = false

	# 1. Comprobar inyección de dependencias desde el director
	assert_eq(mock_enemigo.objetivo, mock_jugador, "Maain debe inyectar el jugador como objetivo del enemigo")

	var signal_game_over_recibida := [false]
	maain.game_over_solicitado.connect(func(): signal_game_over_recibida[0] = true)

	# 2. Simular captura del jugador por el enemigo
	mock_enemigo._intentar_capturar(mock_jugador)

	assert_true(mock_enemigo.get("_capturado"), "El enemigo debe marcar _capturado = true")
	assert_true(maain.partida_terminada, "Maain debe registrar partida_terminada = true al ser notificado")
	assert_true(signal_game_over_recibida[0], "Maain debe emitir game_over_solicitado hacia GestorDeEscenas")
	assert_eq(mock_jugador.velocity, Vector2.ZERO, "El jugador debe frenarse a Vector2.ZERO al ser capturado")
	assert_false(mock_jugador.is_physics_processing(), "El proceso físico del jugador debe desactivarse tras la captura")

	# 3. Invariante: mientras partida_terminada sea true, no deben generarse nuevas notas
	var nota_invalida := maain.generar_nota()
	assert_true(nota_invalida == null, "generar_nota() debe retornar null si la partida terminó")

	mock_jugador.free()
	mock_enemigo.free()
	maain.free()


func test_indicador_fuera_pantalla() -> void:
	var componente := IndicadorFueraPantalla.new()
	assert_true(componente.habilitar, "El componente debe estar habilitado por defecto")
	assert_true(componente.textura != null, "Debe tener una textura asignada por defecto")
	assert_eq(componente.color_modulacion, Color.WHITE, "El color por defecto debe ser blanco puro sin tinte")
	assert_eq(componente.escala, Vector2.ONE, "La escala por defecto debe ser 1.0 (tamaño original)")
	assert_false(componente.rotar_hacia_objetivo, "Por defecto no debe rotar (orientación vertical)")

	# Comprobar comportamiento ante enemigo padre
	var enemigo := Enemigo.new()
	enemigo.add_to_group("modo_test")
	enemigo.hibernar_al_iniciar = false
	enemigo.add_child(componente)
	enemigo._ready()
	componente._ready()

	assert_true(componente._debe_estar_activo(), "Debe poder estar activo si el enemigo está despierto")

	enemigo.hibernar()
	assert_false(componente._debe_estar_activo(), "No debe estar activo cuando el enemigo hiberna")

	enemigo.despertar(500.0)
	assert_true(componente._debe_estar_activo(), "Debe reactivarse cuando el enemigo despierta")

	enemigo.free()


func test_ia_pausada_detiene_persecucion_y_captura() -> void:
	var mock_jugador := CharacterBody2D.new()
	mock_jugador.name = "personaje"
	mock_jugador.global_position = Vector2(300.0, 0.0)

	var enemigo := Enemigo.new()
	enemigo.add_to_group("modo_test")
	enemigo.hibernar_al_iniciar = false
	enemigo.objetivo = mock_jugador
	enemigo.global_position = Vector2.ZERO
	enemigo.speed = 500.0
	enemigo.velocity = Vector2(200.0, 100.0)

	var captura_emitida := [false]
	enemigo.jugador_capturado.connect(func(_pos: Vector2): captura_emitida[0] = true)

	enemigo.ia_pausada = true
	enemigo._physics_process(0.016)

	assert_eq(enemigo.velocity, Vector2.ZERO, "Con ia_pausada = true, velocity debe quedar en Vector2.ZERO")
	assert_eq(enemigo.global_position, Vector2.ZERO, "Con ia_pausada = true, el enemigo no debe desplazarse")

	enemigo._intentar_capturar(mock_jugador)
	assert_false(captura_emitida[0], "Con ia_pausada = true, no debe emitirse jugador_capturado")
	assert_false(enemigo.get("_capturado"), "Con ia_pausada = true, _capturado debe permanecer false")

	# Verificar que hibernar() y despertar() conservan ia_pausada
	enemigo.hibernar()
	assert_true(enemigo.ia_pausada, "hibernar() debe respetar ia_pausada")
	enemigo.despertar(500.0)
	assert_true(enemigo.ia_pausada, "despertar() debe respetar ia_pausada")

	# Verificar que al desactivar ia_pausada retoma la persecución
	enemigo.ia_pausada = false
	enemigo.global_position = Vector2.ZERO
	enemigo._physics_process(0.016)
	assert_true(enemigo.velocity.x > 0.0, "Al desactivar ia_pausada, el enemigo debe volver a acelerar hacia el objetivo")

	enemigo.free()
	mock_jugador.free()


func test_temporizador_oscuridad_sin_carrera() -> void:
	var enemigo := Enemigo.new()
	enemigo.add_to_group("modo_test")
	enemigo.hibernar_al_iniciar = false
	enemigo.despertar(800.0)

	enemigo.reducir_velocidad_oscuridad(0.2)
	assert_eq(enemigo.obtener_velocidad_efectiva(), 400.0, "Debe reducir la velocidad al 50% al iniciar oscuridad")

	# Avanzar 0.1s y solapar con una duración mayor (0.4s)
	enemigo._physics_process(0.1)
	enemigo.reducir_velocidad_oscuridad(0.4)

	# Al pasar 0.15s adicionales (0.25s totales, superando los 0.2s iniciales), debe seguir ralentizado
	enemigo._physics_process(0.15)
	assert_eq(enemigo.obtener_velocidad_efectiva(), 400.0, "No debe restaurar la velocidad antes de expirar la duración mayor")

	# Al agotar los 0.4s completos, debe recuperar el 100%
	enemigo._physics_process(0.3)
	assert_eq(enemigo.obtener_velocidad_efectiva(), 800.0, "Debe restaurar el 100% de velocidad al agotar el temporizador")

	enemigo.free()


func test_captura_tras_desactivar_god_mode_en_area() -> void:
	var mock_jugador := Personaje.new()
	mock_jugador.god_mode = true

	var enemigo := Enemigo.new()
	enemigo.add_to_group("modo_test")
	enemigo.hibernar_al_iniciar = false
	enemigo.objetivo = mock_jugador
	enemigo.despertar(500.0)

	var captura_emitida := [false]
	enemigo.jugador_capturado.connect(func(_pos: Vector2): captura_emitida[0] = true)

	# Entra al área con god_mode = true: no debe capturar aún, pero queda registrado
	enemigo._on_body_entered(mock_jugador)
	assert_false(captura_emitida[0], "Con god_mode = true, no debe capturar al entrar")

	# Desactiva god_mode estando dentro del área y avanza un tick de física
	mock_jugador.god_mode = false
	enemigo._physics_process(0.016)
	assert_true(captura_emitida[0], "Al desactivar god_mode dentro del área, debe capturar en el siguiente tick")
	assert_true(enemigo.get("_capturado"), "Debe marcar _capturado = true")

	enemigo.free()
	mock_jugador.free()


func test_flotacion_ciclo_vida_y_configuracion() -> void:
	var escena_enemigo := preload("res://escenas/enemigo.tscn")
	var enemigo := escena_enemigo.instantiate() as Enemigo
	enemigo.add_to_group("modo_test")
	enemigo.hibernar_al_iniciar = true
	add_child(enemigo)

	var boceto := enemigo.get_node("BocetoVisual") as Node2D
	assert_not_null(boceto, "La escena enemigo.tscn debe contener BocetoVisual")
	assert_null(enemigo.get("_tween_flotacion"), "En hibernación no debe haber tween de flotación activo")
	assert_eq(boceto.position.y, 0.0, "En hibernación BocetoVisual debe permanecer en su posición base")

	enemigo.despertar(500.0)
	var tween_activo: Tween = enemigo.get("_tween_flotacion")
	assert_not_null(tween_activo, "Al despertar con flotacion_activa = true, debe crear el tween")
	assert_true(tween_activo.is_valid(), "El tween de flotación debe ser válido al despertar")

	enemigo.flotacion_activa = false
	assert_null(enemigo.get("_tween_flotacion"), "Al desactivar flotacion_activa, el tween debe detenerse")
	assert_eq(boceto.position.y, 0.0, "Al desactivar flotacion_activa, BocetoVisual debe volver a su posición base")

	enemigo.flotacion_activa = true
	assert_not_null(enemigo.get("_tween_flotacion"), "Al reactivar flotacion_activa despierto, debe recrear el tween")

	enemigo.hibernar()
	assert_null(enemigo.get("_tween_flotacion"), "Al hibernar, el tween de flotación debe detenerse")
	assert_eq(boceto.position.y, 0.0, "Al hibernar, BocetoVisual debe restaurar su posición base")

	enemigo.free()


func test_flotacion_sin_boceto_ni_arbol_no_falla() -> void:
	var enemigo := Enemigo.new()
	enemigo.add_to_group("modo_test")
	enemigo.despertar(500.0)
	assert_null(enemigo.get("_tween_flotacion"), "Sin BocetoVisual ni árbol no debe crear tween")
	enemigo.hibernar()
	enemigo.free()
