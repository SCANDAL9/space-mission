extends SceneTree

## End-to-end headless integration test covering SelectorMision -> Hangar3D ->
## NaveJugador + MisionISS (0G 3-phase docking) -> HUD -> ReporteFinal.

var _failures: int = 0
var _mision_finalizada_exito: bool = false
var _mision_finalizada_recibida: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("E2E ASSERT FAILED: %s" % msg)
		_failures += 1


func _initialize() -> void:
	# Ensure GameState autoload exists under /root/GameState when launched via --script
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script := load("res://autoload/GameState.gd") as GDScript
		gs = gs_script.new()
		gs.name = "GameState"
		root.add_child(gs)

	await process_frame
	_run_tests.call_deferred(gs)


func _run_tests(gs: Node) -> void:
	# 1. SelectorMision
	var sel_scene := load("res://scenes/ui/SelectorMision.tscn") as PackedScene
	_check(sel_scene != null, "SelectorMision.tscn debe cargar")
	var sel := sel_scene.instantiate()
	root.add_child(sel)
	await process_frame
	_check(sel.find_child("Card_iss", true, false) != null, "SelectorMision debe mostrar tarjeta ISS")
	sel.queue_free()
	await process_frame

	# 2. Hangar3D
	gs.configurar_mision("iss")
	gs.cargar_preset_iss()
	var hangar_scene := load("res://scenes/hangar/Hangar3D.tscn") as PackedScene
	_check(hangar_scene != null, "Hangar3D.tscn debe cargar")
	var hangar := hangar_scene.instantiate()
	root.add_child(hangar)
	await process_frame
	if hangar.has_method("alternar_camara"):
		hangar.alternar_camara()
		hangar.alternar_camara()
	hangar.queue_free()
	await process_frame

	# 3. MisionISS + NaveJugador + HUD
	gs.cargar_preset_iss()
	gs.preparar_vuelo()
	gs.mision_finalizada.connect(func(exito: bool, _resumen: Dictionary) -> void:
		_mision_finalizada_recibida = true
		_mision_finalizada_exito = exito
	)

	var mision_scene := load("res://scenes/misiones/MisionISS.tscn") as PackedScene
	_check(mision_scene != null, "MisionISS.tscn debe cargar")
	var mision := mision_scene.instantiate()
	root.add_child(mision)
	await process_frame
	await physics_frame

	var jugadores := get_nodes_in_group("jugador")
	_check(jugadores.size() == 1, "MisionISS debe instanciar un jugador en grupo 'jugador'")
	var nav := jugadores[0] as RigidBody3D
	_check(nav != null, "Jugador debe ser RigidBody3D")
	_check(nav.axis_lock_linear_z and nav.axis_lock_angular_x and nav.axis_lock_angular_y, "NaveJugador debe mantener bloqueo 2.5D")
	_check(is_zero_approx(nav.gravity_scale), "MisionISS debe ejecutar en gravedad 0G")
	_check(mision.hud_instance != null, "MisionISS debe instanciar HUD")

	# Test camera toggle on NaveJugador
	if nav.has_method("alternar_camara"):
		nav.alternar_camara()
		_check(nav.camara_orbital_activa == true, "Tecla C / alternar_camara debe activar cámara orbital")
		nav.alternar_camara()
		_check(nav.camara_orbital_activa == false, "alternar_camara debe volver a vista lateral 2.5D")

	# 4. Overspeed docking check (>= 0.5 m/s)
	nav.global_position = mision.get_active_port_position()
	nav.linear_velocity = Vector3(1.25, 0.0, 0.0)
	var overspeed_res: Dictionary = mision.attempt_dock_check()
	_check(overspeed_res["attempted"] == true and overspeed_res["success"] == false, "Acoplamiento >= 0.5 m/s debe rechazarse")
	_check(nav.obtener_integridad() < 100.0, "Exceso de velocidad debe reducir integridad del casco")

	# 5. Sequential 3-phase precision docking (< 0.5 m/s)
	var expected_phases := ["energia", "habitacion", "laboratorio"]
	var prev_mass: float = float(gs.iss_progreso["estacion_masa"])
	for fase in expected_phases:
		_check(mision.get_active_phase_name() == fase, "Fase esperada %s, actual %s" % [fase, mision.get_active_phase_name()])
		mision.cooldown_dock_timer = 0.0
		nav.global_position = mision.get_active_port_position()
		nav.linear_velocity = Vector3(0.25, 0.0, 0.0)
		var dock_res: Dictionary = mision.attempt_dock_check()
		_check(dock_res["attempted"] == true and dock_res["success"] == true, "Fase %s debe acoplar a 0.25 m/s" % fase)
		var new_mass: float = float(gs.iss_progreso["estacion_masa"])
		_check(new_mass > prev_mass, "Masa de la estación ISS debe aumentar tras acoplar %s" % fase)
		prev_mass = new_mass

	_check(_mision_finalizada_recibida and _mision_finalizada_exito, "Completar 3 fases debe emitir mision_finalizada(true)")
	_check(gs.ultimo_resumen.get("exito", false) == true, "ultimo_resumen debe registrar éxito")
	_check((gs.iss_progreso["estacion_centro_masa"] as Vector2).length() > 0.0, "El centro de masa de la estación debe alterarse")
	_check(gs.telemetria["decisiones_log"].size() >= 4, "decisiones_log debe incluir trazabilidad de Hangar, impacto y 3 fases")

	mision.queue_free()
	await process_frame

	# 6. ReporteFinal
	var rep_scene := load("res://scenes/ui/ReporteFinal.tscn") as PackedScene
	_check(rep_scene != null, "ReporteFinal.tscn debe cargar")
	var rep := rep_scene.instantiate()
	root.add_child(rep)
	await process_frame
	var lbl_res := rep.get_node_or_null("%LblResultado") as Label
	var log_vbox := rep.get_node_or_null("%LogVBox") as VBoxContainer
	_check(lbl_res != null and "EXITOSA" in lbl_res.text, "ReporteFinal debe mostrar MISIÓN EXITOSA")
	_check(log_vbox != null and log_vbox.get_child_count() >= 4, "ReporteFinal debe listar las entradas de decisiones_log")
	rep.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_E2E_ISS_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_E2E_ISS_OK")
		quit(0)
