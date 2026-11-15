extends Node3D

## Mission 3: Sonda al Sol (Estilo Parker Solar Probe).
## Extreme proximity-dependent solar heat flux; frontal Escudo Térmico (0,1) must
## face the Sun (cos >= 0.88) to block 90% flux while radiators dissipate heat.
## Rotating sideways in perihelion exposes the probe to gather lateral spectroscopy
## data while rapidly spiking temperature toward > 1000 C melt threshold.

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")

const SCENE_NAVE := "res://scenes/nave/NaveJugador.tscn"
const SCENE_HUD := "res://scenes/ui/HUD.tscn"

const SOL_POS := Vector3(0.0, 10.2, 0.0)
const ZONA_PERIHELIO := Vector3(0.0, 4.2, 0.0)
const DIST_PERIHELIO_MAX: float = 8.8
const RADIO_MIN_SEGURIDAD: float = 5.2
const TEMP_ALERTA: float = 750.0
const TEMP_CRITICA: float = 1000.0
const TEMP_ESTABILIZACION_VICTORIA: float = 650.0
const POSICION_INICIO_NAVE := Vector3(-6.0, 0.5, 0.0)

@onready var sol_estrella: MeshInstance3D = $SolEstrella
@onready var corona_solar: MeshInstance3D = $SolEstrella/CoronaSolar
@onready var fallback_camera: Camera3D = $FallbackCamera

var jugador: Node3D = null
var hud_instance: Node = null
var perihelion_mats: Array[StandardMaterial3D] = []

var mision_terminada: bool = false
var _telemetria_sync_timer: float = 0.0
var _pulse_time: float = 0.0
var _alerta_calor_emitida: bool = false
var _dano_critico_loggeado: bool = false
var _scan_completado_loggeado: bool = false
var _tip_giro_emitido: bool = false
var _auto_enfriando: bool = false


func _ready() -> void:
	VisualFX.apply_world_environment(get_node_or_null("WorldEnvironment") as WorldEnvironment, "sol")
	_inicializar_gamestate()
	_configurar_sol_visual()
	_crear_campo_estrellas_y_perihelio()
	_instanciar_jugador()
	_instanciar_hud()
	_configurar_camara_respaldo()

	if not GameState.mision_finalizada.is_connected(_on_mision_finalizada):
		GameState.mision_finalizada.connect(_on_mision_finalizada)

	var tiene_escudo := bool(GameState.sol_progreso.get("escudo_frontal", false))
	if tiene_escudo:
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"Sonda Solar: entra al perihelio, gira lateralmente [Q/E] para escanear y regresa el Escudo al Sol antes de 1000°C.",
				"Solar Probe: enter perihelion, rotate sideways [Q/E] to scan, and point the Heat Shield back to the Sun before 1000°C."
			),
			"info"
		)
	else:
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"¡Sin Escudo Térmico frontal! La radiación solar sobrecalentará los módulos rápidamente.",
				"No front Heat Shield! Solar radiation will rapidly overheat the modules."
			),
			"danger"
		)


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "sol":
		GameState.configurar_mision("sol")

	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_sol()
		GameState.preparar_vuelo()
	elif GameState.telemetria.get("decisiones_log", []).is_empty():
		GameState.preparar_vuelo()

	mision_terminada = false
	_alerta_calor_emitida = false
	_dano_critico_loggeado = false
	_scan_completado_loggeado = false
	_tip_giro_emitido = false
	_auto_enfriando = false

	GameState.telemetria["temperatura"] = 35.0
	GameState.sol_progreso["escaneo_progreso"] = 0.0
	GameState.sol_progreso["temp_pico"] = 35.0
	GameState.sol_progreso["escudo_alineado"] = true
	GameState.sol_progreso["escaneo_activo"] = false
	GameState.stats_actualizados.emit()


func _configurar_sol_visual() -> void:
	if sol_estrella != null:
		sol_estrella.position = SOL_POS
		sol_estrella.material_override = VisualFX.make_solar_plasma_material(2.15)
	if corona_solar != null:
		corona_solar.material_override = VisualFX.make_solar_corona_material()


func _crear_campo_estrellas_y_perihelio() -> void:
	VisualFX.create_spherical_starfield(self, 780, 155.0, 20180812, true)

	# Balizas científicas de órbita de perihelio (toroide + collar metálico)
	perihelion_mats.clear()
	var frame_mat := VisualFX.make_titanium_material(Color(0.68, 0.72, 0.78))
	for x_off in [-6.5, 0.0, 6.5]:
		var buoy := Node3D.new()
		buoy.position = Vector3(x_off, ZONA_PERIHELIO.y, -0.5)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.24
		tm.outer_radius = 0.30
		tm.rings = 18
		tm.ring_segments = 8
		ring.mesh = tm
		ring.material_override = frame_mat
		buoy.add_child(ring)
		var core := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.18, 0.18, 0.18)
		core.mesh = cm
		core.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		var mat := VisualFX.make_textured_pbr(Color(1.0, 0.78, 0.30), 0.3, 0.25, Color(1.0, 0.65, 0.16), 1.35)
		core.material_override = mat
		buoy.add_child(core)
		perihelion_mats.append(mat)
		add_child(buoy)


func _instanciar_jugador() -> void:
	if not ResourceLoader.exists(SCENE_NAVE):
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
		rb.gravity_scale = 0.0
		rb.linear_velocity = Vector3(1.1, 0.55, 0.0)
		rb.angular_velocity = Vector3.ZERO
		rb.axis_lock_linear_z = true
		rb.axis_lock_angular_x = true
		rb.axis_lock_angular_y = true

	add_child(jugador)
	if jugador.has_method("set_camera_framing"):
		jugador.set_camera_framing(Vector3(1.5, 5.8, 28.5), Vector3(1.5, 5.8, 0.0), 56.0)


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


func get_perihelion_position() -> Vector3:
	return ZONA_PERIHELIO


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	if sol_estrella != null:
		sol_estrella.rotate_y(delta * 0.045)
	if corona_solar != null:
		var sc := 1.0 + 0.028 * sin(_pulse_time * 2.6)
		corona_solar.scale = Vector3.ONE * sc

	if mision_terminada or jugador == null:
		return

	var pos := jugador.global_position
	var to_sun := SOL_POS - pos
	var dist_sol := maxf(0.1, to_sun.length())
	var dir_sun := to_sun / dist_sol

	# Atracción gravitacional radial suave hacia el Sol (0.45 m/s^2)
	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		rb.apply_central_force(dir_sun * (rb.mass * 0.45))

	evaluate_thermal_and_scan_step(delta, dist_sol, dir_sun)

	_telemetria_sync_timer += delta
	if _telemetria_sync_timer >= 0.1:
		_telemetria_sync_timer = 0.0
		GameState.stats_actualizados.emit()


func evaluate_thermal_and_scan_step(delta: float, dist_sol_in: float = -1.0, dir_sun_in: Vector3 = Vector3.ZERO) -> Dictionary:
	if mision_terminada or jugador == null:
		return {}

	var pos := jugador.global_position
	var to_sun := SOL_POS - pos
	var dist_sol := dist_sol_in if dist_sol_in > 0.0 else maxf(0.1, to_sun.length())
	var dir_sun := dir_sun_in if dir_sun_in.length_squared() > 0.01 else (to_sun / dist_sol)

	var local_up := jugador.global_transform.basis.y
	local_up.z = 0.0
	local_up = local_up.normalized()

	var local_right := jugador.global_transform.basis.x
	local_right.z = 0.0
	local_right = local_right.normalized()

	var cos_shield := local_up.dot(dir_sun)
	var tiene_escudo := bool(GameState.sol_progreso.get("escudo_frontal", false))
	var escudo_alineado := tiene_escudo and cos_shield >= 0.88

	# Flujo solar crece inversamente a la cercanía al Sol
	var rad_base := clampf((33.0 - dist_sol) * 10.0, 25.0, 290.0)
	if dist_sol < RADIO_MIN_SEGURIDAD:
		rad_base += (RADIO_MIN_SEGURIDAD - dist_sol) * 85.0

	var factor_proteccion := 1.0
	if escudo_alineado:
		factor_proteccion = 0.10
	elif tiene_escudo and cos_shield >= 0.50:
		factor_proteccion = 0.50

	var fragiles := int(GameState.sol_progreso.get("piezas_fragiles", 0))
	var extra_fragil := float(fragiles) * 20.0 if not escudo_alineado else 0.0
	var enfriamiento := 10.0 + float(GameState.sol_progreso.get("enfriamiento_total", 0.0))

	var flujo_neto := rad_base * factor_proteccion + extra_fragil - enfriamiento
	var temp := clampf(float(GameState.telemetria.get("temperatura", 35.0)) + flujo_neto * delta, -20.0, 1500.0)
	GameState.telemetria["temperatura"] = temp
	GameState.telemetria["altitud"] = maxf(0.0, dist_sol - 8.4)

	var temp_pico := maxf(float(GameState.sol_progreso.get("temp_pico", 35.0)), temp)
	GameState.sol_progreso["temp_pico"] = temp_pico
	GameState.sol_progreso["radiacion_actual"] = rad_base * factor_proteccion
	GameState.sol_progreso["flujo_neto"] = flujo_neto
	GameState.sol_progreso["escudo_alineado"] = escudo_alineado
	GameState.sol_progreso["distancia_sol"] = dist_sol

	# Escaneo lateral en zona de perihelio
	var en_perihelio := dist_sol <= DIST_PERIHELIO_MAX
	if en_perihelio and not _tip_giro_emitido and float(GameState.sol_progreso.get("escaneo_progreso", 0.0)) < 100.0:
		_tip_giro_emitido = true
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"En perihelio: gira lateralmente para escanear la corona y vuelve a apuntar el Escudo al Sol.",
				"At perihelion: rotate sideways to scan the corona, then point the Shield back toward the Sun."
			),
			"warning"
		)

	var lado_spec := int(GameState.sol_progreso.get("espectrometro_lado", 0))
	var tiene_spec := bool(GameState.sol_progreso.get("tiene_espectrometro", false))
	var dot_right := local_right.dot(dir_sun)
	var sensor_expuesto := false
	if en_perihelio:
		if lado_spec > 0:
			sensor_expuesto = dot_right >= 0.65
		elif lado_spec < 0:
			sensor_expuesto = dot_right <= -0.65
		else:
			sensor_expuesto = absf(dot_right) >= 0.72

	var scan_prog := float(GameState.sol_progreso.get("escaneo_progreso", 0.0))
	var scan_activo := en_perihelio and sensor_expuesto and scan_prog < 100.0
	GameState.sol_progreso["escaneo_activo"] = scan_activo
	if scan_activo:
		var tasa_scan := 42.0 if tiene_spec else 22.0
		scan_prog = minf(100.0, scan_prog + tasa_scan * delta)
		GameState.sol_progreso["escaneo_progreso"] = scan_prog
		if scan_prog >= 100.0 and not _scan_completado_loggeado:
			_scan_completado_loggeado = true
			GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + (160 if tiene_spec else 90)
			GameState.registrar_decision(
				GameState.tr_es_en(
					"Escaneo lateral de la corona completado (100%%): orienta el Escudo al Sol para estabilizar temperatura (< %.0f°C)." % TEMP_ESTABILIZACION_VICTORIA,
					"Lateral corona scan completed (100%%): point the Shield toward the Sun to stabilize temperature (< %.0f°C)." % TEMP_ESTABILIZACION_VICTORIA
				)
			)
			GameState.emitir_alerta(
				GameState.tr_es_en(
					"¡Escaneo al 100%%! Regresa el Escudo al Sol para enfriar (< %.0f°C)." % TEMP_ESTABILIZACION_VICTORIA,
					"Scan at 100%%! Point the Shield back to the Sun to cool down (< %.0f°C)." % TEMP_ESTABILIZACION_VICTORIA
				),
				"info"
			)

	_actualizar_markers_perihelio(scan_prog, temp)

	# Alertas y fusión térmica > 1000 °C
	if temp >= TEMP_ALERTA and not _alerta_calor_emitida:
		_alerta_calor_emitida = true
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"¡TEMPERATURA CRÍTICA! Apunta el Escudo al Sol inmediatamente.",
				"CRITICAL TEMPERATURE! Point the Heat Shield at the Sun immediately."
			),
			"danger"
		)

	if temp > TEMP_CRITICA:
		if not _dano_critico_loggeado:
			_dano_critico_loggeado = true
			GameState.registrar_decision(
				GameState.tr_es_en(
					"Temperatura crítica superó 1000°C (%.0f°C): exposición sin Escudo al Sol derritiendo módulos." % temp,
					"Critical temperature exceeded 1000°C (%.0f°C): unshielded solar exposure is melting modules." % temp
				)
			)
		var sistema_danos := jugador.get_node_or_null("SistemaDanos")
		if sistema_danos != null:
			sistema_danos.integridad_casco = maxf(0.0, float(sistema_danos.integridad_casco) - 24.0 * delta)
			if sistema_danos.integridad_casco <= 0.0:
				_fallar_por_calor(temp)
				return {"temp": temp, "failed": true}

	if scan_prog >= 100.0 and escudo_alineado and temp <= TEMP_ESTABILIZACION_VICTORIA:
		_completar_mision_solar(temp_pico)
		return {"temp": temp, "completed": true}

	return {
		"temp": temp,
		"flujo_neto": flujo_neto,
		"escudo_alineado": escudo_alineado,
		"escaneo_activo": scan_activo,
		"escaneo_progreso": scan_prog
	}


func _actualizar_markers_perihelio(scan_prog: float, temp: float) -> void:
	var col := Color(1.0, 0.78, 0.25)
	if temp > TEMP_CRITICA:
		col = Color(1.0, 0.22, 0.18)
	elif scan_prog >= 100.0:
		col = Color(0.25, 0.95, 0.72)

	for mat in perihelion_mats:
		mat.albedo_color = col
		mat.emission = col


func _fallar_por_calor(temp_final: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	GameState.emitir_alerta(
		GameState.tr_es_en(
			"¡FUSIÓN ESTRUCTURAL (> 1000°C)! Sonda destruida por radiación solar.",
			"STRUCTURAL MELTDOWN (> 1000°C)! Probe destroyed by solar radiation."
		),
		"danger"
	)
	GameState.finalizar_mision(false, {
		"motivo": GameState.tr_es_en(
			"Temperatura extrema (%.0f°C > 1000°C) derritió los módulos por pérdida de orientación del Escudo Térmico." % temp_final,
			"Extreme temperature (%.0f°C > 1000°C) melted the modules due to lost Heat Shield orientation." % temp_final
		),
		"temp_pico": float(GameState.sol_progreso.get("temp_pico", temp_final)),
		"escaneo_progreso": float(GameState.sol_progreso.get("escaneo_progreso", 0.0))
	})


func _completar_mision_solar(temp_pico: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	var bonus_escudo := 40 if bool(GameState.sol_progreso.get("escudo_frontal", false)) else 0
	var bonus_rad := 30 if bool(GameState.sol_progreso.get("tiene_radiador", false)) else 0
	GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + bonus_escudo + bonus_rad

	GameState.registrar_decision(
		GameState.tr_es_en(
			"Sonda al Sol completada con temperatura estabilizada (pico %.0f°C, ciencia total %d)." % [
				temp_pico,
				int(GameState.telemetria.get("ciencia_obtenida", 0))
			],
			"Solar Probe completed with stabilized temperature (peak %.0f°C, total science %d)." % [
				temp_pico,
				int(GameState.telemetria.get("ciencia_obtenida", 0))
			]
		)
	)
	GameState.emitir_alerta(
		GameState.tr_es_en(
			"¡Sonda al Sol completada con éxito! Datos coronales asegurados.",
			"Solar Probe succeeded! Coronal data secured."
		),
		"info"
	)
	GameState.finalizar_mision(true, {
		"motivo": GameState.tr_es_en(
			"Escaneo coronal al 100%% completado y temperatura estabilizada (pico %.0f°C)." % temp_pico,
			"100%% coronal scan completed and temperature stabilized (peak %.0f°C)." % temp_pico
		),
		"temp_pico": temp_pico,
		"escaneo_progreso": 100.0,
		"escudo_frontal": bool(GameState.sol_progreso.get("escudo_frontal", false))
	})


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if mision_terminada or nave == null:
		return {"thrust": Vector2.ZERO, "rot": 0.0, "fine": false, "brake": true}

	var to_sun := SOL_POS - nave.global_position
	var dist_sol := maxf(0.1, to_sun.length())
	var dir_sun := to_sun / dist_sol
	var rot_escudo := wrapf(atan2(dir_sun.y, dir_sun.x) - PI * 0.5, -PI, PI)

	var scan_prog := float(GameState.sol_progreso.get("escaneo_progreso", 0.0))
	var temp := float(GameState.telemetria.get("temperatura", 35.0))
	if temp >= 640.0:
		_auto_enfriando = true
	elif temp <= 280.0:
		_auto_enfriando = false

	# Mantener órbita estable dentro del perihelio sin invadir RADIO_MIN_SEGURIDAD
	var destino := ZONA_PERIHELIO
	var diff := destino - nave.global_position
	var dist := diff.length()
	var vel_deseada := Vector2.ZERO
	if dist > 1.4:
		vel_deseada = Vector2(diff.x, diff.y).normalized() * clampf(dist * 0.55, 0.7, 3.8)
	if dist_sol < RADIO_MIN_SEGURIDAD + 0.9:
		vel_deseada -= Vector2(dir_sun.x, dir_sun.y) * 1.4

	var rot_obj := rot_escudo
	if scan_prog < 100.0 and dist_sol <= DIST_PERIHELIO_MAX and not _auto_enfriando:
		var lado_spec := int(GameState.sol_progreso.get("espectrometro_lado", 0))
		var side_sign := 1.0 if lado_spec >= 0 else -1.0
		rot_obj = wrapf(rot_escudo + side_sign * PI * 0.5, -PI, PI)

	return ControlVueloScript.calcular_autopiloto_velocidad(
		nave,
		vel_deseada,
		rot_obj,
		false,
		dist < 1.5 and scan_prog >= 100.0,
		0.0
	)


func _on_mision_finalizada(exito: bool, resumen: Dictionary) -> void:
	mision_terminada = true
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
