extends Node

## Shared game state and data contract for Odisea Orbital.
## Acts as the single communication bus between Hangar, Nave, Misiones, and UI.

const LocalizationScript := preload("res://autoload/Localization.gd")
const RocketSolverScript := preload("res://core/RocketSolver.gd")

# Señales globales para desacoplar UI y Físicas
signal stats_actualizados
signal alerta_mision(mensaje: String, tipo: String) # tipo: "info", "warning", "danger"
signal mision_finalizada(exito: bool, resumen: Dictionary)
signal idioma_cambiado(nuevo_idioma: String)
signal modo_piloto_cambiado(nuevo_modo: String)
signal settings_cambiados
signal bitacora_actualizada(evento: Dictionary)
signal campana_actualizada
signal etapa_activada(stage_idx: int)

var idioma: String = "es" # "es" o "en"
var modo_piloto: String = "manual" # "manual" o "auto"
var modo_sandbox: bool = false
var settings: Dictionary = {
	"volumen_master": 0.85,
	"volumen_sfx": 0.90,
	"volumen_musica": 0.75,
	"vibracion": true,
	"escala_hud": 1.0,
	"camara_invertida": false,
	"reducir_movimiento": false
}
var historial_rangos: Dictionary = {}
var ciencia_acumulada: int = 0
var piezas_desbloqueadas: Dictionary = {}
var _campana_inicializada: bool = false
const SETTINGS_PATH := "user://settings.cfg"
const BLUEPRINTS_PATH := "user://blueprints.json"
const CAMPAIGN_PATH := "user://campaign.json"
const ORBITAL_ASSETS_PATH := "user://orbital_assets.json"

const SCENE_SELECTOR := "res://scenes/ui/SelectorMision.tscn"
const SCENE_HANGAR := "res://scenes/hangar/Hangar3D.tscn"
const SCENE_REPORTE := "res://scenes/ui/ReporteFinal.tscn"

# Definición completa de las 7 misiones (0..6)
const MISIONES_CONFIG: Dictionary = {
	"lanzamiento": {
		"numero": 0,
		"nombre": "Lanzamiento Tierra → Órbita",
		"subtitulo": "Ascenso Max-Q y Etapas",
		"presupuesto_max": 16500,
		"masa_maxima": 4800.0,
		"gravedad": 9.81,
		"atmosfera_superficie": 1.0,
		"velocidad_aterrizaje_max": 6.0,
		"descripcion": "Despega contra 9.81 m/s² con TWR >= 1.25, cruza Max-Q con ángulo <= 18°, separa Etapa 1 + cofia y cierra órbita LEO.",
		"escena": "res://scenes/misiones/MisionLanzamiento.tscn",
		"habilitada": true
	},
	"iss": {
		"numero": 1,
		"nombre": "Ensamblaje ISS",
		"subtitulo": "Estación en Órbita (0G)",
		"presupuesto_max": 14000,
		"masa_maxima": 3650.0,
		"gravedad": 0.0,
		"velocidad_acoplamiento_max": 0.35,
		"fases_iss": ["energia", "habitacion", "laboratorio"],
		"descripcion": "Monta módulos visibles sobre puertos de acople, iguala deriva orbital y atraca con precisión axial <= 8° a < 0.35 m/s.",
		"escena": "res://scenes/misiones/MisionISS.tscn",
		"habilitada": true
	},
	"luna": {
		"numero": 2,
		"nombre": "Alunizaje Clásico",
		"subtitulo": "Órbita y Superficie Lunar",
		"presupuesto_max": 10000,
		"masa_maxima": 2500.0,
		"gravedad": 1.62,
		"velocidad_aterrizaje_max": 5.0,
		"descripcion": "Entra en órbita lunar, desorbita en Retrograde, esquiva cráteres y desciende a < 3.2 m/s sobre zona segura.",
		"escena": "res://scenes/misiones/MisionLuna.tscn",
		"habilitada": true
	},
	"lado_oscuro": {
		"numero": 3,
		"nombre": "El Lado Oscuro",
		"subtitulo": "Órbita Oculta y Frío Extremo",
		"presupuesto_max": 12000,
		"masa_maxima": 2800.0,
		"gravedad": 1.62,
		"velocidad_aterrizaje_max": 5.0,
		"descripcion": "Desacopla el satélite repetidor en órbita iluminada, gestiona calefacción criogénica en la noche lunar y aterriza.",
		"escena": "res://scenes/misiones/MisionOscuro.tscn",
		"habilitada": true
	},
	"marte": {
		"numero": 4,
		"nombre": "Descenso en Marte",
		"subtitulo": "Órbita, Atmósfera y Latencia",
		"presupuesto_max": 13500,
		"masa_maxima": 3000.0,
		"gravedad": 3.71,
		"atmosfera_superficie": 0.35,
		"velocidad_aterrizaje_max": 5.0,
		"latencia_base": 1.5,
		"descripcion": "Maniobra hacia el corredor marciano con latencia de 1.5 s, frena con escudo y paracaídas secuenciales y aterriza en Jezero.",
		"escena": "res://scenes/misiones/MisionMarte.tscn",
		"habilitada": true
	},
	"sol": {
		"numero": 5,
		"nombre": "Sonda al Sol",
		"subtitulo": "Estilo Parker Probe",
		"presupuesto_max": 13000,
		"masa_maxima": 2400.0,
		"gravedad": 0.5,
		"temp_critica": 1000.0,
		"descripcion": "Sostén órbita rasante bajo gravedad solar 1/r² y llamaradas CME, protegiendo el núcleo con escudo ablativo antes del escape.",
		"escena": "res://scenes/misiones/MisionSol.tscn",
		"habilitada": true
	},
	"retorno_tierra": {
		"numero": 6,
		"nombre": "Retorno a Tierra",
		"subtitulo": "Reentrada, Océano o Tierra Firme",
		"presupuesto_max": 15000,
		"masa_maxima": 3600.0,
		"gravedad": 9.81,
		"atmosfera_superficie": 1.0,
		"velocidad_aterrizaje_max": 5.5,
		"velocidad_agua_max": 7.0,
		"descripcion": "Ejecuta quemado de desorbitado, sobrevive plasma y blackout, abre Drogue + Principal y elige amerizaje o tierra firme.",
		"escena": "res://scenes/misiones/MisionRetornoTierra.tscn",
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
	# === NÚCLEOS Y CABINAS (5) ===
	"nucleo_comando": {
		"nombre": "Núcleo de Comando",
		"tipo": "nucleo",
		"costo": 1000,
		"masa": 450.0,
		"capacidad_bat": 60.0,
		"energia": 5.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Módulo central presurizado con aviónica y puerto de control."
	},
	"nucleo_sonda": {
		"nombre": "Núcleo Sonda Ligera",
		"tipo": "nucleo",
		"costo": 800,
		"masa": 220.0,
		"capacidad_bat": 45.0,
		"energia": 3.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Bus compacto no tripulado de mínima masa y bajo consumo."
	},
	"capsula_tripulada": {
		"nombre": "Cápsula Tripulada",
		"tipo": "nucleo",
		"costo": 1800,
		"masa": 580.0,
		"capacidad_bat": 95.0,
		"energia": 6.0,
		"resistencia_calor": 80.0,
		"estanco": true,
		"amortiguacion_agua": 7.0,
		"soporta_eva": true,
		"eva_kits": 2,
		"ciencia": 25,
		"unlock_cost": 0,
		"descripcion": "Cabina presurizada estanca para océano, resistente al calor y equipada con salida EVA."
	},
	"nucleo_estacion": {
		"nombre": "Núcleo de Estación",
		"tipo": "nucleo",
		"costo": 2100,
		"masa": 620.0,
		"capacidad_bat": 140.0,
		"energia": 12.0,
		"es_nucleo_estacion": true,
		"ciencia": 40,
		"unlock_cost": 60,
		"descripcion": "Nodo orbital con ruedas de reacción pesadas; permite persistir estaciones propias."
	},
	"esclusa_eva": {
		"nombre": "Esclusa EVA",
		"tipo": "eva",
		"costo": 1100,
		"masa": 190.0,
		"energia": -2.0,
		"soporta_eva": true,
		"eva_kits": 3,
		"ciencia": 15,
		"unlock_cost": 40,
		"descripcion": "Compartimento extravehicular con jetpack RCS y kit de soldadura (repara hasta ~75%)."
	},
	# === ESTRUCTURA, ETAPAS Y AERODINÁMICA (8) ===
	"desacoplador_axial": {
		"nombre": "Desacoplador Axial",
		"tipo": "desacoplador",
		"costo": 450,
		"masa": 95.0,
		"ejection_impulse": 4.5,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Anillo pirotécnico en línea que separa etapas gastadas con impulso limpio."
	},
	"desacoplador_radial": {
		"nombre": "Desacoplador Radial",
		"tipo": "desacoplador",
		"costo": 400,
		"masa": 80.0,
		"ejection_impulse": 5.5,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Pilón lateral expulsable para cohetes auxiliares o tanques externos."
	},
	"viga_truss": {
		"nombre": "Viga Cercha (Truss)",
		"tipo": "estructura",
		"costo": 300,
		"masa": 70.0,
		"refuerzo": true,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Bastidor reticular ultraligero que refuerza brazos largos contra flexión."
	},
	"puntal_refuerzo": {
		"nombre": "Puntal de Refuerzo",
		"tipo": "estructura",
		"costo": 250,
		"masa": 45.0,
		"refuerzo": true,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Tirante rígido anti-flexión para naves altas o brazos largos."
	},
	"cono_aerodinamico": {
		"nombre": "Cono Aerodinámico",
		"tipo": "aerodinamica",
		"costo": 350,
		"masa": 65.0,
		"drag_reduction": 0.28,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Ojiva perfilada que reduce arrastre atmosférico y calentamiento Max-Q."
	},
	"cofia_aerodinamica": {
		"nombre": "Cofia Aerodinámica",
		"tipo": "aerodinamica",
		"costo": 650,
		"masa": 130.0,
		"drag_reduction": 0.35,
		"blindaje_cofia": true,
		"ejection_impulse": 3.5,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Carcasa eyectable por etapas que blinda carga y paneles frágiles en Max-Q."
	},
	"puerto_acople": {
		"nombre": "Puerto de Acople",
		"tipo": "puerto",
		"costo": 600,
		"masa": 110.0,
		"es_puerto": true,
		"energia": -1.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Anillo activo para portar módulos ISS reales o atracar con estaciones."
	},
	"puerto_transferencia": {
		"nombre": "Puerto de Transferencia",
		"tipo": "puerto",
		"costo": 850,
		"masa": 145.0,
		"es_puerto": true,
		"es_puerto_transferencia": true,
		"energia": -1.5,
		"ciencia": 10,
		"unlock_cost": 50,
		"descripcion": "Conector con válvula de trasvase de propelente y energía entre naves."
	},
	# === PROPULSIÓN (8) ===
	"motor_ascenso": {
		"nombre": "Motor de Ascenso",
		"tipo": "motor",
		"costo": 1900,
		"masa": 520.0,
		"empuje": 9800.0,
		"consumo_comb": 24.0,
		"isp_vac": 315.0,
		"isp_atm": 300.0,
		"gimbal_max": 5.0,
		"throttleable": true,
		"energia": 0.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"unlock_cost": 0,
		"descripcion": "Alto empuje atmosférico optimizado para Etapa 1 terrestre."
	},
	"motor_quimico": {
		"nombre": "Motor Químico",
		"tipo": "motor",
		"costo": 1500,
		"masa": 400.0,
		"empuje": 1200.0,
		"consumo_comb": 15.0,
		"isp_vac": 335.0,
		"isp_atm": 280.0,
		"gimbal_max": 4.0,
		"throttleable": true,
		"energia": 0.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"unlock_cost": 0,
		"descripcion": "Alto empuje para maniobras rápidas y descenso planetario."
	},
	"motor_criogenico": {
		"nombre": "Motor Criogénico",
		"tipo": "motor",
		"costo": 2200,
		"masa": 340.0,
		"empuje": 1850.0,
		"consumo_comb": 9.5,
		"isp_vac": 445.0,
		"isp_atm": 170.0,
		"gimbal_max": 4.0,
		"throttleable": true,
		"energia": 0.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"unlock_cost": 0,
		"descripcion": "Altísimo Isp en vacío (445 s) para inyección orbital y etapas superiores."
	},
	"acelerador_solido": {
		"nombre": "Acelerador Sólido (SRB)",
		"tipo": "motor",
		"costo": 950,
		"masa": 560.0,
		"masa_seca": 160.0,
		"masa_propelente": 400.0,
		"capacidad_comb": 95.0,
		"empuje": 5200.0,
		"consumo_comb": 18.0,
		"isp_vac": 255.0,
		"isp_atm": 240.0,
		"gimbal_max": 1.0,
		"throttleable": false,
		"energia": 0.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"unlock_cost": 0,
		"descripcion": "Propulsor sólido económico de gran empuje sin regulación una vez encendido."
	},
	"motor_ionico": {
		"nombre": "Motor Iónico",
		"tipo": "motor",
		"costo": 2500,
		"masa": 200.0,
		"empuje": 350.0,
		"consumo_comb": 2.0,
		"isp_vac": 1400.0,
		"isp_atm": 40.0,
		"gimbal_max": 2.0,
		"throttleable": true,
		"energia": -25.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"unlock_cost": 0,
		"descripcion": "Muy eficiente en combustible, pero exige alta generación eléctrica."
	},
	"motor_vernier": {
		"nombre": "Motor Vernier",
		"tipo": "motor",
		"costo": 1350,
		"masa": 240.0,
		"empuje": 740.0,
		"consumo_comb": 7.5,
		"isp_vac": 325.0,
		"isp_atm": 270.0,
		"gimbal_max": 8.0,
		"throttleable": true,
		"energia": 0.0,
		"ciencia": 0,
		"es_rcs_fino": false,
		"unlock_cost": 0,
		"descripcion": "Motor direccional con gimbal amplio (±8°) para cohetes largos."
	},
	"bloque_rcs": {
		"nombre": "Bloque RCS 4-Vías",
		"tipo": "motor",
		"costo": 900,
		"masa": 95.0,
		"empuje": 210.0,
		"empuje_fino": 85.0,
		"consumo_comb": 1.2,
		"isp_vac": 230.0,
		"isp_atm": 180.0,
		"gimbal_max": 0.0,
		"throttleable": true,
		"energia": -3.0,
		"ciencia": 0,
		"es_rcs_fino": true,
		"unlock_cost": 0,
		"descripcion": "Boquillas compactas en 4 ejes para actitud y traslación fina."
	},
	"rcs_fino": {
		"nombre": "Propulsores RCS Finos",
		"tipo": "motor",
		"costo": 1200,
		"masa": 140.0,
		"empuje": 420.0,
		"empuje_fino": 165.0,
		"consumo_comb": 1.5,
		"isp_vac": 240.0,
		"isp_atm": 190.0,
		"gimbal_max": 0.0,
		"throttleable": true,
		"energia": -5.0,
		"ciencia": 0,
		"es_rcs_fino": true,
		"unlock_cost": 0,
		"descripcion": "Micro-propulsores de precisión para acoplamiento orbital (< 0.5 m/s)."
	},
	# === COMBUSTIBLE Y ENERGÍA (13) ===
	"tanque_micro": {
		"nombre": "Tanque Micro",
		"tipo": "tanque",
		"costo": 450,
		"masa": 220.0,
		"masa_seca": 55.0,
		"masa_propelente": 165.0,
		"capacidad_comb": 50.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Depósito ligero para sondas compactas y etapas orbitales pequeñas."
	},
	"tanque_std": {
		"nombre": "Tanque Combustible",
		"tipo": "tanque",
		"costo": 800,
		"masa": 500.0,
		"masa_seca": 140.0,
		"masa_propelente": 360.0,
		"capacidad_comb": 100.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Reserva estándar de propelente para motores y RCS."
	},
	"tanque_jumbo": {
		"nombre": "Tanque Jumbo (Etapa 1)",
		"tipo": "tanque",
		"costo": 1500,
		"masa": 920.0,
		"masa_seca": 140.0,
		"masa_propelente": 780.0,
		"capacidad_comb": 240.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Depósito cilíndrico de alta capacidad optimizado para Etapa 1."
	},
	"tanque_cisterna": {
		"nombre": "Tanque Cisterna Orbital",
		"tipo": "tanque",
		"costo": 1950,
		"masa": 1180.0,
		"masa_seca": 210.0,
		"masa_propelente": 970.0,
		"capacidad_comb": 320.0,
		"es_cisterna": true,
		"energia": 0.0,
		"ciencia": 15,
		"unlock_cost": 60,
		"descripcion": "Depósito masivo diseñado para abastecer estaciones orbitales propias."
	},
	"tanque_criogenico": {
		"nombre": "Tanque Criogénico",
		"tipo": "tanque",
		"costo": 1250,
		"masa": 420.0,
		"masa_seca": 70.0,
		"masa_propelente": 350.0,
		"capacidad_comb": 145.0,
		"isp_bonus": 20.0,
		"energia": -2.0,
		"ciencia": 0,
		"unlock_cost": 45,
		"descripcion": "Tanque LH2/LOX aislado con mayor rendimiento de Delta-V."
	},
	"tanque_rcs": {
		"nombre": "Tanque Monopropelente RCS",
		"tipo": "tanque",
		"costo": 600,
		"masa": 180.0,
		"masa_seca": 50.0,
		"masa_propelente": 130.0,
		"capacidad_comb": 65.0,
		"capacidad_monoprop": 65.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Reserva ligera dedicada a RCS y maniobras de acople."
	},
	"panel_solar": {
		"nombre": "Panel Solar",
		"tipo": "panel_solar",
		"costo": 1000,
		"masa": 120.0,
		"energia": 40.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Genera energía continua mientras haya iluminación solar."
	},
	"panel_solar_fijo": {
		"nombre": "Panel Solar Fijo",
		"tipo": "panel_solar",
		"costo": 850,
		"masa": 110.0,
		"energia": 34.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Ala fotovoltaica ligera para vuelo en vacío."
	},
	"panel_retractil": {
		"nombre": "Panel Solar Retráctil",
		"tipo": "panel_solar",
		"costo": 1350,
		"masa": 145.0,
		"energia": 48.0,
		"retractil": true,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Se pliega automáticamente en atmósfera para resistir Max-Q y reentrada."
	},
	"bateria_compacta": {
		"nombre": "Batería Compacta",
		"tipo": "bateria",
		"costo": 500,
		"masa": 90.0,
		"capacidad_bat": 55.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Celda eléctrica ligera de reserva."
	},
	"bateria_li": {
		"nombre": "Batería Litio",
		"tipo": "bateria",
		"costo": 900,
		"masa": 180.0,
		"capacidad_bat": 100.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Aumenta la capacidad total de almacenamiento eléctrico."
	},
	"banco_baterias": {
		"nombre": "Banco de Baterías",
		"tipo": "bateria",
		"costo": 1550,
		"masa": 310.0,
		"capacidad_bat": 220.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Almacenamiento eléctrico de alta densidad para eclipses prolongados."
	},
	"rtg_nuclear": {
		"nombre": "Generador RTG Nuclear",
		"tipo": "generador",
		"costo": 2400,
		"masa": 230.0,
		"energia": 28.0,
		"capacidad_bat": 40.0,
		"independiente_sol": true,
		"ciencia": 15,
		"unlock_cost": 70,
		"descripcion": "Energía continua independiente del Sol para la noche lunar y el Lado Oscuro."
	},
	# === TÉRMICA, ATERRIZAJE, SUPERFICIE Y CIENCIA (19) ===
	"escudo_ablativo": {
		"nombre": "Escudo Ablativo",
		"tipo": "escudo_termico",
		"costo": 1850,
		"masa": 320.0,
		"resistencia_calor": 115.0,
		"ablativo_max": 100.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Escudo consumible PICA que absorbe plasma hipersónico y tormentas CME."
	},
	"escudo_carbono": {
		"nombre": "Escudo Térmico",
		"tipo": "escudo_termico",
		"costo": 2000,
		"masa": 350.0,
		"resistencia_calor": 100.0,
		"ablativo_max": 120.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Protege la nave contra radiación extrema y reentrada."
	},
	"escudo_ligero": {
		"nombre": "Escudo Térmico Ligero",
		"tipo": "escudo_termico",
		"costo": 1200,
		"masa": 190.0,
		"resistencia_calor": 70.0,
		"ablativo_max": 75.0,
		"energia": 0.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Losetas cerámicas de baja masa para frenado atmosférico moderado."
	},
	"radiador_fijo": {
		"nombre": "Radiador Fijo",
		"tipo": "radiador",
		"costo": 950,
		"masa": 120.0,
		"enfriamiento": 24.0,
		"energia": -4.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Panel compacto de disipación térmica continua."
	},
	"radiador_termico": {
		"nombre": "Radiador Térmico",
		"tipo": "radiador",
		"costo": 1100,
		"masa": 140.0,
		"enfriamiento": 28.0,
		"energia": -5.0,
		"ciencia": 0,
		"unlock_cost": 0,
		"descripcion": "Aletas disipadoras que expulsan calor extremo hacia el espacio profundo."
	},
	"radiador_retractil": {
		"nombre": "Radiador Retráctil",
		"tipo": "radiador",
		"costo": 1650,
		"masa": 175.0,
		"enfriamiento": 42.0,
		"retractil": true,
		"energia": -8.0,
		"ciencia": 0,
		"unlock_cost": 55,
		"descripcion": "Aletas desplegables de alta disipación para perihelio y llamaradas CME."
	},
	"patas_ligeras": {
		"nombre": "Patas Ligeras",
		"tipo": "aterrizaje",
		"costo": 650,
		"masa": 140.0,
		"amortiguacion": 4.2,
		"energia": 0.0,
		"ciencia": 5,
		"unlock_cost": 0,
		"descripcion": "Tren compacto ligero hasta 4.2 m/s en superficie."
	},
	"patas_aterrizaje": {
		"nombre": "Patas de Aterrizaje",
		"tipo": "aterrizaje",
		"costo": 900,
		"masa": 220.0,
		"amortiguacion": 5.0,
		"energia": 0.0,
		"ciencia": 10,
		"unlock_cost": 0,
		"descripcion": "Tren telescópico que absorbe impactos verticales hasta 5.0 m/s en superficie."
	},
	"patas_pesadas": {
		"nombre": "Patas Pesadas",
		"tipo": "aterrizaje",
		"costo": 1400,
		"masa": 320.0,
		"amortiguacion": 7.5,
		"energia": 0.0,
		"ciencia": 15,
		"unlock_cost": 40,
		"descripcion": "Tren hidráulico ancho resistente a aterrizajes bruscos hasta 7.5 m/s."
	},
	"flotadores_amerizaje": {
		"nombre": "Flotadores de Amerizaje",
		"tipo": "flotacion",
		"costo": 900,
		"masa": 135.0,
		"estanco": true,
		"amortiguacion_agua": 7.5,
		"energia": 0.0,
		"ciencia": 10,
		"unlock_cost": 0,
		"descripcion": "Collarín neumático que garantiza flotación estable al amerizar en océano."
	},
	"paracaidas_drogue": {
		"nombre": "Paracaídas Drogue",
		"tipo": "paracaidas",
		"costo": 950,
		"masa": 105.0,
		"frenado_aero": 10.0,
		"altitud_armado": 8500.0,
		"vel_max_segura": 65.0,
		"energia": 0.0,
		"ciencia": 10,
		"unlock_cost": 0,
		"descripcion": "Canopia supersónica de alta cota que estabiliza el descenso antes del principal."
	},
	"paracaidas_supersonico": {
		"nombre": "Paracaídas Supersónico",
		"tipo": "paracaidas",
		"costo": 1400,
		"masa": 160.0,
		"frenado_aero": 18.0,
		"altitud_armado": 4500.0,
		"vel_max_segura": 48.0,
		"energia": 0.0,
		"ciencia": 15,
		"unlock_cost": 0,
		"descripcion": "Canopia de entrada atmosférica que frena drásticamente el descenso en Marte al desplegarse ([P])."
	},
	"paracaidas_principal": {
		"nombre": "Paracaídas Principal",
		"tipo": "paracaidas",
		"costo": 1300,
		"masa": 170.0,
		"frenado_aero": 26.0,
		"altitud_armado": 1800.0,
		"vel_max_segura": 24.0,
		"energia": 0.0,
		"ciencia": 15,
		"unlock_cost": 0,
		"descripcion": "Campana triple subsónica para descenso suave en Tierra o Marte."
	},
	"bahia_rover": {
		"nombre": "Bahía de Rover",
		"tipo": "rover",
		"costo": 1750,
		"masa": 260.0,
		"masa_rover": 110.0,
		"energia": -2.0,
		"ciencia": 45,
		"unlock_cost": 55,
		"descripcion": "Compuerta con rampa que libera un micro-rover motorizado tras aterrizar."
	},
	"espectrometro": {
		"nombre": "Espectrómetro",
		"tipo": "sensor",
		"costo": 1800,
		"masa": 150.0,
		"energia": -15.0,
		"ciencia": 50,
		"unlock_cost": 0,
		"descripcion": "Instrumento científico de alto valor para recolección orbital."
	},
	"magnetometro_solar": {
		"nombre": "Magnetómetro Solar",
		"tipo": "sensor",
		"costo": 1650,
		"masa": 130.0,
		"bonus_cme": 1.5,
		"energia": -10.0,
		"ciencia": 65,
		"unlock_cost": 50,
		"descripcion": "Pértiga científica que multiplica datos coronales durante tormentas CME."
	},
	"taladro_muestras": {
		"nombre": "Taladro de Muestras",
		"tipo": "sensor",
		"costo": 1700,
		"masa": 195.0,
		"energia": -12.0,
		"ciencia": 75,
		"unlock_cost": 45,
		"descripcion": "Perforador geológico de superficie tras el aterrizaje."
	},
	"satelite_rep": {
		"nombre": "Satélite Repetidor",
		"tipo": "repetidor",
		"costo": 2200,
		"masa": 300.0,
		"energia": -5.0,
		"ciencia": 20,
		"unlock_cost": 0,
		"descripcion": "Mantiene enlace de telemetría en órbita oculta."
	},
	"antena_dsn": {
		"nombre": "Antena DSN Alta Ganancia",
		"tipo": "antena",
		"costo": 1550,
		"masa": 140.0,
		"reduccion_lag": 0.75,
		"energia": -6.0,
		"ciencia": 20,
		"unlock_cost": 0,
		"descripcion": "Plato direccional que reduce latencia y atenúa apagones de radio."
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
		"unlock_cost": 0,
		"descripcion": "Aviónica predictiva autónoma que reduce el Input Lag Tierra-Marte de 1.5 s a 0.5 s y atenúa turbulencias."
	},
	# === MÓDULOS ISS (3) ===
	"modulo_iss_energia": {
		"nombre": "Módulo ISS: Energía",
		"tipo": "modulo_iss",
		"fase_iss": "energia",
		"costo": 1600,
		"masa": 380.0,
		"energia": 60.0,
		"ciencia": 40,
		"unlock_cost": 0,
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
		"unlock_cost": 0,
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
		"unlock_cost": 0,
		"descripcion": "Laboratorio de microgravedad para experimentos científicos."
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
		cargar_campana()
	else:
		_inicializar_campana_por_defecto()
	configurar_mision("iss")


func _inicializar_campana_por_defecto() -> void:
	if _campana_inicializada:
		return
	_campana_inicializada = true
	piezas_desbloqueadas.clear()
	for id_p in catalogo_piezas.keys():
		if int(catalogo_piezas[id_p].get("unlock_cost", 0)) <= 0:
			piezas_desbloqueadas[id_p] = true


func resolver_id_pieza(id_pieza: String) -> String:
	return RocketSolverScript.resolve_part_id(id_pieza)


func esta_pieza_desbloqueada(id_pieza: String) -> bool:
	var resolved := resolver_id_pieza(id_pieza)
	if modo_sandbox:
		return true
	var unlock_cost := int(catalogo_piezas.get(resolved, {}).get("unlock_cost", 0))
	if unlock_cost <= 0:
		return true
	return bool(piezas_desbloqueadas.get(resolved, false))


func desbloquear_pieza(id_pieza: String) -> bool:
	var resolved := resolver_id_pieza(id_pieza)
	if not catalogo_piezas.has(resolved):
		return false
	if esta_pieza_desbloqueada(resolved):
		return true
	var cost := int(catalogo_piezas[resolved].get("unlock_cost", 0))
	if ciencia_acumulada < cost:
		return false
	ciencia_acumulada -= cost
	piezas_desbloqueadas[resolved] = true
	if DisplayServer.get_name() != "headless":
		guardar_campana()
	campana_actualizada.emit()
	recalcular_stats()
	return true


func establecer_modo_sandbox(activo: bool) -> void:
	if modo_sandbox == activo:
		return
	modo_sandbox = activo
	if DisplayServer.get_name() != "headless":
		guardar_campana()
	campana_actualizada.emit()
	recalcular_stats()


func alternar_modo_sandbox() -> bool:
	establecer_modo_sandbox(not modo_sandbox)
	return modo_sandbox


func cargar_campana() -> void:
	_inicializar_campana_por_defecto()
	if not FileAccess.file_exists(CAMPAIGN_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMPAIGN_PATH))
	if not (parsed is Dictionary):
		return
	ciencia_acumulada = int(parsed.get("ciencia_acumulada", ciencia_acumulada))
	modo_sandbox = bool(parsed.get("modo_sandbox", false))
	var rangos_v: Variant = parsed.get("historial_rangos", {})
	if rangos_v is Dictionary:
		for k in rangos_v.keys():
			historial_rangos[str(k)] = str(rangos_v[k])
	var unlocked_v: Variant = parsed.get("piezas_desbloqueadas", [])
	if unlocked_v is Array:
		for id_p in unlocked_v:
			piezas_desbloqueadas[str(id_p)] = true
	campana_actualizada.emit()


func guardar_campana() -> bool:
	var unlocked_list: Array[String] = []
	for k in piezas_desbloqueadas.keys():
		if bool(piezas_desbloqueadas[k]):
			unlocked_list.append(str(k))
	var data := {
		"ciencia_acumulada": ciencia_acumulada,
		"modo_sandbox": modo_sandbox,
		"historial_rangos": historial_rangos,
		"piezas_desbloqueadas": unlocked_list
	}
	var f := FileAccess.open(CAMPAIGN_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true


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


func cargar_preset_lanzamiento(variante: int = 0) -> void:
	if variante == 1:
		# Multietapa ligero con cohetes auxiliares sólidos (SRB)
		establecer_piezas([
			{"id_pieza": "cono_aerodinamico", "grid_pos": Vector2i(0, 3), "rot_deg": 0, "stage": 2},
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 2), "rot_deg": 0, "stage": 2},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "motor_criogenico", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "desacoplador_axial", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "tanque_jumbo", "grid_pos": Vector2i(0, -2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "motor_ascenso", "grid_pos": Vector2i(0, -3), "rot_deg": 0, "stage": 1},
			{"id_pieza": "desacoplador_radial", "grid_pos": Vector2i(-1, -2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "desacoplador_radial", "grid_pos": Vector2i(1, -2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "acelerador_solido", "grid_pos": Vector2i(-2, -2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "acelerador_solido", "grid_pos": Vector2i(2, -2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "panel_retractil", "grid_pos": Vector2i(-1, 2), "rot_deg": 0, "stage": 2},
			{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 2), "rot_deg": 0, "stage": 2}
		])
		return
	# Estándar 2 etapas con cofia aerodinámica
	establecer_piezas([
		{"id_pieza": "cono_aerodinamico", "grid_pos": Vector2i(0, 3), "rot_deg": 0, "stage": 2},
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 2), "rot_deg": 0, "stage": 2},
		{"id_pieza": "panel_retractil", "grid_pos": Vector2i(-1, 2), "rot_deg": 0, "stage": 2},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 2), "rot_deg": 0, "stage": 2},
		{"id_pieza": "cofia_aerodinamica", "grid_pos": Vector2i(0, 4), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 2},
		{"id_pieza": "motor_criogenico", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 2},
		{"id_pieza": "desacoplador_axial", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_jumbo", "grid_pos": Vector2i(0, -2), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, -3), "rot_deg": 0, "stage": 1},
		{"id_pieza": "motor_ascenso", "grid_pos": Vector2i(0, -4), "rot_deg": 0, "stage": 1}
	])


func cargar_preset_iss(variante: int = 0) -> void:
	if variante == 1:
		# Carguero doble bloque RCS con los 3 módulos orbitales sobre puertos dedicados
		establecer_piezas([
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "puerto_acople", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "modulo_iss_energia", "grid_pos": Vector2i(0, 2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "puerto_acople", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "modulo_iss_habitacion", "grid_pos": Vector2i(-1, 2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "puerto_acople", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "modulo_iss_laboratorio", "grid_pos": Vector2i(1, 2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "rcs_fino", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "bloque_rcs", "grid_pos": Vector2i(-2, 0), "rot_deg": 90, "stage": 1},
			{"id_pieza": "bloque_rcs", "grid_pos": Vector2i(2, 0), "rot_deg": 270, "stage": 1}
		])
		return
	establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "puerto_acople", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "modulo_iss_energia", "grid_pos": Vector2i(0, 2), "rot_deg": 0, "stage": 1},
		{"id_pieza": "puerto_acople", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "modulo_iss_habitacion", "grid_pos": Vector2i(-1, 2), "rot_deg": 0, "stage": 1},
		{"id_pieza": "puerto_acople", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "modulo_iss_laboratorio", "grid_pos": Vector2i(1, 2), "rot_deg": 0, "stage": 1},
		{"id_pieza": "rcs_fino", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_micro", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_micro", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "bloque_rcs", "grid_pos": Vector2i(-2, 0), "rot_deg": 90, "stage": 1},
		{"id_pieza": "bloque_rcs", "grid_pos": Vector2i(2, 0), "rot_deg": 270, "stage": 1},
		{"id_pieza": "panel_solar_fijo", "grid_pos": Vector2i(-2, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "panel_solar_fijo", "grid_pos": Vector2i(2, 1), "rot_deg": 0, "stage": 1}
	])


func cargar_preset_luna(variante: int = 0) -> void:
	if variante == 1:
		# Alunizaje ligero con etapa de transferencia y tanque micro superior
		establecer_piezas([
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "patas_pesadas" if esta_pieza_desbloqueada("patas_pesadas") else "patas_aterrizaje", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "patas_pesadas" if esta_pieza_desbloqueada("patas_pesadas") else "patas_aterrizaje", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "panel_solar", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "espectrometro", "grid_pos": Vector2i(0, 2), "rot_deg": 0, "stage": 2}
		])
		return
	establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "panel_solar", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1}
	])


func cargar_preset_lado_oscuro(variante: int = 0) -> void:
	if variante == 1:
		establecer_piezas([
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "satelite_rep", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "banco_baterias", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "bateria_compacta", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 1}
		])
		return
	establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "satelite_rep", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "panel_solar", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 1}
	])


func cargar_preset_sol(variante: int = 0) -> void:
	if variante == 1:
		establecer_piezas([
			{"id_pieza": "escudo_ablativo", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "espectrometro", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1},
			{"id_pieza": "bateria_li", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "radiador_termico", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "radiador_termico", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 1}
		])
		return
	establecer_piezas([
		{"id_pieza": "escudo_carbono", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "espectrometro", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "radiador_termico", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "radiador_termico", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 1}
	])


func cargar_preset_marte(variante: int = 0) -> void:
	if variante == 1:
		# Entrada con Drogue + Principal + Escudo Ablativo inferior
		establecer_piezas([
			{"id_pieza": "paracaidas_principal", "grid_pos": Vector2i(0, 2), "rot_deg": 0, "stage": 2},
			{"id_pieza": "paracaidas_drogue", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 1},
			{"id_pieza": "computadora_vuelo", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "escudo_ablativo", "grid_pos": Vector2i(0, -2), "rot_deg": 180, "stage": 1},
			{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 2}
		])
		return
	establecer_piezas([
		{"id_pieza": "paracaidas_supersonico", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, -1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "escudo_carbono", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "computadora_vuelo", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 1}
	])


func cargar_preset_retorno_tierra(variante: int = 0) -> void:
	if variante == 1:
		# Aterrizaje asistido en Tierra Firme con patas + paracaídas
		establecer_piezas([
			{"id_pieza": "paracaidas_drogue", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "paracaidas_principal", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 2},
			{"id_pieza": "capsula_tripulada", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "patas_aterrizaje", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 2},
			{"id_pieza": "escudo_ablativo", "grid_pos": Vector2i(0, -1), "rot_deg": 180, "stage": 2},
			{"id_pieza": "desacoplador_axial", "grid_pos": Vector2i(0, -2), "rot_deg": 0, "stage": 1},
			{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, -3), "rot_deg": 0, "stage": 1},
			{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -4), "rot_deg": 0, "stage": 1}
		])
		return
	# Amerizaje en Océano con Cápsula Tripulada, Flotadores y Paracaídas Drogue + Principal
	establecer_piezas([
		{"id_pieza": "paracaidas_drogue", "grid_pos": Vector2i(0, 2), "rot_deg": 0, "stage": 2},
		{"id_pieza": "paracaidas_principal", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 2},
		{"id_pieza": "panel_retractil", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 2},
		{"id_pieza": "bateria_li", "grid_pos": Vector2i(1, 1), "rot_deg": 0, "stage": 2},
		{"id_pieza": "capsula_tripulada", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 2},
		{"id_pieza": "flotadores_amerizaje", "grid_pos": Vector2i(-1, 0), "rot_deg": 0, "stage": 2},
		{"id_pieza": "flotadores_amerizaje", "grid_pos": Vector2i(1, 0), "rot_deg": 0, "stage": 2},
		{"id_pieza": "escudo_ablativo", "grid_pos": Vector2i(0, -1), "rot_deg": 180, "stage": 2},
		{"id_pieza": "desacoplador_axial", "grid_pos": Vector2i(0, -2), "rot_deg": 0, "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, -3), "rot_deg": 0, "stage": 1},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -4), "rot_deg": 0, "stage": 1}
	])


func cargar_preset_arquetipo(mision_id: String = "", variante: int = 0) -> void:
	var target := mision_id if mision_id != "" else mision_actual
	match target:
		"lanzamiento":
			cargar_preset_lanzamiento(variante)
		"iss":
			cargar_preset_iss(variante)
		"luna":
			cargar_preset_luna(variante)
		"lado_oscuro":
			cargar_preset_lado_oscuro(variante)
		"sol":
			cargar_preset_sol(variante)
		"marte":
			cargar_preset_marte(variante)
		"retorno_tierra":
			cargar_preset_retorno_tierra(variante)


func establecer_piezas(nuevas: Array) -> void:
	piezas_instaladas = RocketSolverScript.normalize_parts(nuevas, catalogo_piezas)
	recalcular_stats()


func calcular_estadisticas_nave(piezas: Array[Dictionary] = piezas_instaladas) -> Dictionary:
	var norm := RocketSolverScript.normalize_parts(piezas, catalogo_piezas)
	var grav_actual: float = float(obtener_config_mision_actual().get("gravedad", 0.0))
	var solver_res := RocketSolverScript.solve_staging(norm, catalogo_piezas, grav_actual)
	var conn: Dictionary = solver_res.get("connectivity", {})
	var core_pos: Vector2i = conn.get("core_pos", Vector2i.ZERO)
	var disconnected_indices: Array = conn.get("disconnected_indices", [])
	var flex_risk_indices: Array = conn.get("flex_risk_indices", [])

	var costo_total: int = 0
	var masa_total: float = 0.0
	var momento_ponderado := Vector2.ZERO
	var combustible_max: float = 0.0
	var energia_max: float = 50.0 # Reserva base del chasis
	var balance_energetico: float = 0.0
	var balance_rtg_sombra: float = 0.0
	var empuje_total: float = 0.0
	var ciencia_potencial: int = 0
	var tiene_nucleo: bool = false
	var es_nucleo_estacion: bool = false
	var es_estanco: bool = false
	var tiene_eva: bool = false
	var eva_kits_total: int = 0
	var tiene_rover: bool = false
	var tiene_puerto: bool = false
	var tiene_puerto_transferencia: bool = false
	var tiene_motor: bool = false
	var tiene_rcs_fino: bool = false
	var patas_count: int = 0
	var max_amortiguacion: float = 2.5
	var repetidor_count: int = 0
	var radiador_count: int = 0
	var enfriamiento_total: float = 0.0
	var tiene_escudo_frontal: bool = false
	var tiene_escudo: bool = false
	var ablativo_total: float = 0.0
	var paracaidas_count: int = 0
	var frenado_aero_total: float = 0.0
	var computadora_count: int = 0
	var reduccion_lag_total: float = 0.0
	var estabilizacion_avionica: float = 0.0
	var drag_reduction_total: float = 0.0
	var tiene_cofia: bool = false
	var tiene_espectrometro: bool = false
	var espectrometro_lado: int = 0
	var tiene_taladro: bool = false
	var piezas_fragiles: int = 0
	var modulos_iss: Array[String] = []
	var modulos_iss_puertos: Array[Dictionary] = []
	var locked_parts: Array[String] = []
	var errores: Array[String] = []
	var advertencias: Array[String] = []

	var pos_lookup: Dictionary = {}
	for p in norm:
		pos_lookup[p.get("grid_pos", Vector2i.ZERO)] = p

	for item in norm:
		var id_pieza: String = str(item.get("id_pieza", ""))
		if not catalogo_piezas.has(id_pieza):
			continue
		var datos: Dictionary = catalogo_piezas[id_pieza]
		var params: Dictionary = item.get("params", {})
		var masses := RocketSolverScript.part_masses(id_pieza, datos, params)
		var masa_pieza: float = float(masses["wet"])
		var grid_pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var rot_deg: int = int(item.get("rot_deg", 0))

		if not esta_pieza_desbloqueada(id_pieza) and not locked_parts.has(id_pieza):
			locked_parts.append(id_pieza)

		costo_total += int(datos.get("costo", 0))
		masa_total += masa_pieza
		momento_ponderado += Vector2(grid_pos.x, grid_pos.y) * masa_pieza
		combustible_max += float(masses["fuel_units"])
		energia_max += float(datos.get("capacidad_bat", 0.0))
		var e_val := float(datos.get("energia", 0.0))
		balance_energetico += e_val
		if bool(datos.get("independiente_sol", false)) or e_val < 0.0:
			balance_rtg_sombra += e_val
		ciencia_potencial += int(datos.get("ciencia", 0))

		var tipo: String = str(datos.get("tipo", ""))
		if tipo == "nucleo":
			tiene_nucleo = true
			if bool(datos.get("es_nucleo_estacion", false)):
				es_nucleo_estacion = true
			if bool(datos.get("estanco", false)):
				es_estanco = true
			if bool(datos.get("soporta_eva", false)):
				tiene_eva = true
				eva_kits_total += int(datos.get("eva_kits", 0))
		elif tipo == "eva":
			tiene_eva = true
			eva_kits_total += int(datos.get("eva_kits", 0))
		elif tipo == "flotacion":
			if bool(datos.get("estanco", false)):
				es_estanco = true
		elif tipo == "rover":
			tiene_rover = true
		elif tipo == "puerto":
			tiene_puerto = true
			if bool(datos.get("es_puerto_transferencia", false)):
				tiene_puerto_transferencia = true
		elif tipo == "aerodinamica":
			drag_reduction_total += float(datos.get("drag_reduction", 0.0))
			if bool(datos.get("blindaje_cofia", false)):
				tiene_cofia = true
		elif tipo == "motor":
			tiene_motor = true
			empuje_total += float(datos.get("empuje", 0.0)) * float(params.get("thrust_limit", 1.0))
			if bool(datos.get("es_rcs_fino", false)):
				tiene_rcs_fino = true
		elif tipo == "aterrizaje":
			patas_count += 1
			max_amortiguacion = maxf(max_amortiguacion, float(datos.get("amortiguacion", 5.0)))
		elif tipo == "repetidor":
			repetidor_count += 1
			piezas_fragiles += 1
		elif tipo == "panel_solar":
			if not bool(datos.get("retractil", false)):
				piezas_fragiles += 1
		elif tipo == "escudo_termico":
			tiene_escudo = true
			ablativo_total += float(datos.get("ablativo_max", 100.0))
			if (grid_pos == Vector2i(0, 1)) or (grid_pos.y > core_pos.y and rot_deg == 0):
				tiene_escudo_frontal = true
		elif tipo == "paracaidas":
			paracaidas_count += 1
			frenado_aero_total += float(datos.get("frenado_aero", 0.0))
		elif tipo == "avionica" or tipo == "antena":
			computadora_count += 1
			reduccion_lag_total += float(datos.get("reduccion_lag", 0.0))
			estabilizacion_avionica = maxf(estabilizacion_avionica, float(datos.get("estabilizacion", 0.0)))
		elif tipo == "radiador":
			radiador_count += 1
			enfriamiento_total += float(datos.get("enfriamiento", 0.0))
		elif id_pieza in ["espectrometro", "magnetometro_solar"]:
			tiene_espectrometro = true
			if espectrometro_lado == 0:
				espectrometro_lado = grid_pos.x if grid_pos.x != 0 else 1
		elif id_pieza == "taladro_muestras":
			tiene_taladro = true
		elif tipo == "modulo_iss":
			var fase: String = str(datos.get("fase_iss", ""))
			if fase != "" and not modulos_iss.has(fase):
				modulos_iss.append(fase)
			var attached_to_port := false
			var port_dir := Vector2i.ZERO
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var nb: Dictionary = pos_lookup.get(grid_pos + d, {})
				if not nb.is_empty():
					var nb_tipo := str(catalogo_piezas.get(str(nb.get("id_pieza", "")), {}).get("tipo", ""))
					if nb_tipo in ["puerto", "desacoplador"]:
						attached_to_port = true
						port_dir = -d
						break
			modulos_iss_puertos.append({
				"fase": fase,
				"grid_pos": grid_pos,
				"rot_deg": rot_deg,
				"en_puerto": attached_to_port,
				"cara": port_dir
			})

	var tiene_patas: bool = patas_count > 0
	var tiene_repetidor: bool = repetidor_count > 0
	var tiene_radiador: bool = radiador_count > 0
	var tiene_paracaidas: bool = paracaidas_count > 0
	var tiene_computadora: bool = computadora_count > 0
	var latencia_base: float = float(obtener_config_mision_actual().get("latencia_base", 0.0))
	var latencia_entrada_seg: float = 0.0
	if mision_actual == "marte" or latencia_base > 0.0:
		latencia_entrada_seg = maxf(0.35, (latencia_base if latencia_base > 0.0 else 1.5) - reduccion_lag_total)

	var twr_mision: float = 0.0
	var stages_info: Array = solver_res.get("stages", [])
	for st_info in stages_info:
		if float(st_info.get("thrust", 0.0)) > 0.0:
			twr_mision = float(st_info.get("twr", 0.0))
			break
	if twr_mision <= 0.0 and masa_total > 0.0:
		var g_ref := grav_actual if grav_actual > 0.0 else RocketSolverScript.G0
		twr_mision = (empuje_total * RocketSolverScript.ENGINE_FORCE_SCALE) / (masa_total * g_ref)

	var deltav_total: float = float(solver_res.get("total_deltav", 0.0))
	var burn_time_total: float = float(solver_res.get("total_burn_time_s", 0.0))

	var centro_masa_offset := Vector2.ZERO
	if masa_total > 0.0:
		centro_masa_offset = momento_ponderado / masa_total

	if norm.is_empty():
		errores.append(tr_ui("gs_err_empty"))
	if not tiene_nucleo:
		errores.append(tr_ui("gs_err_core"))
	if not norm.is_empty() and tiene_nucleo and not disconnected_indices.is_empty():
		errores.append(tr_ui("gs_err_disconnected"))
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
	if not locked_parts.is_empty():
		errores.append(tr_ui("gs_err_locked", [", ".join(locked_parts)]))

	if not flex_risk_indices.is_empty():
		advertencias.append(tr_ui("gs_err_flex", [flex_risk_indices.size()]))

	return {
		"costo_total": costo_total,
		"masa_total": masa_total,
		"wet_mass_kg": float(solver_res.get("wet_mass_kg", masa_total)),
		"dry_mass_kg": float(solver_res.get("dry_mass_kg", masa_total)),
		"propellant_mass_kg": float(solver_res.get("propellant_mass_kg", 0.0)),
		"centro_masa_offset": centro_masa_offset,
		"combustible_max": combustible_max,
		"energia_max": energia_max,
		"balance_energetico": balance_energetico,
		"balance_rtg_sombra": balance_rtg_sombra,
		"empuje_total": empuje_total,
		"ciencia_potencial": ciencia_potencial,
		"deltav_total": deltav_total,
		"burn_time_total": burn_time_total,
		"stages": stages_info,
		"stage_count": int(solver_res.get("stage_count", 1)),
		"has_disconnected": not disconnected_indices.is_empty(),
		"disconnected_indices": disconnected_indices,
		"flex_risk_indices": flex_risk_indices,
		"flex_penalty": float(conn.get("flex_penalty", 0.0)),
		"free_adjacent_slots": conn.get("free_adjacent_slots", []),
		"tiene_nucleo": tiene_nucleo,
		"es_nucleo_estacion": es_nucleo_estacion,
		"es_estanco": es_estanco,
		"tiene_eva": tiene_eva,
		"eva_kits_total": eva_kits_total,
		"tiene_rover": tiene_rover,
		"tiene_puerto": tiene_puerto,
		"tiene_puerto_transferencia": tiene_puerto_transferencia,
		"tiene_motor": tiene_motor,
		"tiene_rcs_fino": tiene_rcs_fino,
		"tiene_patas": tiene_patas,
		"patas_count": patas_count,
		"max_amortiguacion": max_amortiguacion,
		"tiene_repetidor": tiene_repetidor,
		"repetidor_count": repetidor_count,
		"tiene_escudo": tiene_escudo,
		"tiene_escudo_frontal": tiene_escudo_frontal,
		"ablativo_total": ablativo_total,
		"tiene_paracaidas": tiene_paracaidas,
		"paracaidas_count": paracaidas_count,
		"frenado_aero_total": frenado_aero_total,
		"tiene_computadora": tiene_computadora,
		"computadora_count": computadora_count,
		"estabilizacion_avionica": estabilizacion_avionica,
		"latencia_entrada_seg": latencia_entrada_seg,
		"drag_reduction_total": clampf(drag_reduction_total, 0.0, 0.65),
		"tiene_cofia": tiene_cofia,
		"tiene_radiador": tiene_radiador,
		"radiador_count": radiador_count,
		"enfriamiento_total": enfriamiento_total,
		"tiene_espectrometro": tiene_espectrometro,
		"espectrometro_lado": espectrometro_lado,
		"tiene_taladro": tiene_taladro,
		"piezas_fragiles": piezas_fragiles,
		"twr_mision": twr_mision,
		"modulos_iss": modulos_iss,
		"modulos_iss_puertos": modulos_iss_puertos,
		"locked_parts": locked_parts,
		"advertencias": advertencias,
		"errores": errores,
		"es_valida": errores.is_empty()
	}


func recalcular_stats() -> Dictionary:
	var resumen := calcular_estadisticas_nave(piezas_instaladas)
	telemetria["stats_hangar"] = resumen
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
	var bus := get_node_or_null("/root/MissionLogBus")
	if bus != null and bus.has_method("limpiar"):
		bus.limpiar()
		var nombre_m: String = str(obtener_config_mision_actual().get("nombre", mision_actual))
		bus.registrar("INFO", tr_es_en("Despegue / inicio de vuelo: %s" % nombre_m, "Liftoff / flight start: %s" % nombre_m))
	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm != null and chm.has_method("inicializar_desde_gamestate"):
		chm.inicializar_desde_gamestate()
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
		if low.find("fallo") >= 0 or low.find("crítico") >= 0 or low.find("critical") >= 0 or low.find("apagón") >= 0 or low.find("blackout") >= 0 or low.find("rotas") >= 0 or low.find("broken") >= 0 or low.find("impacto") >= 0:
			sev = "crit"
		elif low.find("sin ") >= 0 or low.find("no ") >= 0 or low.find("insufficient") >= 0 or low.find("insuficiente") >= 0 or low.find("peligros") >= 0 or low.find("asimétrico") >= 0 or low.find("asymmetric") >= 0 or low.find("negativo") >= 0 or low.find("negative") >= 0 or low.find("reserva") >= 0 or low.find("reserve") >= 0 or low.find("frágil") >= 0 or low.find("fragile") >= 0 or low.find("ajustada") >= 0 or low.find("tight") >= 0:
			sev = "warn"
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
	var autopiloto_total := bool(resumen.get("autopiloto_total_usado", telemetria.get("autopiloto_ratio", 0.0) >= 0.85))
	var rango := "C"
	if casco >= 95.0 and score >= 82.0:
		rango = "S"
	elif score >= 68.0:
		rango = "A"
	elif score >= 50.0:
		rango = "B"
	if autopiloto_total and not modo_sandbox:
		if rango == "S":
			rango = "A"
	return rango


func finalizar_mision(exito: bool, resumen: Dictionary) -> void:
	var resumen_completo: Dictionary = resumen.duplicate(true)
	resumen_completo["exito"] = exito
	resumen_completo["mision"] = mision_actual
	resumen_completo["decisiones_log"] = telemetria.get("decisiones_log", []).duplicate()
	resumen_completo["decisiones_estructuradas"] = telemetria.get("decisiones_estructuradas", []).duplicate(true)
	resumen_completo["bitacora_eventos"] = telemetria.get("bitacora_eventos", []).duplicate(true)
	resumen_completo["estado_subsistemas"] = telemetria.get("estado_subsistemas", {}).duplicate(true)
	var sci_raw := int(telemetria.get("ciencia_obtenida", 0))
	if bool(telemetria.get("autopiloto_ratio", 0.0) >= 0.85) and not modo_sandbox:
		sci_raw = int(round(float(sci_raw) * 0.8))
	resumen_completo["ciencia_obtenida"] = sci_raw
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
		if DisplayServer.get_name() != "headless":
			guardar_campana()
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
		serialized.append({
			"id_pieza": str(p.get("id_pieza", "")),
			"x": gp.x,
			"y": gp.y,
			"rot_deg": int(p.get("rot_deg", 0)),
			"stage": int(p.get("stage", 1)),
			"params": p.get("params", {})
		})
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
				"grid_pos": Vector2i(int(item.get("x", 0)), int(item.get("y", 0))),
				"rot_deg": int(item.get("rot_deg", 0)),
				"stage": int(item.get("stage", 1)),
				"params": item.get("params", {})
			})
	if lista.is_empty():
		return false
	establecer_piezas(lista)
	return true


func listar_blueprints_mision() -> Array[String]:
	var slots: Array[String] = []
	if not FileAccess.file_exists(BLUEPRINTS_PATH):
		return slots
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BLUEPRINTS_PATH))
	if not (parsed is Dictionary):
		return slots
	var prefix := "%s_" % mision_actual
	for k in parsed.keys():
		var ks := str(k)
		if ks.begins_with(prefix):
			slots.append(ks.substr(prefix.length()))
	slots.sort()
	return slots


func obtener_deltav_estimado() -> float:
	var s: Dictionary = telemetria.get("stats_hangar", {})
	if s.is_empty():
		s = calcular_estadisticas_nave(piezas_instaladas)
	return float(s.get("deltav_total", 0.0))


func obtener_siguiente_mision(id_actual: String = "") -> String:
	var cur := id_actual if id_actual != "" else mision_actual
	var orden := ["lanzamiento", "iss", "luna", "lado_oscuro", "marte", "sol", "retorno_tierra"]
	var idx := orden.find(cur)
	if idx >= 0 and idx + 1 < orden.size():
		return orden[idx + 1]
	return ""
