extends SceneTree

## End-to-end headless integration test covering SelectorMision (5/5 active) ->
## Hangar3D (preset Marte) -> MisionMarte (real Earth-Mars input lag 1.5s vs 0.5s,
## parachute deployment, atmospheric drag/crash fail vs controlled landing) -> HUD -> ReporteFinal.

var _failures: int = 0
var _mision_finalizada_exito: bool = false
var _mision_finalizada_recibida: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("E2E MARTE ASSERT FAILED: %s" % msg)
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
	# 1. SelectorMision debe listar las 5 misiones activas incluyendo Marte
	var sel_scene := load("res://scenes/ui/SelectorMision.tscn") as PackedScene
	_check(sel_scene != null, "SelectorMision.tscn debe cargar")
	var sel := sel_scene.instantiate()
	root.add_child(sel)
	await process_frame
	_check(sel.find_child("Card_lanzamiento", true, false) != null, "SelectorMision debe mostrar tarjeta Lanzamiento Tierra")
	_check(sel.find_child("Card_marte", true, false) != null, "SelectorMision debe mostrar tarjeta Descenso en Marte")
	_check(sel.find_child("Card_retorno_tierra", true, false) != null, "SelectorMision debe mostrar tarjeta Retorno a Tierra")
	var badge := sel.find_child("Badge", true, false) as Label
	_check(badge != null and "7 / 7" in badge.text, "Badge debe reflejar campaña completa 7 / 7")
	sel.queue_free()
	await process_frame

	# 2. Hangar3D en modo Marte
	gs.configurar_mision("marte")
	gs.cargar_preset_marte()
	var hangar_scene := load("res://scenes/hangar/Hangar3D.tscn") as PackedScene
	_check(hangar_scene != null, "Hangar3D.tscn debe cargar")
	var hangar := hangar_scene.instantiate()
	root.add_child(hangar)
	await process_frame
	var hangar_ui := hangar.find_child("HangarUI", true, false)
	_check(hangar_ui != null and "13500" in hangar_ui._lbl_mision_limites.text, "Hangar debe mostrar presupuesto de Marte ($13500)")
	_check(hangar_ui != null and "Paracaídas: SÍ" in hangar_ui._lbl_modulos_iss.text and "Lag 0.5s" in hangar_ui._lbl_modulos_iss.text, "Hangar debe confirmar Paracaídas y Lag reducido")
	hangar.queue_free()
	await process_frame

	# 3. Verificar Input Lag real de 1.5s sin Computadora de Vuelo
	gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1)},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1)}
	])
	gs.preparar_vuelo()
	var mision_scene := load("res://scenes/misiones/MisionMarte.tscn") as PackedScene
	_check(mision_scene != null, "MisionMarte.tscn debe cargar")
	var mision_lag := mision_scene.instantiate()
	root.add_child(mision_lag)
	await process_frame
	await physics_frame

	var nav_lag := get_nodes_in_group("jugador")[0] as RigidBody3D
	var ctrl_lag := nav_lag.get_node_or_null("ControlVuelo")
	_check(ctrl_lag != null and is_equal_approx(float(ctrl_lag.obtener_latencia_seg()), 1.5), "Sin computadora el ControlVuelo en Marte debe tener 1.5s de latencia")

	var comb_inicial := float(gs.telemetria["combustible"])
	Input.action_press(&"thrust_main", 1.0)
	for _i in range(20):
		await physics_frame
	Input.action_release(&"thrust_main")
	_check(int(gs.marte_progreso.get("comandos_en_cola", 0)) > 0, "Antes de 1.5s los comandos deben permanecer en cola de latencia")
	_check(is_equal_approx(float(gs.telemetria["combustible"]), comb_inicial), "Antes de cumplirse el lag de 1.5s no debe haberse encendido el motor ni consumido combustible")

	# Avanzar hasta cruzar ~1.6s para confirmar ejecución diferida
	for _i in range(95):
		await physics_frame
	_check(float(gs.telemetria["combustible"]) < comb_inicial, "Tras superar 1.5s de latencia el comando en cola debe ejecutarse y consumir combustible")

	# 4. Ruta A: Impacto sin frenar (> 5.0 m/s) provoca fallo en Marte
	var fail_high: Dictionary = mision_lag.attempt_landing_check(8.8)
	_check(bool(fail_high["attempted"]) and not bool(fail_high["success"]), "Impacto en Marte > 8.5 m/s debe fallar")
	_check(mision_lag.mision_terminada, "Colisión letal en Marte debe finalizar la misión")
	mision_lag.queue_free()
	await process_frame

	# 5. Ruta B: Preset Marte (lag 0.5s + paracaídas + patas) despliega y aterriza en Cráter Jezero
	gs.cargar_preset_marte()
	gs.preparar_vuelo()
	gs.mision_finalizada.connect(func(exito: bool, _resumen: Dictionary) -> void:
		_mision_finalizada_recibida = true
		_mision_finalizada_exito = exito
	)

	var mision_ok := mision_scene.instantiate()
	root.add_child(mision_ok)
	await process_frame
	await physics_frame

	var nav_ok := get_nodes_in_group("jugador")[0] as RigidBody3D
	_check(nav_ok.linear_velocity.x > 1.0, "MisionMarte debe iniciar con velocidad de entrada orbital")
	_check(get_nodes_in_group("roca_obstaculo").size() >= 2, "MisionMarte debe generar colisionadores de rocas fuera del pad")
	var ctrl_ok := nav_ok.get_node_or_null("ControlVuelo")
	_check(ctrl_ok != null and float(ctrl_ok.obtener_latencia_seg()) <= 0.55, "Con Computadora de Vuelo la latencia debe reducirse a <= 0.55s")

	# Verificar secuencia drogue -> main: a gran altitud abre drogue primero
	nav_ok.global_position = Vector3(-1.0, 16.0, 0.0)
	mision_ok.attempt_deploy_parachute(false)
	for _k in range(25):
		await physics_frame
	_check(str(gs.marte_progreso.get("paracaidas_etapa", "")) == "drogue", "A gran altitud debe abrir primero Paracaídas Drogue")

	var dep_res: Dictionary = mision_ok.attempt_deploy_parachute(true)
	_check(bool(dep_res["deployed"]) and bool(gs.marte_progreso["paracaidas_desplegado"]), "El paracaídas debe desplegarse activando frenado aerodinámico")
	_check(str(gs.marte_progreso.get("paracaidas_etapa", "")) == "main", "La canopia principal debe quedar desplegada tras secuencias drogue -> main")
	_check(mision_ok.paracaidas_visual != null and mision_ok.paracaidas_visual.visible, "La canopia 3D del paracaídas debe hacerse visible")

	# Dejar descender brevemente bajo paracaídas y validar frenado aerodinámico estable
	nav_ok.global_position = Vector3(0.2, 6.0, 0.0)
	nav_ok.linear_velocity = Vector3(0.0, -4.5, 0.0)
	for _i in range(45):
		await physics_frame
	_check(absf(nav_ok.linear_velocity.y) < 4.0, "Con paracaídas desplegado la velocidad vertical en atmósfera debe estabilizarse por debajo de 4.0 m/s")

	nav_ok.global_position = Vector3(0.0, 1.35, 0.0)
	nav_ok.rotation = Vector3.ZERO
	nav_ok.linear_velocity = Vector3(0.1, -2.1, 0.0)
	var ok_res: Dictionary = mision_ok.attempt_landing_check(2.1)
	_check(bool(ok_res["attempted"]) and bool(ok_res["success"]), "Aterrizaje con patas a 2.1 m/s en Marte debe ser exitoso")
	_check(_mision_finalizada_recibida and _mision_finalizada_exito, "MisionMarte debe emitir mision_finalizada(true)")
	_check(int(gs.telemetria["ciencia_obtenida"]) >= 200, "Descenso completo en Marte debe otorgar ciencia + bonuses")

	mision_ok.queue_free()
	await process_frame

	# 6. ReporteFinal adaptado a Marte
	var rep_scene := load("res://scenes/ui/ReporteFinal.tscn") as PackedScene
	_check(rep_scene != null, "ReporteFinal.tscn debe cargar")
	var rep := rep_scene.instantiate()
	root.add_child(rep)
	await process_frame
	var lbl_res := rep.get_node_or_null("%LblResultado") as Label
	var lbl_met := rep.get_node_or_null("%LblMetricas") as Label
	_check(lbl_res != null and "EXITOSA" in lbl_res.text, "ReporteFinal debe mostrar MISIÓN EXITOSA")
	_check(lbl_met != null and "Paracaídas: Desplegado" in lbl_met.text and "Latencia: 0.5s" in lbl_met.text, "ReporteFinal debe mostrar métricas de Marte")
	rep.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_E2E_MARTE_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_E2E_MARTE_OK")
		quit(0)
