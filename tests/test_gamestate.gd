extends SceneTree

## Headless unit tests for GameState.gd contract and calculations (S1, S2).

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: %s" % msg)
		_failures += 1


func _init() -> void:
	var game_state_script: GDScript = load("res://autoload/GameState.gd")
	_check(game_state_script != null, "GameState.gd debe cargar sin errores")
	if game_state_script == null:
		quit(1)
		return

	var gs: Node = game_state_script.new()
	gs._ready()

	# Verificar contrato de señales
	_check(gs.has_signal("stats_actualizados"), "Falta señal stats_actualizados")
	_check(gs.has_signal("alerta_mision"), "Falta señal alerta_mision")
	_check(gs.has_signal("mision_finalizada"), "Falta señal mision_finalizada")

	# Verificar catálogo base, módulos ISS y patas de aterrizaje Luna
	for req_id in ["motor_quimico", "motor_ionico", "tanque_std", "panel_solar", "bateria_li", "escudo_carbono", "radiador_termico", "paracaidas_supersonico", "computadora_vuelo", "espectrometro", "satelite_rep", "rcs_fino", "patas_aterrizaje", "modulo_iss_energia", "modulo_iss_habitacion", "modulo_iss_laboratorio"]:
		_check(gs.catalogo_piezas.has(req_id), "Falta pieza %s en catalogo_piezas" % req_id)

	# Verificar telemetría requerida
	for key in ["costo_total", "masa_total", "centro_masa_offset", "combustible", "combustible_max", "energia", "energia_max", "temperatura", "senal_tierra", "velocidad", "altitud", "ciencia_obtenida", "decisiones_log"]:
		_check(gs.telemetria.has(key), "Falta clave %s en telemetria" % key)

	# Verificar configuración de misión ISS y cálculo de centro de masa
	gs.configurar_mision("iss")
	_check(gs.mision_actual == "iss", "mision_actual debe ser 'iss'")
	_check(gs.presupuesto_max == 14000, "presupuesto_max ISS inesperado")

	gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "rcs_fino", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(-1, 0)}
	])
	var stats: Dictionary = gs.preparar_vuelo()
	_check(stats["es_valida"] == true, "Nave básica ISS debe ser válida: %s" % str(stats["errores"]))
	_check(stats["tiene_rcs_fino"] == true, "Debe detectar RCS fino")
	_check(gs.telemetria["centro_masa_offset"].x < 0.0, "Tanque a la izquierda (-1,0) debe desplazar CoM hacia X negativo")
	_check(gs.telemetria["decisiones_log"].size() >= 1, "preparar_vuelo debe registrar decisión educativa sobre balance")

	# Verificar preset ISS
	gs.cargar_preset_iss()
	var stats_preset: Dictionary = gs.calcular_estadisticas_nave()
	_check(stats_preset["es_valida"] == true, "Preset ISS debe ser válido")

	# Verificar configuración y preset Misión 1 (Luna)
	gs.configurar_mision("luna")
	_check(gs.mision_actual == "luna", "mision_actual debe ser 'luna'")
	_check(gs.presupuesto_max == 10000, "presupuesto_max Luna debe ser 10000")
	_check(is_equal_approx(gs.masa_maxima, 2500.0), "masa_maxima Luna debe ser 2500.0")
	gs.cargar_preset_luna()
	var stats_luna: Dictionary = gs.preparar_vuelo()
	_check(stats_luna["es_valida"] == true, "Preset Luna debe ser válido: %s" % str(stats_luna["errores"]))
	_check(bool(stats_luna["tiene_patas"]) and int(stats_luna["patas_count"]) >= 2, "Preset Luna debe incluir al menos 2 patas_aterrizaje")
	_check(float(stats_luna["twr_mision"]) > 1.0, "Preset Luna debe tener TWR lunar > 1.0")
	_check(bool(gs.luna_progreso["patas_equipadas"]) and bool(gs.luna_progreso["patas_intactas"]), "preparar_vuelo Luna debe activar luna_progreso")

	# Verificar configuración y preset Misión 2 (El Lado Oscuro)
	gs.configurar_mision("lado_oscuro")
	_check(gs.mision_actual == "lado_oscuro", "mision_actual debe ser 'lado_oscuro'")
	_check(gs.presupuesto_max == 12000, "presupuesto_max Lado Oscuro debe ser 12000")
	_check(is_equal_approx(gs.masa_maxima, 2800.0), "masa_maxima Lado Oscuro debe ser 2800.0")
	gs.cargar_preset_lado_oscuro()
	var stats_osc: Dictionary = gs.preparar_vuelo()
	_check(stats_osc["es_valida"] == true, "Preset Lado Oscuro debe ser válido: %s" % str(stats_osc["errores"]))
	_check(bool(stats_osc["tiene_repetidor"]) and int(stats_osc["repetidor_count"]) >= 1, "Preset Lado Oscuro debe incluir satelite_rep")
	_check(is_zero_approx(float(stats_osc["centro_masa_offset"].x)), "Preset Lado Oscuro debe estar balanceado en X")
	_check(bool(gs.oscuro_progreso["repetidor_equipado"]), "preparar_vuelo debe activar oscuro_progreso.repetidor_equipado")

	# Verificar configuración, obligación de escudo frontal y preset Misión 3 (Sonda al Sol)
	gs.configurar_mision("sol")
	_check(gs.mision_actual == "sol", "mision_actual debe ser 'sol'")
	_check(gs.presupuesto_max == 13000, "presupuesto_max Sol debe ser 13000")
	_check(is_equal_approx(gs.masa_maxima, 2400.0), "masa_maxima Sol debe ser 2400.0")
	gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1)}
	])
	var stats_sin_escudo: Dictionary = gs.calcular_estadisticas_nave()
	_check(stats_sin_escudo["es_valida"] == false, "Misión Solar sin Escudo Térmico frontal debe ser inválida")
	gs.cargar_preset_sol()
	var stats_sol: Dictionary = gs.preparar_vuelo()
	_check(stats_sol["es_valida"] == true, "Preset Sol debe ser válido: %s" % str(stats_sol["errores"]))
	_check(bool(stats_sol["tiene_escudo_frontal"]) and bool(stats_sol["tiene_radiador"]), "Preset Sol debe tener Escudo Frontal y Radiadores")
	_check(float(stats_sol["enfriamiento_total"]) >= 50.0, "Preset Sol debe tener >= 50 C/s de disipación")

	# Verificar configuración, latencia y preset Misión 4 (Descenso en Marte)
	gs.configurar_mision("marte")
	_check(gs.mision_actual == "marte", "mision_actual debe ser 'marte'")
	_check(gs.presupuesto_max == 13500, "presupuesto_max Marte debe ser 13500")
	_check(is_equal_approx(gs.masa_maxima, 3000.0), "masa_maxima Marte debe ser 3000.0")
	gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1)}
	])
	var stats_sin_pc: Dictionary = gs.calcular_estadisticas_nave()
	_check(is_equal_approx(float(stats_sin_pc["latencia_entrada_seg"]), 1.5), "Marte sin computadora debe tener latencia base de 1.5s")
	gs.cargar_preset_marte()
	var stats_marte: Dictionary = gs.preparar_vuelo()
	_check(stats_marte["es_valida"] == true, "Preset Marte debe ser válido: %s" % str(stats_marte["errores"]))
	_check(bool(stats_marte["tiene_paracaidas"]) and bool(stats_marte["tiene_computadora"]) and bool(stats_marte["tiene_escudo"]) and bool(stats_marte["tiene_patas"]), "Preset Marte debe incluir paracaídas, computadora, escudo y patas")
	_check(float(stats_marte["latencia_entrada_seg"]) <= 0.55, "Computadora de Vuelo debe reducir latencia en Marte a <= 0.55s")

	# Verificar presupuesto excedido
	for pos in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, -1)]:
		gs.piezas_instaladas.append({"id_pieza": "satelite_rep", "grid_pos": pos})
	var stats_over: Dictionary = gs.calcular_estadisticas_nave()
	_check(stats_over["es_valida"] == false, "Exceder presupuesto/masa debe invalidar diseño")

	# Verificar PartMeshFactory (ISS + patas Luna)
	var factory_script: GDScript = load("res://assets/PartMeshFactory.gd")
	_check(factory_script != null, "PartMeshFactory.gd debe cargar sin errores")
	var sample_visual: Node3D = factory_script.create_part_visual("modulo_iss_energia")
	_check(sample_visual != null and sample_visual.get_child_count() > 0, "PartMeshFactory debe crear mallas 3D")
	if sample_visual != null:
		sample_visual.free()
	var patas_visual: Node3D = factory_script.create_part_visual("patas_aterrizaje")
	_check(patas_visual != null and patas_visual.get_child_count() > 0, "PartMeshFactory debe crear mallas 3D para patas_aterrizaje")
	if patas_visual != null:
		patas_visual.free()
	var rad_visual: Node3D = factory_script.create_part_visual("radiador_termico")
	_check(rad_visual != null and rad_visual.get_child_count() > 0, "PartMeshFactory debe crear mallas 3D para radiador_termico")
	if rad_visual != null:
		rad_visual.free()
	var para_visual: Node3D = factory_script.create_part_visual("paracaidas_supersonico")
	_check(para_visual != null and para_visual.get_child_count() > 0, "PartMeshFactory debe crear mallas 3D para paracaidas_supersonico")
	if para_visual != null:
		para_visual.free()
	var pc_visual: Node3D = factory_script.create_part_visual("computadora_vuelo")
	_check(pc_visual != null and pc_visual.get_child_count() > 0, "PartMeshFactory debe crear mallas 3D para computadora_vuelo")
	if pc_visual != null:
		pc_visual.free()

	# Verificar i18n y modo piloto en GameState
	_check(gs.idioma == "es", "Idioma inicial por defecto debe ser es")
	_check(gs.modo_piloto == "manual" and not gs.es_modo_automatico(), "Modo piloto inicial debe ser manual")
	var lang_sig := [0, ""]
	var pilot_sig := [0, ""]
	gs.idioma_cambiado.connect(func(v: String) -> void:
		lang_sig[0] += 1
		lang_sig[1] = v
	)
	gs.modo_piloto_cambiado.connect(func(v: String) -> void:
		pilot_sig[0] += 1
		pilot_sig[1] = v
	)
	_check(gs.alternar_idioma() == "en" and gs.idioma == "en", "alternar_idioma debe cambiar a en")
	_check(lang_sig[0] == 1 and lang_sig[1] == "en", "Debe emitirse señal idioma_cambiado")
	_check(gs.obtener_texto_mision("luna", "nombre") == "Classic Moon Landing", "Texto misión Luna debe traducirse a inglés")
	_check(gs.obtener_texto_pieza("patas_aterrizaje", "nombre") == "Landing Legs", "Texto pieza patas debe traducirse a inglés")
	_check(gs.obtener_nombre_categoria("Todas") == "All", "Categoría Todas debe traducirse a All")
	_check(gs.obtener_texto_slot("core", false) == "Core", "Slot core debe traducirse a Core")
	gs.configurar_mision("marte")
	gs.cargar_preset_marte()
	gs.establecer_piezas([{"id_pieza": "propulsor_rcs", "grid_pos": Vector2i(0, 1)}])
	var stats_en: Dictionary = gs.calcular_estadisticas_nave()
	var err_en: String = " | ".join(stats_en.get("errores", []))
	_check("Command Core" in err_en, "Errores de validación deben salir en inglés cuando idioma=en")
	_check(gs.alternar_modo_piloto() == "auto" and gs.es_modo_automatico(), "alternar_modo_piloto debe activar modo automático")
	_check(pilot_sig[0] == 1 and pilot_sig[1] == "auto", "Debe emitirse señal modo_piloto_cambiado")
	gs.preparar_vuelo()
	_check(gs.idioma == "en" and gs.modo_piloto == "auto", "preparar_vuelo debe conservar preferencias de idioma y piloto")
	gs.establecer_idioma("es")
	gs.establecer_modo_piloto("manual")
	gs.free()

	if _failures > 0:
		print("TEST_GAMESTATE_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_GAMESTATE_OK")
		quit(0)
