extends Node3D

## Mission 6: Earth Return & Recovery (Deorbit from LEO, hypersonic plasma blackout,
## sequential drogue + main parachutes, tactical landing on Mainland Tarmac vs Animated Ocean Waves).

const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const VFXPoolScript := preload("res://core/VFXPool3D.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")

const OCEAN_START_X: float = -2.0
const OCEAN_WAVE_SHADER := """
shader_type spatial;
uniform float time_sec = 0.0;
void vertex() {
	float w = sin(VERTEX.x * 1.4 + TIME * 2.6) * 0.14 + cos(VERTEX.z * 1.8 - TIME * 1.9) * 0.08;
	VERTEX.y += w;
}
void fragment() {
	float crest = clamp(0.5 + 0.5 * sin(UV.x * 28.0 + TIME * 2.4), 0.0, 1.0);
	ALBEDO = mix(vec3(0.03, 0.24, 0.46), vec3(0.18, 0.62, 0.84), crest * 0.45);
	ROUGHNESS = 0.18;
	METALLIC = 0.25;
}
"""

var jugador: RigidBody3D = null
var hud: CanvasLayer = null
var _world_env: WorldEnvironment = null

var desorbitado_iniciado: bool = false
var drogue_abierto: bool = false
var principal_abierto: bool = false
var amerizaje_realizado: bool = false
var _t_splash: float = 0.0
var _mision_terminada: bool = false
var _chute_visual: Node3D = null
var _temp_c: float = 20.0
var _temp_pico: float = 20.0
var _altura_piezas_bajas: float = -1.25


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "retorno_tierra":
		GameState.configurar_mision("retorno_tierra")
	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_retorno_tierra(0)
		GameState.preparar_vuelo()
	elif not GameState.telemetria.get("decisiones_log", []).is_empty() or float(GameState.telemetria.get("tiempo_mision_seg", 0.0)) > 0.01:
		GameState.preparar_vuelo()


func _ready() -> void:
	_inicializar_gamestate()
	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	VisualFX.apply_world_environment(_world_env, "retorno_tierra")
	_construir_escenario_retorno()

	_actualizar_altura_base()
	if GameState.has_signal("etapa_activada") and not GameState.etapa_activada.is_connected(_on_etapa_activada):
		GameState.etapa_activada.connect(_on_etapa_activada)


func _on_etapa_activada(_st: int) -> void:
	_actualizar_altura_base()


func _actualizar_altura_base() -> void:
	var min_gy := 0
	for item in GameState.piezas_instaladas:
		if item is Dictionary:
			min_gy = mini(min_gy, int((item.get("grid_pos", Vector2i.ZERO) as Vector2i).y))
	_altura_piezas_bajas = float(min_gy) * 0.9 - 0.35

	var nave_scene := load("res://scenes/nave/NaveJugador.tscn") as PackedScene
	jugador = nave_scene.instantiate() as RigidBody3D
	add_child(jugador)
	jugador.global_position = Vector3(-16.0, 34.0, 0.0)
	jugador.linear_velocity = Vector3(8.5, 0.0, 0.0)
	jugador.gravity_scale = 0.12

	var hud_scene := load("res://scenes/ui/HUD.tscn") as PackedScene
	if hud_scene != null:
		hud = hud_scene.instantiate() as CanvasLayer
		add_child(hud)

	GameState.telemetria["temperatura"] = 20.0
	GameState.telemetria["senal_tierra"] = 100.0
	GameState.telemetria["blackout_plasma"] = false
	GameState.telemetria["altitud"] = 34.0
	GameState.marte_progreso["paracaidas_equipado"] = _tiene_paracaidas()
	GameState.marte_progreso["paracaidas_desplegado"] = false
	GameState.luna_progreso["zona_objetivo"] = Vector2(10.0, 0.0)


func _construir_escenario_retorno() -> void:
	# Cielo estratosférico -> horizonte costero continuo
	var sky_plane := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(280.0, 180.0)
	sky_plane.mesh = sq
	sky_plane.position = Vector3(0.0, 48.0, -52.0)
	sky_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sky_sh := Shader.new()
	sky_sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	vec3 horizon = vec3(0.54, 0.76, 0.94);
	vec3 mid_sky = vec3(0.16, 0.38, 0.70);
	vec3 space_top = vec3(0.02, 0.05, 0.14);
	vec3 col = mix(horizon, mid_sky, smoothstep(0.0, 0.38, h));
	col = mix(col, space_top, smoothstep(0.36, 0.92, h));
	ALBEDO = col;
}
"""
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_sh
	sky_plane.material_override = sky_mat
	add_child(sky_plane)

	# Terreno costero continuo con transición orgánica pasto -> arena -> orilla húmeda
	var shore_mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var x_min := -132.0
	var x_max := 6.5
	var z_half := 24.0
	var nx := 36
	var nz := 8
	var h_at := func(xv: float) -> float:
		var t_slope := clampf((xv + 8.5) / 11.0, 0.0, 1.0)
		var s := t_slope * t_slope * (3.0 - 2.0 * t_slope)
		return lerpf(0.62, -1.65, s)
	for ix in range(nx):
		var u0 := float(ix) / float(nx)
		var u1 := float(ix + 1) / float(nx)
		var x0 := lerpf(x_min, x_max, u0)
		var x1 := lerpf(x_min, x_max, u1)
		var y0: float = h_at.call(x0)
		var y1: float = h_at.call(x1)
		for iz in range(nz):
			var v0 := float(iz) / float(nz)
			var v1 := float(iz + 1) / float(nz)
			var z0 := lerpf(-z_half, z_half, v0)
			var z1 := lerpf(-z_half, z_half, v1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(x0, y0, z0))
			st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(x0, y0, z1))
			st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(x1, y1, z1))
			st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(x0, y0, z0))
			st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(x1, y1, z1))
			st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3(x1, y1, z0))
	st.generate_normals()
	shore_mesh = st.commit()
	var coast := MeshInstance3D.new()
	coast.mesh = shore_mesh
	var coast_sh := Shader.new()
	coast_sh.code = """
shader_type spatial;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float grain = sin(wpos.x * 1.9 + sin(wpos.z * 0.7) * 1.3) * 0.5 + 0.5;
	float coast_t = smoothstep(-9.2, -3.4, wpos.x + (grain - 0.5) * 1.4);
	float wet_t = smoothstep(-2.4, 0.8, wpos.x + (grain - 0.5) * 0.6);
	vec3 grass = mix(vec3(0.18, 0.34, 0.18), vec3(0.26, 0.42, 0.22), grain);
	vec3 dry_sand = mix(vec3(0.76, 0.68, 0.50), vec3(0.84, 0.76, 0.58), grain * 0.6);
	vec3 wet_sand = vec3(0.46, 0.41, 0.30);
	vec3 col = mix(grass, dry_sand, coast_t);
	col = mix(col, wet_sand, wet_t);
	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.42, wet_t);
}
"""
	var coast_mat := ShaderMaterial.new()
	coast_mat.shader = coast_sh
	coast.material_override = coast_mat
	add_child(coast)

	var pad := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(8.5, 0.24, 6.5)
	pad.mesh = pm
	pad.position = Vector3(-12.0, 0.12, 0.0)
	pad.material_override = PartMeshFactoryScript.make_material(Color(0.32, 0.36, 0.42), 0.2, 0.65, Color(0.16, 0.88, 0.56), 0.35)
	add_child(pad)

	var seabed := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(160.0, 2.0, 46.0)
	seabed.mesh = sbm
	seabed.position = Vector3(72.0, -2.2, 0.0)
	seabed.material_override = PartMeshFactoryScript.make_material(Color(0.02, 0.14, 0.30), 0.1, 0.65)
	add_child(seabed)

	var oc_mesh := get_node_or_null("OceanoMesh") as MeshInstance3D
	if oc_mesh != null:
		var om := PlaneMesh.new()
		om.size = Vector2(150.0, 46.0)
		om.subdivide_width = 56
		om.subdivide_depth = 16
		oc_mesh.mesh = om
		oc_mesh.position = Vector3(71.0, 0.02, 0.0)
		var sh := Shader.new()
		sh.code = OCEAN_WAVE_SHADER
		var smat := ShaderMaterial.new()
		smat.shader = sh
		oc_mesh.material_override = smat


func _tiene_paracaidas() -> bool:
	for item in GameState.piezas_instaladas:
		var id_p := GameState.resolver_id_pieza(str(item.get("id_pieza", "")))
		if "paracaidas" in id_p:
			return true
	return false


func _tiene_flotadores() -> bool:
	for item in GameState.piezas_instaladas:
		if GameState.resolver_id_pieza(str(item.get("id_pieza", ""))) == "flotadores_amerizaje":
			return true
	return false


func _tiene_escudo() -> bool:
	for item in GameState.piezas_instaladas:
		if "escudo" in GameState.resolver_id_pieza(str(item.get("id_pieza", ""))):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if _mision_terminada or jugador == null:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_P:
		desplegar_paracaidas()


func desplegar_paracaidas() -> void:
	if not _tiene_paracaidas():
		GameState.emitir_alerta(GameState.tr_es_en("No hay paracaídas montados en la nave.", "No parachutes equipped on ship."), "warning")
		return
	var alt_m := maxf(0.0, jugador.global_position.y - 1.0)
	if alt_m > 24.0:
		GameState.emitir_alerta(GameState.tr_es_en("Demasiado alto para abrir paracaídas (>24 m).", "Too high to deploy chutes (>24 m)."), "warning")
		return
	if not drogue_abierto:
		drogue_abierto = true
		principal_abierto = alt_m <= 13.0
		GameState.marte_progreso["paracaidas_desplegado"] = true
		var afx := get_node_or_null("/root/AudioFX")
		if afx and afx.has_method("play_fx"):
			afx.play_fx("chute_snap", -1.0)
		GameState.emitir_alerta(GameState.tr_es_en("Paracaídas desplegados.", "Parachutes deployed."), "info")
		_crear_visual_paracaidas()
	elif not principal_abierto and alt_m <= 13.0:
		principal_abierto = true
		var afx2 := get_node_or_null("/root/AudioFX")
		if afx2 and afx2.has_method("play_fx"):
			afx2.play_fx("chute_snap", 0.0)


func _crear_visual_paracaidas() -> void:
	if _chute_visual != null or jugador == null:
		return
	_chute_visual = VisualFX.create_parachute_canopy(Vector3(0.0, 0.85, 0.0))
	jugador.add_child(_chute_visual)


func _physics_process(delta: float) -> void:
	if _mision_terminada or jugador == null:
		return

	var pos := jugador.global_position
	var vel := Vector2(jugador.linear_velocity.x, jugador.linear_velocity.y)
	var spd := vel.length()
	var alt_m := maxf(0.0, pos.y - 1.2)
	var rho := exp(-alt_m / 12.0) * 1.15 if alt_m < 28.0 else 0.02

	if not desorbitado_iniciado and vel.x < 6.2:
		desorbitado_iniciado = true

	jugador.gravity_scale = clampf(0.15 + (1.0 - clampf(alt_m / 30.0, 0.0, 1.0)) * 0.85, 0.15, 1.0)
	GameState.telemetria["altitud"] = alt_m
	GameState.telemetria["densidad_atmosferica"] = rho
	GameState.telemetria["distancia_objetivo"] = alt_m
	GameState.luna_progreso["distancia_zona"] = absf(pos.x - 10.0)
	GameState.luna_progreso["zona_direccion"] = Vector2(10.0 - pos.x, -pos.y).normalized()

	# Calentamiento hipersónico + blackout RF entre 14..26m a alta velocidad
	var target_temp := 20.0 + rho * spd * spd * (4.2 if not _tiene_escudo() else 2.2)
	_temp_c = lerpf(_temp_c, target_temp, clampf(delta * 2.4, 0.0, 1.0))
	_temp_pico = maxf(_temp_pico, _temp_c)
	var en_blackout := _temp_c > 320.0
	GameState.telemetria["temperatura"] = _temp_c
	GameState.telemetria["blackout_plasma"] = en_blackout
	GameState.telemetria["senal_tierra"] = 10.0 if en_blackout else 100.0
	GameState.telemetria["escudo_alineado"] = true

	if _world_env != null and _world_env.environment != null:
		var atm_f := clampf(1.0 - alt_m / 30.0, 0.0, 1.0)
		_world_env.environment.background_color = Color(0.02, 0.04, 0.09).lerp(Color(0.16, 0.38, 0.68), atm_f)

	# Despliegue automático seguro si está armado/equipado en modo automático
	if GameState.es_modo_automatico() and _tiene_paracaidas() and alt_m <= 16.0 and not principal_abierto:
		drogue_abierto = true
		if alt_m <= 12.0:
			principal_abierto = true
			GameState.marte_progreso["paracaidas_desplegado"] = true
			_crear_visual_paracaidas()

	# Frenado físico real de paracaídas en atmósfera (escalado por masa real del vehículo)
	if (drogue_abierto or principal_abierto) and rho > 0.05 and spd > 0.4:
		var k_chute := jugador.mass * (1.85 if principal_abierto else 0.45)
		var drag := -Vector3(vel.x, vel.y, 0.0).normalized() * (k_chute * rho * spd * spd)
		jugador.apply_central_force(drag)
		jugador.apply_torque(Vector3(0.0, 0.0, -jugador.rotation.z * jugador.mass * 1.6 - jugador.angular_velocity.z * jugador.mass * 0.9))

	# Amerizaje en océano (flotación animada + espuma) o aterrizaje en tierra firme
	var en_oceano := pos.x >= OCEAN_START_X
	var base_y := pos.y + _altura_piezas_bajas
	if base_y <= 0.45:
		if not amerizaje_realizado and en_oceano:
			amerizaje_realizado = true
			if DisplayServer.get_name() != "headless":
				VFXPoolScript.emit_ocean_splash(self, Vector3(pos.x, 0.1, 0.0), 1.2)
			var afx := get_node_or_null("/root/AudioFX")
			if afx and afx.has_method("play_fx"):
				afx.play_fx("splashdown", 0.0)
			if spd > (7.5 if _tiene_flotadores() else 4.8):
				_finalizar_retorno(false, GameState.tr_es_en("Impacto severo en océano (%.2f m/s)." % spd, "Hard ocean impact (%.2f m/s)." % spd))
				return
		if en_oceano:
			var submersion := clampf(0.45 - base_y, 0.0, 2.0)
			var buoy_mult := 1.45 if _tiene_flotadores() else 0.95
			jugador.apply_central_force(Vector3(0.0, submersion * jugador.mass * 22.0 * buoy_mult, 0.0))
			jugador.linear_velocity *= 0.88
			_t_splash += delta
			if _t_splash >= 0.40:
				_finalizar_retorno(true, GameState.tr_es_en("Amerizaje exitoso en Pacífico a %.2f m/s (Temp pico %.0f°C)." % [spd, _temp_pico], "Successful Pacific splashdown at %.2f m/s (Peak %.0f°C)." % [spd, _temp_pico]))
		elif spd <= 5.2:
			_t_splash += delta
			if _t_splash >= 0.40:
				_finalizar_retorno(true, GameState.tr_es_en("Aterrizaje en tierra firme a %.2f m/s (Temp pico %.0f°C)." % [spd, _temp_pico], "Mainland tarmac landing at %.2f m/s (Peak %.0f°C)." % [spd, _temp_pico]))
		else:
			_finalizar_retorno(false, GameState.tr_es_en("Impacto duro en tierra a %.2f m/s." % spd, "Hard ground impact at %.2f m/s." % spd))


func _finalizar_retorno(exito: bool, mot: String) -> void:
	if _mision_terminada:
		return
	_mision_terminada = true
	if exito:
		var sci_rec := 140 if (amerizaje_realizado and _tiene_flotadores()) else 100
		GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + sci_rec
	var rango := "S" if (exito and amerizaje_realizado and _tiene_flotadores() and _temp_pico < 650.0) else ("A" if exito else "D")
	GameState.finalizar_mision(exito, {
		"motivo": mot,
		"rango": rango,
		"amerizaje": amerizaje_realizado,
		"temp_pico": _temp_pico,
		"paracaidas_desplegado": principal_abierto or drogue_abierto,
		"combustible_restante": float(GameState.telemetria.get("combustible", 0.0))
	})


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if _mision_terminada or nave == null:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": true}
	var alt_m := maxf(0.0, nave.global_position.y - 1.2)
	if alt_m <= 22.0 and nave.has_method("separar_etapa_actual"):
		var min_st := 999
		var max_st := 1
		for item in GameState.piezas_instaladas:
			var st := maxi(1, int(item.get("stage", 1)))
			min_st = mini(min_st, st)
			max_st = maxi(max_st, st)
		if max_st > min_st and min_st == 1:
			nave.separar_etapa_actual()
	var vx_des := 3.2 if nave.global_position.x < 3.0 else 0.4
	var vel_des := Vector2(vx_des, -3.5)
	if alt_m > 22.0:
		vel_des = Vector2(3.6, -3.4)
	elif alt_m > 9.0:
		vel_des = Vector2(vx_des * 0.6, -2.6)
	else:
		vel_des = Vector2(0.2, -1.6)
	return ControlVueloScript.calcular_autopiloto_velocidad(nave, vel_des, 0.0, alt_m < 10.0, false, 0.0)
