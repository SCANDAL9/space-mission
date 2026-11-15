class_name SurfaceRoverEVA
extends Node

## Manages deployable 2.5D planetary surface Rover (from bahia_rover) and
## EVA RCS Astronaut repair unit (welding damaged parts up to ~75% using kit charges).

signal vehiculo_cambiado(activo: String) # "nave", "rover", "eva"
signal muestra_recolectada(ciencia_ganada: int, total_muestras: int)
signal reparacion_eva_completada(grid_pos: Vector2i, nueva_salud: float, kits_restantes: int)

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")

var nave: RigidBody3D = null
var rover_body: RigidBody3D = null
var eva_body: RigidBody3D = null
var vehiculo_activo: String = "nave"
var suelo_y: float = 0.0
var gravedad: float = 1.62
var eva_kits_restantes: int = 3
var muestras_recogidas: int = 0
var ciencia_rover_total: int = 0

var _puntos_muestra: Array[Vector2] = [Vector2(-10.0, 0.0), Vector2(12.0, 0.0), Vector2(22.0, 0.0)]
var _muestras_tomadas_idx: Dictionary = {}


func setup(p_nave: RigidBody3D, p_suelo_y: float, p_gravedad: float) -> void:
	nave = p_nave
	suelo_y = p_suelo_y
	gravedad = p_gravedad


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func tiene_bahia_rover() -> bool:
	var gs := _gs()
	if gs == null:
		return false
	for item in gs.piezas_instaladas:
		if gs.resolver_id_pieza(str(item.get("id_pieza", ""))) == "bahia_rover":
			return true
	return false


func tiene_capacidad_eva() -> bool:
	var gs := _gs()
	if gs == null:
		return false
	for item in gs.piezas_instaladas:
		var id_p: String = gs.resolver_id_pieza(str(item.get("id_pieza", "")))
		if id_p in ["esclusa_eva", "capsula_tripulada", "nucleo_comando", "capsula_comando"]:
			return true
	return false


func desplegar_rover() -> RigidBody3D:
	if rover_body != null and is_instance_valid(rover_body):
		alternar_vehiculo_activo("rover")
		return rover_body
	if nave == null or not tiene_bahia_rover():
		return null
	var host := nave.get_parent()
	if host == null:
		return null

	var rb := RigidBody3D.new()
	rb.name = "SurfaceRover"
	rb.axis_lock_linear_z = true
	rb.axis_lock_angular_x = true
	rb.axis_lock_angular_y = true
	rb.mass = 120.0
	rb.gravity_scale = gravedad / 9.8 if gravedad > 0.0 else 0.16

	var chassis := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.42, 0.65)
	chassis.mesh = bm
	chassis.material_override = PartMeshFactoryScript.make_material(Color(0.88, 0.72, 0.28), 0.55, 0.32)
	rb.add_child(chassis)

	for wx in [-0.42, 0.42]:
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.20
		cm.bottom_radius = 0.20
		cm.height = 0.16
		w.mesh = cm
		w.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		w.position = Vector3(wx, -0.22, 0.34)
		w.material_override = PartMeshFactoryScript.make_material(Color(0.14, 0.16, 0.19), 0.15, 0.85)
		rb.add_child(w)

	var spot := SpotLight3D.new()
	spot.position = Vector3(0.55, 0.16, 0.0)
	spot.light_energy = 2.6
	spot.spot_range = 16.0
	rb.add_child(spot)

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.12, 0.62, 0.66)
	cs.shape = box
	rb.add_child(cs)

	host.add_child(rb)
	rb.global_position = nave.global_position + Vector3(1.35, -0.25, 0.0)
	rover_body = rb

	var gs := _gs()
	if gs != null:
		gs.emitir_alerta(gs.tr_es_en("Rover planetario desplegado [B]. Conduce con A/D.", "Planetary Rover deployed [B]. Drive with A/D."), "info")
	alternar_vehiculo_activo("rover")
	return rover_body


func desplegar_eva() -> RigidBody3D:
	if eva_body != null and is_instance_valid(eva_body):
		alternar_vehiculo_activo("eva")
		return eva_body
	if nave == null or not tiene_capacidad_eva():
		return null
	var host := nave.get_parent()
	if host == null:
		return null

	var rb := RigidBody3D.new()
	rb.name = "AstronautEVA"
	rb.axis_lock_linear_z = true
	rb.axis_lock_angular_x = true
	rb.axis_lock_angular_y = true
	rb.mass = 45.0
	rb.gravity_scale = gravedad / 9.8 if gravedad > 0.0 else 0.0
	rb.linear_damp = 0.35

	var suit := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.16
	cap.height = 0.52
	suit.mesh = cap
	suit.material_override = PartMeshFactoryScript.make_material(Color(0.94, 0.96, 0.99), 0.2, 0.45)
	rb.add_child(suit)

	var visor := MeshInstance3D.new()
	var vm := SphereMesh.new()
	vm.radius = 0.12
	vm.height = 0.22
	visor.mesh = vm
	visor.position = Vector3(0.06, 0.14, 0.08)
	visor.material_override = PartMeshFactoryScript.make_material(Color(0.96, 0.72, 0.18), 0.92, 0.12)
	rb.add_child(visor)

	var cs := CollisionShape3D.new()
	var col := CapsuleShape3D.new()
	col.radius = 0.18
	col.height = 0.56
	cs.shape = col
	rb.add_child(cs)

	host.add_child(rb)
	rb.global_position = nave.global_position + Vector3(-1.15, 0.15, 0.0)
	eva_body = rb

	var gs := _gs()
	if gs != null:
		gs.emitir_alerta(gs.tr_es_en("Astronauta EVA fuera de escotilla [U]. Acércate a una pieza averiada.", "EVA Astronaut on tether [U]. Approach damaged part to weld."), "info")
	alternar_vehiculo_activo("eva")
	return eva_body


func alternar_vehiculo_activo(objetivo: String = "") -> String:
	if objetivo != "":
		vehiculo_activo = objetivo
	elif vehiculo_activo == "nave":
		vehiculo_activo = "rover" if (rover_body != null and is_instance_valid(rover_body)) else ("eva" if (eva_body != null and is_instance_valid(eva_body)) else "nave")
	else:
		vehiculo_activo = "nave"
	vehiculo_cambiado.emit(vehiculo_activo)
	return vehiculo_activo


func recolectar_muestra_rover() -> int:
	if rover_body == null or not is_instance_valid(rover_body):
		return 0
	var rx := rover_body.global_position.x
	for i in range(_puntos_muestra.size()):
		if _muestras_tomadas_idx.has(i):
			continue
		if absf(rx - _puntos_muestra[i].x) <= 2.4:
			_muestras_tomadas_idx[i] = true
			muestras_recogidas += 1
			var sci := 35
			ciencia_rover_total += sci
			var gs := _gs()
			if gs != null:
				gs.telemetria["ciencia_obtenida"] = int(gs.telemetria.get("ciencia_obtenida", 0)) + sci
				gs.emitir_alerta(gs.tr_es_en("¡Muestra geológica recogida por Rover! +%d Ciencia." % sci, "Rover geological sample collected! +%d Science." % sci), "info")
			muestra_recolectada.emit(sci, muestras_recogidas)
			var afx := get_node_or_null("/root/AudioFX")
			if afx and afx.has_method("play_ui"):
				afx.play_ui("confirm")
			return sci
	return 0


func reparar_pieza_cercana_eva() -> Dictionary:
	if eva_kits_restantes <= 0 or nave == null:
		return {"ok": false, "motivo": "no_kits"}
	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm == null or chm.estados_piezas.is_empty():
		return {"ok": false, "motivo": "no_chm"}

	var ref_pos := eva_body.global_position if (eva_body != null and is_instance_valid(eva_body)) else nave.global_position
	var mejor_gp := Vector2i.ZERO
	var mejor_salud := 100.0
	var encontrada := false

	for gp in chm.estados_piezas.keys():
		var est: Dictionary = chm.estados_piezas[gp]
		var hp := float(est.get("salud", 100.0))
		if hp > 0.0 and hp < 75.0:
			var slot_world := nave.to_global(Vector3(gp.x * 0.9, gp.y * 0.9, 0.0))
			if ref_pos.distance_to(slot_world) <= 6.5 and hp < mejor_salud:
				mejor_salud = hp
				mejor_gp = gp
				encontrada = true

	if not encontrada:
		return {"ok": false, "motivo": "nothing_damaged"}

	eva_kits_restantes -= 1
	var nueva: float = float(chm.reparar_slot_eva(mejor_gp, 45.0, 75.0))
	reparacion_eva_completada.emit(mejor_gp, nueva, eva_kits_restantes)
	var afx := get_node_or_null("/root/AudioFX")
	if afx and afx.has_method("play_ui"):
		afx.play_ui("snap")
	var gs := _gs()
	if gs != null:
		gs.emitir_alerta(
			gs.tr_es_en("Soldadura EVA en (%d,%d): %.0f%% (Kits: %d)" % [mejor_gp.x, mejor_gp.y, nueva, eva_kits_restantes], "EVA weld on (%d,%d): %.0f%% (Kits: %d)" % [mejor_gp.x, mejor_gp.y, nueva, eva_kits_restantes]),
			"info"
		)
	return {"ok": true, "grid_pos": mejor_gp, "salud": nueva, "kits": eva_kits_restantes}


func _physics_process(_delta: float) -> void:
	if vehiculo_activo == "rover" and rover_body != null and is_instance_valid(rover_body):
		var drive := Input.get_action_strength("rcs_right") - Input.get_action_strength("rcs_left")
		if absf(drive) > 0.05:
			rover_body.apply_central_force(Vector3(drive * 280.0, 0.0, 0.0))
		recolectar_muestra_rover()
	elif vehiculo_activo == "eva" and eva_body != null and is_instance_valid(eva_body):
		var ix := Input.get_action_strength("rcs_right") - Input.get_action_strength("rcs_left")
		var iy := Input.get_action_strength("thrust_main") - Input.get_action_strength("thrust_reverse")
		if absf(ix) > 0.05 or absf(iy) > 0.05:
			eva_body.apply_central_force(Vector3(ix * 75.0, iy * 75.0, 0.0))
