extends Control

## Mission selector screen (run/main_scene) for Odisea Orbital.
## Lists all 7 campaign missions from GameState.MISIONES_CONFIG with aerospace cards,
## rank badges, vector mission icons, Sandbox toggle, Orbital Depot count, and SFX.

const ORDEN_MISIONES: Array[String] = [
	"lanzamiento",
	"iss",
	"luna",
	"lado_oscuro",
	"marte",
	"sol",
	"retorno_tierra"
]
const OrbitalThemeScript := preload("res://assets/ui/OrbitalTheme.gd")
const OrbitalIconsScript := preload("res://assets/ui/OrbitalIcons.gd")
const OrbitalDepotManagerScript := preload("res://core/OrbitalDepotManager.gd")

const MISSION_ACCENTS: Dictionary = {
	"lanzamiento": Color("#22D3EE"),
	"iss": Color("#10B981"),
	"luna": Color("#38BDF8"),
	"lado_oscuro": Color("#818CF8"),
	"marte": Color("#FB7185"),
	"sol": Color("#F59E0B"),
	"retorno_tierra": Color("#60A5FA")
}

@onready var _destacada_box: VBoxContainer = %DestacadaBox
@onready var _proximas_grid: GridContainer = %ProximasGrid
@onready var _estado_label: Label = %EstadoLabel
@onready var _titulo_label: Label = %Titulo
@onready var _subtitulo_label: Label = %Subtitulo
@onready var _badge_label: Label = %Badge
@onready var _sci_badge: Label = %SciBadge
@onready var _label_proximas: Label = %LabelProximas
@onready var _footer_hint: Label = %FooterHint
@onready var _btn_sandbox: Button = %BtnSandboxSelector
@onready var _btn_modo_piloto: Button = %BtnModoPiloto
@onready var _btn_idioma: Button = %BtnIdioma
@onready var _btn_ajustes: Button = %BtnAjustes

var _action_buttons: Array[Button] = []


func _ready() -> void:
	_estado_label.text = ""
	_aplicar_estilo_header()

	_btn_sandbox.pressed.connect(_on_btn_sandbox_pressed)
	_btn_idioma.pressed.connect(_on_btn_idioma_pressed)
	_btn_modo_piloto.pressed.connect(_on_btn_modo_piloto_pressed)
	_btn_ajustes.pressed.connect(_on_btn_ajustes_pressed)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)
	if not GameState.modo_piloto_cambiado.is_connected(_on_modo_piloto_cambiado):
		GameState.modo_piloto_cambiado.connect(_on_modo_piloto_cambiado)
	if GameState.has_signal("campana_actualizada") and not GameState.campana_actualizada.is_connected(_on_campana_actualizada):
		GameState.campana_actualizada.connect(_on_campana_actualizada)

	_actualizar_textos_estaticos()
	_construir_tarjetas()
	_conectar_foco_inicial.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pilot"):
		GameState.alternar_modo_piloto()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause_game"):
		_on_btn_ajustes_pressed()
		get_viewport().set_input_as_handled()


func _aplicar_estilo_header() -> void:
	OrbitalThemeScript.apply_mono(_badge_label, 12)
	OrbitalThemeScript.apply_mono(_sci_badge, 12)
	OrbitalThemeScript.apply_button_variant(_btn_idioma, "default")
	OrbitalThemeScript.apply_button_variant(_btn_ajustes, "ghost")
	_btn_idioma.icon = OrbitalIconsScript.get_icon("lang", 16, OrbitalThemeScript.PALETTE["accent"])
	_btn_ajustes.icon = OrbitalIconsScript.get_icon("settings", 16, OrbitalThemeScript.PALETTE["text_secondary"])


func _conectar_foco_inicial() -> void:
	if not _action_buttons.is_empty() and is_instance_valid(_action_buttons[0]):
		_action_buttons[0].grab_focus()


func _on_btn_sandbox_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_modo_sandbox()
	_actualizar_textos_estaticos()
	_construir_tarjetas()


func _on_btn_idioma_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_idioma()


func _on_btn_modo_piloto_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_modo_piloto()


func _on_btn_ajustes_pressed() -> void:
	AudioFX.play_ui("click")
	AudioFX.open_pause_menu(false)


func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	_actualizar_textos_estaticos()
	_construir_tarjetas()


func _on_modo_piloto_cambiado(_nuevo_modo: String) -> void:
	_actualizar_boton_modo_piloto()


func _on_campana_actualizada() -> void:
	_actualizar_textos_estaticos()
	_construir_tarjetas()


func _actualizar_boton_sandbox() -> void:
	if _btn_sandbox == null:
		return
	if GameState.modo_sandbox:
		_btn_sandbox.text = GameState.tr_es_en("Sandbox: ON", "Sandbox: ON")
		OrbitalThemeScript.apply_button_variant(_btn_sandbox, "warning")
	else:
		_btn_sandbox.text = GameState.tr_es_en("Sandbox: OFF", "Sandbox: OFF")
		OrbitalThemeScript.apply_button_variant(_btn_sandbox, "ghost")


func _actualizar_boton_modo_piloto() -> void:
	if _btn_modo_piloto == null:
		return
	var auto := GameState.es_modo_automatico()
	if auto:
		_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Auto [F]", "Pilot: Auto [F]")
		OrbitalThemeScript.apply_button_variant(_btn_modo_piloto, "success")
		_btn_modo_piloto.icon = OrbitalIconsScript.get_icon("autopilot", 16, OrbitalThemeScript.PALETTE["emerald"])
	else:
		_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Manual [F]", "Pilot: Manual [F]")
		OrbitalThemeScript.apply_button_variant(_btn_modo_piloto, "default")
		_btn_modo_piloto.icon = OrbitalIconsScript.get_icon("manual", 16, OrbitalThemeScript.PALETTE["accent"])


func _actualizar_textos_estaticos() -> void:
	_btn_idioma.text = GameState.tr_es_en("ES → EN", "EN → ES")
	_btn_ajustes.text = GameState.tr_ui("btn_settings")
	_actualizar_boton_modo_piloto()
	_actualizar_boton_sandbox()
	if _titulo_label != null:
		_titulo_label.text = GameState.tr_es_en("ODISEA ORBITAL", "ORBITAL ODYSSEY")
	if _subtitulo_label != null:
		_subtitulo_label.text = GameState.tr_es_en(
			"Simulador 2.5D de Ingeniería Espacial y Pilotaje · NASA Space Apps Challenge",
			"2.5D Space Engineering & Flight Simulator · NASA Space Apps Challenge"
		)
	if _badge_label != null:
		_badge_label.text = GameState.tr_es_en(
			"Campaña Completa Activa: 7 / 7 Misiones",
			"Full Campaign Active: 7 / 7 Missions"
		)
	if _sci_badge != null:
		var depots_n: int = OrbitalDepotManagerScript.listar_estaciones().size()
		_sci_badge.text = "%s · %s: %d" % [
			GameState.tr_ui("sel_total_science", [GameState.ciencia_acumulada]),
			GameState.tr_es_en("Depots", "Depots"),
			depots_n
		]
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
	_action_buttons.clear()
	for child in _destacada_box.get_children():
		_destacada_box.remove_child(child)
		child.queue_free()
	for child in _proximas_grid.get_children():
		_proximas_grid.remove_child(child)
		child.queue_free()

	for i in range(ORDEN_MISIONES.size()):
		var id_mision: String = ORDEN_MISIONES[i]
		if not GameState.MISIONES_CONFIG.has(id_mision):
			continue
		var cfg: Dictionary = GameState.MISIONES_CONFIG[id_mision]
		var habilitada: bool = bool(cfg.get("habilitada", false))
		var tarjeta := _crear_tarjeta(id_mision, cfg, habilitada, i == 0)
		if i == 0:
			_destacada_box.add_child(tarjeta)
		else:
			_proximas_grid.add_child(tarjeta)

	var label_proximas := get_node_or_null("Margen/RootVBox/CardsScroll/CardsVBox/LabelProximas") as CanvasItem
	if label_proximas != null:
		label_proximas.visible = _proximas_grid.get_child_count() > 0
	_proximas_grid.visible = _proximas_grid.get_child_count() > 0

	# Chain focus cleanly between action buttons
	for i in range(_action_buttons.size()):
		var b := _action_buttons[i]
		b.focus_neighbor_top = _btn_modo_piloto.get_path() if i == 0 else _action_buttons[i - 1].get_path()
		b.focus_neighbor_bottom = _action_buttons[(i + 1) % _action_buttons.size()].get_path()


func _crear_tarjeta(id_mision: String, cfg: Dictionary, habilitada: bool, es_destacada: bool = false) -> PanelContainer:
	var accent: Color = MISSION_ACCENTS.get(id_mision, OrbitalThemeScript.PALETTE["accent"])
	var card := PanelContainer.new()
	card.name = "Card_%s" % id_mision
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var base_border := accent.darkened(0.32) if habilitada else OrbitalThemeScript.PALETTE["border_subtle"]
	var hover_border := accent.lightened(0.18)
	var style_norm := OrbitalThemeScript.make_card_style(base_border, Color(0.06, 0.10, 0.17, 0.96), 10)
	var style_hover := OrbitalThemeScript.make_card_style(hover_border, Color(0.08, 0.14, 0.24, 0.98), 10)
	style_hover.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", style_norm)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14 if es_destacada else 10)
	margin.add_theme_constant_override("margin_right", 14 if es_destacada else 10)
	margin.add_theme_constant_override("margin_top", 8 if es_destacada else 6)
	margin.add_theme_constant_override("margin_bottom", 8 if es_destacada else 6)
	card.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12 if es_destacada else 8)
	margin.add_child(row)

	var emblem_sz: int = 40 if es_destacada else 34
	var emblem_panel := PanelContainer.new()
	emblem_panel.custom_minimum_size = Vector2(emblem_sz, emblem_sz)
	emblem_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem_panel.add_theme_stylebox_override("panel", OrbitalThemeScript.make_box(Color(accent.r, accent.g, accent.b, 0.12), accent.darkened(0.25), 1, 8, 6, 6))
	var icon_tex := TextureRect.new()
	icon_tex.texture = OrbitalIconsScript.get_icon(id_mision, 22 if es_destacada else 18, accent)
	icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tex.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	emblem_panel.add_child(icon_tex)
	row.add_child(emblem_panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	row.add_child(vbox)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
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
	titulo.add_theme_font_size_override("font_size", 16 if es_destacada else 14)
	titulo.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["text_primary"] if habilitada else OrbitalThemeScript.PALETTE["text_secondary"])
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(titulo)

	var rank := str(GameState.historial_rangos.get(id_mision, ""))
	var rank_lbl := Label.new()
	OrbitalThemeScript.apply_mono(rank_lbl, 11)
	if rank != "":
		rank_lbl.text = GameState.tr_es_en("RANGO %s" % rank, "RANK %s" % rank)
		rank_lbl.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"])
	else:
		rank_lbl.text = GameState.tr_es_en("DISPONIBLE", "AVAILABLE") if habilitada else GameState.tr_es_en("PRÓXIMAMENTE", "COMING SOON")
		rank_lbl.add_theme_color_override("font_color", accent if habilitada else OrbitalThemeScript.PALETTE["text_muted"])
	top.add_child(rank_lbl)

	var desc := Label.new()
	desc.text = desc_m
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 12 if es_destacada else 11)
	desc.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94) if habilitada else OrbitalThemeScript.PALETTE["text_muted"])
	vbox.add_child(desc)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	vbox.add_child(bottom)

	var limites := Label.new()
	limites.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	OrbitalThemeScript.apply_mono(limites, 12 if es_destacada else 11)
	if GameState.modo_sandbox:
		limites.text = GameState.tr_es_en(
			"SANDBOX · Ilimitado · %.2f m/s²" % float(cfg.get("gravedad", 0.0)),
			"SANDBOX · Unlimited · %.2f m/s²" % float(cfg.get("gravedad", 0.0))
		)
	else:
		limites.text = GameState.tr_es_en(
			"$%d · %.0f kg · %.2f m/s²" % [
				int(cfg.get("presupuesto_max", 0)),
				float(cfg.get("masa_maxima", 0.0)),
				float(cfg.get("gravedad", 0.0))
			],
			"$%d · %.0f kg · %.2f m/s²" % [
				int(cfg.get("presupuesto_max", 0)),
				float(cfg.get("masa_maxima", 0.0)),
				float(cfg.get("gravedad", 0.0))
			]
		)
	limites.add_theme_color_override("font_color", accent.lightened(0.28) if habilitada else OrbitalThemeScript.PALETTE["text_muted"])
	limites.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(limites)

	var btn := Button.new()
	btn.text = GameState.tr_ui("sel_launch_hangar") if habilitada else GameState.tr_es_en("En desarrollo", "In development")
	btn.disabled = not habilitada
	btn.custom_minimum_size = Vector2(156 if es_destacada else 140, 30 if es_destacada else 26)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if habilitada:
		OrbitalThemeScript.apply_button_variant(btn, "primary")
		btn.icon = OrbitalIconsScript.get_icon("rocket", 16, OrbitalThemeScript.PALETTE["accent"])
		btn.pressed.connect(_on_seleccionar_mision.bind(id_mision))
		btn.mouse_entered.connect(func():
			AudioFX.play_ui("hover")
			card.add_theme_stylebox_override("panel", style_hover)
		)
		btn.mouse_exited.connect(func():
			if not btn.has_focus():
				card.add_theme_stylebox_override("panel", style_norm)
		)
		btn.focus_entered.connect(func():
			card.add_theme_stylebox_override("panel", style_hover)
		)
		btn.focus_exited.connect(func():
			card.add_theme_stylebox_override("panel", style_norm)
		)
		_action_buttons.append(btn)
	bottom.add_child(btn)

	return card


func _on_seleccionar_mision(id_mision: String) -> void:
	AudioFX.play_ui("confirm")
	GameState.configurar_mision(id_mision)
	if not ResourceLoader.exists(GameState.SCENE_HANGAR):
		_estado_label.text = GameState.tr_es_en("Error: No se encontró %s" % GameState.SCENE_HANGAR, "Error: %s not found" % GameState.SCENE_HANGAR)
		return
	AudioFX.transition_to_scene(GameState.SCENE_HANGAR)
