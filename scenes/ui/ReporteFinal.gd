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

	var fases_ok: int = int(resumen.get("fases_completadas", GameState.iss_progreso.get("fases_completadas", []).size()))
	var est_masa: float = float(resumen.get("estacion_masa", GameState.iss_progreso.get("estacion_masa", 1200.0)))
	var est_com: Vector2 = resumen.get("estacion_centro_masa", GameState.iss_progreso.get("estacion_centro_masa", Vector2.ZERO))

	_lbl_metricas.text = (
		"Costo Nave: $%d  |  Masa Nave: %.0f kg  |  Ciencia Obtenida: %d\n"
		+ "Combustible Restante: %.1f / %.1f  |  Energía Restante: %.1f / %.1f\n"
		+ "Fases ISS Completadas: %d/3  |  Estación Final: %.0f kg | CoM: (%.2f, %.2f)"
	) % [
		int(tel.get("costo_total", 0)),
		float(tel.get("masa_total", 0.0)),
		int(tel.get("ciencia_obtenida", 0)),
		float(tel.get("combustible", 0.0)),
		float(tel.get("combustible_max", 0.0)),
		float(tel.get("energia", 0.0)),
		float(tel.get("energia_max", 0.0)),
		fases_ok,
		est_masa,
		est_com.x,
		est_com.y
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
			var item_lbl := Label.new()
			item_lbl.text = "• %s" % str(entry)
			item_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			item_lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98))
			_log_vbox.add_child(item_lbl)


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
