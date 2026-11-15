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


static func get_noise_pair(key: String, frequency: float = 0.08, bump_strength: float = 2.4, seed_val: int = 101, cellular: bool = false, size: int = 128) -> Dictionary:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = frequency
	noise.fractal_octaves = 4
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var img_height: Image = noise.get_seamless_image(size, size, false, false, 0.25)
	var height_tex := ImageTexture.create_from_image(img_height)

	var img_normal: Image = img_height.duplicate()
	img_normal.bump_map_to_normal_map(bump_strength)
	var normal_tex := ImageTexture.create_from_image(img_normal)

	var entry := {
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
	var entry := {
		"albedo": ImageTexture.create_from_image(img_alb),
		"normal": ImageTexture.create_from_image(img_nrm)
	}
	_tex_cache[key] = entry
	return entry


static func make_textured_pbr(albedo: Color, metallic: float, roughness: float, emission: Color = Color.BLACK, emission_energy: float = 0.0, noise_key: String = "brushed_metal", freq: float = 0.14, bump: float = 1.6, normal_scale: float = 0.35, uv_scale: Vector3 = Vector3(2.0, 2.0, 2.0), cellular: bool = false) -> StandardMaterial3D:
	var texs := get_noise_pair(noise_key, freq, bump, 17 + noise_key.length() * 13, cellular)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.albedo_texture = texs["height"]
	mat.normal_enabled = true
	mat.normal_texture = texs["normal"]
	mat.normal_scale = normal_scale
	mat.roughness_texture = texs["height"]
	mat.metallic = metallic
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
	mat.normal_scale = 0.55
	mat.metallic = 0.52
	mat.roughness = 0.22
	mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.06, 0.22, 0.58)
	mat.emission_energy_multiplier = 0.35
	return mat


static func make_gold_mli_material() -> StandardMaterial3D:
	return make_textured_pbr(
		Color(0.96, 0.72, 0.24),
		0.92,
		0.28,
		Color(0.24, 0.14, 0.02),
		0.15,
		"mli_crinkle",
		0.24,
		3.6,
		0.75,
		Vector3(3.0, 3.0, 3.0),
		true
	)


static func make_ceramic_material(tint: Color = Color(0.88, 0.91, 0.96)) -> StandardMaterial3D:
	return make_textured_pbr(
		tint,
		0.12,
		0.48,
		Color.BLACK,
		0.0,
		"ceramic_grain",
		0.18,
		1.2,
		0.24,
		Vector3(2.5, 2.5, 2.5),
		false
	)


static func make_titanium_material(tint: Color = Color(0.56, 0.63, 0.72)) -> StandardMaterial3D:
	return make_textured_pbr(
		tint,
		0.84,
		0.32,
		Color.BLACK,
		0.0,
		"titanium_brush",
		0.22,
		1.8,
		0.32,
		Vector3(2.0, 4.0, 2.0),
		false
	)


static func make_carbon_shield_material() -> StandardMaterial3D:
	return make_textured_pbr(
		Color(0.22, 0.23, 0.26),
		0.25,
		0.78,
		Color(0.45, 0.14, 0.04),
		0.08,
		"carbon_weave",
		0.32,
		2.8,
		0.55,
		Vector3(3.5, 3.5, 3.5),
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
			env.ambient_light_color = Color(0.24, 0.30, 0.42)
			env.ambient_light_energy = 0.55
			env.glow_intensity = 0.38
		"luna":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.012, 0.018, 0.035)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.14, 0.17, 0.24)
			env.ambient_light_energy = 0.35
			env.glow_intensity = 0.36
		"lado_oscuro":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.010, 0.014, 0.028)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.11, 0.14, 0.22)
			env.ambient_light_energy = 0.28
			env.glow_intensity = 0.42
		"sol":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.035, 0.018, 0.014)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.32, 0.22, 0.16)
			env.ambient_light_energy = 0.38
			env.glow_intensity = 0.62
			env.glow_bloom = 0.14
			env.glow_hdr_threshold = 0.92
		"marte":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.19, 0.11, 0.08)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.46, 0.30, 0.22)
			env.ambient_light_energy = 0.48
			env.fog_enabled = true
			env.fog_light_color = Color(0.62, 0.36, 0.25)
			env.fog_light_energy = 0.65
			env.fog_density = 0.0085
			env.fog_aerial_perspective = 0.55
			env.glow_intensity = 0.35
		"iss":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.012, 0.020, 0.042)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.18, 0.24, 0.34)
			env.ambient_light_energy = 0.42
			env.glow_intensity = 0.44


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
