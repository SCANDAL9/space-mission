extends RigidBody3D

## 2.5D Player spacecraft assembled dynamically from GameState.piezas_instaladas.
## Locks motion to X/Y plane + Z rotation, provides procedural shader main & RCS plumes,
## velocity look-ahead follow camera, trauma screen shake, and isolated orbital camera [C].

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")
const RocketSolverScript := preload("res://core/RocketSolver.gd")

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


var _part_nodes: Dictionary = {} # Vector2i -> {"item": Dict, "visual": Node3D, "col": CollisionShape3D}
var _masa_seca_activa: float = 400.0
var _masa_comb_inicial_activa: float = 0.0
var _com_seco_ponderado: Vector2 = Vector2.ZERO
var _com_comb_ponderado: Vector2 = Vector2.ZERO
var _extra_masa: float = 0.0
var _extra_com: Vector2 = Vector2.ZERO


func _ready() -> void:
	_rng.randomize()
	if not is_in_group("jugador"):
		add_to_group("jugador")

	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	contact_monitor = true
	max_contacts_reported = 6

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
	_part_nodes.clear()

	for child in get_children():
		if child is CollisionShape3D:
			child.queue_free()

	var min_xy := Vector2(INF, INF)
	var max_xy := Vector2(-INF, -INF)

	for item in GameState.piezas_instaladas:
		var id_pieza: String = GameState.resolver_id_pieza(str(item.get("id_pieza", "")))
		if id_pieza == "":
			continue
		var grid_pos: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var rot_deg: int = int(item.get("rot_deg", 0))
		var local_pos := Vector3(grid_pos.x * GRID_SPACING, grid_pos.y * GRID_SPACING, 0.0)
		min_xy = Vector2(minf(min_xy.x, local_pos.x), minf(min_xy.y, local_pos.y))
		max_xy = Vector2(maxf(max_xy.x, local_pos.x), maxf(max_xy.y, local_pos.y))

		var visual: Node3D = PartMeshFactoryScript.create_part_visual_oriented(id_pieza, rot_deg)
		visual.position = local_pos
		piezas_visuales.add_child(visual)

		var col := CollisionShape3D.new()
		col.name = "Col_%s_%d_%d" % [id_pieza, grid_pos.x, grid_pos.y]
		var box := BoxShape3D.new()
		box.size = Vector3(0.76, 0.76, 0.76)
		col.shape = box
		col.position = local_pos
		add_child(col)

		_part_nodes[grid_pos] = {
			"item": item.duplicate(true),
			"visual": visual,
			"col": col
		}

	var conectores := PartMeshFactoryScript.create_connectors(GameState.piezas_instaladas, GRID_SPACING)
	conectores.name = "ConectoresNave"
	piezas_visuales.add_child(conectores)

	if min_xy.x < INF:
		var span := maxf((max_xy - min_xy).length(), 2.0)
		_cam_side_offset.z = clampf(13.5 + span * 0.9, 14.5, 30.0)

	_recalcular_bases_dinamicas()
	recalcular_masa_y_com_en_vivo(
		float(GameState.telemetria.get("combustible", 0.0)),
		float(GameState.telemetria.get("combustible_max", 0.0))
	)


func _recalcular_bases_dinamicas() -> void:
	_masa_seca_activa = 0.0
	_masa_comb_inicial_activa = 0.0
	_com_seco_ponderado = Vector2.ZERO
	_com_comb_ponderado = Vector2.ZERO

	for item in GameState.piezas_instaladas:
		var id_p := GameState.resolver_id_pieza(str(item.get("id_pieza", "")))
		if not GameState.catalogo_piezas.has(id_p):
			continue
		var datos: Dictionary = GameState.catalogo_piezas[id_p]
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var pos_v := Vector2(gp.x, gp.y)
		var params: Dictionary = item.get("params", {})
		var m_dry := maxf(5.0, float(datos.get("masa", 50.0)))
		var cap := float(datos.get("capacidad_comb", 0.0))
		var fill := clampf(float(params.get("fuel_fill", 1.0)), 0.0, 1.0)
		var m_fuel := cap * 1.15 * fill

		_masa_seca_activa += m_dry
		_masa_comb_inicial_activa += m_fuel
		_com_seco_ponderado += pos_v * m_dry
		_com_comb_ponderado += pos_v * m_fuel

	_masa_base_nave = maxf(100.0, _masa_seca_activa + _masa_comb_inicial_activa)
	_com_base_nave = (_com_seco_ponderado + _com_comb_ponderado) / _masa_base_nave


func recalcular_masa_y_com_en_vivo(comb_actual: float, comb_max: float) -> void:
	var ratio := clampf(comb_actual / maxf(1.0, comb_max), 0.0, 1.0) if comb_max > 0.0 else 0.0
	var m_fuel_vivo := _masa_comb_inicial_activa * ratio
	var masa_viva := maxf(100.0, _masa_seca_activa + m_fuel_vivo + _extra_masa)
	var com_vec := (_com_seco_ponderado + _com_comb_ponderado * ratio + _extra_com * _extra_masa) / masa_viva
	mass = masa_viva
	center_of_mass = Vector3(com_vec.x * GRID_SPACING, com_vec.y * GRID_SPACING, 0.0)
	_com_base_nave = com_vec
	GameState.telemetria["masa_viva"] = masa_viva
	GameState.telemetria["centro_masa_vivo"] = com_vec


func obtener_slots_activos() -> Dictionary:
	return _part_nodes


func separar_etapa_actual() -> Array[RigidBody3D]:
	var activos := GameState.piezas_instaladas
	if activos.size() <= 1:
		return []

	var min_stage := 999
	for item in activos:
		var st := maxi(1, int(item.get("stage", 1)))
		if st < min_stage:
			min_stage = st

	# Si no hay más etapas separables, no hacemos nada
	var hay_superior := false
	for item in activos:
		if maxi(1, int(item.get("stage", 1))) > min_stage:
			hay_superior = true
			break
	if not hay_superior:
		return []

	var restantes: Array[Dictionary] = []
	var expulsadas: Array[Dictionary] = []
	for item in activos:
		var st := maxi(1, int(item.get("stage", 1)))
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		if gp == Vector2i.ZERO:
			restantes.append(item.duplicate(true))
		elif st <= min_stage:
			expulsadas.append(item.duplicate(true))
		else:
			restantes.append(item.duplicate(true))

	if expulsadas.is_empty():
		return []

	# BFS safety from core: anything disconnected after decouple also drops cleanly
	var norm_rest: Array[Dictionary] = RocketSolverScript.normalize_parts(restantes, GameState.catalogo_piezas)
	var conn_res: Dictionary = RocketSolverScript.compute_connectivity(norm_rest, GameState.catalogo_piezas)
	var conn_set: Dictionary = {}
	for idx_c in conn_res.get("connected_indices", []):
		conn_set[int(idx_c)] = true
	var finales: Array[Dictionary] = []
	for i in range(norm_rest.size()):
		if conn_set.has(i):
			finales.append(norm_rest[i])
		else:
			expulsadas.append(norm_rest[i])

	var bodies := _eject_parts_as_debris(expulsadas, -global_transform.basis.y * 3.2)
	GameState.piezas_instaladas = finales
	GameState.telemetria["etapa_actual"] = min_stage + 1
	GameState.etapa_activada.emit(min_stage + 1)

	# Adjust remaining fuel proportion if decoupled tanks held fuel
	var cap_rest: float = 0.0
	for r2 in finales:
		var dp: Dictionary = GameState.catalogo_piezas.get(GameState.resolver_id_pieza(str(r2.get("id_pieza", ""))), {})
		cap_rest += float(dp.get("capacidad_comb", 0.0)) * float(r2.get("params", {}).get("fuel_fill", 1.0))
	GameState.telemetria["combustible_max"] = cap_rest
	GameState.telemetria["combustible"] = minf(float(GameState.telemetria.get("combustible", 0.0)), cap_rest)

	_construir_nave_desde_gamestate()
	if control_vuelo != null and control_vuelo.has_method("reconfigurar_etapas"):
		control_vuelo.reconfigurar_etapas()
	trigger_shake(0.28)
	if has_node("/root/AudioFX") and get_node("/root/AudioFX").has_method("play_fx"):
		get_node("/root/AudioFX").play_fx("stage_sep", -2.0)
	if has_node("/root/MissionLogBus"):
		get_node("/root/MissionLogBus").registrar("INFO", GameState.tr_es_en("Etapa %d separada (%d piezas expulsadas)." % [min_stage, expulsadas.size()], "Stage %d separated (%d parts jettisoned)." % [min_stage, expulsadas.size()]))
	return bodies


func desacoplar_submodulo(criterio: Callable, impulso_local: Vector3 = Vector3(0.0, 2.2, 0.0)) -> RigidBody3D:
	var expulsadas: Array[Dictionary] = []
	var finales: Array[Dictionary] = []
	for item in GameState.piezas_instaladas:
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		if gp != Vector2i.ZERO and criterio.is_valid() and bool(criterio.call(item)):
			expulsadas.append(item.duplicate(true))
		else:
			finales.append(item.duplicate(true))
	if expulsadas.is_empty():
		return null

	var impulso_world := (global_transform.basis * impulso_local)
	impulso_world.z = 0.0
	var bodies := _eject_parts_as_debris(expulsadas, impulso_world)
	GameState.piezas_instaladas = finales
	_construir_nave_desde_gamestate()
	if control_vuelo != null and control_vuelo.has_method("reconfigurar_etapas"):
		control_vuelo.reconfigurar_etapas()
	trigger_shake(0.20)
	if has_node("/root/AudioFX") and get_node("/root/AudioFX").has_method("play_fx"):
		get_node("/root/AudioFX").play_fx("stage_sep", -3.0)
	return bodies[0] if not bodies.is_empty() else null


func _eject_parts_as_debris(part_list: Array[Dictionary], impulse_vel: Vector3) -> Array[RigidBody3D]:
	var created: Array[RigidBody3D] = []
	if part_list.is_empty() or get_parent() == null:
		return created

	var rb := RigidBody3D.new()
	rb.name = "StageDebris_%d" % Time.get_ticks_msec()
	rb.axis_lock_linear_z = true
	rb.axis_lock_angular_x = true
	rb.axis_lock_angular_y = true
	rb.gravity_scale = gravity_scale
	rb.linear_damp = linear_damp
	rb.angular_damp = angular_damp
	rb.linear_velocity = linear_velocity + impulse_vel
	rb.angular_velocity = angular_velocity + Vector3(0.0, 0.0, _rng.randf_range(-0.45, 0.45))

	var total_m: float = 0.0
	for item in part_list:
		var id_p := GameState.resolver_id_pieza(str(item.get("id_pieza", "")))
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var rot_d: int = int(item.get("rot_deg", 0))
		var lp := Vector3(gp.x * GRID_SPACING, gp.y * GRID_SPACING, 0.0)
		var datos: Dictionary = GameState.catalogo_piezas.get(id_p, {})
		total_m += maxf(10.0, float(datos.get("masa", 60.0)))

		var vis: Node3D = PartMeshFactoryScript.create_part_visual_oriented(id_p, rot_d)
		vis.position = lp
		rb.add_child(vis)

		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.72, 0.72, 0.72)
		cs.shape = box
		cs.position = lp
		rb.add_child(cs)

	rb.mass = maxf(20.0, total_m)
	get_parent().add_child(rb)
	rb.add_collision_exception_with(self)
	rb.global_position = global_position
	rb.global_rotation = global_rotation
	created.append(rb)
	return created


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
	if pluma_principal != null and pluma_principal.visible:
		var min_eng_y := -1.0
		var eng_x := 0.0
		var eng_count := 0
		for item in GameState.piezas_instaladas:
			var id_p := GameState.resolver_id_pieza(str(item.get("id_pieza", "")))
			var dp: Dictionary = GameState.catalogo_piezas.get(id_p, {})
			if str(dp.get("tipo", "")) == "motor" and float(dp.get("empuje", 0.0)) > 0.0:
				var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
				var ly := gp.y * GRID_SPACING
				if eng_count == 0 or ly < min_eng_y:
					min_eng_y = ly
					eng_x = gp.x * GRID_SPACING
				eng_count += 1
		if eng_count > 0:
			pluma_principal.position = Vector3(eng_x, min_eng_y - 0.65, 0.0)
		if _pluma_main_mat != null:
			var flicker := 0.92 + 0.14 * sin(float(Time.get_ticks_msec()) * 0.04)
			var sc := (0.58 if modo_fino else clampf(0.55 + main_power * 0.55, 0.45, 1.2)) * flicker
			pluma_principal.scale = Vector3(sc * 0.9, sc, sc * 0.9)
			_pluma_main_mat.set_shader_parameter("intensity", clampf(0.8 + main_power * 1.0, 0.4, 2.0))

	if _pluma_rev != null:
		_pluma_rev.visible = rev_power > 0.05
	if _pluma_left != null:
		_pluma_left.visible = left_power > 0.05
	if _pluma_right != null:
		_pluma_right.visible = right_power > 0.05


func aplicar_masa_acoplamiento(extra_masa: float, offset_local: Vector2) -> void:
	_extra_masa = extra_masa
	_extra_com = offset_local
	recalcular_masa_y_com_en_vivo(
		float(GameState.telemetria.get("combustible", 0.0)),
		float(GameState.telemetria.get("combustible_max", 0.0))
	)


func obtener_velocidad_vector2() -> Vector2:
	return Vector2(linear_velocity.x, linear_velocity.y)


func obtener_integridad() -> float:
	if sistema_danos != null and "integridad_casco" in sistema_danos:
		return float(sistema_danos.integridad_casco)
	return 100.0
