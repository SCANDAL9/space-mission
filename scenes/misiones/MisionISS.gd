extends Node3D

## Mission 5: Ensamblaje ISS (Estación en Órbita - 0G).
## Manages zero-gravity orbital assembly across 3 sequential phases:
## energia -> habitacion -> laboratorio, validating < 0.5 m/s docking
## and updating station mass, center of mass, and rotational inertia.

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")

const SCENE_NAVE := "res://scenes/nave/NaveJugador.tscn"
const SCENE_HUD := "res://scenes/ui/HUD.tscn"

const MASA_BASE_ESTACION: float = 1200.0
const RADIO_CAPTURA_PUERTO: float = 1.45
const COOLDOWN_ACOPLAMIENTO: float = 0.65
const ANGULO_ALINEACION_MAX_DEG: float = 8.0
const ALTITUD_ORBITAL_KM: float = 408.0
const POSICION_INICIO_NAVE := Vector3(-7.2, 1.4, 0.0)

const FASES_CONFIG: Array[Dictionary] = [
	{
		"fase": "energia",
		"titulo": "Módulo de Energía",
		"pieza_id": "modulo_iss_energia",
		"puerto_pos": Vector3(0.0, 2.2, 0.0),
		"normal_salida": Vector3(0.0, 1.0, 0.0),
		"rotacion_modulo_deg": Vector3(0.0, 0.0, 0.0),
		"impulso_torque_base": 18.0
	},
	{
		"fase": "habitacion",
		"titulo": "Módulo de Habitación",
		"pieza_id": "modulo_iss_habitacion",
		"puerto_pos": Vector3(-2.6, 0.0, 0.0),
		"normal_salida": Vector3(-1.0, 0.0, 0.0),
		"rotacion_modulo_deg": Vector3(0.0, 0.0, 90.0),
		"impulso_torque_base": -26.0
	},
	{
		"fase": "laboratorio",
		"titulo": "Módulo de Laboratorio",
		"pieza_id": "modulo_iss_laboratorio",
		"puerto_pos": Vector3(2.6, 0.0, 0.0),
		"normal_salida": Vector3(1.0, 0.0, 0.0),
		"rotacion_modulo_deg": Vector3(0.0, 0.0, -90.0),
		"impulso_torque_base": 32.0
	}
]

@onready var tierra_nubes: MeshInstance3D = $TierraOrbita/NubesTierra
@onready var fallback_camera: Camera3D = $FallbackCamera

var estacion_body: RigidBody3D = null
var com_marker: MeshInstance3D = null
var jugador: Node3D = null
var hud_instance: Node = null

var fase_actual_idx: int = 0
var fases_completadas: Array[String] = []
var modulos_acoplados_info: Array[Dictionary] = []
var puertos_nodos: Array[Dictionary] = []

var mision_terminada: bool = false
var cooldown_dock_timer: float = 0.0
var telemetria_sync_timer: float = 0.0
var pulse_time: float = 0.0
var velocidad_limite_dock: float = 0.5
var _tip_aproximacion_mostrado: bool = false


func _ready() -> void:
	VisualFX.apply_world_environment(get_node_or_null("WorldEnvironment") as WorldEnvironment, "iss")
	_configurar_tierra_visual()
	_inicializar_gamestate()
	_crear_campo_estrellas()
	_construir_estacion_iss()
	OrbitalDepotScript.spawnear_depositos_en_mision(self, "iss")
	_instanciar_jugador()
	_instanciar_hud()
	_configurar_camara_respaldo()
	_actualizar_estado_puertos()

	if not GameState.mision_finalizada.is_connected(_on_mision_finalizada):
		GameState.mision_finalizada.connect(_on_mision_finalizada)

	GameState.emitir_alerta(
		GameState.tr_es_en(
			"Órbita ISS (0G): Alinea con el puerto iluminado y acopla a < %.2f m/s.",
			"ISS Orbit (0G): Align with lit port and dock below %.2f m/s."
		) % velocidad_limite_dock,
		"info"
	)


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "iss":
		GameState.configurar_mision("iss")

	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_iss()
		GameState.preparar_vuelo()
	elif GameState.telemetria.get("decisiones_log", []).is_empty():
		GameState.preparar_vuelo()

	var cfg: Dictionary = GameState.obtener_config_mision_actual()
	velocidad_limite_dock = float(cfg.get("velocidad_acoplamiento_max", 0.5))

	fase_actual_idx = 0
	fases_completadas.clear()
	modulos_acoplados_info.clear()

	GameState.iss_progreso["fase_actual"] = 0
	GameState.iss_progreso["fases_completadas"] = []
	GameState.iss_progreso["estacion_masa"] = MASA_BASE_ESTACION
	GameState.iss_progreso["estacion_centro_masa"] = Vector2.ZERO
	GameState.iss_progreso["distancia_puerto"] = 0.0
	GameState.iss_progreso["velocidad_relativa"] = 0.0
	GameState.telemetria["altitud"] = ALTITUD_ORBITAL_KM
	GameState.stats_actualizados.emit()


func _configurar_tierra_visual() -> void:
	var planeta := get_node_or_null("TierraOrbita/PlanetaTierra") as MeshInstance3D
	if planeta != null:
		planeta.material_override = VisualFX.make_earth_surface_material()
	if tierra_nubes != null:
		tierra_nubes.material_override = VisualFX.make_earth_clouds_material()
	var atmo := get_node_or_null("TierraOrbita/AtmosferaTierra") as MeshInstance3D
	if atmo != null:
		atmo.material_override = VisualFX.make_atmosphere_shell(Color(0.28, 0.72, 1.0), 2.6, 1.45)


func _crear_campo_estrellas() -> void:
	VisualFX.create_spherical_starfield(self, 900, 155.0, 4082026, true)


func _construir_estacion_iss() -> void:
	estacion_body = RigidBody3D.new()
	estacion_body.name = "EstacionISS"
	estacion_body.position = Vector3.ZERO
	estacion_body.mass = MASA_BASE_ESTACION
	estacion_body.gravity_scale = 0.0
	estacion_body.linear_damp = 0.08
	estacion_body.angular_damp = 0.12
	estacion_body.axis_lock_linear_z = true
	estacion_body.axis_lock_angular_x = true
	estacion_body.axis_lock_angular_y = true
	estacion_body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	estacion_body.center_of_mass = Vector3.ZERO
	estacion_body.add_to_group("estacion_iss")
	add_child(estacion_body)

	# Central hull collision (kept inside docking port offsets so ports remain reachable)
	var hull_col := CollisionShape3D.new()
	hull_col.name = "ColisionNucleoISS"
	var hull_box := BoxShape3D.new()
	hull_box.size = Vector3(2.1, 1.7, 1.1)
	hull_col.shape = hull_box
	estacion_body.add_child(hull_col)

	var visual_root := Node3D.new()
	visual_root.name = "VisualNucleoISS"
	estacion_body.add_child(visual_root)

	# Main horizontal pressurized core
	var core_tube := MeshInstance3D.new()
	var tube_mesh := CylinderMesh.new()
	tube_mesh.top_radius = 0.44
	tube_mesh.bottom_radius = 0.44
	tube_mesh.height = 3.5
	core_tube.mesh = tube_mesh
	core_tube.rotation_degrees.z = 90.0
	core_tube.material_override = VisualFX.make_ceramic_material(Color(0.86, 0.89, 0.93))
	visual_root.add_child(core_tube)

	# Vertical docking hub
	var vertical_hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.38
	hub_mesh.bottom_radius = 0.38
	hub_mesh.height = 2.8
	vertical_hub.mesh = hub_mesh
	vertical_hub.material_override = VisualFX.make_titanium_material(Color(0.72, 0.78, 0.86))
	visual_root.add_child(vertical_hub)

	# Gold/copper truss ring & cupola detail + dorsal solar truss array (kept clear behind Z=-0.78 so docking ports stay unobstructed)
	var truss_ring := MeshInstance3D.new()
	var truss_box := BoxMesh.new()
	truss_box.size = Vector3(1.22, 0.96, 0.96)
	truss_ring.mesh = truss_box
	truss_ring.material_override = VisualFX.make_gold_mli_material()
	visual_root.add_child(truss_ring)

	var dorsal_truss := MeshInstance3D.new()
	var dt_mesh := BoxMesh.new()
	dt_mesh.size = Vector3(6.8, 0.18, 0.22)
	dorsal_truss.mesh = dt_mesh
	dorsal_truss.position = Vector3(0.0, 0.0, -0.82)
	dorsal_truss.material_override = VisualFX.make_titanium_material(Color(0.36, 0.42, 0.50))
	visual_root.add_child(dorsal_truss)

	var mat_iss_solar := VisualFX.make_solar_panel_material()
	for wing_x in [-2.75, 2.75]:
		for wing_y in [-1.35, 1.35]:
			var wing := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(1.45, 2.15, 0.04)
			wing.mesh = wm
			wing.position = Vector3(wing_x, wing_y, -0.82)
			wing.material_override = mat_iss_solar
			visual_root.add_child(wing)
		var mast := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = 0.05
		mm.bottom_radius = 0.05
		mm.height = 4.6
		mast.mesh = mm
		mast.position = Vector3(wing_x, 0.0, -0.82)
		mast.material_override = VisualFX.make_gold_mli_material()
		visual_root.add_child(mast)

	var cupola := MeshInstance3D.new()
	var cupola_mesh := SphereMesh.new()
	cupola_mesh.radius = 0.28
	cupola_mesh.height = 0.36
	cupola.mesh = cupola_mesh
	cupola.position = Vector3(0.0, -0.52, 0.36)
	cupola.material_override = PartMeshFactoryScript.make_material(
		Color(0.28, 0.72, 0.95),
		0.25,
		0.15,
		Color(0.18, 0.65, 0.95),
		0.85
	)
	visual_root.add_child(cupola)

	# Visual Center-of-Mass marker on station
	com_marker = MeshInstance3D.new()
	com_marker.name = "CentroMasaMarker"
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.12
	marker_mesh.height = 0.24
	com_marker.mesh = marker_mesh
	com_marker.position = Vector3(0.0, 0.0, 0.58)
	com_marker.material_override = PartMeshFactoryScript.make_material(
		Color(1.0, 0.75, 0.2),
		0.2,
		0.2,
		Color(1.0, 0.65, 0.15),
		1.4
	)
	estacion_body.add_child(com_marker)

	# Create the 3 sequential docking ports
	puertos_nodos.clear()
	for idx in range(FASES_CONFIG.size()):
		var cfg: Dictionary = FASES_CONFIG[idx]
		var puerto := _crear_puerto_acoplamiento(idx, cfg)
		estacion_body.add_child(puerto["root"])
		puertos_nodos.append(puerto)


func _crear_puerto_acoplamiento(idx: int, cfg: Dictionary) -> Dictionary:
	var fase: String = str(cfg["fase"])
	var pos: Vector3 = cfg["puerto_pos"]
	var normal: Vector3 = cfg["normal_salida"]

	var root := Node3D.new()
	root.name = "Puerto_%d_%s" % [idx, fase]
	root.position = pos

	# Docking collar attached cleanly to station side
	var collar := MeshInstance3D.new()
	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.34
	collar_mesh.bottom_radius = 0.42
	collar_mesh.height = 0.55
	collar.mesh = collar_mesh
	collar.position = -normal * 0.62
	if absf(normal.x) > 0.5:
		collar.rotation_degrees.z = -90.0 if normal.x > 0.0 else 90.0
	collar.material_override = PartMeshFactoryScript.make_material(Color(0.6, 0.66, 0.74), 0.75, 0.3)
	root.add_child(collar)

	# Glowing docking alignment ring
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.46
	ring_mesh.outer_radius = 0.56
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 12

	var ring_mat := PartMeshFactoryScript.make_material(
		Color(0.2, 0.95, 0.75),
		0.2,
		0.25,
		Color(0.15, 0.95, 0.75),
		1.8
	)

	var ring := MeshInstance3D.new()
	ring.name = "AnilloGuia"
	ring.mesh = ring_mesh
	ring.material_override = ring_mat
	if absf(normal.x) > 0.5:
		ring.rotation_degrees.z = 90.0
	root.add_child(ring)

	# Short translucent docking alignment reticle tick
	var guia := MeshInstance3D.new()
	guia.name = "GuiaAlineacion"
	var guia_mesh := CylinderMesh.new()
	guia_mesh.top_radius = 0.015
	guia_mesh.bottom_radius = 0.015
	guia_mesh.height = 0.52
	guia.mesh = guia_mesh
	guia.position = normal * 0.28
	if absf(normal.x) > 0.5:
		guia.rotation_degrees.z = 90.0
	var guia_mat := StandardMaterial3D.new()
	guia_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	guia_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guia_mat.albedo_color = Color(0.28, 0.92, 0.82, 0.35)
	guia.material_override = guia_mat
	root.add_child(guia)

	# Glowing center beacon
	var beacon := MeshInstance3D.new()
	beacon.name = "FaroPuerto"
	var orb := SphereMesh.new()
	orb.radius = 0.14
	orb.height = 0.28
	beacon.mesh = orb
	beacon.material_override = ring_mat
	root.add_child(beacon)

	# Trigger Area3D
	var area := Area3D.new()
	area.name = "ZonaAcoplamiento"
	area.monitoring = false
	area.monitorable = true

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIO_CAPTURA_PUERTO
	col.shape = sphere
	area.add_child(col)
	root.add_child(area)

	area.body_entered.connect(_on_puerto_body_entered.bind(idx))

	# Holder for the docked 3D module once assembled
	var module_mount := Node3D.new()
	module_mount.name = "ModuloMontado"
	root.add_child(module_mount)

	return {
		"idx": idx,
		"fase": fase,
		"root": root,
		"area": area,
		"ring": ring,
		"beacon": beacon,
		"guia": guia,
		"material": ring_mat,
		"module_mount": module_mount,
		"normal_salida": normal
	}


func _instanciar_jugador() -> void:
	if not ResourceLoader.exists(SCENE_NAVE):
		push_warning("MisionISS: No se encontró %s; ejecutando entorno orbital sin nave de jugador." % SCENE_NAVE)
		return

	var packed := load(SCENE_NAVE) as PackedScene
	if packed == null:
		push_warning("MisionISS: Error al cargar %s." % SCENE_NAVE)
		return

	var inst := packed.instantiate()
	if not (inst is Node3D):
		push_warning("MisionISS: %s no es un Node3D." % SCENE_NAVE)
		inst.queue_free()
		return

	jugador = inst as Node3D
	jugador.position = POSICION_INICIO_NAVE
	if not jugador.is_in_group("jugador"):
		jugador.add_to_group("jugador")

	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		rb.gravity_scale = 0.0
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.axis_lock_linear_z = true
		rb.axis_lock_angular_x = true
		rb.axis_lock_angular_y = true

	add_child(jugador)
	if jugador.has_method("set_camera_framing"):
		jugador.set_camera_framing(Vector3(3.0, 0.4, 19.0), Vector3(3.0, 0.2, 0.0), 48.0)


func _instanciar_hud() -> void:
	if not ResourceLoader.exists(SCENE_HUD):
		return

	var packed := load(SCENE_HUD) as PackedScene
	if packed == null:
		return

	hud_instance = packed.instantiate()
	add_child(hud_instance)


func _configurar_camara_respaldo() -> void:
	if fallback_camera == null:
		return
	var viewport_cam := get_viewport().get_camera_3d()
	if viewport_cam != null and viewport_cam != fallback_camera:
		fallback_camera.current = false
	else:
		fallback_camera.current = true


func _physics_process(delta: float) -> void:
	if cooldown_dock_timer > 0.0:
		cooldown_dock_timer = maxf(0.0, cooldown_dock_timer - delta)

	# Keep ISS station anchored near orbital origin while allowing free Z-axis spin/tilt
	if estacion_body != null:
		var pos_error := -estacion_body.position
		pos_error.z = 0.0
		if pos_error.length() > 0.001:
			estacion_body.apply_central_force(pos_error * estacion_body.mass * 4.0)

	# Subtle cloud rotation on background Earth
	if tierra_nubes != null:
		tierra_nubes.rotate_y(delta * 0.025)

	pulse_time += delta
	_actualizar_animacion_puerto_activo()

	if mision_terminada or jugador == null:
		return

	# Ensure player stays in 0G
	if jugador is RigidBody3D and (jugador as RigidBody3D).gravity_scale != 0.0:
		(jugador as RigidBody3D).gravity_scale = 0.0

	# Micro-deriva orbital realista y giroscopio CMG suave en la Estación ISS
	if estacion_body != null:
		var drift_force := Vector3(cos(pulse_time * 0.42) * 18.0, sin(pulse_time * 0.31) * 12.0, 0.0)
		var recenter := -estacion_body.global_position * 140.0 - estacion_body.linear_velocity * 85.0
		recenter.z = 0.0
		estacion_body.apply_central_force(drift_force + recenter)
		var ang_err := wrapf(-estacion_body.rotation.z, -PI, PI)
		estacion_body.apply_torque(Vector3(0.0, 0.0, ang_err * 950.0 - estacion_body.angular_velocity.z * 320.0))

	_actualizar_telemetria_orbital(delta)

	# Continuous proximity check as backup to Area3D body_entered
	if cooldown_dock_timer <= 0.0 and fase_actual_idx < FASES_CONFIG.size():
		var dist := jugador.global_position.distance_to(get_active_port_position())
		if dist <= RADIO_CAPTURA_PUERTO:
			attempt_dock_check()


func _actualizar_animacion_puerto_activo() -> void:
	if fase_actual_idx >= puertos_nodos.size():
		return
	var puerto: Dictionary = puertos_nodos[fase_actual_idx]
	var ring: MeshInstance3D = puerto["ring"]
	var beacon: MeshInstance3D = puerto["beacon"]
	var mat: StandardMaterial3D = puerto["material"]

	var pulse := 1.0 + 0.14 * sin(pulse_time * 4.5)
	ring.scale = Vector3.ONE * pulse
	beacon.scale = Vector3.ONE * (0.9 + 0.25 * sin(pulse_time * 6.0))

	var rel_speed := _obtener_velocidad_jugador()
	if rel_speed >= velocidad_limite_dock and float(GameState.iss_progreso.get("distancia_puerto", 99.0)) < 4.5:
		mat.albedo_color = Color(1.0, 0.35, 0.2)
		mat.emission = Color(1.0, 0.25, 0.12)
	else:
		mat.albedo_color = Color(0.2, 0.95, 0.75)
		mat.emission = Color(0.15, 0.95, 0.75)


func _actualizar_telemetria_orbital(delta: float) -> void:
	var rel_speed := _obtener_velocidad_jugador()
	var dist := 0.0
	var dir_2d := Vector2.RIGHT
	if fase_actual_idx < FASES_CONFIG.size():
		var port_pos := get_active_port_position()
		dist = jugador.global_position.distance_to(port_pos)
		var delta_vec := Vector2(port_pos.x - jugador.global_position.x, port_pos.y - jugador.global_position.y)
		if delta_vec.length() > 0.01:
			dir_2d = delta_vec.normalized()

	GameState.iss_progreso["fase_actual"] = fase_actual_idx
	GameState.iss_progreso["distancia_puerto"] = dist
	GameState.iss_progreso["velocidad_relativa"] = rel_speed
	GameState.iss_progreso["puerto_direccion"] = dir_2d
	GameState.telemetria["altitud"] = ALTITUD_ORBITAL_KM + (jugador.global_position.y * 0.1)

	if not _tip_aproximacion_mostrado and dist < 3.6 and not bool(GameState.iss_progreso.get("modo_fino_activo", false)) and rel_speed >= velocidad_limite_dock:
		_tip_aproximacion_mostrado = true
		var hay_mando := not Input.get_connected_joypads().is_empty()
		var tecla_fino := "Shift / □" if hay_mando else "Shift"
		var tecla_freno := GameState.tr_es_en("Espacio / ✕", "Space / ✕") if hay_mando else GameState.tr_es_en("Espacio", "Space")
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"Cerca del puerto: activa RCS Fino [%s] y frena con [%s] a < %.2f m/s.",
				"Near port: enable Fine RCS [%s] and brake with [%s] below %.2f m/s."
			) % [tecla_fino, tecla_freno, velocidad_limite_dock],
			"warning"
		)

	telemetria_sync_timer += delta
	if telemetria_sync_timer >= 0.1:
		telemetria_sync_timer = 0.0
		GameState.stats_actualizados.emit()


func _obtener_velocidad_jugador() -> float:
	if jugador == null:
		return 0.0
	if jugador is RigidBody3D:
		var v_nav := (jugador as RigidBody3D).linear_velocity
		var v_est := estacion_body.linear_velocity if estacion_body != null else Vector3.ZERO
		return Vector2(v_nav.x - v_est.x, v_nav.y - v_est.y).length()
	return 0.0


func _actualizar_estado_puertos() -> void:
	for i in range(puertos_nodos.size()):
		var puerto: Dictionary = puertos_nodos[i]
		var area: Area3D = puerto["area"]
		var ring: MeshInstance3D = puerto["ring"]
		var beacon: MeshInstance3D = puerto["beacon"]
		var fase: String = str(puerto["fase"])

		var completado := fases_completadas.has(fase)
		var activo := (i == fase_actual_idx) and not completado and not mision_terminada

		area.set_deferred("monitoring", activo)
		ring.visible = activo
		beacon.visible = activo
		var guia: MeshInstance3D = puerto.get("guia")
		if guia != null:
			guia.visible = activo


func _on_puerto_body_entered(body: Node3D, port_idx: int) -> void:
	if mision_terminada or cooldown_dock_timer > 0.0:
		return
	if port_idx != fase_actual_idx:
		return
	if body != jugador and not body.is_in_group("jugador"):
		return
	attempt_dock_check()


## Public inspection method for tests and mission logic.
func get_active_port_position() -> Vector3:
	if fase_actual_idx < 0 or fase_actual_idx >= puertos_nodos.size():
		return estacion_body.global_position if estacion_body != null else Vector3.ZERO
	var puerto: Dictionary = puertos_nodos[fase_actual_idx]
	var root: Node3D = puerto["root"]
	return root.global_position


## Public inspection method returning the current phase identifier.
func get_active_phase_name() -> String:
	if fase_actual_idx < 0 or fase_actual_idx >= FASES_CONFIG.size():
		return "completada"
	return str(FASES_CONFIG[fase_actual_idx]["fase"])


## Evaluates docking against the currently active ISS port.
## Returns a status dictionary for callers/tests.
func attempt_dock_check() -> Dictionary:
	if mision_terminada or fase_actual_idx >= FASES_CONFIG.size() or jugador == null:
		return {"attempted": false, "success": false, "rel_speed": 0.0, "fase": get_active_phase_name()}

	var port_pos := get_active_port_position()
	var dist := jugador.global_position.distance_to(port_pos)
	if dist > RADIO_CAPTURA_PUERTO + 0.25:
		return {"attempted": false, "success": false, "rel_speed": _obtener_velocidad_jugador(), "fase": get_active_phase_name()}

	var cfg: Dictionary = FASES_CONFIG[fase_actual_idx]
	var puerto: Dictionary = puertos_nodos[fase_actual_idx]
	var fase: String = str(cfg["fase"])
	var pieza_id: String = str(cfg["pieza_id"])
	var rel_speed := _obtener_velocidad_jugador()

	GameState.iss_progreso["distancia_puerto"] = dist
	GameState.iss_progreso["velocidad_relativa"] = rel_speed

	cooldown_dock_timer = COOLDOWN_ACOPLAMIENTO

	if not _jugador_tiene_modulo_en_puerto(pieza_id):
		var msg_mod := GameState.tr_es_en(
			"Rechazado en '%s': falta '%s' montado sobre puerto de acople/desacoplador.",
			"Rejected at '%s': missing '%s' mounted on a docking port/decoupler."
		) % [fase, pieza_id]
		GameState.emitir_alerta(msg_mod, "warning")
		GameState.registrar_decision(msg_mod)
		_separar_jugador_suavemente(puerto)
		return {"attempted": true, "success": false, "rel_speed": rel_speed, "fase": fase, "reason": "missing_module"}

	var align_res := _evaluar_alineacion_axial(puerto)
	if not bool(align_res["ok"]):
		var ang_deg := float(align_res["angle_deg"])
		var msg_align := GameState.tr_es_en(
			"Desalineación axial (%.1f° > %.0f° o cara opuesta): alinea la nave frente al puerto '%s'.",
			"Axial misalignment (%.1f° > %.0f° or wrong port side): align spacecraft facing port '%s'."
		) % [ang_deg, ANGULO_ALINEACION_MAX_DEG, fase]
		GameState.emitir_alerta(msg_align, "warning")
		GameState.registrar_decision(msg_align)
		_rebote_suave_puerto(puerto, maxf(rel_speed, 0.7))
		return {"attempted": true, "success": false, "rel_speed": rel_speed, "fase": fase, "reason": "misaligned", "angle_deg": ang_deg}

	if rel_speed < velocidad_limite_dock:
		_completar_fase_acoplamiento(cfg, rel_speed)
		return {"attempted": true, "success": true, "rel_speed": rel_speed, "fase": fase}

	_procesar_exceso_velocidad(cfg, rel_speed)
	return {"attempted": true, "success": false, "rel_speed": rel_speed, "fase": fase, "reason": "overspeed"}


func _completar_fase_acoplamiento(cfg: Dictionary, rel_speed: float) -> void:
	var fase: String = str(cfg["fase"])
	var titulo: String = str(cfg["titulo"])
	var pieza_id: String = str(cfg["pieza_id"])
	var puerto: Dictionary = puertos_nodos[fase_actual_idx]

	# 1. Visually attach 3D ISS module flush onto the station port
	var module_mount: Node3D = puerto["module_mount"]
	var module_visual := PartMeshFactoryScript.create_part_visual(pieza_id)
	module_visual.scale = Vector3.ONE * 1.35
	module_visual.rotation_degrees = cfg["rotacion_modulo_deg"]
	module_visual.position = -Vector3(cfg["normal_salida"]) * 0.18
	module_mount.add_child(module_visual)

	# 2. Update station mass, center of mass, and apply spin/tilt impulse
	var datos_pieza: Dictionary = GameState.catalogo_piezas.get(pieza_id, {})
	var masa_modulo: float = float(datos_pieza.get("masa", 400.0))
	var puerto_local_pos: Vector3 = cfg["puerto_pos"]

	modulos_acoplados_info.append({
		"fase": fase,
		"masa": masa_modulo,
		"pos": Vector2(puerto_local_pos.x, puerto_local_pos.y)
	})

	var masa_total_estacion := MASA_BASE_ESTACION
	var momento_total := Vector2.ZERO
	for mod in modulos_acoplados_info:
		var m := float(mod["masa"])
		var p: Vector2 = mod["pos"]
		masa_total_estacion += m
		momento_total += p * m

	var nuevo_com := momento_total / masa_total_estacion
	GameState.iss_progreso["estacion_masa"] = masa_total_estacion
	GameState.iss_progreso["estacion_centro_masa"] = nuevo_com

	if estacion_body != null:
		estacion_body.mass = masa_total_estacion
		estacion_body.center_of_mass = Vector3(nuevo_com.x, nuevo_com.y, 0.0)
		var torque_z: float = float(cfg["impulso_torque_base"]) + (rel_speed * 25.0)
		estacion_body.apply_torque_impulse(Vector3(0.0, 0.0, torque_z))

	if com_marker != null:
		com_marker.position = Vector3(nuevo_com.x, nuevo_com.y, 0.58)

	# 3. Physically decouple carried ISS module from player spacecraft (no spare fallback)
	var masa_antes: float = (jugador as RigidBody3D).mass if jugador is RigidBody3D else 0.0
	if jugador != null and jugador.has_method("desacoplar_submodulo"):
		var detached_flag := [false]
		var deb: Variant = jugador.desacoplar_submodulo(func(item: Dictionary) -> bool:
			if detached_flag[0]:
				return false
			if str(item.get("id_pieza", "")) == pieza_id:
				detached_flag[0] = true
				return true
			return false
		, Vector3.ZERO)
		if deb != null and is_instance_valid(deb):
			deb.queue_free()
	var masa_despues: float = (jugador as RigidBody3D).mass if jugador is RigidBody3D else masa_antes
	if has_node("/root/AudioFX"):
		get_node("/root/AudioFX").play_fx("latch_iss", 0.0)

	var ciencia_base := int(datos_pieza.get("ciencia", 40))
	var ciencia_ganada := ciencia_base + 30
	GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + ciencia_ganada
	GameState.registrar_decision(
		GameState.tr_es_en(
			"Fase %d (%s) acoplada a %.2f m/s y desacoplada del puerto (masa nave %.0f->%.0f kg, +%d Ciencia). ISS: %.0f kg, CoM: (%.2f, %.2f).",
			"Phase %d (%s) docked at %.2f m/s and detached from port (ship %.0f->%.0f kg, +%d Science). ISS: %.0f kg, CoM: (%.2f, %.2f)."
		) % [fase_actual_idx + 1, titulo, rel_speed, masa_antes, masa_despues, ciencia_ganada, masa_total_estacion, nuevo_com.x, nuevo_com.y]
	)

	# 4. Record completion and advance phase
	fases_completadas.append(fase)
	GameState.iss_progreso["fases_completadas"] = fases_completadas.duplicate()
	fase_actual_idx += 1
	GameState.iss_progreso["fase_actual"] = fase_actual_idx

	# Gently separate player outside the newly attached module for next approach
	_separar_jugador_suavemente(puerto)
	_actualizar_estado_puertos()

	GameState.emitir_alerta(GameState.tr_es_en("¡Módulo %s acoplado con precisión!", "Module %s docked accurately!") % fase, "info")
	GameState.stats_actualizados.emit()

	# 5. Finish mission when all 3 phases complete
	if fase_actual_idx >= FASES_CONFIG.size():
		_finalizar_ensamblaje_exitoso(masa_total_estacion, nuevo_com)


func _procesar_exceso_velocidad(cfg: Dictionary, rel_speed: float) -> void:
	var fase: String = str(cfg["fase"])
	var puerto: Dictionary = puertos_nodos[fase_actual_idx]

	GameState.emitir_alerta(
		GameState.tr_es_en(
			"¡Velocidad excesiva (%.2f m/s)! Límite de acoplamiento: %.2f m/s.",
			"Excessive speed (%.2f m/s)! Docking limit: %.2f m/s."
		) % [rel_speed, velocidad_limite_dock],
		"danger"
	)
	GameState.registrar_decision(
		GameState.tr_es_en(
			"Intento de acoplamiento brusco en fase '%s' a %.2f m/s (límite %.2f m/s): rebote orbital y daño estructural.",
			"Hard docking attempt in phase '%s' at %.2f m/s (limit %.2f m/s): orbital bounce and structural damage."
		) % [fase, rel_speed, velocidad_limite_dock]
	)

	_aplicar_dano_acoplamiento(rel_speed)

	# Gently bounce ship away along outward port normal so player can retry
	if not mision_terminada and jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		var normal_mundo := _obtener_normal_mundo_puerto(puerto)
		var bounce_speed := clampf(rel_speed * 0.55, 1.0, 2.5)
		rb.linear_velocity = normal_mundo * bounce_speed
		rb.global_position = get_active_port_position() + normal_mundo * (RADIO_CAPTURA_PUERTO + 0.55)


func _aplicar_dano_acoplamiento(rel_speed: float) -> void:
	if jugador == null:
		return
	var mensaje := GameState.tr_es_en("Acoplamiento ISS excedió %.2f m/s", "ISS docking exceeded %.2f m/s") % velocidad_limite_dock
	var sistema_danos := jugador.get_node_or_null("SistemaDanos")
	if sistema_danos != null and sistema_danos.has_method("evaluar_impacto"):
		_llamar_evaluar_impacto(sistema_danos, rel_speed, mensaje)
	elif jugador.has_method("evaluar_impacto"):
		_llamar_evaluar_impacto(jugador, rel_speed, mensaje)


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if mision_terminada or nave == null or fase_actual_idx >= puertos_nodos.size():
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": true}
	var puerto: Dictionary = puertos_nodos[fase_actual_idx]
	var puerto_pos := get_active_port_position()
	var normal := _obtener_normal_mundo_puerto(puerto)
	var nave2 := Vector2(nave.global_position.x, nave.global_position.y)
	var puerto2 := Vector2(puerto_pos.x, puerto_pos.y)
	var normal2 := Vector2(normal.x, normal.y).normalized()
	var est2 := Vector2(estacion_body.global_position.x, estacion_body.global_position.y) if estacion_body != null else Vector2.ZERO
	var speed_now := Vector2(nave.linear_velocity.x, nave.linear_velocity.y).length()

	var standoff := puerto2 + normal2 * 2.15
	var u_ship := (nave2 - est2).normalized() if nave2.distance_to(est2) > 0.1 else Vector2(-1.0, 0.0)
	var u_port := normal2 if normal2.length_squared() > 0.01 else (puerto2 - est2).normalized()
	var align := u_ship.dot(u_port)

	var rel_puerto := nave2 - puerto2
	var axial := rel_puerto.dot(normal2)
	var lateral := absf(rel_puerto.dot(Vector2(-normal2.y, normal2.x)))
	var in_dock_cone := axial >= 1.2 and axial <= 2.75 and lateral <= 0.65

	var fine := false
	var brake := false
	var vel_deseada := Vector2.ZERO
	var v_est := Vector2(estacion_body.linear_velocity.x, estacion_body.linear_velocity.y) if estacion_body != null else Vector2.ZERO
	var rot_est := estacion_body.rotation.z if estacion_body != null else 0.0
	var rel_speed_now := (Vector2(nave.linear_velocity.x, nave.linear_velocity.y) - v_est).length()
	if in_dock_cone and rel_speed_now <= 0.42:
		# Aproximación final controlada (< 0.50 m/s) una vez alineada y frenada fuera del anillo
		fine = true
		var to_port := puerto2 - nave2
		vel_deseada = (to_port.normalized() * 0.36 if to_port.length() > 0.02 else Vector2.ZERO) + v_est
	elif in_dock_cone and rel_speed_now > 0.42:
		# Frena a máxima autoridad RCS dentro del corredor antes de entrar al anillo
		fine = false
		brake = true
		vel_deseada = v_est
	elif align < 0.65 and nave2.distance_to(puerto2) > 2.6:
		# Rodea la estación por órbita segura (R = 4.8 m) sin cruzar módulos ni paneles
		var cross := u_ship.x * u_port.y - u_ship.y * u_port.x
		var arc_sign := 1.0 if cross >= 0.0 else -1.0
		var ang_step := atan2(u_ship.y, u_ship.x) + arc_sign * 0.75
		var target_pt := est2 + Vector2(cos(ang_step), sin(ang_step)) * 4.8
		var to_arc := target_pt - nave2
		vel_deseada = (to_arc.normalized() * clampf(to_arc.length() * 1.25, 1.8, 4.4) if to_arc.length() > 0.02 else Vector2.ZERO) + v_est
	else:
		# Posicionamiento en el punto exterior (2.15 m) antes de entrar
		var to_standoff := standoff - nave2
		var d := to_standoff.length()
		fine = d < 0.45 and rel_speed_now <= 0.42
		brake = d < 0.45 and rel_speed_now > 0.42
		var max_v := clampf(d * 0.95, 0.25, 3.8)
		vel_deseada = (to_standoff.normalized() * max_v if d > 0.05 else Vector2.ZERO) + v_est

	return ControlVueloScript.calcular_autopiloto_velocidad(nave, vel_deseada, rot_est, fine, brake, 0.0)


func _llamar_evaluar_impacto(target: Object, rel_speed: float, mensaje: String) -> void:
	for m in target.get_method_list():
		if str(m.get("name", "")) == "evaluar_impacto":
			var args: Array = m.get("args", [])
			if args.size() >= 2:
				target.call("evaluar_impacto", rel_speed, mensaje)
			else:
				target.call("evaluar_impacto", rel_speed)
			return


func _separar_jugador_suavemente(puerto: Dictionary) -> void:
	if jugador == null:
		return
	var normal_mundo := _obtener_normal_mundo_puerto(puerto)
	var puerto_root: Node3D = puerto["root"]
	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
	jugador.global_position = puerto_root.global_position + normal_mundo * 1.9


func _obtener_normal_mundo_puerto(puerto: Dictionary) -> Vector3:
	var local_normal: Vector3 = puerto["normal_salida"]
	if estacion_body != null:
		return (estacion_body.global_transform.basis * local_normal).normalized()
	return local_normal.normalized()


func _jugador_equipo_pieza(pieza_id: String) -> bool:
	for item in GameState.piezas_instaladas:
		if item is Dictionary and str(item.get("id_pieza", "")) == pieza_id:
			return true
	return false


func _jugador_tiene_modulo_en_puerto(pieza_id: String) -> bool:
	var puerto_posiciones := {}
	for item in GameState.piezas_instaladas:
		if not (item is Dictionary):
			continue
		var pid := str(item.get("id_pieza", ""))
		if pid in ["puerto_acople", "puerto_transferencia", "desacoplador_axial", "desacoplador_radial"]:
			puerto_posiciones[item.get("grid_pos", Vector2i.ZERO)] = true
	for item in GameState.piezas_instaladas:
		if not (item is Dictionary) or str(item.get("id_pieza", "")) != pieza_id:
			continue
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if puerto_posiciones.has(gp + d):
				return true
	return false


func _evaluar_alineacion_axial(puerto: Dictionary) -> Dictionary:
	if jugador == null:
		return {"ok": false, "angle_deg": 90.0}
	var port_pos := get_active_port_position()
	var n3 := _obtener_normal_mundo_puerto(puerto)
	var n2 := Vector2(n3.x, n3.y).normalized()
	var rel := Vector2(jugador.global_position.x - port_pos.x, jugador.global_position.y - port_pos.y)
	var axial := rel.dot(n2)
	if axial < -0.35:
		return {"ok": false, "angle_deg": 180.0}
	var up3 := jugador.global_transform.basis.y
	var right3 := jugador.global_transform.basis.x
	var up2 := Vector2(up3.x, up3.y).normalized()
	var right2 := Vector2(right3.x, right3.y).normalized()
	var best_dot := maxf(absf(up2.dot(n2)), absf(right2.dot(n2)))
	var angle_deg := rad_to_deg(acos(clampf(best_dot, -1.0, 1.0)))
	return {"ok": angle_deg <= ANGULO_ALINEACION_MAX_DEG, "angle_deg": angle_deg}


func _rebote_suave_puerto(puerto: Dictionary, rel_speed: float) -> void:
	if mision_terminada or not (jugador is RigidBody3D):
		return
	var rb := jugador as RigidBody3D
	var normal_mundo := _obtener_normal_mundo_puerto(puerto)
	var bounce_speed := clampf(rel_speed * 0.45, 0.55, 1.8)
	rb.linear_velocity = normal_mundo * bounce_speed
	rb.global_position = get_active_port_position() + normal_mundo * (RADIO_CAPTURA_PUERTO + 0.55)


func _finalizar_ensamblaje_exitoso(masa_estacion: float, com_estacion: Vector2) -> void:
	mision_terminada = true
	var bonus_final := 100
	GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + bonus_final
	GameState.registrar_decision(
		GameState.tr_es_en(
			"Ensamblaje ISS completado en 0G (3/3 fases). Masa final estación: %.0f kg | Centro de masa: (%.2f, %.2f) | Bonus +%d Ciencia.",
			"ISS Assembly completed in 0G (3/3 phases). Final station mass: %.0f kg | Center of Mass: (%.2f, %.2f) | Bonus +%d Science."
		) % [masa_estacion, com_estacion.x, com_estacion.y, bonus_final]
	)
	GameState.finalizar_mision(true, {
		"motivo": GameState.tr_es_en("Estación ISS ensamblada con éxito en 0G.", "ISS Station assembled successfully in 0G."),
		"fases_completadas": fases_completadas.size(),
		"estacion_masa": masa_estacion,
		"estacion_centro_masa": com_estacion
	})


func _on_mision_finalizada(exito: bool, resumen: Dictionary) -> void:
	mision_terminada = true
	_actualizar_estado_puertos()
	if hud_instance != null and hud_instance.has_method("mostrar_banner_resultado"):
		hud_instance.mostrar_banner_resultado(exito, str(resumen.get("motivo", "")))
	if not is_inside_tree():
		return

	var delay := 0.25 if DisplayServer.get_name() == "headless" else 1.2
	var timer := get_tree().create_timer(delay)
	await timer.timeout
	if not is_inside_tree():
		return
	if ResourceLoader.exists(GameState.SCENE_REPORTE):
		AudioFX.transition_to_scene(GameState.SCENE_REPORTE)
