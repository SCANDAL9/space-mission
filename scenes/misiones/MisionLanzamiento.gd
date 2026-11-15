extends Node3D

## Mission 0: Earth Launch -> LEO Orbit (9.81 m/s^2 surface gravity, exponential atmosphere,
## Max-Q angle-of-attack stress <= 18 deg, Stage 1 separation / fairing release, LEO insertion).

const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")
const RocketSolverScript := preload("res://core/RocketSolver.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")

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


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "lanzamiento":
		GameState.configurar_mision("lanzamiento")
	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_lanzamiento(0)
		GameState.preparar_vuelo()
	elif not GameState.telemetria.get("decisiones_log", []).is_empty() or float(GameState.telemetria.get("tiempo_mision_seg", 0.0)) > 0.01:
		GameState.preparar_vuelo()


func _ready() -> void:
	_inicializar_gamestate()
	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	VisualFX.apply_world_environment(_world_env, "lanzamiento")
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
	# Cielo atmosférico vertical (horizonte celeste -> estratosfera azul profunda)
	var sky_plane := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(260.0, 180.0)
	sky_plane.mesh = sq
	sky_plane.position = Vector3(0.0, 52.0, -48.0)
	sky_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sky_sh := Shader.new()
	sky_sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	vec3 horizon = vec3(0.58, 0.78, 0.94);
	vec3 mid_sky = vec3(0.18, 0.44, 0.76);
	vec3 space_top = vec3(0.02, 0.05, 0.14);
	vec3 col = mix(horizon, mid_sky, smoothstep(0.0, 0.42, h));
	col = mix(col, space_top, smoothstep(0.38, 0.95, h));
	ALBEDO = col;
}
"""
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_sh
	sky_plane.material_override = sky_mat
	add_child(sky_plane)

	var pad_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(140.0, 2.0, 28.0)
	pad_mesh.mesh = bm
	pad_mesh.position = Vector3(0.0, -1.0, 0.0)
	pad_mesh.material_override = VisualFX.make_textured_pbr(Color(0.20, 0.34, 0.22), 0.05, 0.92, Color.BLACK, 0.0, "earth_grass", 0.5, 2.2, 0.2, Vector3(12.0, 1.0, 3.0))
	add_child(pad_mesh)

	var apron := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(14.0, 0.34, 8.0)
	apron.mesh = am
	apron.position = Vector3(0.0, 0.14, 0.0)
	apron.material_override = VisualFX.make_textured_pbr(Color(0.30, 0.33, 0.38), 0.25, 0.74, Color.BLACK, 0.0, "concrete_pad")
	add_child(apron)

	var trench := MeshInstance3D.new()
	var trm := BoxMesh.new()
	trm.size = Vector3(3.6, 0.16, 4.4)
	trench.mesh = trm
	trench.position = Vector3(0.0, 0.26, 0.0)
	trench.material_override = VisualFX.make_titanium_material(Color(0.14, 0.16, 0.20))
	add_child(trench)

	# Torre umbilical reticulada de acero + grúa superior + brazo umbilical
	var tower := Node3D.new()
	tower.name = "UmbilicalGantry"
	tower.position = Vector3(-3.3, 0.0, -0.4)
	var steel_mat := VisualFX.make_titanium_material(Color(0.34, 0.38, 0.44))
	var orange_mat := PartMeshFactoryScript.make_material(Color(0.84, 0.34, 0.16), 0.4, 0.52)
	for cx in [-0.52, 0.52]:
		for cz in [-0.52, 0.52]:
			var col := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.16, 10.6, 0.16)
			col.mesh = cm
			col.position = Vector3(cx, 5.3, cz)
			col.material_override = steel_mat
			tower.add_child(col)
	for h_lvl in [1.4, 3.2, 5.0, 6.8, 8.6, 10.2]:
		var plat_b := MeshInstance3D.new()
		var pm_b := BoxMesh.new()
		pm_b.size = Vector3(1.24, 0.14, 1.24)
		plat_b.mesh = pm_b
		plat_b.position = Vector3(0.0, h_lvl, 0.0)
		plat_b.material_override = orange_mat if h_lvl >= 8.5 else steel_mat
		tower.add_child(plat_b)
	for arm_y in [4.8, 7.6]:
		var arm := MeshInstance3D.new()
		var am_s := BoxMesh.new()
		am_s.size = Vector3(2.2, 0.16, 0.20)
		arm.mesh = am_s
		arm.position = Vector3(1.4, arm_y, 0.25)
		arm.material_override = orange_mat
		tower.add_child(arm)
	add_child(tower)

	var cloud_mat := PartMeshFactoryScript.make_material(Color(0.95, 0.97, 1.0, 0.52), 0.0, 0.95)
	for cluster in [Vector3(-12.5, 11.5, -24.0), Vector3(11.5, 12.5, -24.0), Vector3(17.0, 38.0, -24.0)]:
		for off in [Vector3(-2.0, 0.0, 0.0), Vector3(0.0, 0.65, 0.4), Vector3(2.1, -0.1, -0.2)]:
			var puff := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 2.1
			sm.height = 1.8
			puff.mesh = sm
			puff.position = cluster + off
			puff.material_override = cloud_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(puff)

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
