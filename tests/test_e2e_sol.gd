extends SceneTree

## End-to-end headless integration test covering SelectorMision (1, 2, 3, 5) ->
## Hangar3D (preset Sol + mandatory frontal shield) -> MisionSol (shield protection vs
## lateral scan heat spike + >1000 C melt failure vs cooldown completion) -> HUD -> ReporteFinal.

var _failures: int = 0
var _mision_finalizada_exito: bool = false
var _mision_finalizada_recibida: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("E2E SOL ASSERT FAILED: %s" % msg)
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
	# 1. SelectorMision debe listar Misión 3 (Sol)
	var sel_scene := load("res://scenes/ui/SelectorMision.tscn") as PackedScene
	_check(sel_scene != null, "SelectorMision.tscn debe cargar")
	var sel := sel_scene.instantiate()
	root.add_child(sel)
	await process_frame
	_check(sel.find_child("Card_sol", true, false) != null, "SelectorMision debe mostrar tarjeta Sonda al Sol")
	sel.queue_free()
	await process_frame

	# 2. Hangar3D en modo Sol
	gs.configurar_mision("sol")
	gs.cargar_preset_sol()
	var hangar_scene := load("res://scenes/hangar/Hangar3D.tscn") as PackedScene
	_check(hangar_scene != null, "Hangar3D.tscn debe cargar")
	var hangar := hangar_scene.instantiate()
	root.add_child(hangar)
	await process_frame
	var hangar_ui := hangar.find_child("HangarUI", true, false)
	_check(hangar_ui != null and "13000" in hangar_ui._lbl_mision_limites.text, "Hangar debe mostrar presupuesto Solar ($13000)")
	_check(hangar_ui != null and "Escudo Frontal: SÍ" in hangar_ui._lbl_modulos_iss.text, "Hangar debe confirmar Escudo Frontal")
	hangar.queue_free()
	await process_frame

	# 3. Ruta A: Exposición prolongada lateral cerca del Sol (> 1000 C) funde módulos
	gs.cargar_preset_sol()
	gs.preparar_vuelo()
	var mision_scene := load("res://scenes/misiones/MisionSol.tscn") as PackedScene
	_check(mision_scene != null, "MisionSol.tscn debe cargar")
	var mision_fail := mision_scene.instantiate()
	root.add_child(mision_fail)
	await process_frame
	await physics_frame

	var nav_fail := get_nodes_in_group("jugador")[0] as RigidBody3D
	nav_fail.global_position = Vector3(0.0, mision_fail.SOL_POS.y - 2.5, 0.0)
	nav_fail.rotation = Vector3(0.0, 0.0, PI) # Escudo hacia atrás (-Y), expuesto al Sol
	for _i in range(25):
		mision_fail.evaluate_thermal_and_scan_step(0.5)
		if mision_fail.mision_terminada:
			break
	_check(mision_fail.mision_terminada and not bool(gs.ultimo_resumen.get("exito", true)), "Exposición sin escudo > 1000 C debe destruir la sonda")
	mision_fail.queue_free()
	await process_frame

	# 4. Ruta B: Escudo protege -> Giro lateral escanea 100% -> Giro de vuelta enfría y gana
	gs.cargar_preset_sol()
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
	# Verificar gravedad 1/r² y que lejos del perihelio no avanza el escaneo
	var g_far: Vector2 = mision_ok.obtener_aceleracion_orbital(Vector2(0.0, -2.0))
	var g_close: Vector2 = mision_ok.obtener_aceleracion_orbital(Vector2(0.0, 4.2))
	_check(g_close.length() > g_far.length() * 3.0, "Gravedad solar debe seguir ley inversa del cuadrado 1/r²")
	var start_scan: Dictionary = mision_ok.evaluate_thermal_and_scan_step(0.5)
	_check(is_zero_approx(float(start_scan.get("escaneo_progreso", -1.0))), "Flotando en posición inicial lejos del perihelio no debe escanear")

	nav_ok.global_position = mision_ok.get_perihelion_position()
	nav_ok.rotation = Vector3.ZERO
	var step_shield: Dictionary = mision_ok.evaluate_thermal_and_scan_step(0.25)
	_check(bool(step_shield.get("escudo_alineado", false)), "Con nariz al Sol el escudo debe quedar alineado")
	_check(float(step_shield.get("flujo_neto", 99.0)) < 0.0, "Con escudo alineado y 2 radiadores debe disipar más calor del que entra")

	# Verificar ciclo CME: alerta -> llamarada activa
	mision_ok.trigger_cme_for_test(0.03)
	_check(mision_ok.get_cme_state() == "warning", "CME debe iniciar en estado de alerta")
	for _c in range(10):
		await physics_frame
	_check(mision_ok.get_cme_state() == "active", "CME debe pasar a erupción plasma activa tras alerta")
	nav_ok.global_position = mision_ok.get_perihelion_position()
	nav_ok.linear_velocity = Vector3.ZERO
	nav_ok.angular_velocity = Vector3.ZERO
	mision_ok._cme_active_timer = 0.0
	gs.sol_progreso["cme_estado"] = "calma"

	# Girar +90 grados para que el lado derecho (+X, espectrómetro) apunte al Sol (+Y)
	nav_ok.rotation = Vector3(0.0, 0.0, PI * 0.5)
	for _i in range(14):
		var st: Dictionary = mision_ok.evaluate_thermal_and_scan_step(0.2)
		if float(st.get("escaneo_progreso", 0.0)) >= 100.0:
			break
	_check(float(gs.sol_progreso["escaneo_progreso"]) >= 100.0, "Exponer espectrómetro lateral en perihelio debe completar escaneo al 100%")
	_check(float(gs.telemetria["temperatura"]) > 150.0, "Escanear de lado debe elevar significativamente la temperatura")

	# Regresar nariz al Sol dentro del perihelio no debe completar sin encendido de escape (> 9.2 m)
	nav_ok.rotation = Vector3.ZERO
	for _i in range(25):
		mision_ok.evaluate_thermal_and_scan_step(0.25)
	_check(not _mision_finalizada_recibida, "No debe completar Misión Solar sin salir de la zona crítica mediante encendido de escape")

	# Ejecutar salida fuera de zona crítica (> 9.2 m) y enfriar por debajo de 300 C
	nav_ok.global_position = mision_ok.SOL_POS + Vector3(0.0, -9.6, 0.0)
	for _i in range(45):
		mision_ok.evaluate_thermal_and_scan_step(0.25)
		if _mision_finalizada_recibida:
			break
	_check(_mision_finalizada_recibida and _mision_finalizada_exito, "Completar escaneo, enfriar < 300C y escapar de zona crítica debe emitir mision_finalizada(true)")
	_check(int(gs.telemetria["ciencia_obtenida"]) >= 200, "Misión Solar exitosa debe otorgar ciencia coronal + bonus escudo/radiador")

	mision_ok.queue_free()
	await process_frame

	# 5. ReporteFinal adaptado a Sol
	var rep_scene := load("res://scenes/ui/ReporteFinal.tscn") as PackedScene
	_check(rep_scene != null, "ReporteFinal.tscn debe cargar")
	var rep := rep_scene.instantiate()
	root.add_child(rep)
	await process_frame
	var lbl_res := rep.get_node_or_null("%LblResultado") as Label
	var lbl_met := rep.get_node_or_null("%LblMetricas") as Label
	_check(lbl_res != null and "EXITOSA" in lbl_res.text, "ReporteFinal debe mostrar MISIÓN EXITOSA")
	_check(lbl_met != null and "Escaneo Solar: 100%" in lbl_met.text and "Temperatura Pico" in lbl_met.text, "ReporteFinal debe mostrar métricas solares")
	rep.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_E2E_SOL_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_E2E_SOL_OK")
		quit(0)
