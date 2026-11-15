extends Node

## Shared game state and data contract for Odisea Orbital.
## Acts as the single communication bus between Hangar, Nave, Misiones, and UI.

const LocalizationScript := preload("res://autoload/Localization.gd")

# Señales globales para desacoplar UI y Físicas
signal stats_actualizados
signal alerta_mision(mensaje: String, tipo: String) # tipo: "info", "warning", "danger"
signal mision_finalizada(exito: bool, resumen: Dictionary)
signal idioma_cambiado(nuevo_idioma: String)
signal modo_piloto_cambiado(nuevo_modo: String)
signal settings_cambiados

var idioma: String = "es" # "es" o "en"
var modo_piloto: String = "manual" # "manual" o "auto"
var settings: Dictionary = {
	"volumen_master": 0.85,
	"volumen_sfx": 0.90,
	"vibracion": true,
	"escala_hud": 1.0,
	"camara_invertida": false,
	"reducir_movimiento": false
}
var historial_rangos: Dictionary = {}
var ciencia_acumulada: int = 0
const SETTINGS_PATH := "user://settings.cfg"
const BLUEPRINTS_PATH := "user://blueprints.json"

const SCENE_SELECTOR := "res://scenes/ui/SelectorMision.tscn"
const SCENE_HANGAR := "res://scenes/hangar/Hangar3D.tscn"
const SCENE_REPORTE := "res://scenes/ui/ReporteFinal.tscn"

# Definición de las 5 misiones del proyecto
const MISIONES_CONFIG: Dictionary = {
	"luna": {
		"numero": 1,
		"nombre": "Alunizaje Clásico",
		"subtitulo": "Cara visible de la Luna",
		"presupuesto_max": 10000,
		"masa_maxima": 2500.0,
		"gravedad": 1.62,
		"velocidad_aterrizaje_max": 5.0,
		"descripcion": "Equilibra empuje, combustible y patas de aterrizaje resistentes para descender a < 5.0 m/s sin atmósfera.",
		"escena": "res://scenes/misiones/MisionLuna.tscn",
		"habilitada": true
	},
	"lado_oscuro": {
		"numero": 2,
		"nombre": "El Lado Oscuro",
		"subtitulo": "Cara oculta de la Luna",
		"presupuesto_max": 12000,
		"masa_maxima": 2800.0,
		"gravedad": 1.62,
		"velocidad_aterrizaje_max": 5.0,
		"descripcion": "Equipa un satélite repetidor para soltar en órbita o baterías extra para cruzar la zona ciega.",
		"escena": "res://scenes/misiones/MisionOscuro.tscn",
		"habilitada": true
	},
	"sol": {
		"numero": 3,
		"nombre": "Sonda al Sol",
		"subtitulo": "Estilo Parker Probe",
		"presupuesto_max": 13000,
		"masa_maxima": 2400.0,
		"gravedad": 0.5,
		"temp_critica": 1000.0,
		"descripcion": "Escudo térmico frontal obligatorio y radiadores para resistir radiación solar extrema.",
		"escena": "res://scenes/misiones/MisionSol.tscn",
		"habilitada": true
	},
	"marte": {
		"numero": 4,
		"nombre": "Descenso en Marte",
		"subtitulo": "Atmósfera y Latencia",
		"presupuesto_max": 13500,
		"masa_maxima": 3000.0,
		"gravedad": 3.71,
		"velocidad_aterrizaje_max": 5.0,
		"latencia_base": 1.5,
		"descripcion": "Entrada atmosférica con paracaídas supersónico, escudo térmico y latencia de comunicaciones de 1.5 s (reducida con Computadora de Vuelo).",
		"escena": "res://scenes/misiones/MisionMarte.tscn",
		"habilitada": true
	},
	"iss": {
		"numero": 5,
		"nombre": "Ensamblaje ISS",
		"subtitulo": "Estación en Órbita (0G)",
		"presupuesto_max": 14000,
		"masa_maxima": 3400.0,
		"gravedad": 0.0,
		"velocidad_acoplamiento_max": 0.5,
		"fases_iss": ["energia", "habitacion", "laboratorio"],
		"descripcion": "Construye módulos de la estación por fases (Energía, Habitación, Laboratorio) y acopla a < 0.5 m/s en gravedad cero.",
		"escena": "res://scenes/misiones/MisionISS.tscn",
		"habilitada": true
	}
}

# Configuración de la misión seleccionada
var mision_actual: String = "luna" # "luna", "lado_oscuro", "sol", "marte", "iss"
var presupuesto_max: int = 10000
var masa_maxima: float = 2500.0

# Catálogo base de piezas
# Tipos: "nucleo", "motor", "tanque", "panel_solar", "bateria", "escudo_termico", "radiador", "antena", "sensor", "paracaidas", "avionica", "repetidor", "modulo_iss", "aterrizaje"
var catalogo_piezas: Dictionary = {
	"nucleo_comando": {
		"nombre": "Núcleo de Comando",
		"tipo": "nucleo",
		"costo": 1000,
		"masa": 450.0,
		"capacidad_bat": 60.0,
		"energia": 5.0,
		"ciencia": 0,
		"descripcion": "Módulo central presurizado con aviónica y puerto de control."
	},
	"motor_quimico": {
		"nombre": "Motor Químico",
		"tipo": "motor",
		"costo": 1500,
		"masa": 400.0,
		"empuje": 1200.0,
		"consumo_comb": 15.0,
		"energia": 0.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"descripcion": "Alto empuje para maniobras rápidas y descenso planetario."
	},
	"motor_ionico": {
		"nombre": "Motor Iónico",
		"tipo": "motor",
		"costo": 2500,
		"masa": 200.0,
		"empuje": 350.0,
		"consumo_comb": 2.0,
		"energia": -25.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"descripcion": "Muy eficiente en combustible, pero exige alta generación eléctrica."
	},
	"rcs_fino": {
		"nombre": "Propulsores RCS Finos",
		"tipo": "motor",
		"costo": 1200,
		"masa": 140.0,
		"empuje": 260.0,
		"empuje_fino": 90.0,
		"consumo_comb": 1.5,
		"energia": -5.0,
		"ciencia": 0,
		"es_rcs_fino": true,
		"descripcion": "Micro-propulsores de precisión para acoplamiento orbital (< 0.5 m/s)."
	},
	"tanque_std": {
		"nombre": "Tanque Combustible",
		"tipo": "tanque",
		"costo": 800,
		"masa": 500.0,
		"capacidad_comb": 100.0,
		"energia": 0.0,
		"ciencia": 0,
		"descripcion": "Reserva estándar de propelente para motores y RCS."
	},
	"panel_solar": {
		"nombre": "Panel Solar",
		"tipo": "panel_solar",
		"costo": 1000,
		"masa": 120.0,
		"energia": 40.0,
		"ciencia": 0,
		"descripcion": "Genera energía continua mientras haya iluminación solar."
	},
	"bateria_li": {
		"nombre": "Batería Litio",
		"tipo": "bateria",
		"costo": 900,
		"masa": 180.0,
		"capacidad_bat": 100.0,
		"energia": 0.0,
		"ciencia": 0,
		"descripcion": "Aumenta la capacidad total de almacenamiento eléctrico."
	},
	"escudo_carbono": {
		"nombre": "Escudo Térmico",
		"tipo": "escudo_termico",
		"costo": 2000,
		"masa": 350.0,
		"resistencia_calor": 100.0,
		"energia": 0.0,
		"ciencia": 0,
		"descripcion": "Protege la nave contra radiación extrema y reentrada."
	},
	"espectrometro": {
		"nombre": "Espectrómetro",
		"tipo": "sensor",
		"costo": 1800,
		"masa": 150.0,
		"energia": -15.0,
		"ciencia": 50,
		"descripcion": "Instrumento científico de alto valor para recolección orbital."
	},
	"satelite_rep": {
		"nombre": "Satélite Repetidor",
		"tipo": "repetidor",
		"costo": 2200,
		"masa": 300.0,
		"energia": -5.0,
		"ciencia": 20,
		"descripcion": "Mantiene enlace de telemetría en órbita oculta."
	},
	"modulo_iss_energia": {
		"nombre": "Módulo ISS: Energía",
		"tipo": "modulo_iss",
		"fase_iss": "energia",
		"costo": 1600,
		"masa": 380.0,
		"energia": 60.0,
		"ciencia": 40,
		"descripcion": "Armazón solar principal para alimentar la Estación Espacial."
	},
	"modulo_iss_habitacion": {
		"nombre": "Módulo ISS: Habitación",
		"tipo": "modulo_iss",
		"fase_iss": "habitacion",
		"costo": 1800,
		"masa": 420.0,
		"energia": -10.0,
		"ciencia": 50,
		"descripcion": "Módulo presurizado habitable para la tripulación orbital."
	},
	"modulo_iss_laboratorio": {
		"nombre": "Módulo ISS: Laboratorio",
		"tipo": "modulo_iss",
		"fase_iss": "laboratorio",
		"costo": 2100,
		"masa": 450.0,
		"energia": -15.0,
		"ciencia": 80,
		"descripcion": "Laboratorio de microgravedad para experimentos científicos."
	},
	"patas_aterrizaje": {
		"nombre": "Patas de Aterrizaje",
		"tipo": "aterrizaje",
		"costo": 900,
		"masa": 220.0,
		"amortiguacion": 5.0,
		"energia": 0.0,
		"ciencia": 10,
		"descripcion": "Tren telescópico que absorbe impactos verticales hasta 5.0 m/s en superficie."
	},
	"radiador_termico": {
		"nombre": "Radiador Térmico",
		"tipo": "radiador",
		"costo": 1100,
		"masa": 140.0,
		"enfriamiento": 28.0,
		"energia": -5.0,
		"ciencia": 0,
		"descripcion": "Aletas disipadoras que expulsan calor extremo hacia el espacio profundo."
	},
	"paracaidas_supersonico": {
		"nombre": "Paracaídas Supersónico",
		"tipo": "paracaidas",
		"costo": 1400,
		"masa": 160.0,
		"frenado_aero": 18.0,
		"energia": 0.0,
		"ciencia": 15,
		"descripcion": "Canopia de entrada atmosférica que frena drásticamente el descenso en Marte al desplegarse ([P])."
	},
	"computadora_vuelo": {
		"nombre": "Computadora de Vuelo",
		"tipo": "avionica",
		"costo": 2000,
		"masa": 120.0,
		"reduccion_lag": 1.0,
		"estabilizacion": 0.55,
		"energia": -8.0,
		"ciencia": 25,
		"descripcion": "Aviónica predictiva autónoma que reduce el Input Lag Tierra-Marte de 1.5 s a 0.5 s y atenúa turbulencias."
	}
}

# Configuración de la nave armada en el Hangar
# Formato de cada elemento: { "id_pieza": String, "grid_pos": Vector2i }
var piezas_instaladas: Array[Dictionary] = []

# Variables en tiempo real durante el vuelo (leídas por el HUD, escritas por Nave/Misión)
var telemetria: Dictionary = {
	"costo_total": 0,
	"masa_total": 0.0,
	"centro_masa_offset": Vector2.ZERO,
	"combustible": 100.0,
	"combustible_max": 100.0,
	"energia": 100.0,
	"energia_max": 100.0,
	"temperatura": 20.0, # En grados C; > 1000 peligro crítico
	"senal_tierra": 100.0, # 0.0 a 100.0 %
	"iluminacion_solar": 1.0, # 1.0 luz directa, 0.0 eclipse/sombra lunar
	"velocidad": Vector2.ZERO,
	"altitud": 0.0,
	"ciencia_obtenida": 0,
	"decisiones_log": [] # Registro de eventos para el reporte final
}

# Estado adicional para seguimiento del reporte y progreso ISS
var ultimo_resumen: Dictionary = {}
var iss_progreso: Dictionary = {
	"fase_actual": 0,
	"fases_completadas": [],
	"estacion_masa": 1200.0,
	"estacion_centro_masa": Vector2.ZERO,
	"modo_fino_activo": false,
	"distancia_puerto": 0.0,
	"velocidad_relativa": 0.0,
	"puerto_direccion": Vector2.RIGHT
}
var luna_progreso: Dictionary = {
	"zona_objetivo": Vector2.ZERO,
	"distancia_zona": 0.0,
	"zona_direccion": Vector2.DOWN,
	"patas_equipadas": false,
	"patas_intactas": true,
	"velocidad_impacto_final": 0.0,
	"aterrizado": false
}
var oscuro_progreso: Dictionary = {
	"repetidor_equipado": false,
	"repetidor_desplegado": false,
	"repetidor_en_linea_vista": false,
	"en_sombra": false,
	"en_apagon": false,
	"tiempo_apagon": 0.0,
	"zona_objetivo": Vector2(13.0, 0.0),
	"distancia_zona": 0.0,
	"zona_direccion": Vector2.RIGHT
}
var sol_progreso: Dictionary = {
	"escudo_frontal": false,
	"tiene_radiador": false,
	"tiene_espectrometro": false,
	"espectrometro_lado": 0,
	"enfriamiento_total": 0.0,
	"piezas_fragiles": 0,
	"radiacion_actual": 0.0,
	"flujo_neto": 0.0,
	"escudo_alineado": true,
	"escaneo_activo": false,
	"escaneo_progreso": 0.0,
	"temp_pico": 20.0,
	"distancia_sol": 30.0
}
var marte_progreso: Dictionary = {
	"tiene_paracaidas": false,
	"frenado_aero_total": 0.0,
	"paracaidas_desplegado": false,
	"despliegue_pendiente": false,
	"despliegue_timer": 0.0,
	"tiene_computadora": false,
	"tiene_escudo": false,
	"estabilizacion_avionica": 0.0,
	"latencia_seg": 1.5,
	"comandos_en_cola": 0,
	"densidad_atm": 0.0,
	"turbulencia_actual": 0.0,
	"temp_pico": 20.0,
	"aterrizado": false
}


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		cargar_settings()
	configurar_mision("iss")


func seleccionar_mision(id_mision: String) -> void:
	configurar_mision(id_mision)


func configurar_mision(id_mision: String) -> void:
	if not MISIONES_CONFIG.has(id_mision):
		push_warning("Misión desconocida: %s" % id_mision)
		return
	mision_actual = id_mision
	var cfg: Dictionary = MISIONES_CONFIG[id_mision]
	presupuesto_max = int(cfg.get("presupuesto_max", 10000))
	masa_maxima = float(cfg.get("masa_maxima", 2500.0))
	recalcular_stats()


func obtener_config_mision_actual() -> Dictionary:
	return MISIONES_CONFIG.get(mision_actual, MISIONES_CONFIG["iss"])


func tr_ui(key: String, args: Array = []) -> String:
	return LocalizationScript.tr_key(idioma, key, args)


func tr_es_en(es_text: String, en_text: String) -> String:
	return LocalizationScript.select(idioma, es_text, en_text)


func obtener_texto_mision(id_mision: String, campo: String) -> String:
	var cfg: Dictionary = MISIONES_CONFIG.get(id_mision, {})
	return LocalizationScript.mission_text(idioma, id_mision, campo, str(cfg.get(campo, "")))


func obtener_texto_pieza(id_pieza: String, campo: String) -> String:
	var datos: Dictionary = catalogo_piezas.get(id_pieza, {})
	return LocalizationScript.part_text(idioma, id_pieza, campo, str(datos.get(campo, "")))


func obtener_nombre_categoria(cat_id: String) -> String:
	return LocalizationScript.cat_label(idioma, cat_id)


func obtener_texto_slot(slot_key: String, corto: bool = false) -> String:
	return LocalizationScript.slot_label(idioma, slot_key, corto)


func establecer_idioma(nuevo_idioma: String) -> void:
	var limpio := "en" if nuevo_idioma == "en" else "es"
	if idioma == limpio:
		return
	idioma = limpio
	if DisplayServer.get_name() != "headless":
		guardar_settings()
	idioma_cambiado.emit(idioma)
	stats_actualizados.emit()


func alternar_idioma() -> String:
	establecer_idioma("en" if idioma == "es" else "es")
	return idioma


func establecer_modo_piloto(nuevo_modo: String) -> void:
	var limpio := "auto" if nuevo_modo == "auto" else "manual"
	if modo_piloto == limpio:
		return
	modo_piloto = limpio
	modo_piloto_cambiado.emit(modo_piloto)
	stats_actualizados.emit()


func alternar_modo_piloto() -> String:
	establecer_modo_piloto("auto" if modo_piloto == "manual" else "manual")
	return modo_piloto


func es_modo_automatico() -> bool:
	return modo_piloto == "auto"


func cargar_preset_iss() -> void:
	establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "modulo_iss_energia", "grid_pos": Vector2i(0, 1)},
		{"id_pieza": "rcs_fino", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0)},
		{"id_pieza": "modulo_iss_habitacion", "grid_pos": Vector2i(1, 0)},
		{"id_pieza": "panel_solar", "grid_pos": Vector2i(1, 1)}
	])


func cargar_preset_luna() -> void:
	establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1)},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1)},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1)},
		{"id_pieza": "panel_solar", "grid_pos": Vector2i(-1, 0)},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 0)}
	])


func cargar_preset_lado_oscuro() -> void:
	establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1)},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1)},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1)},
		{"id_pieza": "satelite_rep", "grid_pos": Vector2i(-1, 0)},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 0)},
		{"id_pieza": "panel_solar", "grid_pos": Vector2i(1, 1)}
	])


func cargar_preset_sol() -> void:
	establecer_piezas([
		{"id_pieza": "escudo_carbono", "grid_pos": Vector2i(0, 1)},
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0)},
		{"id_pieza": "espectrometro", "grid_pos": Vector2i(1, 0)},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 1)},
		{"id_pieza": "radiador_termico", "grid_pos": Vector2i(-1, -1)},
		{"id_pieza": "radiador_termico", "grid_pos": Vector2i(1, -1)}
	])


func cargar_preset_marte() -> void:
	establecer_piezas([
		{"id_pieza": "paracaidas_supersonico", "grid_pos": Vector2i(0, 1)},
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1)},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0)},
		{"id_pieza": "escudo_carbono", "grid_pos": Vector2i(1, 0)},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(-1, 1)},
		{"id_pieza": "computadora_vuelo", "grid_pos": Vector2i(1, 1)}
	])


func establecer_piezas(nuevas: Array) -> void:
	piezas_instaladas.clear()
	for item in nuevas:
		if item is Dictionary:
			piezas_instaladas.append(item)
	recalcular_stats()


func calcular_estadisticas_nave(piezas: Array[Dictionary] = piezas_instaladas) -> Dictionary:
	var costo_total: int = 0
	var masa_total: float = 0.0
	var momento_ponderado := Vector2.ZERO
	var combustible_max: float = 0.0
	var energia_max: float = 50.0 # Reserva base del chasis
	var balance_energetico: float = 0.0
	var empuje_total: float = 0.0
	var ciencia_potencial: int = 0
	var tiene_nucleo: bool = false
	var tiene_motor: bool = false
	var tiene_rcs_fino: bool = false
	var patas_count: int = 0
	var repetidor_count: int = 0
	var radiador_count: int = 0
	var enfriamiento_total: float = 0.0
	var tiene_escudo_frontal: bool = false
	var tiene_escudo: bool = false
	var paracaidas_count: int = 0
	var frenado_aero_total: float = 0.0
	var computadora_count: int = 0
	var reduccion_lag_total: float = 0.0
	var estabilizacion_avionica: float = 0.0
	var tiene_espectrometro: bool = false
	var espectrometro_lado: int = 0
	var piezas_fragiles: int = 0
	var modulos_iss: Array[String] = []
	var errores: Array[String] = []

	for item in piezas:
		var id_pieza: String = str(item.get("id_pieza", ""))
		if not catalogo_piezas.has(id_pieza):
			continue
		var datos: Dictionary = catalogo_piezas[id_pieza]
		var masa_pieza: float = float(datos.get("masa", 0.0))
		var grid_pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)

		costo_total += int(datos.get("costo", 0))
		masa_total += masa_pieza
		momento_ponderado += Vector2(grid_pos.x, grid_pos.y) * masa_pieza
		combustible_max += float(datos.get("capacidad_comb", 0.0))
		energia_max += float(datos.get("capacidad_bat", 0.0))
		balance_energetico += float(datos.get("energia", 0.0))
		empuje_total += float(datos.get("empuje", 0.0))
		ciencia_potencial += int(datos.get("ciencia", 0))

		var tipo: String = str(datos.get("tipo", ""))
		if tipo == "nucleo":
			tiene_nucleo = true
		elif tipo == "motor":
			tiene_motor = true
			if bool(datos.get("es_rcs_fino", false)):
				tiene_rcs_fino = true
		elif tipo == "aterrizaje":
			patas_count += 1
		elif tipo == "repetidor":
			repetidor_count += 1
			piezas_fragiles += 1
		elif tipo == "panel_solar":
			piezas_fragiles += 1
		elif tipo == "escudo_termico":
			tiene_escudo = true
			if grid_pos == Vector2i(0, 1):
				tiene_escudo_frontal = true
		elif tipo == "paracaidas":
			paracaidas_count += 1
			frenado_aero_total += float(datos.get("frenado_aero", 0.0))
		elif tipo == "avionica":
			computadora_count += 1
			reduccion_lag_total += float(datos.get("reduccion_lag", 0.0))
			estabilizacion_avionica = maxf(estabilizacion_avionica, float(datos.get("estabilizacion", 0.0)))
		elif tipo == "radiador":
			radiador_count += 1
			enfriamiento_total += float(datos.get("enfriamiento", 0.0))
		elif id_pieza == "espectrometro":
			tiene_espectrometro = true
			if espectrometro_lado == 0:
				espectrometro_lado = grid_pos.x
		elif tipo == "modulo_iss":
			var fase: String = str(datos.get("fase_iss", ""))
			if fase != "" and not modulos_iss.has(fase):
				modulos_iss.append(fase)

	var tiene_patas: bool = patas_count > 0
	var tiene_repetidor: bool = repetidor_count > 0
	var tiene_radiador: bool = radiador_count > 0
	var tiene_paracaidas: bool = paracaidas_count > 0
	var tiene_computadora: bool = computadora_count > 0
	var latencia_base: float = float(obtener_config_mision_actual().get("latencia_base", 0.0))
	var latencia_entrada_seg: float = 0.0
	if mision_actual == "marte" or latencia_base > 0.0:
		latencia_entrada_seg = maxf(0.35, (latencia_base if latencia_base > 0.0 else 1.5) - reduccion_lag_total)
	var grav_actual: float = float(obtener_config_mision_actual().get("gravedad", 0.0))
	var twr_mision: float = 0.0
	if grav_actual > 0.0 and masa_total > 0.0:
		twr_mision = (empuje_total * 4.8) / (masa_total * grav_actual)

	var centro_masa_offset := Vector2.ZERO
	if masa_total > 0.0:
		centro_masa_offset = momento_ponderado / masa_total

	if piezas.is_empty():
		errores.append(tr_ui("gs_err_empty"))
	if not tiene_nucleo:
		errores.append(tr_ui("gs_err_core"))
	if not tiene_motor:
		errores.append(tr_ui("gs_err_engine"))
	if combustible_max <= 0.0 and tiene_motor:
		errores.append(tr_ui("gs_err_fuel"))
	if costo_total > presupuesto_max:
		errores.append(tr_ui("gs_err_budget", [costo_total, presupuesto_max]))
	if masa_total > masa_maxima:
		errores.append(tr_ui("gs_err_mass", [masa_total, masa_maxima]))
	if mision_actual == "sol" and not tiene_escudo_frontal:
		errores.append(tr_ui("gs_err_sol_shield"))

	return {
		"costo_total": costo_total,
		"masa_total": masa_total,
		"centro_masa_offset": centro_masa_offset,
		"combustible_max": combustible_max,
		"energia_max": energia_max,
		"balance_energetico": balance_energetico,
		"empuje_total": empuje_total,
		"ciencia_potencial": ciencia_potencial,
		"tiene_nucleo": tiene_nucleo,
		"tiene_motor": tiene_motor,
		"tiene_rcs_fino": tiene_rcs_fino,
		"tiene_patas": tiene_patas,
		"patas_count": patas_count,
		"tiene_repetidor": tiene_repetidor,
		"repetidor_count": repetidor_count,
		"tiene_escudo": tiene_escudo,
		"tiene_escudo_frontal": tiene_escudo_frontal,
		"tiene_paracaidas": tiene_paracaidas,
		"paracaidas_count": paracaidas_count,
		"frenado_aero_total": frenado_aero_total,
		"tiene_computadora": tiene_computadora,
		"computadora_count": computadora_count,
		"estabilizacion_avionica": estabilizacion_avionica,
		"latencia_entrada_seg": latencia_entrada_seg,
		"tiene_radiador": tiene_radiador,
		"radiador_count": radiador_count,
		"enfriamiento_total": enfriamiento_total,
		"tiene_espectrometro": tiene_espectrometro,
		"espectrometro_lado": espectrometro_lado,
		"piezas_fragiles": piezas_fragiles,
		"twr_mision": twr_mision,
		"modulos_iss": modulos_iss,
		"errores": errores,
		"es_valida": errores.is_empty()
	}


func recalcular_stats() -> Dictionary:
	var resumen := calcular_estadisticas_nave(piezas_instaladas)
	telemetria["costo_total"] = resumen["costo_total"]
	telemetria["masa_total"] = resumen["masa_total"]
	telemetria["centro_masa_offset"] = resumen["centro_masa_offset"]
	telemetria["combustible_max"] = resumen["combustible_max"]
	telemetria["combustible"] = resumen["combustible_max"]
	telemetria["energia_max"] = resumen["energia_max"]
	telemetria["energia"] = resumen["energia_max"]
	stats_actualizados.emit()
	return resumen


func preparar_vuelo() -> Dictionary:
	var resumen := recalcular_stats()
	telemetria["temperatura"] = 20.0
	telemetria["senal_tierra"] = 100.0
	telemetria["iluminacion_solar"] = 1.0
	telemetria["velocidad"] = Vector2.ZERO
	telemetria["altitud"] = 0.0
	telemetria["ciencia_obtenida"] = 0
	telemetria["tiempo_mision_seg"] = 0.0
	telemetria["sas_activo"] = false
	telemetria["decisiones_log"] = []
	telemetria["decisiones_estructuradas"] = []
	ultimo_resumen = {}
	iss_progreso = {
		"fase_actual": 0,
		"fases_completadas": [],
		"estacion_masa": 1200.0,
		"estacion_centro_masa": Vector2.ZERO,
		"modo_fino_activo": false,
		"distancia_puerto": 0.0,
		"velocidad_relativa": 0.0,
		"puerto_direccion": Vector2.RIGHT
	}
	luna_progreso = {
		"zona_objetivo": Vector2(13.0, 0.0) if mision_actual == "lado_oscuro" else Vector2.ZERO,
		"distancia_zona": 0.0,
		"zona_direccion": Vector2.DOWN,
		"patas_equipadas": bool(resumen.get("tiene_patas", false)),
		"patas_intactas": bool(resumen.get("tiene_patas", false)),
		"velocidad_impacto_final": 0.0,
		"aterrizado": false
	}
	oscuro_progreso = {
		"repetidor_equipado": bool(resumen.get("tiene_repetidor", false)),
		"repetidor_desplegado": false,
		"repetidor_en_linea_vista": false,
		"en_sombra": false,
		"en_apagon": false,
		"tiempo_apagon": 0.0,
		"zona_objetivo": Vector2(13.0, 0.0),
		"distancia_zona": 0.0,
		"zona_direccion": Vector2.RIGHT
	}
	sol_progreso = {
		"escudo_frontal": bool(resumen.get("tiene_escudo_frontal", false)),
		"tiene_radiador": bool(resumen.get("tiene_radiador", false)),
		"tiene_espectrometro": bool(resumen.get("tiene_espectrometro", false)),
		"espectrometro_lado": int(resumen.get("espectrometro_lado", 0)),
		"enfriamiento_total": float(resumen.get("enfriamiento_total", 0.0)),
		"piezas_fragiles": int(resumen.get("piezas_fragiles", 0)),
		"radiacion_actual": 0.0,
		"flujo_neto": 0.0,
		"escudo_alineado": true,
		"escaneo_activo": false,
		"escaneo_progreso": 0.0,
		"temp_pico": 20.0,
		"distancia_sol": 30.0
	}
	marte_progreso = {
		"tiene_paracaidas": bool(resumen.get("tiene_paracaidas", false)),
		"frenado_aero_total": float(resumen.get("frenado_aero_total", 0.0)),
		"paracaidas_desplegado": false,
		"despliegue_pendiente": false,
		"despliegue_timer": 0.0,
		"tiene_computadora": bool(resumen.get("tiene_computadora", false)),
		"tiene_escudo": bool(resumen.get("tiene_escudo", false)),
		"estabilizacion_avionica": float(resumen.get("estabilizacion_avionica", 0.0)),
		"latencia_seg": float(resumen.get("latencia_entrada_seg", 1.5)),
		"comandos_en_cola": 0,
		"densidad_atm": 0.0,
		"turbulencia_actual": 0.0,
		"temp_pico": 20.0,
		"aterrizado": false
	}

	var com: Vector2 = telemetria["centro_masa_offset"]
	if com.length() >= 0.2:
		registrar_decision(tr_ui("gs_dec_asym", [com.length()]))
	else:
		registrar_decision(tr_ui("gs_dec_bal", [com.length()]))

	if not bool(resumen["tiene_rcs_fino"]) and mision_actual == "iss":
		registrar_decision(tr_ui("gs_dec_no_rcs"))

	if mision_actual == "luna" or mision_actual == "lado_oscuro":
		if not bool(resumen.get("tiene_patas", false)):
			registrar_decision(tr_es_en(
				"Sin Patas de Aterrizaje en entorno lunar: el umbral de impacto seguro baja a 2.5 m/s.",
				"No Landing Legs in lunar environment: safe touchdown threshold drops to 2.5 m/s."
			))
		var twr: float = float(resumen.get("twr_mision", 0.0))
		if twr < 1.05:
			registrar_decision(tr_es_en(
				"Empuje insuficiente para gravedad lunar (TWR %.2f < 1.05): la nave no podrá frenar el descenso.",
				"Insufficient thrust for lunar gravity (TWR %.2f < 1.05): ship cannot arrest descent."
			) % twr)
		else:
			registrar_decision(tr_es_en(
				"Relación Empuje/Peso lunar adecuada (TWR %.2f): capacidad de frenado confirmada.",
				"Lunar Thrust-to-Weight adequate (TWR %.2f): braking capacity confirmed."
			) % twr)

	if mision_actual == "lado_oscuro":
		if bool(resumen.get("tiene_repetidor", false)):
			registrar_decision(tr_es_en(
				"Satélite Repetidor equipado: suéltalo en órbita iluminada ([R]) antes de cruzar detrás de la Luna para evitar apagón de señal.",
				"Relay Satellite equipped: deploy it in sunlit orbit ([R]) before crossing behind the Moon to avoid signal blackout."
			))
		else:
			registrar_decision(tr_es_en(
				"Sin Satélite Repetidor en Misión Lado Oscuro: cruzar detrás de la Luna provocará pérdida total de telemetría (vuelo a ciegas).",
				"No Relay Satellite on Far Side Mission: passing behind the Moon causes total telemetry blackout (flying blind)."
			))
		if float(resumen.get("energia_max", 0.0)) < 150.0:
			registrar_decision(tr_es_en(
				"Capacidad de batería ajustada (%.0f u) para eclipse lunar donde los paneles solares no generan.",
				"Tight battery capacity (%.0f u) for lunar eclipse where solar panels generate no power."
			) % float(resumen.get("energia_max", 0.0)))

	if mision_actual == "sol":
		if bool(resumen.get("tiene_escudo_frontal", false)):
			registrar_decision(tr_es_en(
				"Escudo Térmico frontal armado al frente (0,1): mantén la nariz apuntando al Sol al acercarte al perihelio.",
				"Frontal Heat Shield mounted at front (0,1): keep nose aimed at the Sun near perihelion."
			))
		else:
			registrar_decision(tr_es_en(
				"Sin Escudo Térmico frontal: la sonda quedará expuesta a radiación solar extrema (> 1000°C).",
				"No Frontal Heat Shield: probe will be exposed to extreme solar radiation (> 1000°C)."
			))
		if float(resumen.get("enfriamiento_total", 0.0)) > 0.0:
			registrar_decision(tr_es_en(
				"Radiadores instalados (disipación -%.0f°C/s): ayudan a estabilizar temperatura tras cada barrido lateral.",
				"Radiators installed (-%.0f°C/s cooling): help stabilize temperature after each lateral scan."
			) % float(resumen.get("enfriamiento_total", 0.0)))
		else:
			registrar_decision(tr_es_en(
				"Sin Radiadores Térmicos: el calor acumulado tras girar será difícil de disipar.",
				"No Thermal Radiators: heat accumulated during lateral scans will dissipate slowly."
			))
		if int(resumen.get("piezas_fragiles", 0)) > 0:
			registrar_decision(tr_es_en(
				"Advertencia solar: %d pieza(s) frágil(es) expuesta(s) incrementan la absorción térmica.",
				"Solar warning: %d exposed fragile part(s) increase thermal absorption."
			) % int(resumen.get("piezas_fragiles", 0)))

	if mision_actual == "marte":
		if bool(resumen.get("tiene_paracaidas", false)):
			registrar_decision(tr_es_en(
				"Paracaídas Supersónico equipado: despliégalo en atmósfera marciana ([P] / ○) para frenar antes de retropropulsar.",
				"Supersonic Parachute equipped: deploy it in Martian atmosphere ([P] / ○) to slow before retro-burn."
			))
		else:
			registrar_decision(tr_es_en(
				"Sin Paracaídas Supersónico en Marte: dependerás únicamente del empuje de motores contra gravedad 3.71 m/s².",
				"No Supersonic Parachute on Mars: you rely solely on engine thrust against 3.71 m/s² gravity."
			))
		if bool(resumen.get("tiene_computadora", false)):
			registrar_decision(tr_es_en(
				"Computadora de Vuelo equipada: latencia Tierra-Marte reducida a %.1fs y estabilización activa frente a ráfagas.",
				"Flight Computer equipped: Earth-Mars latency reduced to %.1fs with active gust stabilization."
			) % float(resumen.get("latencia_entrada_seg", 0.5)))
		else:
			registrar_decision(tr_es_en(
				"Sin Computadora de Vuelo: sufrirás Input Lag completo de %.1fs en tus controles de descenso.",
				"No Flight Computer: you will face full %.1fs Input Lag on descent controls."
			) % float(resumen.get("latencia_entrada_seg", 1.5)))
		if bool(resumen.get("tiene_escudo", false)):
			registrar_decision(tr_es_en(
				"Escudo Térmico instalado: protegerá el casco durante la fricción de entrada atmosférica.",
				"Heat Shield installed: protects hull during atmospheric entry friction."
			))
		else:
			registrar_decision(tr_es_en(
				"Sin Escudo Térmico: entrar rápido en la atmósfera marciana elevará la temperatura peligrosamente.",
				"No Heat Shield: high-speed Mars atmospheric entry will heat the craft dangerously."
			))
		if not bool(resumen.get("tiene_patas", false)):
			registrar_decision(tr_es_en(
				"Sin Patas de Aterrizaje en Marte: el límite de impacto seguro baja a 2.5 m/s.",
				"No Landing Legs on Mars: safe impact threshold drops to 2.5 m/s."
			))

	if float(resumen["balance_energetico"]) < 0.0:
		registrar_decision(tr_ui("gs_dec_power_neg", [float(resumen["balance_energetico"])]))

	stats_actualizados.emit()
	return resumen


func registrar_decision(evento: String, severidad: String = "", fase: String = "") -> void:
	if evento.strip_edges() == "":
		return
	var log_actual: Array = telemetria.get("decisiones_log", [])
	if not log_actual.is_empty() and str(log_actual[-1]) == evento:
		return
	log_actual.append(evento)
	telemetria["decisiones_log"] = log_actual

	var sev := severidad
	if sev == "":
		var low := evento.to_lower()
		if low.find("sin ") >= 0 or low.find("no ") >= 0 or low.find("fallo") >= 0 or low.find("crítico") >= 0 or low.find("critical") >= 0 or low.find("insufficient") >= 0 or low.find("insuficiente") >= 0 or low.find("peligros") >= 0 or low.find("apagón") >= 0 or low.find("blackout") >= 0:
			sev = "warn" if (low.find("fallo") < 0 and low.find("critical") < 0 and low.find("crítico") < 0) else "crit"
		else:
			sev = "ok"
	var tree := get_tree() if is_inside_tree() else null
	var ph := fase if fase != "" else ("hangar" if (tree == null or tree.current_scene == null or tree.current_scene.name.find("Hangar") >= 0) else "vuelo")
	var est_log: Array = telemetria.get("decisiones_estructuradas", [])
	est_log.append({
		"texto": evento,
		"severidad": sev,
		"fase": ph,
		"tiempo": float(telemetria.get("tiempo_mision_seg", 0.0))
	})
	telemetria["decisiones_estructuradas"] = est_log
	stats_actualizados.emit()


func emitir_alerta(mensaje: String, tipo: String = "info") -> void:
	alerta_mision.emit(mensaje, tipo)


func calcular_rango(exito: bool, resumen: Dictionary) -> String:
	if not exito:
		return "F"
	var casco := float(resumen.get("casco", telemetria.get("casco", 100.0)))
	var comb_max := maxf(1.0, float(resumen.get("combustible_max", telemetria.get("combustible_max", 100.0))))
	var comb_rem := float(resumen.get("combustible_restante", telemetria.get("combustible_actual", 0.0)))
	var sci := int(resumen.get("ciencia_obtenida", telemetria.get("ciencia_obtenida", 0)))
	var score := casco * 0.55 + (comb_rem / comb_max) * 30.0 + minf(25.0, float(sci) * 0.12)
	if casco >= 95.0 and score >= 82.0:
		return "S"
	if score >= 68.0:
		return "A"
	if score >= 50.0:
		return "B"
	return "C"


func finalizar_mision(exito: bool, resumen: Dictionary) -> void:
	var resumen_completo: Dictionary = resumen.duplicate(true)
	resumen_completo["exito"] = exito
	resumen_completo["mision"] = mision_actual
	resumen_completo["decisiones_log"] = telemetria.get("decisiones_log", []).duplicate()
	resumen_completo["decisiones_estructuradas"] = telemetria.get("decisiones_estructuradas", []).duplicate(true)
	resumen_completo["ciencia_obtenida"] = telemetria.get("ciencia_obtenida", 0)
	resumen_completo["tiempo_mision_seg"] = float(telemetria.get("tiempo_mision_seg", 0.0))
	resumen_completo["temp_pico"] = float(resumen.get("temp_pico", sol_progreso.get("temp_pico", marte_progreso.get("temp_pico", telemetria.get("temperatura", 20.0)))))
	var rango := calcular_rango(exito, resumen_completo)
	resumen_completo["rango"] = rango
	if exito:
		ciencia_acumulada += int(resumen_completo["ciencia_obtenida"])
		var prev: String = str(historial_rangos.get(mision_actual, ""))
		var order := {"": 0, "F": 0, "C": 1, "B": 2, "A": 3, "S": 4}
		if order.get(rango, 0) > order.get(prev, 0):
			historial_rangos[mision_actual] = rango
	ultimo_resumen = resumen_completo
	mision_finalizada.emit(exito, resumen_completo)


func cargar_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k in settings.keys():
		if cfg.has_section_key("ui_ux", str(k)):
			settings[k] = cfg.get_value("ui_ux", str(k), settings[k])
	idioma = str(cfg.get_value("ui_ux", "idioma", idioma))


func guardar_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings.keys():
		cfg.set_value("ui_ux", str(k), settings[k])
	cfg.set_value("ui_ux", "idioma", idioma)
	cfg.save(SETTINGS_PATH)


func actualizar_setting(key: String, value: Variant) -> void:
	settings[key] = value
	guardar_settings()
	settings_cambiados.emit()


func guardar_blueprint_mision(nombre_slot: String = "custom") -> bool:
	var all_bp: Dictionary = {}
	if FileAccess.file_exists(BLUEPRINTS_PATH):
		var raw := FileAccess.get_file_as_string(BLUEPRINTS_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			all_bp = parsed
	var serialized: Array = []
	for p in piezas_instaladas:
		var gp: Vector2i = p.get("grid_pos", Vector2i.ZERO)
		serialized.append({"id_pieza": str(p.get("id_pieza", "")), "x": gp.x, "y": gp.y})
	all_bp["%s_%s" % [mision_actual, nombre_slot]] = serialized
	var f := FileAccess.open(BLUEPRINTS_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(all_bp))
	return true


func cargar_blueprint_mision(nombre_slot: String = "custom") -> bool:
	if not FileAccess.file_exists(BLUEPRINTS_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BLUEPRINTS_PATH))
	if not (parsed is Dictionary):
		return false
	var key := "%s_%s" % [mision_actual, nombre_slot]
	if not parsed.has(key):
		return false
	var lista: Array = []
	for item in parsed[key]:
		if item is Dictionary:
			lista.append({
				"id_pieza": str(item.get("id_pieza", "")),
				"grid_pos": Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
			})
	if lista.is_empty():
		return false
	establecer_piezas(lista)
	return true


func obtener_deltav_estimado() -> float:
	var s: Dictionary = telemetria.get("stats_hangar", {})
	var empuje := float(s.get("empuje_total", 0.0))
	var fuel := float(s.get("combustible_max", 0.0))
	var mass := maxf(100.0, float(s.get("masa_total", 100.0)))
	if empuje <= 0.0 or fuel <= 0.0:
		return 0.0
	var wet := mass + fuel * 1.4
	return (empuje / maxf(10.0, mass)) * 18.5 * log(wet / mass)


func obtener_siguiente_mision(id_actual: String = "") -> String:
	var cur := id_actual if id_actual != "" else mision_actual
	var orden := ["luna", "lado_oscuro", "sol", "marte", "iss"]
	var idx := orden.find(cur)
	if idx >= 0 and idx + 1 < orden.size():
		return orden[idx + 1]
	return ""
