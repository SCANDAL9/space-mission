class_name Localization
extends RefCounted

## Centralized bilingual localization table (Spanish "es" / English "en")
## for Odisea Orbital UI, catalog, engineering diagnostics, flight controls, and missions.

const MISSION_TEXTS: Dictionary = {
	"lanzamiento": {
		"es": {
			"nombre": "Lanzamiento Tierra → Órbita",
			"subtitulo": "Ascenso Max-Q y Separación de Etapas",
			"descripcion": "Despega desde superficie terrestre (9.81 m/s²), ejecuta Gravity Turn en Max-Q, separa Etapa 1 + cofia e inyecta en órbita LEO estable."
		},
		"en": {
			"nombre": "Earth Launch → Orbit",
			"subtitulo": "Max-Q Ascent & Multi-Stage Separation",
			"descripcion": "Launch against Earth gravity (9.81 m/s²), fly a clean Gravity Turn through Max-Q, stage away boosters/fairing, and circularize into stable LEO."
		}
	},
	"luna": {
		"es": {
			"nombre": "Alunizaje Clásico",
			"subtitulo": "Cara visible de la Luna",
			"descripcion": "Equilibra empuje, combustible y patas de aterrizaje resistentes para descender a < 5.0 m/s sin atmósfera."
		},
		"en": {
			"nombre": "Classic Moon Landing",
			"subtitulo": "Near Side of the Moon",
			"descripcion": "Balance thrust, fuel, and sturdy landing legs to touch down under 5.0 m/s with zero atmosphere."
		}
	},
	"lado_oscuro": {
		"es": {
			"nombre": "El Lado Oscuro",
			"subtitulo": "Cara oculta de la Luna",
			"descripcion": "Equipa un satélite repetidor para soltar en órbita o baterías extra para cruzar la zona ciega."
		},
		"en": {
			"nombre": "Dark Side of the Moon",
			"subtitulo": "Lunar Far Side",
			"descripcion": "Equip an orbital relay satellite to deploy in sunlight or carry extra batteries across the blackout zone."
		}
	},
	"sol": {
		"es": {
			"nombre": "Sonda al Sol",
			"subtitulo": "Estilo Parker Probe",
			"descripcion": "Escudo térmico frontal obligatorio y radiadores para resistir radiación solar extrema."
		},
		"en": {
			"nombre": "Solar Probe",
			"subtitulo": "Parker Probe Style",
			"descripcion": "Mandatory frontal heat shield and radiators required to survive extreme solar radiation."
		}
	},
	"marte": {
		"es": {
			"nombre": "Descenso en Marte",
			"subtitulo": "Atmósfera y Latencia",
			"descripcion": "Entrada atmosférica con paracaídas supersónico, escudo térmico y latencia de comunicaciones de 1.5 s (reducida con Computadora de Vuelo)."
		},
		"en": {
			"nombre": "Mars Descent",
			"subtitulo": "Atmosphere & Latency",
			"descripcion": "Atmospheric entry with supersonic parachute, heat shield, and 1.5 s Earth-Mars input lag (reduced by Flight Computer)."
		}
	},
	"iss": {
		"es": {
			"nombre": "Ensamblaje ISS",
			"subtitulo": "Estación en Órbita (0G)",
			"descripcion": "Construye módulos de la estación por fases (Energía, Habitación, Laboratorio) y acopla a < 0.5 m/s en gravedad cero."
		},
		"en": {
			"nombre": "ISS Assembly",
			"subtitulo": "Orbiting Station (0G)",
			"descripcion": "Build station modules in phases (Power, Habitat, Laboratory) and dock below 0.5 m/s in zero gravity."
		}
	},
	"retorno_tierra": {
		"es": {
			"nombre": "Retorno a Tierra (Océano / Tierra)",
			"subtitulo": "Desorbitado, Plasma y Amerizaje",
			"descripcion": "Desorbita desde espacio profundo, sobrevive la reentrada hipersónica con escudo ablativo, despliega paracaídas secuenciales y elige amerizaje o tierra firme."
		},
		"en": {
			"nombre": "Earth Return (Ocean / Land)",
			"subtitulo": "Deorbit, Hypersonic Entry & Splashdown",
			"descripcion": "Deorbit from space, survive blackout plasma behind an ablative shield, deploy sequential chutes, and choose ocean splashdown or dry touchdown."
		}
	}
}

const PART_TEXTS: Dictionary = {
	"nucleo_comando": {
		"es": {"nombre": "Núcleo de Comando", "descripcion": "Módulo central presurizado con aviónica y puerto de control."},
		"en": {"nombre": "Command Core", "descripcion": "Pressurized central module housing avionics and flight control."}
	},
	"motor_quimico": {
		"es": {"nombre": "Motor Químico", "descripcion": "Alto empuje para maniobras rápidas y descenso planetario."},
		"en": {"nombre": "Chemical Engine", "descripcion": "High-thrust thruster for rapid burns and planetary descent."}
	},
	"motor_ionico": {
		"es": {"nombre": "Motor Iónico", "descripcion": "Muy eficiente en combustible, pero exige alta generación eléctrica."},
		"en": {"nombre": "Ion Thruster", "descripcion": "Highly fuel-efficient engine requiring steady electrical generation."}
	},
	"rcs_fino": {
		"es": {"nombre": "Propulsores RCS Finos", "descripcion": "Micro-propulsores de precisión para acoplamiento orbital (< 0.5 m/s)."},
		"en": {"nombre": "Fine RCS Thrusters", "descripcion": "Precision micro-thrusters built for orbital docking (< 0.5 m/s)."}
	},
	"tanque_std": {
		"es": {"nombre": "Tanque Combustible", "descripcion": "Reserva estándar de propelente para motores y RCS."},
		"en": {"nombre": "Fuel Tank", "descripcion": "Standard propellant reserve feeding main engines and RCS."}
	},
	"panel_solar": {
		"es": {"nombre": "Panel Solar", "descripcion": "Genera energía continua mientras haya iluminación solar."},
		"en": {"nombre": "Solar Panel", "descripcion": "Generates continuous electrical power while exposed to sunlight."}
	},
	"bateria_li": {
		"es": {"nombre": "Batería Litio", "descripcion": "Aumenta la capacidad total de almacenamiento eléctrico."},
		"en": {"nombre": "Lithium Battery", "descripcion": "Expands total onboard electrical energy storage."}
	},
	"escudo_carbono": {
		"es": {"nombre": "Escudo Térmico", "descripcion": "Protege la nave contra radiación extrema y reentrada."},
		"en": {"nombre": "Heat Shield", "descripcion": "Protects the spacecraft from extreme solar flux and entry heating."}
	},
	"espectrometro": {
		"es": {"nombre": "Espectrómetro", "descripcion": "Instrumento científico de alto valor para recolección orbital."},
		"en": {"nombre": "Spectrometer", "descripcion": "High-value scientific spectrometer for orbital and coronal scans."}
	},
	"satelite_rep": {
		"es": {"nombre": "Satélite Repetidor", "descripcion": "Mantiene enlace de telemetría en órbita oculta."},
		"en": {"nombre": "Relay Satellite", "descripcion": "Maintains telemetry link while flying behind the Moon."}
	},
	"modulo_iss_energia": {
		"es": {"nombre": "Módulo ISS: Energía", "descripcion": "Armazón solar principal para alimentar la Estación Espacial."},
		"en": {"nombre": "ISS Module: Power", "descripcion": "Main solar truss providing power to the Space Station."}
	},
	"modulo_iss_habitacion": {
		"es": {"nombre": "Módulo ISS: Habitación", "descripcion": "Módulo presurizado habitable para la tripulación orbital."},
		"en": {"nombre": "ISS Module: Habitat", "descripcion": "Pressurized crew living quarters for orbital operations."}
	},
	"modulo_iss_laboratorio": {
		"es": {"nombre": "Módulo ISS: Laboratorio", "descripcion": "Laboratorio de microgravedad para experimentos científicos."},
		"en": {"nombre": "ISS Module: Laboratory", "descripcion": "Microgravity research laboratory for orbital science."}
	},
	"patas_aterrizaje": {
		"es": {"nombre": "Patas de Aterrizaje", "descripcion": "Tren telescópico que absorbe impactos verticales hasta 5.0 m/s en superficie."},
		"en": {"nombre": "Landing Legs", "descripcion": "Telescopic landing gear rated for vertical touchdowns up to 5.0 m/s."}
	},
	"radiador_termico": {
		"es": {"nombre": "Radiador Térmico", "descripcion": "Aletas disipadoras que expulsan calor extremo hacia el espacio profundo."},
		"en": {"nombre": "Thermal Radiator", "descripcion": "Heat-rejection fins that radiate extreme thermal load into deep space."}
	},
	"paracaidas_supersonico": {
		"es": {"nombre": "Paracaídas Supersónico", "descripcion": "Canopia de entrada atmosférica que frena drásticamente el descenso en Marte al desplegarse ([P])."},
		"en": {"nombre": "Supersonic Parachute", "descripcion": "Atmospheric entry canopy that dramatically slows Mars descent once deployed ([P])."}
	},
	"computadora_vuelo": {
		"es": {"nombre": "Computadora de Vuelo", "descripcion": "Aviónica predictiva autónoma que reduce el Input Lag Tierra-Marte de 1.5 s a 0.5 s y atenúa turbulencias."},
		"en": {"nombre": "Flight Computer", "descripcion": "Autonomous predictive avionics cutting Earth-Mars input lag from 1.5 s to 0.5 s and damping turbulence."}
	},
	"nucleo_sonda": {
		"es": {"nombre": "Núcleo Sonda Ligera", "descripcion": "Bus compacto no tripulado de mínima masa y bajo consumo eléctrico."},
		"en": {"nombre": "Light Probe Core", "descripcion": "Compact unmanned spacecraft bus with ultra-low mass and power draw."}
	},
	"capsula_tripulada": {
		"es": {"nombre": "Cápsula Tripulada", "descripcion": "Cabina presurizada estanca para amerizaje en océano, resistente al calor y equipada con salida EVA."},
		"en": {"nombre": "Crewed Capsule", "descripcion": "Watertight pressurized capsule rated for ocean splashdown, entry heating, and EVA sorties."}
	},
	"nucleo_estacion": {
		"es": {"nombre": "Núcleo de Estación", "descripcion": "Nodo orbital con ruedas de reacción pesadas; permite persistir estaciones propias en órbita."},
		"en": {"nombre": "Station Hub Core", "descripcion": "Orbital node with heavy reaction wheels; enables persistent player orbital depots."}
	},
	"esclusa_eva": {
		"es": {"nombre": "Esclusa EVA", "descripcion": "Compartimento extravehicular con jetpack RCS y kit de soldadura (repara piezas averiadas hasta ~75%)."},
		"en": {"nombre": "EVA Airlock", "descripcion": "Extravehicular hatch housing RCS jetpack and weld repair kit (restores damaged parts up to ~75%)."}
	},
	"desacoplador_axial": {
		"es": {"nombre": "Desacoplador Axial", "descripcion": "Anillo pirotécnico en línea que separa etapas gastadas en vuelo con impulso limpio."},
		"en": {"nombre": "Axial Decoupler", "descripcion": "Inline pyrotechnic ring that cleanly jettisons spent rocket stages mid-flight."}
	},
	"desacoplador_radial": {
		"es": {"nombre": "Desacoplador Radial", "descripcion": "Pilón lateral expulsable para cohetes paralelos, tanques auxiliares o carga externa."},
		"en": {"nombre": "Radial Decoupler", "descripcion": "Side-mounted separation pylon for strap-on boosters, drop tanks, or external payloads."}
	},
	"viga_truss": {
		"es": {"nombre": "Viga Cercha (Truss)", "descripcion": "Bastidor reticular ultraligero que refuerza brazos largos y elimina flexión estructural."},
		"en": {"nombre": "Structural Truss", "descripcion": "Ultralight lattice beam stiffening long horizontal or vertical assemblies against flex."}
	},
	"puntal_refuerzo": {
		"es": {"nombre": "Puntal de Refuerzo", "descripcion": "Tirante rígido anti-flexión imprescindible para naves altas o alas largas bajo altas G."},
		"en": {"nombre": "Reinforcement Strut", "descripcion": "Rigid anti-flex brace protecting tall rockets and wide wings under high-G burns."}
	},
	"cono_aerodinamico": {
		"es": {"nombre": "Cono Aerodinámico", "descripcion": "Ojiva frontal perfilada que reduce significativamente la resistencia del aire y el calentamiento Max-Q."},
		"en": {"nombre": "Aerodynamic Nosecone", "descripcion": "Streamlined nose cap sharply lowering atmospheric drag and Max-Q heating."}
	},
	"cofia_aerodinamica": {
		"es": {"nombre": "Cofia Aerodinámica", "descripcion": "Carcasa eyectable por etapas que blinda paneles, antenas y sensores frágiles durante el ascenso."},
		"en": {"nombre": "Payload Fairing", "descripcion": "Stage-jettisoned shell shielding fragile panels, antennas, and sensors during atmospheric ascent."}
	},
	"puerto_acople": {
		"es": {"nombre": "Puerto de Acople", "descripcion": "Anillo activo de acoplamiento para montar módulos ISS reales o atracar con estaciones en órbita."},
		"en": {"nombre": "Docking Port", "descripcion": "Active docking ring required to carry visible ISS modules or dock with orbital stations."}
	},
	"puerto_transferencia": {
		"es": {"nombre": "Puerto de Transferencia", "descripcion": "Anillo de acople con colectores de combustible líquido, monopropelente y energía para estaciones cisterna."},
		"en": {"nombre": "Transfer Docking Port", "descripcion": "Fluid & power transfer ring enabling live propellant refueling from orbital tanker stations."}
	},
	"motor_ascenso": {
		"es": {"nombre": "Motor de Ascenso", "descripcion": "Propulsor de altísimo empuje optimizado para la Etapa 1 en atmósfera densa terrestre."},
		"en": {"nombre": "Ascent Engine", "descripcion": "High-thrust sea-level booster engine engineered for heavy Stage 1 liftoff."}
	},
	"motor_criogenico": {
		"es": {"nombre": "Motor Criogénico", "descripcion": "Altísimo impulso específico (445 s) en vacío; bajo empuje al nivel del mar, ideal para etapa superior."},
		"en": {"nombre": "Cryogenic Engine", "descripcion": "Ultra-high vacuum Isp (445 s) upper-stage engine; modest sea-level thrust."}
	},
	"acelerador_solido": {
		"es": {"nombre": "Acelerador Sólido (SRB)", "descripcion": "Propulsor sólido económico de gran empuje sin regulación de potencia una vez encendido."},
		"en": {"nombre": "Solid Rocket Booster (SRB)", "descripcion": "Low-cost high-thrust solid booster; burns at 100% until burnout once ignited."}
	},
	"motor_vernier": {
		"es": {"nombre": "Motor Vernier", "descripcion": "Propulsor direccional con gimbal ampliado (±8°) para gobernar cohetes pesados y largos."},
		"en": {"nombre": "Vernier Engine", "descripcion": "Wide-gimbal (±8°) steering engine ideal for long multi-stage vehicles."}
	},
	"bloque_rcs": {
		"es": {"nombre": "Bloque RCS 4-Vías", "descripcion": "Clúster compacto de toberas de actitud y traslación fina en el plano orbital."},
		"en": {"nombre": "4-Way RCS Block", "descripcion": "Compact four-nozzle attitude and precision orbital translation cluster."}
	},
	"tanque_micro": {
		"es": {"nombre": "Tanque Micro", "descripcion": "Depósito ligero para sondas compactas y etapas orbitales pequeñas."},
		"en": {"nombre": "Micro Tank", "descripcion": "Lightweight propellant drum for compact probes and small upper stages."}
	},
	"tanque_jumbo": {
		"es": {"nombre": "Tanque Jumbo (Etapa 1)", "descripcion": "Gran depósito cilíndrico de alta capacidad optimizado para primeras etapas terrestres."},
		"en": {"nombre": "Jumbo Tank (Stage 1)", "descripcion": "Large-capacity cylindrical propellant tank sized for first-stage boosters."}
	},
	"tanque_cisterna": {
		"es": {"nombre": "Tanque Cisterna Orbital", "descripcion": "Depósito de almacenamiento masivo diseñado para abastecer estaciones orbitales propias."},
		"en": {"nombre": "Orbital Tanker Drum", "descripcion": "Massive storage drum built to stock persistent orbital refueling depots."}
	},
	"tanque_criogenico": {
		"es": {"nombre": "Tanque Criogénico", "descripcion": "Depósito aislado LH2/LOX con mayor rendimiento de Delta-V por kilogramo."},
		"en": {"nombre": "Cryogenic Tank", "descripcion": "Insulated LH2/LOX tank delivering higher Delta-V per kilogram."}
	},
	"tanque_rcs": {
		"es": {"nombre": "Tanque Monopropelente RCS", "descripcion": "Reserva dedicada ligera de hidracina para propulsores RCS y acoplamientos prolongados."},
		"en": {"nombre": "RCS Monopropellant Tank", "descripcion": "Lightweight hydrazine reserve feeding RCS attitude and docking thrusters."}
	},
	"panel_solar_fijo": {
		"es": {"nombre": "Panel Solar Fijo", "descripcion": "Ala fotovoltaica ligera de perfil rígido para órbitas libres de fricción."},
		"en": {"nombre": "Fixed Solar Panel", "descripcion": "Lightweight rigid photovoltaic wing suited to vacuum flight."}
	},
	"panel_retractil": {
		"es": {"nombre": "Panel Solar Retráctil", "descripcion": "Matriz blindada que se pliega automáticamente durante reentrada o atmósfera para no romperse."},
		"en": {"nombre": "Retractable Solar Array", "descripcion": "Armored array that folds safely away during atmospheric ascent or re-entry."}
	},
	"bateria_compacta": {
		"es": {"nombre": "Batería Compacta", "descripcion": "Celda ligera de reserva para sondas pequeñas o sistemas de emergencia."},
		"en": {"nombre": "Compact Battery", "descripcion": "Light reserve cell for small probes and backup avionics."}
	},
	"banco_baterias": {
		"es": {"nombre": "Banco de Baterías", "descripcion": "Módulo eléctrico de gran capacidad ideal para eclipses prolongados o motores iónicos."},
		"en": {"nombre": "Battery Bank", "descripcion": "High-capacity energy pack ideal for deep lunar night or ion propulsion."}
	},
	"rtg_nuclear": {
		"es": {"nombre": "Generador RTG Nuclear", "descripcion": "Fuente térmica de radioisótopos: genera energía constante incluso en sombra total o el Lado Oscuro."},
		"en": {"nombre": "RTG Nuclear Generator", "descripcion": "Radioisotope thermoelectric power source running continuously even in total lunar shadow."}
	},
	"escudo_ablativo": {
		"es": {"nombre": "Escudo Ablativo", "descripcion": "Escudo térmico consumible que sacrifica su recubrimiento PICA para disipar reentradas y llamaradas CME."},
		"en": {"nombre": "Ablative Heat Shield", "descripcion": "Consumable PICA heat shield dissipating extreme entry plasma and solar CME blasts."}
	},
	"escudo_ligero": {
		"es": {"nombre": "Escudo Térmico Ligero", "descripcion": "Losetas cerámicas de baja masa para frenado moderado en Marte o órbita alta."},
		"en": {"nombre": "Light Heat Shield", "descripcion": "Low-mass ceramic tiles suited to moderate Mars or upper-atmosphere aero-braking."}
	},
	"radiador_fijo": {
		"es": {"nombre": "Radiador Fijo", "descripcion": "Panel emisor compacto de bajo costo energético para enfriamiento continuo."},
		"en": {"nombre": "Fixed Radiator", "descripcion": "Compact passive/active heat-rejection panel with low electrical draw."}
	},
	"radiador_retractil": {
		"es": {"nombre": "Radiador Retráctil", "descripcion": "Aletas de altísima disipación plegables para resistir perihelio solar y tormentas CME."},
		"en": {"nombre": "Retractable Radiator", "descripcion": "High-flux folding cooling fins built for solar perihelion and CME survival."}
	},
	"patas_ligeras": {
		"es": {"nombre": "Patas Ligeras", "descripcion": "Tren compacto de baja masa para sondas lunares (hasta 4.2 m/s)."},
		"en": {"nombre": "Light Landing Legs", "descripcion": "Low-mass tripod struts for lunar probes (rated up to 4.2 m/s)."}
	},
	"patas_pesadas": {
		"es": {"nombre": "Patas Pesadas", "descripcion": "Tren ancho con amortiguadores hidráulicos reforzados para aterrizajes duros hasta 7.5 m/s."},
		"en": {"nombre": "Heavy Landing Gear", "descripcion": "Wide hydraulic shock-absorbing legs surviving hard touchdowns up to 7.5 m/s."}
	},
	"flotadores_amerizaje": {
		"es": {"nombre": "Flotadores de Amerizaje", "descripcion": "Collarín neumático de flotación estable que evita hundimientos al caer en el océano."},
		"en": {"nombre": "Splashdown Floats", "descripcion": "Inflatable buoyancy collar guaranteeing upright ocean flotation after splashdown."}
	},
	"paracaidas_drogue": {
		"es": {"nombre": "Paracaídas Drogue", "descripcion": "Estabilizador supersónico de alta cota que frena en atmósfera fina antes de abrir el principal."},
		"en": {"nombre": "Drogue Chute", "descripcion": "High-altitude supersonic stabilizer braking thin upper air ahead of the main canopy."}
	},
	"paracaidas_principal": {
		"es": {"nombre": "Paracaídas Principal", "descripcion": "Gran campana subsonica triple para descenso suave (< 6 m/s) sobre Tierra o Marte."},
		"en": {"nombre": "Main Parachute", "descripcion": "Large triple-ring subsonic canopy delivering gentle final touchdown on Earth or Mars."}
	},
	"bahia_rover": {
		"es": {"nombre": "Bahía de Rover", "descripcion": "Compuerta con rampa y micro-rover todo terreno desplegable tras aterrizar para explorar rocas."},
		"en": {"nombre": "Rover Bay", "descripcion": "Ramp bay housing a surface micro-rover deployable after touchdown to scan remote rocks."}
	},
	"magnetometro_solar": {
		"es": {"nombre": "Magnetómetro Solar", "descripcion": "Pértiga científica especializada en medir campos coronales y multiplicar puntos en llamaradas CME."},
		"en": {"nombre": "Solar Magnetometer", "descripcion": "Science boom measuring coronal magnetic flux and multiplying solar CME data yield."}
	},
	"taladro_muestras": {
		"es": {"nombre": "Taladro de Muestras", "descripcion": "Perforador geológico de superficie que extrae núcleos minerales tras aterrizar en Luna o Marte."},
		"en": {"nombre": "Core Sample Drill", "descripcion": "Surface geological drill extracting mineral core samples after lunar or Martian landing."}
	},
	"antena_dsn": {
		"es": {"nombre": "Antena DSN Alta Ganancia", "descripcion": "Plato direccional de espacio profundo que reduce latencia de comandos y previene apagones cortos."},
		"en": {"nombre": "High-Gain DSN Antenna", "descripcion": "Deep-space directional dish cutting input latency and mitigating telemetry blackouts."}
	}
}

const CAT_LABELS: Dictionary = {
	"Todas": {"es": "Todas", "en": "All"},
	"Núcleo": {"es": "Núcleo/EVA", "en": "Core / EVA"},
	"Estructura/Aero": {"es": "Estruct./Aero", "en": "Struct / Aero"},
	"Propulsión/RCS": {"es": "Prop / RCS", "en": "Prop / RCS"},
	"Energía/Combustible": {"es": "Energía/Fuel", "en": "Pwr / Fuel"},
	"Térmica/Aterrizaje": {"es": "Térm./Tren", "en": "Therm / Gear"},
	"Módulos ISS": {"es": "Módulos ISS", "en": "ISS Modules"},
	"Ciencia/Defensa": {"es": "Ciencia/Def", "en": "Sci / Def"}
}

const SLOT_LABELS: Dictionary = {
	"core": {"es_nombre": "Núcleo", "es_corto": "NÚC", "en_nombre": "Core", "en_corto": "CORE"},
	"top": {"es_nombre": "Arriba", "es_corto": "ARR", "en_nombre": "Top", "en_corto": "TOP"},
	"bottom": {"es_nombre": "Abajo", "es_corto": "ABA", "en_nombre": "Bottom", "en_corto": "BOT"},
	"left": {"es_nombre": "Izquierda", "es_corto": "IZQ", "en_nombre": "Left", "en_corto": "L"},
	"right": {"es_nombre": "Derecha", "es_corto": "DER", "en_nombre": "Right", "en_corto": "R"},
	"tl": {"es_nombre": "Sup. Izq.", "es_corto": "S.I.", "en_nombre": "Top Left", "en_corto": "TL"},
	"tr": {"es_nombre": "Sup. Der.", "es_corto": "S.D.", "en_nombre": "Top Right", "en_corto": "TR"},
	"bl": {"es_nombre": "Inf. Izq.", "es_corto": "I.I.", "en_nombre": "Bot. Left", "en_corto": "BL"},
	"br": {"es_nombre": "Inf. Der.", "es_corto": "I.D.", "en_nombre": "Bot. Right", "en_corto": "BR"}
}

const UI_TEXTS: Dictionary = {
	# Common buttons
	"btn_lang_es": {"es": "Idioma: ES", "en": "Language: EN"},
	"btn_lang_short": {"es": "ES → EN", "en": "EN → ES"},
	"btn_pilot_manual": {"es": "Piloto: Manual", "en": "Pilot: Manual"},
	"btn_pilot_auto": {"es": "Piloto: Automático (IA)", "en": "Pilot: Autopilot (AI)"},
	"pilot_switched_auto": {"es": "Modo Automático activado: la nave pilotará la misión por sí sola.", "en": "Autopilot mode enabled: spacecraft will fly the mission automatically."},
	"pilot_switched_manual": {"es": "Modo Manual activado: tienes el control total de los propulsores.", "en": "Manual mode enabled: you have direct thruster control."},

	# Selector de Misión
	"sel_title": {"es": "ODISEA ORBITAL", "en": "ORBITAL ODYSSEY"},
	"sel_subtitle": {"es": "Simulador 2.5D de Ingeniería Espacial y Pilotaje · NASA Space Apps Challenge", "en": "2.5D Space Engineering & Flight Simulator · NASA Space Apps Challenge"},
	"sel_badge_all": {"es": "Campaña Completa Activa: %d / %d Misiones", "en": "Full Campaign Active: %d / %d Missions"},
	"sel_badge_partial": {"es": "Misiones Activas: %d / %d", "en": "Active Missions: %d / %d"},
	"sel_upcoming": {"es": "Campaña Completa (Próximas Misiones)", "en": "Full Campaign (Upcoming Missions)"},
	"sel_footer": {"es": "Flujo de Misión:  1. Seleccionar Misión  →  2. Ensamblar en Hangar 3D  →  3. Pilotar en Entorno 2.5D  →  4. Reporte Analítico", "en": "Mission Loop:  1. Select Mission  →  2. Assemble in 3D Hangar  →  3. Pilot in 2.5D Flight  →  4. Analytical Report"},
	"sel_mission_prefix": {"es": "Misión %d · %s (%s)", "en": "Mission %d · %s (%s)"},
	"sel_available": {"es": "DISPONIBLE", "en": "AVAILABLE"},
	"sel_coming_soon": {"es": "PRÓXIMAMENTE", "en": "COMING SOON"},
	"sel_limits": {"es": "Presupuesto: $%d  |  Masa máx: %.0f kg  |  Gravedad: %.2f m/s²", "en": "Budget: $%d  |  Max Mass: %.0f kg  |  Gravity: %.2f m/s²"},
	"sel_btn_hangar": {"es": "Diseñar Nave en Hangar →", "en": "Build Ship in Hangar →"},
	"sel_btn_dev": {"es": "En desarrollo", "en": "In development"},
	"sel_err_hangar": {"es": "Error: No se encontró %s", "en": "Error: Could not find %s"},

	# Hangar 3D & Catalogo
	"hangar_header": {"es": "Hangar — Misión %d: %s (%s)", "en": "Hangar — Mission %d: %s (%s)"},
	"hangar_limits": {"es": "Presupuesto Máx: $%d   |   Masa Máx: %.0f kg   |   %s", "en": "Max Budget: $%d   |   Max Mass: %.0f kg   |   %s"},
	"hangar_cam_orbital": {"es": "[C] Cámara Orbital", "en": "[C] Orbital Camera"},
	"hangar_cam_eng": {"es": "[C] Vista Ingeniería", "en": "[C] Engineering View"},
	"hangar_back": {"es": "← Selector", "en": "← Missions"},
	"hangar_grid_title": {"es": "1. BAHÍA LIBRE DE ENSAMBLAJE", "en": "1. FREE ASSEMBLY BAY"},
	"hangar_slot_active": {"es": "Ranura activa: %s (%d, %d): %s", "en": "Active slot: %s (%d, %d): %s"},
	"hangar_empty": {"es": "Vacío", "en": "Empty"},
	"hangar_catalog_title": {"es": "2. CATÁLOGO DE PIEZAS", "en": "2. PARTS CATALOG"},
	"hangar_empty_cat": {"es": "No hay piezas en esta categoría.", "en": "No parts in this category."},
	"hangar_select_part": {"es": "Selecciona una pieza del catálogo.", "en": "Select a part from the catalog."},
	"hangar_install": {"es": "Instalar en Ranura", "en": "Install in Slot"},
	"hangar_remove": {"es": "Quitar Pieza", "en": "Remove Part"},
	"hangar_hint_3d": {"es": "[C] Cámara Orbital  |  Arrastra mouse / Rueda zoom", "en": "[C] Orbital Camera  |  Drag mouse / Wheel zoom"},
	"hangar_eng_title": {"es": "3. INGENIERÍA Y TRADE-OFFS", "en": "3. ENGINEERING & TRADE-OFFS"},
	"hangar_val_title": {"es": "VALIDACIÓN DE DISEÑO", "en": "DESIGN VALIDATION"},
	"hangar_launch": {"es": "LANZAR MISIÓN", "en": "LAUNCH MISSION"},
	"hangar_dlg_title": {"es": "Aviso del Hangar", "en": "Hangar Notice"},
	"hangar_preset_lanzamiento": {"es": "Cargar Preset Ascenso LEO (2 Etapas)", "en": "Load LEO Ascent Preset (2-Stage)"},
	"hangar_preset_retorno_tierra": {"es": "Cargar Preset Retorno / Océano", "en": "Load Earth Return / Splashdown Preset"},
	"hangar_preset_luna": {"es": "Cargar Preset Lunar (Recomendado)", "en": "Load Lunar Preset (Recommended)"},
	"hangar_preset_oscuro": {"es": "Cargar Preset Lado Oscuro (Recomendado)", "en": "Load Far Side Preset (Recommended)"},
	"hangar_preset_sol": {"es": "Cargar Preset Sonda Solar (Recomendado)", "en": "Load Solar Probe Preset (Recommended)"},
	"hangar_preset_marte": {"es": "Cargar Preset Marte (Recomendado)", "en": "Load Mars Preset (Recommended)"},
	"hangar_preset_iss": {"es": "Cargar Preset ISS (Diseño Recomendado)", "en": "Load ISS Preset (Recommended)"},
	"hangar_cost": {"es": "Costo: $%d / $%d", "en": "Cost: $%d / $%d"},
	"hangar_mass": {"es": "Masa Total: %.0f kg / %.0f kg", "en": "Total Mass: %.0f kg / %.0f kg"},
	"hangar_power": {"es": "Balance Energético: %s%.1f /s", "en": "Power Balance: %s%.1f /s"},
	"hangar_bat": {"es": "Batería Total: %.0f u", "en": "Total Battery: %.0f u"},
	"hangar_fuel": {"es": "Combustible: %.0f u", "en": "Fuel Capacity: %.0f u"},
	"hangar_thrust_lunar": {"es": "Empuje: %.0f N  (TWR Lunar: %.2f)", "en": "Thrust: %.0f N  (Lunar TWR: %.2f)"},
	"hangar_thrust": {"es": "Empuje: %.0f N  (%s)", "en": "Thrust: %.0f N  (%s)"},
	"hangar_rcs_yes": {"es": "RCS Fino: SÍ", "en": "Fine RCS: YES"},
	"hangar_rcs_no": {"es": "RCS Fino: NO", "en": "Fine RCS: NO"},
	"hangar_science": {"es": "Ciencia Potencial: +%d", "en": "Potential Science: +%d"},
	"hangar_com": {"es": "Centro de Masa: (%.2f, %.2f) | Desvío: %.2f [%s]", "en": "Center of Mass: (%.2f, %.2f) | Offset: %.2f [%s]"},
	"hangar_com_stable": {"es": "Estable", "en": "Stable"},
	"hangar_com_asym": {"es": "Asimétrico (provocará giro)", "en": "Asymmetric (will induce spin)"},
	"hangar_com_crit": {"es": "Crítico (alto torque)", "en": "Critical (high torque)"},
	"hangar_valid": {"es": "✓ Nave válida para lanzamiento.", "en": "✓ Spacecraft valid for launch."},
	"hangar_err_launch": {"es": "No se puede lanzar la nave:\n• %s", "en": "Cannot launch spacecraft:\n• %s"},
	"hangar_err_alert": {"es": "Diseño inválido en Hangar.", "en": "Invalid Hangar design."},
	"hangar_warn_scene": {"es": "Escena de misión no disponible aún.", "en": "Mission scene not available yet."},
	"hangar_warn_scene_dlg": {"es": "La escena de la misión '%s' aún no está implementada.", "en": "Mission scene '%s' is not implemented yet."},
	"hangar_no_selector": {"es": "La pantalla Selector de Misión (%s) aún no está disponible.", "en": "Mission Selector screen (%s) is not available yet."},

	# GameState errors & decisions
	"gs_err_empty": {"es": "No hay piezas instaladas en el Hangar.", "en": "No parts installed in Hangar."},
	"gs_err_core": {"es": "Falta un Núcleo de Comando en la nave.", "en": "Missing Command Core on spacecraft."},
	"gs_err_engine": {"es": "Falta al menos un motor o propulsor para maniobrar.", "en": "Missing at least one engine or thruster."},
	"gs_err_fuel": {"es": "La nave necesita al menos un Tanque de Combustible.", "en": "Spacecraft needs at least one Fuel Tank."},
	"gs_err_budget": {"es": "Presupuesto excedido ($%d / $%d).", "en": "Budget exceeded ($%d / $%d)."},
	"gs_err_mass": {"es": "Masa máxima excedida (%.0f kg / %.0f kg).", "en": "Max mass exceeded (%.0f kg / %.0f kg)."},
	"gs_err_sol_shield": {"es": "Misión Solar exige Escudo Térmico instalado al frente (proa).", "en": "Solar Mission requires Heat Shield installed at the front (nose)."},
	"gs_err_disconnected": {"es": "Hay piezas desconectadas del Núcleo: todas deben formar estructura continua.", "en": "Disconnected parts detected: every module must connect back to the Core."},
	"gs_err_flex": {"es": "Voladizo largo sin refuerzo (%d piezas): añade Puntal o Viga Cercha para evitar fractura en vuelo.", "en": "Long unbraced cantilever (%d parts): add a Strut or Truss to avoid mid-flight structural failure."},
	"gs_err_locked": {"es": "La nave contiene piezas bloqueadas en Campaña (%s). Desbloquéalas con Ciencia o activa Modo Sandbox.", "en": "Ship contains locked Campaign parts (%s). Unlock with Science or enable Sandbox Mode."},
	"gs_err_iss_module_port": {"es": "Misión ISS exige al menos un Módulo ISS montado junto a un Puerto de Acople o Desacoplador visible.", "en": "ISS Mission requires at least one ISS Module mounted on a visible Docking Port or Decoupler."},
	"gs_dec_asym": {"es": "Diseño asimétrico detectado en Hangar (Centro de Masa desplazado %.2f m): provocará torque al acelerar.", "en": "Asymmetric design in Hangar (Center of Mass offset %.2f m): will induce spin during burns."},
	"gs_dec_bal": {"es": "Diseño balanceado en Hangar (Centro de Masa %.2f m): estabilidad rotacional óptima.", "en": "Balanced design in Hangar (Center of Mass %.2f m): optimal rotational stability."},
	"gs_dec_no_rcs": {"es": "Sin Propulsores RCS Finos en misión ISS: las maniobras de precisión < 0.5 m/s serán más difíciles.", "en": "No Fine RCS Thrusters on ISS mission: < 0.5 m/s precision docking will be harder."},
	"gs_dec_power_neg": {"es": "Balance energético negativo (%.1f/s): la nave dependerá de la capacidad de sus baterías.", "en": "Negative power balance (%.1f/s): mission endurance depends on battery reserves."},

	# Catalog details
	"cat_cost_mass": {"es": "Costo: $%d   |   Masa: %.0f kg", "en": "Cost: $%d   |   Mass: %.0f kg"},
	"cat_thrust": {"es": "Empuje: %.0f N%s   |   Consumo Comb.: %.1f/s", "en": "Thrust: %.0f N%s   |   Fuel Burn: %.1f/s"},
	"cat_fine": {"es": " (Modo Fino: %.0f N)", "en": " (Fine Mode: %.0f N)"},
	"cat_fuel_cap": {"es": "Capacidad de Combustible: +%.0f", "en": "Fuel Capacity: +%.0f"},
	"cat_bat_cap": {"es": "Capacidad de Batería: +%.0f", "en": "Battery Capacity: +%.0f"},
	"cat_power": {"es": "Balance Eléctrico: %s%.1f /s", "en": "Power Balance: %s%.1f /s"},
	"cat_heat": {"es": "Resistencia Térmica: %.0f", "en": "Thermal Resistance: %.0f"},
	"cat_sci": {"es": "Aporte Científico: +%d", "en": "Science Value: +%d"},
	"cat_iss_phase": {"es": "Fase ISS requerida: %s", "en": "Required ISS Phase: %s"},

	# Flight / ControlVuelo / NaveJugador / SistemaDanos
	"flight_fine_on": {"es": "Modo RCS Fino ACTIVADO.", "en": "Fine RCS Mode ENABLED."},
	"flight_fine_off": {"es": "Modo RCS Fino DESACTIVADO.", "en": "Fine RCS Mode DISABLED."},
	"flight_no_fuel_al": {"es": "¡Sin combustible! Propulsores principales fuera de línea.", "en": "Out of fuel! Main thrusters offline."},
	"flight_no_fuel_dec": {"es": "La nave agotó su combustible durante las maniobras orbitales (faltaron tanques o exceso de aceleración).", "en": "Spacecraft ran out of fuel during maneuvers (missing tanks or excessive burns)."},
	"flight_no_bat_al": {"es": "¡Batería agotada! Sin energía para control de vuelo.", "en": "Battery depleted! No power for flight controls."},
	"flight_no_bat_dec": {"es": "La nave se quedó sin energía eléctrica en vuelo (faltaron paneles solares o baterías).", "en": "Spacecraft lost electrical power in flight (missing solar panels or batteries)."},
	"cam_orbit": {"es": "Cámara orbital libre activa (arrastra el ratón o pulsa C para volver).", "en": "Free orbital camera active (drag mouse or press C to return)."},
	"cam_side": {"es": "Cámara lateral 2.5D restaurada.", "en": "2.5D side camera restored."},
	"dmg_crit_al": {"es": "¡FALLO CRÍTICO! Integridad del casco destruida (0%).", "en": "CRITICAL FAILURE! Hull integrity destroyed (0%)."},
	"dmg_crit_mot": {"es": "Colisión a %.2f m/s superó el límite de seguridad (%.2f m/s).", "en": "Collision at %.2f m/s exceeded safety limit (%.2f m/s)."},
	"dmg_warn": {"es": "Daño estructural (-%.0f%%). Casco al %.0f%%.", "en": "Structural damage (-%.0f%%). Hull at %.0f%%."},

	# HUD
	"hud_abort": {"es": "Abortar al Hangar", "en": "Abort to Hangar"},
	"hud_vel_nosig": {"es": "VEL: --- (SIN SEÑAL)", "en": "VEL: --- (NO SIGNAL)"},
	"hud_zone_blind": {"es": "ZONA: -- (A CIEGAS)", "en": "ZONE: -- (FLYING BLIND)"},
	"hud_vel_lim": {"es": "VEL: %.2f m/s (< %.2f)", "en": "VEL: %.2f m/s (< %.2f)"},
	"hud_vel_plain": {"es": "VEL: %.2f m/s", "en": "VEL: %.2f m/s"},
	"hud_zone": {"es": "ZONA %s %.2f m", "en": "ZONE %s %.2f m"},
	"hud_port": {"es": "PUERTO %s %.2f m", "en": "PORT %s %.2f m"},
	"hud_route": {"es": "OBJETIVO: EN RUTA", "en": "TARGET: EN ROUTE"},
	"hud_comb": {"es": "COMB: %.0f / %.0f", "en": "FUEL: %.0f / %.0f"},
	"hud_comb_none": {"es": "COMB: --- / ---", "en": "FUEL: --- / ---"},
	"hud_eng": {"es": "ENERGÍA: %.0f / %.0f", "en": "POWER: %.0f / %.0f"},
	"hud_eng_none": {"es": "ENERGÍA: --- / ---", "en": "POWER: --- / ---"},
	"hud_temp_sig": {"es": "TEMP: %.0f°C | SEÑAL: %.0f%%", "en": "TEMP: %.0f°C | SIGNAL: %.0f%%"},
	"hud_temp_none": {"es": "TEMP: --- | SEÑAL: 0%", "en": "TEMP: --- | SIGNAL: 0%"},
	"hud_sci_hull": {"es": "CIENCIA: %d | CASCO: %.0f%%", "en": "SCIENCE: %d | HULL: %.0f%%"},
	"hud_fine": {"es": "RCS FINO [%s]: %s", "en": "FINE RCS [%s]: %s"},
	"hud_pilot_auto": {"es": "PILOTO [F]: AUTO (IA)", "en": "PILOT [F]: AUTO (AI)"},
	"hud_pilot_manual": {"es": "PILOTO [F]: MANUAL", "en": "PILOT [F]: MANUAL"},
	"hud_hint_auto": {"es": "AUTOPILOTO (IA) ACTIVO  |  Pulsa F o botón PILOTO para tomar control manual  |  C: Cámara", "en": "AUTOPILOT (AI) ACTIVE  |  Press F or PILOT button for manual control  |  C: Camera"},
	"hud_hint_kb": {"es": "WASD: Empuje  |  Q/E: Rotar  |  Shift/Ctrl: Throttle  |  Espacio: Etapa  |  L: Bitácora  |  F: Auto  |  C: Cámara%s", "en": "WASD: Thrust  |  Q/E: Rotate  |  Shift/Ctrl: Throttle  |  Space: Stage  |  L: Log  |  F: Auto  |  C: Camera%s"},
	"hud_hint_ps3": {"es": "Stick Izq / R2-L2: Throttle/RCS  |  L1-R1: Rotar  |  Cuadrado: Fino  |  Cruz: Etapa  |  F: Auto  |  Triángulo: Cámara%s", "en": "Left Stick / R2-L2: Throttle/RCS  |  L1-R1: Rotate  |  Square: Fine  |  Cross: Stage  |  F: Auto  |  Triangle: Camera%s"},

	# Reporte Final
	"rep_success": {"es": "MISIÓN EXITOSA · %s", "en": "MISSION SUCCESS · %s"},
	"rep_fail": {"es": "FALLO CRÍTICO DE MISIÓN · %s", "en": "CRITICAL MISSION FAILURE · %s"},
	"rep_done_def": {"es": "Evaluación completada.", "en": "Evaluation completed."},
	"rep_diag_title": {"es": "Diagnóstico de Ingeniería y Decisiones (Hangar → Vuelo):", "en": "Engineering & Decision Diagnostics (Hangar → Flight):"},
	"rep_empty_log": {"es": "• No se registraron eventos críticos adicionales durante el vuelo.", "en": "• No additional critical flight events were recorded."},
	"rep_retry": {"es": "Reintentar Misión", "en": "Retry Mission"},
	"rep_hangar": {"es": "Volver al Hangar", "en": "Return to Hangar"},
	"rep_selector": {"es": "Selector de Misiones", "en": "Mission Selector"},
	"rep_summary_top": {"es": "Costo Nave: $%d  |  Masa Nave: %.0f kg  |  Ciencia Obtenida: %d\nCombustible Restante: %.1f / %.1f  |  Energía Restante: %.1f / %.1f\n%s", "en": "Ship Cost: $%d  |  Ship Mass: %.0f kg  |  Science Earned: %d\nFuel Remaining: %.1f / %.1f  |  Power Remaining: %.1f / %.1f\n%s"},

	# Pause, Settings & General UI
	"pause_title": {"es": "PAUSA DE MISIÓN", "en": "MISSION PAUSED"},
	"settings_title": {"es": "AJUSTES DEL SISTEMA", "en": "SYSTEM SETTINGS"},
	"pause_subtitle": {"es": "Control de audio, vibración háptica y navegación.", "en": "Audio controls, haptic feedback, and navigation."},
	"set_master_vol": {"es": "Volumen Maestro", "en": "Master Volume"},
	"set_sfx_vol": {"es": "Volumen Efectos", "en": "SFX Volume"},
	"set_music_vol": {"es": "Volumen Música / Ambiente", "en": "Music / Ambient Volume"},
	"set_vibration": {"es": "Vibración DualShock / Gamepad", "en": "DualShock / Gamepad Rumble"},
	"set_reduce_motion": {"es": "Reducir sacudida y transiciones", "en": "Reduce screen shake & fades"},
	"pause_resume": {"es": "Reanudar", "en": "Resume"},
	"pause_retry": {"es": "Reintentar Misión", "en": "Retry Mission"},
	"btn_settings": {"es": "Ajustes", "en": "Settings"},
	"btn_close": {"es": "Cerrar", "en": "Close"},
	"btn_confirm": {"es": "Confirmar", "en": "Confirm"},
	"btn_cancel": {"es": "Cancelar", "en": "Cancel"},

	# Selector & Hangar UX
	"sel_total_science": {"es": "Ciencia Total: %d", "en": "Total Science: %d"},
	"sel_rank_none": {"es": "SIN REGISTRO", "en": "UNRANKED"},
	"sel_launch_hangar": {"es": "Configurar en Hangar →", "en": "Build in Hangar →"},
	"hangar_undo": {"es": "Deshacer", "en": "Undo"},
	"hangar_redo": {"es": "Rehacer", "en": "Redo"},
	"hangar_blueprint_save": {"es": "Guardar Plano", "en": "Save Blueprint"},
	"hangar_blueprint_load": {"es": "Cargar Plano", "en": "Load Blueprint"},
	"hangar_blueprint_saved": {"es": "Plano guardado para esta misión.", "en": "Blueprint saved for this mission."},
	"hangar_confirm_clear": {"es": "¿Desmontar todas las piezas excepto el Núcleo?", "en": "Remove all parts except the Command Core?"},
	"hangar_confirm_preset": {"es": "¿Reemplazar la nave actual con el diseño recomendado?", "en": "Replace current spacecraft with the recommended preset?"},
	"hangar_confirm_back": {"es": "Tienes cambios sin guardar. ¿Volver al Selector de Misiones?", "en": "You have unsaved changes. Return to Mission Selector?"},
	"hangar_deltav": {"es": "Delta-V Est.: %.0f m/s", "en": "Est. Delta-V: %.0f m/s"},
	"hangar_checklist_title": {"es": "Verificación Pre-Vuelo", "en": "Pre-Flight Checklist"},
	"hangar_toast_ready": {"es": "Listo: haz clic en una ranura 3D o arrastra desde el catálogo.", "en": "Ready: click a 3D slot or drag a part from the catalog."},
	"hangar_slot_replaced": {"es": "Ranura %s actualizada (%s).", "en": "Slot %s updated (%s)."},
	"hangar_slot_removed": {"es": "Pieza retirada de %s.", "en": "Part removed from %s."},

	# Flight HUD, SAS & Results
	"hud_sas_on": {"es": "SAS [T]: ACTIVO", "en": "SAS [T]: ON"},
	"hud_sas_off": {"es": "SAS [T]: OFF", "en": "SAS [T]: OFF"},
	"hud_pause": {"es": "Pausa", "en": "Pause"},
	"hud_confirm_abort": {"es": "¿Abortar la misión actual y regresar al Hangar?", "en": "Abort active mission and return to Hangar?"},
	"hud_time": {"es": "T+ %02d:%02d", "en": "T+ %02d:%02d"},
	"rep_rank": {"es": "Rango de Vuelo: %s", "en": "Flight Rank: %s"},
	"rep_time_mars": {"es": "Duración: %.1f s  |  Temp. Pico: %.0f °C", "en": "Duration: %.1f s  |  Peak Temp: %.0f °C"},
	"rep_next_mission": {"es": "Siguiente Misión →", "en": "Next Mission →"},
	"banner_mission_success": {"es": "MISIÓN CUMPLIDA · EVALUANDO TELEMETRÍA...", "en": "MISSION ACCOMPLISHED · COMPILING TELEMETRY..."},
	"banner_mission_fail": {"es": "MISIÓN INTERRUMPIDA · REGISTRANDO TELEMETRÍA...", "en": "MISSION FAILED · RECORDING TELEMETRÍA..."},

	# Free Hangar, Staging, Rotation, Params, Campaign & Sandbox
	"hangar_rotate": {"es": "Rotar [R] (%d°)", "en": "Rotate [R] (%d°)"},
	"hangar_stage_lbl": {"es": "Etapa Activa:", "en": "Stage:"},
	"hangar_params_title": {"es": "PARÁMETROS DE PIEZA", "en": "PART PARAMETERS"},
	"hangar_stages_title": {"es": "ETAPAS Y Δv", "en": "STAGING & Δv"},
	"hangar_sandbox_on": {"es": "Modo Sandbox: ACTIVO (Todo libre)", "en": "Sandbox Mode: ON (Unlocked)"},
	"hangar_sandbox_off": {"es": "Campaña I+D (%d Ci)", "en": "R&D Campaign (%d Sci)"},
	"hangar_preset_archetype": {"es": "Arquetipo %d", "en": "Archetype %d"},
	"hangar_burn_time": {"es": "Quemado: %.1f s  |  Etapas: %d", "en": "Burn: %.1f s  |  Stages: %d"},
	"hangar_flex_ok": {"es": "Estructura: Rígida", "en": "Structure: Rigid"},
	"hangar_flex_warn": {"es": "Alerta Flexión: refuerza brazos largos", "en": "Flex Warning: brace long arms"},
	"hangar_unlock_part": {"es": "Desbloquear (%d Ci)", "en": "Unlock (%d Sci)"},

	# Live Mission Log & Subsystem Health
	"hud_log_btn": {"es": "Bitácora [L]", "en": "Log [L]"},
	"hud_stage_btn": {"es": "Etapa [Espacio] (%d/%d)", "en": "Stage [Space] (%d/%d)"},
	"hud_throttle": {"es": "ACEL: %.0f%%", "en": "THROT: %.0f%%"},
	"log_title": {"es": "BITÁCORA Y STATUS DE NAVE", "en": "MISSION LOG & SHIP STATUS"},
	"log_filter_all": {"es": "Todo", "en": "All"},
	"log_filter_info": {"es": "INFO", "en": "INFO"},
	"log_filter_warn": {"es": "AVISO", "en": "WARN"},
	"log_filter_fail": {"es": "FALLO", "en": "FAIL"},
	"subsys_core": {"es": "Núcleo y Aviónica", "en": "Core & Avionics"},
	"subsys_prop": {"es": "Propulsión y Tanques", "en": "Propulsion & Tanks"},
	"subsys_thermal": {"es": "Protección Térmica", "en": "Thermal Shielding"},
	"subsys_power": {"es": "Energía y Enlace", "en": "Power & Comms"},
	"subsys_payload": {"es": "Carga / Aterrizaje", "en": "Payload / Gear"},
	"status_nominal": {"es": "NOMINAL", "en": "NOMINAL"},
	"status_wear": {"es": "DESGASTE", "en": "WORN"},
	"status_fail": {"es": "FALLO", "en": "FAULT"},
	"status_detached": {"es": "DESPRENDIDO", "en": "DETACHED"},

	# Rover, EVA & Orbital Depots
	"rover_deploy": {"es": "Desplegar Rover [V]", "en": "Deploy Rover [V]"},
	"eva_exit": {"es": "Salir EVA [B]", "en": "Exit EVA [B]"},
	"eva_weld": {"es": "Soldar Pieza [E]", "en": "Weld Repair [E]"},
	"depot_refuel": {"es": "Trasvase Estación", "en": "Station Refuel"}
}


static func tr_key(lang: String, key: String, args: Array = []) -> String:
	var l := "en" if lang == "en" else "es"
	var entry: Dictionary = UI_TEXTS.get(key, {})
	var txt := str(entry.get(l, entry.get("es", key)))
	if args.is_empty():
		return txt
	return txt % args


static func mission_text(lang: String, id_mision: String, field: String, fallback: String = "") -> String:
	var l := "en" if lang == "en" else "es"
	var m: Dictionary = MISSION_TEXTS.get(id_mision, {})
	var ml: Dictionary = m.get(l, m.get("es", {}))
	return str(ml.get(field, fallback))


static func part_text(lang: String, id_pieza: String, field: String, fallback: String = "") -> String:
	var l := "en" if lang == "en" else "es"
	var p: Dictionary = PART_TEXTS.get(id_pieza, {})
	var pl: Dictionary = p.get(l, p.get("es", {}))
	return str(pl.get(field, fallback))


static func cat_label(lang: String, cat_id: String) -> String:
	var l := "en" if lang == "en" else "es"
	var c: Dictionary = CAT_LABELS.get(cat_id, {})
	return str(c.get(l, cat_id))


static func slot_label(lang: String, key: String, short_form: bool = false) -> String:
	var l := "en" if lang == "en" else "es"
	var s: Dictionary = SLOT_LABELS.get(key, {})
	var suffix := "_corto" if short_form else "_nombre"
	return str(s.get(l + suffix, key))


static func select(lang: String, es_text: String, en_text: String) -> String:
	return en_text if lang == "en" else es_text
