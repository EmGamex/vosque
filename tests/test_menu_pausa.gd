@tool
class_name TestMenuPausa
extends McpTestSuite

## Pruebas unitarias e integración para MenuPausa y arquitectura de pausa en GestorDeEscenas.

func suite_name() -> String:
	return "menu_pausa"


func _crear_instancia_menu() -> MenuPausa:
	var escena: PackedScene = load("res://escenas/menu_pausa.tscn")
	var menu: MenuPausa = escena.instantiate() as MenuPausa
	return menu


func _crear_instancia_gestor() -> GestorDeEscenas:
	var escena: PackedScene = load("res://escenas/gestor_escenas.tscn")
	var gestor: GestorDeEscenas = escena.instantiate() as GestorDeEscenas
	return gestor


func test_instanciacion_y_nodos_base() -> void:
	var menu: MenuPausa = _crear_instancia_menu()
	assert_true(menu != null, "La escena menu_pausa.tscn debe instanciarse")

	menu._ready()

	assert_eq(menu.layer, 50, "MenuPausa debe operar en layer = 50")
	assert_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS, "MenuPausa debe tener process_mode = PROCESS_MODE_ALWAYS")
	assert_false(menu.visible, "MenuPausa debe iniciar invisible")

	var control: Control = menu.get_node_or_null("Control") as Control
	assert_true(control != null, "Debe existir Control en MenuPausa")
	assert_eq(control.anchors_preset, 15, "Control debe ser anchors_preset = 15")

	var fondo: ColorRect = menu.get_node_or_null("Control/Fondo") as ColorRect
	assert_true(fondo != null, "Debe existir Fondo (ColorRect)")
	assert_true(fondo.color.a > 0.5, "El fondo debe ser oscuro translúcido")

	var titulo: Label = menu.get_node_or_null("Control/Layout/Columna/Titulo") as Label
	assert_true(titulo != null, "Debe existir el título")
	assert_eq(titulo.text, "UI_PAUSA_TITULO", "El texto debe usar la clave UI_PAUSA_TITULO")

	var btn_continuar: Button = menu.get_node_or_null("Control/Layout/Columna/BotonContinuar") as Button
	var btn_reiniciar: Button = menu.get_node_or_null("Control/Layout/Columna/BotonReiniciar") as Button
	var btn_menu: Button = menu.get_node_or_null("Control/Layout/Columna/BotonMenu") as Button

	assert_true(btn_continuar != null, "Debe existir BotonContinuar")
	assert_true(btn_reiniciar != null, "Debe existir BotonReiniciar")
	assert_true(btn_menu != null, "Debe existir BotonMenu")

	menu.free()


func test_mostrar_y_ocultar() -> void:
	var menu: MenuPausa = _crear_instancia_menu()
	menu._ready()

	menu.mostrar()
	assert_true(menu.visible, "mostrar() debe volver visible el menú")
	assert_false(menu.get("_bloqueado"), "mostrar() debe resetear la bandera _bloqueado")

	var btn_continuar: Button = menu.get_node_or_null("Control/Layout/Columna/BotonContinuar") as Button
	assert_false(btn_continuar.disabled, "Los botones no deben estar deshabilitados tras mostrar()")

	menu.ocultar()
	assert_false(menu.visible, "ocultar() debe esconder el menú")

	menu.mostrar()
	menu.ocultar_inmediato()
	assert_false(menu.visible, "ocultar_inmediato() debe esconder el menú")
	assert_true(menu.get("_bloqueado"), "ocultar_inmediato() debe dejar _bloqueado = true")
	assert_true(btn_continuar.disabled, "ocultar_inmediato() debe deshabilitar botones")

	menu.free()


func test_navegacion_inputs_personaje() -> void:
	var menu: MenuPausa = _crear_instancia_menu()
	menu._ready()
	menu.mostrar()

	assert_eq(menu.get("_indice_foco"), 0, "El índice inicial de foco debe ser 0 (Continuar)")

	# 1. Navegar abajo con personaje-abajo
	menu._navegar_vertical(1)
	assert_eq(menu.get("_indice_foco"), 1, "Debe pasar al índice 1 (Reiniciar)")

	# 2. Navegar abajo de nuevo
	menu._navegar_vertical(1)
	assert_eq(menu.get("_indice_foco"), 2, "Debe pasar al índice 2 (Menú Principal)")

	# 3. Navegación cíclica abajo
	menu._navegar_vertical(1)
	assert_eq(menu.get("_indice_foco"), 0, "Debe volver cíclicamente al índice 0 (Continuar)")

	# 4. Navegación cíclica arriba con personaje-arriba
	menu._navegar_vertical(-1)
	assert_eq(menu.get("_indice_foco"), 2, "Debe ir cíclicamente al índice 2 (Menú Principal)")

	# 5. Confirmar opción con personaje-salto
	var emitio_menu: Array = [false]
	menu.menu_solicitado.connect(func(): emitio_menu[0] = true)
	menu._activar_boton_actual()
	assert_true(emitio_menu[0], "Al activar la opción actual debe dispararse la señal del botón enfocado")

	menu.free()


func test_anti_salto_fantasma_personaje() -> void:
	var escena_personaje: PackedScene = load("res://escenas/personaje.tscn")
	assert_true(escena_personaje != null, "La escena personaje.tscn debe existir")
	var personaje: Personaje = escena_personaje.instantiate() as Personaje
	assert_true(personaje != null, "Debe instanciarse Personaje")

	personaje._ready()
	assert_eq(personaje.estado_actual, Personaje.Estado.REPOSO)
	assert_eq(personaje.stamina, 100.0)

	# Simular consumo y despausa
	personaje.consumir_buffer_salto()
	assert_true(personaje.get("_bloquear_salto_un_frame"), "consumir_buffer_salto() debe activar la bandera")

	# Simular intento de salto en el primer fotograma tras despausar
	# (Incluso si Input estuviera reportando just_pressed, la bandera lo neutraliza)
	personaje._physics_process_logica(0.016)

	assert_eq(personaje.estado_actual, Personaje.Estado.REPOSO, "El personaje no debe saltar en el primer frame tras reanudar")
	assert_eq(personaje.stamina, 100.0, "La estamina debe permanecer intacta en 100.0")
	assert_false(personaje.get("_bloquear_salto_un_frame"), "La bandera debe resetearse tras el frame")

	personaje.free()


func test_senales_menu_pausa() -> void:
	var menu: MenuPausa = _crear_instancia_menu()
	menu._ready()

	var emitio_continuar: Array = [false]
	var emitio_reiniciar: Array = [false]
	var emitio_menu: Array = [false]

	menu.continuar_solicitado.connect(func(): emitio_continuar[0] = true)
	menu.reiniciar_solicitado.connect(func(): emitio_reiniciar[0] = true)
	menu.menu_solicitado.connect(func(): emitio_menu[0] = true)

	# 1. Probar continuar
	menu.mostrar()
	menu._on_continuar_pulsado()
	assert_true(emitio_continuar[0], "Debe emitirse continuar_solicitado")
	assert_true(menu.get("_bloqueado"), "Debe activarse _bloqueado tras pulsar")

	# Doble pulsación bloqueada
	emitio_continuar[0] = false
	menu._on_continuar_pulsado()
	assert_false(emitio_continuar[0], "No debe emitirse una segunda vez mientras esté bloqueado")

	# 2. Probar reiniciar
	menu.mostrar()
	menu._on_reiniciar_pulsado()
	assert_true(emitio_reiniciar[0], "Debe emitirse reiniciar_solicitado")

	# 3. Probar menu
	menu.mostrar()
	menu._on_menu_pulsado()
	assert_true(emitio_menu[0], "Debe emitirse menu_solicitado")

	menu.free()


func test_supresion_audio_foco_inicial() -> void:
	var menu: MenuPausa = _crear_instancia_menu()
	menu._ready()

	menu.mostrar()
	assert_true(menu.get("_silenciar_foco_inicial"))

	menu._on_boton_enfocado(0)
	assert_false(menu.get("_silenciar_foco_inicial"))

	menu._on_boton_enfocado(1)
	assert_false(menu.get("_silenciar_foco_inicial"))

	menu.mostrar()
	assert_true(menu.get("_silenciar_foco_inicial"))
	menu.ocultar()
	assert_false(menu.get("_silenciar_foco_inicial"))

	menu.free()


func test_gestor_puede_pausar() -> void:
	var gestor: GestorDeEscenas = _crear_instancia_gestor()
	gestor._ready()

	# En menú principal no debe poder pausar
	assert_false(gestor.puede_pausar(), "No debe poder pausar en RUTA_MENU")

	# Simular cambio a RUTA_JUEGO sin instancia activa en _pantallas
	gestor.set("_ruta_actual", "res://escenas/inexistente.tscn")
	assert_false(gestor.puede_pausar(), "No debe pausar si la ruta no es RUTA_JUEGO")

	# Activar juego
	gestor._activar(GestorDeEscenas.RUTA_JUEGO)
	assert_true(gestor.puede_pausar(), "Debe poder pausar en RUTA_JUEGO activa")

	# Si está cambiando (fundido en curso), no debe pausar
	gestor.set("_cambiando", true)
	assert_false(gestor.puede_pausar(), "No debe pausar si _cambiando es true")
	gestor.set("_cambiando", false)

	# Si enemigo capturó al jugador, no debe pausar
	var contenedor: Node = gestor.get_node_or_null("Contenedor")
	var maain_nodo: Node = contenedor.get_node_or_null("Maain")
	if maain_nodo != null:
		var enemigo: Node = maain_nodo.get_node_or_null("Enemigo")
		if enemigo != null:
			enemigo.set("_capturado", true)
			assert_false(gestor.puede_pausar(), "No debe pausar si enemigo capturó al jugador")
			enemigo.set("_capturado", false)

	gestor.free()


func test_gestor_pausar_y_reanudar() -> void:
	var gestor: GestorDeEscenas = _crear_instancia_gestor()
	gestor._ready()
	gestor._activar(GestorDeEscenas.RUTA_JUEGO)

	var menu_pausa: MenuPausa = gestor.get_node_or_null("MenuPausa") as MenuPausa
	assert_true(menu_pausa != null, "GestorDeEscenas debe tener un nodo MenuPausa hijo")

	# Pausar
	gestor.pausar()
	assert_true(gestor.get("_pausado"), "_pausado debe ser true")
	assert_true(menu_pausa.visible, "MenuPausa debe ser visible")

	# Reanudar
	gestor.reanudar()
	assert_false(gestor.get("_pausado"), "_pausado debe ser false")
	assert_false(menu_pausa.visible, "MenuPausa debe quedar oculto")

	gestor.free()


func test_limpieza_pausa_en_transicion() -> void:
	var gestor: GestorDeEscenas = _crear_instancia_gestor()
	gestor._ready()
	gestor._activar(GestorDeEscenas.RUTA_JUEGO)

	var menu_pausa: MenuPausa = gestor.get_node_or_null("MenuPausa") as MenuPausa

	gestor.pausar()
	assert_true(gestor.get("_pausado"))
	assert_true(menu_pausa.visible)

	gestor._limpiar_pausa_forzada()
	assert_false(gestor.get("_pausado"), "_pausado debe restaurarse a false")
	assert_false(menu_pausa.visible, "MenuPausa debe quedar oculto tras limpieza forzada")

	gestor.free()


func test_subarbol_juego_pausable() -> void:
	var gestor: GestorDeEscenas = _crear_instancia_gestor()
	gestor._ready()

	var contenedor: Node = gestor.get_node_or_null("Contenedor")
	var maain_nodo: Node = contenedor.get_node_or_null("Maain")

	# 1. En Menú: Maain desactivado
	gestor._activar(GestorDeEscenas.RUTA_MENU)
	assert_eq(maain_nodo.process_mode, Node.PROCESS_MODE_DISABLED)

	# 2. En Juego: Maain pasa a PROCESS_MODE_PAUSABLE
	gestor._activar(GestorDeEscenas.RUTA_JUEGO)
	assert_eq(maain_nodo.process_mode, Node.PROCESS_MODE_PAUSABLE, "Maain debe ser PROCESS_MODE_PAUSABLE durante la partida")

	gestor.free()


func test_animacion_intro_al_mostrar_y_ocultar() -> void:
	var menu: MenuPausa = _crear_instancia_menu()
	menu._ready()

	var anim: AnimationPlayer = menu.get_node_or_null("AnimationPlayer") as AnimationPlayer
	assert_true(anim != null, "MenuPausa debe tener un AnimationPlayer hijo")
	assert_true(anim.has_animation(MenuPausa.ANIM_INTRO), "AnimationPlayer debe contener la animación 'intro'")

	var cierres_emitidos: Array = [0]
	menu.cierre_completado.connect(func(): cierres_emitidos[0] += 1)

	# 1. Al mostrar, reproduce "intro" hacia adelante
	menu.mostrar()
	assert_eq(anim.current_animation, MenuPausa.ANIM_INTRO, "mostrar() debe reproducir 'intro'")
	assert_true(anim.get_playing_speed() > 0.0, "mostrar() debe reproducir 'intro' hacia adelante")
	assert_false(menu.get("_cerrando"), "mostrar() debe mantener _cerrando = false")

	# Si termina la animación de apertura (_cerrando == false), no oculta ni emite cierre_completado
	menu._on_animation_finished(MenuPausa.ANIM_INTRO)
	assert_true(menu.visible, "Finalizar la animación de apertura no debe ocultar el menú")
	assert_eq(cierres_emitidos[0], 0, "Finalizar apertura no debe emitir cierre_completado")

	# 2. Al ocultar, reproduce "intro" en reversa
	menu.ocultar()
	assert_eq(anim.current_animation, MenuPausa.ANIM_INTRO, "ocultar() debe reproducir 'intro'")
	assert_true(anim.get_playing_speed() < 0.0, "ocultar() debe reproducir 'intro' en reversa")
	assert_eq(cierres_emitidos[0], 1, "Fuera del árbol debe emitir cierre_completado al cerrar")

	# 3. Simulación de cierre animado dentro del árbol
	menu.mostrar()
	menu.set("_cerrando", true)
	menu._on_animation_finished(MenuPausa.ANIM_INTRO)
	assert_false(menu.visible, "Al finalizar el cierre animado debe ocultarse el menú")
	assert_false(menu.get("_cerrando"), "_cerrando debe volver a false al completar el cierre")
	assert_eq(cierres_emitidos[0], 2, "Al completar el cierre animado debe emitir cierre_completado")

	# 4. ocultar_inmediato() detiene la animación y resetea _cerrando sin emitir cierre_completado
	menu.mostrar()
	menu.set("_cerrando", true)
	menu.ocultar_inmediato()
	assert_false(anim.is_playing(), "ocultar_inmediato() debe detener el AnimationPlayer")
	assert_false(menu.get("_cerrando"), "ocultar_inmediato() debe resetear _cerrando")
	assert_eq(cierres_emitidos[0], 2, "ocultar_inmediato() no debe emitir cierre_completado")

	menu.free()
