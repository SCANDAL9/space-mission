extends Node3D

## Mission 3: Sonda al Sol (Estilo Parker Solar Probe).
## Extreme proximity-dependent solar heat flux; frontal Escudo Térmico (0,1) must
## face the Sun (cos >= 0.88) to block 90% flux while radiators dissipate heat.
## Rotating sideways in perihelion exposes the probe to gather lateral spectroscopy
## data while rapidly spiking temperature toward > 1000 C melt threshold.

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")
const OrbitalPhysicsScript := preload("res://core/OrbitalPhysics2D5.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")
const VFXPoolScript := preload("res://core/VFXPool3D.gd")

const SCENE_NAVE := "res://scenes/nave/NaveJugador.tscn"
const SCENE_HUD := "res://scenes/ui/HUD.tscn"

const SOL_POS := Vector3(0.0, 10.2, 0.0)
const MU_SOL: float = 24.0
const RADIO_FOTOSFERA_LETAL: float = 2.2
const ZONA_PERIHELIO := Vector3(0.0, 4.2, 0.0)
const DIST_PERIHELIO_MAX: float = 8.8
const DIST_ESCAPE_SEGURO: float = 9.2
const RADIO_MIN_SEGURIDAD: float = 5.2
const TEMP_ALERTA: float = 750.0
const TEMP_CRITICA: float = 1000.0
const TEMP_ESTABILIZACION_VICTORIA: float = 300.0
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
var _cme_cooldown: float = 3.8
var _cme_warning_timer: float = 0.0
var _cme_active_timer: float = 0.0
var _cme_dir: Vector3 = Vector3.DOWN
var _cme_roar_played: bool = false
var _cme_beam: MeshInstance3D = null
var _cme_beam_mat: ShaderMaterial = null


func _ready() -> void:
	VisualFX.apply_world_environment(get_node_or_null("WorldEnvironment") as WorldEnvironment, "sol")
	_inicializar_gamestate()
	_configurar_sol_visual()
	_crear_campo_estrellas_y_perihelio()
	OrbitalDepotScript.spawnear_depositos_en_mision(self, "sol")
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
	_cme_cooldown = 3.8
	_cme_warning_timer = 0.0
	_cme_active_timer = 0.0
	_cme_roar_played = false

	GameState.telemetria["temperatura"] = 35.0
	GameState.sol_progreso["escaneo_progreso"] = 0.0
	GameState.sol_progreso["temp_pico"] = 35.0
	GameState.sol_progreso["escudo_alineado"] = true
	GameState.sol_progreso["escaneo_activo"] = false
	GameState.sol_progreso["cme_estado"] = "calma"
	GameState.stats_actualizados.emit()


func _configurar_sol_visual() -> void:
	if sol_estrella != null:
		sol_estrella.position = SOL_POS
		sol_estrella.material_override = VisualFX.make_solar_plasma_material(2.15)
		if sol_estrella.get_node_or_null("FotosferaColision") == null:
			var body := StaticBody3D.new()
			body.name = "FotosferaColision"
			var col := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = 2.1
			col.shape = sp
			body.add_child(col)
			sol_estrella.add_child(body)
	if corona_solar != null:
		corona_solar.material_override = VisualFX.make_solar_corona_material()


func _crear_campo_estrellas_y_perihelio() -> void:
	VisualFX.create_spherical_starfield(self, 780, 155.0, 20180812, true)

	# Arco orbital punteado de zona perihelio (evita confusión con planetas anillados)
	perihelion_mats.clear()
	var r_arc := 6.3
	for i in range(11):
		var ang := deg_to_rad(-135.0 + float(i) * 9.0)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.08, 0.08)
		seg.mesh = bm
		seg.position = SOL_POS + Vector3(cos(ang) * r_arc, sin(ang) * r_arc, -0.35)
		seg.rotation.z = ang + PI * 0.5
		var mat := VisualFX.make_textured_pbr(Color(1.0, 0.78, 0.30), 0.3, 0.25, Color(1.0, 0.65, 0.16), 1.4)
		seg.material_override = mat
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		perihelion_mats.append(mat)
		add_child(seg)

	# Chorro volumétrico aditivo shader-driven para eyecciones coronales CME (sin bordes rígidos ni tapas circulares)
	_cme_beam = MeshInstance3D.new()
	_cme_beam.name = "CMEFlareBeam"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.65
	cyl.bottom_radius = 0.55
	cyl.height = 10.2
	cyl.radial_segments = 28
	cyl.rings = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	_cme_beam.mesh = cyl
	var cme_sh := Shader.new()
	cme_sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float intensity = 1.0;
uniform float core_temp = 1.0;
void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float len_fade = smoothstep(0.0, 0.24, v) * smoothstep(1.0, 0.36, v);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float radial = pow(clamp(ndv, 0.0, 1.0), 1.9);
	float fil1 = sin(UV.x * 37.699 + TIME * 5.2 + v * 9.0) * 0.5 + 0.5;
	float fil2 = cos(UV.x * 18.849 - TIME * 7.8 + v * 15.0) * 0.5 + 0.5;
	float turb = mix(0.45, 1.35, fil1 * 0.65 + fil2 * 0.35);
	float alpha = clamp(len_fade * radial * turb * intensity, 0.0, 0.90);
	vec3 col_core = vec3(1.0, 0.92, 0.55);
	vec3 col_mid = vec3(1.0, 0.46, 0.10);
	vec3 col_edge = vec3(0.92, 0.18, 0.04);
	vec3 col = mix(col_edge, col_mid, smoothstep(0.05, 0.55, radial));
	col = mix(col, col_core, smoothstep(0.65, 1.0, radial * core_temp));
	ALBEDO = col * (1.6 + 1.8 * intensity);
	ALPHA = alpha;
}
"""
	_cme_beam_mat = ShaderMaterial.new()
	_cme_beam_mat.shader = cme_sh
	_cme_beam.material_override = _cme_beam_mat
	_cme_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cme_beam.visible = false
	add_child(_cme_beam)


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
		rb.linear_velocity = Vector3(1.85, 0.55, 0.0)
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


func obtener_aceleracion_orbital(pos_2d: Vector2) -> Vector2:
	return OrbitalPhysicsScript.compute_central_gravity(pos_2d - Vector2(SOL_POS.x, SOL_POS.y), MU_SOL, RADIO_FOTOSFERA_LETAL)


func get_cme_state() -> String:
	return str(GameState.sol_progreso.get("cme_estado", "calma"))


func trigger_cme_for_test(warning_s: float = 0.05) -> void:
	_cme_cooldown = 0.0
	_cme_active_timer = 0.0
	_cme_warning_timer = maxf(0.01, warning_s)
	_cme_roar_played = false
	_cme_dir = (jugador.global_position - SOL_POS).normalized() if jugador != null else Vector3.DOWN
	GameState.sol_progreso["cme_estado"] = "warning"
	GameState.emitir_alerta(
		GameState.tr_es_en(
			"¡ALERTA CME! Llamarada solar inminente: apunta el Escudo al Sol.",
			"CME ALERT! Incoming solar flare: point Heat Shield at the Sun."
		),
		"warning"
	)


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

	# Límite letal en la fotosfera solar
	if dist_sol < RADIO_FOTOSFERA_LETAL:
		GameState.telemetria["temperatura"] = 1500.0
		_fallar_por_calor(1500.0)
		return

	# Gravedad central 1/r² hacia el Sol (compatible con predictor RK2)
	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		var g2 := obtener_aceleracion_orbital(Vector2(pos.x, pos.y))
		rb.apply_central_force(Vector3(g2.x, g2.y, 0.0) * rb.mass)

	_actualizar_erupciones_cme(delta, pos, dir_sun)
	evaluate_thermal_and_scan_step(delta, dist_sol, dir_sun)

	_telemetria_sync_timer += delta
	if _telemetria_sync_timer >= 0.1:
		_telemetria_sync_timer = 0.0
		GameState.stats_actualizados.emit()


func _actualizar_erupciones_cme(delta: float, pos: Vector3, dir_sun: Vector3) -> void:
	if _cme_active_timer > 0.0:
		_cme_active_timer = maxf(0.0, _cme_active_timer - delta)
		GameState.sol_progreso["cme_estado"] = "active"
		if not _cme_roar_played:
			_cme_roar_played = true
			if has_node("/root/AudioFX"):
				get_node("/root/AudioFX").play_fx("cme_roar", 0.0)
			GameState.registrar_decision(GameState.tr_es_en("Llamarada solar CME impactando la sonda en perihelio.", "Solar CME flare impacting probe at perihelion."))
		VFXPoolScript.emit_cme_flare(self, SOL_POS + _cme_dir * 2.5, _cme_dir)
		if _cme_beam != null and _cme_beam_mat != null:
			_cme_beam.visible = true
			_cme_beam.global_position = SOL_POS + _cme_dir * 5.2
			_cme_beam.basis = Basis(Quaternion(Vector3.UP, _cme_dir))
			_cme_beam.scale = Vector3(1.0 + 0.14 * sin(_pulse_time * 16.0), 1.0, 1.0 + 0.14 * sin(_pulse_time * 16.0))
			_cme_beam_mat.set_shader_parameter("intensity", 1.15)
			_cme_beam_mat.set_shader_parameter("core_temp", 1.0)
		var escudo_ok := bool(GameState.sol_progreso.get("escudo_alineado", false))
		var boost_calor := 16.0 if escudo_ok else 68.0
		GameState.telemetria["temperatura"] = minf(1500.0, float(GameState.telemetria.get("temperatura", 35.0)) + boost_calor * delta)
		if jugador is RigidBody3D:
			var rb := jugador as RigidBody3D
			rb.apply_central_force(_cme_dir * rb.mass * 1.15)
			rb.apply_torque(Vector3(0.0, 0.0, sin(_pulse_time * 9.0) * rb.mass * 5.5))
		var sd := jugador.get_node_or_null("SistemaDanos")
		if sd != null and sd.has_method("desgastar_escudo_solar"):
			sd.desgastar_escudo_solar(delta * (1.2 if escudo_ok else 4.5))
		elif sd != null and sd.get("health_manager") != null:
			sd.health_manager.aplicar_dano_slot(Vector2i(0, 1), delta * (1.0 if escudo_ok else 4.0), GameState.tr_es_en("Desgaste por CME", "CME ablation"))
		if _cme_active_timer <= 0.0:
			_cme_cooldown = 7.5
			GameState.sol_progreso["cme_estado"] = "calma"
			if _cme_beam != null:
				_cme_beam.visible = false
		return

	if _cme_warning_timer > 0.0:
		_cme_warning_timer = maxf(0.0, _cme_warning_timer - delta)
		GameState.sol_progreso["cme_estado"] = "warning"
		if _cme_beam != null and _cme_beam_mat != null:
			_cme_beam.visible = true
			_cme_beam.global_position = SOL_POS + _cme_dir * 3.8
			_cme_beam.basis = Basis(Quaternion(Vector3.UP, _cme_dir))
			_cme_beam.scale = Vector3(0.48, 0.62, 0.48)
			_cme_beam_mat.set_shader_parameter("intensity", 0.52)
			_cme_beam_mat.set_shader_parameter("core_temp", 0.65)
		if _cme_warning_timer <= 0.0:
			_cme_active_timer = 1.6
			_cme_roar_played = false
		return

	if _cme_beam != null:
		_cme_beam.visible = false

	_cme_cooldown -= delta
	if _cme_cooldown <= 0.0:
		_cme_warning_timer = 2.8
		_cme_dir = (pos - SOL_POS).normalized()
		if _cme_dir.length_squared() < 0.01:
			_cme_dir = -dir_sun
		GameState.sol_progreso["cme_estado"] = "warning"
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"¡ALERTA CME! Eyección solar en 2.8 s — apunta el Escudo al Sol.",
				"CME ALERT! Solar flare in 2.8 s — point Heat Shield at the Sun."
			),
			"warning"
		)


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
					"Escaneo lateral de la corona completado (100%%): orienta el Escudo al Sol, enfría (< %.0f°C) y ejecuta encendido de escape (> %.1f m)." % [TEMP_ESTABILIZACION_VICTORIA, DIST_ESCAPE_SEGURO],
					"Lateral corona scan completed (100%%): point Shield at Sun, cool (< %.0f°C) and perform escape burn (> %.1f m)." % [TEMP_ESTABILIZACION_VICTORIA, DIST_ESCAPE_SEGURO]
				)
			)
			GameState.emitir_alerta(
				GameState.tr_es_en(
					"¡Escaneo 100%%! Apunta Escudo al Sol (< %.0f°C) y sal de la zona crítica." % TEMP_ESTABILIZACION_VICTORIA,
					"Scan 100%%! Point Shield at Sun (< %.0f°C) and burn out of critical zone." % TEMP_ESTABILIZACION_VICTORIA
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

	GameState.sol_progreso["distancia_escape_ok"] = dist_sol >= DIST_ESCAPE_SEGURO
	if scan_prog >= 100.0 and escudo_alineado and temp <= TEMP_ESTABILIZACION_VICTORIA and dist_sol >= DIST_ESCAPE_SEGURO:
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
	var cme_activa := get_cme_state() in ["warning", "active"]
	var demasiado_cerca := dist_sol < RADIO_MIN_SEGURIDAD + 0.45
	if temp >= 450.0 or cme_activa or demasiado_cerca:
		_auto_enfriando = true
	elif temp <= 240.0 and not cme_activa and not demasiado_cerca:
		_auto_enfriando = false

	# Mantener órbita kepleriana tangencial estable en perihelio (~6.2 m)
	var dir_sun2 := Vector2(dir_sun.x, dir_sun.y)
	var tangent := Vector2(-dir_sun2.y, dir_sun2.x)
	var r_target := 6.35
	var v_orb := sqrt(MU_SOL / maxf(dist_sol, 4.5))
	var radial_err := dist_sol - r_target
	var vel_radial := dir_sun2 * clampf(radial_err * 0.75, -1.6, 2.2)
	if dist_sol < RADIO_MIN_SEGURIDAD + 0.55:
		vel_radial = -dir_sun2 * clampf((RADIO_MIN_SEGURIDAD + 0.85 - dist_sol) * 2.2, 1.4, 3.6)
	var vel_deseada := Vector2.ZERO
	if scan_prog >= 100.0:
		# Encendido de escape fuera de la zona crítica manteniendo Escudo apuntando al Sol
		vel_deseada = tangent * maxf(v_orb * 1.45, 3.4) - dir_sun2 * 1.8
	else:
		vel_deseada = tangent * v_orb + vel_radial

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
		false,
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
