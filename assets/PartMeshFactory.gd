class_name PartMeshFactory
extends RefCounted

## Shared procedural 3D primitive factory for spacecraft parts.
## Reused by Hangar3D (preview) and NaveJugador (runtime flight mesh & collision).


static func make_material(albedo: Color, metallic: float = 0.45, roughness: float = 0.4, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


static func create_part_visual(id_pieza: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Visual_%s" % id_pieza

	match id_pieza:
		"nucleo_comando":
			var body := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.36
			cyl.bottom_radius = 0.44
			cyl.height = 0.85
			body.mesh = cyl
			body.material_override = make_material(Color(0.84, 0.87, 0.92), 0.6, 0.32)
			root.add_child(body)

			var window := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.16
			sphere.height = 0.24
			window.mesh = sphere
			window.position = Vector3(0.0, 0.12, 0.35)
			window.material_override = make_material(Color(0.25, 0.72, 0.95), 0.2, 0.1, Color(0.2, 0.7, 1.0), 0.8)
			root.add_child(window)

		"motor_quimico":
			var bell := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.18
			cone.bottom_radius = 0.36
			cone.height = 0.65
			bell.mesh = cone
			bell.material_override = make_material(Color(0.32, 0.34, 0.38), 0.85, 0.28)
			root.add_child(bell)

			var glow := MeshInstance3D.new()
			var nozzle := CylinderMesh.new()
			nozzle.top_radius = 0.24
			nozzle.bottom_radius = 0.12
			nozzle.height = 0.18
			glow.mesh = nozzle
			glow.position = Vector3(0.0, -0.32, 0.0)
			glow.material_override = make_material(Color(1.0, 0.55, 0.15), 0.1, 0.5, Color(1.0, 0.45, 0.1), 1.4)
			root.add_child(glow)

		"motor_ionico":
			var ring := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.28
			cyl.bottom_radius = 0.26
			cyl.height = 0.48
			ring.mesh = cyl
			ring.material_override = make_material(Color(0.45, 0.52, 0.62), 0.75, 0.3)
			root.add_child(ring)

			var core := MeshInstance3D.new()
			var disk := CylinderMesh.new()
			disk.top_radius = 0.2
			disk.bottom_radius = 0.2
			disk.height = 0.12
			core.mesh = disk
			core.position = Vector3(0.0, -0.24, 0.0)
			core.material_override = make_material(Color(0.3, 0.85, 1.0), 0.1, 0.2, Color(0.2, 0.8, 1.0), 2.0)
			root.add_child(core)

		"rcs_fino":
			var hub := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.48, 0.32, 0.48)
			hub.mesh = box
			hub.material_override = make_material(Color(0.75, 0.78, 0.82), 0.7, 0.35)
			root.add_child(hub)

			for dir_x in [-0.28, 0.28]:
				var nozzle := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.06
				cyl.bottom_radius = 0.09
				cyl.height = 0.18
				nozzle.mesh = cyl
				nozzle.rotation_degrees.z = 90.0 if dir_x < 0.0 else -90.0
				nozzle.position = Vector3(dir_x, 0.0, 0.0)
				nozzle.material_override = make_material(Color(0.35, 0.85, 0.95), 0.4, 0.3, Color(0.25, 0.85, 1.0), 0.9)
				root.add_child(nozzle)

		"tanque_std":
			var tank := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.34
			cyl.bottom_radius = 0.34
			cyl.height = 0.78
			tank.mesh = cyl
			tank.material_override = make_material(Color(0.92, 0.62, 0.2), 0.5, 0.4)
			root.add_child(tank)

		"panel_solar":
			var wing := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.92, 0.12, 0.55)
			wing.mesh = box
			wing.material_override = make_material(Color(0.1, 0.24, 0.62), 0.65, 0.2, Color(0.05, 0.15, 0.45), 0.35)
			root.add_child(wing)

		"bateria_li":
			var cell := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.56, 0.56, 0.56)
			cell.mesh = box
			cell.material_override = make_material(Color(0.2, 0.72, 0.46), 0.4, 0.35)
			root.add_child(cell)

		"escudo_carbono":
			var shield := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.52
			cyl.bottom_radius = 0.28
			cyl.height = 0.28
			shield.mesh = cyl
			shield.material_override = make_material(Color(0.18, 0.18, 0.22), 0.3, 0.75)
			root.add_child(shield)

		"espectrometro":
			var housing := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.45, 0.42, 0.45)
			housing.mesh = box
			housing.material_override = make_material(Color(0.62, 0.45, 0.85), 0.55, 0.3)
			root.add_child(housing)

		"satelite_rep":
			var dish := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.3
			sphere.height = 0.35
			dish.mesh = sphere
			dish.material_override = make_material(Color(0.88, 0.88, 0.92), 0.8, 0.25)
			root.add_child(dish)

		"modulo_iss_energia":
			var truss := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.42, 0.72, 0.42)
			truss.mesh = box
			truss.material_override = make_material(Color(0.88, 0.74, 0.24), 0.65, 0.35)
			root.add_child(truss)

			var array := MeshInstance3D.new()
			var panel := BoxMesh.new()
			panel.size = Vector3(0.95, 0.08, 0.5)
			array.mesh = panel
			array.position = Vector3(0.0, 0.15, 0.0)
			array.material_override = make_material(Color(0.12, 0.32, 0.72), 0.6, 0.22, Color(0.08, 0.22, 0.55), 0.3)
			root.add_child(array)

		"modulo_iss_habitacion":
			var hab := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.35
			cyl.bottom_radius = 0.35
			cyl.height = 0.82
			hab.mesh = cyl
			hab.material_override = make_material(Color(0.86, 0.88, 0.9), 0.55, 0.35)
			root.add_child(hab)

			var collar := MeshInstance3D.new()
			var ring := CylinderMesh.new()
			ring.top_radius = 0.38
			ring.bottom_radius = 0.38
			ring.height = 0.14
			collar.mesh = ring
			collar.position = Vector3(0.0, 0.34, 0.0)
			collar.material_override = make_material(Color(0.28, 0.65, 0.9), 0.5, 0.3)
			root.add_child(collar)

		"modulo_iss_laboratorio":
			var lab := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.32
			cyl.bottom_radius = 0.38
			cyl.height = 0.86
			lab.mesh = cyl
			lab.material_override = make_material(Color(0.76, 0.84, 0.95), 0.6, 0.28)
			root.add_child(lab)

			var beacon := MeshInstance3D.new()
			var orb := SphereMesh.new()
			orb.radius = 0.12
			orb.height = 0.24
			beacon.mesh = orb
			beacon.position = Vector3(0.0, 0.42, 0.0)
			beacon.material_override = make_material(Color(0.3, 0.95, 0.65), 0.2, 0.2, Color(0.2, 0.95, 0.6), 1.1)
			root.add_child(beacon)

		"patas_aterrizaje":
			var strut := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.09
			cyl.bottom_radius = 0.12
			cyl.height = 0.72
			strut.mesh = cyl
			strut.position = Vector3(0.0, 0.02, 0.0)
			strut.material_override = make_material(Color(0.76, 0.78, 0.82), 0.8, 0.3)
			root.add_child(strut)

			var piston := MeshInstance3D.new()
			var p_cyl := CylinderMesh.new()
			p_cyl.top_radius = 0.14
			p_cyl.bottom_radius = 0.14
			p_cyl.height = 0.26
			piston.mesh = p_cyl
			piston.position = Vector3(0.0, 0.2, 0.0)
			piston.material_override = make_material(Color(0.88, 0.68, 0.2), 0.7, 0.35)
			root.add_child(piston)

			var footpad := MeshInstance3D.new()
			var pad := CylinderMesh.new()
			pad.top_radius = 0.24
			pad.bottom_radius = 0.34
			pad.height = 0.1
			footpad.mesh = pad
			footpad.position = Vector3(0.0, -0.35, 0.0)
			footpad.material_override = make_material(Color(0.38, 0.42, 0.48), 0.85, 0.4)
			root.add_child(footpad)

		"radiador_termico":
			var manifold := MeshInstance3D.new()
			var rod := BoxMesh.new()
			rod.size = Vector3(0.24, 0.56, 0.16)
			manifold.mesh = rod
			manifold.material_override = make_material(Color(0.72, 0.42, 0.22), 0.75, 0.28)
			root.add_child(manifold)

			for fin_y in [-0.18, 0.0, 0.18]:
				var fin := MeshInstance3D.new()
				var plate := BoxMesh.new()
				plate.size = Vector3(0.86, 0.08, 0.44)
				fin.mesh = plate
				fin.position = Vector3(0.0, fin_y, 0.0)
				fin.material_override = make_material(Color(0.88, 0.9, 0.94), 0.65, 0.25, Color(0.9, 0.35, 0.12), 0.22)
				root.add_child(fin)

		"paracaidas_supersonico":
			var canister := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.22
			cyl.bottom_radius = 0.36
			cyl.height = 0.52
			canister.mesh = cyl
			canister.material_override = make_material(Color(0.92, 0.42, 0.16), 0.4, 0.45)
			root.add_child(canister)

			var cap := MeshInstance3D.new()
			var cap_cyl := CylinderMesh.new()
			cap_cyl.top_radius = 0.08
			cap_cyl.bottom_radius = 0.24
			cap_cyl.height = 0.18
			cap.mesh = cap_cyl
			cap.position = Vector3(0.0, 0.34, 0.0)
			cap.material_override = make_material(Color(0.96, 0.96, 0.98), 0.25, 0.55)
			root.add_child(cap)

		"computadora_vuelo":
			var chassis := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.5, 0.42, 0.46)
			chassis.mesh = box
			chassis.material_override = make_material(Color(0.14, 0.18, 0.26), 0.72, 0.28)
			root.add_child(chassis)

			var gold_plate := MeshInstance3D.new()
			var foil := BoxMesh.new()
			foil.size = Vector3(0.54, 0.14, 0.48)
			gold_plate.mesh = foil
			gold_plate.position = Vector3(0.0, -0.06, 0.0)
			gold_plate.material_override = make_material(Color(0.92, 0.72, 0.22), 0.85, 0.2)
			root.add_child(gold_plate)

			var led := MeshInstance3D.new()
			var led_sphere := SphereMesh.new()
			led_sphere.radius = 0.08
			led_sphere.height = 0.16
			led.mesh = led_sphere
			led.position = Vector3(0.0, 0.14, 0.24)
			led.material_override = make_material(Color(0.25, 0.95, 0.85), 0.1, 0.2, Color(0.2, 0.95, 0.85), 1.6)
			root.add_child(led)

		_:
			var fallback := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.6, 0.6, 0.6)
			fallback.mesh = box
			fallback.material_override = make_material(Color(0.7, 0.7, 0.7), 0.4, 0.5)
			root.add_child(fallback)

	return root


static func create_connectors(piezas: Array[Dictionary], spacing: float = 0.9) -> Node3D:
	var root := Node3D.new()
	root.name = "ConectoresEstructura"

	var ocupadas: Dictionary = {}
	for item in piezas:
		if item is Dictionary:
			ocupadas[item.get("grid_pos", Vector2i.ZERO)] = true

	var strut_mat := make_material(Color(0.36, 0.42, 0.52), 0.85, 0.35)
	for pos in ocupadas.keys():
		for dir in [Vector2i(1, 0), Vector2i(0, 1)]:
			var neighbor: Vector2i = pos + dir
			if not ocupadas.has(neighbor):
				continue
			var strut := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.09
			cyl.bottom_radius = 0.09
			cyl.height = spacing * 0.75
			strut.mesh = cyl
			strut.material_override = strut_mat
			var mid := (Vector2(pos) + Vector2(neighbor)) * 0.5 * spacing
			strut.position = Vector3(mid.x, mid.y, 0.0)
			if dir.x != 0:
				strut.rotation_degrees.z = 90.0
			root.add_child(strut)

	return root
