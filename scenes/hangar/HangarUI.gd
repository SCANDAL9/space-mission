extends Control

## Declarative, interactive Hangar UI for Odisea Orbital.
## Supports 3D slot picking, drag-and-drop onto slots, hover ghost preview,
## Undo/Redo history, mission blueprints, confirmation dialogs, tabular metrics + Delta-V,
## pre-flight checklist icons, keyboard/gamepad focus, and audio feedback.

const CatalogoPiezasScript := preload("res://scenes/hangar/CatalogoPiezas.gd")
const OrbitalThemeScript := preload("res://assets/ui/OrbitalTheme.gd")
const OrbitalIconsScript := preload("res://assets/ui/OrbitalIcons.gd")

const SLOTS_GRID_ORDEN: Array[Dictionary] = [
	{"pos": Vector2i(-1, 1), "key": "tl"},
	{"pos": Vector2i(0, 1), "key": "top"},
	{"pos": Vector2i(1, 1), "key": "tr"},
	{"pos": Vector2i(-1, 0), "key": "left"},
	{"pos": Vector2i(0, 0), "key": "core"},
	{"pos": Vector2i(1, 0), "key": "right"},
	{"pos": Vector2i(-1, -1), "key": "bl"},
	{"pos": Vector2i(0, -1), "key": "bottom"},
	{"pos": Vector2i(1, -1), "key": "br"}
]

var _catalogo := CatalogoPiezasScript.new()
var _categoria_actual: String = "Todas"
var _slot_seleccionado: Vector2i = Vector2i(0, 0)
var _grid_focus_center: Vector2i = Vector2i(0, 0)
var _pending_rot_deg: int = 0
var _pending_stage: int = 1
var _piezas_filtradas: Array[Dictionary] = []
var _id_pieza_seleccionada: String = ""
var _hangar_3d: Node = null

var _undo_stack: Array = []
var _redo_stack: Array = []
var _dirty: bool = false
var _pending_confirm_action: Callable = Callable()

var _slot_botones: Dictionary = {} # Vector2i (relative -1..1) -> Button
var _categoria_botones: Dictionary = {} # String -> Button

@onready var _lbl_mision_titulo: Label = %LblMisionTitulo
@onready var _lbl_mision_limites: Label = %LblMisionLimites
@onready var _btn_sandbox: Button = %BtnSandbox
@onready var _btn_idioma: Button = %BtnIdioma
@onready var _btn_modo_piloto: Button = %BtnModoPiloto
@onready var _btn_camara: Button = %BtnCamara
@onready var _btn_ajustes: Button = %BtnAjustes
@onready var _btn_volver: Button = %BtnVolver

@onready var _lbl_ranuras_titulo: Label = %LblRanurasTitulo
@onready var _btn_grid_left: Button = %BtnGridLeft
@onready var _btn_grid_up: Button = %BtnGridUp
@onready var _btn_grid_center: Button = %BtnGridCenter
@onready var _btn_grid_down: Button = %BtnGridDown
@onready var _btn_grid_right: Button = %BtnGridRight
@onready var _grid_slots: GridContainer = %GridSlots
@onready var _lbl_slot_activo: Label = %LblSlotActivo
@onready var _btn_rotate: Button = %BtnRotate
@onready var _btn_stage_down: Button = %BtnStageDown
@onready var _btn_stage_up: Button = %BtnStageUp
@onready var _btn_undo: Button = %BtnUndo
@onready var _btn_redo: Button = %BtnRedo
@onready var _btn_limpiar: Button = %BtnLimpiar

@onready var _lbl_catalogo_titulo: Label = %LblCatalogoTitulo
@onready var _cat_grid: GridContainer = %CatGrid
@onready var _lista_piezas: ItemList = %ListaPiezas
@onready var _lbl_detalle_pieza: Label = %LblDetallePieza
@onready var _btn_instalar: Button = %BtnInstalar
@onready var _btn_unlock: Button = %BtnUnlock
@onready var _btn_quitar: Button = %BtnQuitar
@onready var _btn_preset_iss: Button = %BtnPresetISS
@onready var _btn_preset_alt: Button = %BtnPresetAlt
@onready var _btn_save_bp: Button = %BtnSaveBP
@onready var _btn_load_bp: Button = %BtnLoadBP

@onready var _lbl_toast: Label = %LblToast
@onready var _toast_panel: PanelContainer = %ToastPanel
@onready var _lbl_hint: Label = %LblHint

@onready var _lbl_ing_titulo: Label = %LblIngTitulo
@onready var _lbl_costo: Label = %LblCosto
@onready var _bar_costo: ProgressBar = %BarCosto
@onready var _lbl_masa: Label = %LblMasa
@onready var _bar_masa: ProgressBar = %BarMasa
@onready var _lbl_energia_bal: Label = %LblEnergiaBal
@onready var _lbl_bateria: Label = %LblBateria
@onready var _lbl_combustible: Label = %LblCombustible
@onready var _lbl_empuje: Label = %LblEmpuje
@onready var _lbl_deltav: Label = %LblDeltaV
@onready var _lbl_ciencia: Label = %LblCiencia
@onready var _lbl_com: Label = %LblCoM
@onready var _lbl_modulos_iss: Label = %LblModulosISS
@onready var _lbl_flex: Label = %LblFlex
@onready var _lbl_stages_titulo: Label = %LblStagesTitulo
@onready var _stages_vbox: VBoxContainer = %StagesVBox
@onready var _inspector_panel: PanelContainer = %InspectorPanel
@onready var _lbl_inspector_titulo: Label = %LblInspectorTitulo
@onready var _inspector_vbox: VBoxContainer = %InspectorVBox
@onready var _lbl_val_titulo: Label = %LblValTitulo
@onready var _checklist_vbox: VBoxContainer = %ChecklistVBox
@onready var _lbl_validacion: Label = %LblValidacion
@onready var _btn_lanzar: Button = %BtnLanzar

@onready var _dialogo_alerta: AcceptDialog = %DialogoAlerta
@onready var _dialogo_confirmar: ConfirmationDialog = %DialogoConfirmar


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hangar_3d = get_parent().get_parent() if get_parent() != null else null

	_construir_slots_y_categorias()
	_aplicar_estilos()
	_conectar_senales()

	if GameState.piezas_instaladas.is_empty():
		GameState.establecer_piezas([
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)}
		])
	else:
		GameState.recalcular_stats()

	_seleccionar_slot(Vector2i(0, 0))
	_aplicar_filtro_categoria("Todas")
	_actualizar_textos_estaticos()
	_actualizar_todo()
	_mostrar_toast(GameState.tr_ui("hangar_toast_ready"), "info")
	_lista_piezas.set_drag_forwarding(_get_catalog_drag_data, Callable(), Callable())


func _construir_slots_y_categorias() -> void:
	for c in _grid_slots.get_children():
		_grid_slots.remove_child(c)
		c.queue_free()
	_slot_botones.clear()

	for slot_def in SLOTS_GRID_ORDEN:
		var rel_pos: Vector2i = slot_def["pos"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(74, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_font_size_override("font_size", 9)
		btn.clip_text = true
		btn.pressed.connect(func():
			AudioFX.play_ui("click")
			_seleccionar_slot(_grid_focus_center + rel_pos)
		)
		btn.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
				_seleccionar_slot(_grid_focus_center + rel_pos)
				_on_btn_quitar_pressed()
		)
		_grid_slots.add_child(btn)
		_slot_botones[rel_pos] = btn

	for c in _cat_grid.get_children():
		_cat_grid.remove_child(c)
		c.queue_free()
	_categoria_botones.clear()

	for cat in CatalogoPiezasScript.CATEGORIAS_ORDEN:
		var btn_cat := Button.new()
		btn_cat.text = GameState.obtener_nombre_categoria(cat)
		btn_cat.focus_mode = Control.FOCUS_ALL
		btn_cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_cat.add_theme_font_size_override("font_size", 10)
		btn_cat.clip_text = true
		btn_cat.pressed.connect(func():
			AudioFX.play_ui("click")
			_aplicar_filtro_categoria(cat)
		)
		_cat_grid.add_child(btn_cat)
		_categoria_botones[cat] = btn_cat


func _aplicar_estilos() -> void:
	var panel_sb := OrbitalThemeScript.make_card_style(OrbitalThemeScript.PALETTE["border_subtle"], Color(0.055, 0.085, 0.145, 0.90), 8)
	%TopPanel.add_theme_stylebox_override("panel", panel_sb)
	%LeftPanel.add_theme_stylebox_override("panel", panel_sb)
	%RightPanel.add_theme_stylebox_override("panel", panel_sb)
	_toast_panel.add_theme_stylebox_override("panel", OrbitalThemeScript.make_pill_style(Color(0.05, 0.09, 0.16, 0.92), OrbitalThemeScript.PALETTE["accent_soft"]))
	%StagesPanel.add_theme_stylebox_override("panel", panel_sb)
	_inspector_panel.add_theme_stylebox_override("panel", panel_sb)

	OrbitalThemeScript.apply_button_variant(_btn_sandbox, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_idioma, "default")
	OrbitalThemeScript.apply_button_variant(_btn_camara, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_ajustes, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_volver, "ghost")
	for nb in [_btn_grid_left, _btn_grid_up, _btn_grid_center, _btn_grid_down, _btn_grid_right]:
		OrbitalThemeScript.apply_button_variant(nb, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_rotate, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_stage_down, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_stage_up, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_undo, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_redo, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_limpiar, "danger")
	OrbitalThemeScript.apply_button_variant(_btn_instalar, "primary")
	OrbitalThemeScript.apply_button_variant(_btn_unlock, "default")
	OrbitalThemeScript.apply_button_variant(_btn_quitar, "danger")
	OrbitalThemeScript.apply_button_variant(_btn_preset_iss, "default")
	OrbitalThemeScript.apply_button_variant(_btn_preset_alt, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_save_bp, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_load_bp, "ghost")
	OrbitalThemeScript.apply_button_variant(_btn_lanzar, "success")

	_btn_idioma.icon = OrbitalIconsScript.get_icon("lang", 15, OrbitalThemeScript.PALETTE["accent"])
	_btn_ajustes.icon = OrbitalIconsScript.get_icon("settings", 15, OrbitalThemeScript.PALETTE["text_secondary"])
	_btn_undo.icon = OrbitalIconsScript.get_icon("undo", 14, OrbitalThemeScript.PALETTE["text_primary"])
	_btn_redo.icon = OrbitalIconsScript.get_icon("redo", 14, OrbitalThemeScript.PALETTE["text_primary"])
	_btn_limpiar.icon = OrbitalIconsScript.get_icon("trash", 14, OrbitalThemeScript.PALETTE["danger"])
	_btn_save_bp.icon = OrbitalIconsScript.get_icon("blueprint", 14, OrbitalThemeScript.PALETTE["accent"])
	_btn_lanzar.icon = OrbitalIconsScript.get_icon("rocket", 17, OrbitalThemeScript.PALETTE["emerald"])

	for lbl in [_lbl_costo, _lbl_masa, _lbl_energia_bal, _lbl_bateria, _lbl_combustible, _lbl_empuje, _lbl_deltav, _lbl_ciencia, _lbl_com, _lbl_modulos_iss, _lbl_flex]:
		OrbitalThemeScript.apply_mono(lbl, 11)

	_lista_piezas.focus_mode = Control.FOCUS_ALL
	_lista_piezas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _conectar_senales() -> void:
	_btn_sandbox.pressed.connect(_on_btn_sandbox_pressed)
	_btn_idioma.pressed.connect(_on_btn_idioma_pressed)
	_btn_modo_piloto.pressed.connect(_on_btn_modo_piloto_pressed)
	_btn_camara.pressed.connect(_on_btn_camara_pressed)
	_btn_ajustes.pressed.connect(func():
		AudioFX.play_ui("click")
		AudioFX.open_pause_menu(false)
	)
	_btn_volver.pressed.connect(_on_btn_volver_pressed)

	_btn_grid_left.pressed.connect(func(): _mover_ventana_grid(Vector2i(-1, 0)))
	_btn_grid_right.pressed.connect(func(): _mover_ventana_grid(Vector2i(1, 0)))
	_btn_grid_up.pressed.connect(func(): _mover_ventana_grid(Vector2i(0, 1)))
	_btn_grid_down.pressed.connect(func(): _mover_ventana_grid(Vector2i(0, -1)))
	_btn_grid_center.pressed.connect(func():
		_grid_focus_center = Vector2i.ZERO
		_seleccionar_slot(Vector2i.ZERO)
		if _hangar_3d != null and _hangar_3d.has_method("resetear_vista_camara"):
			_hangar_3d.resetear_vista_camara()
	)
	_btn_rotate.pressed.connect(_rotar_pendiente_o_activa)
	_btn_stage_down.pressed.connect(func(): _cambiar_etapa(-1))
	_btn_stage_up.pressed.connect(func(): _cambiar_etapa(1))

	_btn_undo.pressed.connect(_deshacer)
	_btn_redo.pressed.connect(_rehacer)
	_btn_limpiar.pressed.connect(_on_btn_limpiar_pressed)

	_lista_piezas.item_selected.connect(_on_lista_pieza_selected)
	_lista_piezas.item_activated.connect(_on_lista_pieza_activated)
	_btn_instalar.pressed.connect(_on_btn_instalar_pressed)
	_btn_unlock.pressed.connect(_on_btn_unlock_pressed)
	_btn_quitar.pressed.connect(_on_btn_quitar_pressed)
	_btn_preset_iss.pressed.connect(_on_btn_preset_iss_pressed)
	_btn_preset_alt.pressed.connect(_on_btn_preset_alt_pressed)
	_btn_save_bp.pressed.connect(_on_btn_save_bp_pressed)
	_btn_load_bp.pressed.connect(_on_btn_load_bp_pressed)
	_btn_lanzar.pressed.connect(_on_btn_lanzar_pressed)

	_dialogo_confirmar.confirmed.connect(func():
		if _pending_confirm_action.is_valid():
			var act := _pending_confirm_action
			_pending_confirm_action = Callable()
			act.call()
	)

	if not GameState.stats_actualizados.is_connected(_on_stats_actualizados):
		GameState.stats_actualizados.connect(_on_stats_actualizados)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)
	if not GameState.modo_piloto_cambiado.is_connected(_on_modo_piloto_cambiado):
		GameState.modo_piloto_cambiado.connect(_on_modo_piloto_cambiado)
	if not GameState.campana_actualizada.is_connected(_on_campana_actualizada):
		GameState.campana_actualizada.connect(_on_campana_actualizada)

	if _hangar_3d != null:
		if _hangar_3d.has_signal("camara_cambiada") and not _hangar_3d.camara_cambiada.is_connected(_on_camara_cambiada):
			_hangar_3d.camara_cambiada.connect(_on_camara_cambiada)
		if _hangar_3d.has_signal("slot_click_3d") and not _hangar_3d.slot_click_3d.is_connected(_on_slot_click_3d):
			_hangar_3d.slot_click_3d.connect(_on_slot_click_3d)
		if _hangar_3d.has_signal("slot_hover_cambiado") and not _hangar_3d.slot_hover_cambiado.is_connected(_on_slot_hover_cambiado):
			_hangar_3d.slot_hover_cambiado.connect(_on_slot_hover_cambiado)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var ke := event as InputEventKey
		if ke.ctrl_pressed and ke.keycode == KEY_Z:
			_deshacer()
			get_viewport().set_input_as_handled()
			return
		elif ke.ctrl_pressed and ke.keycode == KEY_Y:
			_rehacer()
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_R and not ke.ctrl_pressed and not ke.alt_pressed:
			_rotar_pendiente_o_activa()
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_DELETE or ke.keycode == KEY_BACKSPACE:
			if not (get_viewport().gui_get_focus_owner() is TextEdit):
				_on_btn_quitar_pressed()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("toggle_pilot"):
		GameState.alternar_modo_piloto()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause_game"):
		AudioFX.open_pause_menu(false)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	# Drop support from Catalog ItemList onto 3D Hangar slots
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			var drag: Variant = get_viewport().gui_get_drag_data()
			if drag is Dictionary and drag.get("type", "") == "orbital_part" and _hangar_3d != null and _hangar_3d.has_method("raycast_slot"):
				var hit: Dictionary = _hangar_3d.raycast_slot(mb.position)
				if hit.get("hit", false):
					_id_pieza_seleccionada = str(drag.get("id_pieza", ""))
					_seleccionar_slot(hit["pos"] as Vector2i)
					_instalar_en_slot(_slot_seleccionado, _id_pieza_seleccionada)


func _get_catalog_drag_data(at_pos: Vector2) -> Variant:
	var idx := _lista_piezas.get_item_at_position(at_pos, true)
	if idx < 0 or idx >= _piezas_filtradas.size():
		return null
	_lista_piezas.select(idx)
	_on_lista_pieza_selected(idx)
	var id_p := str(_piezas_filtradas[idx].get("id", ""))
	var preview := Label.new()
	preview.text = "  %s  " % str(_piezas_filtradas[idx].get("nombre", id_p))
	preview.add_theme_stylebox_override("normal", OrbitalThemeScript.make_pill_style(OrbitalThemeScript.PALETTE["bg_hover"], OrbitalThemeScript.PALETTE["accent"]))
	set_drag_preview(preview)
	return {"type": "orbital_part", "id_pieza": id_p}


func _on_slot_click_3d(pos: Vector2i, button_index: int) -> void:
	_seleccionar_slot(pos)
	if button_index == MOUSE_BUTTON_RIGHT:
		_on_btn_quitar_pressed()
	else:
		AudioFX.play_ui("click")


func _on_slot_hover_cambiado(_pos: Vector2i, activo: bool) -> void:
	if _hangar_3d == null:
		return
	if activo and _id_pieza_seleccionada != "" and _hangar_3d.has_method("mostrar_ghost"):
		_hangar_3d.mostrar_ghost(_id_pieza_seleccionada, _pending_rot_deg)
	elif not activo and _hangar_3d.has_method("ocultar_ghost"):
		_hangar_3d.ocultar_ghost()


func _snapshot_piezas() -> Array[Dictionary]:
	var snap: Array[Dictionary] = []
	for p in GameState.piezas_instaladas:
		snap.append(p.duplicate(true))
	return snap


func _registrar_undo_y_aplicar(nuevas: Array[Dictionary], toast_msg: String = "", snap_slot: Vector2i = Vector2i(99, 99)) -> void:
	_undo_stack.append(_snapshot_piezas())
	if _undo_stack.size() > 25:
		_undo_stack.pop_front()
	_redo_stack.clear()
	_dirty = true
	GameState.establecer_piezas(nuevas)
	if snap_slot.x != 99 and _hangar_3d != null and _hangar_3d.has_method("animar_snap_ranura"):
		_hangar_3d.animar_snap_ranura(snap_slot)
	_actualizar_undo_redo_btns()
	if toast_msg != "":
		_mostrar_toast(toast_msg, "ok")


func _deshacer() -> void:
	if _undo_stack.is_empty():
		return
	_redo_stack.append(_snapshot_piezas())
	var prev_arr: Array = _undo_stack.pop_back()
	var prev: Array[Dictionary] = []
	for item in prev_arr:
		prev.append(item)
	AudioFX.play_ui("click")
	GameState.establecer_piezas(prev)
	_actualizar_undo_redo_btns()


func _rehacer() -> void:
	if _redo_stack.is_empty():
		return
	_undo_stack.append(_snapshot_piezas())
	var next_arr: Array = _redo_stack.pop_back()
	var next_st: Array[Dictionary] = []
	for item in next_arr:
		next_st.append(item)
	AudioFX.play_ui("click")
	GameState.establecer_piezas(next_st)
	_actualizar_undo_redo_btns()


func _actualizar_undo_redo_btns() -> void:
	if _btn_undo:
		_btn_undo.disabled = _undo_stack.is_empty()
	if _btn_redo:
		_btn_redo.disabled = _redo_stack.is_empty()


func _mover_ventana_grid(delta: Vector2i) -> void:
	AudioFX.play_ui("click")
	_grid_focus_center = Vector2i(
		clampi(_grid_focus_center.x + delta.x, RocketSolver.GRID_MIN_X + 1, RocketSolver.GRID_MAX_X - 1),
		clampi(_grid_focus_center.y + delta.y, RocketSolver.GRID_MIN_Y + 1, RocketSolver.GRID_MAX_Y - 1)
	)
	_seleccionar_slot(_slot_seleccionado + delta)


func _seleccionar_slot(pos: Vector2i) -> void:
	_slot_seleccionado = Vector2i(
		clampi(pos.x, RocketSolver.GRID_MIN_X, RocketSolver.GRID_MAX_X),
		clampi(pos.y, RocketSolver.GRID_MIN_Y, RocketSolver.GRID_MAX_Y)
	)
	if absi(_slot_seleccionado.x - _grid_focus_center.x) > 1 or absi(_slot_seleccionado.y - _grid_focus_center.y) > 1:
		_grid_focus_center = Vector2i(
			clampi(_slot_seleccionado.x, RocketSolver.GRID_MIN_X + 1, RocketSolver.GRID_MAX_X - 1),
			clampi(_slot_seleccionado.y, RocketSolver.GRID_MIN_Y + 1, RocketSolver.GRID_MAX_Y - 1)
		)
	if _hangar_3d != null and _hangar_3d.has_method("seleccionar_ranura"):
		_hangar_3d.seleccionar_ranura(_slot_seleccionado)
	_actualizar_ranuras_ui()
	_actualizar_inspector_pieza()


func _aplicar_filtro_categoria(categoria: String) -> void:
	_categoria_actual = categoria
	_piezas_filtradas = _catalogo.obtener_piezas_filtradas(categoria)

	for cat in _categoria_botones.keys():
		var btn: Button = _categoria_botones[cat]
		var activa: bool = (cat == categoria)
		OrbitalThemeScript.apply_button_variant(btn, "primary" if activa else "ghost")

	_lista_piezas.clear()
	for pieza in _piezas_filtradas:
		var id_pieza := str(pieza.get("id", ""))
		var desbloqueada: bool = GameState.esta_pieza_desbloqueada(id_pieza)
		var prefijo := "" if desbloqueada else "🔒 "
		var texto := "%s%s — %s" % [prefijo, str(pieza.get("nombre", id_pieza)), _catalogo.formatear_resumen_corto(id_pieza)]
		var icon_id := _catalogo.obtener_icono_pieza(id_pieza)
		var tint: Color = OrbitalThemeScript.PALETTE["accent"] if desbloqueada else OrbitalThemeScript.PALETTE["text_muted"]
		_lista_piezas.add_item(texto, OrbitalIconsScript.get_icon(icon_id, 18, tint))

	if not _piezas_filtradas.is_empty():
		var idx := 0
		for i in range(_piezas_filtradas.size()):
			if str(_piezas_filtradas[i].get("id", "")) == _id_pieza_seleccionada:
				idx = i
				break
		_lista_piezas.select(idx)
		_on_lista_pieza_selected(idx)
	else:
		_id_pieza_seleccionada = ""
		_btn_unlock.visible = false
		_lbl_detalle_pieza.text = GameState.tr_es_en("No hay piezas en esta categoría.", "No parts in this category.")


func _on_lista_pieza_selected(index: int) -> void:
	if index < 0 or index >= _piezas_filtradas.size():
		return
	_id_pieza_seleccionada = str(_piezas_filtradas[index].get("id", ""))
	_lbl_detalle_pieza.text = _catalogo.formatear_detalle(_id_pieza_seleccionada)
	var unlocked: bool = GameState.esta_pieza_desbloqueada(_id_pieza_seleccionada)
	_btn_unlock.visible = not unlocked
	if not unlocked:
		var uc := int(_catalogo.obtener_pieza(_id_pieza_seleccionada).get("unlock_cost", 0))
		_btn_unlock.text = GameState.tr_es_en("Desbloquear (%d Ci)" % uc, "Unlock (%d Sci)" % uc)


func _on_lista_pieza_activated(index: int) -> void:
	_on_lista_pieza_selected(index)
	_on_btn_instalar_pressed()


func _instalar_en_slot(slot_pos: Vector2i, id_pieza: String) -> void:
	var id_res: String = GameState.resolver_id_pieza(id_pieza)
	if id_res == "":
		return
	if not GameState.esta_pieza_desbloqueada(id_res):
		AudioFX.play_ui("error")
		var uc := int(_catalogo.obtener_pieza(id_res).get("unlock_cost", 0))
		_mostrar_toast(GameState.tr_es_en("Pieza bloqueada en I+D (%d Ci)." % uc, "Locked in R&D (%d Sci)." % uc), "warn")
		return
	var nuevas: Array[Dictionary] = []
	var reemplazada := false
	for item in GameState.piezas_instaladas:
		var copia: Dictionary = item.duplicate(true)
		if copia.get("grid_pos", Vector2i.ZERO) == slot_pos:
			copia["id_pieza"] = id_res
			copia["rot_deg"] = _pending_rot_deg
			copia["stage"] = int(copia.get("stage", _pending_stage))
			reemplazada = true
		nuevas.append(copia)
	if not reemplazada:
		nuevas.append({
			"id_pieza": id_res,
			"grid_pos": slot_pos,
			"rot_deg": _pending_rot_deg,
			"stage": _pending_stage,
			"params": {}
		})

	AudioFX.play_ui("snap")
	var slot_txt := "%d,%d" % [slot_pos.x, slot_pos.y]
	var part_name := str(_catalogo.obtener_pieza(id_res).get("nombre", id_res))
	_registrar_undo_y_aplicar(nuevas, GameState.tr_ui("hangar_slot_replaced", [slot_txt, part_name]), slot_pos)


func _on_btn_unlock_pressed() -> void:
	if _id_pieza_seleccionada == "":
		return
	if GameState.desbloquear_pieza(_id_pieza_seleccionada):
		AudioFX.play_ui("confirm")
		_aplicar_filtro_categoria(_categoria_actual)
		_mostrar_toast(GameState.tr_es_en("Pieza desbloqueada en I+D.", "Part unlocked in R&D."), "ok")
	else:
		AudioFX.play_ui("error")
		_mostrar_toast(GameState.tr_es_en("Ciencia insuficiente para desbloquear.", "Insufficient Science to unlock."), "warn")


func _on_btn_sandbox_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_modo_sandbox()
	_aplicar_filtro_categoria(_categoria_actual)
	_actualizar_textos_estaticos()
	_actualizar_todo()


func _on_campana_actualizada() -> void:
	_aplicar_filtro_categoria(_categoria_actual)
	_actualizar_textos_estaticos()
	_actualizar_todo()


func _rotar_pendiente_o_activa() -> void:
	AudioFX.play_ui("click")
	var nuevas: Array[Dictionary] = []
	var rotada := false
	for item in GameState.piezas_instaladas:
		var copia: Dictionary = item.duplicate(true)
		if copia.get("grid_pos", Vector2i.ZERO) == _slot_seleccionado:
			var r_act := (int(copia.get("rot_deg", 0)) + 90) % 360
			copia["rot_deg"] = r_act
			_pending_rot_deg = r_act
			rotada = true
		nuevas.append(copia)
	if rotada:
		_registrar_undo_y_aplicar(nuevas, GameState.tr_es_en("Rotado a %d°" % _pending_rot_deg, "Rotated to %d°" % _pending_rot_deg), _slot_seleccionado)
	else:
		_pending_rot_deg = (_pending_rot_deg + 90) % 360
	_btn_rotate.text = "↻ [R] %d°" % _pending_rot_deg


func _cambiar_etapa(delta: int) -> void:
	AudioFX.play_ui("click")
	var nuevas: Array[Dictionary] = []
	var cambiada := false
	for item in GameState.piezas_instaladas:
		var copia: Dictionary = item.duplicate(true)
		if copia.get("grid_pos", Vector2i.ZERO) == _slot_seleccionado:
			var st := clampi(maxi(1, int(copia.get("stage", 1))) + delta, 1, 9)
			copia["stage"] = st
			_pending_stage = st
			cambiada = true
		nuevas.append(copia)
	if cambiada:
		_registrar_undo_y_aplicar(nuevas, GameState.tr_es_en("Etapa %d asignada" % _pending_stage, "Stage %d assigned" % _pending_stage))
	else:
		_pending_stage = clampi(_pending_stage + delta, 1, 9)
	_actualizar_ranuras_ui()


func _on_btn_instalar_pressed() -> void:
	_instalar_en_slot(_slot_seleccionado, _id_pieza_seleccionada)


func _on_btn_quitar_pressed() -> void:
	var nuevas: Array[Dictionary] = []
	var quitada := false
	for item in GameState.piezas_instaladas:
		if item.get("grid_pos", Vector2i.ZERO) == _slot_seleccionado:
			quitada = true
		else:
			nuevas.append(item.duplicate(true))
	if not quitada:
		return
	AudioFX.play_ui("remove")
	var slot_txt := "%d,%d" % [_slot_seleccionado.x, _slot_seleccionado.y]
	_registrar_undo_y_aplicar(nuevas, GameState.tr_ui("hangar_slot_removed", [slot_txt]))


func _on_btn_limpiar_pressed() -> void:
	_pedir_confirmacion(GameState.tr_ui("hangar_confirm_clear"), func():
		AudioFX.play_ui("remove")
		_registrar_undo_y_aplicar([{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 0, "params": {}}])
	)


func _aplicar_preset_arquetipo(variante: int) -> void:
	var apply_preset := func():
		AudioFX.play_ui("confirm")
		_undo_stack.append(_snapshot_piezas())
		_redo_stack.clear()
		_dirty = true
		GameState.cargar_preset_arquetipo(GameState.mision_actual, variante)
		_actualizar_undo_redo_btns()

	if _dirty and GameState.piezas_instaladas.size() > 1:
		_pedir_confirmacion(GameState.tr_ui("hangar_confirm_preset"), apply_preset)
	else:
		apply_preset.call()


func _on_btn_preset_iss_pressed() -> void:
	_aplicar_preset_arquetipo(0)


func _on_btn_preset_alt_pressed() -> void:
	_aplicar_preset_arquetipo(1)


func _on_btn_save_bp_pressed() -> void:
	if GameState.guardar_blueprint_mision("custom"):
		AudioFX.play_ui("confirm")
		_mostrar_toast(GameState.tr_ui("hangar_blueprint_saved"), "ok")


func _on_btn_load_bp_pressed() -> void:
	_undo_stack.append(_snapshot_piezas())
	if GameState.cargar_blueprint_mision("custom"):
		AudioFX.play_ui("confirm")
		_actualizar_undo_redo_btns()
	else:
		_undo_stack.pop_back()
		AudioFX.play_ui("error")
		_mostrar_toast(GameState.tr_es_en("No hay plano guardado para esta misión.", "No saved blueprint for this mission."), "warn")


func _pedir_confirmacion(mensaje: String, on_yes: Callable) -> void:
	_pending_confirm_action = on_yes
	_dialogo_confirmar.dialog_text = mensaje
	_dialogo_confirmar.ok_button_text = GameState.tr_ui("btn_confirm")
	_dialogo_confirmar.cancel_button_text = GameState.tr_ui("btn_cancel")
	_dialogo_confirmar.popup_centered()


func _mostrar_toast(msg: String, tipo: String = "info") -> void:
	if _lbl_toast == null:
		return
	_lbl_toast.text = msg
	var col: Color = OrbitalThemeScript.PALETTE["accent"]
	if tipo == "ok":
		col = OrbitalThemeScript.PALETTE["emerald"]
	elif tipo == "warn":
		col = OrbitalThemeScript.PALETTE["amber"]
	_lbl_toast.add_theme_color_override("font_color", col)


func _on_btn_idioma_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_idioma()


func _on_btn_modo_piloto_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_modo_piloto()


func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	_actualizar_textos_estaticos()
	_aplicar_filtro_categoria(_categoria_actual)
	_actualizar_todo()


func _on_modo_piloto_cambiado(_nuevo_modo: String) -> void:
	_actualizar_boton_modo_piloto()


func _actualizar_boton_modo_piloto() -> void:
	if _btn_modo_piloto == null:
		return
	var auto := GameState.es_modo_automatico()
	if auto:
		_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Auto [F]", "Pilot: Auto [F]")
		OrbitalThemeScript.apply_button_variant(_btn_modo_piloto, "success")
		_btn_modo_piloto.icon = OrbitalIconsScript.get_icon("autopilot", 15, OrbitalThemeScript.PALETTE["emerald"])
	else:
		_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Manual [F]", "Pilot: Manual [F]")
		OrbitalThemeScript.apply_button_variant(_btn_modo_piloto, "default")
		_btn_modo_piloto.icon = OrbitalIconsScript.get_icon("manual", 15, OrbitalThemeScript.PALETTE["accent"])


func _actualizar_textos_estaticos() -> void:
	_btn_idioma.text = GameState.tr_es_en("ES → EN", "EN → ES")
	_btn_ajustes.text = GameState.tr_ui("btn_settings")
	_actualizar_boton_modo_piloto()
	var es_sandbox: bool = GameState.modo_sandbox
	_btn_sandbox.text = GameState.tr_es_en(
		"Sandbox ON" if es_sandbox else "Campaña (%d Ci)" % GameState.ciencia_acumulada,
		"Sandbox ON" if es_sandbox else "Campaign (%d Sci)" % GameState.ciencia_acumulada
	)
	OrbitalThemeScript.apply_button_variant(_btn_sandbox, "primary" if es_sandbox else "ghost")
	var es_orbital := _hangar_3d != null and bool(_hangar_3d.get("camara_orbital"))
	_on_camara_cambiada(es_orbital)
	_btn_volver.text = GameState.tr_es_en("← Selector", "← Missions")
	_lbl_hint.text = GameState.tr_es_en(
		"Clic 3D / Arrastra  |  [R] Rotar  |  Shift+Arrastre Pan  |  Rueda Zoom  |  [C] Vista",
		"3D Click / Drag  |  [R] Rotate  |  Shift+Drag Pan  |  Wheel Zoom  |  [C] View"
	)
	_lbl_ranuras_titulo.text = GameState.tr_es_en("1. CUADRÍCULA DINÁMICA (3×3)", "1. DYNAMIC ASSEMBLY GRID (3×3)")
	_lbl_catalogo_titulo.text = GameState.tr_es_en("2. CATÁLOGO DE PIEZAS", "2. PARTS CATALOG")
	for cat in _categoria_botones.keys():
		(_categoria_botones[cat] as Button).text = GameState.obtener_nombre_categoria(str(cat))
	_btn_undo.text = GameState.tr_ui("hangar_undo")
	_btn_redo.text = GameState.tr_ui("hangar_redo")
	_btn_limpiar.text = GameState.tr_es_en("Limpiar", "Clear")
	_btn_instalar.text = GameState.tr_es_en("Instalar", "Install")
	_btn_quitar.text = GameState.tr_es_en("Quitar", "Remove")
	_btn_preset_alt.text = GameState.tr_es_en("Arquetipo 2", "Archetype 2")
	_btn_save_bp.text = GameState.tr_ui("hangar_blueprint_save")
	_btn_load_bp.text = GameState.tr_ui("hangar_blueprint_load")
	_lbl_ing_titulo.text = GameState.tr_es_en("3. INGENIERÍA Y TRADE-OFFS", "3. ENGINEERING & TRADE-OFFS")
	_lbl_stages_titulo.text = GameState.tr_es_en("ETAPAS DE PROPULSIÓN", "PROPULSION STAGES")
	_lbl_inspector_titulo.text = GameState.tr_es_en("INSPECTOR DE PIEZA", "PART INSPECTOR")
	_lbl_val_titulo.text = GameState.tr_ui("hangar_checklist_title")
	_btn_lanzar.text = GameState.tr_es_en("LANZAR MISIÓN", "LAUNCH MISSION")
	_dialogo_alerta.title = GameState.tr_es_en("Aviso del Hangar", "Hangar Notice")
	_dialogo_confirmar.title = GameState.tr_ui("btn_confirm")
	_actualizar_undo_redo_btns()


func _on_btn_camara_pressed() -> void:
	AudioFX.play_ui("click")
	if _hangar_3d != null and _hangar_3d.has_method("toggle_camera"):
		_hangar_3d.toggle_camera()


func _on_camara_cambiada(es_orbital: bool) -> void:
	if es_orbital:
		_btn_camara.text = GameState.tr_es_en("[C] Cámara Orbital", "[C] Orbital View")
		OrbitalThemeScript.apply_button_variant(_btn_camara, "primary")
	else:
		_btn_camara.text = GameState.tr_es_en("[C] Vista Ingeniería", "[C] Engineering View")
		OrbitalThemeScript.apply_button_variant(_btn_camara, "ghost")


func _on_btn_volver_pressed() -> void:
	var go_back := func():
		AudioFX.play_ui("click")
		if ResourceLoader.exists(GameState.SCENE_SELECTOR):
			AudioFX.transition_to_scene(GameState.SCENE_SELECTOR)
		else:
			_mostrar_alerta(
				GameState.tr_es_en(
					"La pantalla Selector de Misión (%s) aún no está disponible." % GameState.SCENE_SELECTOR,
					"Mission Selector screen (%s) is not available yet." % GameState.SCENE_SELECTOR
				)
			)
	if _dirty:
		_pedir_confirmacion(GameState.tr_ui("hangar_confirm_back"), go_back)
	else:
		go_back.call()


func _on_btn_lanzar_pressed() -> void:
	var resumen := GameState.calcular_estadisticas_nave()
	if not bool(resumen.get("es_valida", false)):
		AudioFX.play_ui("error")
		var errores: Array = resumen.get("errores", [])
		var msg := GameState.tr_es_en(
			"No se puede lanzar la nave:\n• ",
			"Cannot launch spacecraft:\n• "
		) + "\n• ".join(errores)
		GameState.emitir_alerta(GameState.tr_es_en("Diseño inválido en Hangar.", "Invalid design in Hangar."), "danger")
		_mostrar_alerta(msg)
		return

	var cfg := GameState.obtener_config_mision_actual()
	var escena := str(cfg.get("escena", ""))
	if escena == "" or not ResourceLoader.exists(escena):
		AudioFX.play_ui("error")
		GameState.emitir_alerta(GameState.tr_es_en("Escena de misión no disponible aún.", "Mission scene not available yet."), "warning")
		_mostrar_alerta(
			GameState.tr_es_en(
				"La escena de la misión '%s' aún no está implementada." % GameState.obtener_texto_mision(GameState.mision_actual, "nombre"),
				"The mission scene '%s' is not implemented yet." % GameState.obtener_texto_mision(GameState.mision_actual, "nombre")
			)
		)
		return

	AudioFX.play_ui("confirm")
	GameState.preparar_vuelo()
	AudioFX.transition_to_scene(escena)


func _on_stats_actualizados() -> void:
	_actualizar_todo()


func _actualizar_todo() -> void:
	_actualizar_encabezado_mision()
	_actualizar_ranuras_ui()
	_actualizar_inspector_pieza()
	_actualizar_metricas_y_validacion()


func _actualizar_encabezado_mision() -> void:
	var cfg := GameState.obtener_config_mision_actual()
	var num := int(cfg.get("numero", 1))
	var id_m := GameState.mision_actual
	var nombre := GameState.obtener_texto_mision(id_m, "nombre")
	var subtitulo := GameState.obtener_texto_mision(id_m, "subtitulo")
	var desc := GameState.obtener_texto_mision(id_m, "descripcion")
	_lbl_mision_titulo.text = GameState.tr_es_en(
		"Hangar — Misión %d: %s (%s)" % [num, nombre, subtitulo],
		"Hangar — Mission %d: %s (%s)" % [num, nombre, subtitulo]
	)
	_lbl_mision_limites.text = GameState.tr_es_en(
		"Presupuesto Máx: $%d   |   Masa Máx: %.0f kg   |   %s" % [GameState.presupuesto_max, GameState.masa_maxima, desc],
		"Max Budget: $%d   |   Max Mass: %.0f kg   |   %s" % [GameState.presupuesto_max, GameState.masa_maxima, desc]
	)
	var nombre_arquetipo := GameState.tr_es_en("Preset ISS (Recomendado)", "ISS Preset (Recommended)")
	if id_m == "lanzamiento":
		nombre_arquetipo = GameState.tr_es_en("Cargar Preset Lanzamiento (2 Etapas)", "Load Launch Preset (2 Stages)")
	elif id_m == "luna":
		nombre_arquetipo = GameState.tr_es_en("Cargar Preset Lunar (Recomendado)", "Load Lunar Preset (Recommended)")
	elif id_m == "lado_oscuro":
		nombre_arquetipo = GameState.tr_es_en("Cargar Preset Lado Oscuro (Recomendado)", "Load Far Side Preset (Recommended)")
	elif id_m == "sol":
		nombre_arquetipo = GameState.tr_es_en("Cargar Preset Sonda Solar (Recomendado)", "Load Solar Probe Preset (Recommended)")
	elif id_m == "marte":
		nombre_arquetipo = GameState.tr_es_en("Cargar Preset Marte (Recomendado)", "Load Mars Preset (Recommended)")
	elif id_m == "retorno_tierra":
		nombre_arquetipo = GameState.tr_es_en("Cargar Preset Cápsula Retorno", "Load Return Capsule Preset")
	_btn_preset_iss.text = nombre_arquetipo


func _actualizar_ranuras_ui() -> void:
	var ocupadas: Dictionary = {}
	var items_por_pos: Dictionary = {}
	for item in GameState.piezas_instaladas:
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		ocupadas[gp] = str(item.get("id_pieza", ""))
		items_por_pos[gp] = item

	_btn_grid_center.text = "(%d,%d)" % [_grid_focus_center.x, _grid_focus_center.y]

	var nombre_slot_activo := ""
	var rot_activa := _pending_rot_deg
	var etapa_activa := _pending_stage
	for slot_def in SLOTS_GRID_ORDEN:
		var rel_pos: Vector2i = slot_def["pos"]
		var abs_pos: Vector2i = _grid_focus_center + rel_pos
		var btn: Button = _slot_botones.get(rel_pos)
		if btn == null:
			continue
		var id_pieza := str(ocupadas.get(abs_pos, ""))
		var nombre_pieza := GameState.tr_es_en("Vacío", "Empty")
		var coord_txt := "(%d,%d)" % [abs_pos.x, abs_pos.y]
		var prefix_txt := coord_txt
		if abs_pos == Vector2i.ZERO:
			prefix_txt = GameState.obtener_texto_slot("core", true)
		if id_pieza != "":
			var datos := _catalogo.obtener_pieza(id_pieza)
			nombre_pieza = str(datos.get("nombre", id_pieza))
			var it: Dictionary = items_por_pos[abs_pos]
			var st := int(it.get("stage", 0))
			btn.text = "%s S%d\n[%s]" % [prefix_txt, st, nombre_pieza]
		else:
			btn.text = "%s\n[%s]" % [prefix_txt, nombre_pieza]

		var seleccionada := (abs_pos == _slot_seleccionado)
		if seleccionada:
			if id_pieza != "":
				var it_sel: Dictionary = items_por_pos[abs_pos]
				rot_activa = int(it_sel.get("rot_deg", 0))
				etapa_activa = int(it_sel.get("stage", 0))
				_pending_rot_deg = rot_activa
				_pending_stage = etapa_activa
			nombre_slot_activo = "(%d, %d): %s [E%d | %d°]" % [abs_pos.x, abs_pos.y, nombre_pieza, etapa_activa, rot_activa]
			OrbitalThemeScript.apply_button_variant(btn, "primary")
		elif id_pieza != "":
			OrbitalThemeScript.apply_button_variant(btn, "success")
		else:
			OrbitalThemeScript.apply_button_variant(btn, "ghost")

	if nombre_slot_activo == "":
		var sel_id := str(ocupadas.get(_slot_seleccionado, ""))
		var sel_nom := str(_catalogo.obtener_pieza(sel_id).get("nombre", sel_id)) if sel_id != "" else GameState.tr_es_en("Vacío", "Empty")
		nombre_slot_activo = "(%d, %d): %s" % [_slot_seleccionado.x, _slot_seleccionado.y, sel_nom]

	_btn_rotate.text = "↻ [R] %d°" % rot_activa
	_btn_stage_down.text = "E%d -" % etapa_activa
	_btn_stage_up.text = "E%d +" % etapa_activa
	_lbl_slot_activo.text = GameState.tr_es_en("Ranura activa: ", "Active slot: ") + nombre_slot_activo
	_btn_quitar.disabled = not ocupadas.has(_slot_seleccionado) or _slot_seleccionado == Vector2i.ZERO


func _actualizar_metricas_y_validacion() -> void:
	var resumen := GameState.calcular_estadisticas_nave()
	var costo := int(resumen["costo_total"])
	var masa := float(resumen["masa_total"])
	var balance_e := float(resumen["balance_energetico"])
	var energia_max := float(resumen["energia_max"])
	var comb_max := float(resumen["combustible_max"])
	var empuje := float(resumen["empuje_total"])
	var ciencia := int(resumen["ciencia_potencial"])
	var com: Vector2 = resumen["centro_masa_offset"]
	var desvio_com := com.length()
	var tiene_rcs_fino := bool(resumen["tiene_rcs_fino"])
	var modulos_iss: Array = resumen.get("modulos_iss", [])

	_lbl_costo.text = GameState.tr_es_en("Costo: $%d / $%d" % [costo, GameState.presupuesto_max], "Cost: $%d / $%d" % [costo, GameState.presupuesto_max])
	_lbl_costo.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["danger"] if costo > GameState.presupuesto_max else OrbitalThemeScript.PALETTE["text_primary"])
	_bar_costo.max_value = maxf(1.0, float(GameState.presupuesto_max))
	_bar_costo.value = clampf(float(costo), 0.0, _bar_costo.max_value)
	OrbitalThemeScript.apply_progress_color(_bar_costo, OrbitalThemeScript.PALETTE["danger"] if costo > GameState.presupuesto_max else OrbitalThemeScript.PALETTE["emerald"])

	_lbl_masa.text = GameState.tr_es_en("Masa Total: %.0f kg / %.0f kg" % [masa, GameState.masa_maxima], "Total Mass: %.0f kg / %.0f kg" % [masa, GameState.masa_maxima])
	_lbl_masa.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["danger"] if masa > GameState.masa_maxima else OrbitalThemeScript.PALETTE["text_primary"])
	_bar_masa.max_value = maxf(1.0, GameState.masa_maxima)
	_bar_masa.value = clampf(masa, 0.0, _bar_masa.max_value)
	OrbitalThemeScript.apply_progress_color(_bar_masa, OrbitalThemeScript.PALETTE["danger"] if masa > GameState.masa_maxima else OrbitalThemeScript.PALETTE["accent"])

	var signo_e := "+" if balance_e > 0.0 else ""
	_lbl_energia_bal.text = GameState.tr_es_en("Balance Energético: %s%.1f /s" % [signo_e, balance_e], "Power Balance: %s%.1f /s" % [signo_e, balance_e])
	_lbl_energia_bal.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["amber"] if balance_e < 0.0 else OrbitalThemeScript.PALETTE["emerald"])

	_lbl_bateria.text = GameState.tr_es_en("Batería Total: %.0f u" % energia_max, "Total Battery: %.0f u" % energia_max)
	_lbl_combustible.text = GameState.tr_es_en("Combustible: %.0f u" % comb_max, "Fuel: %.0f u" % comb_max)
	_lbl_combustible.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["danger"] if comb_max <= 0.0 else OrbitalThemeScript.PALETTE["text_primary"])

	var texto_rcs := GameState.tr_es_en("RCS Fino: SÍ", "Fine RCS: YES") if tiene_rcs_fino else GameState.tr_es_en("RCS Fino: NO", "Fine RCS: NO")
	var twr_mision: float = float(resumen.get("twr_mision", 0.0))
	var planet_g := float(resumen.get("planet_gravity", GameState.obtener_config_mision_actual().get("gravedad", 0.0)))
	if planet_g > 0.1:
		var planet_lbl := GameState.tr_es_en("TWR Misión", "Mission TWR")
		if GameState.mision_actual == "luna" or GameState.mision_actual == "lado_oscuro":
			planet_lbl = GameState.tr_es_en("TWR Lunar", "Lunar TWR")
		elif GameState.mision_actual == "marte":
			planet_lbl = GameState.tr_es_en("TWR Marciano", "Mars TWR")
		elif GameState.mision_actual == "sol":
			planet_lbl = GameState.tr_es_en("TWR Solar", "Solar TWR")
		elif GameState.mision_actual == "lanzamiento" or GameState.mision_actual == "retorno_tierra":
			planet_lbl = GameState.tr_es_en("TWR Tierra", "Earth TWR")
		_lbl_empuje.text = GameState.tr_es_en("Empuje: %.0f N  (%s: %.2f)" % [empuje, planet_lbl, twr_mision], "Thrust: %.0f N  (%s: %.2f)" % [empuje, planet_lbl, twr_mision])
		var req_twr := 1.15 if (GameState.mision_actual == "lanzamiento") else 1.05
		_lbl_empuje.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["danger"] if twr_mision < req_twr else OrbitalThemeScript.PALETTE["emerald"])
	else:
		_lbl_empuje.text = GameState.tr_es_en("Empuje: %.0f N  (%s)" % [empuje, texto_rcs], "Thrust: %.0f N  (%s)" % [empuje, texto_rcs])
		_lbl_empuje.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["text_primary"])

	var burn_t := float(resumen.get("burn_time_total", resumen.get("hangar_burn_time", 0.0)))
	_lbl_deltav.text = GameState.tr_ui("hangar_deltav", [GameState.obtener_deltav_estimado()]) + " | Burn %.0fs" % burn_t
	_lbl_deltav.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["accent"])
	_lbl_ciencia.text = GameState.tr_es_en("Ciencia Potencial: +%d" % ciencia, "Potential Science: +%d" % ciencia)

	var estado_com := GameState.tr_es_en("Estable", "Stable")
	var color_com := OrbitalThemeScript.PALETTE["emerald"]
	if desvio_com >= 0.45:
		estado_com = GameState.tr_es_en("Crítico (alto torque)", "Critical (high torque)")
		color_com = OrbitalThemeScript.PALETTE["danger"]
	elif desvio_com >= 0.2:
		estado_com = GameState.tr_es_en("Asimétrico (provocará giro)", "Asymmetric (causes spin)")
		color_com = OrbitalThemeScript.PALETTE["amber"]
	_lbl_com.text = GameState.tr_es_en(
		"Centro de Masa: (%.2f, %.2f) | Desvío: %.2f [%s]" % [com.x, com.y, desvio_com, estado_com],
		"Center of Mass: (%.2f, %.2f) | Offset: %.2f [%s]" % [com.x, com.y, desvio_com, estado_com]
	)
	_lbl_com.add_theme_color_override("font_color", color_com)

	var flex_risk: Array = resumen.get("flex_risk_indices", [])
	if flex_risk.is_empty():
		_lbl_flex.text = GameState.tr_es_en("Rigidez estructural: ÓPTIMA", "Structural rigidity: OPTIMAL")
		_lbl_flex.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"])
	else:
		_lbl_flex.text = GameState.tr_es_en("⚠ Riesgo de flexión en %d voladizos (>2)" % flex_risk.size(), "⚠ Cantilever flex risk (%d long arms)" % flex_risk.size())
		_lbl_flex.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["amber"])

	_actualizar_stages_ui(resumen)
	_actualizar_estado_mision_especial(resumen, modulos_iss)
	_actualizar_checklist_validacion(resumen, desvio_com, balance_e, tiene_rcs_fino, modulos_iss, twr_mision, energia_max)


func _actualizar_stages_ui(resumen: Dictionary) -> void:
	for c in _stages_vbox.get_children():
		_stages_vbox.remove_child(c)
		c.queue_free()
	var stages: Array = resumen.get("stages", [])
	if stages.is_empty():
		var lbl_empty := Label.new()
		lbl_empty.add_theme_font_size_override("font_size", 10)
		lbl_empty.text = GameState.tr_es_en("Sin etapas propulsadas.", "No powered stages.")
		_stages_vbox.add_child(lbl_empty)
		return
	for st_info in stages:
		if not (st_info is Dictionary):
			continue
		var s: Dictionary = st_info
		var lbl := Label.new()
		OrbitalThemeScript.apply_mono(lbl, 10)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "S%d: Δv %.0f m/s | TWR %.2f | %.0fs (%d pz)" % [
			int(s.get("stage", 0)),
			float(s.get("deltav", s.get("delta_v", 0.0))),
			float(s.get("twr", 0.0)),
			float(s.get("burn_time_s", s.get("burn_time", 0.0))),
			int(s.get("part_count", 0))
		]
		var twr_s := float(s.get("twr", 0.0))
		if float(s.get("thrust", 0.0)) > 0.0 and twr_s > 0.0 and twr_s < 1.0:
			lbl.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["amber"])
		else:
			lbl.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["text_primary"])
		_stages_vbox.add_child(lbl)


func _actualizar_inspector_pieza() -> void:
	for c in _inspector_vbox.get_children():
		_inspector_vbox.remove_child(c)
		c.queue_free()

	var idx_sel := -1
	for i in range(GameState.piezas_instaladas.size()):
		if GameState.piezas_instaladas[i].get("grid_pos", Vector2i.ZERO) == _slot_seleccionado:
			idx_sel = i
			break

	if idx_sel < 0:
		_inspector_panel.visible = false
		return

	var item: Dictionary = GameState.piezas_instaladas[idx_sel]
	var id_pieza := str(item.get("id_pieza", ""))
	var datos := _catalogo.obtener_pieza(id_pieza)
	var tipo := str(datos.get("tipo", ""))
	var params: Dictionary = item.get("params", {}).duplicate(true)

	var controls_added := false
	if float(datos.get("empuje", 0.0)) > 0.0:
		controls_added = true
		_add_inspector_slider("thrust_limit", GameState.tr_es_en("Límite Empuje", "Thrust Limit"), 0.2, 1.0, 0.05, float(params.get("thrust_limit", 1.0)), "%.0f%%", 100.0)
		_add_inspector_slider("gimbal_deg", GameState.tr_es_en("Gimbal (°)", "Gimbal (°)"), 0.0, 15.0, 1.0, float(params.get("gimbal_deg", 6.0)), "%.0f°", 1.0)
	if float(datos.get("capacidad_comb", 0.0)) > 0.0:
		controls_added = true
		_add_inspector_slider("fuel_fill", GameState.tr_es_en("Carga Comb.", "Fuel Fill"), 0.2, 1.0, 0.05, float(params.get("fuel_fill", 1.0)), "%.0f%%", 100.0)
		var cb_cf := CheckBox.new()
		cb_cf.text = GameState.tr_es_en("Crossfeed activado", "Crossfeed enabled")
		cb_cf.button_pressed = bool(params.get("crossfeed", datos.get("crossfeed", false)))
		cb_cf.add_theme_font_size_override("font_size", 11)
		cb_cf.toggled.connect(func(pressed: bool): _set_selected_param("crossfeed", pressed))
		_inspector_vbox.add_child(cb_cf)
	if tipo == "pata" or id_pieza.begins_with("pata_"):
		controls_added = true
		_add_inspector_slider("leg_angle_deg", GameState.tr_es_en("Ángulo Pata (°)", "Leg Angle (°)"), 0.0, 35.0, 5.0, float(params.get("leg_angle_deg", 15.0)), "%.0f°", 1.0)
	if tipo == "paracaidas" or id_pieza.begins_with("paracaidas_"):
		controls_added = true
		_add_inspector_slider("deploy_alt_m", GameState.tr_es_en("Altitud Despliegue", "Deploy Altitude"), 1500.0, 14000.0, 500.0, float(params.get("deploy_alt_m", float(datos.get("deploy_alt_m", 4500.0)))), "%.0f m", 1.0)

	_inspector_panel.visible = controls_added


func _add_inspector_slider(key: String, title: String, min_v: float, max_v: float, step_v: float, curr_v: float, fmt: String, scale_disp: float) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	var lbl := Label.new()
	OrbitalThemeScript.apply_mono(lbl, 10)
	lbl.text = "%s: %s" % [title, fmt % (curr_v * scale_disp)]
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = clampf(curr_v, min_v, max_v)
	sl.value_changed.connect(func(val: float):
		lbl.text = "%s: %s" % [title, fmt % (val * scale_disp)]
		_set_selected_param(key, val)
	)
	row.add_child(lbl)
	row.add_child(sl)
	_inspector_vbox.add_child(row)


func _set_selected_param(key: String, val: Variant) -> void:
	var nuevas: Array[Dictionary] = []
	for item in GameState.piezas_instaladas:
		var copia: Dictionary = item.duplicate(true)
		if copia.get("grid_pos", Vector2i.ZERO) == _slot_seleccionado:
			var p: Dictionary = copia.get("params", {}).duplicate(true)
			p[key] = val
			copia["params"] = p
		nuevas.append(copia)
	_dirty = true
	GameState.establecer_piezas(nuevas)


func _actualizar_estado_mision_especial(resumen: Dictionary, modulos_iss: Array) -> void:
	var tiene_patas := bool(resumen.get("tiene_patas", false))
	var patas_count := int(resumen.get("patas_count", 0))
	var tiene_repetidor := bool(resumen.get("tiene_repetidor", false))
	var tiene_escudo_frontal := bool(resumen.get("tiene_escudo_frontal", false))
	var tiene_paracaidas := bool(resumen.get("tiene_paracaidas", false))
	var tiene_computadora := bool(resumen.get("tiene_computadora", false))
	var latencia_seg := float(resumen.get("latencia_entrada_seg", 1.5))
	var tiene_radiador := bool(resumen.get("tiene_radiador", false))
	var enfriamiento := float(resumen.get("enfriamiento_total", 0.0))

	if GameState.mision_actual == "iss":
		_lbl_modulos_iss.visible = true
		var texto_modulos := GameState.tr_es_en("Módulos ISS: ", "ISS Modules: ")
		if modulos_iss.is_empty():
			texto_modulos += GameState.tr_es_en("Ninguno (instala Energía, Habitación o Lab)", "None (install Power, Hab, or Lab)")
			_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["amber"])
		else:
			texto_modulos += ", ".join(modulos_iss)
			_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["accent"])
		_lbl_modulos_iss.text = texto_modulos
	elif GameState.mision_actual == "luna":
		_lbl_modulos_iss.visible = true
		_lbl_modulos_iss.text = GameState.tr_es_en(
			"Patas: %d (soporta 5.0 m/s)" % patas_count if tiene_patas else "Patas: Ninguna (límite 2.5 m/s)",
			"Legs: %d (rated 5.0 m/s)" % patas_count if tiene_patas else "Legs: None (limit 2.5 m/s)"
		)
		_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"] if tiene_patas else OrbitalThemeScript.PALETTE["amber"])
	elif GameState.mision_actual == "lado_oscuro":
		_lbl_modulos_iss.visible = true
		var rep_txt := GameState.tr_es_en("Repetidor: SÍ", "Relay: YES") if tiene_repetidor else GameState.tr_es_en("Repetidor: NO", "Relay: NO")
		var pat_txt := GameState.tr_es_en("%d Patas" % patas_count, "%d Legs" % patas_count) if tiene_patas else GameState.tr_es_en("Sin Patas", "No Legs")
		_lbl_modulos_iss.text = "%s  |  %s" % [rep_txt, pat_txt]
		_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"] if tiene_repetidor else OrbitalThemeScript.PALETTE["amber"])
	elif GameState.mision_actual == "sol":
		_lbl_modulos_iss.visible = true
		var esc_txt := GameState.tr_es_en("Escudo Frontal: SÍ", "Front Shield: YES") if tiene_escudo_frontal else GameState.tr_es_en("Escudo Frontal: FALTA", "Front Shield: MISSING")
		var rad_lbl := GameState.tr_es_en("Radiadores", "Radiators")
		_lbl_modulos_iss.text = "%s\n%s: -%.0f°C/s" % [esc_txt, rad_lbl, enfriamiento]
		_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"] if (tiene_escudo_frontal and tiene_radiador) else OrbitalThemeScript.PALETTE["amber"])
	elif GameState.mision_actual == "marte":
		_lbl_modulos_iss.visible = true
		var para_txt := GameState.tr_es_en("Paracaídas: SÍ", "Parachute: YES") if tiene_paracaidas else GameState.tr_es_en("Paracaídas: NO", "Parachute: NO")
		var comp_txt := "Lag %.1fs" % latencia_seg + (GameState.tr_es_en(" (Aviónica)", " (Avionics)") if tiene_computadora else " (Base)")
		_lbl_modulos_iss.text = "%s  |  %s" % [para_txt, comp_txt]
		_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"] if (tiene_paracaidas and tiene_computadora) else OrbitalThemeScript.PALETTE["amber"])
	elif GameState.mision_actual == "lanzamiento":
		_lbl_modulos_iss.visible = true
		var st_count := (resumen.get("stages", []) as Array).size()
		_lbl_modulos_iss.text = GameState.tr_es_en("Etapas: %d  |  Aero Max-Q: %s" % [st_count, "OK" if st_count >= 2 else "1 etapa"], "Stages: %d  |  Max-Q Aero: %s" % [st_count, "OK" if st_count >= 2 else "1 stage"])
		_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"] if st_count >= 2 else OrbitalThemeScript.PALETTE["amber"])
	elif GameState.mision_actual == "retorno_tierra":
		_lbl_modulos_iss.visible = true
		var estanco := bool(resumen.get("tiene_estanco", false))
		var para_r := GameState.tr_es_en("Paracaídas: SÍ", "Chutes: YES") if tiene_paracaidas else GameState.tr_es_en("Paracaídas: NO", "Chutes: NO")
		var esc_r := GameState.tr_es_en("Escudo: SÍ", "Shield: YES") if tiene_escudo_frontal else GameState.tr_es_en("Escudo: NO", "Shield: NO")
		var est_r := GameState.tr_es_en("Estanco: SÍ", "Watertight: YES") if estanco else GameState.tr_es_en("Estanco: NO", "Watertight: NO")
		_lbl_modulos_iss.text = "%s | %s | %s" % [esc_r, para_r, est_r]
		_lbl_modulos_iss.add_theme_color_override("font_color", OrbitalThemeScript.PALETTE["emerald"] if (tiene_paracaidas and tiene_escudo_frontal) else OrbitalThemeScript.PALETTE["amber"])
	else:
		_lbl_modulos_iss.visible = false


func _actualizar_checklist_validacion(resumen: Dictionary, desvio_com: float, balance_e: float, tiene_rcs_fino: bool, modulos_iss: Array, twr_mision: float, energia_max: float) -> void:
	for c in _checklist_vbox.get_children():
		_checklist_vbox.remove_child(c)
		c.queue_free()

	var items: Array[Dictionary] = []
	var errores: Array = resumen.get("errores", [])
	if not errores.is_empty():
		for err in errores:
			items.append({"sev": "danger", "text": str(err)})
	else:
		items.append({"sev": "ok", "text": GameState.tr_es_en("Nave válida para lanzamiento.", "Spacecraft valid for launch.")})
		if desvio_com >= 0.2:
			items.append({"sev": "warn", "text": GameState.tr_es_en("Nave asimétrica: empuje inducirá giro.", "Asymmetric craft: thrust causes spin.")})
		if balance_e < 0.0:
			items.append({"sev": "warn", "text": GameState.tr_es_en("Balance energético negativo.", "Negative power balance.")})
		if GameState.mision_actual == "iss" and not tiene_rcs_fino:
			items.append({"sev": "warn", "text": GameState.tr_es_en("Recomendado: RCS Fino (< 0.5 m/s).", "Recommended: Fine RCS (< 0.5 m/s).")})
		if GameState.mision_actual == "iss" and modulos_iss.is_empty():
			items.append({"sev": "warn", "text": GameState.tr_es_en("Sin módulo ISS equipado.", "No ISS module equipped.")})
		if (GameState.mision_actual == "luna" or GameState.mision_actual == "lado_oscuro") and twr_mision < 1.05:
			items.append({"sev": "warn", "text": GameState.tr_es_en("TWR insuficiente (%.2f)." % twr_mision, "Insufficient TWR (%.2f)." % twr_mision)})
		if GameState.mision_actual == "lado_oscuro" and not bool(resumen.get("tiene_repetidor", false)):
			items.append({"sev": "warn", "text": GameState.tr_es_en("Sin Repetidor: apagón detrás de la Luna.", "No Relay: blackout behind Moon.")})
		if GameState.mision_actual == "lado_oscuro" and energia_max < 150.0:
			items.append({"sev": "warn", "text": GameState.tr_es_en("Batería justa para zona ciega.", "Tight battery for blind zone.")})
		if GameState.mision_actual == "sol" and not bool(resumen.get("tiene_radiador", false)):
			items.append({"sev": "warn", "text": GameState.tr_es_en("Sin Radiador Térmico.", "No Thermal Radiator.")})
		if GameState.mision_actual == "marte" and not bool(resumen.get("tiene_paracaidas", false)):
			items.append({"sev": "warn", "text": GameState.tr_es_en("Sin Paracaídas Supersónico.", "No Supersonic Parachute.")})
		if GameState.mision_actual == "marte" and not bool(resumen.get("tiene_computadora", false)):
			items.append({"sev": "warn", "text": GameState.tr_es_en("Sin Computadora de Vuelo (1.5s lag).", "No Flight Computer (1.5s lag).")})
		if GameState.mision_actual == "lanzamiento" and twr_mision < 1.15:
			items.append({"sev": "warn", "text": GameState.tr_es_en("TWR Tierra insuficiente para despegue (%.2f)." % twr_mision, "Insufficient Earth TWR for liftoff (%.2f)." % twr_mision)})
		if GameState.mision_actual == "retorno_tierra" and not bool(resumen.get("tiene_escudo_frontal", false)):
			items.append({"sev": "warn", "text": GameState.tr_es_en("Sin Escudo Térmico para reentrada.", "No Heat Shield for reentry.")})
		if GameState.mision_actual == "retorno_tierra" and not bool(resumen.get("tiene_paracaidas", false)):
			items.append({"sev": "warn", "text": GameState.tr_es_en("Sin Paracaídas para descenso.", "No Parachute for descent.")})

	var raw_lines: Array[String] = []
	for entry in items:
		var sev := str(entry["sev"])
		var txt := str(entry["text"])
		raw_lines.append(txt)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var icon := TextureRect.new()
		var col: Color = OrbitalThemeScript.PALETTE["emerald"] if sev == "ok" else (OrbitalThemeScript.PALETTE["danger"] if sev == "danger" else OrbitalThemeScript.PALETTE["amber"])
		icon.texture = OrbitalIconsScript.get_icon(sev, 14, col)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var lbl := Label.new()
		lbl.text = txt
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", col)
		row.add_child(lbl)
		_checklist_vbox.add_child(row)

	_lbl_validacion.text = "\n".join(raw_lines)
	OrbitalThemeScript.apply_button_variant(_btn_lanzar, "success" if bool(resumen["es_valida"]) else "danger")


func _mostrar_alerta(mensaje: String) -> void:
	_dialogo_alerta.dialog_text = mensaje
	_dialogo_alerta.popup_centered()
