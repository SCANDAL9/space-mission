extends SceneTree

## End-to-end headless integration test covering SelectorMision (1, 2, 5) ->
## Hangar3D (preset Lado Oscuro) -> MisionOscuro (shadow blackout without relay vs
## sunlit orbital relay deployment keeping 85% signal -> far-side landing) -> HUD -> ReporteFinal.

var _failures: int = 0
var _mision_finalizada_exito: bool = false
var _mision_finalizada_recibida: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("E2E OSCURO ASSERT FAILED: %s" % msg)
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
	# 1. SelectorMision debe listar Misión 1, Misión 2 y Misión 5
	var sel_scene := load("res://scenes/ui/SelectorMision.tscn") as PackedScene
	_check(sel_scene != null, "SelectorMision.tscn debe cargar")
	var sel := sel_scene.instantiate()
	root.add_child(sel)
	await process_frame
	_check(sel.find_child("Card_luna", true, false) != null, "SelectorMision debe mostrar tarjeta Luna")
	_check(sel.find_child("Card_lado_oscuro", true, false) != null, "SelectorMision debe mostrar tarjeta Lado Oscuro")
	_check(sel.find_child("Card_iss", true, false) != null, "SelectorMision debe mostrar tarjeta ISS")
	sel.queue_free()
	await process_frame

	# 2. Hangar3D en modo Lado Oscuro
	gs.configurar_mision("lado_oscuro")
	gs.cargar_preset_lado_oscuro()
	var hangar_scene := load("res://scenes/hangar/Hangar3D.tscn") as PackedScene
	_check(hangar_scene != null, "Hangar3D.tscn debe cargar")
	var hangar := hangar_scene.instantiate()
	root.add_child(hangar)
	await process_frame
	var hangar_ui := hangar.find_child("HangarUI", true, false)
	_check(hangar_ui != null and "12000" in hangar_ui._lbl_mision_limites.text, "Hangar debe mostrar presupuesto de Lado Oscuro ($12000)")
	_check(hangar_ui != null and "Repetidor: SÍ" in hangar_ui._lbl_modulos_iss.text, "Hangar debe confirmar Satélite Repetidor")
	hangar.queue_free()
	await process_frame

	# 3. Ruta A: Sin repetir (equipado pero no soltado) -> Apagón al cruzar X > 0
	gs.cargar_preset_lado_oscuro()
	gs.preparar_vuelo()
	var mision_scene := load("res://scenes/misiones/MisionOscuro.tscn") as PackedScene
	_check(mision_scene != null, "MisionOscuro.tscn debe cargar")
	var mision_a := mision_scene.instantiate()
	root.add_child(mision_a)
	await process_frame
	await physics_frame

	var nav_a := get_nodes_in_group("jugador")[0] as RigidBody3D
	_check(is_equal_approx(nav_a.gravity_scale, 1.62 / 9.8), "MisionOscuro debe usar gravedad lunar 1.62")
	nav_a.global_position = Vector3(5.0, 6.0, 0.0)
	await physics_frame
	await process_frame
	_check(bool(gs.oscuro_progreso["en_sombra"]), "Detrás del terminador (X=5) debe activar en_sombra")
	_check(bool(gs.oscuro_progreso["en_apagon"]), "Sin repetidor desplegado en sombra debe activar apagón")
	_check(is_zero_approx(float(gs.telemetria["senal_tierra"])), "Apagón debe llevar senal_tierra a 0%")
	var hud_a: Node = mision_a.hud_instance
	var lbl_vel_a := hud_a.get_node_or_null("%LblVelocidad") as Label
	var lbl_sig_a := hud_a.get_node_or_null("%LblTempSenal") as Label
	_check(lbl_vel_a != null and "SIN SEÑAL" in lbl_vel_a.text, "HUD debe ocultar velocidad durante apagón")
	_check(lbl_sig_a != null and "SEÑAL: 0%" in lbl_sig_a.text, "HUD debe indicar SEÑAL: 0%")

	mision_a.queue_free()
	await process_frame

	# 4. Ruta B: Despliegue de repetidor en órbita iluminada -> Mantiene enlace 85% -> Alunizaje
	gs.cargar_preset_lado_oscuro()
	gs.preparar_vuelo()
	gs.mision_finalizada.connect(func(exito: bool, _resumen: Dictionary) -> void:
		_mision_finalizada_recibida = true
		_mision_finalizada_exito = exito
	)

	var mision_b := mision_scene.instantiate()
	root.add_child(mision_b)
	await process_frame
	await physics_frame

	var nav_b := get_nodes_in_group("jugador")[0] as RigidBody3D
	_check(nav_b.linear_velocity.x > 1.0, "MisionOscuro debe iniciar en pase orbital con velocidad lateral")
	_check(get_nodes_in_group("roca_obstaculo").size() >= 2, "MisionOscuro debe generar colisionadores de rocas fuera de la baliza")
	var masa_antes_rep: float = nav_b.mass
	var deploy_res: Dictionary = mision_b.attempt_deploy_relay()
	_check(bool(deploy_res["deployed"]) and bool(deploy_res["en_linea_vista"]), "Despliegue en órbita iluminada debe tener línea de vista")
	_check(nav_b.mass < masa_antes_rep, "Desplegar repetidor debe desacoplarlo físicamente y reducir masa de la nave")

	# Cruzar a cara oculta con repetidor en órbita y verificar frío extremo < -60°C
	nav_b.global_position = Vector3(6.0, 6.0, 0.0)
	gs.telemetria["temperatura"] = -58.0
	var eng_antes_frio: float = float(gs.telemetria["energia"])
	for _k in range(18):
		await physics_frame
	await process_frame
	_check(bool(gs.oscuro_progreso["en_sombra"]), "Nave en cara oculta debe estar en sombra")
	_check(not bool(gs.oscuro_progreso["en_apagon"]), "Con repetidor en órbita NO debe haber apagón")
	_check(is_equal_approx(float(gs.telemetria["senal_tierra"]), 85.0), "Repetidor debe sostener senal_tierra en 85%")
	_check(bool(gs.oscuro_progreso.get("frio_extremo_activo", false)) and float(gs.telemetria["energia"]) < eng_antes_frio, "Sombra lunar < -60°C debe activar frío criogénico y consumir batería")
	var hud_b: Node = mision_b.hud_instance
	var lbl_rep_b := hud_b.get_node_or_null("%LblEstacionCoM") as Label
	_check(lbl_rep_b != null and "EN ÓRBITA" in lbl_rep_b.text, "HUD debe indicar REP: EN ÓRBITA (OK)")

	# Alunizaje controlado en la Baliza de la Cara Oculta (X=+13)
	nav_b.global_position = mision_b.get_landing_zone_position() + Vector3(0.0, 0.2, 0.0)
	nav_b.rotation = Vector3.ZERO
	nav_b.linear_velocity = Vector3(0.0, -2.2, 0.0)
	var land_res: Dictionary = mision_b.attempt_landing_check(2.2)
	_check(bool(land_res["attempted"]) and bool(land_res["success"]), "Alunizaje controlado a 2.2 m/s debe completarse")
	_check(_mision_finalizada_recibida and _mision_finalizada_exito, "MisionOscuro debe emitir mision_finalizada(true)")
	_check(bool(gs.ultimo_resumen.get("repetidor_en_linea_vista", false)), "ultimo_resumen debe registrar repetidor en órbita")

	mision_b.queue_free()
	await process_frame

	# 5. ReporteFinal adaptado a Lado Oscuro
	var rep_scene := load("res://scenes/ui/ReporteFinal.tscn") as PackedScene
	_check(rep_scene != null, "ReporteFinal.tscn debe cargar")
	var rep := rep_scene.instantiate()
	root.add_child(rep)
	await process_frame
	var lbl_res := rep.get_node_or_null("%LblResultado") as Label
	var lbl_met := rep.get_node_or_null("%LblMetricas") as Label
	_check(lbl_res != null and "EXITOSA" in lbl_res.text, "ReporteFinal debe mostrar MISIÓN EXITOSA")
	_check(lbl_met != null and "Repetidor: En órbita" in lbl_met.text and "Apagón:" in lbl_met.text, "ReporteFinal debe mostrar métricas de Cara Oculta")
	rep.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_E2E_OSCURO_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_E2E_OSCURO_OK")
		quit(0)
