extends Control

## Mission selector screen (run/main_scene) for Odisea Orbital.
## Lists all 5 missions from GameState.MISIONES_CONFIG and launches Hangar3D for enabled missions.

const ORDEN_MISIONES: Array[String] = ["luna", "lado_oscuro", "sol", "marte", "iss"]

@onready var _destacada_box: VBoxContainer = %DestacadaBox
@onready var _proximas_grid: GridContainer = %ProximasGrid
@onready var _estado_label: Label = %EstadoLabel
@onready var _titulo_label: Label = %Titulo
@onready var _subtitulo_label: Label = %Subtitulo
@onready var _badge_label: Label = %Badge
@onready var _label_proximas: Label = %LabelProximas
@onready var _footer_hint: Label = %FooterHint
@onready var _btn_modo_piloto: Button = %BtnModoPiloto
@onready var _btn_idioma: Button = %BtnIdioma


func _ready() -> void:
	_estado_label.text = ""
	_btn_idioma.pressed.connect(_on_btn_idioma_pressed)
	_btn_modo_piloto.pressed.connect(_on_btn_modo_piloto_pressed)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)
	if not GameState.modo_piloto_cambiado.is_connected(_on_modo_piloto_cambiado):
		GameState.modo_piloto_cambiado.connect(_on_modo_piloto_cambiado)
	_actualizar_textos_estaticos()
	_construir_tarjetas()


func _on_btn_idioma_pressed() -> void:
	GameState.alternar_idioma()


func _on_btn_modo_piloto_pressed() -> void:
	GameState.alternar_modo_piloto()


func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	_actualizar_textos_estaticos()
	_construir_tarjetas()


func _on_modo_piloto_cambiado(_nuevo_modo: String) -> void:
	_actualizar_boton_modo_piloto()


func _actualizar_boton_modo_piloto() -> void:
	if _btn_modo_piloto == null:
		return
	var auto := GameState.es_modo_automatico()
	if auto:
		_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Auto [F]", "Pilot: Auto [F]")
		_btn_modo_piloto.modulate = Color(0.45, 0.96, 0.72)
	else:
		_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Manual [F]", "Pilot: Manual [F]")
		_btn_modo_piloto.modulate = Color(0.88, 0.94, 1.0)


func _actualizar_textos_estaticos() -> void:
	_btn_idioma.text = GameState.tr_es_en("ES → EN", "EN → ES")
	_actualizar_boton_modo_piloto()
	if _titulo_label != null:
		_titulo_label.text = GameState.tr_es_en("ODISEA ORBITAL", "ORBITAL ODYSSEY")
	if _subtitulo_label != null:
		_subtitulo_label.text = GameState.tr_es_en(
			"Simulador 2.5D de Ingeniería Espacial y Pilotaje · NASA Space Apps Challenge",
			"2.5D Space Engineering & Flight Simulator · NASA Space Apps Challenge"
		)
	if _badge_label != null:
		_badge_label.text = GameState.tr_es_en(
			"Campaña Completa Activa: 5 / 5 Misiones",
			"Full Campaign Active: 5 / 5 Missions"
		)
	if _label_proximas != null:
		_label_proximas.text = GameState.tr_es_en(
			"Campaña Completa (Próximas Misiones)",
			"Full Campaign (Upcoming Missions)"
		)
	if _footer_hint != null:
		_footer_hint.text = GameState.tr_es_en(
			"Flujo de Misión:  1. Seleccionar Misión  →  2. Ensamblar en Hangar 3D  →  3. Pilotar en Entorno 2.5D  →  4. Reporte Analítico",
			"Mission Flow:  1. Select Mission  →  2. Assemble in 3D Hangar  →  3. Fly in 2.5D Space  →  4. Analytical Report"
		)


func _construir_tarjetas() -> void:
	for child in _destacada_box.get_children():
		_destacada_box.remove_child(child)
		child.queue_free()
	for child in _proximas_grid.get_children():
		_proximas_grid.remove_child(child)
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

	var nombre_m := GameState.obtener_texto_mision(id_mision, "nombre")
	var subtitulo_m := GameState.obtener_texto_mision(id_mision, "subtitulo")
	var desc_m := GameState.obtener_texto_mision(id_mision, "descripcion")

	var titulo := Label.new()
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.text = GameState.tr_es_en(
		"Misión %d · %s (%s)" % [int(cfg.get("numero", 0)), nombre_m, subtitulo_m],
		"Mission %d · %s (%s)" % [int(cfg.get("numero", 0)), nombre_m, subtitulo_m]
	)
	titulo.add_theme_font_size_override("font_size", 20 if habilitada else 15)
	titulo.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0) if habilitada else Color(0.68, 0.75, 0.84))
	top.add_child(titulo)

	var estado_badge := Label.new()
	estado_badge.text = GameState.tr_es_en("DISPONIBLE", "AVAILABLE") if habilitada else GameState.tr_es_en("PRÓXIMAMENTE", "COMING SOON")
	estado_badge.add_theme_font_size_override("font_size", 13)
	estado_badge.add_theme_color_override("font_color", Color(0.3, 0.95, 0.72) if habilitada else Color(0.55, 0.62, 0.72))
	top.add_child(estado_badge)

	var desc := Label.new()
	desc.text = desc_m
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14 if habilitada else 12)
	desc.add_theme_color_override("font_color", Color(0.8, 0.88, 0.96) if habilitada else Color(0.55, 0.62, 0.72))
	vbox.add_child(desc)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	vbox.add_child(bottom)

	var limites := Label.new()
	limites.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limites.text = GameState.tr_es_en(
		"Presupuesto: $%d  |  Masa máx: %.0f kg  |  Gravedad: %.2f m/s²" % [
			int(cfg.get("presupuesto_max", 0)),
			float(cfg.get("masa_maxima", 0.0)),
			float(cfg.get("gravedad", 0.0))
		],
		"Budget: $%d  |  Max mass: %.0f kg  |  Gravity: %.2f m/s²" % [
			int(cfg.get("presupuesto_max", 0)),
			float(cfg.get("masa_maxima", 0.0)),
			float(cfg.get("gravedad", 0.0))
		]
	)
	limites.add_theme_font_size_override("font_size", 13 if habilitada else 11)
	limites.add_theme_color_override("font_color", Color(0.62, 0.82, 0.96) if habilitada else Color(0.48, 0.54, 0.64))
	bottom.add_child(limites)

	var btn := Button.new()
	btn.text = GameState.tr_es_en("Diseñar Nave en Hangar →", "Design Craft in Hangar →") if habilitada else GameState.tr_es_en("En desarrollo", "In development")
	btn.disabled = not habilitada
	btn.custom_minimum_size = Vector2(210 if habilitada else 130, 36 if habilitada else 28)
	if habilitada:
		btn.pressed.connect(_on_seleccionar_mision.bind(id_mision))
	bottom.add_child(btn)

	return card


func _on_seleccionar_mision(id_mision: String) -> void:
	GameState.configurar_mision(id_mision)
	if not ResourceLoader.exists(GameState.SCENE_HANGAR):
		_estado_label.text = GameState.tr_es_en("Error: No se encontró %s" % GameState.SCENE_HANGAR, "Error: %s not found" % GameState.SCENE_HANGAR)
		return
	get_tree().change_scene_to_file(GameState.SCENE_HANGAR)
