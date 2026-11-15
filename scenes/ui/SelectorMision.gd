extends Control

## Mission selector screen (run/main_scene) for Odisea Orbital.
## Lists all 5 missions from GameState.MISIONES_CONFIG and launches Hangar3D for enabled missions.

const ORDEN_MISIONES: Array[String] = ["luna", "lado_oscuro", "sol", "marte", "iss"]

@onready var _destacada_box: VBoxContainer = %DestacadaBox
@onready var _proximas_grid: GridContainer = %ProximasGrid
@onready var _estado_label: Label = %EstadoLabel


func _ready() -> void:
	_estado_label.text = ""
	_construir_tarjetas()


func _construir_tarjetas() -> void:
	for child in _destacada_box.get_children():
		child.queue_free()
	for child in _proximas_grid.get_children():
		child.queue_free()

	for id_mision in ORDEN_MISIONES:
		if not GameState.MISIONES_CONFIG.has(id_mision):
			continue
		var cfg: Dictionary = GameState.MISIONES_CONFIG[id_mision]
		var habilitada: bool = bool(cfg.get("habilitada", false))
		var tarjeta := _crear_tarjeta(id_mision, cfg, habilitada)
		if habilitada:
			_destacada_box.add_child(tarjeta)
		else:
			_proximas_grid.add_child(tarjeta)

	var label_proximas := get_node_or_null("Margen/RootVBox/CardsScroll/CardsVBox/LabelProximas") as CanvasItem
	if label_proximas != null:
		label_proximas.visible = _proximas_grid.get_child_count() > 0
	_proximas_grid.visible = _proximas_grid.get_child_count() > 0


func _crear_tarjeta(id_mision: String, cfg: Dictionary, habilitada: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Card_%s" % id_mision
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.14, 0.24, 0.96) if habilitada else Color(0.06, 0.09, 0.15, 0.9)
	style.border_color = Color(0.24, 0.86, 0.72, 1.0) if habilitada else Color(0.2, 0.27, 0.38, 0.8)
	style.set_border_width_all(2 if habilitada else 1)
	style.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)

	var titulo := Label.new()
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.text = "Misión %d · %s (%s)" % [
		int(cfg.get("numero", 0)),
		str(cfg.get("nombre", "")),
		str(cfg.get("subtitulo", ""))
	]
	titulo.add_theme_font_size_override("font_size", 20 if habilitada else 15)
	titulo.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0) if habilitada else Color(0.68, 0.75, 0.84))
	top.add_child(titulo)

	var estado_badge := Label.new()
	estado_badge.text = "DISPONIBLE" if habilitada else "PRÓXIMAMENTE"
	estado_badge.add_theme_font_size_override("font_size", 13)
	estado_badge.add_theme_color_override("font_color", Color(0.3, 0.95, 0.72) if habilitada else Color(0.55, 0.62, 0.72))
	top.add_child(estado_badge)

	var desc := Label.new()
	desc.text = str(cfg.get("descripcion", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14 if habilitada else 12)
	desc.add_theme_color_override("font_color", Color(0.8, 0.88, 0.96) if habilitada else Color(0.55, 0.62, 0.72))
	vbox.add_child(desc)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	vbox.add_child(bottom)

	var limites := Label.new()
	limites.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limites.text = "Presupuesto: $%d  |  Masa máx: %.0f kg  |  Gravedad: %.2f m/s²" % [
		int(cfg.get("presupuesto_max", 0)),
		float(cfg.get("masa_maxima", 0.0)),
		float(cfg.get("gravedad", 0.0))
	]
	limites.add_theme_font_size_override("font_size", 13 if habilitada else 11)
	limites.add_theme_color_override("font_color", Color(0.62, 0.82, 0.96) if habilitada else Color(0.48, 0.54, 0.64))
	bottom.add_child(limites)

	var btn := Button.new()
	btn.text = "Diseñar Nave en Hangar →" if habilitada else "En desarrollo"
	btn.disabled = not habilitada
	btn.custom_minimum_size = Vector2(210 if habilitada else 130, 36 if habilitada else 28)
	if habilitada:
		btn.pressed.connect(_on_seleccionar_mision.bind(id_mision))
	bottom.add_child(btn)

	return card


func _on_seleccionar_mision(id_mision: String) -> void:
	GameState.configurar_mision(id_mision)
	if not ResourceLoader.exists(GameState.SCENE_HANGAR):
		_estado_label.text = "Error: No se encontró %s" % GameState.SCENE_HANGAR
		return
	get_tree().change_scene_to_file(GameState.SCENE_HANGAR)
