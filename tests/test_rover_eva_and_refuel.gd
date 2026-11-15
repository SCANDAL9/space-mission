extends SceneTree

const SurfaceRoverEVAScript := preload("res://core/SurfaceRoverEVA.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")

var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		push_error("FAIL: " + msg)


func _init() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		_fails.append("Missing /root/GameState autoload")
		quit(1)
		return

	_run_tests.call_deferred(gs)


func _run_tests(gs: Node) -> void:
	# 1. SurfaceRoverEVA: Rover deploy from bahia_rover + sample collection + EVA welding up to 75%
	gs.configurar_mision("luna")
	gs.establecer_piezas([
		{"id_pieza": "capsula_tripulada", "grid_pos": Vector2i(0, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "bahia_rover", "grid_pos": Vector2i(0, 0), "rot_deg": 0, "stage": 1},
		{"id_pieza": "esclusa_eva", "grid_pos": Vector2i(-1, 1), "rot_deg": 0, "stage": 1},
		{"id_pieza": "motor_aterrizaje", "grid_pos": Vector2i(0, -1), "rot_deg": 0, "stage": 1}
	])
	gs.preparar_vuelo()

	var host := Node3D.new()
	root.add_child(host)
	var nave_scene := load("res://scenes/nave/NaveJugador.tscn") as PackedScene
	var nave := nave_scene.instantiate() as RigidBody3D
	host.add_child(nave)
	nave.global_position = Vector3(0.0, 2.0, 0.0)
	nave.freeze = true
	await physics_frame

	var ctrl := nave.find_child("ControlVuelo", true, false)
	_check(ctrl != null, "NaveJugador debe tener nodo ControlVuelo")
	_check(ctrl.has_method("toggle_rover_o_muestra"), "ControlVuelo debe exponer toggle_rover_o_muestra")
	_check(ctrl.has_method("toggle_eva_o_reparar"), "ControlVuelo debe exponer toggle_eva_o_reparar")
	_check(ctrl.has_method("trasvasar_o_desplegar_depot"), "ControlVuelo debe exponer trasvasar_o_desplegar_depot")

	var reva := SurfaceRoverEVAScript.new()
	host.add_child(reva)
	reva.setup(nave, 0.0, 1.62)
	_check(reva.tiene_bahia_rover(), "Debe detectar bahia_rover instalada")
	_check(reva.tiene_capacidad_eva(), "Debe detectar capacidad EVA via esclusa_eva/capsula_tripulada")

	var rover := reva.desplegar_rover()
	_check(rover != null and is_instance_valid(rover), "Rover RigidBody3D debe desplegarse")
	_check(reva.vehiculo_activo == "rover", "Vehiculo activo debe cambiar a 'rover'")

	var sci_before := int(gs.telemetria.get("ciencia_obtenida", 0))
	rover.freeze = true
	rover.global_position = Vector3(-10.0, 0.5, 0.0)
	var gained := reva.recolectar_muestra_rover()
	_check(gained == 35, "Rover debe recolectar +35 Ciencia en punto de muestra (-10, 0), obtenido %d" % gained)
	_check(int(gs.telemetria.get("ciencia_obtenida", 0)) == sci_before + 35, "Telemetria ciencia_obtenida debe sumar +35")

	var eva := reva.desplegar_eva()
	_check(eva != null and is_instance_valid(eva), "Astronauta EVA RigidBody3D debe desplegarse")
	_check(reva.vehiculo_activo == "eva", "Vehiculo activo debe cambiar a 'eva'")
	eva.freeze = true
	eva.global_position = nave.global_position + Vector3(-0.6, 0.0, 0.0)

	var chm := root.get_node_or_null("ComponentHealthManager")
	_check(chm != null, "Missing /root/ComponentHealthManager")
	chm.aplicar_dano_slot(Vector2i(0, -1), 65.0, "Prueba impacto aterrizaje")
	var hp_damaged := float(chm.estados_piezas[Vector2i(0, -1)]["salud"])
	_check(hp_damaged < 50.0, "Slot (0,-1) debe quedar bajo 50%% antes de soldadura EVA (%.1f)" % hp_damaged)

	var kits_before := reva.eva_kits_restantes
	var res_eva := reva.reparar_pieza_cercana_eva()
	_check(bool(res_eva.get("ok", false)), "Soldadura EVA debe reparar slot cercano: " + str(res_eva))
	_check(reva.eva_kits_restantes == kits_before - 1, "Debe consumir exactamente 1 kit EVA")
	var hp_repaired := float(chm.estados_piezas[Vector2i(0, -1)]["salud"])
	_check(hp_repaired <= 75.01 and hp_repaired >= 74.9, "Soldadura EVA debe restaurar hasta 75%% (fue %.1f)" % hp_repaired)

	# 2. OrbitalDepotManager: persistence, 3D spawn, distance/speed transfer gate & live refuel
	var test_path := "user://test_orbital_assets_tmp.json"
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))

	var depot_parts: Array = [
		{"id_pieza": "nucleo_estacion", "grid_pos": Vector2i(0, 0)},
		{"id_pieza": "puerto_transferencia", "grid_pos": Vector2i(1, 0)}
	]
	_check(OrbitalDepotScript.tiene_capacidad_estacion(depot_parts), "Debe reconocer nucleo_estacion + puerto_transferencia")

	var saved := OrbitalDepotScript.guardar_estacion_en_orbita(
		"iss", Vector2(22.0, 14.0), depot_parts, 120.0, 80.0, "Depósito Alfa", test_path
	)
	var est_id := str(saved.get("id", ""))
	_check(est_id != "", "guardar_estacion_en_orbita debe asignar un ID válido")
	var listed := OrbitalDepotScript.listar_estaciones("iss", test_path)
	_check(listed.size() == 1, "Debe persistir y listar 1 depósito en user://test_orbital_assets_tmp.json")

	var spawned := OrbitalDepotScript.spawnear_depositos_en_mision(host, "iss", test_path)
	_check(spawned.size() == 1 and spawned[0].find_child("DepotLabel", true, false) != null, "Debe instanciar depósito 3D con DepotLabel")

	# Too far check
	nave.global_position = Vector3(0.0, 2.0, 0.0)
	nave.linear_velocity = Vector3.ZERO
	var res_far := OrbitalDepotScript.trasvasar_recursos(est_id, 0.5, nave, gs.telemetria, test_path)
	_check(not bool(res_far.get("ok", true)) and str(res_far.get("motivo", "")) == "too_far", "Trasvase lejano debe rechazarse con 'too_far'")

	# Too fast check
	nave.global_position = Vector3(22.0, 14.0, 0.0)
	nave.linear_velocity = Vector3(1.5, 0.0, 0.0)
	var res_fast := OrbitalDepotScript.trasvasar_recursos(est_id, 0.5, nave, gs.telemetria, test_path)
	_check(not bool(res_fast.get("ok", true)) and str(res_fast.get("motivo", "")) == "too_fast", "Trasvase rápido debe rechazarse con 'too_fast'")

	# Valid proximity + slow speed refuel
	nave.linear_velocity = Vector3(0.1, 0.0, 0.0)
	gs.telemetria["combustible_max"] = 100.0
	gs.telemetria["combustible"] = 40.0
	gs.telemetria["energia_max"] = 100.0
	gs.telemetria["energia"] = 50.0
	var res_ok := OrbitalDepotScript.trasvasar_recursos(est_id, 1.0, nave, gs.telemetria, test_path)
	_check(bool(res_ok.get("ok", false)), "Trasvase cercano y lento debe tener éxito: " + str(res_ok))
	_check(float(gs.telemetria.get("combustible", 0.0)) > 40.0, "Combustible de nave debe aumentar tras trasvase")
	_check(float(gs.telemetria.get("energia", 0.0)) > 50.0, "Energía de nave debe aumentar tras trasvase")
	_check(float(res_ok.get("depot_fuel_left", 999.0)) < 120.0, "Combustible restante del depósito debe decrementar")

	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))

	host.queue_free()
	await process_frame

	if _fails.is_empty():
		print("TEST_ROVER_EVA_REFUEL_OK")
		quit(0)
	else:
		print("TEST_ROVER_EVA_REFUEL_FAILED: ", _fails)
		quit(1)
