extends SceneTree

## Unit & UI tests for S4/T4:
## MissionLogBus [T+MM:SS] formatting, INFO/AVISO/FALLO filters, cooldown debouncing,
## live HUD non-blocking [L] panel, and ReporteFinal timeline rendering at 1280x720 & 953x513.

var _failures: int = 0
var _signal_hits: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("MISSION_LOG ASSERT FAILED: %s" % msg)
		_failures += 1


func _init() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	var bus: Node = root.get_node_or_null("MissionLogBus")
	var chm: Node = root.get_node_or_null("ComponentHealthManager")
	_check(gs != null and bus != null and chm != null, "Autoloads requeridos deben estar activos")
	if gs == null or bus == null:
		quit(1)
		return

	gs.configurar_mision("luna")
	gs.preparar_vuelo()
	gs.telemetria["tiempo_mision_seg"] = 75.0
	gs.telemetria["throttle"] = 0.65

	bus.log_agregado.connect(func(_e: Dictionary) -> void:
		_signal_hits += 1
	)
	var e_info: Dictionary = bus.registrar("INFO", "Encendido nominal de etapa S1", "k_ign", 5.0)
	var e_dup: Dictionary = bus.registrar("INFO", "Duplicado inmediato", "k_ign", 5.0)
	var e_warn: Dictionary = bus.registrar("AVISO", "Presión dinámica elevada", "k_q", 2.0)
	var e_fail: Dictionary = bus.registrar("FALLO", "Pérdida de panel solar lateral", "", 0.0, true)

	_check(str(e_info.get("timestamp", "")) == "T+01:15", "Timestamp debe formatear T+MM:SS (got %s)" % str(e_info.get("timestamp", "")))
	_check(e_dup.is_empty(), "Debounce cooldown debe suprimir eventos repetidos en la ventana")
	_check(_signal_hits >= 3, "MissionLogBus debe emitir log_agregado en registros válidos")
	_check(bus.obtener_entradas("FALLO").size() == 1, "Filtro FALLO debe aislar eventos críticos")
	_check(bus.obtener_entradas("AVISO").size() >= 1, "Filtro AVISO debe aislar advertencias")
	_check(bus.obtener_entradas("TODAS").size() >= 4, "Filtro TODAS debe devolver toda la bitácora")
	_check(not Array(gs.telemetria.get("decisiones_log", [])).is_empty(), "mirror_decision=true debe espejar a decisiones_log")

	# Verificar HUD [L] PanelBitacora sin bloqueo y geometría a 1280x720 y 953x513
	var hud: CanvasLayer = (load("res://scenes/ui/HUD.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame

	var btn_log := hud.get_node_or_null("%BtnBitacora") as Button
	var pnl_log := hud.get_node_or_null("%PanelBitacora") as PanelContainer
	var lbl_sub := hud.get_node_or_null("%LblSubsistemas") as Label
	var vbox_log := hud.get_node_or_null("%BitacoraVBox") as VBoxContainer
	var hint := hud.get_node_or_null("%ControlesHint") as Label
	var lbl_fino := hud.get_node_or_null("%LblModoFino") as Label

	_check(btn_log != null and pnl_log != null and lbl_sub != null and vbox_log != null, "HUD debe exponer controles de Bitácora y Status")
	_check(pnl_log.mouse_filter == Control.MOUSE_FILTER_IGNORE, "PanelBitacora debe usar MOUSE_FILTER_IGNORE para nunca bloquear vuelo")
	_check("65%" in lbl_fino.text and "S1" in lbl_fino.text, "HUD debe mostrar Etapa activa y Throttle %% en tiempo real (got: %s)" % lbl_fino.text)
	_check("Etapa" in hint.text or "Stage" in hint.text, "Hint HUD debe indicar Espacio=Etapa en lugar de freno mágico")

	hud.toggle_bitacora()
	await process_frame
	_check(pnl_log.visible, "toggle_bitacora() debe mostrar PanelBitacora")
	_check(vbox_log.get_child_count() >= 3, "BitacoraVBox debe listar eventos del vuelo en HUD")

	for vp_sz in [Vector2i(1280, 720), Vector2i(953, 513)]:
		root.size = vp_sz
		await process_frame
		await process_frame
		var vis_sz: Vector2 = root.get_visible_rect().size
		var r := pnl_log.get_global_rect()
		_check(r.position.x >= 0.0 and r.end.x <= vis_sz.x + 1.0 and r.end.y <= vis_sz.y + 1.0,
			"PanelBitacora no debe salirse de viewport %s vis=%s (rect=%s)" % [str(vp_sz), str(vis_sz), str(r)])

	hud.queue_free()
	await process_frame

	# Verificar ReporteFinal renderiza eventos de MissionLogBus + subsistemas
	gs.finalizar_mision(false, {"motivo": "Prueba bitácora", "rango": "D"})
	var rep: Control = (load("res://scenes/ui/ReporteFinal.tscn") as PackedScene).instantiate() as Control
	root.add_child(rep)
	await process_frame
	var rep_log := rep.get_node_or_null("%LogVBox") as VBoxContainer
	_check(rep_log != null and rep_log.get_child_count() >= 4, "ReporteFinal debe incluir resumen de subsistemas + bitácora completa (rows=%d)" % (rep_log.get_child_count() if rep_log else 0))
	rep.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_MISSION_LOG_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_MISSION_LOG_OK")
		quit(0)
