class_name OrbitalDepotManager
extends RefCounted

## Manages persistent player-deployed Orbital Stations & Fuel Depots in user://orbital_assets.json
## and physical port-to-port fuel/battery transfer across missions.

const DEFAULT_PATH := "user://orbital_assets.json"
const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")


static func _load_all(path: String = DEFAULT_PATH) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Array else []


static func _save_all(arr: Array, path: String = DEFAULT_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(arr, "\t"))
	f.close()


static func tiene_capacidad_estacion(piezas: Array) -> bool:
	var has_core := false
	var has_port := false
	for item in piezas:
		if not (item is Dictionary):
			continue
		var id_p := str(item.get("id_pieza", ""))
		if id_p == "nucleo_estacion":
			has_core = true
		elif id_p in ["puerto_transferencia", "puerto_acople"]:
			has_port = true
	return has_core and has_port


static func guardar_estacion_en_orbita(
	mision_id: String,
	pos: Vector2,
	piezas: Array,
	fuel_actual: float,
	energia_actual: float,
	nombre: String = "",
	path: String = DEFAULT_PATH
) -> Dictionary:
	var all := _load_all(path)
	var id_est := "depot_%s_%d" % [mision_id, Time.get_ticks_msec() + all.size()]
	var fuel_cap := maxf(80.0, fuel_actual)
	var bat_cap := maxf(60.0, energia_actual)
	var rec := {
		"id": id_est,
		"nombre": nombre if nombre != "" else ("Orbital Depot · %s #%d" % [mision_id.to_upper(), all.size() + 1]),
		"mision": mision_id,
		"pos_x": pos.x,
		"pos_y": pos.y,
		"combustible": maxf(0.0, fuel_actual),
		"combustible_max": fuel_cap,
		"energia": maxf(0.0, energia_actual),
		"energia_max": bat_cap,
		"num_piezas": piezas.size()
	}
	all.append(rec)
	_save_all(all, path)
	return rec


static func listar_estaciones(mision_filtro: String = "", path: String = DEFAULT_PATH) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in _load_all(path):
		if not (item is Dictionary):
			continue
		if mision_filtro != "" and str(item.get("mision", "")) != mision_filtro:
			continue
		out.append(item)
	return out


static func eliminar_estacion(est_id: String, path: String = DEFAULT_PATH) -> void:
	var out: Array = []
	for item in _load_all(path):
		if item is Dictionary and str(item.get("id", "")) == est_id:
			continue
		out.append(item)
	_save_all(out, path)


static func spawnear_depositos_en_mision(parent_3d: Node3D, mision_id: String, path: String = DEFAULT_PATH) -> Array[Node3D]:
	var spawned: Array[Node3D] = []
	if parent_3d == null:
		return spawned
	var deps := listar_estaciones(mision_id, path)
	for dep in deps:
		var node := Node3D.new()
		node.name = str(dep.get("id", "OrbitalDepot"))
		node.set_meta("depot_id", str(dep.get("id", "")))
		node.position = Vector3(float(dep.get("pos_x", 10.0)), float(dep.get("pos_y", 10.0)), 0.0)

		var core_vis := PartMeshFactoryScript.create_part_visual("nucleo_estacion")
		node.add_child(core_vis)
		var port_vis := PartMeshFactoryScript.create_part_visual("puerto_transferencia")
		port_vis.position = Vector3(-0.9, 0.0, 0.0)
		port_vis.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		node.add_child(port_vis)
		var pan_vis := PartMeshFactoryScript.create_part_visual("panel_solar")
		pan_vis.position = Vector3(0.0, 1.1, 0.0)
		node.add_child(pan_vis)

		var lbl := Label3D.new()
		lbl.name = "DepotLabel"
		lbl.text = "%s\nF:%.0f | E:%.0f" % [str(dep.get("nombre", "DEPOT")), float(dep.get("combustible", 0.0)), float(dep.get("energia", 0.0))]
		lbl.font_size = 24
		lbl.pixel_size = 0.015
		lbl.position = Vector3(0.0, 1.9, 0.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.32, 0.94, 0.88)
		node.add_child(lbl)

		parent_3d.add_child(node)
		spawned.append(node)
	return spawned


static func trasvasar_recursos(
	est_id: String,
	delta: float,
	nave: RigidBody3D,
	telemetria: Dictionary,
	path: String = DEFAULT_PATH
) -> Dictionary:
	if nave == null:
		return {"ok": false, "motivo": "no_ship"}
	var all := _load_all(path)
	for idx in range(all.size()):
		var dep: Variant = all[idx]
		if not (dep is Dictionary) or str(dep.get("id", "")) != est_id:
			continue
		var dpos := Vector3(float(dep.get("pos_x", 0.0)), float(dep.get("pos_y", 0.0)), 0.0)
		var dist := nave.global_position.distance_to(dpos)
		var spd := Vector2(nave.linear_velocity.x, nave.linear_velocity.y).length()
		if dist > 3.2:
			return {"ok": false, "motivo": "too_far", "dist": dist}
		if spd > 0.70:
			return {"ok": false, "motivo": "too_fast", "speed": spd}

		var ship_fuel := float(telemetria.get("combustible", 0.0))
		var ship_fuel_max := float(telemetria.get("combustible_max", 0.0))
		var dep_fuel := float(dep.get("combustible", 0.0))
		var transfer_f := minf(dep_fuel, minf(28.0 * delta, maxf(0.0, ship_fuel_max - ship_fuel)))

		var ship_bat := float(telemetria.get("energia", 0.0))
		var ship_bat_max := float(telemetria.get("energia_max", 100.0))
		var dep_bat := float(dep.get("energia", 0.0))
		var transfer_e := minf(dep_bat, minf(20.0 * delta, maxf(0.0, ship_bat_max - ship_bat)))

		if transfer_f <= 0.001 and transfer_e <= 0.001:
			return {"ok": false, "motivo": "full_or_empty"}

		telemetria["combustible"] = ship_fuel + transfer_f
		telemetria["energia"] = ship_bat + transfer_e
		dep["combustible"] = dep_fuel - transfer_f
		dep["energia"] = dep_bat - transfer_e
		all[idx] = dep
		_save_all(all, path)
		if nave.has_method("recalcular_masa_y_com_en_vivo"):
			nave.recalcular_masa_y_com_en_vivo(float(telemetria["combustible"]), ship_fuel_max)
		return {
			"ok": true,
			"fuel_added": transfer_f,
			"power_added": transfer_e,
			"depot_fuel_left": float(dep["combustible"])
		}
	return {"ok": false, "motivo": "not_found"}
