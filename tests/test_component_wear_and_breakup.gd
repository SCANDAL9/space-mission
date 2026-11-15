extends SceneTree

## Unit & runtime tests for S4/T4:
## Component health, engine <50% thrust degradation, tank fuel leaks,
## aero/thermal ablator wear, EVA repair cap (75%), RigidBody3D breakup + BFS orphan drop,
## and multi-layer explosion signal emission.

var _failures: int = 0
var _detached_count: int = 0
var _explosion_count: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("COMPONENT_WEAR ASSERT FAILED: %s" % msg)
		_failures += 1


func _init() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	var chm: Node = root.get_node_or_null("ComponentHealthManager")
	var bus: Node = root.get_node_or_null("MissionLogBus")
	_check(gs != null and chm != null and bus != null, "Autoloads GameState, ComponentHealthManager y MissionLogBus deben existir")
	if gs == null or chm == null:
		quit(1)
		return

	chm.pieza_desprendida.connect(func(_gp: Vector2i, _id: String, _causa: String) -> void:
		_detached_count += 1
	)
	chm.explosion_generada.connect(func(_pos: Vector3, _esc: float) -> void:
		_explosion_count += 1
	)

	gs.establecer_modo_sandbox(true)
	gs.configurar_mision("sol")
	gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "stage": 1},
		{"id_pieza": "escudo_ablativo", "grid_pos": Vector2i(0, 1), "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(1, 0), "stage": 1},
		{"id_pieza": "panel_solar_fijo", "grid_pos": Vector2i(2, 0), "stage": 1},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "stage": 1}
	])
	gs.preparar_vuelo()

	var host := Node3D.new()
	root.add_child(host)
	var nave: RigidBody3D = (load("res://scenes/nave/NaveJugador.tscn") as PackedScene).instantiate() as RigidBody3D
	host.add_child(nave)
	await process_frame

	# 1. Engine <50% thrust drop
	_check(is_equal_approx(float(chm.obtener_factor_rendimiento_slot(Vector2i(0, -1))), 1.0), "Motor sano debe operar al 100%")
	chm.aplicar_dano_slot(Vector2i(0, -1), 65.0, "Prueba desgaste motor")
	var fac_deg: float = float(chm.obtener_factor_rendimiento_slot(Vector2i(0, -1)))
	_check(fac_deg > 0.0 and fac_deg < 0.75, "Motor bajo 50%% salud debe degradar empuje (factor=%.2f)" % fac_deg)

	# 2. Tank <65% triggers fuel leak & fuel loss in procesar_tick
	chm.aplicar_dano_slot(Vector2i(1, 0), 45.0, "Fisura tanque")
	var st_tank: Dictionary = chm.obtener_estado_slot(Vector2i(1, 0))
	_check(bool(st_tank.get("fuga_activa", false)), "Tanque <65% salud debe activar fuga_activa")
	var fuel_before := float(gs.telemetria.get("combustible", 0.0))
	chm.procesar_tick(1.0, 20.0, 0.0, true)
	var fuel_after := float(gs.telemetria.get("combustible", 0.0))
	_check(fuel_after < fuel_before, "Fuga activa debe drenar combustible en procesar_tick (%.2f -> %.2f)" % [fuel_before, fuel_after])

	# 3. EVA repair restores up to 75% and clears leak
	var hp_rep: float = float(chm.reparar_slot_eva(Vector2i(1, 0), 45.0, 75.0))
	_check(hp_rep <= 75.0 and hp_rep >= 74.9, "Reparación EVA debe capear salud en 75%% (got %.1f)" % hp_rep)
	_check(not bool(chm.obtener_estado_slot(Vector2i(1, 0)).get("fuga_activa", true)), "Reparar tanque >=65% debe sellar la fuga")

	# 4. Aerodynamic q_dyn > 160 damages fixed solar panel & thermal heat ablates shield ablator
	var hp_pan_0 := float(chm.obtener_estado_slot(Vector2i(2, 0)).get("salud", 100.0))
	var abl_0 := float(chm.obtener_estado_slot(Vector2i(0, 1)).get("ablator", 0.0))
	chm.procesar_tick(1.0, 620.0, 240.0, true)
	var hp_pan_1 := float(chm.obtener_estado_slot(Vector2i(2, 0)).get("salud", 100.0))
	var abl_1 := float(chm.obtener_estado_slot(Vector2i(0, 1)).get("ablator", 0.0))
	_check(hp_pan_1 < hp_pan_0, "q_dyn extremo debe dañar panel fijo (%.1f -> %.1f)" % [hp_pan_0, hp_pan_1])
	_check(abl_1 < abl_0, "Calor extremo debe consumir ablator del escudo antes del casco (%.1f -> %.1f)" % [abl_0, abl_1])

	# 5. Catastrophic breakup of tank at (1,0) explodes, detaches tank + BFS-orphaned panel (2,0)
	var count_before: int = gs.piezas_instaladas.size()
	var mass_before: float = nave.mass
	chm.aplicar_dano_slot(Vector2i(1, 0), 90.0, "Rotura catastrófica")
	await process_frame
	_check(_detached_count >= 1, "Desprendimiento de pieza crítica debe emitir pieza_desprendida")
	_check(_explosion_count >= 1, "Desprendimiento debe generar explosión multicapa")
	_check(gs.piezas_instaladas.size() <= count_before - 2, "Desprender (1,0) también debe soltar su rama huérfana (2,0) por BFS (%d -> %d)" % [count_before, gs.piezas_instaladas.size()])
	_check(nave.mass < mass_before, "Masa viva de la nave debe bajar tras perder módulo (%.1f -> %.1f)" % [mass_before, nave.mass])
	var has_debris_rb := false
	for ch in host.get_children():
		if ch != nave and ch is RigidBody3D:
			has_debris_rb = true
			break
	_check(has_debris_rb, "Debe instanciarse un RigidBody3D de escombros en la escena 3D")

	host.queue_free()
	await process_frame
	if _failures > 0:
		print("TEST_COMPONENT_WEAR_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_COMPONENT_WEAR_OK")
		quit(0)
