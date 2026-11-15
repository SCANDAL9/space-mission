extends Control

## Post-mission analytical report screen displaying mission rank (S/A/B/C/F),
## duration, peak thermal telemetry, engineering metrics, and structured
## Hangar->Flight decision diagnostics with next-mission progression.

@onready var _lbl_resultado: Label = %LblResultado
@onready var _lbl_motivo: Label = %LblMotivo
@onready var _badge_rango: PanelContainer = %BadgeRango
@onready var _lbl_rango: Label = %LblRango
@onready var _lbl_metricas: Label = %LblMetricas
@onready var _lbl_diagnostico_titulo: Label = %LblDiagnosticoTitulo
@onready var _log_vbox: VBoxContainer = %LogVBox
@onready var _btn_siguiente: Button = %BtnSiguienteMision
@onready var _btn_reintentar: Button = %BtnReintentar
@onready var _btn_hangar: Button = %BtnHangar
@onready var _btn_selector: Button = %BtnSelector
@onready var _btn_idioma: Button = %BtnIdioma


func _ready() -> void:
	_btn_siguiente.pressed.connect(_on_siguiente_mision)
	_btn_reintentar.pressed.connect(_on_reintentar)
	_btn_hangar.pressed.connect(_on_volver_hangar)
	_btn_selector.pressed.connect(_on_selector)
	_btn_idioma.pressed.connect(_on_btn_idioma_pressed)

	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)

	_configurar_estilo()
	_cargar_reporte()
	var exito := bool(GameState.ultimo_resumen.get("exito", false))
	AudioFX.play_ui("success" if exito else "fail")
	_enfocar_boton_inicial()


func _configurar_estilo() -> void:
	OrbitalTheme.apply_mono(_lbl_metricas, 13)
	OrbitalTheme.apply_mono(_lbl_rango, 26)
	OrbitalTheme.apply_button_variant(_btn_siguiente, "success")
	OrbitalTheme.apply_button_variant(_btn_reintentar, "primary")
	OrbitalTheme.apply_button_variant(_btn_hangar, "default")
	OrbitalTheme.apply_button_variant(_btn_selector, "ghost")
	OrbitalTheme.apply_button_variant(_btn_idioma, "ghost")

	_btn_siguiente.icon = OrbitalIcons.get_icon("rocket", 16, OrbitalTheme.PALETTE["text_primary"])
	_btn_reintentar.icon = OrbitalIcons.get_icon("undo", 15, OrbitalTheme.PALETTE["text_primary"])
	_btn_hangar.icon = OrbitalIcons.get_icon("nucleo", 15, OrbitalTheme.PALETTE["text_primary"])
	_btn_idioma.icon = OrbitalIcons.get_icon("lang", 15, OrbitalTheme.PALETTE["text_secondary"])


func _enfocar_boton_inicial() -> void:
	if _btn_siguiente.visible:
		_btn_siguiente.grab_focus()
	else:
		_btn_reintentar.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_back"):
		_on_selector()
		get_viewport().set_input_as_handled()


func _on_btn_idioma_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_idioma()


func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	_cargar_reporte()


func _cargar_reporte() -> void:
	var resumen: Dictionary = GameState.ultimo_resumen
	var tel: Dictionary = GameState.telemetria
	var exito: bool = bool(resumen.get("exito", false))
	var nombre_mision := GameState.obtener_texto_mision(GameState.mision_actual, "nombre").to_upper()

	if _lbl_diagnostico_titulo != null:
		_lbl_diagnostico_titulo.text = GameState.tr_es_en(
			"Diagnóstico de Ingeniería y Decisiones (Hangar → Vuelo):",
			"Engineering Diagnosis & Decision Log (Hangar → Flight):"
		)
	_btn_siguiente.text = GameState.tr_es_en("Siguiente Misión →", "Next Mission →")
	_btn_reintentar.text = GameState.tr_es_en("Reintentar Misión", "Retry Mission")
	_btn_hangar.text = GameState.tr_es_en("Volver al Hangar", "Back to Hangar")
	_btn_selector.text = GameState.tr_es_en("Selector de Misiones", "Mission Selector")
	_btn_idioma.text = GameState.tr_es_en("ES → EN", "EN → ES")

	var siguiente := GameState.obtener_siguiente_mision(GameState.mision_actual)
	_btn_siguiente.visible = exito and siguiente != ""

	var rango: String = str(resumen.get("rango", GameState.calcular_rango(exito, resumen)))
	_aplicar_badge_rango(rango)

	if exito:
		_lbl_resultado.text = GameState.tr_es_en("MISIÓN EXITOSA · %s" % nombre_mision, "MISSION SUCCESS · %s" % nombre_mision)
		_lbl_resultado.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"])
	else:
		_lbl_resultado.text = GameState.tr_es_en("FALLO CRÍTICO DE MISIÓN · %s" % nombre_mision, "CRITICAL MISSION FAILURE · %s" % nombre_mision)
		_lbl_resultado.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])

	_lbl_motivo.text = str(resumen.get("motivo", GameState.tr_es_en("Evaluación completada.", "Evaluation completed.")))

	var t_seg: float = float(resumen.get("tiempo_mision_seg", tel.get("tiempo_mision_seg", 0.0)))
	var mins: int = int(t_seg) / 60
	var secs: int = int(t_seg) % 60
	var dur_txt := "%02d:%02d" % [mins, secs]

	var detalle_mision := ""
	if GameState.mision_actual == "lanzamiento":
		var alt_f := float(resumen.get("altitud_final", tel.get("altitud", 0.0)))
		var maxq_f := float(resumen.get("max_q_pico", 0.0))
		detalle_mision = GameState.tr_es_en(
			"Ascenso LEO · Altitud: %.1f m | Max-Q Pico: %.1f%% | Duración: %s" % [alt_f, maxq_f * 100.0, dur_txt],
			"LEO Ascent · Altitude: %.1f m | Peak Max-Q: %.1f%% | Duration: %s" % [alt_f, maxq_f * 100.0, dur_txt]
		)
	elif GameState.mision_actual == "retorno_tierra":
		var vel_r := float(resumen.get("velocidad_impacto", tel.get("velocidad", Vector2.ZERO).length()))
		var zona_r := str(resumen.get("zona", GameState.tr_es_en("Océano / Tierra", "Ocean / Land")))
		var para_r := bool(resumen.get("paracaidas_desplegado", GameState.marte_progreso.get("paracaidas_desplegado", false)))
		detalle_mision = GameState.tr_es_en(
			"Retorno Tierra (%s) · Velocidad: %.2f m/s | Paracaídas: %s | Duración: %s" % [zona_r, vel_r, "Sí" if para_r else "No", dur_txt],
			"Earth Return (%s) · Speed: %.2f m/s | Parachutes: %s | Duration: %s" % [zona_r, vel_r, "Yes" if para_r else "No", dur_txt]
		)
	elif GameState.mision_actual == "luna":
		var luna: Dictionary = GameState.luna_progreso
		var vel_alunizaje: float = float(resumen.get("velocidad_alunizaje", luna.get("velocidad_impacto_final", 0.0)))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := GameState.tr_es_en("Intactas", "Intact") if (patas_eq and patas_int) else (GameState.tr_es_en("Rotas en impacto", "Broken on impact") if patas_eq else GameState.tr_es_en("No equipadas", "Not equipped"))
		var en_plat := bool(resumen.get("en_plataforma", false))
		detalle_mision = GameState.tr_es_en(
			"Velocidad de Alunizaje: %.2f m/s | Estado Patas: %s | Plataforma: %s | Duración: %s" % [
				vel_alunizaje,
				estado_patas,
				"En zona segura" if en_plat else "Fuera de zona / Sin contacto",
				dur_txt
			],
			"Touchdown Speed: %.2f m/s | Legs Status: %s | Landing Pad: %s | Duration: %s" % [
				vel_alunizaje,
				estado_patas,
				"In safe zone" if en_plat else "Out of zone / No contact",
				dur_txt
			]
		)
	elif GameState.mision_actual == "lado_oscuro":
		var luna: Dictionary = GameState.luna_progreso
		var osc: Dictionary = GameState.oscuro_progreso
		var vel_alunizaje: float = float(resumen.get("velocidad_alunizaje", luna.get("velocidad_impacto_final", 0.0)))
		var rep_los := bool(resumen.get("repetidor_en_linea_vista", osc.get("repetidor_en_linea_vista", false)))
		var rep_txt := GameState.tr_es_en("En órbita (enlace OK)", "In orbit (link OK)") if rep_los else GameState.tr_es_en("Sin enlace terrestre", "No Earth link")
		var t_apagon: float = float(resumen.get("tiempo_apagon", osc.get("tiempo_apagon", 0.0)))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := GameState.tr_es_en("Intactas", "Intact") if (patas_eq and patas_int) else (GameState.tr_es_en("Rotas", "Broken") if patas_eq else GameState.tr_es_en("No equipadas", "Not equipped"))
		detalle_mision = GameState.tr_es_en(
			"Alunizaje: %.2f m/s | Repetidor: %s | Apagón: %.1fs | Patas: %s | Duración: %s" % [
				vel_alunizaje, rep_txt, t_apagon, estado_patas, dur_txt
			],
			"Touchdown: %.2f m/s | Relay: %s | Blackout: %.1fs | Legs: %s | Duration: %s" % [
				vel_alunizaje, rep_txt, t_apagon, estado_patas, dur_txt
			]
		)
	elif GameState.mision_actual == "sol":
		var sol: Dictionary = GameState.sol_progreso
		var scan_pct: float = float(resumen.get("escaneo_progreso", sol.get("escaneo_progreso", 0.0)))
		var temp_pico: float = float(resumen.get("temp_pico", sol.get("temp_pico", 20.0)))
		var esc_ok := bool(resumen.get("escudo_frontal", sol.get("escudo_frontal", false)))
		detalle_mision = GameState.tr_es_en(
			"Escaneo Solar: %.0f%% | Temperatura Pico: %.0f°C | Escudo Frontal: %s | Duración: %s" % [
				scan_pct, temp_pico, "Equipado" if esc_ok else "Ausente", dur_txt
			],
			"Solar Scan: %.0f%% | Peak Temp: %.0f°C | Front Shield: %s | Duration: %s" % [
				scan_pct, temp_pico, "Equipped" if esc_ok else "Missing", dur_txt
			]
		)
	elif GameState.mision_actual == "marte":
		var luna: Dictionary = GameState.luna_progreso
		var marte: Dictionary = GameState.marte_progreso
		var vel_at: float = float(resumen.get("velocidad_aterrizaje", luna.get("velocidad_impacto_final", 0.0)))
		var para_ok := bool(resumen.get("paracaidas_desplegado", marte.get("paracaidas_desplegado", false)))
		var lag: float = float(resumen.get("latencia_seg", marte.get("latencia_seg", 1.5)))
		var temp_pico_m: float = float(resumen.get("temp_pico", marte.get("temp_pico", tel.get("temperatura", 20.0))))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := GameState.tr_es_en("Intactas", "Intact") if (patas_eq and patas_int) else (GameState.tr_es_en("Rotas", "Broken") if patas_eq else GameState.tr_es_en("No equipadas", "Not equipped"))
		detalle_mision = GameState.tr_es_en(
			"Aterrizaje: %.2f m/s | Paracaídas: %s | Latencia: %.1fs | Temp Pico: %.0f°C | Patas: %s | Duración: %s" % [
				vel_at, "Desplegado" if para_ok else "No desplegado", lag, temp_pico_m, estado_patas, dur_txt
			],
			"Landing: %.2f m/s | Parachute: %s | Latency: %.1fs | Peak Temp: %.0f°C | Legs: %s | Duration: %s" % [
				vel_at, "Deployed" if para_ok else "Not deployed", lag, temp_pico_m, estado_patas, dur_txt
			]
		)
	else:
		var fases_ok: int = int(resumen.get("fases_completadas", GameState.iss_progreso.get("fases_completadas", []).size()))
		var est_masa: float = float(resumen.get("estacion_masa", GameState.iss_progreso.get("estacion_masa", 1200.0)))
		var est_com: Vector2 = resumen.get("estacion_centro_masa", GameState.iss_progreso.get("estacion_centro_masa", Vector2.ZERO))
		detalle_mision = GameState.tr_es_en(
			"Fases ISS: %d/3 | Estación: %.0f kg | CoM: (%.2f, %.2f) | Duración: %s" % [
				fases_ok, est_masa, est_com.x, est_com.y, dur_txt
			],
			"ISS Phases: %d/3 | Final Station: %.0f kg | CoM: (%.2f, %.2f) | Duration: %s" % [
				fases_ok, est_masa, est_com.x, est_com.y, dur_txt
			]
		)

	_lbl_metricas.text = GameState.tr_es_en(
		"Rango: %s | Costo: $%d | Masa: %.0f kg | Ciencia: %d\n"
		+ "Combustible: %.1f / %.1f | Energía: %.1f / %.1f\n"
		+ "%s",
		"Rank: %s | Cost: $%d | Mass: %.0f kg | Science: %d\n"
		+ "Fuel: %.1f / %.1f | Power: %.1f / %.1f\n"
		+ "%s"
	) % [
		rango,
		int(tel.get("costo_total", 0)),
		float(tel.get("masa_total", 0.0)),
		int(tel.get("ciencia_obtenida", 0)),
		float(tel.get("combustible", 0.0)),
		float(tel.get("combustible_max", 0.0)),
		float(tel.get("energia", 0.0)),
		float(tel.get("energia_max", 0.0)),
		detalle_mision
	]

	_renderizar_decisiones(resumen, tel)


func _aplicar_badge_rango(rango: String) -> void:
	if _badge_rango == null or _lbl_rango == null:
		return
	var col: Color = OrbitalTheme.PALETTE["accent"]
	match rango:
		"S":
			col = Color("#34D399")
		"A":
			col = OrbitalTheme.PALETTE["accent"]
		"B":
			col = Color("#A78BFA")
		"C":
			col = OrbitalTheme.PALETTE["amber"]
		_:
			col = OrbitalTheme.PALETTE["danger"]
	_lbl_rango.text = rango
	_lbl_rango.add_theme_color_override("font_color", col)
	var bg := Color(col.r * 0.16, col.g * 0.16, col.b * 0.18, 0.94)
	_badge_rango.add_theme_stylebox_override("panel", OrbitalTheme.make_card_style(col, bg, 10))


func _renderizar_decisiones(resumen: Dictionary, tel: Dictionary) -> void:
	for child in _log_vbox.get_children():
		_log_vbox.remove_child(child)
		child.queue_free()

	var structured: Array = resumen.get("decisiones_estructuradas", tel.get("decisiones_estructuradas", []))
	var log_items: Array = resumen.get("decisiones_log", tel.get("decisiones_log", []))

	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm != null and chm.has_method("obtener_resumen_subsistemas"):
		var sr: Dictionary = chm.obtener_resumen_subsistemas()
		var sub_txt := GameState.tr_es_en(
			"Estado final de subsistemas · Propulsión %d%% · Estructura %d%% · Térmica %d%% · Energía %d%% · Ciencia %d%% (Averías: %d, Fugas: %d)" % [
				roundi(float(sr.get("propulsion", 100.0))),
				roundi(float(sr.get("estructura", 100.0))),
				roundi(float(sr.get("termica", 100.0))),
				roundi(float(sr.get("energia", 100.0))),
				roundi(float(sr.get("ciencia", 100.0))),
				int(sr.get("piezas_danadas", 0)),
				int(sr.get("fugas_activas", 0))
			],
			"Final Subsystem Status · Propulsion %d%% · Structure %d%% · Thermal %d%% · Power %d%% · Science %d%% (Damaged: %d, Leaks: %d)" % [
				roundi(float(sr.get("propulsion", 100.0))),
				roundi(float(sr.get("estructura", 100.0))),
				roundi(float(sr.get("termica", 100.0))),
				roundi(float(sr.get("energia", 100.0))),
				roundi(float(sr.get("ciencia", 100.0))),
				int(sr.get("piezas_danadas", 0)),
				int(sr.get("fugas_activas", 0))
			]
		)
		var sub_sev := "danger" if int(sr.get("fugas_activas", 0)) > 0 else ("warning" if int(sr.get("piezas_danadas", 0)) > 0 else "ok")
		_agregar_fila_decision(sub_txt, sub_sev, "subsistemas", -1.0)

	var bus := get_node_or_null("/root/MissionLogBus")
	var bus_entries: Array = bus.obtener_entradas("TODAS") if (bus != null and bus.has_method("obtener_entradas")) else []

	if structured.is_empty() and log_items.is_empty() and bus_entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = GameState.tr_es_en(
			"• No se registraron eventos críticos adicionales durante el vuelo.",
			"• No additional critical events recorded during flight."
		)
		empty_lbl.add_theme_color_override("font_color", OrbitalTheme.PALETTE["text_secondary"])
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_log_vbox.add_child(empty_lbl)
		return

	if not structured.is_empty():
		for item in structured:
			if item is Dictionary:
				var msg: String = str(item.get("texto", item.get("mensaje", "")))
				var raw_sev: String = str(item.get("severidad", "")).to_lower()
				var sev := "danger" if raw_sev in ["danger", "crit", "fail"] else ("warning" if raw_sev in ["warning", "warn"] else "")
				var fallback_sev := _clasificar_severidad_texto(msg)
				if sev == "" or (sev == "ok" and fallback_sev != "ok") or (raw_sev == "ok" and fallback_sev != "ok"):
					sev = fallback_sev
				var fase: String = str(item.get("fase", "vuelo"))
				var t_ev: float = float(item.get("tiempo", 0.0))
				_agregar_fila_decision(msg, sev, fase, t_ev)
			else:
				var msg_s := str(item)
				_agregar_fila_decision(msg_s, _clasificar_severidad_texto(msg_s), "vuelo", -1.0)
	else:
		for entry in log_items:
			var texto := str(entry)
			_agregar_fila_decision(texto, _clasificar_severidad_texto(texto), "", -1.0)

	for b_item in bus_entries:
		if not (b_item is Dictionary):
			continue
		var b_sev_raw := str(b_item.get("severidad", "INFO"))
		var b_sev := "danger" if b_sev_raw == "FALLO" else ("warning" if b_sev_raw == "AVISO" else "ok")
		var b_txt := "[%s] %s" % [str(b_item.get("timestamp", "T+00:00")), str(b_item.get("mensaje", ""))]
		var b_t := float(b_item.get("tiempo_seg", -1.0))
		_agregar_fila_decision(b_txt, b_sev, "bitacora", b_t)


func _clasificar_severidad_texto(texto: String) -> String:
	var lower := texto.to_lower()
	if (
		"excedió" in texto or "exceeded" in lower or "brusco" in texto or "hard" in lower
		or "agotó" in texto or "depleted" in lower or "sin energía" in lower or "no power" in lower
		or "crítico" in lower or "critical" in lower or "colisión" in lower or "collision" in lower
		or "integridad" in lower or "integrity" in lower or "volcó" in texto or "volcada" in texto
		or "tipped" in lower or "rotas" in lower or "broken" in lower or "superó" in texto
		or "fuera de zona" in lower or "outside" in lower or "apagón" in lower or "blackout" in lower
		or "crítica" in texto or "derriti" in texto or "melting" in lower
		or "sin escudo" in lower or "no heat shield" in lower or "fallo térmico" in lower or "thermal failure" in lower
	):
		return "danger"
	if (
		"asimétrico" in lower or "asymmetric" in lower or "negativo" in lower or "negative" in lower
		or "sin propulsores" in lower or "no fine rcs" in lower or "reserva orbital" in lower or "reserve" in lower
		or "sin patas" in lower or "no landing legs" in lower or "no legs" in lower
		or "insuficiente" in lower or "insufficient" in lower or "sin satélite" in lower or "no relay" in lower
		or "soltado tarde" in lower or "deployed late" in lower or "ajustada" in lower or "tight" in lower
		or "frágil" in lower or "fragile" in lower or "sin radiadores" in lower or "no thermal radiator" in lower
		or "sin paracaídas" in lower or "no supersonic parachute" in lower
		or "sin computadora" in lower or "no flight computer" in lower or "input lag" in lower
	):
		return "warning"
	return "ok"


func _agregar_fila_decision(texto: String, severidad: String, fase: String, tiempo: float) -> void:
	var row_panel := PanelContainer.new()
	var col_border: Color = OrbitalTheme.PALETTE["emerald"]
	var col_bg: Color = Color(0.05, 0.14, 0.16, 0.86)
	var col_txt: Color = Color(0.86, 0.98, 0.90)
	var icon_id := "ok"

	if severidad == "danger":
		col_border = OrbitalTheme.PALETTE["danger"]
		col_bg = Color(0.22, 0.06, 0.08, 0.86)
		col_txt = Color(1.0, 0.78, 0.78)
		icon_id = "danger"
	elif severidad == "warning":
		col_border = OrbitalTheme.PALETTE["amber"]
		col_bg = Color(0.20, 0.14, 0.04, 0.86)
		col_txt = Color(1.0, 0.90, 0.68)
		icon_id = "warn"

	row_panel.add_theme_stylebox_override("panel", OrbitalTheme.make_box(col_bg, col_border, 1, 6, 10, 8))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	row_panel.add_child(hbox)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(18, 18)
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = OrbitalIcons.get_icon(icon_id, 18, col_border)
	hbox.add_child(ico)

	var item_lbl := Label.new()
	var prefix := ""
	if fase != "" and tiempo >= 0.0:
		prefix = "[%s · T+%.0fs] " % [fase.to_upper(), tiempo]
	item_lbl.text = prefix + texto
	item_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_lbl.add_theme_font_size_override("font_size", 13)
	item_lbl.add_theme_color_override("font_color", col_txt)
	hbox.add_child(item_lbl)

	_log_vbox.add_child(row_panel)


func _on_siguiente_mision() -> void:
	AudioFX.play_ui("confirm")
	var sig := GameState.obtener_siguiente_mision(GameState.mision_actual)
	if sig != "":
		GameState.seleccionar_mision(sig)
		AudioFX.transition_to_scene(GameState.SCENE_HANGAR)


func _on_reintentar() -> void:
	AudioFX.play_ui("confirm")
	GameState.preparar_vuelo()
	var escena: String = str(GameState.obtener_config_mision_actual().get("escena", ""))
	if escena != "" and ResourceLoader.exists(escena):
		AudioFX.transition_to_scene(escena)


func _on_volver_hangar() -> void:
	AudioFX.play_ui("click")
	if ResourceLoader.exists(GameState.SCENE_HANGAR):
		AudioFX.transition_to_scene(GameState.SCENE_HANGAR)


func _on_selector() -> void:
	AudioFX.play_ui("click")
	if ResourceLoader.exists(GameState.SCENE_SELECTOR):
		AudioFX.transition_to_scene(GameState.SCENE_SELECTOR)
