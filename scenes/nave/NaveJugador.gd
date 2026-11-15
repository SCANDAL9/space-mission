extends RigidBody3D

## 2.5D Player spacecraft assembled dynamically from GameState.piezas_instaladas.
## Locks motion to X/Y plane + Z rotation, provides procedural shader main & RCS plumes,
## velocity look-ahead follow camera, trauma screen shake, and isolated orbital camera [C].

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")

const GRID_SPACING: float = 0.9
const CAM_SIDE_OFFSET := Vector3(0.0, 0.8, 17.5)
const CAM_ORBIT_DISTANCE: float = 8.5

@onready var piezas_visuales: Node3D = $PiezasVisuales
@onready var thruster_fx: Node3D = $ThrusterFX
@onready var pluma_principal: MeshInstance3D = $ThrusterFX/PlumaPrincipal
@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera_3d: Camera3D = $CameraPivot/Camera3D
@onready var control_vuelo: Node = $ControlVuelo
@onready var sistema_danos: Node = $SistemaDanos

var camara_orbital_activa: bool = false
var _orbit_yaw: float = 0.55
var _orbit_pitch: float = -0.25
var _orbit_distance: float = CAM_ORBIT_DISTANCE
var _arrastrando_camara: bool = false
var _masa_base_nave: float = 1000.0
var _com_base_nave: Vector2 = Vector2.ZERO

var _pluma_rev: MeshInstance3D = null
var _pluma_left: MeshInstance3D = null
var _pluma_right: MeshInstance3D = null
var _pluma_main_mat: ShaderMaterial = null
var _shake_trauma: float = 0.0
var _look_ahead: Vector3 = Vector3.ZERO
var _cam_side_offset: Vector3 = CAM_SIDE_OFFSET
var _cam_look_offset: Vector3 = Vector3(0.0, 0.4, 0.0)
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if not is_in_group("jugador"):
		add_to_group("jugador")

	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	contact_monitor = true
	max_contacts_reported = 4

	var cfg: Dictionary = GameState.obtener_config_mision_actual()
	var g: float = float(cfg.get("gravedad", 0.0))
	gravity_scale = g / 9.8 if g > 0.0 else 0.0

	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_iss()
		GameState.preparar_vuelo()

	_construir_nave_desde_gamestate()
	_configurar_luz_relleno_nave()
	_configurar_pluma_visual()
	_aplicar_camara_lateral()

	if control_vuelo != null and control_vuelo.has_method("configurar_propulsion"):
		control_vuelo.configurar_propulsion(self)
	if sistema_danos != null and sistema_danos.has_method("vincular_nave"):
		sistema_danos.vincular_nave(self)


func _construir_nave_desde_gamestate() -> void:
	for child in piezas_visuales.get_children():
		child.queue_free()

	for child in get_children():
		if child is CollisionShape3D:
			child.queue_free()

	var stats: Dictionary = GameState.calcular_estadisticas_nave()
	_masa_base_nave = maxf(200.0, float(stats.get("masa_total", 1000.0)))
	_com_base_nave = stats.get("centro_masa_offset", Vector2.ZERO)

	mass = _masa_base_nave
	center_of_mass = Vector3(_com_base_nave.x * GRID_SPACING, _com_base_nave.y * GRID_SPACING, 0.0)

	for item in GameState.piezas_instaladas:
		var id_pieza: String = str(item.get("id_pieza", ""))
		if id_pieza == "":
			continue
		var grid_pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var local_pos := Vector3(grid_pos.x * GRID_SPACING, grid_pos.y * GRID_SPACING, 0.0)

		var visual: Node3D = PartMeshFactoryScript.create_part_visual(id_pieza)
		visual.position = local_pos
		piezas_visuales.add_child(visual)

		var col := CollisionShape3D.new()
		col.name = "Col_%s_%d_%d" % [id_pieza, grid_pos.x, grid_pos.y]
		var box := BoxShape3D.new()
		box.size = Vector3(0.74, 0.74, 0.74)
		col.shape = box
		col.position = local_pos
		add_child(col)

	var conectores := PartMeshFactoryScript.create_connectors(GameState.piezas_instaladas, GRID_SPACING)
	piezas_visuales.add_child(conectores)


func _configurar_pluma_visual() -> void:
	if pluma_principal != null:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.22
		cone.bottom_radius = 0.02
		cone.height = 1.05
		pluma_principal.mesh = cone
		pluma_principal.position = Vector3(0.0, -1.52, 0.0)
		_pluma_main_mat = VisualFX.make_plume_material(
			Color(0.95, 0.98, 1.0, 1.0),
			Color(0.32, 0.78, 1.0, 0.9),
			Color(1.0, 0.52, 0.16, 0.0),
			1.6
		)
		pluma_principal.material_override = _pluma_main_mat
		pluma_principal.visible = false

	_pluma_rev = _crear_micro_pluma("PlumaRev", Vector3(0.0, 1.32, 0.0), Vector3(0.0, 0.0, 180.0))
	_pluma_left = _crear_micro_pluma("PlumaIzq", Vector3(1.18, 0.0, 0.0), Vector3(0.0, 0.0, -90.0))
	_pluma_right = _crear_micro_pluma("PlumaDer", Vector3(-1.18, 0.0, 0.0), Vector3(0.0, 0.0, 90.0))


func _crear_micro_pluma(p_name: String, pos: Vector3, rot_deg: Vector3) -> MeshInstance3D:
	if thruster_fx == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = p_name
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.01
	cone.height = 0.48
	mi.mesh = cone
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = VisualFX.make_plume_material(
		Color(0.9, 0.98, 1.0, 1.0),
		Color(0.55, 0.88, 1.0, 0.8),
		Color(0.25, 0.72, 1.0, 0.0),
		1.15
	)
	mi.visible = false
	thruster_fx.add_child(mi)
	return mi


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		alternar_camara()
		return

	if not camara_orbital_activa:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_arrastrando_camara = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_orbit_distance = clampf(_orbit_distance - 0.65, 4.2, 16.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_orbit_distance = clampf(_orbit_distance + 0.65, 4.2, 16.0)
	elif event is InputEventMouseMotion and _arrastrando_camara:
		var mm := event as InputEventMouseMotion
		var inv := -1.0 if bool(GameState.settings.get("camara_invertida", false)) else 1.0
		_orbit_yaw -= mm.relative.x * 0.008
		_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.008 * inv, -1.1, 1.1)


func _process(delta: float) -> void:
	if camera_pivot == null or camera_3d == null:
		return
	camera_pivot.global_rotation = Vector3.ZERO
	_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.2)

	var shake_offset := Vector3.ZERO
	if _shake_trauma > 0.01 and not bool(GameState.settings.get("reducir_movimiento", false)):
		var mag := _shake_trauma * _shake_trauma * 0.28
		shake_offset = Vector3(_rng.randf_range(-mag, mag), _rng.randf_range(-mag, mag), 0.0)

	if camara_orbital_activa:
		var offset := Vector3(
			sin(_orbit_yaw) * cos(_orbit_pitch),
			sin(_orbit_pitch),
			cos(_orbit_yaw) * cos(_orbit_pitch)
		) * _orbit_distance
		camera_3d.position = offset + shake_offset
		camera_3d.look_at(global_position, Vector3.UP)
	else:
		var vel2 := Vector3(linear_velocity.x, linear_velocity.y, 0.0)
		var target_ahead := (vel2 * 0.22).limit_length(2.4)
		if bool(GameState.settings.get("reducir_movimiento", false)):
			target_ahead = Vector3.ZERO
		_look_ahead = _look_ahead.lerp(target_ahead, clampf(delta * 4.5, 0.0, 1.0))
		camera_3d.position = _cam_side_offset + _look_ahead + shake_offset
		camera_3d.look_at(global_position + _cam_look_offset + _look_ahead * 0.55, Vector3.UP)


func set_camera_framing(side_offset: Vector3, look_offset: Vector3, fov_deg: float = 48.0) -> void:
	_cam_side_offset = side_offset
	_cam_look_offset = look_offset
	if camera_3d != null:
		camera_3d.fov = fov_deg
	_aplicar_camara_lateral()


func _configurar_luz_relleno_nave() -> void:
	if get_node_or_null("ShipRimLight") != null:
		return
	var rim := OmniLight3D.new()
	rim.name = "ShipRimLight"
	rim.position = Vector3(-1.8, 1.8, 3.8)
	rim.light_color = Color(0.84, 0.90, 1.0)
	rim.light_energy = 0.72
	rim.omni_range = 14.0
	rim.shadow_enabled = false
	add_child(rim)


func trigger_shake(trauma: float) -> void:
	_shake_trauma = clampf(_shake_trauma + trauma, 0.0, 1.0)


func alternar_camara() -> void:
	camara_orbital_activa = not camara_orbital_activa
	if camara_orbital_activa:
		_orbit_distance = CAM_ORBIT_DISTANCE
		GameState.emitir_alerta(GameState.tr_ui("cam_orbit"), "info")
	else:
		_aplicar_camara_lateral()
		GameState.emitir_alerta(GameState.tr_ui("cam_side"), "info")


func _aplicar_camara_lateral() -> void:
	if camera_3d == null:
		return
	camera_3d.position = _cam_side_offset
	camera_3d.look_at(global_position + _cam_look_offset, Vector3.UP)
	camera_3d.current = true


func set_pluma_activa(activa: bool, modo_fino: bool) -> void:
	if pluma_principal == null:
		return
	pluma_principal.visible = activa
	if activa:
		pluma_principal.scale = Vector3(0.55, 0.55, 0.55) if modo_fino else Vector3.ONE


func actualizar_impulsores(main_power: float, rev_power: float, left_power: float, right_power: float, modo_fino: bool) -> void:
	set_pluma_activa(main_power > 0.05, modo_fino)
	if pluma_principal != null and pluma_principal.visible and _pluma_main_mat != null:
		var flicker := 0.92 + 0.14 * sin(float(Time.get_ticks_msec()) * 0.04)
		var sc := (0.58 if modo_fino else clampf(0.75 + main_power * 0.35, 0.55, 1.15)) * flicker
		pluma_principal.scale = Vector3(sc * 0.9, sc, sc * 0.9)
		_pluma_main_mat.set_shader_parameter("intensity", clampf(0.9 + main_power * 0.9, 0.5, 2.0))

	if _pluma_rev != null:
		_pluma_rev.visible = rev_power > 0.05
	if _pluma_left != null:
		_pluma_left.visible = left_power > 0.05
	if _pluma_right != null:
		_pluma_right.visible = right_power > 0.05


func aplicar_masa_acoplamiento(extra_masa: float, offset_local: Vector2) -> void:
	var nueva_masa: float = maxf(200.0, _masa_base_nave + extra_masa)
	var com_ponderado := (_com_base_nave * _masa_base_nave + offset_local * extra_masa) / nueva_masa
	mass = nueva_masa
	center_of_mass = Vector3(com_ponderado.x * GRID_SPACING, com_ponderado.y * GRID_SPACING, 0.0)


func obtener_velocidad_vector2() -> Vector2:
	return Vector2(linear_velocity.x, linear_velocity.y)


func obtener_integridad() -> float:
	if sistema_danos != null and "integridad_casco" in sistema_danos:
		return float(sistema_danos.integridad_casco)
	return 100.0
