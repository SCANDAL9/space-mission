extends SceneTree

## Integration test verifying:
## 1. Live ES <-> EN language toggle across SelectorMision, Hangar3D, HUD, and ReporteFinal.
## 2. Manual vs Automatic pilot mode toggles in UI and [F] flight shortcut.
## 3. Generic future-mission autopilot fallback when a mission lacks obtener_comando_autopiloto().
## 4. Closed-loop Autopilot completion across all 5 current missions in English mode.

var _failures: int = 0
var _mision_completada: bool = false
var _mision_exito: bool = false
var _mision_resumen: Dictionary = {}


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("AUTOPILOT_I18N_TEST FAILED: %s" % msg)
		_failures += 1


func _initialize() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script := load("res://autoload/GameState.gd") as GDScript
		gs = gs_script.new()
		gs.name = "GameState"
		root.add_child(gs)

	await process_frame
	_run_tests.call_deferred(gs)


func _run_tests(gs: Node) -> void:
	gs.establecer_idioma("es")
	gs.establecer_modo_piloto("manual")

	# 1. SelectorMision live ES <-> EN + Manual <-> Auto
	var sel_scene := load("res://scenes/ui/SelectorMision.tscn") as PackedScene
	_check(sel_scene != null, "SelectorMision.tscn must load")
	var sel := sel_scene.instantiate()
	root.add_child(sel)
	await process_frame

	var titulo := sel.get_node_or_null("%Titulo") as Label
	var btn_lang_sel := sel.get_node_or_null("%BtnIdioma") as Button
	var btn_pilot_sel := sel.get_node_or_null("%BtnModoPiloto") as Button
	_check(titulo != null and titulo.text == "ODISEA ORBITAL", "Selector starts in Spanish")
	_check(btn_lang_sel != null and btn_pilot_sel != null, "Selector has Language and Pilot buttons")

	btn_lang_sel.emit_signal("pressed")
	await process_frame
	_check(gs.idioma == "en", "Language button switches GameState to English")
	_check(titulo.text == "ORBITAL ODYSSEY", "Selector title translates dynamically to English")
	var card_luna := sel.find_child("Card_luna", true, false)
	_check(card_luna != null and ("Classic Moon Landing" in _recoger_textos(card_luna)), "Mission cards rebuild in English")

	btn_pilot_sel.emit_signal("pressed")
	await process_frame
	_check(gs.es_modo_automatico(), "Pilot button activates automatic mode")
	_check("Auto" in btn_pilot_sel.text, "Pilot button reflects Auto mode")

	btn_lang_sel.emit_signal("pressed")
	await process_frame
	_check(gs.idioma == "es" and titulo.text == "ODISEA ORBITAL", "Language button toggles back to Spanish")
	sel.queue_free()
	await process_frame

	# 2. Hangar3D + HangarUI + CatalogoPiezas + 3D Slots in ES <-> EN
	gs.establecer_idioma("en")
	gs.configurar_mision("iss")
	gs.cargar_preset_iss()
	var hangar_scene := load("res://scenes/hangar/Hangar3D.tscn") as PackedScene
	_check(hangar_scene != null, "Hangar3D.tscn must load")
	var hangar := hangar_scene.instantiate()
	root.add_child(hangar)
	await process_frame
	var hangar_ui := hangar.find_child("HangarUI", true, false)
	_check(hangar_ui != null, "HangarUI must exist")
	_check(hangar_ui._btn_lanzar.text == "LAUNCH MISSION", "Hangar Launch button translates to English")
	_check("Cost:" in hangar_ui._lbl_costo.text, "Hangar cost label translates to English")
	_check(hangar_ui._btn_modo_piloto.text == "Pilot: Auto [F]", "Hangar reflects Pilot: Auto [F]")
	var core_slot_label: Label3D = hangar._slot_visuals[Vector2i(0, 0)]["label"]
	_check(core_slot_label != null and core_slot_label.text == "CORE", "Hangar 3D slot label translates to CORE")
	hangar_ui._btn_idioma.emit_signal("pressed")
	await process_frame
	_check(hangar_ui._btn_lanzar.text == "LANZAR MISIÓN" and core_slot_label.text == "NÚC", "Hangar live toggles back to Spanish")
	hangar.queue_free()
	await process_frame

	# 3. HUD + ReporteFinal live ES <-> EN
	gs.establecer_idioma("en")
	gs.establecer_modo_piloto("auto")
	gs.configurar_mision("luna")
	gs.cargar_preset_luna()
	gs.preparar_vuelo()
	var hud_scene := load("res://scenes/ui/HUD.tscn") as PackedScene
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	var btn_abort := hud.get_node_or_null("%BtnAbortar") as Button
	var lbl_hint := hud.get_node_or_null("%ControlesHint") as Label
	var btn_pilot_hud := hud.get_node_or_null("%BtnModoPiloto") as Button
	_check(btn_abort != null and btn_abort.text == "Abort to Hangar", "HUD Abort button translates to English")
	_check(btn_pilot_hud != null and btn_pilot_hud.text == "Pilot: Auto [F]", "HUD Pilot button shows Auto")
	_check(lbl_hint != null and "AUTOPILOT ACTIVE" in lbl_hint.text, "HUD bottom hint reflects Autopilot")
	hud.queue_free()
	await process_frame

	gs.ultimo_resumen = {
		"exito": true,
		"motivo": "Lunar touchdown achieved with Autopilot.",
		"velocidad_alunizaje": 1.1,
		"patas_intactas": true,
		"en_plataforma": true
	}
	gs.telemetria["decisiones_log"] = ["Touchdown OK at 1.10 m/s", "No Flight Computer warning test"]
	var rep_scene := load("res://scenes/ui/ReporteFinal.tscn") as PackedScene
	var rep := rep_scene.instantiate()
	root.add_child(rep)
	await process_frame
	var lbl_res := rep.get_node_or_null("%LblResultado") as Label
	var btn_retry := rep.get_node_or_null("%BtnReintentar") as Button
	var btn_lang_rep := rep.get_node_or_null("%BtnIdioma") as Button
	_check(lbl_res != null and "MISSION SUCCESS" in lbl_res.text, "ReporteFinal shows English header")
	_check(btn_retry != null and btn_retry.text == "Retry Mission", "ReporteFinal Retry button in English")
	btn_lang_rep.emit_signal("pressed")
	await process_frame
	_check("MISIÓN EXITOSA" in lbl_res.text and btn_retry.text == "Reintentar Misión", "ReporteFinal toggles live to Spanish")
	rep.queue_free()
	await process_frame

	# 4. Future mission fallback check (mission node without obtener_comando_autopiloto)
	await _verificar_fallback_mision_futura(gs)

	# 5. Full autonomous flight on all 5 missions (English + Autopilot)
	gs.establecer_idioma("en")
	gs.establecer_modo_piloto("auto")

	var iss_ok := await _correr_mision_autopiloto(gs, "iss", "cargar_preset_iss", 2400)
	_check(iss_ok, "Autopilot must complete Mission 1 (ISS Docking 3/3)")

	var luna_ok := await _correr_mision_autopiloto(gs, "luna", "cargar_preset_luna", 1800)
	_check(luna_ok, "Autopilot must complete Mission 2 (Lunar Landing)")

	var osc_ok := await _correr_mision_autopiloto(gs, "lado_oscuro", "cargar_preset_lado_oscuro", 2200)
	_check(osc_ok, "Autopilot must complete Mission 3 (Lunar Far Side)")

	var sol_ok := await _correr_mision_autopiloto(gs, "sol", "cargar_preset_sol", 2400)
	_check(sol_ok, "Autopilot must complete Mission 4 (Solar Probe)")

	var marte_ok := await _correr_mision_autopiloto(gs, "marte", "cargar_preset_marte", 2200)
	_check(marte_ok, "Autopilot must complete Mission 5 (Mars Descent)")

	gs.establecer_idioma("es")
	gs.establecer_modo_piloto("manual")

	if _failures > 0:
		print("TEST_AUTOPILOT_I18N_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_AUTOPILOT_I18N_OK")
		quit(0)


func _recoger_textos(nodo: Node) -> String:
	var acc := ""
	if nodo is Label:
		acc += " " + (nodo as Label).text
	elif nodo is Button:
		acc += " " + (nodo as Button).text
	for c in nodo.get_children():
		acc += _recoger_textos(c)
	return acc


func _verificar_fallback_mision_futura(gs: Node) -> void:
	gs.configurar_mision("iss")
	gs.cargar_preset_iss()
	gs.preparar_vuelo()

	var dummy_mision := Node3D.new()
	dummy_mision.name = "MisionFuturaSimulada"
	var nave_scene := load("res://scenes/nave/NaveJugador.tscn") as PackedScene
	var nave := nave_scene.instantiate() as RigidBody3D
	nave.gravity_scale = 0.0
	nave.linear_velocity = Vector3(5.0, 2.0, 0.0)
	dummy_mision.add_child(nave)
	root.add_child(dummy_mision)
	await process_frame

	# Manual with zero input preserves drift speed
	gs.establecer_modo_piloto("manual")
	for _i in range(10):
		await physics_frame
	var speed_manual := nave.linear_velocity.length()
	_check(speed_manual > 4.5, "Manual mode without input must not fire autopilot braking (speed=%.2f)" % speed_manual)

	# Auto on future mission without obtener_comando_autopiloto engages generic stabilizer
	gs.establecer_modo_piloto("auto")
	for _i in range(60):
		await physics_frame
	var speed_auto := nave.linear_velocity.length()
	_check(speed_auto < speed_manual - 0.5, "Generic fallback autopilot must brake drift on future missions without custom hook (%.2f -> %.2f)" % [speed_manual, speed_auto])

	dummy_mision.queue_free()
	await process_frame


func _correr_mision_autopiloto(gs: Node, id_mision: String, preset_method: String, max_frames: int) -> bool:
	_mision_completada = false
	_mision_exito = false
	_mision_resumen = {}

	var on_fin := func(exito: bool, resumen: Dictionary) -> void:
		if _mision_completada:
			return
		_mision_completada = true
		_mision_exito = exito
		_mision_resumen = resumen.duplicate(true)

	gs.mision_finalizada.connect(on_fin)

	gs.configurar_mision(id_mision)
	gs.call(preset_method)
	gs.establecer_idioma("en")
	gs.establecer_modo_piloto("auto")
	gs.preparar_vuelo()

	var escena_path := str(gs.obtener_config_mision_actual().get("escena", ""))
	var mision_scene := load(escena_path) as PackedScene
	_check(mision_scene != null, "Mission scene %s must load" % escena_path)
	var mision_inst := mision_scene.instantiate()
	root.add_child(mision_inst)

	for _f in range(max_frames):
		if _mision_completada:
			break
		await physics_frame

	if gs.mision_finalizada.is_connected(on_fin):
		gs.mision_finalizada.disconnect(on_fin)

	var ok := _mision_completada and _mision_exito
	if not ok:
		push_error("Mission %s autopilot status: completed=%s success=%s summary=%s" % [id_mision, str(_mision_completada), str(_mision_exito), str(_mision_resumen)])
	else:
		print("AUTOPILOT_MISSION_OK [%s] reason=%s" % [id_mision, str(_mision_resumen.get("motivo", ""))])

	if is_instance_valid(mision_inst):
		mision_inst.queue_free()
	await process_frame
	return ok
