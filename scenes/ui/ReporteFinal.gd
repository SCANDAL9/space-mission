extends Control

## Post-mission analytical report screen reading GameState.ultimo_resumen
## and GameState.telemetria["decisiones_log"].

@onready var _lbl_resultado: Label = %LblResultado
@onready var _lbl_motivo: Label = %LblMotivo
@onready var _lbl_metricas: Label = %LblMetricas
@onready var _lbl_diagnostico_titulo: Label = %LblDiagnosticoTitulo
@onready var _log_vbox: VBoxContainer = %LogVBox
@onready var _btn_reintentar: Button = %BtnReintentar
@onready var _btn_hangar: Button = %BtnHangar
@onready var _btn_selector: Button = %BtnSelector
@onready var _btn_idioma: Button = %BtnIdioma


func _ready() -> void:
	_btn_reintentar.pressed.connect(_on_reintentar)
	_btn_hangar.pressed.connect(_on_volver_hangar)
	_btn_selector.pressed.connect(_on_selector)
	_btn_idioma.pressed.connect(_on_btn_idioma_pressed)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)
	_cargar_reporte()


func _on_btn_idioma_pressed() -> void:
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
	_btn_reintentar.text = GameState.tr_es_en("Reintentar Misión", "Retry Mission")
	_btn_hangar.text = GameState.tr_es_en("Volver al Hangar", "Back to Hangar")
	_btn_selector.text = GameState.tr_es_en("Selector de Misiones", "Mission Selector")
	if _btn_idioma != null:
		_btn_idioma.text = GameState.tr_es_en("ES → EN", "EN → ES")

	if exito:
		_lbl_resultado.text = GameState.tr_es_en("MISIÓN EXITOSA · %s" % nombre_mision, "MISSION SUCCESS · %s" % nombre_mision)
		_lbl_resultado.add_theme_color_override("font_color", Color(0.32, 0.95, 0.65))
	else:
		_lbl_resultado.text = GameState.tr_es_en("FALLO CRÍTICO DE MISIÓN · %s" % nombre_mision, "CRITICAL MISSION FAILURE · %s" % nombre_mision)
		_lbl_resultado.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))

	_lbl_motivo.text = str(resumen.get("motivo", GameState.tr_es_en("Evaluación completada.", "Evaluation completed.")))

	var detalle_mision := ""
	if GameState.mision_actual == "luna":
		var luna: Dictionary = GameState.luna_progreso
		var vel_alunizaje: float = float(resumen.get("velocidad_alunizaje", luna.get("velocidad_impacto_final", 0.0)))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := GameState.tr_es_en("Intactas", "Intact") if (patas_eq and patas_int) else (GameState.tr_es_en("Rotas en impacto", "Broken on impact") if patas_eq else GameState.tr_es_en("No equipadas", "Not equipped"))
		var en_plat := bool(resumen.get("en_plataforma", false))
		detalle_mision = GameState.tr_es_en(
			"Velocidad de Alunizaje: %.2f m/s  |  Estado Patas: %s  |  Plataforma: %s" % [
				vel_alunizaje,
				estado_patas,
				"En zona segura" if en_plat else "Fuera de zona / Sin contacto"
			],
			"Touchdown Speed: %.2f m/s  |  Legs Status: %s  |  Landing Pad: %s" % [
				vel_alunizaje,
				estado_patas,
				"In safe zone" if en_plat else "Out of zone / No contact"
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
			"Alunizaje: %.2f m/s  |  Repetidor: %s  |  Apagón: %.1fs  |  Patas: %s" % [
				vel_alunizaje,
				rep_txt,
				t_apagon,
				estado_patas
			],
			"Touchdown: %.2f m/s  |  Relay: %s  |  Blackout: %.1fs  |  Legs: %s" % [
				vel_alunizaje,
				rep_txt,
				t_apagon,
				estado_patas
			]
		)
	elif GameState.mision_actual == "sol":
		var sol: Dictionary = GameState.sol_progreso
		var scan_pct: float = float(resumen.get("escaneo_progreso", sol.get("escaneo_progreso", 0.0)))
		var temp_pico: float = float(resumen.get("temp_pico", sol.get("temp_pico", 20.0)))
		var esc_ok := bool(resumen.get("escudo_frontal", sol.get("escudo_frontal", false)))
		detalle_mision = GameState.tr_es_en(
			"Escaneo Solar: %.0f%%  |  Temperatura Pico: %.0f°C  |  Escudo Frontal: %s" % [
				scan_pct,
				temp_pico,
				"Equipado" if esc_ok else "Ausente"
			],
			"Solar Scan: %.0f%%  |  Peak Temp: %.0f°C  |  Front Shield: %s" % [
				scan_pct,
				temp_pico,
				"Equipped" if esc_ok else "Missing"
			]
		)
	elif GameState.mision_actual == "marte":
		var luna: Dictionary = GameState.luna_progreso
		var marte: Dictionary = GameState.marte_progreso
		var vel_at: float = float(resumen.get("velocidad_aterrizaje", luna.get("velocidad_impacto_final", 0.0)))
		var para_ok := bool(resumen.get("paracaidas_desplegado", marte.get("paracaidas_desplegado", false)))
		var lag: float = float(resumen.get("latencia_seg", marte.get("latencia_seg", 1.5)))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := GameState.tr_es_en("Intactas", "Intact") if (patas_eq and patas_int) else (GameState.tr_es_en("Rotas", "Broken") if patas_eq else GameState.tr_es_en("No equipadas", "Not equipped"))
		detalle_mision = GameState.tr_es_en(
			"Aterrizaje: %.2f m/s  |  Paracaídas: %s  |  Latencia: %.1fs  |  Patas: %s" % [
				vel_at,
				"Desplegado" if para_ok else "No desplegado",
				lag,
				estado_patas
			],
			"Landing: %.2f m/s  |  Parachute: %s  |  Latency: %.1fs  |  Legs: %s" % [
				vel_at,
				"Deployed" if para_ok else "Not deployed",
				lag,
				estado_patas
			]
		)
	else:
		var fases_ok: int = int(resumen.get("fases_completadas", GameState.iss_progreso.get("fases_completadas", []).size()))
		var est_masa: float = float(resumen.get("estacion_masa", GameState.iss_progreso.get("estacion_masa", 1200.0)))
		var est_com: Vector2 = resumen.get("estacion_centro_masa", GameState.iss_progreso.get("estacion_centro_masa", Vector2.ZERO))
		detalle_mision = GameState.tr_es_en(
			"Fases ISS Completadas: %d/3  |  Estación Final: %.0f kg | CoM: (%.2f, %.2f)" % [
				fases_ok,
				est_masa,
				est_com.x,
				est_com.y
			],
			"ISS Phases Completed: %d/3  |  Final Station: %.0f kg | CoM: (%.2f, %.2f)" % [
				fases_ok,
				est_masa,
				est_com.x,
				est_com.y
			]
		)

	_lbl_metricas.text = GameState.tr_es_en(
		"Costo Nave: $%d  |  Masa Nave: %.0f kg  |  Ciencia Obtenida: %d\n"
		+ "Combustible Restante: %.1f / %.1f  |  Energía Restante: %.1f / %.1f\n"
		+ "%s",
		"Craft Cost: $%d  |  Craft Mass: %.0f kg  |  Science Earned: %d\n"
		+ "Remaining Fuel: %.1f / %.1f  |  Remaining Power: %.1f / %.1f\n"
		+ "%s"
	) % [
		int(tel.get("costo_total", 0)),
		float(tel.get("masa_total", 0.0)),
		int(tel.get("ciencia_obtenida", 0)),
		float(tel.get("combustible", 0.0)),
		float(tel.get("combustible_max", 0.0)),
		float(tel.get("energia", 0.0)),
		float(tel.get("energia_max", 0.0)),
		detalle_mision
	]

	for child in _log_vbox.get_children():
		_log_vbox.remove_child(child)
		child.queue_free()

	var log_items: Array = resumen.get("decisiones_log", tel.get("decisiones_log", []))
	if log_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = GameState.tr_es_en(
			"• No se registraron eventos críticos adicionales durante el vuelo.",
			"• No additional critical events recorded during flight."
		)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_log_vbox.add_child(empty_lbl)
	else:
		for entry in log_items:
			var texto := str(entry)
			var lower := texto.to_lower()
			var row_panel := PanelContainer.new()
			var row_style := StyleBoxFlat.new()
			row_style.set_corner_radius_all(6)
			row_style.set_border_width_all(1)
			row_style.set_content_margin_all(10)

			var es_alerta := (
				"excedió" in texto or "exceeded" in lower or "brusco" in texto or "hard" in lower
				or "agotó" in texto or "depleted" in lower or "sin energía" in lower or "no power" in lower
				or "CRÍTICO" in texto or "CRITICAL" in texto or "Colisión" in texto or "Collision" in texto
				or "integridad" in lower or "integrity" in lower or "volcó" in texto or "volcada" in texto
				or "tipped" in lower or "rotas" in lower or "broken" in lower or "superó" in texto
				or "fuera de zona" in lower or "outside" in lower or "apagón" in lower or "blackout" in lower
				or "crítica" in texto or "derriti" in texto or "melting" in lower
				or "Sin Escudo" in texto or "No Heat Shield" in texto or "Fallo térmico" in texto or "Thermal failure" in texto
			)
			var es_aviso := (
				"asimétrico" in lower or "asymmetric" in lower or "negativo" in lower or "negative" in lower
				or "Sin Propulsores" in texto or "No Fine RCS" in texto or "reserva orbital" in lower or "reserve" in lower
				or "Sin patas" in lower or "Sin Patas" in texto or "No Landing Legs" in texto or "No Legs" in texto
				or "insuficiente" in lower or "insufficient" in lower or "Sin Satélite" in texto or "No Relay" in texto
				or "soltado tarde" in lower or "deployed late" in lower or "ajustada" in lower or "tight" in lower
				or "frágil" in lower or "fragile" in lower or "Sin Radiadores" in texto or "No Thermal Radiator" in texto
				or "Sin Paracaídas" in texto or "No Supersonic Parachute" in texto
				or "Sin Computadora" in texto or "No Flight Computer" in texto or "Input Lag" in texto
			)

			var prefijo := "✓ "
			var color_txt := Color(0.84, 0.96, 0.88)
			if es_alerta:
				prefijo = "✕ "
				color_txt = Color(1.0, 0.72, 0.72)
				row_style.bg_color = Color(0.22, 0.07, 0.09, 0.78)
				row_style.border_color = Color(0.95, 0.35, 0.35, 0.7)
			elif es_aviso:
				prefijo = "⚠ "
				color_txt = Color(1.0, 0.88, 0.62)
				row_style.bg_color = Color(0.2, 0.15, 0.05, 0.78)
				row_style.border_color = Color(0.95, 0.72, 0.25, 0.7)
			else:
				row_style.bg_color = Color(0.06, 0.14, 0.18, 0.78)
				row_style.border_color = Color(0.25, 0.72, 0.62, 0.65)

			row_panel.add_theme_stylebox_override("panel", row_style)
			var item_lbl := Label.new()
			item_lbl.text = prefijo + texto
			item_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			item_lbl.add_theme_font_size_override("font_size", 14)
			item_lbl.add_theme_color_override("font_color", color_txt)
			row_panel.add_child(item_lbl)
			_log_vbox.add_child(row_panel)


func _on_reintentar() -> void:
	GameState.preparar_vuelo()
	var escena: String = str(GameState.obtener_config_mision_actual().get("escena", ""))
	if escena != "" and ResourceLoader.exists(escena):
		get_tree().change_scene_to_file(escena)


func _on_volver_hangar() -> void:
	if ResourceLoader.exists(GameState.SCENE_HANGAR):
		get_tree().change_scene_to_file(GameState.SCENE_HANGAR)


func _on_selector() -> void:
	if ResourceLoader.exists(GameState.SCENE_SELECTOR):
		get_tree().change_scene_to_file(GameState.SCENE_SELECTOR)
