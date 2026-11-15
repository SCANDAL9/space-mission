class_name ControlVuelo
extends Node

## Physical 2.5D propulsion & flight control for Odisea Orbital:
## - True catalog thrust (no artificial floor), multi-stage engine activation & Space separation
## - Real r x F torque lever arms + engine gimbal deflection + physical RCS reaction torque
## - Continuous analog throttle 0-100% (Shift/Ctrl/Z/X + analog triggers)
## - Dynamic dry+wet mass & CoM feedback as propellant burns
## - Physical SAS stability/prograde/retrograde/target modes (no instant velocity cheat)
## - RK2 orbital/ballistic trajectory & impact predictor via OrbitalPhysics2D5

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")
const OrbitalPhysicsScript := preload("res://core/OrbitalPhysics2D5.gd")
const RocketSolverScript := preload("res://core/RocketSolver.gd")
const VFXPoolScript := preload("res://core/VFXPool3D.gd")
const SurfaceRoverEVAScript := preload("res://core/SurfaceRoverEVA.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")

const TRAJECTORY_POINTS: int = 24
const TRAJECTORY_STEP_SEC: float = 0.25
const FINE_THRUST_FACTOR: float = 0.42
const FINE_ROT_FACTOR: float = 0.55
const SAS_MODES: Array[String] = ["stability", "prograde", "retrograde", "target"]

var _nave: RigidBody3D = null
var _empuje_principal: float = 0.0
var _empuje_rcs: float = 120.0
var _consumo_comb_por_seg: float = 0.8
var _consumo_energia_motor: float = 0.5
var _generacion_solar_por_seg: float = 0.0
var _tiene_rcs_fino: bool = false
var _tiene_motor_principal: bool = false
var _com_offset: Vector2 = Vector2.ZERO
var _motores_activos: Array[Dictionary] = []

var modo_fino_activo: bool = false
var sas_activo: bool = false
var sas_mode: String = "stability"
var throttle: float = 1.0
var cruise_burn: bool = false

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
var _sfx_ignicion_emitida: bool = false
var _was_main_active: bool = false
var _rover_eva: Node = null


func configurar_propulsion(nave: RigidBody3D) -> void:
	_nave = nave
	throttle = clampf(float(GameState.telemetria.get("throttle", 1.0)), 0.0, 1.0)
	if throttle <= 0.01:
		throttle = 1.0
	GameState.telemetria["throttle"] = throttle
	sas_mode = str(GameState.telemetria.get("sas_mode", "stability"))
	GameState.telemetria["vehiculo_activo"] = "nave"
	_leer_capacidades_de_gamestate()
	_preparar_linea_trayectoria()
	_preparar_reticula_impacto()
	_asegurar_rover_eva()


func _asegurar_rover_eva() -> void:
	if _nave == null:
		return
	if _rover_eva == null or not is_instance_valid(_rover_eva):
		_rover_eva = SurfaceRoverEVAScript.new()
		_rover_eva.name = "SurfaceRoverEVA"
		add_child(_rover_eva)
		_rover_eva.vehiculo_cambiado.connect(func(activo: String):
			GameState.telemetria["vehiculo_activo"] = activo
			GameState.stats_actualizados.emit()
		)
	var m_cfg: Dictionary = GameState.MISIONES_CONFIG.get(GameState.mision_actual, {})
	var g_val := float(m_cfg.get("gravedad", 1.62))
	_rover_eva.setup(_nave, 0.0, g_val)


func reconfigurar_etapas() -> void:
	_leer_capacidades_de_gamestate()


func _leer_capacidades_de_gamestate() -> void:
	var min_stage := 999
	for item in GameState.piezas_instaladas:
		var st := maxi(1, int(item.get("stage", 1)))
		if st < min_stage:
			min_stage = st
	if min_stage == 999:
		min_stage = 1
	var etapa_actual := maxi(min_stage, int(GameState.telemetria.get("etapa_actual", min_stage)))
	GameState.telemetria["etapa_actual"] = etapa_actual

	_motores_activos.clear()
	var empuje_motores: float = 0.0
	var empuje_fino_acum: float = 0.0
	var consumo_comb: float = 0.0
	var consumo_e_acum: float = 0.0
	var energia_neta: float = 0.0
	_tiene_rcs_fino = false
	_tiene_motor_principal = false

	for item in GameState.piezas_instaladas:
		var id_pieza := GameState.resolver_id_pieza(str(item.get("id_pieza", "")))
		if not GameState.catalogo_piezas.has(id_pieza):
			continue
		var datos: Dictionary = GameState.catalogo_piezas[id_pieza]
		var tipo := str(datos.get("tipo", ""))
		var e_val := float(datos.get("energia", 0.0))
		var st_part := maxi(1, int(item.get("stage", 1)))

		if e_val > 0.0:
			energia_neta += e_val * 0.25

		if tipo == "motor":
			var emp_cat := float(datos.get("empuje", 0.0))
			var es_fino := bool(datos.get("es_rcs_fino", false))
			var es_rcs := es_fino or id_pieza == "bloque_rcs" or emp_cat <= 350.0
			# Un motor de etapa superior aún no activada solo entra al llegar a su etapa,
			# pero bloques RCS siempre están disponibles.
			if not es_rcs and st_part > etapa_actual:
				continue
			var params: Dictionary = item.get("params", {})
			var t_lim := clampf(float(params.get("thrust_limit", 1.0)), 0.1, 1.0)
			var gimbal := clampf(float(params.get("gimbal_deg", 6.0 if not es_rcs else 0.0)), 0.0, 20.0)
			var force_n := emp_cat * RocketSolverScript.ENGINE_FORCE_SCALE * t_lim
			var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
			var rot_deg := int(item.get("rot_deg", 0))

			_motores_activos.append({
				"id_pieza": id_pieza,
				"grid_pos": gp,
				"rot_deg": rot_deg,
				"stage": st_part,
				"force_n": force_n,
				"gimbal_deg": gimbal,
				"consumo_comb": float(datos.get("consumo_comb", 1.2)),
				"es_rcs": es_rcs,
				"es_rcs_fino": es_fino
			})

			if es_rcs:
				empuje_fino_acum += force_n
				if es_fino:
					_tiene_rcs_fino = true
			else:
				_tiene_motor_principal = true
				empuje_motores += force_n

			consumo_comb += float(datos.get("consumo_comb", 1.5)) * t_lim
			if e_val < 0.0:
				consumo_e_acum += absf(e_val) * 0.25

	# Sin pisos mágicos de empuje: respetamos los Newtons reales de RocketSolver
	_empuje_principal = empuje_motores if _tiene_motor_principal else empuje_fino_acum
	_empuje_rcs = empuje_fino_acum * 1.15 if empuje_fino_acum > 0.0 else empuje_motores * 0.28
	_consumo_comb_por_seg = maxf(0.15, consumo_comb * 0.35)
	_consumo_energia_motor = maxf(0.2, consumo_e_acum)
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
		return

	# Space (action_primary) separa etapa en vuelo real (sin freno mágico de velocidad)
	if event.is_action_pressed("action_primary"):
		if _nave != null and _nave.has_method("separar_etapa_actual"):
			var debr: Array = _nave.separar_etapa_actual()
			if not debr.is_empty():
				get_viewport().set_input_as_handled()
				return

	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_V:
			var idx := (SAS_MODES.find(sas_mode) + 1) % SAS_MODES.size()
			sas_mode = SAS_MODES[idx]
			GameState.telemetria["sas_mode"] = sas_mode
			if not sas_activo:
				sas_activo = true
				GameState.telemetria["sas_activo"] = true
			AudioFX.play_ui("click")
			GameState.emitir_alerta("SAS: %s" % sas_mode.to_upper(), "info")
			GameState.stats_actualizados.emit()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_X:
			throttle = 0.0
			cruise_burn = false
			GameState.telemetria["throttle"] = throttle
			GameState.stats_actualizados.emit()
		elif ke.keycode == KEY_BRACKETLEFT:
			throttle = clampf(throttle - 0.15, 0.0, 1.0)
			GameState.telemetria["throttle"] = throttle
		elif ke.keycode == KEY_BRACKETRIGHT:
			throttle = clampf(throttle + 0.15, 0.0, 1.0)
			GameState.telemetria["throttle"] = throttle
		elif ke.keycode == KEY_B:
			toggle_rover_o_muestra()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_U:
			toggle_eva_o_reparar()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_J:
			trasvasar_o_desplegar_depot()
			get_viewport().set_input_as_handled()


func toggle_rover_o_muestra() -> void:
	_asegurar_rover_eva()
	if _rover_eva == null:
		return
	if not _rover_eva.tiene_bahia_rover():
		GameState.emitir_alerta(GameState.tr_es_en("Requiere Bahía Rover instalada para desplegar [B].", "Requires mounted Rover Bay to deploy [B]."), "warning")
		return
	if _rover_eva.rover_body == null or not is_instance_valid(_rover_eva.rover_body):
		_rover_eva.desplegar_rover()
		var mlb := get_node_or_null("/root/MissionLogBus")
		if mlb != null and mlb.has_method("registrar"):
			mlb.registrar("SYSTEM", GameState.tr_es_en("Rover planetario desplegado en superficie.", "Planetary Rover deployed onto surface."))
	elif _rover_eva.vehiculo_activo == "rover":
		var sci: int = int(_rover_eva.recolectar_muestra_rover())
		if sci == 0:
			_rover_eva.alternar_vehiculo_activo("nave")
	else:
		_rover_eva.alternar_vehiculo_activo("rover")


func toggle_eva_o_reparar() -> void:
	_asegurar_rover_eva()
	if _rover_eva == null:
		return
	if not _rover_eva.tiene_capacidad_eva():
		GameState.emitir_alerta(GameState.tr_es_en("Requiere Esclusa EVA o Cápsula Tripulada [U].", "Requires EVA Airlock or Crewed Pod [U]."), "warning")
		return
	if _rover_eva.eva_body == null or not is_instance_valid(_rover_eva.eva_body):
		_rover_eva.desplegar_eva()
		var mlb := get_node_or_null("/root/MissionLogBus")
		if mlb != null and mlb.has_method("registrar"):
			mlb.registrar("SYSTEM", GameState.tr_es_en("Astronauta EVA salió por escotilla.", "EVA Astronaut exited airlock."))
	elif _rover_eva.vehiculo_activo == "eva":
		var res: Dictionary = _rover_eva.reparar_pieza_cercana_eva()
		if bool(res.get("ok", false)):
			var mlb2 := get_node_or_null("/root/MissionLogBus")
			if mlb2 != null and mlb2.has_method("registrar"):
				mlb2.registrar("REPAIR", GameState.tr_es_en("Soldadura EVA reparó pieza a %.0f%%." % float(res.get("salud", 75.0)), "EVA weld repaired part to %.0f%%." % float(res.get("salud", 75.0))))
		else:
			_rover_eva.alternar_vehiculo_activo("nave")
	else:
		_rover_eva.alternar_vehiculo_activo("eva")


func trasvasar_o_desplegar_depot() -> Dictionary:
	if _nave == null:
		return {"ok": false, "motivo": "no_ship"}
	var deps := OrbitalDepotScript.listar_estaciones(GameState.mision_actual)
	for dep in deps:
		var did := str(dep.get("id", ""))
		var res := OrbitalDepotScript.trasvasar_recursos(did, 0.5, _nave, GameState.telemetria)
		if bool(res.get("ok", false)):
			AudioFX.play_ui("confirm")
			GameState.emitir_alerta(
				GameState.tr_es_en("Trasvase orbital exitoso (+%.1f Comb, +%.1f Bat)." % [float(res.get("fuel_added", 0.0)), float(res.get("power_added", 0.0))], "Orbital transfer successful (+%.1f Fuel, +%.1f Bat)." % [float(res.get("fuel_added", 0.0)), float(res.get("power_added", 0.0))]),
				"info"
			)
			var mlb := get_node_or_null("/root/MissionLogBus")
			if mlb != null and mlb.has_method("registrar"):
				mlb.registrar("RESOURCE", GameState.tr_es_en("Trasvase desde depósito orbital %s." % did, "Transferred resources from orbital depot %s." % did))
			GameState.stats_actualizados.emit()
			return res
	if OrbitalDepotScript.tiene_capacidad_estacion(GameState.piezas_instaladas):
		var dep_new := OrbitalDepotScript.guardar_estacion_en_orbita(
			GameState.mision_actual,
			Vector2(_nave.global_position.x, _nave.global_position.y),
			GameState.piezas_instaladas,
			float(GameState.telemetria.get("combustible", 0.0)),
			float(GameState.telemetria.get("energia", 0.0))
		)
		var host := _nave.get_parent() as Node3D
		if host != null:
			OrbitalDepotScript.spawnear_depositos_en_mision(host, GameState.mision_actual)
		AudioFX.play_ui("confirm")
		GameState.emitir_alerta(GameState.tr_es_en("Depósito orbital desplegado y guardado [J].", "Orbital Depot deployed & persisted [J]."), "info")
		return {"ok": true, "deployed": true, "depot": dep_new}
	GameState.emitir_alerta(GameState.tr_es_en("No hay depósito cercano (<3.2 m, <0.7 m/s) ni módulo de estación.", "No nearby depot (<3.2 m, <0.7 m/s) or station core equipped."), "warning")
	return {"ok": false, "motivo": "no_nearby_depot"}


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

	var gain_main: float = 0.85 if fine else 1.25
	var gain_rcs: float = 1.05 if fine else 1.45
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


func _actualizar_throttle_continuo(delta: float) -> void:
	if Input.is_key_pressed(KEY_SHIFT):
		throttle = clampf(throttle + delta * 0.65, 0.0, 1.0)
	elif Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_CTRL):
		throttle = clampf(throttle - delta * 0.65, 0.0, 1.0)
	GameState.telemetria["throttle"] = throttle


func _obtener_angulo_sas_objetivo() -> float:
	if _nave == null:
		return 0.0
	match sas_mode:
		"prograde":
			var v := Vector2(_nave.linear_velocity.x, _nave.linear_velocity.y)
			if v.length() > 0.2:
				return atan2(v.y, v.x) - PI * 0.5
		"retrograde":
			var v2 := Vector2(_nave.linear_velocity.x, _nave.linear_velocity.y)
			if v2.length() > 0.2:
				return atan2(-v2.y, -v2.x) - PI * 0.5
		"target":
			var tpos: Vector2 = GameState.telemetria.get("target_pos", Vector2.ZERO)
			var delta_t := tpos - Vector2(_nave.global_position.x, _nave.global_position.y)
			if delta_t.length() > 0.2:
				return atan2(delta_t.y, delta_t.x) - PI * 0.5
	return _nave.rotation.z


func _physics_process(delta: float) -> void:
	if _nave == null:
		return

	var t_mision := float(GameState.telemetria.get("tiempo_mision_seg", 0.0)) + delta
	GameState.telemetria["tiempo_mision_seg"] = t_mision
	sas_activo = bool(GameState.telemetria.get("sas_activo", sas_activo))
	_actualizar_throttle_continuo(delta)

	var energia_actual: float = float(GameState.telemetria.get("energia", 0.0))
	var energia_max: float = float(GameState.telemetria.get("energia_max", 100.0))
	var iluminacion: float = clampf(float(GameState.telemetria.get("iluminacion_solar", 1.0)), 0.0, 1.0)
	var factor_salud_paneles: float = _factor_salud_tipo("energia")
	if _generacion_solar_por_seg > 0.0 and iluminacion > 0.0 and energia_actual < energia_max:
		energia_actual = minf(energia_max, energia_actual + _generacion_solar_por_seg * factor_salud_paneles * iluminacion * delta)
		GameState.telemetria["energia"] = energia_actual

	var comb_actual: float = float(GameState.telemetria.get("combustible", 0.0))
	var comb_max: float = float(GameState.telemetria.get("combustible_max", 0.0))

	# Arrastre aerodinámico físico (si existe atmósfera) + presión dinámica q
	var rho := float(GameState.telemetria.get("densidad_atmosferica", 0.0))
	if rho > 0.0:
		var vel_air := Vector3(_nave.linear_velocity.x, _nave.linear_velocity.y, 0.0)
		var spd := vel_air.length()
		var q_dyn := 0.5 * rho * spd * spd
		GameState.telemetria["presion_dinamica_q"] = q_dyn
		if spd > 0.05:
			var drag_area := float(GameState.telemetria.get("cd_area_efectivo", 2.2))
			var drag_force := -vel_air.normalized() * (q_dyn * drag_area)
			_nave.apply_central_force(drag_force)
			_nave.apply_torque(Vector3(0.0, 0.0, -_nave.angular_velocity.z * rho * 35.0))
	else:
		GameState.telemetria["presion_dinamica_q"] = 0.0

	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm != null and chm.has_method("procesar_tick"):
		var temp_c := float(GameState.telemetria.get("temperatura", 20.0))
		var q_val := float(GameState.telemetria.get("presion_dinamica_q", 0.0))
		var escudo_alineado := bool(GameState.telemetria.get("escudo_alineado", true))
		chm.procesar_tick(delta, temp_c, q_val, escudo_alineado)

	var raw_main := 0.0
	var raw_rev := 0.0
	var raw_left := 0.0
	var raw_right := 0.0
	var raw_rot_l := 0.0
	var raw_rot_r := 0.0
	var raw_braking := false

	if GameState.es_modo_automatico():
		var auto_t := float(GameState.telemetria.get("autopiloto_tiempo", 0.0)) + delta
		GameState.telemetria["autopiloto_tiempo"] = auto_t
		GameState.telemetria["autopiloto_ratio"] = clampf(auto_t / maxf(0.1, t_mision), 0.0, 1.0)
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
		GameState.telemetria["autopiloto_ratio"] = clampf(float(GameState.telemetria.get("autopiloto_tiempo", 0.0)) / maxf(0.1, t_mision), 0.0, 1.0)
		if _rover_eva == null or _rover_eva.vehiculo_activo == "nave":
			raw_main = Input.get_action_strength("thrust_main") * throttle
			raw_rev = Input.get_action_strength("thrust_reverse")
			raw_left = Input.get_action_strength("rcs_left")
			raw_right = Input.get_action_strength("rcs_right")
			raw_rot_l = Input.get_action_strength("rotate_left")
			raw_rot_r = Input.get_action_strength("rotate_right")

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

	var hay_demanda_empuje: bool = (in_main > 0.03 or in_rev > 0.03 or in_left > 0.03 or in_right > 0.03 or in_rot_l > 0.03 or in_rot_r > 0.03 or (braking and GameState.es_modo_automatico() and _nave.linear_velocity.length() > 0.05))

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

	# Estabilizador SAS físico mediante torque real de RCS/ruedas de reacción (sin lerpf tramposo)
	if sas_activo and not GameState.es_modo_automatico() and energia_actual > 0.0 and absf(in_rot_l - in_rot_r) <= 0.05:
		var target_rot := _obtener_angulo_sas_objetivo()
		var err_rot := wrapf(target_rot - _nave.rotation.z, -PI, PI) if sas_mode != "stability" else 0.0
		var cmd_sas := clampf(err_rot * 2.2 - _nave.angular_velocity.z * 2.8, -1.0, 1.0)
		if absf(cmd_sas) > 0.015:
			var max_sas_torque := maxf(680.0, _nave.mass * 1.45)
			_nave.apply_torque(Vector3(0.0, 0.0, cmd_sas * max_sas_torque))
			energia_actual = maxf(0.0, energia_actual - (0.35 + absf(cmd_sas) * 0.45) * delta)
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

		var rot_input := in_rot_l - in_rot_r
		var fuerza_rcs_net := Vector3.ZERO
		if in_main > 0.03:
			empujando_principal = true
			_aplicar_fuerza_motores_principales(in_main * escala_empuje, rot_input, local_up, local_right)
		if in_rev > 0.03:
			fuerza_rcs_net -= local_up * (_empuje_rcs * escala_empuje * in_rev)
			rcs_level = maxf(rcs_level, in_rev)
		if in_right > 0.03:
			fuerza_rcs_net += local_right * (_empuje_rcs * escala_empuje * in_right)
			rcs_level = maxf(rcs_level, in_right)
		if in_left > 0.03:
			fuerza_rcs_net -= local_right * (_empuje_rcs * escala_empuje * in_left)
			rcs_level = maxf(rcs_level, in_left)

		# En modo automático (y solo ahí), "brake" traduce a propulsores físicos reales opuestos a velocidad
		if braking and GameState.es_modo_automatico():
			var vel2 := Vector3(_nave.linear_velocity.x, _nave.linear_velocity.y, 0.0)
			if vel2.length() > 0.02:
				fuerza_rcs_net += -vel2.normalized() * minf(_empuje_rcs * 1.25, vel2.length() * _nave.mass * 1.8)
				rcs_level = maxf(rcs_level, 0.65)
				_nave.apply_torque(Vector3(0.0, 0.0, -_nave.angular_velocity.z * _nave.mass * 1.1))

		if fuerza_rcs_net.length() > 0.0:
			_nave.apply_central_force(fuerza_rcs_net)

		if absf(rot_input) > 0.03:
			var torque_rcs := rot_input * maxf(680.0, _nave.mass * 2.2) * escala_rot
			_nave.apply_torque(Vector3(0.0, 0.0, torque_rcs))
			rcs_level = maxf(rcs_level, absf(rot_input) * 0.6)

		var factor_consumo := (0.35 if modo_fino_activo else 1.0) * maxf(0.15, maxf(in_main, maxf(in_rev, maxf(in_left, in_right))))
		comb_actual = maxf(0.0, comb_actual - _consumo_comb_por_seg * factor_consumo * delta)
		GameState.telemetria["combustible"] = comb_actual
		if _nave.has_method("recalcular_masa_y_com_en_vivo"):
			_nave.recalcular_masa_y_com_en_vivo(comb_actual, comb_max)

		var gasto_energia := (0.6 + _consumo_energia_motor) * factor_consumo * delta
		energia_actual = maxf(0.0, energia_actual - gasto_energia)
		GameState.telemetria["energia"] = energia_actual

	var main_strength := (in_main if (empujando_principal and puede_propulsar) else 0.0)
	if main_strength > 0.05 and not _was_main_active:
		_emitir_sfx_motor("ignition", -3.0)
	elif main_strength <= 0.05 and _was_main_active:
		_emitir_sfx_motor("shutdown", -5.0)
	_was_main_active = main_strength > 0.05

	if _nave.has_method("actualizar_impulsores"):
		_nave.actualizar_impulsores(main_strength, in_rev if puede_propulsar else 0.0, in_left if puede_propulsar else 0.0, in_right if puede_propulsar else 0.0, modo_fino_activo)
	elif _nave.has_method("set_pluma_activa"):
		_nave.set_pluma_activa(empujando_principal and puede_propulsar, modo_fino_activo)

	var audio_fx := get_node_or_null("/root/AudioFX")
	if audio_fx != null:
		if audio_fx.has_method("set_thruster_loop"):
			audio_fx.set_thruster_loop(main_strength, rcs_level if puede_propulsar else 0.0)
		var q_fx := float(GameState.telemetria.get("presion_dinamica_q", 0.0))
		if audio_fx.has_method("update_atmosphere_filter"):
			audio_fx.update_atmosphere_filter(rho, q_fx)
		if audio_fx.has_method("set_wind_loop"):
			audio_fx.set_wind_loop(q_fx)

	# Emisión física 3D de partículas ambientales y de falla (VFXPool3D)
	if _nave.get_parent() != null and DisplayServer.get_name() != "headless":
		var alt_fx := float(GameState.telemetria.get("altitud", 50.0))
		var temp_fx := float(GameState.telemetria.get("temperatura", 20.0))
		if main_strength > 0.1 and alt_fx < 12.0:
			if rho > 0.35 and alt_fx <= 2.5:
				VFXPoolScript.emit_pad_smoke(_nave.get_parent(), _nave.global_position - Vector3(0.0, 1.4, 0.0), main_strength)
			else:
				VFXPoolScript.emit_regolith_dust(_nave.get_parent(), _nave.global_position - Vector3(0.0, 1.2, 0.0), main_strength, alt_fx)
		if temp_fx >= 280.0 and rho > 0.005:
			VFXPoolScript.emit_reentry_plasma(_nave.get_parent(), _nave.global_position, temp_fx, _nave.linear_velocity)
		if chm != null and chm.has_method("obtener_resumen_subsistemas"):
			var r_chm: Dictionary = chm.obtener_resumen_subsistemas()
			if int(r_chm.get("fugas_activas", 0)) > 0:
				VFXPoolScript.emit_tank_leak(_nave.get_parent(), _nave.global_position)

	GameState.telemetria["velocidad"] = Vector2(_nave.linear_velocity.x, _nave.linear_velocity.y)
	_actualizar_linea_trayectoria()


func _aplicar_fuerza_motores_principales(thrust_scale: float, rot_input: float, local_up: Vector3, local_right: Vector3) -> void:
	var aplico_especifico := false
	var salud_mgr := get_node_or_null("/root/ComponentHealthManager")
	var com_world_offset: Vector3 = _nave.global_transform.basis * _nave.center_of_mass

	for m in _motores_activos:
		var es_rcs := bool(m.get("es_rcs", false))
		if es_rcs and _tiene_motor_principal:
			continue
		aplico_especifico = true
		var gp: Vector2i = m.get("grid_pos", Vector2i.ZERO)
		var wear := 1.0
		if salud_mgr != null and salud_mgr.has_method("obtener_factor_rendimiento_slot"):
			wear = float(salud_mgr.obtener_factor_rendimiento_slot(gp))
		var id_p := str(m.get("id_pieza", ""))
		var rot_rad := deg_to_rad(float(m.get("rot_deg", 0)))
		var dir_local := Vector2(0.0, 1.0) if (es_rcs and id_p == "bloque_rcs") else Vector2(-sin(rot_rad), cos(rot_rad))
		var dir_world := (local_right * dir_local.x + local_up * dir_local.y).normalized()
		# Gimbal deflection
		var gimbal_rad := deg_to_rad(float(m.get("gimbal_deg", 6.0))) * (-rot_input)
		if absf(gimbal_rad) > 0.001:
			var perp := Vector3(-dir_world.y, dir_world.x, 0.0)
			dir_world = (dir_world * cos(gimbal_rad) + perp * sin(gimbal_rad)).normalized()

		var force_vec := dir_world * (float(m.get("force_n", 0.0)) * thrust_scale * wear)
		var pos_local := Vector3(gp.x * 0.9, gp.y * 0.9, 0.0)
		var offset_rel := (_nave.global_transform.basis * pos_local) - com_world_offset
		offset_rel.z = 0.0
		_nave.apply_force(force_vec, offset_rel)

	if not aplico_especifico and _empuje_principal > 0.0:
		_nave.apply_central_force(local_up * (_empuje_principal * thrust_scale))


func _factor_salud_tipo(tipo: String) -> float:
	var mgr := get_node_or_null("/root/ComponentHealthManager")
	if mgr != null and mgr.has_method("obtener_factor_salud_tipo"):
		return float(mgr.obtener_factor_salud_tipo(tipo))
	return 1.0


func _emitir_sfx_motor(cue: String, vol_db: float) -> void:
	var afx := get_node_or_null("/root/AudioFX")
	if afx != null and afx.has_method("play_fx"):
		afx.play_fx(cue, vol_db)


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
	var grav_y := -float(GameState.obtener_config_mision_actual().get("gravedad", 0.0)) * _nave.gravity_scale
	var mision_node := _nave.get_parent()
	var custom_accel := Callable()
	if mision_node != null and mision_node.has_method("obtener_aceleracion_orbital"):
		custom_accel = Callable(mision_node, "obtener_aceleracion_orbital")

	var accel_fn := func(_p: Vector2, v: Vector2) -> Vector2:
		if custom_accel.is_valid():
			return custom_accel.call(_p)
		var rho := float(GameState.telemetria.get("densidad_atmosferica", 0.0))
		var a := Vector2(0.0, grav_y)
		if rho > 0.0 and v.length() > 0.05:
			var q := 0.5 * rho * v.length_squared()
			var cd_a := float(GameState.telemetria.get("cd_area_efectivo", 2.2))
			a += -v.normalized() * (q * cd_a / maxf(10.0, _nave.mass))
		return a

	var check_ground := grav_y < -0.1 and not custom_accel.is_valid()
	var pred: Dictionary = OrbitalPhysicsScript.predict_trajectory(
		_nave.global_position, vel, TRAJECTORY_POINTS, TRAJECTORY_STEP_SEC, accel_fn, 0.15, check_ground
	)
	var pts: PackedVector3Array = pred.get("points", PackedVector3Array())
	if pts.size() >= 2:
		_trayectoria_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for pt in pts:
			_trayectoria_mesh.surface_add_vertex(pt - _nave.global_position)
		_trayectoria_mesh.surface_end()

	if _reticle_node != null:
		_reticle_node.global_rotation = Vector3.ZERO
		if bool(pred.get("hit_ground", false)):
			_reticle_node.visible = true
			_reticle_node.position = _nave.to_local(pred.get("impact_world", Vector3.ZERO))
		else:
			_reticle_node.visible = false
