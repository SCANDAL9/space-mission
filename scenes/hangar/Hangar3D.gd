extends Node3D

## Escena 3D interactiva del Hangar de Ingeniería.
## Soporta selección directa 3D por clic/hover, ghost preview, auto-encuadre según tamaño de nave,
## pedestal orbital PBR, campo estelar esférico y cámara dual ingeniería/orbital [C].

signal camara_cambiada(es_orbital: bool)
signal slot_click_3d(grid_pos: Vector2i, button_index: int)
signal slot_hover_cambiado(grid_pos: Vector2i, activo: bool)

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")
const RocketSolverScript := preload("res://core/RocketSolver.gd")

const GRID_SPACING: float = 0.9
const CAM_INGENIERIA_POS: Vector3 = Vector3(0.0, -0.05, 6.75)
const CAM_TARGET: Vector3 = Vector3(0.0, -0.20, 0.0)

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
var slot_hover: Vector2i = Vector2i(999, 999)
var has_slot_hover: bool = false
var camara_orbital: bool = false

var _orbit_yaw: float = 0.52
var _orbit_pitch: float = 0.24
var _orbit_distance: float = 5.4
var _eng_zoom_bias: float = 0.0
var _pan_offset: Vector3 = Vector3.ZERO
var _arrastrando_camara: bool = false
var _panneando_camara: bool = false

var _framing_target: Vector3 = CAM_TARGET
var _framing_cam_pos: Vector3 = CAM_INGENIERIA_POS

var _slot_visuals: Dictionary = {} # Vector2i -> { "mesh": MeshInstance3D, "label": Label3D, "mat": StandardMaterial3D, "key": String }
var _visible_slots: Array[Vector2i] = []
var _com_material: StandardMaterial3D
var _ghost_root: Node3D
var _ghost_part_id: String = ""
var _ghost_rot_deg: int = 0


func _ready() -> void:
	_mejorar_entorno_hangar()
	_configurar_com_marker()
	_construir_marcadores_ranuras()
	_crear_ghost_root()

	if not GameState.stats_actualizados.is_connected(_on_stats_actualizados):
		GameState.stats_actualizados.connect(_on_stats_actualizados)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)

	camera.position = CAM_INGENIERIA_POS
	camera.look_at(CAM_TARGET, Vector3.UP)
	actualizar_vista_nave()


func _mejorar_entorno_hangar() -> void:
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	VisualFX.apply_world_environment(we, "hangar")
	VisualFX.create_spherical_starfield(self, 480, 95.0, 107, true)

	var plat := get_node_or_null("Pedestal/PlataformaBase") as MeshInstance3D
	if plat != null:
		plat.material_override = VisualFX.make_titanium_material(Color(0.18, 0.22, 0.30))
	var ring := get_node_or_null("Pedestal/AnilloLuz") as MeshInstance3D
	if ring != null:
		var torus := TorusMesh.new()
		torus.inner_radius = 1.06
		torus.outer_radius = 1.12
		torus.rings = 32
		torus.ring_segments = 12
		ring.mesh = torus
		ring.position.y = 0.11
		ring.material_override = VisualFX.make_textured_pbr(
			Color(0.22, 0.68, 0.95), 0.25, 0.30, Color(0.16, 0.66, 0.96), 0.72, "hangar_ring"
		)
	var ped := get_node_or_null("Pedestal") as Node3D
	if ped != null:
		var clamp_mat := VisualFX.make_titanium_material(Color(0.26, 0.32, 0.42))
		for ang_deg in [35.0, 145.0, 215.0, 325.0]:
			var clamp_m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.16, 0.28, 0.10)
			clamp_m.mesh = bm
			var rad_ang := deg_to_rad(ang_deg)
			clamp_m.position = Vector3(cos(rad_ang) * 1.18, 0.14, sin(rad_ang) * 1.18)
			clamp_m.rotation.y = -rad_ang
			clamp_m.material_override = clamp_mat
			ped.add_child(clamp_m)


func _crear_ghost_root() -> void:
	_ghost_root = Node3D.new()
	_ghost_root.name = "GhostPreview"
	_ghost_root.visible = false
	add_child(_ghost_root)


func _process(delta: float) -> void:
	var target_pt := _framing_target + _pan_offset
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
		var destino := target_pt + offset
		camera.position = camera.position.lerp(destino, clampf(delta * 10.0, 0.0, 1.0))
	else:
		var pan_spd := 4.5 * delta
		if Input.is_key_pressed(KEY_LEFT):
			_pan_offset.x -= pan_spd
		if Input.is_key_pressed(KEY_RIGHT):
			_pan_offset.x += pan_spd
		if Input.is_key_pressed(KEY_UP):
			_pan_offset.y += pan_spd
		if Input.is_key_pressed(KEY_DOWN):
			_pan_offset.y -= pan_spd
		_pan_offset.x = clampf(_pan_offset.x, -10.0, 10.0)
		_pan_offset.y = clampf(_pan_offset.y, -13.0, 13.0)
		var cam_goal := Vector3(
			_framing_cam_pos.x + _pan_offset.x,
			_framing_cam_pos.y + _pan_offset.y,
			clampf(_framing_cam_pos.z + _eng_zoom_bias, 3.6, 26.0)
		)
		camera.position = camera.position.lerp(cam_goal, clampf(delta * 8.0, 0.0, 1.0))

	camera.look_at(target_pt, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		toggle_camera()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panneando_camara:
			_pan_offset.x = clampf(_pan_offset.x - mm.relative.x * 0.014, -10.0, 10.0)
			_pan_offset.y = clampf(_pan_offset.y + mm.relative.y * 0.014, -13.0, 13.0)
			return
		if camara_orbital and _arrastrando_camara:
			_orbit_yaw -= mm.relative.x * 0.0085
			_orbit_pitch = clampf(_orbit_pitch + mm.relative.y * 0.0085, -1.05, 1.05)
			return
		_actualizar_hover_desde_mouse(mm.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed):
			_panneando_camara = mb.pressed
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if camara_orbital:
				_orbit_distance = clampf(_orbit_distance - 0.55, 2.8, 22.0)
			else:
				_eng_zoom_bias = clampf(_eng_zoom_bias - 0.65, -4.5, 14.0)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if camara_orbital:
				_orbit_distance = clampf(_orbit_distance + 0.55, 2.8, 22.0)
			else:
				_eng_zoom_bias = clampf(_eng_zoom_bias + 0.65, -4.5, 14.0)
			return

		if camara_orbital:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_arrastrando_camara = mb.pressed
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _arrastrando_camara:
				_arrastrando_camara = false
				return

		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			var hit := raycast_slot(mb.position)
			if hit.get("hit", false):
				var gp: Vector2i = hit["pos"]
				seleccionar_ranura(gp)
				slot_click_3d.emit(gp, mb.button_index)
				get_viewport().set_input_as_handled()
			elif camara_orbital and mb.button_index == MOUSE_BUTTON_LEFT:
				_arrastrando_camara = true


func raycast_slot(screen_pos: Vector2) -> Dictionary:
	if camera == null:
		return {"hit": false}
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.z) < 0.001:
		return {"hit": false}
	var t := -origin.z / dir.z
	if t <= 0.0:
		return {"hit": false}
	var world_pt := origin + dir * t
	var gx := int(round(world_pt.x / GRID_SPACING))
	var gy := int(round(world_pt.y / GRID_SPACING))
	var gp := Vector2i(gx, gy)
	if RocketSolverScript.is_within_bay(gp):
		var dx := absf(world_pt.x - float(gx) * GRID_SPACING)
		var dy := absf(world_pt.y - float(gy) * GRID_SPACING)
		if dx <= GRID_SPACING * 0.48 and dy <= GRID_SPACING * 0.48:
			if abs(gx) <= 1 and abs(gy) <= 1:
				return {"hit": true, "pos": gp}
			if _slot_visuals.has(gp) or _es_adyacente_o_ocupado(gp):
				return {"hit": true, "pos": gp}
	return {"hit": false}


func _es_adyacente_o_ocupado(gp: Vector2i) -> bool:
	for item in GameState.piezas_instaladas:
		var p: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		if p == gp or abs(p.x - gp.x) + abs(p.y - gp.y) == 1:
			return true
	return false


func _actualizar_hover_desde_mouse(screen_pos: Vector2) -> void:
	var hit := raycast_slot(screen_pos)
	var prev_active := has_slot_hover
	var prev_pos := slot_hover
	if hit.get("hit", false):
		has_slot_hover = true
		slot_hover = hit["pos"]
	else:
		has_slot_hover = false
		slot_hover = Vector2i(99, 99)

	if prev_active != has_slot_hover or prev_pos != slot_hover:
		_actualizar_estilos_ranuras()
		_actualizar_ghost_transform()
		slot_hover_cambiado.emit(slot_hover, has_slot_hover)


func mostrar_ghost(id_pieza: String, rot_deg: int = 0) -> void:
	_ghost_part_id = id_pieza
	_ghost_rot_deg = rot_deg
	if _ghost_root == null:
		return
	for child in _ghost_root.get_children():
		_ghost_root.remove_child(child)
		child.queue_free()
	if id_pieza == "":
		_ghost_root.visible = false
		return

	var visual := PartMeshFactoryScript.create_part_visual_oriented(id_pieza, rot_deg)
	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.albedo_color = Color(0.22, 0.82, 1.0, 0.36)
	_apply_ghost_mat_recursive(visual, ghost_mat)
	_ghost_root.add_child(visual)
	_actualizar_ghost_transform()


func ocultar_ghost() -> void:
	_ghost_part_id = ""
	if _ghost_root != null:
		_ghost_root.visible = false


func _apply_ghost_mat_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_apply_ghost_mat_recursive(c, mat)


func _actualizar_ghost_transform() -> void:
	if _ghost_root == null:
		return
	if _ghost_part_id == "" or not has_slot_hover:
		_ghost_root.visible = false
		return
	_ghost_root.position = Vector3(slot_hover.x * GRID_SPACING, slot_hover.y * GRID_SPACING, 0.0)
	_ghost_root.visible = true


func toggle_camera() -> void:
	camara_orbital = not camara_orbital
	_arrastrando_camara = false
	if camara_orbital:
		_orbit_yaw = 0.52
		_orbit_pitch = 0.24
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

	var min_xy := Vector2.ZERO
	var max_xy := Vector2.ZERO
	var count := 0
	for item in GameState.piezas_instaladas:
		var id_pieza := str(item.get("id_pieza", ""))
		if id_pieza == "":
			continue
		var grid_pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var rot_deg: int = int(item.get("rot_deg", 0))
		var visual: Node3D = PartMeshFactoryScript.create_part_visual_oriented(id_pieza, rot_deg)
		visual.position = Vector3(grid_pos.x * GRID_SPACING, grid_pos.y * GRID_SPACING, 0.0)
		ship_preview.add_child(visual)
		min_xy.x = minf(min_xy.x, float(grid_pos.x))
		min_xy.y = minf(min_xy.y, float(grid_pos.y))
		max_xy.x = maxf(max_xy.x, float(grid_pos.x))
		max_xy.y = maxf(max_xy.y, float(grid_pos.y))
		count += 1

	var conectores := PartMeshFactoryScript.create_connectors(GameState.piezas_instaladas, GRID_SPACING)
	ship_preview.add_child(conectores)

	if count > 0:
		var span_x := max_xy.x - min_xy.x
		var span_y := max_xy.y - min_xy.y
		var span: float = maxf(span_x, span_y)
		var center := (min_xy + max_xy) * 0.5 * GRID_SPACING
		_framing_target = Vector3(center.x * 0.65, center.y + 0.12, 0.0)
		_framing_cam_pos = Vector3(_framing_target.x, _framing_target.y + 0.08, clampf(5.6 + span_y * 1.24 + span_x * 0.65, 5.4, 24.0))
		_orbit_distance = clampf(5.2 + span * 1.20, 5.0, 24.0)
	else:
		_framing_target = CAM_TARGET
		_framing_cam_pos = CAM_INGENIERIA_POS

	var ped := get_node_or_null("Pedestal") as Node3D
	if ped != null:
		ped.position.y = (min_xy.y * GRID_SPACING - 0.62) if count > 0 else -1.88

	_construir_marcadores_ranuras()
	_actualizar_marcador_com()
	_actualizar_estilos_ranuras()


func resetear_vista_camara() -> void:
	_pan_offset = Vector3.ZERO
	_eng_zoom_bias = 0.0


func animar_snap_ranura(grid_pos: Vector2i) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var target_pos := Vector3(grid_pos.x * GRID_SPACING, grid_pos.y * GRID_SPACING, 0.0)
	for child in ship_preview.get_children():
		if child is Node3D and (child as Node3D).position.distance_to(target_pos) < 0.08:
			var n := child as Node3D
			n.scale = Vector3.ONE * 0.78
			var tw := create_tween()
			tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			tw.tween_property(n, "scale", Vector3.ONE, 0.18)
			break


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
		var max_x := 0.0
		for item in GameState.piezas_instaladas:
			var p: Vector2i = item.get("grid_pos", Vector2i.ZERO)
			max_x = maxf(max_x, float(p.x) * GRID_SPACING)
		com_label.position = Vector3(maxf(2.45, max_x + 1.55) - (com.x * GRID_SPACING), 0.18, 0.38)
		com_label.text = "CoM (%.2f, %.2f)" % [com.x, com.y]


func _construir_marcadores_ranuras() -> void:
	var slot_set: Dictionary = {}
	var key_map: Dictionary = {}
	for slot in SLOTS_DEFINICION:
		var p: Vector2i = slot["pos"]
		slot_set[p] = true
		key_map[p] = str(slot.get("key", "core"))

	var conn := RocketSolverScript.compute_connectivity(GameState.piezas_instaladas, GameState.catalogo_piezas)
	for item in GameState.piezas_instaladas:
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		slot_set[gp] = true
	for adj in conn.get("free_adjacent_slots", []):
		slot_set[adj] = true
	if RocketSolverScript.is_within_bay(slot_seleccionado):
		slot_set[slot_seleccionado] = true

	if slot_set.size() == _slot_visuals.size():
		var iguales := true
		for p in slot_set.keys():
			if not _slot_visuals.has(p):
				iguales = false
				break
		if iguales:
			_actualizar_etiquetas_ranuras()
			return

	for child in slots_root.get_children():
		slots_root.remove_child(child)
		child.queue_free()
	_slot_visuals.clear()
	_visible_slots.clear()

	for pos in slot_set.keys():
		_visible_slots.append(pos)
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
		mat.albedo_color = Color(0.32, 0.56, 0.84, 0.08)
		mesh_inst.material_override = mat
		contenedor.add_child(mesh_inst)

		var frame_mat := StandardMaterial3D.new()
		frame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		frame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		frame_mat.albedo_color = Color(0.28, 0.58, 0.86, 0.30)
		for edge_y in [-0.41, 0.41]:
			var bar_h := MeshInstance3D.new()
			var bh := BoxMesh.new()
			bh.size = Vector3(0.84, 0.014, 0.014)
			bar_h.mesh = bh
			bar_h.position = Vector3(0.0, edge_y, 0.42)
			bar_h.material_override = frame_mat
			contenedor.add_child(bar_h)
		for edge_x in [-0.41, 0.41]:
			var bar_v := MeshInstance3D.new()
			var bv := BoxMesh.new()
			bv.size = Vector3(0.014, 0.84, 0.014)
			bar_v.mesh = bv
			bar_v.position = Vector3(edge_x, 0.0, 0.42)
			bar_v.material_override = frame_mat
			contenedor.add_child(bar_v)

		var etiqueta := Label3D.new()
		var slot_key := str(key_map.get(pos, ""))
		etiqueta.text = GameState.obtener_texto_slot(slot_key, true) if slot_key == "core" else ("%d,%d" % [pos.x, pos.y])
		etiqueta.font_size = 20
		etiqueta.pixel_size = 0.004
		etiqueta.outline_size = 4
		etiqueta.position = Vector3(0.0, 0.0, 0.46)
		etiqueta.modulate = Color(0.7, 0.82, 0.95, 0.68)
		etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		contenedor.add_child(etiqueta)

		slots_root.add_child(contenedor)
		_slot_visuals[pos] = {
			"mesh": mesh_inst,
			"label": etiqueta,
			"mat": mat,
			"frame_mat": frame_mat,
			"key": slot_key
		}


func _actualizar_etiquetas_ranuras() -> void:
	for pos in _slot_visuals.keys():
		var info: Dictionary = _slot_visuals[pos]
		var label: Label3D = info["label"]
		var slot_key := str(info.get("key", ""))
		if label != null and is_instance_valid(label):
			label.text = GameState.obtener_texto_slot(slot_key, true) if slot_key == "core" else ("%d,%d" % [pos.x, pos.y])


func _actualizar_estilos_ranuras() -> void:
	var ocupadas: Dictionary = {}
	for item in GameState.piezas_instaladas:
		var pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		ocupadas[pos] = str(item.get("id_pieza", ""))

	for pos in _slot_visuals.keys():
		var info: Dictionary = _slot_visuals[pos]
		var mat: StandardMaterial3D = info["mat"]
		var label: Label3D = info["label"]
		var frame_mat: StandardMaterial3D = info.get("frame_mat")
		var esta_seleccionada: bool = (pos == slot_seleccionado)
		var esta_hover: bool = has_slot_hover and (pos == slot_hover)
		var esta_ocupada: bool = ocupadas.has(pos)
		if frame_mat != null:
			frame_mat.albedo_color.a = 0.0 if esta_ocupada else (0.58 if esta_seleccionada else 0.28)

		if esta_seleccionada and not esta_ocupada:
			mat.albedo_color = Color(0.22, 0.88, 1.0, 0.20)
			label.visible = true
			label.modulate = Color(0.55, 0.96, 1.0, 1.0)
		elif esta_seleccionada:
			mat.albedo_color = Color(0.22, 0.88, 1.0, 0.05)
			label.visible = false
		elif esta_hover:
			mat.albedo_color = Color(0.32, 0.94, 0.72, 0.16 if not esta_ocupada else 0.06)
			label.visible = not esta_ocupada
			label.modulate = Color(0.65, 1.0, 0.84, 0.95)
		elif esta_ocupada:
			mat.albedo_color = Color(0.3, 0.5, 0.7, 0.02)
			label.visible = false
		else:
			mat.albedo_color = Color(0.45, 0.55, 0.72, 0.07)
			label.visible = true
			label.modulate = Color(0.65, 0.76, 0.9, 0.55)
