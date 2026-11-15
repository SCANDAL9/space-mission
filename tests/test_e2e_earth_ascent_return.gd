extends SceneTree

var _fails: Array[String] = []
var _launch_done: bool = false
var _exito_launch: bool = false
var _ret_done: bool = false
var _exito_ret: bool = false
var _ret_det: Dictionary = {}
var _fase_actual: String = ""


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		push_error("FAIL: " + msg)


func _on_mision_finalizada(ex: bool, det: Dictionary) -> void:
	if _fase_actual == "launch" and not _launch_done:
		_launch_done = true
		_exito_launch = ex
	elif _fase_actual == "return" and not _ret_done:
		_ret_done = true
		_exito_ret = ex
		_ret_det = det.duplicate(true)


func _init() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		_fails.append("Missing /root/GameState autoload")
		quit(1)
		return
	gs.mision_finalizada.connect(_on_mision_finalizada)
	_run_tests.call_deferred(gs)


func _run_tests(gs: Node) -> void:
	# 1. Mission 0: Earth Launch -> LEO (Autopilot)
	_fase_actual = "launch"
	_launch_done = false
	_exito_launch = false
	gs.establecer_modo_piloto("auto")
	gs.configurar_mision("lanzamiento")
	gs.cargar_preset_lanzamiento(0)
	gs.preparar_vuelo()

	var launch_scene := load("res://scenes/misiones/MisionLanzamiento.tscn") as PackedScene
	_check(launch_scene != null, "MisionLanzamiento.tscn debe cargar")
	var launch_node := launch_scene.instantiate()
	root.add_child(launch_node)

	var step_launch := 0
	while not _launch_done and step_launch < 1600:
		await physics_frame
		step_launch += 1

	_check(_launch_done and _exito_launch, "MisionLanzamiento debe alcanzar órbita LEO con éxito en piloto automático (steps=%d, done=%s)" % [step_launch, str(_launch_done)])
	_check(bool(launch_node.get("max_q_superado")), "MisionLanzamiento debe superar ventana Max-Q")
	_check(bool(launch_node.get("meco_superado")), "MisionLanzamiento debe registrar MECO / separación etapa")

	launch_node.queue_free()
	await process_frame

	# 2. Mission 6: Earth Return & Recovery (Ocean Splashdown Autopilot)
	_fase_actual = "return"
	_ret_done = false
	_exito_ret = false
	_ret_det = {}
	gs.establecer_modo_piloto("auto")
	gs.configurar_mision("retorno_tierra")
	gs.cargar_preset_retorno_tierra(0)
	gs.preparar_vuelo()

	var ret_scene := load("res://scenes/misiones/MisionRetornoTierra.tscn") as PackedScene
	_check(ret_scene != null, "MisionRetornoTierra.tscn debe cargar")
	var ret_node := ret_scene.instantiate()
	root.add_child(ret_node)

	var step_ret := 0
	while not _ret_done and step_ret < 1800:
		await physics_frame
		step_ret += 1

	_check(_ret_done and _exito_ret, "MisionRetornoTierra debe completar amerizaje/aterrizaje en piloto automático (steps=%d, done=%s, det=%s)" % [step_ret, str(_ret_done), str(_ret_det)])
	_check(bool(_ret_det.get("paracaidas_desplegado", false)), "MisionRetornoTierra debe desplegar paracaídas")
	_check(str(_ret_det.get("rango", "")) in ["S", "A"], "Rango en MisionRetornoTierra debe ser S o A (fue '%s')" % str(_ret_det.get("rango", "")))

	ret_node.queue_free()
	await process_frame

	if _fails.is_empty():
		print("TEST_E2E_EARTH_ASCENT_RETURN_OK")
		quit(0)
	else:
		print("TEST_E2E_EARTH_ASCENT_RETURN_FAILED: ", _fails)
		quit(1)
