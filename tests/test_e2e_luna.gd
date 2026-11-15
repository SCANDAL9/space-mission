extends SceneTree

## End-to-end headless integration test covering SelectorMision (Luna + ISS) ->
## Hangar3D (preset Luna) -> NaveJugador + MisionLuna (lunar gravity 1.62 m/s2,
## hard impact > 5.0 m/s breaking legs, soft landing < 5.0 m/s) -> HUD -> ReporteFinal.

var _failures: int = 0
var _mision_finalizada_exito: bool = false
var _mision_finalizada_recibida: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("E2E LUNA ASSERT FAILED: %s" % msg)
		_failures += 1


func _initialize() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script := load("res://autoload/GameState.gd") as GDScript
		gs = gs_script.new()
		gs.name = "GameState"
		root.add_child(gs)

	await process_frame
	_run_tests.call_deferred(gs)


func _run_tests(gs: Node) -> void:
	# 1. SelectorMision debe listar tanto Misión 1 (Luna) como Misión 5 (ISS)
	var sel_scene := load("res://scenes/ui/SelectorMision.tscn") as PackedScene
	_check(sel_scene != null, "SelectorMision.tscn debe cargar")
	var sel := sel_scene.instantiate()
	root.add_child(sel)
	await process_frame
	_check(sel.find_child("Card_luna", true, false) != null, "SelectorMision debe mostrar tarjeta Luna")
	_check(sel.find_child("Card_iss", true, false) != null, "SelectorMision debe mostrar tarjeta ISS")
	sel.queue_free()
	await process_frame

	# 2. Hangar3D en modo Luna
	gs.configurar_mision("luna")
	gs.cargar_preset_luna()
	var hangar_scene := load("res://scenes/hangar/Hangar3D.tscn") as PackedScene
	_check(hangar_scene != null, "Hangar3D.tscn debe cargar")
	var hangar := hangar_scene.instantiate()
	root.add_child(hangar)
	await process_frame
	var hangar_ui := hangar.find_child("HangarUI", true, false)
	_check(hangar_ui != null and "10000" in hangar_ui._lbl_mision_limites.text, "Hangar debe mostrar presupuesto de Luna ($10000)")
	hangar.queue_free()
	await process_frame

	# 3. MisionLuna + NaveJugador + HUD
	gs.cargar_preset_luna()
	gs.preparar_vuelo()
	gs.mision_finalizada.connect(func(exito: bool, _resumen: Dictionary) -> void:
		_mision_finalizada_recibida = true
		_mision_finalizada_exito = exito
	)

	var mision_scene := load("res://scenes/misiones/MisionLuna.tscn") as PackedScene
	_check(mision_scene != null, "MisionLuna.tscn debe cargar")
	var mision := mision_scene.instantiate()
	root.add_child(mision)
	await process_frame
	await physics_frame

	var jugadores := get_nodes_in_group("jugador")
	_check(jugadores.size() == 1, "MisionLuna debe instanciar un jugador en grupo 'jugador'")
	var nav := jugadores[0] as RigidBody3D
	_check(nav != null, "Jugador debe ser RigidBody3D")
	_check(nav.axis_lock_linear_z and nav.axis_lock_angular_x and nav.axis_lock_angular_y, "NaveJugador debe mantener bloqueo 2.5D")
	_check(is_equal_approx(nav.gravity_scale, 1.62 / 9.8), "MisionLuna debe usar gravedad lunar (1.62 / 9.8)")
	_check(mision.hud_instance != null, "MisionLuna debe instanciar HUD")
	_check(bool(gs.luna_progreso["patas_intactas"]), "Patas deben iniciar intactas")
	_check(nav.linear_velocity.x > 1.0, "MisionLuna debe iniciar con velocidad orbital lateral")
	_check(get_nodes_in_group("roca_obstaculo").size() >= 2, "MisionLuna debe generar colisionadores de rocas fuera del pad")

	# 4. Impacto duro (> 5.0 m/s) rompe las patas de aterrizaje y reduce integridad
	var hard_res: Dictionary = mision.attempt_landing_check(6.2)
	_check(hard_res["attempted"] == true and hard_res["success"] == false, "Impacto a 6.2 m/s (> 5.0 m/s) debe fallar")
	_check(not bool(gs.luna_progreso["patas_intactas"]), "Impacto > 5.0 m/s debe romper las patas de aterrizaje")
	_check(nav.obtener_integridad() < 100.0, "Impacto > 5.0 m/s debe reducir integridad del casco")
	_check(gs.telemetria["decisiones_log"].size() >= 2, "Impacto duro debe registrarse en decisiones_log")

	# 5. Alunizaje controlado en plataforma (< 2.5 m/s tras romper patas, o < 5.0 m/s con patas)
	nav.global_position = mision.get_landing_zone_position() + Vector3(0.0, 0.2, 0.0)
	nav.rotation = Vector3.ZERO
	nav.linear_velocity = Vector3(0.0, -1.8, 0.0)
	var soft_res: Dictionary = mision.attempt_landing_check(1.8)
	_check(soft_res["attempted"] == true and soft_res["success"] == true, "Alunizaje a 1.8 m/s en plataforma debe triunfar")
	_check(_mision_finalizada_recibida and _mision_finalizada_exito, "Alunizaje exitoso debe emitir mision_finalizada(true)")
	_check(gs.ultimo_resumen.get("exito", false) == true, "ultimo_resumen debe registrar éxito en Luna")
	_check(bool(gs.ultimo_resumen.get("en_plataforma", false)) == true, "ultimo_resumen debe confirmar aterrizaje en plataforma")

	mision.queue_free()
	await process_frame

	# 6. ReporteFinal adaptado a Luna
	var rep_scene := load("res://scenes/ui/ReporteFinal.tscn") as PackedScene
	_check(rep_scene != null, "ReporteFinal.tscn debe cargar")
	var rep := rep_scene.instantiate()
	root.add_child(rep)
	await process_frame
	var lbl_res := rep.get_node_or_null("%LblResultado") as Label
	var lbl_met := rep.get_node_or_null("%LblMetricas") as Label
	var log_vbox := rep.get_node_or_null("%LogVBox") as VBoxContainer
	_check(lbl_res != null and "EXITOSA" in lbl_res.text, "ReporteFinal debe mostrar MISIÓN EXITOSA")
	_check(lbl_met != null and "Velocidad de Alunizaje" in lbl_met.text and "Estado Patas" in lbl_met.text, "ReporteFinal debe mostrar métricas lunares")
	_check(log_vbox != null and log_vbox.get_child_count() >= 3, "ReporteFinal debe listar trazabilidad lunar")
	rep.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_E2E_LUNA_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_E2E_LUNA_OK")
		quit(0)
