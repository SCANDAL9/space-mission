class_name PartMeshFactory
extends RefCounted

## Shared procedural 3D PBR factory for spacecraft parts.
## Reused by Hangar3D (preview) and NaveJugador (runtime flight mesh & collision).

const VisualFX := preload("res://assets/VisualFXLibrary.gd")


static func make_material(albedo: Color, metallic: float = 0.45, roughness: float = 0.4, emission: Color = Color.BLACK, emission_energy: float = 0.0, noise_key: String = "aerospace_hull") -> StandardMaterial3D:
	return VisualFX.make_textured_pbr(albedo, metallic, roughness, emission, emission_energy, noise_key, 0.16, 1.8, 0.35)


static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _cyl(top_r: float, bot_r: float, h: float, segs: int = 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	return c


static func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


static func create_part_visual(id_pieza: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Visual_%s" % id_pieza

	var mat_ceramic := VisualFX.make_ceramic_material(Color(0.87, 0.90, 0.95))
	var mat_titanium := VisualFX.make_titanium_material(Color(0.46, 0.53, 0.62))
	var mat_dark_alloy := VisualFX.make_titanium_material(Color(0.24, 0.28, 0.34))
	var mat_gold := VisualFX.make_gold_mli_material()
	var mat_solar := VisualFX.make_solar_panel_material()
	var mat_carbon := VisualFX.make_carbon_shield_material()

	match id_pieza:
		"nucleo_comando":
			_add_mesh(root, _cyl(0.34, 0.44, 0.82), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _cyl(0.45, 0.45, 0.12), mat_dark_alloy, Vector3(0.0, -0.35, 0.0))
			_add_mesh(root, _cyl(0.36, 0.36, 0.08), mat_titanium, Vector3(0.0, 0.39, 0.0))
			_add_mesh(root, _cyl(0.43, 0.43, 0.10), mat_gold, Vector3(0.0, -0.14, 0.0))
			var sphere := SphereMesh.new()
			sphere.radius = 0.16
			sphere.height = 0.24
			var mat_visor := make_material(Color(0.22, 0.72, 0.98), 0.35, 0.08, Color(0.16, 0.66, 0.95), 0.85, "glass_visor")
			_add_mesh(root, sphere, mat_visor, Vector3(0.0, 0.14, 0.34))
			_add_mesh(root, _cyl(0.19, 0.19, 0.06), mat_dark_alloy, Vector3(0.0, 0.14, 0.32), Vector3(90.0, 0.0, 0.0))

		"motor_quimico":
			_add_mesh(root, _cyl(0.26, 0.28, 0.22), mat_titanium, Vector3(0.0, 0.26, 0.0))
			_add_mesh(root, _cyl(0.16, 0.38, 0.56, 24), mat_dark_alloy, Vector3(0.0, -0.08, 0.0))
			_add_mesh(root, _cyl(0.22, 0.22, 0.07), mat_gold, Vector3(0.0, 0.16, 0.0))
			var mat_nozzle := make_material(Color(0.98, 0.55, 0.18), 0.2, 0.4, Color(1.0, 0.48, 0.12), 1.35, "engine_glow")
			_add_mesh(root, _cyl(0.26, 0.14, 0.14), mat_nozzle, Vector3(0.0, -0.34, 0.0))

		"motor_ionico":
			_add_mesh(root, _cyl(0.28, 0.28, 0.46, 24), mat_titanium, Vector3.ZERO)
			_add_mesh(root, _cyl(0.32, 0.32, 0.08, 24), mat_dark_alloy, Vector3(0.0, 0.18, 0.0))
			_add_mesh(root, _cyl(0.31, 0.31, 0.07, 24), mat_gold, Vector3(0.0, 0.0, 0.0))
			var mat_ion := make_material(Color(0.35, 0.88, 1.0), 0.15, 0.18, Color(0.22, 0.84, 1.0), 1.85, "ion_grid")
			_add_mesh(root, _cyl(0.21, 0.21, 0.10, 20), mat_ion, Vector3(0.0, -0.25, 0.0))

		"rcs_fino":
			_add_mesh(root, _box(Vector3(0.46, 0.30, 0.46)), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.48, 0.08, 0.48)), mat_titanium, Vector3(0.0, -0.10, 0.0))
			var mat_rcs_tip := make_material(Color(0.35, 0.85, 0.96), 0.5, 0.25, Color(0.25, 0.82, 1.0), 0.75, "rcs_nozzle")
			for dir_x in [-0.28, 0.28]:
				_add_mesh(root, _cyl(0.055, 0.09, 0.18, 12), mat_rcs_tip, Vector3(dir_x, 0.0, 0.0), Vector3(0.0, 0.0, 90.0 if dir_x < 0.0 else -90.0))
			for dir_y in [-0.21, 0.21]:
				_add_mesh(root, _cyl(0.05, 0.08, 0.14, 12), mat_titanium, Vector3(0.0, dir_y, 0.0), Vector3(0.0, 0.0, 180.0 if dir_y > 0.0 else 0.0))

		"tanque_std":
			var mat_tank := VisualFX.make_titanium_material(Color(0.74, 0.58, 0.36))
			var mat_dome := VisualFX.make_titanium_material(Color(0.58, 0.62, 0.68))
			_add_mesh(root, _cyl(0.32, 0.32, 0.54, 24), mat_tank, Vector3.ZERO)
			var dome_top := SphereMesh.new()
			dome_top.radius = 0.32
			dome_top.height = 0.28
			_add_mesh(root, dome_top, mat_dome, Vector3(0.0, 0.26, 0.0))
			_add_mesh(root, dome_top, mat_dome, Vector3(0.0, -0.26, 0.0))
			for ring_y in [-0.18, 0.0, 0.18]:
				_add_mesh(root, _cyl(0.345, 0.345, 0.045, 24), mat_dark_alloy, Vector3(0.0, ring_y, 0.0))
			_add_mesh(root, _cyl(0.032, 0.032, 0.62, 10), mat_gold, Vector3(0.33, 0.0, 0.0))
			_add_mesh(root, _cyl(0.032, 0.032, 0.62, 10), mat_dark_alloy, Vector3(-0.33, 0.0, 0.0))

		"panel_solar":
			_add_mesh(root, _box(Vector3(0.94, 0.06, 0.58)), mat_solar, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.98, 0.05, 0.05)), mat_titanium, Vector3(0.0, 0.0, 0.29))
			_add_mesh(root, _box(Vector3(0.98, 0.05, 0.05)), mat_titanium, Vector3(0.0, 0.0, -0.29))
			_add_mesh(root, _box(Vector3(0.05, 0.07, 0.60)), mat_dark_alloy, Vector3(0.0, 0.0, 0.0))
			_add_mesh(root, _cyl(0.09, 0.09, 0.24, 12), mat_gold, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 90.0))

		"bateria_li":
			var mat_bat_case := VisualFX.make_titanium_material(Color(0.24, 0.28, 0.34))
			_add_mesh(root, _box(Vector3(0.56, 0.48, 0.54)), mat_bat_case, Vector3(0.0, -0.02, 0.0))
			_add_mesh(root, _box(Vector3(0.60, 0.08, 0.58)), mat_dark_alloy, Vector3(0.0, 0.20, 0.0))
			_add_mesh(root, _box(Vector3(0.60, 0.08, 0.58)), mat_dark_alloy, Vector3(0.0, -0.22, 0.0))
			for cell_x in [-0.16, 0.0, 0.16]:
				_add_mesh(root, _cyl(0.065, 0.065, 0.14, 12), mat_gold, Vector3(cell_x, 0.27, 0.0))
			_add_mesh(root, _box(Vector3(0.58, 0.07, 0.10)), mat_gold, Vector3(0.0, -0.04, 0.0))
			var mat_ind := make_material(Color(0.18, 0.92, 0.62), 0.2, 0.2, Color(0.14, 0.92, 0.60), 1.05)
			_add_mesh(root, _box(Vector3(0.32, 0.05, 0.04)), mat_ind, Vector3(0.0, 0.06, 0.28))

		"escudo_carbono":
			_add_mesh(root, _cyl(0.56, 0.26, 0.20, 24), mat_carbon, Vector3(0.0, 0.04, 0.0))
			_add_mesh(root, _cyl(0.59, 0.56, 0.06, 24), mat_dark_alloy, Vector3(0.0, 0.13, 0.0))
			_add_mesh(root, _cyl(0.44, 0.34, 0.12, 24), mat_gold, Vector3(0.0, -0.10, 0.0))
			for tile_rot in [0.0, 45.0, 90.0, 135.0]:
				_add_mesh(root, _box(Vector3(0.98, 0.03, 0.03)), mat_titanium, Vector3(0.0, 0.145, 0.0), Vector3(0.0, tile_rot, 0.0))

		"espectrometro":
			var mat_sci := VisualFX.make_titanium_material(Color(0.28, 0.32, 0.42))
			_add_mesh(root, _box(Vector3(0.46, 0.40, 0.42)), mat_sci, Vector3(-0.04, 0.0, 0.0))
			_add_mesh(root, _box(Vector3(0.18, 0.34, 0.45)), mat_gold, Vector3(-0.16, 0.0, 0.0))
			_add_mesh(root, _cyl(0.14, 0.19, 0.28, 18), mat_carbon, Vector3(0.22, 0.04, 0.0), Vector3(0.0, 0.0, -90.0))
			_add_mesh(root, _cyl(0.17, 0.15, 0.09, 18), mat_gold, Vector3(0.35, 0.04, 0.0), Vector3(0.0, 0.0, -90.0))
			var mat_lens := make_material(Color(0.24, 0.82, 0.98), 0.35, 0.06, Color(0.18, 0.78, 0.96), 1.35, "lens_optic")
			_add_mesh(root, _cyl(0.11, 0.11, 0.03, 18), mat_lens, Vector3(0.39, 0.04, 0.0), Vector3(0.0, 0.0, -90.0))
			_add_mesh(root, _box(Vector3(0.32, 0.03, 0.46)), mat_dark_alloy, Vector3(-0.04, -0.21, 0.0))

		"satelite_rep":
			_add_mesh(root, _cyl(0.24, 0.24, 0.32, 16), mat_gold, Vector3(0.0, -0.06, 0.0))
			var dish := SphereMesh.new()
			dish.radius = 0.32
			dish.height = 0.28
			_add_mesh(root, dish, mat_ceramic, Vector3(0.0, 0.12, 0.0))
			_add_mesh(root, _cyl(0.025, 0.025, 0.28, 10), mat_titanium, Vector3(0.0, 0.26, 0.0))
			var tip_m := SphereMesh.new()
			tip_m.radius = 0.06
			tip_m.height = 0.12
			_add_mesh(root, tip_m, make_material(Color(0.32, 0.92, 1.0), 0.2, 0.2, Color(0.22, 0.88, 1.0), 1.3), Vector3(0.0, 0.39, 0.0))

		"modulo_iss_energia":
			_add_mesh(root, _box(Vector3(0.40, 0.74, 0.40)), mat_gold, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.98, 0.08, 0.52)), mat_solar, Vector3(0.0, 0.16, 0.0))
			_add_mesh(root, _box(Vector3(0.98, 0.08, 0.52)), mat_solar, Vector3(0.0, -0.16, 0.0))
			_add_mesh(root, _cyl(0.22, 0.22, 0.84, 16), mat_titanium, Vector3.ZERO)

		"modulo_iss_habitacion":
			_add_mesh(root, _cyl(0.36, 0.36, 0.82, 22), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _cyl(0.40, 0.40, 0.12, 22), make_material(Color(0.26, 0.64, 0.92), 0.5, 0.28), Vector3(0.0, 0.34, 0.0))
			_add_mesh(root, _cyl(0.40, 0.40, 0.12, 22), make_material(Color(0.26, 0.64, 0.92), 0.5, 0.28), Vector3(0.0, -0.34, 0.0))
			_add_mesh(root, _cyl(0.14, 0.14, 0.08, 16), mat_gold, Vector3(0.0, 0.0, 0.35), Vector3(90.0, 0.0, 0.0))

		"modulo_iss_laboratorio":
			_add_mesh(root, _cyl(0.32, 0.38, 0.84, 22), make_material(Color(0.76, 0.85, 0.96), 0.64, 0.26), Vector3.ZERO)
			_add_mesh(root, _cyl(0.40, 0.40, 0.10, 22), mat_gold, Vector3(0.0, 0.08, 0.0))
			var orb := SphereMesh.new()
			orb.radius = 0.11
			orb.height = 0.22
			_add_mesh(root, orb, make_material(Color(0.26, 0.96, 0.66), 0.2, 0.18, Color(0.2, 0.96, 0.62), 1.25), Vector3(0.0, 0.42, 0.0))

		"patas_aterrizaje":
			_add_mesh(root, _cyl(0.09, 0.12, 0.72, 14), mat_titanium, Vector3(0.0, 0.02, 0.0))
			_add_mesh(root, _cyl(0.14, 0.14, 0.26, 16), mat_gold, Vector3(0.0, 0.20, 0.0))
			_add_mesh(root, _cyl(0.05, 0.05, 0.38, 10), mat_dark_alloy, Vector3(-0.14, -0.10, 0.0), Vector3(0.0, 0.0, -24.0))
			_add_mesh(root, _cyl(0.05, 0.05, 0.38, 10), mat_dark_alloy, Vector3(0.14, -0.10, 0.0), Vector3(0.0, 0.0, 24.0))
			_add_mesh(root, _cyl(0.24, 0.36, 0.10, 18), mat_dark_alloy, Vector3(0.0, -0.35, 0.0))

		"radiador_termico":
			_add_mesh(root, _cyl(0.08, 0.08, 0.64, 12), mat_gold, Vector3(0.0, 0.0, 0.0))
			_add_mesh(root, _box(Vector3(0.10, 0.56, 0.48)), mat_dark_alloy, Vector3(-0.36, 0.0, 0.0))
			_add_mesh(root, _box(Vector3(0.10, 0.56, 0.48)), mat_dark_alloy, Vector3(0.36, 0.0, 0.0))
			var mat_fin := VisualFX.make_titanium_material(Color(0.76, 0.80, 0.86))
			var mat_heatpipe := make_material(Color(0.92, 0.48, 0.18), 0.35, 0.28, Color(0.85, 0.32, 0.08), 0.22, "radiator_pipe")
			for fin_y in [-0.22, -0.11, 0.0, 0.11, 0.22]:
				_add_mesh(root, _box(Vector3(0.84, 0.024, 0.44)), mat_fin, Vector3(0.0, fin_y, 0.0))
				_add_mesh(root, _cyl(0.02, 0.02, 0.78, 8), mat_heatpipe, Vector3(0.0, fin_y + 0.015, 0.16), Vector3(0.0, 0.0, 90.0))

		"paracaidas_supersonico":
			var mat_chute := VisualFX.make_titanium_material(Color(0.88, 0.42, 0.18))
			_add_mesh(root, _cyl(0.24, 0.36, 0.46, 20), mat_chute, Vector3.ZERO)
			_add_mesh(root, _cyl(0.38, 0.38, 0.07, 20), mat_dark_alloy, Vector3(0.0, -0.22, 0.0))
			_add_mesh(root, _cyl(0.32, 0.32, 0.08, 20), mat_ceramic, Vector3(0.0, 0.04, 0.0))
			_add_mesh(root, _cyl(0.08, 0.24, 0.16, 20), mat_gold, Vector3(0.0, 0.30, 0.0))

		"computadora_vuelo":
			_add_mesh(root, _box(Vector3(0.50, 0.42, 0.46)), mat_dark_alloy, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.54, 0.12, 0.48)), mat_gold, Vector3(0.0, -0.06, 0.0))
			var led_sphere := SphereMesh.new()
			led_sphere.radius = 0.075
			led_sphere.height = 0.15
			_add_mesh(root, led_sphere, make_material(Color(0.25, 0.96, 0.88), 0.15, 0.18, Color(0.22, 0.96, 0.88), 1.55), Vector3(0.0, 0.14, 0.24))

		# === NUEVOS NÚCLEOS Y CABINAS ===
		"nucleo_sonda":
			_add_mesh(root, _cyl(0.28, 0.28, 0.42, 8), mat_gold, Vector3.ZERO)
			_add_mesh(root, _cyl(0.30, 0.30, 0.08, 12), mat_dark_alloy, Vector3(0.0, 0.22, 0.0))
			_add_mesh(root, _cyl(0.20, 0.08, 0.16, 16), mat_titanium, Vector3(0.0, 0.32, 0.0))
			_add_mesh(root, _box(Vector3(0.08, 0.08, 0.28)), make_material(Color(0.18, 0.84, 1.0), 0.2, 0.15, Color(0.15, 0.78, 1.0), 1.2), Vector3(0.0, 0.0, 0.22))

		"capsula_tripulada":
			_add_mesh(root, _cyl(0.28, 0.46, 0.78, 24), mat_ceramic, Vector3(0.0, 0.04, 0.0))
			_add_mesh(root, _cyl(0.47, 0.48, 0.14, 24), mat_carbon, Vector3(0.0, -0.34, 0.0))
			_add_mesh(root, _cyl(0.30, 0.30, 0.09, 20), mat_dark_alloy, Vector3(0.0, 0.41, 0.0))
			var mat_hatch := make_material(Color(0.92, 0.45, 0.15), 0.35, 0.35)
			_add_mesh(root, _box(Vector3(0.24, 0.28, 0.06)), mat_hatch, Vector3(0.0, -0.06, 0.40))
			var mat_win := make_material(Color(0.26, 0.80, 1.0), 0.3, 0.08, Color(0.20, 0.72, 0.98), 0.95, "glass_visor")
			_add_mesh(root, _cyl(0.10, 0.10, 0.05, 16), mat_win, Vector3(0.0, 0.20, 0.31), Vector3(72.0, 0.0, 0.0))

		"nucleo_estacion":
			_add_mesh(root, _box(Vector3(0.56, 0.56, 0.56)), mat_titanium, Vector3.ZERO)
			for p_rot in [Vector3(0, 0, 0), Vector3(0, 0, 90), Vector3(0, 0, -90), Vector3(0, 0, 180)]:
				var dir_vec := Vector3.UP.rotated(Vector3.FORWARD, deg_to_rad(p_rot.z))
				_add_mesh(root, _cyl(0.26, 0.26, 0.14, 20), mat_gold, dir_vec * 0.33, p_rot)
				_add_mesh(root, _cyl(0.21, 0.21, 0.05, 18), mat_dark_alloy, dir_vec * 0.41, p_rot)
			_add_mesh(root, _cyl(0.14, 0.14, 0.62, 16), make_material(Color(0.20, 0.88, 0.96), 0.3, 0.2, Color(0.16, 0.82, 0.92), 1.1), Vector3(0.0, 0.0, 0.0), Vector3(90.0, 0.0, 0.0))

		"esclusa_eva":
			_add_mesh(root, _cyl(0.32, 0.32, 0.68, 20), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _cyl(0.35, 0.35, 0.10, 20), mat_dark_alloy, Vector3(0.0, 0.28, 0.0))
			_add_mesh(root, _cyl(0.35, 0.35, 0.10, 20), mat_dark_alloy, Vector3(0.0, -0.28, 0.0))
			_add_mesh(root, _cyl(0.20, 0.20, 0.08, 16), make_material(Color(0.95, 0.72, 0.18), 0.55, 0.25), Vector3(0.0, 0.0, 0.32), Vector3(90.0, 0.0, 0.0))

		# === ESTRUCTURA, ETAPAS Y AERODINÁMICA ===
		"desacoplador_axial":
			_add_mesh(root, _cyl(0.38, 0.38, 0.22, 24), mat_dark_alloy, Vector3.ZERO)
			_add_mesh(root, _cyl(0.41, 0.41, 0.06, 24), make_material(Color(0.95, 0.78, 0.16), 0.4, 0.32), Vector3(0.0, 0.0, 0.0))
			for bx in [-0.36, 0.36]:
				_add_mesh(root, _box(Vector3(0.07, 0.24, 0.12)), mat_titanium, Vector3(bx, 0.0, 0.0))

		"desacoplador_radial":
			_add_mesh(root, _box(Vector3(0.62, 0.22, 0.34)), mat_dark_alloy, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.68, 0.07, 0.38)), make_material(Color(0.96, 0.78, 0.16), 0.4, 0.3), Vector3(0.0, 0.0, 0.0))
			_add_mesh(root, _cyl(0.06, 0.06, 0.70, 12), mat_titanium, Vector3.ZERO, Vector3(0.0, 0.0, 90.0))

		"viga_truss":
			for cx in [-0.26, 0.26]:
				_add_mesh(root, _cyl(0.045, 0.045, 0.80, 10), mat_titanium, Vector3(cx, 0.0, 0.18))
				_add_mesh(root, _cyl(0.045, 0.045, 0.80, 10), mat_titanium, Vector3(cx, 0.0, -0.18))
			for diag_y in [-0.22, 0.22]:
				_add_mesh(root, _box(Vector3(0.64, 0.05, 0.42)), mat_dark_alloy, Vector3(0.0, diag_y, 0.0))
			_add_mesh(root, _cyl(0.04, 0.04, 0.78, 10), mat_gold, Vector3.ZERO, Vector3(0.0, 0.0, 38.0))
			_add_mesh(root, _cyl(0.04, 0.04, 0.78, 10), mat_gold, Vector3.ZERO, Vector3(0.0, 0.0, -38.0))

		"puntal_refuerzo":
			_add_mesh(root, _cyl(0.055, 0.055, 0.82, 12), mat_titanium, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 45.0))
			_add_mesh(root, _cyl(0.055, 0.055, 0.82, 12), mat_titanium, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -45.0))
			_add_mesh(root, _box(Vector3(0.24, 0.24, 0.24)), mat_gold, Vector3.ZERO)

		"cono_aerodinamico":
			_add_mesh(root, _cyl(0.03, 0.40, 0.78, 24), mat_ceramic, Vector3(0.0, 0.04, 0.0))
			_add_mesh(root, _cyl(0.41, 0.41, 0.10, 24), mat_dark_alloy, Vector3(0.0, -0.35, 0.0))
			_add_mesh(root, _cyl(0.06, 0.10, 0.16, 16), mat_gold, Vector3(0.0, 0.40, 0.0))

		"cofia_aerodinamica":
			_add_mesh(root, _cyl(0.14, 0.46, 0.82, 24), mat_ceramic, Vector3(0.0, 0.05, 0.0))
			_add_mesh(root, _box(Vector3(0.03, 0.80, 0.94)), mat_dark_alloy, Vector3(0.0, 0.05, 0.0))
			_add_mesh(root, _cyl(0.47, 0.47, 0.10, 24), make_material(Color(0.95, 0.65, 0.16), 0.45, 0.3), Vector3(0.0, -0.35, 0.0))

		"puerto_acople":
			_add_mesh(root, _cyl(0.36, 0.36, 0.22, 24), mat_titanium, Vector3.ZERO)
			_add_mesh(root, _cyl(0.28, 0.28, 0.14, 24), mat_dark_alloy, Vector3(0.0, 0.16, 0.0))
			_add_mesh(root, _cyl(0.38, 0.38, 0.06, 24), mat_gold, Vector3(0.0, -0.10, 0.0))
			var mat_ring := make_material(Color(0.22, 0.94, 0.62), 0.2, 0.2, Color(0.18, 0.88, 0.56), 0.9)
			_add_mesh(root, _cyl(0.22, 0.22, 0.04, 18), mat_ring, Vector3(0.0, 0.23, 0.0))

		"puerto_transferencia":
			_add_mesh(root, _cyl(0.38, 0.38, 0.26, 24), mat_gold, Vector3.ZERO)
			_add_mesh(root, _cyl(0.30, 0.30, 0.16, 24), mat_titanium, Vector3(0.0, 0.18, 0.0))
			for px in [-0.30, 0.30]:
				_add_mesh(root, _cyl(0.05, 0.05, 0.32, 12), make_material(Color(0.22, 0.78, 0.98), 0.4, 0.25), Vector3(px, 0.02, 0.0))

		# === NUEVA PROPULSIÓN ===
		"motor_ascenso":
			_add_mesh(root, _cyl(0.38, 0.40, 0.26, 24), mat_dark_alloy, Vector3(0.0, 0.28, 0.0))
			_add_mesh(root, _cyl(0.22, 0.46, 0.58, 28), mat_titanium, Vector3(0.0, -0.10, 0.0))
			_add_mesh(root, _cyl(0.32, 0.32, 0.09, 24), mat_gold, Vector3(0.0, 0.14, 0.0))
			_add_mesh(root, _cyl(0.36, 0.20, 0.15, 24), make_material(Color(1.0, 0.62, 0.20), 0.2, 0.3, Color(1.0, 0.52, 0.12), 1.5, "engine_glow"), Vector3(0.0, -0.36, 0.0))

		"motor_criogenico":
			_add_mesh(root, _cyl(0.28, 0.30, 0.22, 22), mat_ceramic, Vector3(0.0, 0.28, 0.0))
			_add_mesh(root, _cyl(0.14, 0.42, 0.62, 26), mat_titanium, Vector3(0.0, -0.10, 0.0))
			_add_mesh(root, _cyl(0.24, 0.24, 0.08, 20), make_material(Color(0.28, 0.74, 0.98), 0.4, 0.25), Vector3(0.0, 0.16, 0.0))
			_add_mesh(root, _cyl(0.32, 0.18, 0.12, 22), make_material(Color(0.45, 0.85, 1.0), 0.2, 0.2, Color(0.32, 0.78, 1.0), 1.45, "engine_glow"), Vector3(0.0, -0.37, 0.0))

		"acelerador_solido":
			var mat_srb := VisualFX.make_ceramic_material(Color(0.92, 0.93, 0.96))
			_add_mesh(root, _cyl(0.26, 0.28, 0.68, 20), mat_srb, Vector3(0.0, 0.08, 0.0))
			_add_mesh(root, _cyl(0.04, 0.26, 0.22, 18), make_material(Color(0.88, 0.24, 0.16), 0.35, 0.35), Vector3(0.0, 0.50, 0.0))
			_add_mesh(root, _cyl(0.16, 0.28, 0.28, 20), mat_dark_alloy, Vector3(0.0, -0.34, 0.0))
			_add_mesh(root, _cyl(0.29, 0.29, 0.06, 20), make_material(Color(0.92, 0.28, 0.18), 0.3, 0.4), Vector3(0.0, -0.08, 0.0))

		"motor_vernier":
			_add_mesh(root, _cyl(0.24, 0.24, 0.22, 20), mat_gold, Vector3(0.0, 0.24, 0.0))
			_add_mesh(root, _cyl(0.12, 0.24, 0.42, 20), mat_dark_alloy, Vector3(-0.14, -0.08, 0.0), Vector3(0.0, 0.0, -10.0))
			_add_mesh(root, _cyl(0.12, 0.24, 0.42, 20), mat_dark_alloy, Vector3(0.14, -0.08, 0.0), Vector3(0.0, 0.0, 10.0))

		"bloque_rcs":
			_add_mesh(root, _box(Vector3(0.32, 0.24, 0.32)), mat_dark_alloy, Vector3.ZERO)
			for dvec in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
				_add_mesh(root, _cyl(0.04, 0.075, 0.16, 12), mat_gold, Vector3(dvec.x * 0.22, dvec.y * 0.20, 0.0), Vector3(0.0, 0.0, -90.0 * dvec.x if dvec.x != 0 else (180.0 if dvec.y > 0 else 0.0)))

		# === NUEVOS TANQUES Y ENERGÍA ===
		"tanque_micro":
			_add_mesh(root, _cyl(0.22, 0.22, 0.46, 18), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _cyl(0.24, 0.24, 0.05, 18), mat_gold, Vector3(0.0, 0.16, 0.0))
			_add_mesh(root, _cyl(0.24, 0.24, 0.05, 18), mat_gold, Vector3(0.0, -0.16, 0.0))

		"tanque_jumbo":
			var mat_orange := VisualFX.make_titanium_material(Color(0.84, 0.42, 0.16))
			_add_mesh(root, _cyl(0.42, 0.42, 0.78, 24), mat_orange, Vector3.ZERO)
			for ry in [-0.26, 0.0, 0.26]:
				_add_mesh(root, _cyl(0.44, 0.44, 0.05, 24), mat_dark_alloy, Vector3(0.0, ry, 0.0))

		"tanque_cisterna":
			_add_mesh(root, _cyl(0.44, 0.44, 0.76, 24), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _cyl(0.46, 0.46, 0.09, 24), mat_gold, Vector3(0.0, 0.22, 0.0))
			_add_mesh(root, _cyl(0.46, 0.46, 0.09, 24), mat_gold, Vector3(0.0, -0.22, 0.0))
			_add_mesh(root, _box(Vector3(0.10, 0.62, 0.88)), make_material(Color(0.20, 0.74, 0.96), 0.35, 0.3), Vector3.ZERO)

		"tanque_criogenico":
			_add_mesh(root, _cyl(0.36, 0.36, 0.68, 24), mat_ceramic, Vector3.ZERO)
			for ry in [-0.20, 0.0, 0.20]:
				_add_mesh(root, _cyl(0.38, 0.38, 0.04, 24), make_material(Color(0.25, 0.78, 0.98), 0.45, 0.22), Vector3(0.0, ry, 0.0))

		"tanque_rcs":
			var sphere_rcs := SphereMesh.new()
			sphere_rcs.radius = 0.24
			sphere_rcs.height = 0.48
			_add_mesh(root, sphere_rcs, mat_titanium, Vector3(-0.14, 0.0, 0.0))
			_add_mesh(root, sphere_rcs, mat_titanium, Vector3(0.14, 0.0, 0.0))
			_add_mesh(root, _box(Vector3(0.54, 0.14, 0.30)), mat_dark_alloy, Vector3.ZERO)

		"panel_solar_fijo":
			_add_mesh(root, _box(Vector3(0.86, 0.05, 0.50)), mat_solar, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.90, 0.06, 0.06)), mat_dark_alloy, Vector3.ZERO)

		"panel_retractil":
			_add_mesh(root, _box(Vector3(0.34, 0.46, 0.36)), mat_dark_alloy, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.96, 0.05, 0.46)), mat_solar, Vector3(0.0, 0.12, 0.0))
			_add_mesh(root, _cyl(0.08, 0.08, 0.38, 12), mat_gold, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))

		"bateria_compacta":
			_add_mesh(root, _box(Vector3(0.38, 0.32, 0.36)), mat_dark_alloy, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.40, 0.07, 0.38)), mat_gold, Vector3.ZERO)

		"banco_baterias":
			_add_mesh(root, _box(Vector3(0.70, 0.56, 0.62)), mat_dark_alloy, Vector3.ZERO)
			for cx in [-0.20, 0.0, 0.20]:
				_add_mesh(root, _cyl(0.08, 0.08, 0.62, 12), make_material(Color(0.20, 0.92, 0.64), 0.3, 0.22, Color(0.16, 0.85, 0.55), 0.8), Vector3(cx, 0.0, 0.0))

		"rtg_nuclear":
			_add_mesh(root, _cyl(0.18, 0.18, 0.68, 16), mat_dark_alloy, Vector3.ZERO)
			for fin_rot in [0.0, 45.0, 90.0, 135.0]:
				_add_mesh(root, _box(Vector3(0.68, 0.56, 0.03)), make_material(Color(0.92, 0.44, 0.18), 0.35, 0.35, Color(0.95, 0.38, 0.10), 0.55), Vector3.ZERO, Vector3(0.0, fin_rot, 0.0))

		# === TÉRMICA, ATERRIZAJE, SUPERFICIE Y CIENCIA ===
		"escudo_ablativo":
			_add_mesh(root, _cyl(0.58, 0.28, 0.22, 26), make_material(Color(0.36, 0.24, 0.16), 0.25, 0.62), Vector3(0.0, 0.04, 0.0))
			_add_mesh(root, _cyl(0.60, 0.58, 0.06, 26), mat_gold, Vector3(0.0, 0.14, 0.0))

		"escudo_ligero":
			_add_mesh(root, _cyl(0.48, 0.22, 0.15, 22), mat_carbon, Vector3(0.0, 0.03, 0.0))
			_add_mesh(root, _cyl(0.50, 0.48, 0.05, 22), mat_ceramic, Vector3(0.0, 0.10, 0.0))

		"radiador_fijo":
			_add_mesh(root, _box(Vector3(0.68, 0.48, 0.06)), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.72, 0.05, 0.10)), mat_gold, Vector3(0.0, 0.0, 0.0))

		"radiador_retractil":
			_add_mesh(root, _box(Vector3(0.24, 0.52, 0.28)), mat_dark_alloy, Vector3.ZERO)
			for rx in [-0.36, 0.36]:
				_add_mesh(root, _box(Vector3(0.44, 0.48, 0.04)), mat_ceramic, Vector3(rx, 0.0, 0.0))
				_add_mesh(root, _box(Vector3(0.42, 0.04, 0.07)), make_material(Color(0.96, 0.46, 0.16), 0.3, 0.3, Color(0.9, 0.36, 0.1), 0.35), Vector3(rx, 0.0, 0.0))

		"patas_ligeras":
			_add_mesh(root, _cyl(0.06, 0.08, 0.68, 12), mat_titanium, Vector3(0.0, 0.0, 0.0))
			_add_mesh(root, _cyl(0.18, 0.24, 0.07, 14), mat_dark_alloy, Vector3(0.0, -0.34, 0.0))

		"patas_pesadas":
			_add_mesh(root, _cyl(0.12, 0.15, 0.76, 16), mat_dark_alloy, Vector3(0.0, 0.0, 0.0))
			_add_mesh(root, _cyl(0.18, 0.18, 0.28, 16), mat_gold, Vector3(0.0, 0.16, 0.0))
			_add_mesh(root, _cyl(0.06, 0.06, 0.48, 10), mat_titanium, Vector3(-0.18, -0.12, 0.0), Vector3(0.0, 0.0, -28.0))
			_add_mesh(root, _cyl(0.06, 0.06, 0.48, 10), mat_titanium, Vector3(0.18, -0.12, 0.0), Vector3(0.0, 0.0, 28.0))
			_add_mesh(root, _cyl(0.32, 0.42, 0.11, 18), mat_dark_alloy, Vector3(0.0, -0.37, 0.0))

		"flotadores_amerizaje":
			var mat_float := make_material(Color(0.96, 0.56, 0.12), 0.12, 0.42)
			_add_mesh(root, _cyl(0.24, 0.24, 0.58, 18), mat_float, Vector3(0.0, -0.08, 0.0), Vector3(0.0, 0.0, 90.0))
			_add_mesh(root, _box(Vector3(0.40, 0.14, 0.36)), mat_dark_alloy, Vector3(0.0, 0.14, 0.0))

		"paracaidas_drogue":
			var mat_drogue := VisualFX.make_titanium_material(Color(0.94, 0.68, 0.18))
			_add_mesh(root, _cyl(0.20, 0.28, 0.38, 18), mat_drogue, Vector3.ZERO)
			_add_mesh(root, _cyl(0.30, 0.30, 0.06, 18), mat_dark_alloy, Vector3(0.0, -0.18, 0.0))

		"paracaidas_principal":
			var mat_main := VisualFX.make_titanium_material(Color(0.94, 0.30, 0.14))
			_add_mesh(root, _cyl(0.28, 0.40, 0.50, 22), mat_main, Vector3.ZERO)
			_add_mesh(root, _cyl(0.42, 0.42, 0.08, 22), mat_ceramic, Vector3(0.0, -0.22, 0.0))
			_add_mesh(root, _cyl(0.12, 0.28, 0.18, 20), mat_gold, Vector3(0.0, 0.32, 0.0))

		"bahia_rover":
			_add_mesh(root, _box(Vector3(0.68, 0.54, 0.62)), mat_ceramic, Vector3.ZERO)
			_add_mesh(root, _box(Vector3(0.54, 0.28, 0.08)), mat_gold, Vector3(0.0, -0.12, 0.31))
			for wx in [-0.22, 0.22]:
				_add_mesh(root, _cyl(0.11, 0.11, 0.08, 14), mat_dark_alloy, Vector3(wx, -0.24, 0.28), Vector3(0.0, 0.0, 90.0))

		"magnetometro_solar":
			_add_mesh(root, _box(Vector3(0.32, 0.30, 0.32)), mat_gold, Vector3(-0.14, 0.0, 0.0))
			_add_mesh(root, _cyl(0.03, 0.03, 0.72, 10), mat_titanium, Vector3(0.22, 0.0, 0.0), Vector3(0.0, 0.0, 90.0))
			var mag_tip := SphereMesh.new()
			mag_tip.radius = 0.09
			mag_tip.height = 0.18
			_add_mesh(root, mag_tip, make_material(Color(0.34, 0.88, 1.0), 0.3, 0.15, Color(0.26, 0.84, 1.0), 1.3), Vector3(0.58, 0.0, 0.0))

		"taladro_muestras":
			_add_mesh(root, _box(Vector3(0.36, 0.44, 0.36)), mat_titanium, Vector3(0.0, 0.12, 0.0))
			_add_mesh(root, _cyl(0.08, 0.02, 0.56, 14), mat_gold, Vector3(0.0, -0.26, 0.0))

		"antena_dsn":
			_add_mesh(root, _cyl(0.14, 0.18, 0.26, 16), mat_dark_alloy, Vector3(0.0, -0.14, 0.0))
			var dsn := SphereMesh.new()
			dsn.radius = 0.38
			dsn.height = 0.22
			_add_mesh(root, dsn, mat_ceramic, Vector3(0.0, 0.12, 0.0))
			_add_mesh(root, _cyl(0.025, 0.025, 0.32, 10), mat_gold, Vector3(0.0, 0.28, 0.0))

		_:
			_add_mesh(root, _box(Vector3(0.6, 0.6, 0.6)), mat_ceramic, Vector3.ZERO)

	return root


static func create_part_visual_oriented(id_pieza: String, rot_deg: int = 0) -> Node3D:
	var n := create_part_visual(id_pieza)
	n.rotation_degrees.z = -float(rot_deg)
	return n


static func create_connectors(piezas: Array[Dictionary], spacing: float = 0.9) -> Node3D:
	var root := Node3D.new()
	root.name = "ConectoresEstructura"

	var ocupadas: Dictionary = {}
	for item in piezas:
		if item is Dictionary:
			ocupadas[item.get("grid_pos", Vector2i.ZERO)] = true

	var strut_mat := VisualFX.make_titanium_material(Color(0.38, 0.45, 0.56))
	var collar_mat := VisualFX.make_gold_mli_material()
	for pos in ocupadas.keys():
		for dir in [Vector2i(1, 0), Vector2i(0, 1)]:
			var neighbor: Vector2i = pos + dir
			if not ocupadas.has(neighbor):
				continue
			var mid := (Vector2(pos) + Vector2(neighbor)) * 0.5 * spacing
			var strut := _add_mesh(root, _cyl(0.09, 0.09, spacing * 0.78, 12), strut_mat, Vector3(mid.x, mid.y, 0.0))
			var ring := _add_mesh(root, _cyl(0.14, 0.14, spacing * 0.18, 12), collar_mat, Vector3(mid.x, mid.y, 0.0))
			if dir.x != 0:
				strut.rotation_degrees.z = 90.0
				ring.rotation_degrees.z = 90.0

	return root
