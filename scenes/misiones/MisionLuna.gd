extends Node3D

## Mission 1: Alunizaje Clásico (Cara visible de la Luna).
## Constant lunar gravity (1.62 m/s^2), zero atmosphere, and controlled touchdown
## validation (< 5.0 m/s with landing gear, or < 2.5 m/s without gear).

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")

const SCENE_NAVE := "res://scenes/nave/NaveJugador.tscn"
const SCENE_HUD := "res://scenes/ui/HUD.tscn"

const GRAVEDAD_LUNAR: float = 1.62
const RADIO_ZONA_SEGURA: float = 3.6
const VELOCIDAD_MAX_CON_PATAS: float = 5.0
const VELOCIDAD_MAX_SIN_PATAS: float = 2.5
const INCLINACION_MAX_RAD: float = 0.45
const TIEMPO_ESTABILIZACION: float = 0.5
const POSICION_INICIO_NAVE := Vector3(-3.2, 14.5, 0.0)

@onready var superficie_lunar: StaticBody3D = $SuperficieLunar
@onready var fallback_camera: Camera3D = $FallbackCamera

var jugador: Node3D = null
var hud_instance: Node = null
var pad_mat: StandardMaterial3D = null
var beacon_mats: Array[StandardMaterial3D] = []

var mision_terminada: bool = false
var _altura_piezas_bajas: float = -1.27
var _vel_previa_frame: Vector2 = Vector2.ZERO
var _tiempo_en_suelo_estable: float = 0.0
var _cooldown_impacto: float = 0.0
var _telemetria_sync_timer: float = 0.0
var _pulse_time: float = 0.0


func _ready() -> void:
	_inicializar_gamestate()
	_crear_campo_estrellas()
	_construir_terreno_y_pad()
	_instanciar_jugador()
	_instanciar_hud()
	_configurar_camara_respaldo()

	if not GameState.mision_finalizada.is_connected(_on_mision_finalizada):
		GameState.mision_finalizada.connect(_on_mision_finalizada)

	var limite := _obtener_limite_alunizaje()
	GameState.emitir_alerta(
		GameState.tr_es_en(
			"Descenso Lunar (1.62 m/s²): Aterriza en la plataforma iluminada a < %.1f m/s.",
			"Lunar Descent (1.62 m/s²): Land on the illuminated pad below %.1f m/s."
		) % limite,
		"info"
	)


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "luna":
		GameState.configurar_mision("luna")

	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_luna()
		GameState.preparar_vuelo()
	elif GameState.telemetria.get("decisiones_log", []).is_empty():
		GameState.preparar_vuelo()

	var min_grid_y: int = 0
	for item in GameState.piezas_instaladas:
		if item is Dictionary:
			var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
			min_grid_y = mini(min_grid_y, gp.y)
	_altura_piezas_bajas = float(min_grid_y) * 0.9 - 0.37

	mision_terminada = false
	_tiempo_en_suelo_estable = 0.0
	_cooldown_impacto = 0.0
	GameState.luna_progreso["zona_objetivo"] = Vector2.ZERO
	GameState.luna_progreso["aterrizado"] = false
	GameState.stats_actualizados.emit()


func _crear_campo_estrellas() -> void:
	var starfield := MultiMeshInstance3D.new()
	starfield.name = "CampoEstrellas"

	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.055
	star_mesh.height = 0.11
	star_mesh.radial_segments = 6
	star_mesh.rings = 4

	var star_mat := PartMeshFactoryScript.make_material(Color(0.95, 0.97, 1.0), 0.0, 1.0, Color(0.9, 0.94, 1.0), 1.5)
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mesh.material = star_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = star_mesh
	mm.instance_count = 140

	var rng := RandomNumberGenerator.new()
	rng.seed = 19690720
	for i in range(mm.instance_count):
		var pos := Vector3(
			rng.randf_range(-44.0, 44.0),
			rng.randf_range(3.0, 34.0),
			rng.randf_range(-45.0, -24.0)
		)
		var sc := rng.randf_range(0.5, 1.45)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), pos))

	starfield.multimesh = mm
	add_child(starfield)


func _construir_terreno_y_pad() -> void:
	var visual_suelo := MeshInstance3D.new()
	var suelo_mesh := BoxMesh.new()
	suelo_mesh.size = Vector3(80.0, 2.0, 10.0)
	visual_suelo.mesh = suelo_mesh
	visual_suelo.material_override = PartMeshFactoryScript.make_material(Color(0.42, 0.43, 0.46), 0.05, 0.92)
	superficie_lunar.add_child(visual_suelo)

	# Rocas y cráteres decorativos fuera de la zona de alunizaje
	var rng := RandomNumberGenerator.new()
	rng.seed = 11071969
	var roca_mat := PartMeshFactoryScript.make_material(Color(0.32, 0.33, 0.37), 0.05, 0.95)
	for i in range(18):
		var rx := rng.randf_range(-28.0, 28.0)
		if absf(rx) < 4.8:
			continue
		var roca := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		var rad := rng.randf_range(0.45, 1.5)
		cyl.top_radius = rad * 0.55
		cyl.bottom_radius = rad
		cyl.height = rng.randf_range(0.4, 1.25)
		roca.mesh = cyl
		roca.position = Vector3(rx, 1.0 + cyl.height * 0.35, rng.randf_range(-1.8, 1.8))
		roca.material_override = roca_mat
		superficie_lunar.add_child(roca)

	# Plataforma de alunizaje en (0, 0, 0)
	var pad := MeshInstance3D.new()
	pad.name = "PlataformaAlunizaje"
	var pad_box := BoxMesh.new()
	pad_box.size = Vector3(RADIO_ZONA_SEGURA * 2.0, 0.14, 2.6)
	pad.mesh = pad_box
	pad.position = Vector3(0.0, 1.05, 0.0)
	pad_mat = PartMeshFactoryScript.make_material(Color(0.18, 0.58, 0.52), 0.5, 0.35, Color(0.15, 0.85, 0.65), 0.7)
	pad.material_override = pad_mat
	superficie_lunar.add_child(pad)

	beacon_mats.clear()
	for bx in [-RADIO_ZONA_SEGURA + 0.25, RADIO_ZONA_SEGURA - 0.25]:
		var beacon := MeshInstance3D.new()
		var orb := SphereMesh.new()
		orb.radius = 0.18
		orb.height = 0.36
		beacon.mesh = orb
		beacon.position = Vector3(bx, 1.25, 0.8)
		var b_mat := PartMeshFactoryScript.make_material(Color(0.25, 0.95, 0.72), 0.1, 0.2, Color(0.2, 0.95, 0.72), 1.8)
		beacon.material_override = b_mat
		beacon_mats.append(b_mat)
		superficie_lunar.add_child(beacon)


func _instanciar_jugador() -> void:
	if not ResourceLoader.exists(SCENE_NAVE):
		push_warning("MisionLuna: No se encontró %s." % SCENE_NAVE)
		return

	var packed := load(SCENE_NAVE) as PackedScene
	if packed == null:
		return

	var inst := packed.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return

	jugador = inst as Node3D
	jugador.position = POSICION_INICIO_NAVE
	if not jugador.is_in_group("jugador"):
		jugador.add_to_group("jugador")

	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		rb.gravity_scale = GRAVEDAD_LUNAR / 9.8
		rb.linear_velocity = Vector3(0.35, -0.6, 0.0)
		rb.angular_velocity = Vector3.ZERO
		rb.axis_lock_linear_z = true
		rb.axis_lock_angular_x = true
		rb.axis_lock_angular_y = true

	add_child(jugador)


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
	_pulse_time += delta
	if _cooldown_impacto > 0.0:
		_cooldown_impacto = maxf(0.0, _cooldown_impacto - delta)

	if mision_terminada or jugador == null:
		return

	var altitud := get_altitud()
	var vel_actual := _obtener_velocidad_vector2()
	var rapidez := vel_actual.length()
	var limite := _obtener_limite_alunizaje()

	_actualizar_color_pad(rapidez, limite)
	_actualizar_telemetria(altitud, delta)

	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		var tocando_suelo := altitud <= 0.16 or rb.get_contact_count() > 0

		if tocando_suelo:
			var vel_impacto := maxf(_vel_previa_frame.length(), rapidez)
			if _cooldown_impacto <= 0.0 and vel_impacto > limite:
				_cooldown_impacto = 0.65
				_tiempo_en_suelo_estable = 0.0
				_procesar_impacto_duro(vel_impacto, limite)
			elif rapidez < 0.45 and altitud <= 0.25:
				var tilt := absf(wrapf(rb.rotation.z, -PI, PI))
				if tilt > INCLINACION_MAX_RAD:
					_procesar_volcadura(tilt)
				else:
					_tiempo_en_suelo_estable += delta
					if _tiempo_en_suelo_estable >= TIEMPO_ESTABILIZACION:
						_completar_alunizaje(vel_impacto)
			else:
				_tiempo_en_suelo_estable = 0.0
		else:
			_tiempo_en_suelo_estable = 0.0

		_vel_previa_frame = vel_actual


func _actualizar_color_pad(rapidez: float, limite: float) -> void:
	var col := Color(0.2, 0.95, 0.72)
	if rapidez > limite:
		col = Color(1.0, 0.32, 0.24)
	elif rapidez > limite * 0.75:
		col = Color(1.0, 0.76, 0.22)

	var energy := 1.2 + 0.5 * sin(_pulse_time * 4.0)
	for b_mat in beacon_mats:
		b_mat.albedo_color = col
		b_mat.emission = col
		b_mat.emission_energy_multiplier = energy


func _actualizar_telemetria(altitud: float, delta: float) -> void:
	var objetivo := get_landing_zone_position()
	var delta_vec := Vector2(objetivo.x - jugador.global_position.x, objetivo.y - jugador.global_position.y)
	GameState.telemetria["altitud"] = altitud
	GameState.luna_progreso["distancia_zona"] = delta_vec.length()
	if delta_vec.length() > 0.01:
		GameState.luna_progreso["zona_direccion"] = delta_vec.normalized()

	_telemetria_sync_timer += delta
	if _telemetria_sync_timer >= 0.1:
		_telemetria_sync_timer = 0.0
		GameState.stats_actualizados.emit()


func get_landing_zone_position() -> Vector3:
	return Vector3(0.0, 0.0, 0.0)


func get_altitud() -> float:
	if jugador == null:
		return 0.0
	return maxf(0.0, jugador.global_position.y + _altura_piezas_bajas)


func _obtener_velocidad_vector2() -> Vector2:
	if jugador is RigidBody3D:
		var v := (jugador as RigidBody3D).linear_velocity
		return Vector2(v.x, v.y)
	return Vector2.ZERO


func _obtener_limite_alunizaje() -> float:
	var tiene_patas: bool = bool(GameState.luna_progreso.get("patas_equipadas", false))
	var patas_ok: bool = bool(GameState.luna_progreso.get("patas_intactas", false))
	return VELOCIDAD_MAX_CON_PATAS if (tiene_patas and patas_ok) else VELOCIDAD_MAX_SIN_PATAS


func attempt_landing_check(override_speed: float = -1.0) -> Dictionary:
	if mision_terminada or jugador == null:
		return {"attempted": false, "success": false}

	var limite := _obtener_limite_alunizaje()
	var speed := override_speed if override_speed >= 0.0 else _obtener_velocidad_vector2().length()
	var tilt := absf(wrapf(jugador.rotation.z, -PI, PI))

	if speed > limite:
		_procesar_impacto_duro(speed, limite)
		return {"attempted": true, "success": false, "speed": speed, "limite": limite}

	if tilt > INCLINACION_MAX_RAD:
		_procesar_volcadura(tilt)
		return {"attempted": true, "success": false, "speed": speed, "limite": limite}

	_completar_alunizaje(speed)
	return {"attempted": true, "success": true, "speed": speed, "limite": limite}


func _procesar_impacto_duro(vel_impacto: float, limite: float) -> void:
	GameState.luna_progreso["velocidad_impacto_final"] = vel_impacto
	var sistema_danos := jugador.get_node_or_null("SistemaDanos")
	if sistema_danos != null and sistema_danos.has_method("evaluar_impacto"):
		var res: Dictionary = sistema_danos.evaluar_impacto(vel_impacto, GameState.tr_es_en("Impacto lunar", "Lunar impact"))
		if not bool(res.get("destruida", false)) and jugador is RigidBody3D:
			var rb := jugador as RigidBody3D
			rb.linear_velocity = Vector3(rb.linear_velocity.x * 0.4, 1.35, 0.0)
	else:
		GameState.registrar_decision(GameState.tr_es_en("Impacto lunar a %.2f m/s superó %.2f m/s.", "Lunar impact at %.2f m/s exceeded %.2f m/s.") % [vel_impacto, limite])
		GameState.finalizar_mision(false, {"motivo": GameState.tr_es_en("Aterrizaje demasiado brusco (%.2f m/s).", "Landing too hard (%.2f m/s).") % vel_impacto})


func _procesar_volcadura(tilt_rad: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	var grados := rad_to_deg(tilt_rad)
	GameState.registrar_decision(GameState.tr_es_en(
		"La nave volcó al tocar la Luna (inclinación %.0f°): revisa la simetría CoM o corrige con Q/E antes de tocar suelo.",
		"Spacecraft tipped over on the Moon (tilt %.0f°): check CoM symmetry or level with Q/E before touchdown."
	) % grados)
	GameState.emitir_alerta(GameState.tr_es_en("¡Nave volcada en superficie lunar (%.0f°)!", "Spacecraft tipped over on lunar surface (%.0f°)!") % grados, "danger")
	GameState.finalizar_mision(false, {
		"motivo": GameState.tr_es_en("Nave volcada al aterrizar con %.0f° de inclinación.", "Spacecraft tipped over on touchdown at %.0f° tilt.") % grados,
		"velocidad_impacto": _obtener_velocidad_vector2().length()
	})


func _completar_alunizaje(vel_impacto: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	GameState.luna_progreso["aterrizado"] = true
	GameState.luna_progreso["velocidad_impacto_final"] = vel_impacto

	var en_plataforma := absf(jugador.global_position.x) <= RADIO_ZONA_SEGURA
	var patas_ok := bool(GameState.luna_progreso.get("patas_intactas", false))
	var ciencia_base := 100
	var bonus_pad := 40 if en_plataforma else 0
	var bonus_patas := 20 if patas_ok else 0
	var total_ciencia := ciencia_base + bonus_pad + bonus_patas
	GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + total_ciencia

	var zona_txt := GameState.tr_es_en("en la Plataforma de Alunizaje", "on the Lunar Landing Pad") if en_plataforma else GameState.tr_es_en("fuera de la plataforma (terreno rocoso)", "off-pad (rocky terrain)")
	GameState.registrar_decision(
		GameState.tr_es_en("Alunizaje exitoso %s a %.2f m/s (+%d Ciencia).", "Successful Moon landing %s at %.2f m/s (+%d Science).") % [zona_txt, vel_impacto, total_ciencia]
	)
	GameState.emitir_alerta(GameState.tr_es_en("¡Alunizaje exitoso! Motores apagados.", "Successful landing! Engines cut off."), "info")
	GameState.finalizar_mision(true, {
		"motivo": GameState.tr_es_en("Alunizaje controlado %s a %.2f m/s.", "Controlled touchdown %s at %.2f m/s.") % [zona_txt, vel_impacto],
		"en_plataforma": en_plataforma,
		"patas_intactas": patas_ok,
		"velocidad_alunizaje": vel_impacto
	})


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if mision_terminada or nave == null:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": false}
	var alt := get_altitud()
	var err_x := -nave.global_position.x
	var tocando := alt <= 0.25 and absf(err_x) < 1.8
	if tocando and nave.linear_velocity.length() < 1.2:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": true}
	var vx := clampf(err_x * 0.72, -2.4, 2.4)
	var vy := -clampf(0.45 + alt * 0.18, 0.55, 2.4)
	if alt <= 3.0:
		vy = -clampf(0.35 + alt * 0.35, 0.4, 1.45)
	return ControlVueloScript.calcular_autopiloto_velocidad(nave, Vector2(vx, vy), 0.0, alt <= 2.6, false, GRAVEDAD_LUNAR * 0.45)


func _on_mision_finalizada(_exito: bool, _resumen: Dictionary) -> void:
	mision_terminada = true
	if not is_inside_tree():
		return
	var timer := get_tree().create_timer(1.8)
	await timer.timeout
	if not is_inside_tree():
		return
	if ResourceLoader.exists(GameState.SCENE_REPORTE):
		get_tree().change_scene_to_file(GameState.SCENE_REPORTE)
