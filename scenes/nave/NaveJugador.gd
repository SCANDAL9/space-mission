extends RigidBody3D

## 2.5D Player spacecraft assembled dynamically from GameState.piezas_instaladas.
## Locks motion to X/Y plane + Z rotation and toggles between 2.5D follow camera
## and free orbital inspection camera with key C.

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")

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
var _arrastrando_camara: bool = false
var _masa_base_nave: float = 1000.0
var _com_base_nave: Vector2 = Vector2.ZERO


func _ready() -> void:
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
	if pluma_principal == null:
		return
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.24
	cone.height = 0.9
	pluma_principal.mesh = cone
	pluma_principal.position = Vector3(0.0, -1.45, 0.0)
	pluma_principal.material_override = PartMeshFactoryScript.make_material(
		Color(0.35, 0.85, 1.0),
		0.0,
		0.5,
		Color(0.25, 0.75, 1.0),
		2.2
	)
	pluma_principal.visible = false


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
	elif event is InputEventMouseMotion and _arrastrando_camara:
		var mm := event as InputEventMouseMotion
		_orbit_yaw -= mm.relative.x * 0.008
		_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.008, -1.1, 1.1)


func _process(_delta: float) -> void:
	if camera_pivot == null or camera_3d == null:
		return
	# Keep camera pivot unrotated relative to world so side view stays stable
	camera_pivot.global_rotation = Vector3.ZERO
	if camara_orbital_activa:
		var offset := Vector3(
			sin(_orbit_yaw) * cos(_orbit_pitch),
			sin(_orbit_pitch),
			cos(_orbit_yaw) * cos(_orbit_pitch)
		) * CAM_ORBIT_DISTANCE
		camera_3d.position = offset
		camera_3d.look_at(global_position, Vector3.UP)


func alternar_camara() -> void:
	camara_orbital_activa = not camara_orbital_activa
	if camara_orbital_activa:
		GameState.emitir_alerta("Cámara orbital libre activa (arrastra el ratón o pulsa C para volver).", "info")
	else:
		_aplicar_camara_lateral()
		GameState.emitir_alerta("Cámara lateral 2.5D restaurada.", "info")


func _aplicar_camara_lateral() -> void:
	if camera_3d == null:
		return
	camera_3d.position = CAM_SIDE_OFFSET
	camera_3d.look_at(global_position + Vector3(0.0, 0.4, 0.0), Vector3.UP)
	camera_3d.current = true


func set_pluma_activa(activa: bool, modo_fino: bool) -> void:
	if pluma_principal == null:
		return
	pluma_principal.visible = activa
	if activa:
		pluma_principal.scale = Vector3(0.55, 0.55, 0.55) if modo_fino else Vector3.ONE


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
