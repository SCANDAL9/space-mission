extends Control

## Post-mission analytical report screen reading GameState.ultimo_resumen
## and GameState.telemetria["decisiones_log"].

@onready var _lbl_resultado: Label = %LblResultado
@onready var _lbl_motivo: Label = %LblMotivo
@onready var _lbl_metricas: Label = %LblMetricas
@onready var _log_vbox: VBoxContainer = %LogVBox
@onready var _btn_reintentar: Button = %BtnReintentar
@onready var _btn_hangar: Button = %BtnHangar
@onready var _btn_selector: Button = %BtnSelector


func _ready() -> void:
	_btn_reintentar.pressed.connect(_on_reintentar)
	_btn_hangar.pressed.connect(_on_volver_hangar)
	_btn_selector.pressed.connect(_on_selector)
	_cargar_reporte()


func _cargar_reporte() -> void:
	var resumen: Dictionary = GameState.ultimo_resumen
	var tel: Dictionary = GameState.telemetria
	var exito: bool = bool(resumen.get("exito", false))

	if exito:
		_lbl_resultado.text = "MISIÓN EXITOSA · %s" % str(GameState.obtener_config_mision_actual().get("nombre", "")).to_upper()
		_lbl_resultado.add_theme_color_override("font_color", Color(0.32, 0.95, 0.65))
	else:
		_lbl_resultado.text = "FALLO CRÍTICO DE MISIÓN · %s" % str(GameState.obtener_config_mision_actual().get("nombre", "")).to_upper()
		_lbl_resultado.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))

	_lbl_motivo.text = str(resumen.get("motivo", "Evaluación completada."))

	var detalle_mision := ""
	if GameState.mision_actual == "luna":
		var luna: Dictionary = GameState.luna_progreso
		var vel_alunizaje: float = float(resumen.get("velocidad_alunizaje", luna.get("velocidad_impacto_final", 0.0)))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := "Intactas" if (patas_eq and patas_int) else ("Rotas en impacto" if patas_eq else "No equipadas")
		var en_plat := bool(resumen.get("en_plataforma", false))
		detalle_mision = "Velocidad de Alunizaje: %.2f m/s  |  Estado Patas: %s  |  Plataforma: %s" % [
			vel_alunizaje,
			estado_patas,
			"En zona segura" if en_plat else "Fuera de zona / Sin contacto"
		]
	elif GameState.mision_actual == "lado_oscuro":
		var luna: Dictionary = GameState.luna_progreso
		var osc: Dictionary = GameState.oscuro_progreso
		var vel_alunizaje: float = float(resumen.get("velocidad_alunizaje", luna.get("velocidad_impacto_final", 0.0)))
		var rep_los := bool(resumen.get("repetidor_en_linea_vista", osc.get("repetidor_en_linea_vista", false)))
		var rep_txt := "En órbita (enlace OK)" if rep_los else "Sin enlace terrestre"
		var t_apagon: float = float(resumen.get("tiempo_apagon", osc.get("tiempo_apagon", 0.0)))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := "Intactas" if (patas_eq and patas_int) else ("Rotas" if patas_eq else "No equipadas")
		detalle_mision = "Alunizaje: %.2f m/s  |  Repetidor: %s  |  Apagón: %.1fs  |  Patas: %s" % [
			vel_alunizaje,
			rep_txt,
			t_apagon,
			estado_patas
		]
	elif GameState.mision_actual == "sol":
		var sol: Dictionary = GameState.sol_progreso
		var scan_pct: float = float(resumen.get("escaneo_progreso", sol.get("escaneo_progreso", 0.0)))
		var temp_pico: float = float(resumen.get("temp_pico", sol.get("temp_pico", 20.0)))
		var esc_ok := bool(resumen.get("escudo_frontal", sol.get("escudo_frontal", false)))
		detalle_mision = "Escaneo Solar: %.0f%%  |  Temperatura Pico: %.0f°C  |  Escudo Frontal: %s" % [
			scan_pct,
			temp_pico,
			"Equipado" if esc_ok else "Ausente"
		]
	elif GameState.mision_actual == "marte":
		var luna: Dictionary = GameState.luna_progreso
		var marte: Dictionary = GameState.marte_progreso
		var vel_at: float = float(resumen.get("velocidad_aterrizaje", luna.get("velocidad_impacto_final", 0.0)))
		var para_ok := bool(resumen.get("paracaidas_desplegado", marte.get("paracaidas_desplegado", false)))
		var lag: float = float(resumen.get("latencia_seg", marte.get("latencia_seg", 1.5)))
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(resumen.get("patas_intactas", luna.get("patas_intactas", false)))
		var estado_patas := "Intactas" if (patas_eq and patas_int) else ("Rotas" if patas_eq else "No equipadas")
		detalle_mision = "Aterrizaje: %.2f m/s  |  Paracaídas: %s  |  Latencia: %.1fs  |  Patas: %s" % [
			vel_at,
			"Desplegado" if para_ok else "No desplegado",
			lag,
			estado_patas
		]
	else:
		var fases_ok: int = int(resumen.get("fases_completadas", GameState.iss_progreso.get("fases_completadas", []).size()))
		var est_masa: float = float(resumen.get("estacion_masa", GameState.iss_progreso.get("estacion_masa", 1200.0)))
		var est_com: Vector2 = resumen.get("estacion_centro_masa", GameState.iss_progreso.get("estacion_centro_masa", Vector2.ZERO))
		detalle_mision = "Fases ISS Completadas: %d/3  |  Estación Final: %.0f kg | CoM: (%.2f, %.2f)" % [
			fases_ok,
			est_masa,
			est_com.x,
			est_com.y
		]

	_lbl_metricas.text = (
		"Costo Nave: $%d  |  Masa Nave: %.0f kg  |  Ciencia Obtenida: %d\n"
		+ "Combustible Restante: %.1f / %.1f  |  Energía Restante: %.1f / %.1f\n"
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
		child.queue_free()

	var log_items: Array = resumen.get("decisiones_log", tel.get("decisiones_log", []))
	if log_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "• No se registraron eventos críticos adicionales durante el vuelo."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_log_vbox.add_child(empty_lbl)
	else:
		for entry in log_items:
			var texto := str(entry)
			var row_panel := PanelContainer.new()
			var row_style := StyleBoxFlat.new()
			row_style.set_corner_radius_all(6)
			row_style.set_border_width_all(1)
			row_style.set_content_margin_all(10)

			var es_alerta := ("excedió" in texto or "brusco" in texto or "agotó" in texto or "sin energía" in texto or "CRÍTICO" in texto or "Colisión" in texto or "integridad" in texto or "volcó" in texto or "volcada" in texto or "rotas" in texto or "superó" in texto or "fuera de zona" in texto.to_lower() or "Apagón" in texto or "crítica" in texto or "derriti" in texto or "Sin Escudo" in texto or "Fallo térmico" in texto)
			var es_aviso := ("asimétrico" in texto or "negativo" in texto or "Sin Propulsores" in texto or "reserva orbital" in texto or "Sin patas" in texto or "Sin Patas" in texto or "insuficiente" in texto or "Sin Satélite" in texto or "soltado tarde" in texto or "ajustada" in texto or "frágil" in texto or "Sin Radiadores" in texto or "Sin Paracaídas" in texto or "Sin Computadora" in texto or "Input Lag completo" in texto)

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
