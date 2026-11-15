extends SceneTree

## Unit tests for S1/T1: Free unbounded assembly (>9 pieces H/V), BFS connectivity,
## structural flex check, stage-by-stage Tsiolkovsky Delta-V, TWR on all planets,
## extended catalog (~53 parts), presets for all 7 missions, Campaign/Sandbox, and PartMeshFactory.

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("STAGING/DV ASSERT FAILED: %s" % msg)
		_failures += 1


func _init() -> void:
	var gs_script := load("res://autoload/GameState.gd") as GDScript
	_check(gs_script != null, "GameState.gd debe cargar")
	if gs_script == null:
		quit(1)
		return

	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	var owns_gs: bool = false
	if gs == null:
		gs = gs_script.new()
		gs.name = "GameState"
		root.add_child(gs)
		owns_gs = true
		await process_frame

	# 1. Construcción libre > 15 piezas vertical y horizontal (sin techo 3x3 ni 9)
	gs.establecer_modo_sandbox(true)
	gs.configurar_mision("lanzamiento")
	var tall_ship: Array = []
	for y in range(-7, 8):
		var pid := "tanque_micro"
		var st := 2
		if y == 0:
			pid = "nucleo_comando"
		elif y == 7:
			pid = "cono_aerodinamico"
		elif y == -7:
			pid = "motor_ascenso"
			st = 1
		elif y == -2:
			pid = "desacoplador_axial"
			st = 1
		elif y < -2:
			pid = "tanque_micro"
			st = 1
		tall_ship.append({"id_pieza": pid, "grid_pos": Vector2i(0, y), "stage": st, "rot_deg": 0})
	_check(tall_ship.size() == 15, "Nave vertical de prueba debe tener 15 piezas")
	gs.establecer_piezas(tall_ship)
	var st_tall: Dictionary = gs.calcular_estadisticas_nave()
	_check(not bool(st_tall["has_disconnected"]), "Nave vertical 15 piezas conectada no debe tener desconectadas")
	_check(float(st_tall["deltav_total"]) > 100.0, "Nave vertical multietapa debe reportar Delta-V Tsiolkovsky > 100 m/s (got %.1f)" % float(st_tall["deltav_total"]))
	_check(int(st_tall["stage_count"]) == 2, "Debe detectar exactamente 2 etapas")
	_check(gs.obtener_deltav_estimado() > 100.0, "GameState.obtener_deltav_estimado() ya no puede devolver 0.0")
	_check(float(st_tall["twr_mision"]) > 0.5, "TWR debe calcularse también para Tierra (lanzamiento)")

	# Horizontal 15-piece beam + cantilever warning + strut fix
	var horiz_ship: Array = [{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "stage": 1}]
	horiz_ship.append({"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "stage": 1})
	horiz_ship.append({"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "stage": 1})
	for x in range(1, 7):
		horiz_ship.append({"id_pieza": "panel_solar_fijo", "grid_pos": Vector2i(x, 0), "stage": 1})
		horiz_ship.append({"id_pieza": "panel_solar_fijo", "grid_pos": Vector2i(-x, 0), "stage": 1})
	_check(horiz_ship.size() == 15, "Nave horizontal debe tener 15 piezas")
	gs.establecer_piezas(horiz_ship)
	var st_horiz: Dictionary = gs.calcular_estadisticas_nave()
	_check(not bool(st_horiz["has_disconnected"]), "Brazos horizontales largos conectados deben ser válidos por BFS")
	_check(Array(st_horiz["flex_risk_indices"]).size() > 0, "Voladizo largo sin puntal/truss debe marcar alerta de flexión estructural")

	# Disconnected part invalidation
	horiz_ship.append({"id_pieza": "bateria_compacta", "grid_pos": Vector2i(9, 4), "stage": 1})
	gs.establecer_piezas(horiz_ship)
	var st_disc: Dictionary = gs.calcular_estadisticas_nave()
	_check(bool(st_disc["has_disconnected"]) and not bool(st_disc["es_valida"]), "Pieza flotante desconectada debe bloquear lanzamiento")

	# 2. Parámetros editables por pieza: fuel_fill cambia masa y Delta-V real
	gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "stage": 1, "params": {"fuel_fill": 1.0}},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "stage": 1, "params": {"thrust_limit": 1.0}}
	])
	var dv_full: float = gs.obtener_deltav_estimado()
	var m_full: float = float(gs.telemetria["masa_total"])
	gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 0), "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, 1), "stage": 1, "params": {"fuel_fill": 0.5}},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "stage": 1, "params": {"thrust_limit": 0.5}}
	])
	var dv_half: float = gs.obtener_deltav_estimado()
	var m_half: float = float(gs.telemetria["masa_total"])
	_check(m_half < m_full, "Reducir fuel_fill a 50% debe bajar masa total")
	_check(dv_half > 0.0 and dv_half < dv_full, "Reducir carga de combustible debe reducir Delta-V Tsiolkovsky")

	# 3. Presets completos y válidos para las 7 misiones (arquetipos 0 y 1)
	for mid in ["lanzamiento", "iss", "luna", "lado_oscuro", "marte", "sol", "retorno_tierra"]:
		_check(gs.MISIONES_CONFIG.has(mid), "Falta misión %s en MISIONES_CONFIG" % mid)
		gs.configurar_mision(mid)
		for var_idx in [0, 1]:
			gs.cargar_preset_arquetipo(mid, var_idx)
			var pst: Dictionary = gs.calcular_estadisticas_nave()
			_check(bool(pst["es_valida"]), "Preset %s (arquetipo %d) debe ser válido: %s" % [mid, var_idx, str(pst["errores"])])
			_check(float(pst["deltav_total"]) > 0.0, "Preset %s (%d) debe tener Delta-V > 0" % [mid, var_idx])
			_check(float(pst["twr_mision"]) > 0.0, "Preset %s (%d) debe calcular TWR > 0" % [mid, var_idx])
		if mid == "iss":
			var iss_st: Dictionary = gs.calcular_estadisticas_nave()
			var puertos: Array = iss_st.get("modulos_iss_puertos", [])
			_check(not puertos.is_empty() and bool(puertos[0].get("en_puerto", false)), "Preset ISS debe montar módulo sobre puerto de acople visible")

	# 4. Catálogo ampliado + PartMeshFactory cobertura total
	_check(gs.catalogo_piezas.size() >= 45, "Catálogo debe superar 45 piezas diferenciadas (actual: %d)" % gs.catalogo_piezas.size())
	var factory := load("res://assets/PartMeshFactory.gd") as GDScript
	for part_id in gs.catalogo_piezas.keys():
		var mesh_node: Node3D = factory.create_part_visual_oriented(str(part_id), 90)
		_check(mesh_node != null and mesh_node.get_child_count() > 0, "Falta geometría procedural en PartMeshFactory para %s" % str(part_id))
		if mesh_node != null:
			mesh_node.free()

	# 5. Campaña I+D y Sandbox + Blueprints con rot_deg/stage/params
	gs.establecer_modo_sandbox(false)
	_check(not gs.esta_pieza_desbloqueada("bahia_rover"), "Pieza avanzada bahia_rover debe iniciar bloqueada sin ciencia/Sandbox")
	gs.ciencia_acumulada = 100
	_check(gs.desbloquear_pieza("bahia_rover") and gs.esta_pieza_desbloqueada("bahia_rover"), "Debe poderse desbloquear bahia_rover gastando ciencia")

	# 6. T3 Físicas en tiempo real: cero damping en vacío, masa dinámica al quemar combustible y expulsión física de etapa
	var rt_gs: Node = root.get_node_or_null("GameState")
	if rt_gs == null:
		rt_gs = gs
	rt_gs.establecer_modo_sandbox(true)
	rt_gs.configurar_mision("iss")
	rt_gs.establecer_piezas([
		{"id_pieza": "nucleo_comando", "grid_pos": Vector2i(0, 1), "stage": 2},
		{"id_pieza": "tanque_micro", "grid_pos": Vector2i(0, 0), "stage": 2},
		{"id_pieza": "motor_quimico", "grid_pos": Vector2i(0, -1), "stage": 2},
		{"id_pieza": "desacoplador_axial", "grid_pos": Vector2i(0, -2), "stage": 1},
		{"id_pieza": "tanque_std", "grid_pos": Vector2i(0, -3), "stage": 1},
		{"id_pieza": "motor_ascenso", "grid_pos": Vector2i(0, -4), "stage": 1}
	])
	rt_gs.preparar_vuelo()
	var host := Node3D.new()
	root.add_child(host)
	var nave_scene := load("res://scenes/nave/NaveJugador.tscn") as PackedScene
	var nave: RigidBody3D = nave_scene.instantiate() as RigidBody3D
	host.add_child(nave)
	await process_frame
	_check(is_zero_approx(nave.linear_damp), "NaveJugador debe mantener linear_damp == 0.0 en vacío")
	_check(is_zero_approx(nave.angular_damp), "NaveJugador debe mantener angular_damp == 0.0 en vacío")
	var m_full_rt: float = nave.mass
	nave.recalcular_masa_y_com_en_vivo(10.0, float(rt_gs.telemetria.get("combustible_max", 200.0)))
	_check(nave.mass < m_full_rt, "Consumir combustible debe reducir mass dinámica de RigidBody3D (%.1f -> %.1f)" % [m_full_rt, nave.mass])
	var ejected: Array = nave.separar_etapa_actual()
	_check(ejected.size() >= 1 and ejected[0] is RigidBody3D, "separar_etapa_actual() debe desprender escombros físicos RigidBody3D")
	_check(int(rt_gs.telemetria.get("etapa_actual", 1)) == 2, "separar_etapa_actual() debe avanzar etapa_actual de 1 a 2")
	host.queue_free()
	await process_frame

	if owns_gs:
		gs.free()
	if _failures > 0:
		print("TEST_STAGING_DELTAV_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_STAGING_DELTAV_OK")
		quit(0)
