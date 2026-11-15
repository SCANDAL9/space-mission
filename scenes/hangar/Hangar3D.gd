extends Node3D

## Escena 3D del Hangar de Ingeniería.
## Renderiza ranuras modulares, piezas en tiempo real, marcador de Centro de Masa (CoM)
## y cámara dual: vista fija de ingeniería vs cámara orbital libre (tecla C).

signal camara_cambiada(es_orbital: bool)

const PartMeshFactoryScript = preload("res://assets/PartMeshFactory.gd")

const GRID_SPACING: float = 0.9
const CAM_INGENIERIA_POS: Vector3 = Vector3(0.0, 0.05, 6.2)
const CAM_TARGET: Vector3 = Vector3(0.0, -0.05, 0.0)

const SLOTS_DEFINICION: Array[Dictionary] = [
	{"pos": Vector2i(0, 0), "key": "core", "nombre": "Núcleo", "corto": "NÚC", "principal": true},
	{"pos": Vector2i(0, 1), "key": "top", "nombre": "Arriba", "corto": "ARR", "principal": true},
	{"pos": Vector2i(0, -1), "key": "bottom", "nombre": "Abajo", "corto": "ABA", "principal": true},
	{"pos": Vector2i(-1, 0), "key": "left", "nombre": "Izquierda", "corto": "IZQ", "principal": true},
	{"pos": Vector2i(1, 0), "key": "right", "nombre": "Derecha", "corto": "DER", "principal": true},
	{"pos": Vector2i(-1, 1), "key": "tl", "nombre": "Sup. Izq.", "corto": "S.I.", "principal": false},
	{"pos": Vector2i(1, 1), "key": "tr", "nombre": "Sup. Der.", "corto": "S.D.", "principal": false},
	{"pos": Vector2i(-1, -1), "key": "bl", "nombre": "Inf. Izq.", "corto": "I.I.", "principal": false},
	{"pos": Vector2i(1, -1), "key": "br", "nombre": "Inf. Der.", "corto": "I.D.", "principal": false}
]

@onready var camera: Camera3D = $Camera3D
@onready var ship_preview: Node3D = $ShipPreview
@onready var slots_root: Node3D = $SlotsRoot
@onready var com_marker: MeshInstance3D = $CoMMarker
@onready var com_label: Label3D = $CoMMarker/CoMLabel

var slot_seleccionado: Vector2i = Vector2i(0, 0)
var camara_orbital: bool = false

var _orbit_yaw: float = 0.55
var _orbit_pitch: float = 0.25
var _orbit_distance: float = 5.0
var _arrastrando_camara: bool = false

var _slot_visuals: Dictionary = {} # Vector2i -> { "mesh": MeshInstance3D, "label": Label3D, "mat": StandardMaterial3D }
var _com_material: StandardMaterial3D


func _ready() -> void:
	_configurar_com_marker()
	_construir_marcadores_ranuras()
	if not GameState.stats_actualizados.is_connected(_on_stats_actualizados):
		GameState.stats_actualizados.connect(_on_stats_actualizados)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)
	camera.position = CAM_INGENIERIA_POS
	camera.look_at(CAM_TARGET, Vector3.UP)
	actualizar_vista_nave()


func _process(delta: float) -> void:
	if camara_orbital:
		if Input.is_action_pressed("rotate_left") or Input.is_key_pressed(KEY_LEFT):
			_orbit_yaw -= 1.7 * delta
		if Input.is_action_pressed("rotate_right") or Input.is_key_pressed(KEY_RIGHT):
			_orbit_yaw += 1.7 * delta
		if Input.is_key_pressed(KEY_UP):
			_orbit_pitch = clampf(_orbit_pitch + 1.2 * delta, -1.05, 1.05)
		if Input.is_key_pressed(KEY_DOWN):
			_orbit_pitch = clampf(_orbit_pitch - 1.2 * delta, -1.05, 1.05)

		var cos_pitch := cos(_orbit_pitch)
		var offset := Vector3(
			sin(_orbit_yaw) * cos_pitch,
			sin(_orbit_pitch),
			cos(_orbit_yaw) * cos_pitch
		) * _orbit_distance
		var destino := CAM_TARGET + offset
		camera.position = camera.position.lerp(destino, clampf(delta * 10.0, 0.0, 1.0))
	else:
		camera.position = camera.position.lerp(CAM_INGENIERIA_POS, clampf(delta * 10.0, 0.0, 1.0))

	camera.look_at(CAM_TARGET, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		toggle_camera()
		get_viewport().set_input_as_handled()
		return

	if not camara_orbital:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_arrastrando_camara = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_orbit_distance = clampf(_orbit_distance - 0.35, 2.6, 9.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_orbit_distance = clampf(_orbit_distance + 0.35, 2.6, 9.0)
	elif event is InputEventMouseMotion and _arrastrando_camara:
		var mm := event as InputEventMouseMotion
		_orbit_yaw -= mm.relative.x * 0.0085
		_orbit_pitch = clampf(_orbit_pitch + mm.relative.y * 0.0085, -1.05, 1.05)


func toggle_camera() -> void:
	camara_orbital = not camara_orbital
	_arrastrando_camara = false
	if camara_orbital:
		_orbit_yaw = 0.55
		_orbit_pitch = 0.25
		_orbit_distance = 5.0
	camara_cambiada.emit(camara_orbital)


func seleccionar_ranura(grid_pos: Vector2i) -> void:
	slot_seleccionado = grid_pos
	_actualizar_estilos_ranuras()


func obtener_definiciones_ranuras() -> Array[Dictionary]:
	return SLOTS_DEFINICION


func _on_stats_actualizados() -> void:
	actualizar_vista_nave()


func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	_actualizar_etiquetas_ranuras()
	_actualizar_marcador_com()


func actualizar_vista_nave() -> void:
	if not is_node_ready():
		return

	for child in ship_preview.get_children():
		ship_preview.remove_child(child)
		child.queue_free()

	for item in GameState.piezas_instaladas:
		var id_pieza := str(item.get("id_pieza", ""))
		if id_pieza == "":
			continue
		var grid_pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var visual: Node3D = PartMeshFactoryScript.create_part_visual(id_pieza)
		visual.position = Vector3(grid_pos.x * GRID_SPACING, grid_pos.y * GRID_SPACING, 0.0)
		ship_preview.add_child(visual)

	var conectores := PartMeshFactoryScript.create_connectors(GameState.piezas_instaladas, GRID_SPACING)
	ship_preview.add_child(conectores)

	_actualizar_marcador_com()
	_actualizar_estilos_ranuras()


func _configurar_com_marker() -> void:
	if com_marker.material_override is StandardMaterial3D:
		_com_material = com_marker.material_override as StandardMaterial3D
	else:
		_com_material = StandardMaterial3D.new()
		_com_material.no_depth_test = true
		_com_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_com_material.render_priority = 10
		com_marker.material_override = _com_material

	if com_label != null:
		com_label.no_depth_test = true
		com_label.render_priority = 11


func _actualizar_marcador_com() -> void:
	var com: Vector2 = GameState.telemetria.get("centro_masa_offset", Vector2.ZERO)
	com_marker.position = Vector3(com.x * GRID_SPACING, com.y * GRID_SPACING, 0.0)

	var desvio := com.length()
	var color_com := Color(0.2, 0.95, 0.55, 1.0)
	if desvio >= 0.45:
		color_com = Color(1.0, 0.25, 0.25, 1.0)
	elif desvio >= 0.2:
		color_com = Color(1.0, 0.72, 0.15, 1.0)

	if _com_material != null:
		_com_material.albedo_color = color_com

	if com_label != null:
		com_label.modulate = color_com
		com_label.text = "CoM (%.2f, %.2f)" % [com.x, com.y]


func _construir_marcadores_ranuras() -> void:
	for child in slots_root.get_children():
		slots_root.remove_child(child)
		child.queue_free()
	_slot_visuals.clear()

	for slot in SLOTS_DEFINICION:
		var pos: Vector2i = slot["pos"]
		var contenedor := Node3D.new()
		contenedor.name = "Slot_%d_%d" % [pos.x, pos.y]
		contenedor.position = Vector3(pos.x * GRID_SPACING, pos.y * GRID_SPACING, 0.0)

		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.84, 0.84, 0.84)
		mesh_inst.mesh = box

		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.4, 0.55, 0.75, 0.08)
		mesh_inst.material_override = mat
		contenedor.add_child(mesh_inst)

		var etiqueta := Label3D.new()
		var slot_key := str(slot.get("key", "core"))
		etiqueta.text = GameState.obtener_texto_slot(slot_key, true)
		etiqueta.font_size = 24
		etiqueta.pixel_size = 0.004
		etiqueta.position = Vector3(0.0, 0.0, 0.46)
		etiqueta.modulate = Color(0.7, 0.82, 0.95, 0.7)
		etiqueta.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		contenedor.add_child(etiqueta)

		slots_root.add_child(contenedor)
		_slot_visuals[pos] = {
			"mesh": mesh_inst,
			"label": etiqueta,
			"mat": mat,
			"key": slot_key
		}


func _actualizar_etiquetas_ranuras() -> void:
	for pos in _slot_visuals.keys():
		var info: Dictionary = _slot_visuals[pos]
		var label: Label3D = info["label"]
		var slot_key := str(info.get("key", "core"))
		if label != null:
			label.text = GameState.obtener_texto_slot(slot_key, true)


func _actualizar_estilos_ranuras() -> void:
	var ocupadas: Dictionary = {}
	for item in GameState.piezas_instaladas:
		var pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		ocupadas[pos] = str(item.get("id_pieza", ""))

	for pos in _slot_visuals.keys():
		var info: Dictionary = _slot_visuals[pos]
		var mat: StandardMaterial3D = info["mat"]
		var label: Label3D = info["label"]
		var esta_seleccionada: bool = (pos == slot_seleccionado)
		var esta_ocupada: bool = ocupadas.has(pos)

		if esta_seleccionada:
			mat.albedo_color = Color(0.2, 0.88, 1.0, 0.24)
			label.visible = true
			label.modulate = Color(0.45, 0.95, 1.0, 1.0)
		elif esta_ocupada:
			mat.albedo_color = Color(0.3, 0.5, 0.7, 0.02)
			label.visible = false
		else:
			mat.albedo_color = Color(0.45, 0.55, 0.72, 0.07)
			label.visible = true
			label.modulate = Color(0.65, 0.76, 0.9, 0.55)
