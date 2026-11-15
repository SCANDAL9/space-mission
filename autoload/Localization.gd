class_name Localization
extends RefCounted

## Centralized bilingual localization table (Spanish "es" / English "en")
## for Odisea Orbital UI, catalog, engineering diagnostics, flight controls, and missions.

const MISSION_TEXTS: Dictionary = {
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
	}
}

const CAT_LABELS: Dictionary = {
	"Todas": {"es": "Todas", "en": "All"},
	"Núcleo": {"es": "Núcleo", "en": "Core"},
	"Propulsión/RCS": {"es": "Propulsión/RCS", "en": "Propulsion/RCS"},
	"Energía/Combustible": {"es": "Energía/Combustible", "en": "Power/Fuel"},
	"Módulos ISS": {"es": "Módulos ISS", "en": "ISS Modules"},
	"Ciencia/Defensa": {"es": "Ciencia/Defensa", "en": "Science/Defense"}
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
	"hangar_grid_title": {"es": "1. CUADRÍCULA DE ENSAMBLAJE (3x3)", "en": "1. ASSEMBLY GRID (3x3)"},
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
	"gs_err_sol_shield": {"es": "Misión Solar exige Escudo Térmico instalado al frente (ranura Arriba 0,1).", "en": "Solar Mission requires Heat Shield installed at the front (Top slot 0,1)."},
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
	"hud_hint_kb": {"es": "WASD: Empuje/RCS  |  Q/E: Rotar  |  Shift: RCS Fino  |  Espacio: Freno  |  F: Auto/Manual  |  C: Cámara%s", "en": "WASD: Thrust/RCS  |  Q/E: Rotate  |  Shift: Fine RCS  |  Space: Brake  |  F: Auto/Manual  |  C: Camera%s"},
	"hud_hint_ps3": {"es": "Stick Izq / R2-L2: Empuje/RCS  |  Stick Der / L1-R1: Rotar  |  Cuadrado: RCS Fino  |  Cruz: Freno  |  F: Auto  |  Triángulo: Cámara%s", "en": "Left Stick / R2-L2: Thrust  |  Right Stick / L1-R1: Rotate  |  Square: Fine  |  Cross: Brake  |  F: Auto  |  Triangle: Camera%s"},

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
	"banner_mission_fail": {"es": "MISIÓN INTERRUMPIDA · REGISTRANDO TELEMETRÍA...", "en": "MISSION FAILED · RECORDING TELEMETRY..."}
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
