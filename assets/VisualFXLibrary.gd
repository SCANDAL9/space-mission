class_name VisualFXLibrary
extends RefCounted

## Shared procedural textures, PBR aerospace materials, environment profiles,
## spherical starfields, and shader builders for Odisea Orbital.

const SHADER_ATMOSPHERE := preload("res://assets/shaders/planet_atmosphere.gdshader")
const SHADER_SOLAR_PLASMA := preload("res://assets/shaders/solar_plasma.gdshader")
const SHADER_SOLAR_CORONA := preload("res://assets/shaders/solar_corona.gdshader")
const SHADER_PLUME := preload("res://assets/shaders/plume_exhaust.gdshader")
const SHADER_TERRAIN := preload("res://assets/shaders/terrain_surface.gdshader")
const SHADER_BACKDROP := preload("res://assets/shaders/space_backdrop.gdshader")
const SHADER_SCREEN_FX := preload("res://assets/shaders/screen_fx.gdshader")

static var _tex_cache: Dictionary = {}


static func get_noise_pair(key: String, frequency: float = 0.05, bump_strength: float = 0.75, seed_val: int = 101, cellular: bool = false, size: int = 128) -> Dictionary:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = minf(frequency, 0.09)
	noise.fractal_octaves = 3
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var img_height: Image = noise.get_seamless_image(size, size, false, false, 0.25)

	# Build subtle mipmapped albedo detail [0.88..1.0] & roughness [0.80..1.0] so meshes never stipple black
	var img_alb := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var img_rough := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for py in range(size):
		for px in range(size):
			var v: float = img_height.get_pixel(px, py).r
			var a: float = lerpf(0.88, 1.00, v)
			var rg: float = lerpf(0.78, 1.00, v)
			img_alb.set_pixel(px, py, Color(a, a, a, 1.0))
			img_rough.set_pixel(px, py, Color(rg, rg, rg, 1.0))
	img_alb.generate_mipmaps()
	img_rough.generate_mipmaps()
	img_height.generate_mipmaps()

	var height_tex := ImageTexture.create_from_image(img_height)
	var alb_tex := ImageTexture.create_from_image(img_alb)
	var rough_tex := ImageTexture.create_from_image(img_rough)

	var img_normal: Image = img_height.duplicate()
	img_normal.bump_map_to_normal_map(minf(bump_strength, 0.85))
	img_normal.generate_mipmaps()
	var normal_tex := ImageTexture.create_from_image(img_normal)

	var entry := {
		"albedo": alb_tex,
		"rough": rough_tex,
		"height": height_tex,
		"normal": normal_tex
	}
	_tex_cache[key] = entry
	return entry


static func get_solar_grid_pair() -> Dictionary:
	var key := "solar_pv_grid"
	if _tex_cache.has(key):
		return _tex_cache[key]
	var size := 128
	var img_alb := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var img_nrm := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var gx: int = x % 32
			var gy: int = y % 16
			var seam: bool = (gx == 0 or gx == 1 or gy == 0 or gy == 31)
			var trace: bool = (x % 8 == 0 and not seam)
			if seam:
				img_alb.set_pixel(x, y, Color(0.76, 0.84, 0.94, 1.0))
				img_nrm.set_pixel(x, y, Color(0.65, 0.65, 1.0, 1.0))
			elif trace:
				img_alb.set_pixel(x, y, Color(0.18, 0.34, 0.62, 1.0))
				img_nrm.set_pixel(x, y, Color(0.52, 0.50, 1.0, 1.0))
			else:
				var shimmer: float = 0.04 * sin(float(x) * 0.22 + float(y) * 0.17)
				img_alb.set_pixel(x, y, Color(0.08 + shimmer, 0.22 + shimmer, 0.54 + shimmer, 1.0))
				img_nrm.set_pixel(x, y, Color(0.5, 0.5, 1.0, 1.0))
	img_alb.generate_mipmaps()
	img_nrm.generate_mipmaps()
	var entry := {
		"albedo": ImageTexture.create_from_image(img_alb),
		"normal": ImageTexture.create_from_image(img_nrm)
	}
	_tex_cache[key] = entry
	return entry


static func make_textured_pbr(albedo: Color, metallic: float, roughness: float, emission: Color = Color.BLACK, emission_energy: float = 0.0, noise_key: String = "brushed_metal", freq: float = 0.06, bump: float = 0.65, normal_scale: float = 0.16, uv_scale: Vector3 = Vector3(1.5, 1.5, 1.5), cellular: bool = false) -> StandardMaterial3D:
	var texs := get_noise_pair(noise_key, freq, bump, 17 + noise_key.length() * 13, cellular)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.albedo_texture = texs["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = texs["normal"]
	mat.normal_scale = clampf(normal_scale, 0.06, 0.22)
	mat.roughness_texture = texs["rough"]
	mat.metallic = clampf(metallic, 0.0, 0.48)
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


static func make_solar_panel_material() -> StandardMaterial3D:
	var grid := get_solar_grid_pair()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.98, 1.0, 1.0)
	mat.albedo_texture = grid["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = grid["normal"]
	mat.normal_scale = 0.22
	mat.metallic = 0.34
	mat.roughness = 0.26
	mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.08, 0.28, 0.68)
	mat.emission_energy_multiplier = 0.42
	return mat


static func make_gold_mli_material() -> StandardMaterial3D:
	return make_textured_pbr(
		Color(0.98, 0.78, 0.32),
		0.42,
		0.32,
		Color(0.32, 0.20, 0.04),
		0.22,
		"mli_crinkle",
		0.07,
		0.75,
		0.20,
		Vector3(2.0, 2.0, 2.0),
		true
	)


static func make_ceramic_material(tint: Color = Color(0.90, 0.93, 0.98)) -> StandardMaterial3D:
	return make_textured_pbr(
		tint,
		0.08,
		0.48,
		Color(0.08, 0.10, 0.14),
		0.08,
		"ceramic_grain",
		0.05,
		0.45,
		0.12,
		Vector3(1.5, 1.5, 1.5),
		false
	)


static func make_titanium_material(tint: Color = Color(0.66, 0.73, 0.82)) -> StandardMaterial3D:
	return make_textured_pbr(
		tint,
		0.38,
		0.38,
		Color(0.10, 0.13, 0.18),
		0.12,
		"titanium_brush",
		0.05,
		0.55,
		0.14,
		Vector3(1.5, 2.5, 1.5),
		false
	)


static func make_carbon_shield_material() -> StandardMaterial3D:
	return make_textured_pbr(
		Color(0.32, 0.34, 0.38),
		0.18,
		0.68,
		Color(0.45, 0.18, 0.06),
		0.18,
		"carbon_weave",
		0.08,
		0.70,
		0.18,
		Vector3(2.0, 2.0, 2.0),
		true
	)


static func make_terrain_shader_material(low_col: Color, high_col: Color, roughness_base: float = 0.88, detail_scale: float = 0.32, noise_key: String = "regolith") -> ShaderMaterial:
	var pair := get_noise_pair(noise_key, 0.09, 2.6, 409, false, 256)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_TERRAIN
	mat.set_shader_parameter("low_color", low_col)
	mat.set_shader_parameter("high_color", high_col)
	mat.set_shader_parameter("roughness_base", roughness_base)
	mat.set_shader_parameter("detail_scale", detail_scale)
	mat.set_shader_parameter("noise_tex", pair["height"])
	return mat


static func make_atmosphere_shell(color: Color, rim_power: float = 3.2, intensity: float = 1.15) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_ATMOSPHERE
	mat.set_shader_parameter("atmosphere_color", color)
	mat.set_shader_parameter("rim_power", rim_power)
	mat.set_shader_parameter("intensity", intensity)
	return mat


static func make_solar_plasma_material(emission_boost: float = 2.15) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_SOLAR_PLASMA
	mat.set_shader_parameter("emission_boost", emission_boost)
	return mat


static func make_solar_corona_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_SOLAR_CORONA
	return mat


static func make_plume_material(core: Color, mid: Color, tail: Color, intensity: float = 1.45) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_PLUME
	mat.set_shader_parameter("core_color", core)
	mat.set_shader_parameter("mid_color", mid)
	mat.set_shader_parameter("tail_color", tail)
	mat.set_shader_parameter("intensity", intensity)
	return mat


static func apply_world_environment(world_env: WorldEnvironment, profile: String) -> void:
	if world_env == null:
		return
	var env := world_env.environment
	if env == null:
		env = Environment.new()
		world_env.environment = env

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 0.72
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05

	match profile:
		"hangar":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.03, 0.05, 0.09)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.56, 0.66, 0.82)
			env.ambient_light_energy = 0.88
			env.glow_intensity = 0.36
		"luna":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.014, 0.020, 0.038)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.48, 0.56, 0.72)
			env.ambient_light_energy = 0.72
			env.glow_intensity = 0.34
		"lado_oscuro":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.012, 0.016, 0.032)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.32, 0.42, 0.64)
			env.ambient_light_energy = 0.48
			env.glow_intensity = 0.40
		"sol":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.04, 0.02, 0.016)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.72, 0.56, 0.44)
			env.ambient_light_energy = 0.78
			env.glow_intensity = 0.62
			env.glow_bloom = 0.14
			env.glow_hdr_threshold = 0.92
		"marte":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.22, 0.12, 0.085)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.78, 0.56, 0.44)
			env.ambient_light_energy = 0.84
			env.fog_enabled = true
			env.fog_light_color = Color(0.72, 0.42, 0.28)
			env.fog_light_energy = 0.78
			env.fog_density = 0.012
			env.fog_aerial_perspective = 0.65
			env.glow_intensity = 0.34
		"iss":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.014, 0.024, 0.048)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.52, 0.64, 0.82)
			env.ambient_light_energy = 0.76
			env.glow_intensity = 0.42
		"lanzamiento":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.14, 0.34, 0.62)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.45, 0.58, 0.78)
			env.ambient_light_energy = 0.65
			env.glow_intensity = 0.40
		"retorno_tierra":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.02, 0.04, 0.09)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.42, 0.54, 0.76)
			env.ambient_light_energy = 0.62
			env.glow_intensity = 0.42


static func create_spherical_starfield(parent: Node3D, count: int = 850, radius: float = 155.0, seed_val: int = 42, include_backdrop_dome: bool = true) -> Node3D:
	if parent == null:
		return null
	var existing := parent.get_node_or_null("StarfieldRig")
	if existing != null:
		return existing

	var rig := Node3D.new()
	rig.name = "StarfieldRig"
	parent.add_child(rig)

	if include_backdrop_dome:
		var dome := MeshInstance3D.new()
		dome.name = "SpaceBackdropDome"
		var s_mesh := SphereMesh.new()
		s_mesh.radius = radius * 1.15
		s_mesh.height = radius * 2.30
		s_mesh.radial_segments = 32
		s_mesh.rings = 16
		dome.mesh = s_mesh
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bd_mat := ShaderMaterial.new()
		bd_mat.shader = SHADER_BACKDROP
		dome.material_override = bd_mat
		rig.add_child(dome)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StarfieldPoints"
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.16
	star_mesh.height = 0.32
	star_mesh.radial_segments = 6
	star_mesh.rings = 4

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	star_mesh.surface_set_material(0, mat)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = star_mesh
	mm.instance_count = count

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in range(count):
		var u := rng.randf_range(-1.0, 1.0)
		var theta := rng.randf_range(0.0, TAU)
		var r_xy := sqrt(maxf(0.0, 1.0 - u * u))
		var dir := Vector3(r_xy * cos(theta), u, r_xy * sin(theta))
		var dist := radius * rng.randf_range(0.82, 1.06)
		var pos := dir * dist
		var scale_f := rng.randf_range(0.45, 2.2)
		var xform := Transform3D(Basis.from_scale(Vector3.ONE * scale_f), pos)
		mm.set_instance_transform(i, xform)

		var temp := rng.randf()
		var col := Color(0.95, 0.97, 1.0, 1.0)
		if temp < 0.22:
			col = Color(0.66, 0.82, 1.0, 1.0)
		elif temp > 0.78:
			col = Color(1.0, 0.86, 0.64, 1.0)
		elif temp > 0.92:
			col = Color(1.0, 0.68, 0.45, 1.0)
		var bright := rng.randf_range(0.55, 1.35)
		mm.set_instance_color(i, col * bright)

	mmi.multimesh = mm
	rig.add_child(mmi)
	return rig


static func create_terrain_ground(parent: Node3D, size: Vector3, low_col: Color, high_col: Color, rough: float, noise_key: String) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = "TerrenoSuperficie"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.y, maxf(size.z, 42.0))
	mesh.subdivide_width = 72
	mesh.subdivide_depth = 16
	visual.mesh = mesh
	visual.position.z = 3.0
	visual.material_override = make_terrain_shader_material(low_col, high_col, rough, 0.28, noise_key)
	parent.add_child(visual)
	return visual


static func create_displaced_rocks(parent: Node3D, count: int, x_min: float, x_max: float, avoid_x: float, avoid_radius: float, base_col: Color, seed_val: int, add_collision: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var rock_mat := make_textured_pbr(base_col, 0.06, 0.92, Color.BLACK, 0.0, "rock_%d" % seed_val, 0.26, 2.8, 0.62, Vector3(2.4, 2.4, 2.4), true)
	var noise := FastNoiseLite.new()
	noise.seed = seed_val + 77
	noise.frequency = 0.95
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR

	for i in range(count):
		var rx := rng.randf_range(x_min, x_max)
		if absf(rx - avoid_x) < avoid_radius:
			continue
		var rad := rng.randf_range(0.42, 1.28)
		var sphere := SphereMesh.new()
		sphere.radius = rad
		sphere.height = rad * rng.randf_range(0.95, 1.45)
		sphere.radial_segments = 8
		sphere.rings = 5
		var arrays := sphere.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

		# Displace angularly then split triangles for crisp flat-faceted mineral planes
		for v_i in range(verts.size()):
			var v := verts[v_i]
			var n := 0.88 + 0.42 * (1.0 - absf(noise.get_noise_3d(v.x * 1.4 + float(i) * 4.3, v.y * 1.5, v.z * 1.4)))
			verts[v_i] = Vector3(v.x * n, v.y * clampf(n, 0.62, 1.22), v.z * n)

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(0, indices.size(), 3):
			for tri_i in [indices[k], indices[k + 1], indices[k + 2]]:
				st.set_uv(uvs[tri_i])
				st.add_vertex(verts[tri_i])
		st.generate_normals()

		var roca := MeshInstance3D.new()
		roca.mesh = st.commit()
		var hazard_plane := add_collision and (i % 3 == 0) and absf(rx - avoid_x) >= avoid_radius + 0.9
		var rz := rng.randf_range(-0.28, 0.28) if hazard_plane else rng.randf_range(-2.8, 2.2)
		roca.position = Vector3(rx, 0.92 + rad * 0.16, rz)
		roca.rotation.y = rng.randf_range(0.0, TAU)
		roca.material_override = rock_mat
		parent.add_child(roca)
		if hazard_plane:
			var body := StaticBody3D.new()
			body.name = "RocaObstaculo_%d" % i
			body.add_to_group("roca_obstaculo")
			var col := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = rad * 0.72
			col.shape = sp
			body.add_child(col)
			roca.add_child(body)


static func create_cratered_moonlet_mesh(radius: float, seed_val: int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.72
	sphere.radial_segments = 22
	sphere.rings = 14
	var arrays := sphere.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.68
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 99
	var craters: Array[Dictionary] = []
	for _c in range(9):
		var cdir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.85, 0.85), rng.randf_range(0.15, 1.0)).normalized()
		craters.append({"dir": cdir, "rad": rng.randf_range(0.24, 0.56), "depth": rng.randf_range(0.18, 0.34)})

	for i in range(verts.size()):
		var v := verts[i]
		var ndir := v.normalized()
		var disp := 1.0 + 0.18 * noise.get_noise_3d(v.x, v.y, v.z)
		for c in craters:
			var ang: float = ndir.angle_to(c["dir"])
			var cr: float = c["rad"]
			if ang < cr:
				var u: float = ang / cr
				var bowl: float = (1.0 - u * u) * float(c["depth"])
				var rim: float = exp(-pow((u - 0.85) * 6.0, 2.0)) * 0.08
				disp = disp - bowl + rim
		verts[i] = Vector3(v.x * disp * 1.18, v.y * disp * 0.90, v.z * disp)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, indices.size(), 3):
		for tri_i in [indices[k], indices[k + 1], indices[k + 2]]:
			st.set_uv(uvs[tri_i])
			st.add_vertex(verts[tri_i])
	st.generate_normals()
	return st.commit()


static func create_landing_pad_visual(parent: Node3D, pad_pos: Vector3, radius: float, name_prefix: String = "Plataforma") -> Dictionary:
	var pad := MeshInstance3D.new()
	pad.name = name_prefix
	var pad_box := BoxMesh.new()
	pad_box.size = Vector3(radius * 2.0, 0.16, 2.8)
	pad.mesh = pad_box
	pad.position = pad_pos
	var pad_mat := make_textured_pbr(Color("#1A2029"), 0.42, 0.58, Color("#0E7490"), 0.14, "pad_deck", 0.25, 1.8, 0.3, Vector3(3.0, 1.0, 2.0), false)
	pad.material_override = pad_mat
	parent.add_child(pad)

	# Dark rim border + glowing H deck inlay
	var mark_mat := make_textured_pbr(Color("#38BDF8"), 0.2, 0.4, Color("#0284C7"), 0.55, "pad_mark", 0.2, 1.0, 0.1)
	for bar_cfg in [
		[Vector3(-0.65, pad_pos.y + 0.085, 0.0), Vector3(0.22, 0.02, 1.55)],
		[Vector3(0.65, pad_pos.y + 0.085, 0.0), Vector3(0.22, 0.02, 1.55)],
		[Vector3(0.0, pad_pos.y + 0.085, 0.0), Vector3(1.15, 0.02, 0.24)]
	]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bar_cfg[1]
		m.mesh = bm
		m.position = pad_pos - Vector3(0.0, pad_pos.y, 0.0) + bar_cfg[0]
		m.material_override = mark_mat
		parent.add_child(m)

	var beacon_mats: Array[StandardMaterial3D] = []
	for bx in [pad_pos.x - radius + 0.25, pad_pos.x + radius - 0.25]:
		for bz in [-0.95, 0.95]:
			var beacon := MeshInstance3D.new()
			var orb := SphereMesh.new()
			orb.radius = 0.16
			orb.height = 0.32
			beacon.mesh = orb
			beacon.position = Vector3(bx, pad_pos.y + 0.22, bz)
			var b_mat := make_textured_pbr(Color(0.22, 0.92, 0.72), 0.15, 0.25, Color(0.2, 0.92, 0.72), 1.6)
			beacon.material_override = b_mat
			beacon_mats.append(b_mat)
			parent.add_child(beacon)

	return {"pad": pad, "pad_mat": pad_mat, "beacon_mats": beacon_mats}


static func make_earth_surface_material() -> StandardMaterial3D:
	var e_tex: ImageTexture
	if _tex_cache.has("earth_biome_map"):
		e_tex = _tex_cache["earth_biome_map"]
	else:
		var fn := FastNoiseLite.new()
		fn.seed = 2026
		fn.frequency = 0.032
		fn.fractal_octaves = 4
		var raw_img: Image = fn.get_seamless_image(256, 128, false, false, 0.25)
		var bio := Image.create(256, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			var lat: float = absf((float(y) / 127.0) * 2.0 - 1.0)
			for x in range(256):
				var v: float = raw_img.get_pixel(x, y).r
				var col: Color
				if lat > 0.84 + v * 0.08:
					col = Color(0.92, 0.96, 1.0)
				elif v < 0.50:
					col = Color(0.05, 0.20, 0.56).lerp(Color(0.08, 0.34, 0.74), v / 0.50)
				elif v < 0.55:
					col = Color(0.14, 0.52, 0.72)
				elif v < 0.72:
					col = Color(0.16, 0.44, 0.22).lerp(Color(0.46, 0.54, 0.26), (v - 0.55) / 0.17)
				else:
					col = Color(0.60, 0.52, 0.36)
				bio.set_pixel(x, y, col)
		bio.generate_mipmaps()
		e_tex = ImageTexture.create_from_image(bio)
		_tex_cache["earth_biome_map"] = e_tex

	var earth_mat := StandardMaterial3D.new()
	earth_mat.albedo_color = Color.WHITE
	earth_mat.albedo_texture = e_tex
	earth_mat.roughness = 0.52
	earth_mat.metallic = 0.06
	earth_mat.emission_enabled = true
	earth_mat.emission = Color(0.08, 0.22, 0.48)
	earth_mat.emission_energy_multiplier = 0.38
	return earth_mat


static func make_earth_clouds_material() -> StandardMaterial3D:
	var cloud_tex: Texture2D
	if _tex_cache.has("earth_cloud_alpha"):
		cloud_tex = _tex_cache["earth_cloud_alpha"]
	else:
		var fn_c := FastNoiseLite.new()
		fn_c.seed = 911
		fn_c.frequency = 0.05
		fn_c.fractal_octaves = 4
		var rc: Image = fn_c.get_seamless_image(256, 128, false, false, 0.25)
		var ca := Image.create(256, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(256):
				var v: float = rc.get_pixel(x, y).r
				var a: float = clampf((v - 0.48) * 3.1, 0.0, 0.85)
				ca.set_pixel(x, y, Color(0.96, 0.98, 1.0, a))
		ca.generate_mipmaps()
		cloud_tex = ImageTexture.create_from_image(ca)
		_tex_cache["earth_cloud_alpha"] = cloud_tex
	var cl_mat := StandardMaterial3D.new()
	cl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cl_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	cl_mat.albedo_texture = cloud_tex
	cl_mat.emission_enabled = true
	cl_mat.emission = Color(0.55, 0.68, 0.86)
	cl_mat.emission_energy_multiplier = 0.25
	return cl_mat


static func create_mars_horizon_haze(parent: Node3D) -> MeshInstance3D:
	var haze := MeshInstance3D.new()
	haze.name = "MarteHorizonteNeblina"
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(220.0, 32.0)
	haze.mesh = quad
	haze.position = Vector3(0.0, 9.5, -24.0)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float bell = smoothstep(0.04, 0.65, v) * smoothstep(1.0, 0.78, v);
	vec3 col = mix(vec3(0.32, 0.14, 0.09), vec3(0.76, 0.38, 0.20), v);
	ALBEDO = col;
	ALPHA = bell * 0.68;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	haze.material_override = mat
	parent.add_child(haze)
	return haze


static func create_earth_backdrop(parent: Node3D, pos: Vector3, radius: float, node_name: String = "TierraVisual") -> Dictionary:
	var rig := Node3D.new()
	rig.name = node_name
	rig.position = pos
	parent.add_child(rig)

	var surf := MeshInstance3D.new()
	surf.name = "Planeta"
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := SphereMesh.new()
	sp.radius = radius
	sp.height = radius * 2.0
	sp.radial_segments = 48
	sp.rings = 24
	surf.mesh = sp
	surf.material_override = make_earth_surface_material()
	rig.add_child(surf)

	var clouds := MeshInstance3D.new()
	clouds.name = "Nubes"
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cl := SphereMesh.new()
	cl.radius = radius * 1.022
	cl.height = radius * 2.044
	cl.radial_segments = 40
	cl.rings = 20
	clouds.mesh = cl
	clouds.material_override = make_earth_clouds_material()
	rig.add_child(clouds)

	var atmo := MeshInstance3D.new()
	atmo.name = "Atmosfera"
	atmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var am := SphereMesh.new()
	am.radius = radius * 1.075
	am.height = radius * 2.15
	am.radial_segments = 40
	am.rings = 20
	atmo.mesh = am
	atmo.material_override = make_atmosphere_shell(Color(0.28, 0.72, 1.0), 2.6, 1.45)
	rig.add_child(atmo)

	return {"rig": rig, "clouds": clouds}


static func create_parachute_canopy(anchor: Vector3 = Vector3.ZERO) -> Node3D:
	var root_n := Node3D.new()
	root_n.name = "ParacaidasVisual"
	root_n.position = anchor

	var domo := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 1.68
	cone.bottom_radius = 0.62
	cone.height = 0.72
	domo.mesh = cone
	domo.position = Vector3(0.0, 1.56, 0.0)
	domo.material_override = make_textured_pbr(Color(0.96, 0.44, 0.14), 0.1, 0.72, Color(0.45, 0.16, 0.04), 0.14, "chute_ripstop", 0.3, 1.6, 0.25, Vector3(4.0, 2.0, 4.0))
	root_n.add_child(domo)

	var banda := MeshInstance3D.new()
	var banda_cyl := CylinderMesh.new()
	banda_cyl.top_radius = 1.74
	banda_cyl.bottom_radius = 1.32
	banda_cyl.height = 0.22
	banda.mesh = banda_cyl
	banda.position = Vector3(0.0, 1.82, 0.0)
	banda.material_override = make_ceramic_material(Color(0.96, 0.96, 0.98))
	root_n.add_child(banda)

	var cuerda_mat := StandardMaterial3D.new()
	cuerda_mat.albedo_color = Color(0.88, 0.90, 0.94)
	cuerda_mat.metallic = 0.3
	cuerda_mat.roughness = 0.45
	var top_attach := Vector3(0.0, 0.02, 0.0)
	for riser_end in [
		Vector3(-0.76, 1.24, -0.26),
		Vector3(-0.30, 1.24, 0.34),
		Vector3(0.30, 1.24, -0.34),
		Vector3(0.76, 1.24, 0.26)
	]:
		var delta_v: Vector3 = riser_end - top_attach
		var cuerda := MeshInstance3D.new()
		var line_cyl := CylinderMesh.new()
		line_cyl.top_radius = 0.022
		line_cyl.bottom_radius = 0.022
		line_cyl.height = delta_v.length()
		cuerda.mesh = line_cyl
		cuerda.position = (top_attach + riser_end) * 0.5
		cuerda.basis = Basis(Quaternion(Vector3.UP, delta_v.normalized()))
		cuerda.material_override = cuerda_mat
		root_n.add_child(cuerda)

	return root_n

