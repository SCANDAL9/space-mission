extends SceneTree

const OrbitalThemeScript := preload("res://assets/ui/OrbitalTheme.gd")
const OrbitalIconsScript := preload("res://assets/ui/OrbitalIcons.gd")
const VisualFXScript := preload("res://assets/VisualFXLibrary.gd")

func _fail(msg: String) -> void:
	printerr("TEST_UI_UX_OVERHAUL_FAIL: ", msg)
	quit(1)

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)

func _ensure_autoloads() -> Dictionary:
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		gs = load("res://autoload/GameState.gd").new()
		gs.name = "GameState"
		root.add_child(gs)
	var afx: Node = root.get_node_or_null("AudioFX")
	if afx == null:
		afx = load("res://autoload/AudioFX.gd").new()
		afx.name = "AudioFX"
		root.add_child(afx)
	return {"gs": gs, "afx": afx}

func _check_no_clipped_controls(node: Node, vp_rect: Rect2, label: String, in_scroll: bool = false) -> Array[String]:
	var clipped: Array[String] = []
	if node is Control and not in_scroll:
		var c := node as Control
		if c.visible and c.size.x > 0.0 and c.size.y > 0.0:
			var r: Rect2 = c.get_global_rect()
			if r.position.x < -2.0 or r.position.y < -2.0 or r.end.x > vp_rect.end.x + 2.0 or r.end.y > vp_rect.end.y + 2.0:
				clipped.append("%s:%s@%s" % [label, c.name, str(r)])
	var next_scroll := in_scroll or (node is ScrollContainer)
	for child in node.get_children():
		clipped.append_array(_check_no_clipped_controls(child, vp_rect, label, next_scroll))
	return clipped

func _initialize() -> void:
	var singletons: Dictionary = _ensure_autoloads()
	var gs: Node = singletons["gs"]
	var afx: Node = singletons["afx"]
	await process_frame

	# 1. Global Theme & SVG Icons
	var theme_res: Theme = ResourceLoader.load("res://assets/ui/OrbitalTheme.tres") as Theme
	_assert(theme_res != null, "OrbitalTheme.tres failed to load")
	_assert(str(ProjectSettings.get_setting("gui/theme/custom", "")) == "res://assets/ui/OrbitalTheme.tres", "ProjectSettings gui/theme/custom not set to OrbitalTheme.tres")
	for icon_id in ["thruster", "shield", "solar", "pause", "settings", "warning", "lang", "autopilot", "ok", "fail"]:
		var tex: ImageTexture = OrbitalIconsScript.get_icon(icon_id, 20, Color.WHITE)
		_assert(tex != null and tex.get_width() >= 16 and tex.get_height() >= 16, "Icon missing or invalid: " + icon_id)

	# 2. VisualFXLibrary PBR + Shaders + Environment + Starfield + Terrain
	var mat_solar: StandardMaterial3D = VisualFXScript.make_solar_panel_material()
	var mat_mli: StandardMaterial3D = VisualFXScript.make_gold_mli_material()
	var mat_cer: StandardMaterial3D = VisualFXScript.make_ceramic_material()
	var mat_ti: StandardMaterial3D = VisualFXScript.make_titanium_material()
	var mat_carbon: StandardMaterial3D = VisualFXScript.make_carbon_shield_material()
	_assert(mat_solar.albedo_texture != null and mat_solar.normal_texture != null, "Solar panel PBR textures missing")
	_assert(mat_mli.normal_texture != null and mat_cer.normal_texture != null and mat_ti.normal_texture != null and mat_carbon.normal_texture != null, "Procedural normal maps missing on PBR helpers")
	_assert(VisualFXScript.make_terrain_shader_material(Color.GRAY, Color.WHITE) is ShaderMaterial, "Terrain shader failed")
	_assert(VisualFXScript.make_solar_plasma_material() is ShaderMaterial, "Solar plasma shader failed")
	_assert(VisualFXScript.make_atmosphere_shell(Color.CYAN) is ShaderMaterial, "Atmosphere shell shader failed")

	var probe_3d := Node3D.new()
	root.add_child(probe_3d)
	var env_node := WorldEnvironment.new()
	probe_3d.add_child(env_node)
	for profile in ["hangar", "luna", "lado_oscuro", "sol", "marte", "iss"]:
		VisualFXScript.apply_world_environment(env_node, profile)
		_assert(env_node.environment != null, "WorldEnvironment missing for profile: " + profile)
		_assert(int(env_node.environment.tonemap_mode) > 0, "Linear tonemap on profile: " + profile)
		_assert(env_node.environment.glow_enabled, "Glow disabled on profile: " + profile)
	var stars := VisualFXScript.create_spherical_starfield(probe_3d, 32, 120.0, 9, true)
	_assert(stars != null and stars.get_child_count() >= 1, "Spherical starfield missing")
	var pad_info: Dictionary = VisualFXScript.create_landing_pad_visual(probe_3d, Vector3.ZERO, 4.0)
	_assert(pad_info.has("pad"), "Landing pad visual helper failed")
	var earth_info: Dictionary = VisualFXScript.create_earth_backdrop(probe_3d, Vector3(0, 0, -50), 10.0)
	_assert(earth_info.has("rig") and earth_info.has("clouds"), "Earth backdrop helper failed")
	probe_3d.queue_free()

	# 3. AudioFX & PauseMenu modal
	afx.play_ui("click")
	afx.play_alert("warning")
	afx.set_thruster_loop(0.6, 0.25)
	afx.stop_all_loops()
	afx.open_pause_menu(true)
	await process_frame
	_assert(paused == true, "PauseMenu did not pause SceneTree")
	var pause_node: Control = afx.get("_pause_instance") as Control
	_assert(pause_node != null and pause_node.visible, "PauseMenu not visible after open_pause_menu")
	if pause_node != null:
		var pause_clipped := _check_no_clipped_controls(pause_node, root.get_visible_rect(), "pause")
		_assert(pause_clipped.is_empty(), "PauseMenu clipped controls: " + str(pause_clipped))
	afx.close_pause_menu()
	await process_frame
	_assert(paused == false and afx.get("_pause_instance") == null, "PauseMenu did not resume SceneTree cleanly")

	# 4. GameState rank, blueprints, and structured telemetry decisions
	gs.seleccionar_mision("luna")
	gs.preparar_vuelo()
	gs.registrar_decision("Soft touchdown check", "ok", "landing")
	gs.registrar_decision("Thermal margin warning", "warning", "approach")
	var est_arr: Array = gs.telemetria.get("decisiones_estructuradas", [])
	_assert(est_arr.size() >= 2, "Structured decisions array missing entries")
	var found_structured := false
	for item_v in est_arr:
		if item_v is Dictionary:
			var d: Dictionary = item_v as Dictionary
			if str(d.get("texto", "")) == "Soft touchdown check" and str(d.get("severidad", "")) == "ok" and str(d.get("fase", "")) == "landing":
				found_structured = true
	_assert(found_structured, "Structured decision metadata mismatch")
	_assert(gs.calcular_rango(true, {"casco": 100.0, "combustible_max": 100.0, "combustible_restante": 85.0, "ciencia_obtenida": 100}) == "S", "Rank S expectation failed")
	_assert(gs.calcular_rango(false, {"ciencia_obtenida": 0, "casco": 0.0}) == "F", "Rank F expectation failed")
	gs.cargar_preset_iss()
	_assert(gs.guardar_blueprint_mision("custom_test"), "guardar_blueprint_mision failed")
	gs.establecer_piezas([{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)}])
	_assert(gs.cargar_blueprint_mision("custom_test"), "cargar_blueprint_mision failed")
	_assert(gs.piezas_instaladas.size() >= 4, "Blueprint load did not restore assembled ship")

	# 5. Scene clipping + interactive checks across 1280x720 and compact 953x513 viewports
	for win_size in [Vector2i(1280, 720), Vector2i(953, 513)]:
		root.content_scale_size = win_size
		root.size = win_size
		await process_frame
		var vp_rect := Rect2(Vector2.ZERO, Vector2(win_size))

		# 5a. SelectorMision
		var sel_packed := ResourceLoader.load("res://scenes/ui/SelectorMision.tscn") as PackedScene
		var sel := sel_packed.instantiate()
		root.add_child(sel)
		await process_frame
		await process_frame
		var sel_clip := _check_no_clipped_controls(sel, vp_rect, "selector_%dx%d" % [win_size.x, win_size.y])
		_assert(sel_clip.is_empty(), "SelectorMision clipped: " + str(sel_clip))
		sel.queue_free()
		await process_frame

		# 5b. Hangar3D + HangarUI (Undo/Redo + Raycast + clipping)
		gs.seleccionar_mision("marte")
		var hgr_packed := ResourceLoader.load("res://scenes/hangar/Hangar3D.tscn") as PackedScene
		var hgr := hgr_packed.instantiate()
		root.add_child(hgr)
		await process_frame
		await process_frame
		var hgr_clip := _check_no_clipped_controls(hgr, vp_rect, "hangar_%dx%d" % [win_size.x, win_size.y])
		_assert(hgr_clip.is_empty(), "Hangar clipped: " + str(hgr_clip))
		if win_size.x == 1280:
			var ray_res: Dictionary = hgr.raycast_slot(Vector2(640, 360))
			_assert(ray_res is Dictionary, "Hangar3D.raycast_slot did not return Dictionary")
			var ui_node: Node = hgr.get_node_or_null("CanvasLayer/HangarUI")
			_assert(ui_node != null, "CanvasLayer/HangarUI child missing")
			gs.establecer_piezas([{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)}])
			ui_node.call("_instalar_en_slot", Vector2i(0, -1), "propulsor_principal")
			_assert(gs.piezas_instaladas.size() == 2, "Expected 2 parts after installing thruster")
			ui_node.call("_deshacer")
			_assert(gs.piezas_instaladas.size() == 1, "Undo did not revert installed part")
			ui_node.call("_rehacer")
			_assert(gs.piezas_instaladas.size() == 2, "Redo did not reapply installed part")
			# T2 checks: unbounded slot outside 3x3, rotation, stage, inspector, sandbox
			gs.establecer_modo_sandbox(true)
			for oy in range(1, 5):
				ui_node.call("_seleccionar_slot", Vector2i(0, oy))
				ui_node.call("_instalar_en_slot", Vector2i(0, oy), "tanque_std")
			ui_node.call("_seleccionar_slot", Vector2i(0, 5))
			ui_node.call("_instalar_en_slot", Vector2i(0, 5), "panel_solar_fijo")
			_assert(gs.piezas_instaladas.size() == 7, "Hangar should support parts outside 3x3 grid")
			ui_node.call("_rotar_pendiente_o_activa")
			ui_node.call("_cambiar_etapa", 1)
			var panel_found: Dictionary = {}
			for pz in gs.piezas_instaladas:
				if pz.get("grid_pos", Vector2i.ZERO) == Vector2i(0, 5):
					panel_found = pz
			_assert(int(panel_found.get("rot_deg", 0)) == 90, "Hangar rotation did not set rot_deg=90")
			_assert(int(panel_found.get("stage", 1)) == 2, "Hangar stage change did not set stage=2")
			ui_node.call("_on_btn_sandbox_pressed")
			_assert(not gs.modo_sandbox, "Sandbox toggle should switch off sandbox")
			gs.establecer_modo_sandbox(false)
		hgr.queue_free()
		await process_frame

		# 5c. HUD standalone check (SAS + alert queue + banner + clipping)
		gs.cargar_preset_iss()
		var hud_packed := ResourceLoader.load("res://scenes/ui/HUD.tscn") as PackedScene
		var hud := hud_packed.instantiate()
		root.add_child(hud)
		await process_frame
		if win_size.x == 1280:
			var prev_sas: bool = bool(gs.telemetria.get("sas_activo", false))
			hud.call("_on_sas_pressed")
			_assert(bool(gs.telemetria.get("sas_activo", false)) != prev_sas, "HUD SAS button did not toggle GameState.telemetria.sas_activo")
			hud.call("_on_alerta_mision", "First alert", "info")
			hud.call("_on_alerta_mision", "Second queued alert", "warning")
			var cola: Array = hud.get("_cola_alertas")
			_assert(cola.size() >= 1, "HUD alert queue did not enqueue second alert cleanly")
			hud.call("mostrar_banner_resultado", true, "Docking verified")
			var banner: Control = hud.get_node_or_null("%BannerResultado") as Control
			_assert(banner != null and banner.visible, "HUD result banner did not become visible")
		var hud_clip := _check_no_clipped_controls(hud, vp_rect, "hud_%dx%d" % [win_size.x, win_size.y])
		_assert(hud_clip.is_empty(), "HUD clipped: " + str(hud_clip))
		hud.queue_free()
		await process_frame

		# 5d. ReporteFinal (Rank badge + structured rows + clipping)
		gs.finalizar_mision(true, {"motivo": "Touchdown verified", "ciencia_obtenida": 100, "integridad_restante": 98.0})
		var rep_packed := ResourceLoader.load("res://scenes/ui/ReporteFinal.tscn") as PackedScene
		var rep := rep_packed.instantiate()
		root.add_child(rep)
		await process_frame
		await process_frame
		if win_size.x == 1280:
			var lbl_rango: Label = rep.get_node_or_null("%LblRango") as Label
			_assert(lbl_rango != null and lbl_rango.text in ["S", "A", "B", "C", "F"], "ReporteFinal rank badge text missing")
			var log_vbox: VBoxContainer = rep.get_node_or_null("%LogVBox") as VBoxContainer
			_assert(log_vbox != null and log_vbox.get_child_count() >= 1, "ReporteFinal did not render structured decision rows")
		var rep_clip := _check_no_clipped_controls(rep, vp_rect, "reporte_%dx%d" % [win_size.x, win_size.y])
		_assert(rep_clip.is_empty(), "ReporteFinal clipped: " + str(rep_clip))
		rep.queue_free()
		await process_frame

	print("TEST_UI_UX_OVERHAUL_OK")
	quit(0)
