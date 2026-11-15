class_name ControlVuelo
extends Node

## Propulsion, RCS fine maneuvers, SAS angular damping, resource consumption,
## asymmetric CoM torque, autopilot strategy interface (+ generic fallback),
## audio/plume telemetry, and trajectory/impact predictor.

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")

const TRAJECTORY_POINTS: int = 20
const TRAJECTORY_STEP_SEC: float = 0.22
const FINE_THRUST_FACTOR: float = 0.24
const FINE_ROT_FACTOR: float = 0.42

var _nave: RigidBody3D = null
var _empuje_principal: float = 300.0
var _empuje_rcs: float = 180.0
var _consumo_comb_por_seg: float = 2.0
var _consumo_energia_motor: float = 2.0
var _generacion_solar_por_seg: float = 0.0
var _tiene_rcs_fino: bool = false
var _com_offset: Vector2 = Vector2.ZERO

var modo_fino_activo: bool = false
var sas_activo: bool = false
var _sin_combustible_reportado: bool = false
var _sin_energia_reportado: bool = false
var _trayectoria_mesh: ImmediateMesh = null
var _trayectoria_node: MeshInstance3D = null
var _reticle_node: MeshInstance3D = null
var _latencia_entrada_seg: float = 0.0
var _reloj_vuelo: float = 0.0
var _cola_comandos: Array[Dictionary] = []
var _comando_diferido_actual: Dictionary = {
	"main": 0.0,
	"rev": 0.0,
	"left": 0.0,
	"right": 0.0,
	"rot_l": 0.0,
	"rot_r": 0.0,
	"brake": false
}


func configurar_propulsion(nave: RigidBody3D) -> void:
	_nave = nave
	_leer_capacidades_de_gamestate()
	_preparar_linea_trayectoria()
	_preparar_reticula_impacto()


func _leer_capacidades_de_gamestate() -> void:
	var empuje_motores: float = 0.0
	var empuje_fino_acum: float = 0.0
	var consumo_comb: float = 0.0
	var energia_neta: float = 0.0
	_tiene_rcs_fino = false

	for item in GameState.piezas_instaladas:
		var id_pieza := str(item.get("id_pieza", ""))
		if not GameState.catalogo_piezas.has(id_pieza):
			continue
		var datos: Dictionary = GameState.catalogo_piezas[id_pieza]
		var tipo := str(datos.get("tipo", ""))
		var e_val := float(datos.get("energia", 0.0))

		if e_val > 0.0:
			energia_neta += e_val * 0.25

		if tipo == "motor":
			empuje_motores += float(datos.get("empuje", 0.0))
			consumo_comb += float(datos.get("consumo_comb", 2.0))
			if e_val < 0.0:
				_consumo_energia_motor += absf(e_val) * 0.25
			if bool(datos.get("es_rcs_fino", false)):
				_tiene_rcs_fino = true
				empuje_fino_acum += float(datos.get("empuje_fino", 90.0))

	var masa_ref: float = _nave.mass if _nave != null else 1200.0
	var gravedad: float = float(GameState.obtener_config_mision_actual().get("gravedad", 0.0))
	if gravedad > 0.0:
		_empuje_principal = maxf(600.0, empuje_motores * 4.8)
		_empuje_rcs = maxf(masa_ref * 1.45, empuje_motores * 1.6)
	else:
		_empuje_principal = maxf(masa_ref * 2.8, empuje_motores * 2.5)
		_empuje_rcs = maxf(masa_ref * 2.2, empuje_fino_acum * 4.5 if _tiene_rcs_fino else empuje_motores * 1.1)
	_consumo_comb_por_seg = maxf(0.8, consumo_comb * 0.35)
	_generacion_solar_por_seg = energia_neta
	_com_offset = GameState.telemetria.get("centro_masa_offset", Vector2.ZERO)

	modo_fino_activo = false
	sas_activo = bool(GameState.telemetria.get("sas_activo", false))
	GameState.iss_progreso["modo_fino_activo"] = modo_fino_activo

	var stats_actuales: Dictionary = GameState.calcular_estadisticas_nave()
	_latencia_entrada_seg = float(stats_actuales.get("latencia_entrada_seg", 0.0)) if GameState.mision_actual == "marte" else 0.0
	_reloj_vuelo = 0.0
	_cola_comandos.clear()
	_comando_diferido_actual = {
		"main": 0.0,
		"rev": 0.0,
		"left": 0.0,
		"right": 0.0,
		"rot_l": 0.0,
		"rot_r": 0.0,
		"brake": false
	}


func obtener_latencia_seg() -> float:
	return _latencia_entrada_seg


func _preparar_linea_trayectoria() -> void:
	if _nave == null:
		return
	_trayectoria_node = _nave.get_node_or_null("TrayectoriaLine") as MeshInstance3D
	if _trayectoria_node == null:
		return
	_trayectoria_mesh = ImmediateMesh.new()
	_trayectoria_node.mesh = _trayectoria_mesh
	_trayectoria_node.material_override = PartMeshFactoryScript.make_material(
		Color(0.35, 0.9, 1.0, 0.8),
		0.0,
		1.0,
		Color(0.25, 0.85, 1.0),
		1.25
	)


func _preparar_reticula_impacto() -> void:
	if _nave == null:
		return
	_reticle_node = _nave.get_node_or_null("ImpactReticle") as MeshInstance3D
	if _reticle_node == null:
		_reticle_node = MeshInstance3D.new()
		_reticle_node.name = "ImpactReticle"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.72
		cyl.bottom_radius = 0.82
		cyl.height = 0.06
		cyl.radial_segments = 24
		_reticle_node.mesh = cyl
		_reticle_node.material_override = PartMeshFactoryScript.make_material(
			Color(0.22, 0.88, 1.0, 0.75), 0.1, 0.4, Color(0.2, 0.88, 1.0), 1.4
		)
		_reticle_node.visible = false
		_nave.add_child(_reticle_node)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pilot") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F):
		var nuevo := GameState.alternar_modo_piloto()
		GameState.emitir_alerta(
			GameState.tr_ui("pilot_switched_auto" if nuevo == "auto" else "pilot_switched_manual"),
			"info"
		)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_sas"):
		sas_activo = not sas_activo
		GameState.telemetria["sas_activo"] = sas_activo
		AudioFX.play_ui("click")
		GameState.stats_actualizados.emit()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_fine_rcs"):
		modo_fino_activo = not modo_fino_activo
		GameState.iss_progreso["modo_fino_activo"] = modo_fino_activo
		var estado_str := GameState.tr_es_en("ACTIVADO", "ENABLED") if modo_fino_activo else GameState.tr_es_en("DESACTIVADO", "DISABLED")
		AudioFX.play_ui("click")
		GameState.emitir_alerta(
			GameState.tr_es_en("Modo RCS Fino %s.", "Fine RCS Mode %s.") % estado_str,
			"info"
		)
		GameState.stats_actualizados.emit()


static func calcular_autopiloto_velocidad(nave: RigidBody3D, vel_deseada: Vector2, rot_objetivo_z: float = 0.0, fine: bool = false, usar_freno: bool = false, comp_gravedad: float = 0.0) -> Dictionary:
	var err_rot := wrapf(rot_objetivo_z - nave.rotation.z, -PI, PI)
	var rot_cmd := clampf(err_rot * 3.1 - nave.angular_velocity.z * 1.45, -1.0, 1.0)
	var rot_l := clampf(rot_cmd, 0.0, 1.0) if rot_cmd > 0.03 else 0.0
	var rot_r := clampf(-rot_cmd, 0.0, 1.0) if rot_cmd < -0.03 else 0.0

	var vel_actual := Vector2(nave.linear_velocity.x, nave.linear_velocity.y)
	var dv := vel_deseada - vel_actual
	if comp_gravedad > 0.0:
		dv.y += comp_gravedad

	var local_up_3d := nave.global_transform.basis.y
	var local_up := Vector2(local_up_3d.x, local_up_3d.y).normalized()
	var local_right_3d := nave.global_transform.basis.x
	var local_right := Vector2(local_right_3d.x, local_right_3d.y).normalized()

	var gain_main: float = 0.72 if fine else 0.95
	var gain_rcs: float = 0.95 if fine else 1.25
	var proj_up := dv.dot(local_up)
	var proj_right := dv.dot(local_right)

	var in_main: float = clampf(proj_up * gain_main, 0.0, 1.0) if proj_up > 0.08 else 0.0
	var in_rev: float = clampf(-proj_up * gain_rcs, 0.0, 1.0) if proj_up < -0.10 else 0.0
	var in_right: float = clampf(proj_right * gain_rcs, 0.0, 1.0) if proj_right > 0.08 else 0.0
	var in_left: float = clampf(-proj_right * gain_rcs, 0.0, 1.0) if proj_right < -0.08 else 0.0

	return {
		"main": in_main,
		"rev": in_rev,
		"left": in_left,
		"right": in_right,
		"rot_l": rot_l,
		"rot_r": rot_r,
		"brake": usar_freno,
		"fine": fine
	}


func _calcular_comando_autopiloto_generico(_delta: float) -> Dictionary:
	var gravedad: float = float(GameState.obtener_config_mision_actual().get("gravedad", 0.0))
	var comp_g: float = gravedad * 0.45 if gravedad > 0.0 else 0.0
	var target_vel := Vector2(0.0, -0.8) if gravedad > 0.0 else Vector2.ZERO
	return calcular_autopiloto_velocidad(_nave, target_vel, 0.0, false, _nave.linear_velocity.length() > 3.5, comp_g)


func _physics_process(delta: float) -> void:
	if _nave == null:
		return

	GameState.telemetria["tiempo_mision_seg"] = float(GameState.telemetria.get("tiempo_mision_seg", 0.0)) + delta
	sas_activo = bool(GameState.telemetria.get("sas_activo", sas_activo))

	var energia_actual: float = float(GameState.telemetria.get("energia", 0.0))
	var energia_max: float = float(GameState.telemetria.get("energia_max", 100.0))
	var iluminacion: float = clampf(float(GameState.telemetria.get("iluminacion_solar", 1.0)), 0.0, 1.0)
	if _generacion_solar_por_seg > 0.0 and iluminacion > 0.0 and energia_actual < energia_max:
		energia_actual = minf(energia_max, energia_actual + _generacion_solar_por_seg * iluminacion * delta)
		GameState.telemetria["energia"] = energia_actual

	var comb_actual: float = float(GameState.telemetria.get("combustible", 0.0))

	var raw_main := 0.0
	var raw_rev := 0.0
	var raw_left := 0.0
	var raw_right := 0.0
	var raw_rot_l := 0.0
	var raw_rot_r := 0.0
	var raw_braking := false

	if GameState.es_modo_automatico():
		var mision_node := _nave.get_parent()
		var cmd: Dictionary = {}
		if mision_node != null and mision_node.has_method("obtener_comando_autopiloto"):
			cmd = mision_node.obtener_comando_autopiloto(_nave, delta)
		else:
			cmd = _calcular_comando_autopiloto_generico(delta)
		raw_main = clampf(float(cmd.get("main", 0.0)), 0.0, 1.0)
		raw_rev = clampf(float(cmd.get("rev", 0.0)), 0.0, 1.0)
		raw_left = clampf(float(cmd.get("left", 0.0)), 0.0, 1.0)
		raw_right = clampf(float(cmd.get("right", 0.0)), 0.0, 1.0)
		raw_rot_l = clampf(float(cmd.get("rot_l", 0.0)), 0.0, 1.0)
		raw_rot_r = clampf(float(cmd.get("rot_r", 0.0)), 0.0, 1.0)
		raw_braking = bool(cmd.get("brake", false))
		var auto_fine := bool(cmd.get("fine", false))
		if modo_fino_activo != auto_fine:
			modo_fino_activo = auto_fine
			GameState.iss_progreso["modo_fino_activo"] = modo_fino_activo
	else:
		raw_main = Input.get_action_strength("thrust_main")
		raw_rev = Input.get_action_strength("thrust_reverse")
		raw_left = Input.get_action_strength("rcs_left")
		raw_right = Input.get_action_strength("rcs_right")
		raw_rot_l = Input.get_action_strength("rotate_left")
		raw_rot_r = Input.get_action_strength("rotate_right")
		raw_braking = Input.is_action_pressed("action_primary")

	var in_main := raw_main
	var in_rev := raw_rev
	var in_left := raw_left
	var in_right := raw_right
	var in_rot_l := raw_rot_l
	var in_rot_r := raw_rot_r
	var braking := raw_braking

	if _latencia_entrada_seg > 0.0:
		_reloj_vuelo += delta
		var cmd_activo := (raw_main > 0.05 or raw_rev > 0.05 or raw_left > 0.05 or raw_right > 0.05 or raw_rot_l > 0.05 or raw_rot_r > 0.05 or raw_braking)
		_cola_comandos.append({
			"exec_t": _reloj_vuelo + _latencia_entrada_seg,
			"main": raw_main,
			"rev": raw_rev,
			"left": raw_left,
			"right": raw_right,
			"rot_l": raw_rot_l,
			"rot_r": raw_rot_r,
			"brake": raw_braking,
			"activo": cmd_activo
		})
		while not _cola_comandos.is_empty() and float(_cola_comandos[0].get("exec_t", 0.0)) <= _reloj_vuelo + 0.0001:
			_comando_diferido_actual = _cola_comandos.pop_front()
		in_main = float(_comando_diferido_actual.get("main", 0.0))
		in_rev = float(_comando_diferido_actual.get("rev", 0.0))
		in_left = float(_comando_diferido_actual.get("left", 0.0))
		in_right = float(_comando_diferido_actual.get("right", 0.0))
		in_rot_l = float(_comando_diferido_actual.get("rot_l", 0.0))
		in_rot_r = float(_comando_diferido_actual.get("rot_r", 0.0))
		braking = bool(_comando_diferido_actual.get("brake", false))

		var pendientes_activos := 0
		for item in _cola_comandos:
			if bool(item.get("activo", false)):
				pendientes_activos += 1
		GameState.marte_progreso["comandos_en_cola"] = pendientes_activos
		GameState.marte_progreso["latencia_seg"] = _latencia_entrada_seg

	var hay_demanda_empuje: bool = (in_main > 0.05 or in_rev > 0.05 or in_left > 0.05 or in_right > 0.05 or in_rot_l > 0.05 or in_rot_r > 0.05 or (braking and _nave.linear_velocity.length() > 0.02))

	var escala_empuje: float = 1.0
	var escala_rot: float = 1.0
	if modo_fino_activo:
		escala_empuje = FINE_THRUST_FACTOR if _tiene_rcs_fino else 0.45
		escala_rot = FINE_ROT_FACTOR

	var puede_propulsar: bool = true
	if hay_demanda_empuje and comb_actual <= 0.0:
		puede_propulsar = false
		if not _sin_combustible_reportado:
			_sin_combustible_reportado = true
			GameState.emitir_alerta(GameState.tr_ui("flight_no_fuel_al"), "danger")
			GameState.registrar_decision(GameState.tr_ui("flight_no_fuel_dec"))

	if hay_demanda_empuje and energia_actual <= 0.0:
		puede_propulsar = false
		if not _sin_energia_reportado:
			_sin_energia_reportado = true
			GameState.emitir_alerta(GameState.tr_ui("flight_no_bat_al"), "danger")
			GameState.registrar_decision(GameState.tr_ui("flight_no_bat_dec"))

	# SAS angular stabilizer when user enabled SAS in manual mode and is not commanding rotation
	if sas_activo and not GameState.es_modo_automatico() and energia_actual > 0.0 and absf(in_rot_l - in_rot_r) <= 0.05 and absf(_nave.angular_velocity.z) > 0.02:
		_nave.angular_velocity.z = lerpf(_nave.angular_velocity.z, 0.0, clampf(delta * 3.8, 0.0, 1.0))
		energia_actual = maxf(0.0, energia_actual - 0.35 * delta)
		GameState.telemetria["energia"] = energia_actual

	var empujando_principal: bool = false
	var rcs_level: float = 0.0
	if puede_propulsar and hay_demanda_empuje:
		var local_up := _nave.global_transform.basis.y
		local_up.z = 0.0
		local_up = local_up.normalized()

		var local_right := _nave.global_transform.basis.x
		local_right.z = 0.0
		local_right = local_right.normalized()

		var fuerza_total := Vector3.ZERO
		if in_main > 0.05:
			fuerza_total += local_up * (_empuje_principal * escala_empuje * in_main)
			empujando_principal = true
		if in_rev > 0.05:
			fuerza_total -= local_up * (_empuje_rcs * escala_empuje * in_rev)
			rcs_level = maxf(rcs_level, in_rev)
		if in_right > 0.05:
			fuerza_total += local_right * (_empuje_rcs * escala_empuje * in_right)
			rcs_level = maxf(rcs_level, in_right)
		if in_left > 0.05:
			fuerza_total -= local_right * (_empuje_rcs * escala_empuje * in_left)
			rcs_level = maxf(rcs_level, in_left)

		if braking:
			var vel := Vector3(_nave.linear_velocity.x, _nave.linear_velocity.y, 0.0)
			if vel.length() > 0.01:
				fuerza_total += -vel.normalized() * minf(_empuje_rcs * 1.4, vel.length() * _nave.mass * 3.0)
				rcs_level = maxf(rcs_level, 0.7)
			_nave.angular_velocity.z = lerpf(_nave.angular_velocity.z, 0.0, clampf(delta * 4.5, 0.0, 1.0))

		if fuerza_total.length() > 0.0:
			_nave.apply_central_force(fuerza_total)

		if absf(_com_offset.x) > 0.05 and absf(in_main - in_rev) > 0.05:
			var torque_asimetria: float = -_com_offset.x * (_empuje_principal * escala_empuje) * (in_main - in_rev) * 0.65
			_nave.apply_torque(Vector3(0.0, 0.0, torque_asimetria))

		var rot_input := in_rot_l - in_rot_r
		if absf(rot_input) > 0.05:
			var torque_rcs := rot_input * (_nave.mass * 1.35 * escala_rot)
			_nave.apply_torque(Vector3(0.0, 0.0, torque_rcs))
			rcs_level = maxf(rcs_level, absf(rot_input) * 0.6)

		var factor_consumo := 0.35 if modo_fino_activo else 1.0
		comb_actual = maxf(0.0, comb_actual - _consumo_comb_por_seg * factor_consumo * delta)
		GameState.telemetria["combustible"] = comb_actual

		var gasto_energia := (1.2 + _consumo_energia_motor) * factor_consumo * delta
		energia_actual = maxf(0.0, energia_actual - gasto_energia)
		GameState.telemetria["energia"] = energia_actual

	var main_strength := (in_main if (empujando_principal and puede_propulsar) else 0.0)
	if _nave.has_method("actualizar_impulsores"):
		_nave.actualizar_impulsores(main_strength, in_rev if puede_propulsar else 0.0, in_left if puede_propulsar else 0.0, in_right if puede_propulsar else 0.0, modo_fino_activo)
	elif _nave.has_method("set_pluma_activa"):
		_nave.set_pluma_activa(empujando_principal and puede_propulsar, modo_fino_activo)

	var audio_fx := get_node_or_null("/root/AudioFX")
	if audio_fx != null and audio_fx.has_method("set_thruster_loop"):
		audio_fx.set_thruster_loop(main_strength, rcs_level if puede_propulsar else 0.0)

	GameState.telemetria["velocidad"] = Vector2(_nave.linear_velocity.x, _nave.linear_velocity.y)
	_actualizar_linea_trayectoria()


func _actualizar_linea_trayectoria() -> void:
	if _trayectoria_mesh == null or _trayectoria_node == null or _nave == null:
		return
	_trayectoria_mesh.clear_surfaces()

	if float(GameState.telemetria.get("senal_tierra", 100.0)) <= 5.0:
		_trayectoria_node.visible = false
		if _reticle_node != null:
			_reticle_node.visible = false
		return
	_trayectoria_node.visible = true

	var vel := _nave.linear_velocity
	vel.z = 0.0
	if vel.length() < 0.08:
		if _reticle_node != null:
			_reticle_node.visible = false
		return

	_trayectoria_node.global_rotation = Vector3.ZERO
	_trayectoria_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var grav_y := -float(GameState.obtener_config_mision_actual().get("gravedad", 0.0)) * _nave.gravity_scale
	var hit_ground := false
	var impact_local := Vector3.ZERO
	var prev_p := Vector3.ZERO
	for i in range(TRAJECTORY_POINTS):
		var t := float(i) * TRAJECTORY_STEP_SEC
		var p := Vector3(
			vel.x * t,
			vel.y * t + 0.5 * grav_y * t * t,
			0.0
		)
		_trayectoria_mesh.surface_add_vertex(p)
		if not hit_ground and grav_y < -0.1 and (_nave.global_position.y + p.y) <= 0.15 and i > 0:
			hit_ground = true
			var dy := p.y - prev_p.y
			var frac := clampf((0.15 - (_nave.global_position.y + prev_p.y)) / dy, 0.0, 1.0) if absf(dy) > 0.001 else 1.0
			impact_local = prev_p.lerp(p, frac)
		prev_p = p
	_trayectoria_mesh.surface_end()

	if _reticle_node != null:
		_reticle_node.global_rotation = Vector3.ZERO
		if hit_ground:
			_reticle_node.visible = true
			_reticle_node.position = _nave.to_local(_nave.global_position + impact_local)
		else:
			_reticle_node.visible = false
