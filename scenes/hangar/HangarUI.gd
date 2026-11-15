extends Control

## Interfaz de usuario del Hangar 3D.
## Gestiona selector de ranuras, catálogo filtrado, trade-offs en tiempo real,
## validación de diseño y transición a la misión o al selector de misiones.

const CatalogoPiezasScript = preload("res://scenes/hangar/CatalogoPiezas.gd")

const SLOTS_GRID_ORDEN: Array[Dictionary] = [
	{"pos": Vector2i(-1, 1), "nombre": "Sup. Izq.", "corto": "S.I."},
	{"pos": Vector2i(0, 1), "nombre": "Arriba", "corto": "Arriba"},
	{"pos": Vector2i(1, 1), "nombre": "Sup. Der.", "corto": "S.D."},
	{"pos": Vector2i(-1, 0), "nombre": "Izquierda", "corto": "Izq."},
	{"pos": Vector2i(0, 0), "nombre": "Núcleo", "corto": "Núcleo"},
	{"pos": Vector2i(1, 0), "nombre": "Derecha", "corto": "Der."},
	{"pos": Vector2i(-1, -1), "nombre": "Inf. Izq.", "corto": "I.I."},
	{"pos": Vector2i(0, -1), "nombre": "Abajo", "corto": "Abajo"},
	{"pos": Vector2i(1, -1), "nombre": "Inf. Der.", "corto": "I.D."}
]

var _catalogo := CatalogoPiezasScript.new()
var _categoria_actual: String = "Todas"
var _slot_seleccionado: Vector2i = Vector2i(0, 0)
var _piezas_filtradas: Array[Dictionary] = []
var _id_pieza_seleccionada: String = ""

var _hangar_3d: Node = null

var _lbl_mision_titulo: Label
var _lbl_mision_limites: Label
var _btn_camara: Button
var _btn_volver: Button

var _slot_botones: Dictionary = {} # Vector2i -> Button
var _lbl_slot_activo: Label
var _categoria_botones: Dictionary = {} # String -> Button
var _lista_piezas: ItemList
var _lbl_detalle_pieza: Label
var _btn_instalar: Button
var _btn_quitar: Button
var _btn_preset_iss: Button

var _lbl_costo: Label
var _bar_costo: ProgressBar
var _lbl_masa: Label
var _bar_masa: ProgressBar
var _lbl_energia_bal: Label
var _lbl_combustible: Label
var _lbl_bateria: Label
var _lbl_empuje: Label
var _lbl_ciencia: Label
var _lbl_com: Label
var _lbl_modulos_iss: Label
var _lbl_validacion: Label
var _btn_lanzar: Button
var _dialogo_alerta: AcceptDialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hangar_3d = get_parent().get_parent() if get_parent() != null else null

	_construir_interfaz()

	if not GameState.stats_actualizados.is_connected(_on_stats_actualizados):
		GameState.stats_actualizados.connect(_on_stats_actualizados)

	if _hangar_3d != null and _hangar_3d.has_signal("camara_cambiada"):
		if not _hangar_3d.camara_cambiada.is_connected(_on_camara_cambiada):
			_hangar_3d.camara_cambiada.connect(_on_camara_cambiada)

	if GameState.piezas_instaladas.is_empty():
		GameState.establecer_piezas([
			{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)}
		])
	else:
		GameState.recalcular_stats()

	_seleccionar_slot(Vector2i(0, 0))
	_aplicar_filtro_categoria("Todas")
	_actualizar_todo()


func _construir_interfaz() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 8)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_vbox)

	# Barra superior
	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 12)
	top_margin.add_theme_constant_override("margin_right", 12)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(top_margin)

	var top_panel := _crear_panel_oscuro()
	top_margin.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_hbox)

	var mision_vbox := VBoxContainer.new()
	mision_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mision_vbox.clip_contents = true
	top_hbox.add_child(mision_vbox)

	_lbl_mision_titulo = Label.new()
	_lbl_mision_titulo.add_theme_font_size_override("font_size", 17)
	_lbl_mision_titulo.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	_lbl_mision_titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mision_vbox.add_child(_lbl_mision_titulo)

	_lbl_mision_limites = Label.new()
	_lbl_mision_limites.add_theme_font_size_override("font_size", 12)
	_lbl_mision_limites.add_theme_color_override("font_color", Color(0.65, 0.78, 0.92))
	_lbl_mision_limites.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mision_vbox.add_child(_lbl_mision_limites)

	_btn_camara = Button.new()
	_btn_camara.text = "[C] Vista Ingeniería"
	_btn_camara.custom_minimum_size = Vector2(148, 34)
	_btn_camara.focus_mode = Control.FOCUS_NONE
	_btn_camara.pressed.connect(_on_btn_camara_pressed)
	top_hbox.add_child(_btn_camara)

	_btn_volver = Button.new()
	_btn_volver.text = "← Selector"
	_btn_volver.custom_minimum_size = Vector2(105, 34)
	_btn_volver.focus_mode = Control.FOCUS_NONE
	_btn_volver.pressed.connect(_on_btn_volver_pressed)
	top_hbox.add_child(_btn_volver)

	# Cuerpo central: panel izquierdo, viewport 3D transparente, panel derecho
	var body_margin := MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 12)
	body_margin.add_theme_constant_override("margin_right", 12)
	body_margin.add_theme_constant_override("margin_bottom", 10)
	body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(body_margin)

	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 12)
	body_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_margin.add_child(body_hbox)

	# Panel Izquierdo: Ranuras + Catálogo
	var left_panel := _crear_panel_oscuro()
	left_panel.custom_minimum_size = Vector2(288, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(left_panel)
	_construir_panel_izquierdo(left_panel)

	# Centro libre para arrastrar cámara 3D + guía inferior
	var center_box := VBoxContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_hbox.add_child(center_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(spacer)

	var hint_panel := _crear_panel_oscuro(Color(0.06, 0.08, 0.13, 0.78))
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(hint_panel)

	var lbl_hint := Label.new()
	lbl_hint.text = "[C] Cámara Orbital  |  Arrastra mouse / Rueda zoom"
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.add_theme_font_size_override("font_size", 11)
	lbl_hint.add_theme_color_override("font_color", Color(0.75, 0.85, 0.98))
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_child(lbl_hint)

	# Panel Derecho: Trade-offs y Validación
	var right_panel := _crear_panel_oscuro()
	right_panel.custom_minimum_size = Vector2(268, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(right_panel)
	_construir_panel_derecho(right_panel)

	# Diálogo de alerta seguro
	_dialogo_alerta = AcceptDialog.new()
	_dialogo_alerta.title = "Aviso del Hangar"
	add_child(_dialogo_alerta)


func _construir_panel_izquierdo(contenedor: PanelContainer) -> void:
	var vbox := VBoxContainer.new()
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 7)
	contenedor.add_child(vbox)

	var lbl_ranuras := Label.new()
	lbl_ranuras.text = "1. CUADRÍCULA DE ENSAMBLAJE (3x3)"
	lbl_ranuras.add_theme_font_size_override("font_size", 14)
	lbl_ranuras.add_theme_color_override("font_color", Color(0.45, 0.86, 1.0))
	vbox.add_child(lbl_ranuras)

	var grid_slots := GridContainer.new()
	grid_slots.columns = 3
	grid_slots.add_theme_constant_override("h_separation", 5)
	grid_slots.add_theme_constant_override("v_separation", 5)
	vbox.add_child(grid_slots)

	for slot_def in SLOTS_GRID_ORDEN:
		var pos: Vector2i = slot_def["pos"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(78, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 10)
		btn.clip_text = true
		btn.pressed.connect(_seleccionar_slot.bind(pos))
		grid_slots.add_child(btn)
		_slot_botones[pos] = btn

	_lbl_slot_activo = Label.new()
	_lbl_slot_activo.add_theme_font_size_override("font_size", 12)
	_lbl_slot_activo.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	vbox.add_child(_lbl_slot_activo)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var lbl_catalogo := Label.new()
	lbl_catalogo.text = "2. CATÁLOGO DE PIEZAS"
	lbl_catalogo.add_theme_font_size_override("font_size", 14)
	lbl_catalogo.add_theme_color_override("font_color", Color(0.45, 0.86, 1.0))
	vbox.add_child(lbl_catalogo)

	var cat_grid := GridContainer.new()
	cat_grid.columns = 3
	cat_grid.add_theme_constant_override("h_separation", 4)
	cat_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(cat_grid)

	for cat in CatalogoPiezasScript.CATEGORIAS_ORDEN:
		var btn_cat := Button.new()
		btn_cat.text = cat
		btn_cat.focus_mode = Control.FOCUS_NONE
		btn_cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_cat.add_theme_font_size_override("font_size", 11)
		btn_cat.pressed.connect(_aplicar_filtro_categoria.bind(cat))
		cat_grid.add_child(btn_cat)
		_categoria_botones[cat] = btn_cat

	_lista_piezas = ItemList.new()
	_lista_piezas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista_piezas.custom_minimum_size = Vector2(0, 150)
	_lista_piezas.focus_mode = Control.FOCUS_NONE
	_lista_piezas.item_selected.connect(_on_lista_pieza_selected)
	_lista_piezas.item_activated.connect(_on_lista_pieza_activated)
	vbox.add_child(_lista_piezas)

	var detalle_panel := _crear_panel_oscuro(Color(0.05, 0.07, 0.11, 0.92))
	vbox.add_child(detalle_panel)

	_lbl_detalle_pieza = Label.new()
	_lbl_detalle_pieza.custom_minimum_size = Vector2(0, 74)
	_lbl_detalle_pieza.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_detalle_pieza.add_theme_font_size_override("font_size", 11)
	_lbl_detalle_pieza.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	detalle_panel.add_child(_lbl_detalle_pieza)

	var acciones_hbox := HBoxContainer.new()
	acciones_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(acciones_hbox)

	_btn_instalar = Button.new()
	_btn_instalar.text = "Instalar en Ranura"
	_btn_instalar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_instalar.focus_mode = Control.FOCUS_NONE
	_btn_instalar.pressed.connect(_on_btn_instalar_pressed)
	acciones_hbox.add_child(_btn_instalar)

	_btn_quitar = Button.new()
	_btn_quitar.text = "Quitar Pieza"
	_btn_quitar.focus_mode = Control.FOCUS_NONE
	_btn_quitar.pressed.connect(_on_btn_quitar_pressed)
	acciones_hbox.add_child(_btn_quitar)

	_btn_preset_iss = Button.new()
	_btn_preset_iss.text = "Cargar Preset ISS (Diseño Recomendado)"
	_btn_preset_iss.focus_mode = Control.FOCUS_NONE
	_btn_preset_iss.pressed.connect(_on_btn_preset_iss_pressed)
	vbox.add_child(_btn_preset_iss)


func _construir_panel_derecho(contenedor: PanelContainer) -> void:
	var vbox := VBoxContainer.new()
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 7)
	contenedor.add_child(vbox)

	var lbl_titulo := Label.new()
	lbl_titulo.text = "3. INGENIERÍA Y TRADE-OFFS"
	lbl_titulo.add_theme_font_size_override("font_size", 14)
	lbl_titulo.add_theme_color_override("font_color", Color(0.45, 0.86, 1.0))
	vbox.add_child(lbl_titulo)

	_lbl_costo = _crear_label_metrica(vbox)
	_bar_costo = _crear_barra_metrica(vbox)
	_lbl_masa = _crear_label_metrica(vbox)
	_bar_masa = _crear_barra_metrica(vbox)
	_lbl_energia_bal = _crear_label_metrica(vbox)
	_lbl_bateria = _crear_label_metrica(vbox)
	_lbl_combustible = _crear_label_metrica(vbox)
	_lbl_empuje = _crear_label_metrica(vbox)
	_lbl_ciencia = _crear_label_metrica(vbox)
	_lbl_com = _crear_label_metrica(vbox)
	_lbl_modulos_iss = _crear_label_metrica(vbox)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var lbl_val_titulo := Label.new()
	lbl_val_titulo.text = "VALIDACIÓN DE DISEÑO"
	lbl_val_titulo.add_theme_font_size_override("font_size", 13)
	lbl_val_titulo.add_theme_color_override("font_color", Color(0.75, 0.85, 0.96))
	vbox.add_child(lbl_val_titulo)

	var val_panel := _crear_panel_oscuro(Color(0.05, 0.07, 0.11, 0.92))
	val_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(val_panel)

	_lbl_validacion = Label.new()
	_lbl_validacion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_validacion.add_theme_font_size_override("font_size", 12)
	val_panel.add_child(_lbl_validacion)

	_btn_lanzar = Button.new()
	_btn_lanzar.text = "LANZAR MISIÓN"
	_btn_lanzar.custom_minimum_size = Vector2(0, 46)
	_btn_lanzar.focus_mode = Control.FOCUS_NONE
	_btn_lanzar.add_theme_font_size_override("font_size", 16)
	_btn_lanzar.pressed.connect(_on_btn_lanzar_pressed)
	vbox.add_child(_btn_lanzar)


func _crear_label_metrica(padre: VBoxContainer) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	padre.add_child(lbl)
	return lbl


func _crear_barra_metrica(padre: VBoxContainer) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.show_percentage = false
	bar.max_value = 100.0
	padre.add_child(bar)
	return bar


func _crear_panel_oscuro(color_fondo: Color = Color(0.07, 0.095, 0.145, 0.88)) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color_fondo
	style.border_color = Color(0.24, 0.36, 0.52, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _seleccionar_slot(pos: Vector2i) -> void:
	_slot_seleccionado = pos
	if _hangar_3d != null and _hangar_3d.has_method("seleccionar_ranura"):
		_hangar_3d.seleccionar_ranura(pos)
	_actualizar_ranuras_ui()


func _aplicar_filtro_categoria(categoria: String) -> void:
	_categoria_actual = categoria
	_piezas_filtradas = _catalogo.obtener_piezas_filtradas(categoria)

	for cat in _categoria_botones.keys():
		var btn: Button = _categoria_botones[cat]
		var activa: bool = (cat == categoria)
		btn.modulate = Color(0.45, 0.9, 1.0) if activa else Color(0.85, 0.88, 0.95)

	_lista_piezas.clear()
	for pieza in _piezas_filtradas:
		var id_pieza := str(pieza.get("id", ""))
		var texto := "%s — %s" % [str(pieza.get("nombre", id_pieza)), _catalogo.formatear_resumen_corto(id_pieza)]
		_lista_piezas.add_item(texto)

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
		_lbl_detalle_pieza.text = "No hay piezas en esta categoría."


func _on_lista_pieza_selected(index: int) -> void:
	if index < 0 or index >= _piezas_filtradas.size():
		return
	_id_pieza_seleccionada = str(_piezas_filtradas[index].get("id", ""))
	_lbl_detalle_pieza.text = _catalogo.formatear_detalle(_id_pieza_seleccionada)


func _on_lista_pieza_activated(index: int) -> void:
	_on_lista_pieza_selected(index)
	_on_btn_instalar_pressed()


func _on_btn_instalar_pressed() -> void:
	if _id_pieza_seleccionada == "":
		return

	var nuevas: Array[Dictionary] = []
	var reemplazada := false
	for item in GameState.piezas_instaladas:
		var copia: Dictionary = item.duplicate(true)
		if copia.get("grid_pos", Vector2i.ZERO) == _slot_seleccionado:
			copia["id_pieza"] = _id_pieza_seleccionada
			reemplazada = true
		nuevas.append(copia)

	if not reemplazada:
		nuevas.append({
			"id_pieza": _id_pieza_seleccionada,
			"grid_pos": _slot_seleccionado
		})

	GameState.establecer_piezas(nuevas)


func _on_btn_quitar_pressed() -> void:
	var nuevas: Array[Dictionary] = []
	for item in GameState.piezas_instaladas:
		if item.get("grid_pos", Vector2i.ZERO) != _slot_seleccionado:
			nuevas.append(item.duplicate(true))
	GameState.establecer_piezas(nuevas)


func _on_btn_preset_iss_pressed() -> void:
	if GameState.mision_actual == "luna":
		GameState.cargar_preset_luna()
	elif GameState.mision_actual == "lado_oscuro":
		GameState.cargar_preset_lado_oscuro()
	elif GameState.mision_actual == "sol":
		GameState.cargar_preset_sol()
	elif GameState.mision_actual == "marte":
		GameState.cargar_preset_marte()
	else:
		GameState.cargar_preset_iss()


func _on_btn_camara_pressed() -> void:
	if _hangar_3d != null and _hangar_3d.has_method("toggle_camera"):
		_hangar_3d.toggle_camera()


func _on_camara_cambiada(es_orbital: bool) -> void:
	if es_orbital:
		_btn_camara.text = "[C] Cámara Orbital"
		_btn_camara.modulate = Color(0.45, 0.92, 1.0)
	else:
		_btn_camara.text = "[C] Vista Ingeniería"
		_btn_camara.modulate = Color(1.0, 1.0, 1.0)


func _on_btn_volver_pressed() -> void:
	if ResourceLoader.exists(GameState.SCENE_SELECTOR):
		get_tree().change_scene_to_file(GameState.SCENE_SELECTOR)
	else:
		_mostrar_alerta("La pantalla Selector de Misión (%s) aún no está disponible." % GameState.SCENE_SELECTOR)


func _on_btn_lanzar_pressed() -> void:
	var resumen := GameState.calcular_estadisticas_nave()
	if not bool(resumen.get("es_valida", false)):
		var errores: Array = resumen.get("errores", [])
		var msg := "No se puede lanzar la nave:\n• " + "\n• ".join(errores)
		GameState.emitir_alerta("Diseño inválido en Hangar.", "danger")
		_mostrar_alerta(msg)
		return

	var cfg := GameState.obtener_config_mision_actual()
	var escena := str(cfg.get("escena", ""))
	if escena == "" or not ResourceLoader.exists(escena):
		GameState.emitir_alerta("Escena de misión no disponible aún.", "warning")
		_mostrar_alerta("La escena de la misión '%s' aún no está implementada." % str(cfg.get("nombre", GameState.mision_actual)))
		return

	GameState.preparar_vuelo()
	get_tree().change_scene_to_file(escena)


func _on_stats_actualizados() -> void:
	_actualizar_todo()


func _actualizar_todo() -> void:
	_actualizar_encabezado_mision()
	_actualizar_ranuras_ui()
	_actualizar_metricas_y_validacion()


func _actualizar_encabezado_mision() -> void:
	var cfg := GameState.obtener_config_mision_actual()
	var num := int(cfg.get("numero", 1))
	var nombre := str(cfg.get("nombre", "Misión"))
	var subtitulo := str(cfg.get("subtitulo", ""))
	_lbl_mision_titulo.text = "Hangar — Misión %d: %s (%s)" % [num, nombre, subtitulo]
	_lbl_mision_limites.text = "Presupuesto Máx: $%d   |   Masa Máx: %.0f kg   |   %s" % [
		GameState.presupuesto_max,
		GameState.masa_maxima,
		str(cfg.get("descripcion", ""))
	]
	if _btn_preset_iss != null:
		if GameState.mision_actual == "luna":
			_btn_preset_iss.text = "Cargar Preset Lunar (Recomendado)"
		elif GameState.mision_actual == "lado_oscuro":
			_btn_preset_iss.text = "Cargar Preset Lado Oscuro (Recomendado)"
		elif GameState.mision_actual == "sol":
			_btn_preset_iss.text = "Cargar Preset Sonda Solar (Recomendado)"
		elif GameState.mision_actual == "marte":
			_btn_preset_iss.text = "Cargar Preset Marte (Recomendado)"
		else:
			_btn_preset_iss.text = "Cargar Preset ISS (Diseño Recomendado)"


func _actualizar_ranuras_ui() -> void:
	var ocupadas: Dictionary = {}
	for item in GameState.piezas_instaladas:
		ocupadas[item.get("grid_pos", Vector2i.ZERO)] = str(item.get("id_pieza", ""))

	var nombre_slot_activo := ""
	for slot_def in SLOTS_GRID_ORDEN:
		var pos: Vector2i = slot_def["pos"]
		var btn: Button = _slot_botones.get(pos)
		if btn == null:
			continue
		var id_pieza := str(ocupadas.get(pos, ""))
		var nombre_pieza := "Vacío"
		if id_pieza != "":
			var datos := _catalogo.obtener_pieza(id_pieza)
			nombre_pieza = str(datos.get("nombre", id_pieza))
		btn.text = "%s\n[%s]" % [str(slot_def["corto"]), nombre_pieza]

		var seleccionada := (pos == _slot_seleccionado)
		if seleccionada:
			nombre_slot_activo = "%s (%d, %d): %s" % [str(slot_def["nombre"]), pos.x, pos.y, nombre_pieza]
			btn.modulate = Color(0.45, 0.92, 1.0)
		elif id_pieza != "":
			btn.modulate = Color(0.82, 0.98, 0.86)
		else:
			btn.modulate = Color(0.75, 0.78, 0.85)

	_lbl_slot_activo.text = "Ranura activa: " + nombre_slot_activo
	_btn_quitar.disabled = not ocupadas.has(_slot_seleccionado)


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

	_lbl_costo.text = "Costo: $%d / $%d" % [costo, GameState.presupuesto_max]
	_lbl_costo.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35) if costo > GameState.presupuesto_max else Color(0.85, 0.95, 0.88))
	if _bar_costo != null:
		_bar_costo.max_value = maxf(1.0, float(GameState.presupuesto_max))
		_bar_costo.value = clampf(float(costo), 0.0, _bar_costo.max_value)
		_bar_costo.modulate = Color(1.0, 0.4, 0.4) if costo > GameState.presupuesto_max else Color(0.35, 0.88, 0.68)

	_lbl_masa.text = "Masa Total: %.0f kg / %.0f kg" % [masa, GameState.masa_maxima]
	_lbl_masa.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35) if masa > GameState.masa_maxima else Color(0.85, 0.95, 0.88))
	if _bar_masa != null:
		_bar_masa.max_value = maxf(1.0, GameState.masa_maxima)
		_bar_masa.value = clampf(masa, 0.0, _bar_masa.max_value)
		_bar_masa.modulate = Color(1.0, 0.4, 0.4) if masa > GameState.masa_maxima else Color(0.35, 0.78, 0.98)

	var signo_e := "+" if balance_e > 0.0 else ""
	_lbl_energia_bal.text = "Balance Energético: %s%.1f /s" % [signo_e, balance_e]
	_lbl_energia_bal.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25) if balance_e < 0.0 else Color(0.55, 0.95, 0.75))

	_lbl_bateria.text = "Batería Total: %.0f u" % energia_max
	_lbl_combustible.text = "Combustible: %.0f u" % comb_max
	_lbl_combustible.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if comb_max <= 0.0 else Color(0.85, 0.9, 0.96))

	var texto_rcs := "RCS Fino: SÍ" if tiene_rcs_fino else "RCS Fino: NO"
	var twr_mision: float = float(resumen.get("twr_mision", 0.0))
	if GameState.mision_actual == "luna" or GameState.mision_actual == "lado_oscuro":
		_lbl_empuje.text = "Empuje: %.0f N  (TWR Lunar: %.2f)" % [empuje, twr_mision]
		_lbl_empuje.add_theme_color_override("font_color", Color(1.0, 0.42, 0.35) if twr_mision < 1.05 else Color(0.55, 0.95, 0.75))
	else:
		_lbl_empuje.text = "Empuje: %.0f N  (%s)" % [empuje, texto_rcs]
		_lbl_empuje.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	_lbl_ciencia.text = "Ciencia Potencial: +%d" % ciencia

	var estado_com := "Estable"
	var color_com := Color(0.45, 0.95, 0.65)
	if desvio_com >= 0.45:
		estado_com = "Crítico (alto torque)"
		color_com = Color(1.0, 0.32, 0.32)
	elif desvio_com >= 0.2:
		estado_com = "Asimétrico (provocará giro)"
		color_com = Color(1.0, 0.75, 0.25)
	_lbl_com.text = "Centro de Masa: (%.2f, %.2f) | Desvío: %.2f [%s]" % [com.x, com.y, desvio_com, estado_com]
	_lbl_com.add_theme_color_override("font_color", color_com)

	var tiene_patas := bool(resumen.get("tiene_patas", false))
	var patas_count := int(resumen.get("patas_count", 0))
	var tiene_repetidor := bool(resumen.get("tiene_repetidor", false))
	var tiene_escudo_frontal := bool(resumen.get("tiene_escudo_frontal", false))
	var tiene_escudo := bool(resumen.get("tiene_escudo", false))
	var tiene_paracaidas := bool(resumen.get("tiene_paracaidas", false))
	var tiene_computadora := bool(resumen.get("tiene_computadora", false))
	var latencia_seg := float(resumen.get("latencia_entrada_seg", 1.5))
	var tiene_radiador := bool(resumen.get("tiene_radiador", false))
	var enfriamiento := float(resumen.get("enfriamiento_total", 0.0))
	var tiene_espectrometro := bool(resumen.get("tiene_espectrometro", false))
	var piezas_fragiles := int(resumen.get("piezas_fragiles", 0))
	if GameState.mision_actual == "iss":
		_lbl_modulos_iss.visible = true
		var texto_modulos := "Módulos ISS: "
		if modulos_iss.is_empty():
			texto_modulos += "Ninguno (instala Energía, Habitación o Laboratorio)"
			_lbl_modulos_iss.add_theme_color_override("font_color", Color(1.0, 0.75, 0.25))
		else:
			texto_modulos += ", ".join(modulos_iss)
			_lbl_modulos_iss.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
		_lbl_modulos_iss.text = texto_modulos
	elif GameState.mision_actual == "luna":
		_lbl_modulos_iss.visible = true
		if tiene_patas:
			_lbl_modulos_iss.text = "Patas de Aterrizaje: %d instaladas (soporte 5.0 m/s)" % patas_count
			_lbl_modulos_iss.add_theme_color_override("font_color", Color(0.55, 0.95, 0.75))
		else:
			_lbl_modulos_iss.text = "Patas de Aterrizaje: Ninguna (límite impacto baja a 2.5 m/s)"
			_lbl_modulos_iss.add_theme_color_override("font_color", Color(1.0, 0.75, 0.25))
	elif GameState.mision_actual == "lado_oscuro":
		_lbl_modulos_iss.visible = true
		var rep_txt := "Repetidor: SÍ" if tiene_repetidor else "Repetidor: NO (apagón en sombra)"
		var pat_txt := "%d Patas" % patas_count if tiene_patas else "Sin Patas"
		_lbl_modulos_iss.text = "%s  |  %s" % [rep_txt, pat_txt]
		_lbl_modulos_iss.add_theme_color_override("font_color", Color(0.55, 0.95, 0.75) if tiene_repetidor else Color(1.0, 0.75, 0.25))
	elif GameState.mision_actual == "sol":
		_lbl_modulos_iss.visible = true
		var esc_txt := "Escudo Frontal: SÍ" if tiene_escudo_frontal else "Escudo Frontal: FALTA (0,1)"
		_lbl_modulos_iss.text = "%s  |  Radiadores: -%.0f°C/s" % [esc_txt, enfriamiento]
		_lbl_modulos_iss.add_theme_color_override("font_color", Color(0.55, 0.95, 0.75) if (tiene_escudo_frontal and tiene_radiador) else Color(1.0, 0.75, 0.25))
	elif GameState.mision_actual == "marte":
		_lbl_modulos_iss.visible = true
		var para_txt := "Paracaídas: SÍ" if tiene_paracaidas else "Paracaídas: NO"
		var comp_txt := "Lag %.1fs (Aviónica)" % latencia_seg if tiene_computadora else "Lag %.1fs (Sin PC)" % latencia_seg
		_lbl_modulos_iss.text = "%s  |  %s" % [para_txt, comp_txt]
		_lbl_modulos_iss.add_theme_color_override("font_color", Color(0.55, 0.95, 0.75) if (tiene_paracaidas and tiene_computadora) else Color(1.0, 0.75, 0.25))
	else:
		_lbl_modulos_iss.visible = false

	var errores: Array = resumen.get("errores", [])
	var mensajes: Array[String] = []
	if not errores.is_empty():
		for err in errores:
			mensajes.append("✗ " + str(err))
		_lbl_validacion.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
	else:
		mensajes.append("✓ Nave válida para lanzamiento.")
		if desvio_com >= 0.2:
			mensajes.append("⚠ Nave asimétrica: el empuje inducirá rotación.")
		if balance_e < 0.0:
			mensajes.append("⚠ Balance energético negativo: vigila la batería.")
		if GameState.mision_actual == "iss" and not tiene_rcs_fino:
			mensajes.append("⚠ Recomendado: Propulsores RCS Finos para acoplar < 0.5 m/s.")
		if GameState.mision_actual == "iss" and modulos_iss.is_empty():
			mensajes.append("⚠ Sin módulo ISS equipado: equipa uno o carga el Preset ISS.")
		if GameState.mision_actual == "luna" and not tiene_patas:
			mensajes.append("⚠ Recomendado: instala Patas de Aterrizaje para resistir hasta 5.0 m/s.")
		if (GameState.mision_actual == "luna" or GameState.mision_actual == "lado_oscuro") and twr_mision < 1.05:
			mensajes.append("⚠ Empuje insuficiente (TWR %.2f): equipa Motor Químico o reduce masa." % twr_mision)
		if GameState.mision_actual == "lado_oscuro":
			if not tiene_repetidor:
				mensajes.append("⚠ Sin Satélite Repetidor: perderás telemetría (0% señal) detrás de la Luna.")
			if energia_max < 150.0:
				mensajes.append("⚠ Batería baja para zona de sombra: considera añadir Batería Litio.")
			if not tiene_patas:
				mensajes.append("⚠ Sin Patas de Aterrizaje: descenso final en cara oculta será a < 2.5 m/s.")
		if GameState.mision_actual == "sol":
			if not tiene_radiador:
				mensajes.append("⚠ Sin Radiador Térmico: será difícil enfriar la sonda tras escanear.")
			if not tiene_espectrometro:
				mensajes.append("⚠ Sin Espectrómetro: el escaneo lateral en perihelio será más lento.")
			if piezas_fragiles > 0:
				mensajes.append("⚠ Piezas frágiles expuestas (%d): evita Paneles Solares cerca del Sol." % piezas_fragiles)
		if GameState.mision_actual == "marte":
			if not tiene_paracaidas:
				mensajes.append("⚠ Sin Paracaídas Supersónico: la gravedad marciana (3.71 m/s²) exige frenado aerodinámico.")
			if not tiene_computadora:
				mensajes.append("⚠ Sin Computadora de Vuelo: tendrás Input Lag completo de %.1fs al pilotar." % latencia_seg)
			if not tiene_escudo:
				mensajes.append("⚠ Sin Escudo Térmico: el roce atmosférico calentará la nave durante la caída.")
			if not tiene_patas:
				mensajes.append("⚠ Sin Patas de Aterrizaje: el límite seguro en Marte baja a 2.5 m/s.")
		_lbl_validacion.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68) if mensajes.size() == 1 else Color(1.0, 0.82, 0.35))

	_lbl_validacion.text = "\n".join(mensajes)
	_btn_lanzar.modulate = Color(0.45, 0.95, 0.65) if bool(resumen["es_valida"]) else Color(0.95, 0.55, 0.55)


func _mostrar_alerta(mensaje: String) -> void:
	_dialogo_alerta.dialog_text = mensaje
	_dialogo_alerta.popup_centered()
