extends Node3D

## Mission 0: Earth Launch -> LEO Orbit (9.81 m/s^2 surface gravity, exponential atmosphere,
## Max-Q angle-of-attack stress <= 18 deg, Stage 1 separation / fairing release, LEO insertion).

const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")
const RocketSolverScript := preload("res://core/RocketSolver.gd")

const TARGET_ORBIT_ALT_M: float = 38.0
const TARGET_ORBIT_VX: float = 8.0

var jugador: RigidBody3D = null
var hud: CanvasLayer = null
var _world_env: WorldEnvironment = null

var max_q_superado: bool = false
var meco_superado: bool = false
var _max_q_pico: float = 0.0
var _mision_terminada: bool = false
var _tiempo_en_leo: float = 0.0
var _pad_clamps_node: Node3D = null


func _ready() -> void:
	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	_construir_plataforma_tierra()

	var nave_scene := load("res://scenes/nave/NaveJugador.tscn") as PackedScene
	jugador = nave_scene.instantiate() as RigidBody3D
	add_child(jugador)
	jugador.global_position = Vector3(0.0, 4.6, 0.0)

	var hud_scene := load("res://scenes/ui/HUD.tscn") as PackedScene
	if hud_scene != null:
		hud = hud_scene.instantiate() as CanvasLayer
		add_child(hud)

	OrbitalDepotScript.spawnear_depositos_en_mision(self, "lanzamiento")
	GameState.telemetria["altitud"] = 0.0
	GameState.telemetria["densidad_atmosferica"] = 1.0
	GameState.telemetria["escudo_alineado"] = true

	var st: Dictionary = GameState.calcular_estadisticas_nave()
	if float(st.get("twr_mision", 1.5)) < 1.0:
		GameState.emitir_alerta(
			GameState.tr_es_en("TWR insuficiente en Tierra (<1.0): el cohete no despegará.", "Insufficient Earth TWR (<1.0): rocket cannot lift off."),
			"danger"
		)


func _construir_plataforma_tierra() -> void:
	var pad_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(88.0, 2.0, 8.0)
	pad_mesh.mesh = bm
	pad_mesh.position = Vector3(0.0, -1.0, 0.0)
	pad_mesh.material_override = PartMeshFactoryScript.make_material(Color(0.22, 0.34, 0.24), 0.05, 0.88)
	add_child(pad_mesh)

	var apron := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(12.0, 0.25, 6.0)
	apron.mesh = am
	apron.position = Vector3(0.0, 0.12, 0.0)
	apron.material_override = PartMeshFactoryScript.make_material(Color(0.32, 0.35, 0.40), 0.25, 0.72)
	add_child(apron)

	var tower := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.1, 10.0, 1.1)
	tower.mesh = tm
	tower.position = Vector3(-3.2, 5.0, -0.6)
	tower.material_override = PartMeshFactoryScript.make_material(Color(0.76, 0.28, 0.22), 0.45, 0.55)
	add_child(tower)

	for alt in [18.0, 32.0, 44.0]:
		var cloud := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(18.0, 1.2, 3.0)
		cloud.mesh = cm
		cloud.position = Vector3(14.0 if int(alt) % 2 == 0 else -16.0, alt, -12.0)
		cloud.material_override = PartMeshFactoryScript.make_material(Color(0.92, 0.96, 1.0, 0.45), 0.0, 0.95)
		add_child(cloud)

	_pad_clamps_node = tower


func _physics_process(delta: float) -> void:
	if _mision_terminada or jugador == null:
		return

	var alt_m := maxf(0.0, jugador.global_position.y - 3.6)
	var rho := exp(-alt_m / 20.0) if alt_m < 44.0 else 0.0
	var vel := Vector2(jugador.linear_velocity.x, jugador.linear_velocity.y)
	var q_dyn := 0.5 * rho * vel.length_squared()
	_max_q_pico = maxf(_max_q_pico, q_dyn)

	# Gravedad efectiva disminuye gradualmente al ganar velocidad/altitud orbital (orbital centrifugal relief)
	jugador.gravity_scale = clampf(1.0 - (alt_m / (TARGET_ORBIT_ALT_M + 2.0)) * 0.92, 0.05, 1.0)
	GameState.telemetria["altitud"] = alt_m
	GameState.telemetria["densidad_atmosferica"] = rho
	GameState.telemetria["presion_dinamica_q"] = q_dyn
	GameState.telemetria["distancia_objetivo"] = maxf(0.0, TARGET_ORBIT_ALT_M - alt_m)
	GameState.telemetria["luna_dist_zona"] = GameState.telemetria["distancia_objetivo"]
	GameState.luna_progreso["distancia_zona"] = GameState.telemetria["distancia_objetivo"]
	GameState.luna_progreso["zona_direccion"] = Vector2(TARGET_ORBIT_VX - vel.x, TARGET_ORBIT_ALT_M - alt_m).normalized()

	# Cielo pasa de azul diurno terrestre a negro espacial orbital
	if _world_env != null and _world_env.environment != null:
		var sky_f := clampf(alt_m / 36.0, 0.0, 1.0)
		_world_env.environment.background_color = Color(0.14, 0.34, 0.62).lerp(Color(0.01, 0.02, 0.05), sky_f)

	# Estrés Max-Q (10..28 m): vigilar ángulo de ataque <= 18 deg
	if alt_m >= 10.0 and alt_m <= 28.0 and vel.length() > 3.5:
		var nose_up := Vector2(jugador.global_transform.basis.y.x, jugador.global_transform.basis.y.y).normalized()
		var aoa_deg := rad_to_deg(absf(nose_up.angle_to(vel.normalized())))
		if aoa_deg > 18.0 and q_dyn > 12.0:
			var chm := get_node_or_null("/root/ComponentHealthManager")
			if chm != null and chm.has_method("aplicar_dano_slot") and not chm.estados_piezas.is_empty():
				var first_gp: Vector2i = chm.estados_piezas.keys()[0]
				chm.aplicar_dano_slot(first_gp, (aoa_deg - 18.0) * 0.45 * delta, "Estrés aerodinámico Max-Q")
			GameState.emitir_alerta(
				GameState.tr_es_en("¡Alerta Max-Q (AoA %.0f° > 18°)! Alinea la nariz al vector Prograde." % aoa_deg, "Max-Q Warning (AoA %.0f° > 18°)! Align nose toward Prograde." % aoa_deg),
				"warning"
			)

	if not max_q_superado and alt_m > 28.5:
		max_q_superado = true
		GameState.emitir_alerta(GameState.tr_es_en("Zona Max-Q superada con integridad.", "Cleared Max-Q window cleanly."), "info")

	if not meco_superado and int(GameState.telemetria.get("etapa_actual", 1)) >= 2:
		meco_superado = true

	# Órbita LEO conseguida
	if alt_m >= TARGET_ORBIT_ALT_M and absf(vel.x) >= TARGET_ORBIT_VX and absf(vel.y) <= 4.0:
		_tiempo_en_leo += delta
		if _tiempo_en_leo >= 0.30:
			_finalizar_ascenso(true)
	else:
		_tiempo_en_leo = 0.0


func _finalizar_ascenso(exito: bool) -> void:
	if _mision_terminada:
		return
	_mision_terminada = true
	if OrbitalDepotScript.tiene_capacidad_estacion(GameState.piezas_instaladas):
		OrbitalDepotScript.guardar_estacion_en_orbita(
			"lanzamiento",
			Vector2(jugador.global_position.x, jugador.global_position.y),
			GameState.piezas_instaladas,
			float(GameState.telemetria.get("combustible", 0.0)),
			float(GameState.telemetria.get("energia", 0.0)),
			"Estación LEO-1"
		)
	if exito:
		GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + (150 if (meco_superado and max_q_superado) else 100)
	var rango := "S" if (exito and meco_superado and max_q_superado) else ("A" if exito else "D")
	var mot := GameState.tr_es_en(
		"Órbita LEO estable alcanzada a %.1f m con velocidad orbital %.2f m/s (Max-Q pico %.1f)." % [float(GameState.telemetria.get("altitud", 0.0)), absf(jugador.linear_velocity.x), _max_q_pico],
		"Stable LEO orbit reached at %.1f m with orbital speed %.2f m/s (Peak Max-Q %.1f)." % [float(GameState.telemetria.get("altitud", 0.0)), absf(jugador.linear_velocity.x), _max_q_pico]
	)
	GameState.finalizar_mision(exito, {
		"motivo": mot,
		"rango": rango,
		"meco": meco_superado,
		"combustible_restante": float(GameState.telemetria.get("combustible", 0.0))
	})


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if _mision_terminada or nave == null:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": false, "fine": false}
	var alt_m := maxf(0.0, nave.global_position.y - 3.6)

	# Activar etapa superior cerca del apogeo/LEO donde el motor criogénico de vacío rinde al máximo
	var min_st := 999
	var max_st := 1
	for item in GameState.piezas_instaladas:
		var st := maxi(1, int(item.get("stage", 1)))
		min_st = mini(min_st, st)
		max_st = maxi(max_st, st)
	if alt_m >= 34.0 and max_st > min_st and min_st == 1 and nave.has_method("separar_etapa_actual"):
		nave.separar_etapa_actual()

	var vel_deseada := Vector2.ZERO
	var rot_obj := 0.0
	var comp_g := 0.5
	if alt_m < 14.0:
		# Despegue vertical puro a través de la baja atmósfera
		vel_deseada = Vector2(0.0, 9.5)
		rot_obj = 0.0
		comp_g = 3.2
	elif alt_m < 32.0:
		# Gravity turn suave hacia el este (<= 14 deg AoA)
		vel_deseada = Vector2(4.0, 9.2)
		rot_obj = deg_to_rad(-14.0)
		comp_g = 2.4
	elif alt_m < TARGET_ORBIT_ALT_M:
		# Ascenso final manteniendo componente vertical positivo
		vel_deseada = Vector2(TARGET_ORBIT_VX, 5.5)
		rot_obj = deg_to_rad(-34.0)
		comp_g = 1.6
	else:
		# Circularización horizontal en LEO sin perder altitud
		vel_deseada = Vector2(TARGET_ORBIT_VX + 1.4, 0.4)
		rot_obj = deg_to_rad(-58.0)
		comp_g = 0.5

	return ControlVueloScript.calcular_autopiloto_velocidad(nave, vel_deseada, rot_obj, false, false, comp_g)
