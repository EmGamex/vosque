@tool
class_name TestTraduccionI18n
extends McpTestSuite

## Pruebas automatizadas para el sistema de localización Español / Inglés (i18n).

const CLAVES_REQUERIDAS: Array[String] = [
	"UI_MENU_PRESIONA_ENTER",
	"UI_MENU_OPCIONES",
	"UI_MENU_JUGAR",
	"UI_MENU_CREDITOS",
	"UI_OPCIONES_TITULO",
	"UI_OPCIONES_MASTER",
	"UI_OPCIONES_MUSICA",
	"UI_OPCIONES_SFX",
	"UI_OPCIONES_PANTALLA",
	"UI_OPCIONES_IDIOMA",
	"UI_OPCIONES_RESTABLECER",
	"UI_VOLVER_MENU",
	"UI_CREDITOS_TITULO",
	"UI_CREDITOS_ROL_DESARROLLO",
	"UI_CREDITOS_ROL_ASSETS",
	"UI_CREDITOS_ROL_MUSICA",
	"UI_CREDITOS_DETALLE_MUSICA",
	"UI_CREDITOS_ROL_SFX",
	"UI_CREDITOS_DETALLE_SFX",
	"UI_CREDITOS_ROL_MOTOR",
	"UI_CREDITOS_ROL_LICENCIA",
	"UI_CREDITOS_DETALLE_LICENCIA",
	"UI_PAUSA_TITULO",
	"UI_PAUSA_CONTINUAR",
	"UI_PAUSA_REINICIAR",
	"UI_PAUSA_MENU",
	"UI_GAMEOVER_TITULO",
	"UI_GAMEOVER_PAGINAS",
	"UI_GAMEOVER_RECORD",
	"UI_GAMEOVER_NUEVO_RECORD",
	"UI_GAMEOVER_REINTENTAR",
	"UI_GAMEOVER_MENU",
	"UI_TUTORIAL_ORIENTAR",
	"UI_TUTORIAL_TECLA_ESPACIO",
	"UI_TUTORIAL_SALTAR",
	"UI_TUTORIAL_TECLA_DOBLE_ESPACIO",
	"UI_TUTORIAL_PLANCHA",
	"UI_TUTORIAL_CORRER",
]


func suite_name() -> String:
	return "traduccion_i18n"


func test_catalogo_claves_es_y_en() -> void:
	var locale_previo: String = TranslationServer.get_locale()
	for ruta_tr in ["res://recursos/i18n/traducciones.es.translation", "res://recursos/i18n/traducciones.en.translation"]:
		if ResourceLoader.exists(ruta_tr):
			var tr_res := load(ruta_tr) as Translation
			if tr_res != null:
				TranslationServer.add_translation(tr_res)

	for locale in ["es", "en"]:
		TranslationServer.set_locale(locale)
		for clave in CLAVES_REQUERIDAS:
			var traducido: String = TranslationServer.translate(clave)
			assert_ne(traducido, clave, "La clave '%s' debe tener traducción en '%s'" % [clave, locale])
			assert_false(traducido.is_empty(), "La traducción de '%s' en '%s' no debe estar vacía" % [clave, locale])

	TranslationServer.set_locale(locale_previo)


func test_normalizacion_idioma_sistema() -> void:
	var gestor_script := load("res://scripts/core/gestor_persistencia.gd")
	var gestor = gestor_script.new()

	assert_eq(gestor.normalizar_codigo_idioma("es"), "es")
	assert_eq(gestor.normalizar_codigo_idioma("es_MX"), "es")
	assert_eq(gestor.normalizar_codigo_idioma("ES-419"), "es")
	assert_eq(gestor.normalizar_codigo_idioma("en"), "en")
	assert_eq(gestor.normalizar_codigo_idioma("en_US"), "en")
	assert_eq(gestor.normalizar_codigo_idioma("fr_FR"), "en")
	assert_eq(gestor.normalizar_codigo_idioma(""), "en")

	gestor.free()


func test_persistencia_y_restablecimiento_idioma() -> void:
	var locale_previo: String = TranslationServer.get_locale()
	var gestor_script := load("res://scripts/core/gestor_persistencia.gd")
	var gestor = gestor_script.new()
	gestor.ruta_config = "user://test_config_i18n.cfg"

	if FileAccess.file_exists(gestor.ruta_config):
		DirAccess.remove_absolute(gestor.ruta_config)

	gestor.guardar_idioma_usuario("en")
	assert_eq(gestor.obtener_idioma_actual(), "en", "Debe persistir el idioma manual 'en'")
	assert_eq(TranslationServer.get_locale(), "en", "TranslationServer debe cambiar a 'en'")

	gestor.guardar_idioma_usuario("es")
	assert_eq(gestor.obtener_idioma_actual(), "es", "Debe persistir el idioma manual 'es'")
	assert_eq(TranslationServer.get_locale(), "es", "TranslationServer debe cambiar a 'es'")

	var auto_idioma: String = gestor.restablecer_idioma_predeterminado()
	assert_eq(auto_idioma, gestor.detectar_idioma_sistema(), "Restablecer debe volver al idioma autodetectado")

	if FileAccess.file_exists(gestor.ruta_config):
		DirAccess.remove_absolute(gestor.ruta_config)
	gestor.free()
	TranslationServer.set_locale(locale_previo)
