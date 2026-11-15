extends Node3D

## Mission 2: El Lado Oscuro (Cara oculta de la Luna).
## Crosses the lunar terminator from sunlight/Earth line-of-sight into lunar shadow.
## Deploying the Satélite Repetidor in sunlit orbit preserves telemetry (85% signal);
## crossing without a relay triggers a signal blackout (0% / blind flight).

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")

const SCENE_NAVE := "res://scenes/nave/NaveJugador.tscn"
const SCENE_HUD := "res://scenes/ui/HUD.tscn"

const GRAVEDAD_LUNAR: float = 1.62
const ZONA_OBJETIVO_X: float = 13.0
const TERMINADOR_X: float = 0.0
const RADIO_ZONA_SEGURA: float = 3.6
const VELOCIDAD_MAX_CON_PATAS: float = 5.0
const VELOCIDAD_MAX_SIN_PATAS: float = 2.5
const INCLINACION_MAX_RAD: float = 0.45
const TIEMPO_ESTABILIZACION: float = 0.5
const CONSUMO_SOMBRA_ENERGIA: float = 1.6
const POSICION_INICIO_NAVE := Vector3(-13.5, 11.5, 0.0)

@onready var superficie_lunar: StaticBody3D = $SuperficieLunar
@onready var sol_lunar: DirectionalLight3D = $SolLunar
@onready var luz_relleno: DirectionalLight3D = $LuzRelleno
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var fallback_camera: Camera3D = $FallbackCamera

var jugador: Node3D = null
var hud_instance: Node = null
var repetidor_orbital: Node3D = null
var pad_mat: StandardMaterial3D = null
var beacon_mats: Array[StandardMaterial3D] = []
var terminator_mat: StandardMaterial3D = null

var mision_terminada: bool = false
var _altura_piezas_bajas: float = -1.27
var _vel_previa_frame: Vector2 = Vector2.ZERO
var _tiempo_en_suelo_estable: float = 0.0
var _cooldown_impacto: float = 0.0
var _telemetria_sync_timer: float = 0.0
var _pulse_time: float = 0.0
var _apagon_loggeado: bool = false
var _sombra_loggeada: bool = false


func _ready() -> void:
	_inicializar_gamestate()
	_crear_campo_estrellas()
	_construir_terreno_y_zonas()
	_instanciar_jugador()
	_instanciar_hud()
	_configurar_camara_respaldo()

	if not GameState.mision_finalizada.is_connected(_on_mision_finalizada):
		GameState.mision_finalizada.connect(_on_mision_finalizada)

	var tiene_rep := bool(GameState.oscuro_progreso.get("repetidor_equipado", false))
	if tiene_rep:
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"Cara Oculta: pulsa [R] para soltar el Repetidor en órbita iluminada antes de cruzar el terminador (X > 0).",
				"Far Side: press [R] to deploy the Relay in sunlit orbit before crossing the terminator (X > 0)."
			),
			"info"
		)
	else:
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"Sin Repetidor: entrarás en apagón detrás de la Luna. Guía visualmente hacia la baliza al este (X +13).",
				"No Relay: you will hit blackout behind the Moon. Visually guide toward the eastern beacon (X +13)."
			),
			"warning"
		)


func _unhandled_input(event: InputEvent) -> void:
	if mision_terminada:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_R:
			attempt_deploy_relay()


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "lado_oscuro":
		GameState.configurar_mision("lado_oscuro")

	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_lado_oscuro()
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
	_apagon_loggeado = false
	_sombra_loggeada = false

	GameState.telemetria["iluminacion_solar"] = 1.0
	GameState.telemetria["senal_tierra"] = 100.0
	GameState.luna_progreso["zona_objetivo"] = Vector2(ZONA_OBJETIVO_X, 0.0)
	GameState.luna_progreso["aterrizado"] = false
	GameState.oscuro_progreso["zona_objetivo"] = Vector2(ZONA_OBJETIVO_X, 0.0)
	GameState.oscuro_progreso["repetidor_desplegado"] = false
	GameState.oscuro_progreso["repetidor_en_linea_vista"] = false
	GameState.oscuro_progreso["en_sombra"] = false
	GameState.oscuro_progreso["en_apagon"] = false
	GameState.oscuro_progreso["tiempo_apagon"] = 0.0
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
	mm.instance_count = 160

	var rng := RandomNumberGenerator.new()
	rng.seed = 20260208
	for i in range(mm.instance_count):
		var pos := Vector3(
			rng.randf_range(-52.0, 52.0),
			rng.randf_range(3.0, 36.0),
			rng.randf_range(-46.0, -24.0)
		)
		var sc := rng.randf_range(0.5, 1.5)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), pos))

	starfield.multimesh = mm
	add_child(starfield)


func _construir_terreno_y_zonas() -> void:
	var visual_suelo := MeshInstance3D.new()
	var suelo_mesh := BoxMesh.new()
	suelo_mesh.size = Vector3(120.0, 2.0, 10.0)
	visual_suelo.mesh = suelo_mesh
	visual_suelo.material_override = PartMeshFactoryScript.make_material(Color(0.36, 0.37, 0.41), 0.05, 0.92)
	superficie_lunar.add_child(visual_suelo)

	# Marcador del terminador lunar (límite entre cara iluminada y cara oculta)
	var term_pillar := MeshInstance3D.new()
	term_pillar.name = "MarcadorTerminador"
	var beam := BoxMesh.new()
	beam.size = Vector3(0.14, 18.0, 0.14)
	term_pillar.mesh = beam
	term_pillar.position = Vector3(TERMINADOR_X, 9.0, -2.5)
	terminator_mat = PartMeshFactoryScript.make_material(Color(0.95, 0.58, 0.2), 0.0, 1.0, Color(1.0, 0.45, 0.15), 1.4)
	term_pillar.material_override = terminator_mat
	add_child(term_pillar)

	# Rocas y cráteres decorativos evitando plataforma de alunizaje en X=+13
	var rng := RandomNumberGenerator.new()
	rng.seed = 8041969
	var roca_mat := PartMeshFactoryScript.make_material(Color(0.28, 0.29, 0.33), 0.05, 0.95)
	for i in range(24):
		var rx := rng.randf_range(-34.0, 34.0)
		if absf(rx - ZONA_OBJETIVO_X) < 4.8:
			continue
		var roca := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		var rad := rng.randf_range(0.45, 1.45)
		cyl.top_radius = rad * 0.55
		cyl.bottom_radius = rad
		cyl.height = rng.randf_range(0.4, 1.2)
		roca.mesh = cyl
		roca.position = Vector3(rx, 1.0 + cyl.height * 0.35, rng.randf_range(-1.8, 1.8))
		roca.material_override = roca_mat
		superficie_lunar.add_child(roca)

	# Baliza Científica y plataforma iluminada en la cara oculta (X = +13)
	var pad := MeshInstance3D.new()
	pad.name = "PlataformaCaraOculta"
	var pad_box := BoxMesh.new()
	pad_box.size = Vector3(RADIO_ZONA_SEGURA * 2.0, 0.16, 2.8)
	pad.mesh = pad_box
	pad.position = Vector3(ZONA_OBJETIVO_X, 1.06, 0.0)
	pad_mat = PartMeshFactoryScript.make_material(Color(0.22, 0.65, 0.62), 0.45, 0.35, Color(0.2, 0.95, 0.78), 1.0)
	pad.material_override = pad_mat
	superficie_lunar.add_child(pad)

	beacon_mats.clear()
	for bx in [ZONA_OBJETIVO_X - RADIO_ZONA_SEGURA + 0.25, ZONA_OBJETIVO_X + RADIO_ZONA_SEGURA - 0.25]:
		var beacon := MeshInstance3D.new()
		var orb := SphereMesh.new()
		orb.radius = 0.22
		orb.height = 0.44
		beacon.mesh = orb
		beacon.position = Vector3(bx, 1.32, 0.8)
		var b_mat := PartMeshFactoryScript.make_material(Color(0.25, 0.95, 0.75), 0.1, 0.2, Color(0.25, 0.95, 0.75), 2.2)
		beacon.material_override = b_mat
		beacon_mats.append(b_mat)
		superficie_lunar.add_child(beacon)


func _instanciar_jugador() -> void:
	if not ResourceLoader.exists(SCENE_NAVE):
		push_warning("MisionOscuro: No se encontró %s." % SCENE_NAVE)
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
		rb.linear_velocity = Vector3(1.15, 0.1, 0.0)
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


func attempt_deploy_relay() -> Dictionary:
	if mision_terminada or jugador == null:
		return {"deployed": false, "en_linea_vista": false, "motivo": GameState.tr_es_en("Misión inactiva.", "Mission inactive.")}

	if not bool(GameState.oscuro_progreso.get("repetidor_equipado", false)):
		GameState.emitir_alerta(GameState.tr_es_en("No equipaste un Satélite Repetidor en el Hangar.", "You did not equip a Relay Satellite in Hangar."), "warning")
		return {"deployed": false, "en_linea_vista": false, "motivo": GameState.tr_es_en("Sin repetidor equipado.", "No relay equipped.")}

	if bool(GameState.oscuro_progreso.get("repetidor_desplegado", false)):
		return {"deployed": false, "en_linea_vista": bool(GameState.oscuro_progreso.get("repetidor_en_linea_vista", false)), "motivo": GameState.tr_es_en("Repetidor ya desplegado.", "Relay already deployed.")}

	var altitud := get_altitud()
	var en_vista := jugador.global_position.x <= TERMINADOR_X - 0.5 and altitud >= 2.5

	GameState.oscuro_progreso["repetidor_desplegado"] = true
	GameState.oscuro_progreso["repetidor_en_linea_vista"] = en_vista

	_crear_repetidor_orbital(jugador.global_position + Vector3(0.0, 1.4, -0.4), en_vista)

	if en_vista:
		GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + 50
		GameState.registrar_decision(GameState.tr_es_en(
			"Satélite Repetidor desplegado en órbita iluminada (X=%.1f m, Alt=%.1f m): enlace con Tierra asegurado (+50 Ciencia).",
			"Relay Satellite deployed in sunlit orbit (X=%.1f m, Alt=%.1f m): Earth telemetry link secured (+50 Science)."
		) % [jugador.global_position.x, altitud])
		GameState.emitir_alerta(GameState.tr_es_en("¡Repetidor en órbita! Enlace garantizado en la cara oculta (+50 Ciencia).", "Relay in orbit! Far side link guaranteed (+50 Science)."), "info")
	else:
		GameState.registrar_decision(GameState.tr_es_en(
			"Satélite Repetidor soltado tarde (X=%.1f m, Alt=%.1f m): sin línea de vista con la Tierra.",
			"Relay Satellite deployed late (X=%.1f m, Alt=%.1f m): no line of sight to Earth."
		) % [jugador.global_position.x, altitud])
		GameState.emitir_alerta(GameState.tr_es_en("Repetidor liberado en sombra/baja altura: no alcanza señal terrestre.", "Relay deployed in shadow/low altitude: Earth link lost."), "warning")

	GameState.stats_actualizados.emit()
	return {"deployed": true, "en_linea_vista": en_vista, "motivo": GameState.tr_es_en("Desplegado", "Deployed")}


func _crear_repetidor_orbital(pos: Vector3, en_vista: bool) -> void:
	if repetidor_orbital != null and is_instance_valid(repetidor_orbital):
		repetidor_orbital.queue_free()

	repetidor_orbital = PartMeshFactoryScript.create_part_visual("satelite_rep")
	repetidor_orbital.name = "RepetidorOrbitalDesplegado"
	repetidor_orbital.position = pos

	var beacon := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	beacon.mesh = sph
	beacon.position = Vector3(0.0, 0.55, 0.0)
	var col := Color(0.25, 0.95, 0.85) if en_vista else Color(1.0, 0.55, 0.25)
	beacon.material_override = PartMeshFactoryScript.make_material(col, 0.1, 0.2, col, 2.2)
	repetidor_orbital.add_child(beacon)
	add_child(repetidor_orbital)


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	if _cooldown_impacto > 0.0:
		_cooldown_impacto = maxf(0.0, _cooldown_impacto - delta)

	if repetidor_orbital != null and is_instance_valid(repetidor_orbital):
		repetidor_orbital.position.y += sin(_pulse_time * 1.8) * 0.004
		repetidor_orbital.rotate_y(delta * 0.7)

	if mision_terminada or jugador == null:
		return

	_actualizar_iluminacion_y_senal(delta)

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


func _actualizar_iluminacion_y_senal(delta: float) -> void:
	var pos_x := jugador.global_position.x
	var iluminacion := clampf(1.0 - (pos_x - (TERMINADOR_X - 1.5)) / 3.0, 0.0, 1.0)
	var en_sombra := pos_x > TERMINADOR_X
	var rep_ok := bool(GameState.oscuro_progreso.get("repetidor_en_linea_vista", false))

	GameState.telemetria["iluminacion_solar"] = iluminacion
	GameState.oscuro_progreso["en_sombra"] = en_sombra

	if sol_lunar != null:
		sol_lunar.light_energy = 0.08 + 1.82 * iluminacion
	if luz_relleno != null:
		luz_relleno.light_energy = 0.14 + 0.18 * iluminacion
	if world_env != null and world_env.environment != null:
		world_env.environment.ambient_light_energy = 0.18 + 0.34 * iluminacion

	if en_sombra:
		if not _sombra_loggeada:
			_sombra_loggeada = true
			GameState.registrar_decision(GameState.tr_es_en(
				"Entrada en zona de sombra lunar (X=%.1f m): paneles solares sin generación.",
				"Entered lunar shadow zone (X=%.1f m): solar panels offline."
			) % pos_x)

		# Drenaje eléctrico por calefacción y aviónica nocturna
		var eng: float = float(GameState.telemetria.get("energia", 0.0))
		GameState.telemetria["energia"] = maxf(0.0, eng - CONSUMO_SOMBRA_ENERGIA * delta)
		GameState.telemetria["temperatura"] = maxf(-110.0, float(GameState.telemetria.get("temperatura", 20.0)) - 14.0 * delta)

		if rep_ok:
			GameState.telemetria["senal_tierra"] = 85.0
			GameState.oscuro_progreso["en_apagon"] = false
		else:
			GameState.telemetria["senal_tierra"] = 0.0
			GameState.oscuro_progreso["en_apagon"] = true
			GameState.oscuro_progreso["tiempo_apagon"] = float(GameState.oscuro_progreso.get("tiempo_apagon", 0.0)) + delta
			if not _apagon_loggeado:
				_apagon_loggeado = true
				GameState.registrar_decision(GameState.tr_es_en(
					"Apagón en cara oculta (0% señal): telemetría y guía perdidas por falta de repetidor orbital.",
					"Far-side blackout (0% signal): telemetry and guidance lost without orbital relay."
				))
				GameState.emitir_alerta(GameState.tr_es_en("¡SEÑAL PERDIDA! Vuelo a ciegas en cara oculta.", "SIGNAL LOST! Flying blind on far side."), "danger")
	else:
		GameState.telemetria["senal_tierra"] = 100.0
		GameState.telemetria["temperatura"] = minf(20.0, float(GameState.telemetria.get("temperatura", 20.0)) + 10.0 * delta)
		GameState.oscuro_progreso["en_apagon"] = false


func _actualizar_color_pad(rapidez: float, limite: float) -> void:
	var col := Color(0.25, 0.95, 0.78)
	if rapidez > limite:
		col = Color(1.0, 0.32, 0.24)
	elif rapidez > limite * 0.75:
		col = Color(1.0, 0.76, 0.22)

	var energy := 1.5 + 0.65 * sin(_pulse_time * 4.0)
	for b_mat in beacon_mats:
		b_mat.albedo_color = col
		b_mat.emission = col
		b_mat.emission_energy_multiplier = energy


func _actualizar_telemetria(altitud: float, delta: float) -> void:
	var objetivo := get_landing_zone_position()
	var delta_vec := Vector2(objetivo.x - jugador.global_position.x, objetivo.y - jugador.global_position.y)
	GameState.telemetria["altitud"] = altitud
	GameState.luna_progreso["distancia_zona"] = delta_vec.length()
	GameState.oscuro_progreso["distancia_zona"] = delta_vec.length()
	if delta_vec.length() > 0.01:
		var dir_norm := delta_vec.normalized()
		GameState.luna_progreso["zona_direccion"] = dir_norm
		GameState.oscuro_progreso["zona_direccion"] = dir_norm

	_telemetria_sync_timer += delta
	if _telemetria_sync_timer >= 0.1:
		_telemetria_sync_timer = 0.0
		GameState.stats_actualizados.emit()


func get_landing_zone_position() -> Vector3:
	return Vector3(ZONA_OBJETIVO_X, 0.0, 0.0)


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
		var res: Dictionary = sistema_danos.evaluar_impacto(vel_impacto, GameState.tr_es_en("Impacto en cara oculta", "Far-side impact"))
		if not bool(res.get("destruida", false)) and jugador is RigidBody3D:
			var rb := jugador as RigidBody3D
			rb.linear_velocity = Vector3(rb.linear_velocity.x * 0.4, 1.35, 0.0)
	else:
		GameState.registrar_decision(GameState.tr_es_en("Impacto en cara oculta a %.2f m/s superó %.2f m/s.", "Far-side impact at %.2f m/s exceeded %.2f m/s.") % [vel_impacto, limite])
		GameState.finalizar_mision(false, {"motivo": GameState.tr_es_en("Aterrizaje brusco en cara oculta (%.2f m/s).", "Hard far-side landing (%.2f m/s).") % vel_impacto})


func _procesar_volcadura(tilt_rad: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	var grados := rad_to_deg(tilt_rad)
	GameState.registrar_decision(GameState.tr_es_en("La nave volcó en la cara oculta (%.0f°).", "Spacecraft tipped over on far side (%.0f°).") % grados)
	GameState.emitir_alerta(GameState.tr_es_en("¡Nave volcada en la cara oculta (%.0f°)!", "Spacecraft tipped over on far side (%.0f°)!") % grados, "danger")
	GameState.finalizar_mision(false, {
		"motivo": GameState.tr_es_en("Nave volcada en cara oculta con %.0f° de inclinación.", "Spacecraft tipped over on far side at %.0f° tilt.") % grados,
		"velocidad_impacto": _obtener_velocidad_vector2().length()
	})


func _completar_alunizaje(vel_impacto: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	GameState.luna_progreso["aterrizado"] = true
	GameState.luna_progreso["velocidad_impacto_final"] = vel_impacto

	var en_plataforma := absf(jugador.global_position.x - ZONA_OBJETIVO_X) <= RADIO_ZONA_SEGURA
	var patas_ok := bool(GameState.luna_progreso.get("patas_intactas", false))
	var rep_ok := bool(GameState.oscuro_progreso.get("repetidor_en_linea_vista", false))
	var tiempo_apagon := float(GameState.oscuro_progreso.get("tiempo_apagon", 0.0))

	var ciencia_base := 120
	var bonus_pad := 40 if en_plataforma else 0
	var bonus_patas := 20 if patas_ok else 0
	var total_ciencia := ciencia_base + bonus_pad + bonus_patas
	GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + total_ciencia

	var zona_txt := GameState.tr_es_en("en la Baliza de la Cara Oculta", "on the Far Side Beacon") if en_plataforma else GameState.tr_es_en("fuera de la baliza (terreno oscuro)", "off-beacon (dark regolith)")
	var rep_txt := GameState.tr_es_en("con enlace de repetidor", "with relay link") if rep_ok else GameState.tr_es_en("a ciegas (%.1fs en apagón)", "blind (%.1fs blackout)") % tiempo_apagon
	GameState.registrar_decision(
		GameState.tr_es_en("Misión Cara Oculta completada %s a %.2f m/s %s (+%d Ciencia).", "Far Side Mission completed %s at %.2f m/s %s (+%d Science).") % [zona_txt, vel_impacto, rep_txt, total_ciencia]
	)
	GameState.emitir_alerta(GameState.tr_es_en("¡Cara oculta alcanzada con éxito!", "Far side reached successfully!"), "info")
	GameState.finalizar_mision(true, {
		"motivo": GameState.tr_es_en("Descenso exitoso %s a %.2f m/s (%s).", "Successful touchdown %s at %.2f m/s (%s).") % [zona_txt, vel_impacto, rep_txt],
		"en_plataforma": en_plataforma,
		"patas_intactas": patas_ok,
		"repetidor_en_linea_vista": rep_ok,
		"tiempo_apagon": tiempo_apagon,
		"velocidad_alunizaje": vel_impacto
	})


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if mision_terminada or nave == null:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": false}
	var alt := get_altitud()
	if bool(GameState.oscuro_progreso.get("repetidor_equipado", false)) and not bool(GameState.oscuro_progreso.get("repetidor_desplegado", false)):
		if nave.global_position.x <= TERMINADOR_X - 0.5 and alt >= 2.5:
			attempt_deploy_relay()
	var err_x := ZONA_OBJETIVO_X - nave.global_position.x
	if alt <= 0.25 and absf(err_x) < 2.0 and nave.linear_velocity.length() < 1.2:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": true}
	var vx := clampf(err_x * 0.55, -2.5, 2.5)
	var vy := 0.0
	if absf(err_x) > 3.0:
		vy = clampf((9.0 - alt) * 0.65, -1.6, 2.0)
	elif alt <= 3.0:
		vy = -clampf(0.35 + alt * 0.35, 0.4, 1.45)
	else:
		vy = -clampf(0.55 + alt * 0.18, 0.7, 2.4)
	return ControlVueloScript.calcular_autopiloto_velocidad(nave, Vector2(vx, vy), 0.0, alt <= 2.4, false, GRAVEDAD_LUNAR * 0.45)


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
