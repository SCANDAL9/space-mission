class_name VFXPool3D
extends RefCounted

## Pooled/auto-cleaning 3D GPUParticles3D visual effects for launch smoke,
## lunar/Martian regolith dust (<12m), hypersonic reentry plasma, cryo tank leaks,
## solar CME ejecta, and ocean splashdown foam.

static var _last_emit_ms: Dictionary = {}


static func _throttle_ok(key: String, min_ms: int) -> bool:
	var now := Time.get_ticks_msec()
	var prev := int(_last_emit_ms.get(key, -99999))
	if now - prev < min_ms:
		return false
	_last_emit_ms[key] = now
	return true


static func _spawn_burst(
	parent_3d: Node,
	world_pos: Vector3,
	amount: int,
	lifetime: float,
	dir: Vector3,
	spread: float,
	vmin: float,
	vmax: float,
	grav: Vector3,
	smin: float,
	smax: float,
	col: Color
) -> GPUParticles3D:
	if parent_3d == null or not is_instance_valid(parent_3d):
		return null
	var pts := GPUParticles3D.new()
	pts.name = "VFXBurst_%d" % Time.get_ticks_msec()
	pts.amount = maxi(4, amount)
	pts.lifetime = maxf(0.15, lifetime)
	pts.one_shot = true
	pts.explosiveness = 0.88
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = dir.normalized() if dir.length_squared() > 0.001 else Vector3.UP
	pmat.spread = spread
	pmat.initial_velocity_min = vmin
	pmat.initial_velocity_max = vmax
	pmat.gravity = grav
	pmat.scale_min = smin
	pmat.scale_max = smax
	pmat.color = col
	pts.process_material = pmat
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var smat := StandardMaterial3D.new()
	smat.vertex_color_use_as_albedo = true
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color.WHITE
	if col.r + col.g > 1.25:
		smat.emission_enabled = true
		smat.emission = Color(col.r, col.g, col.b)
		smat.emission_energy_multiplier = 1.65
	sm.material = smat
	var grad := Gradient.new()
	grad.set_color(0, col)
	grad.set_color(1, Color(col.r * 0.45, col.g * 0.45, col.b * 0.45, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pmat.color_ramp = grad_tex
	pts.draw_pass_1 = sm
	parent_3d.add_child(pts)
	pts.global_position = world_pos
	pts.emitting = true
	var tw := parent_3d.create_tween()
	tw.tween_interval(lifetime + 0.35)
	tw.tween_callback(pts.queue_free)
	return pts


static func emit_regolith_dust(parent_3d: Node, world_pos: Vector3, intensity: float, altitude_m: float) -> GPUParticles3D:
	if altitude_m > 12.0 or intensity <= 0.05:
		return null
	if not _throttle_ok("regolith", 140):
		return null
	var f := clampf(1.0 - altitude_m / 12.0, 0.2, 1.0) * clampf(intensity, 0.2, 1.5)
	return _spawn_burst(
		parent_3d,
		world_pos,
		int(round(16.0 * f)),
		0.75,
		Vector3(0.0, 0.35, 0.0),
		78.0,
		1.8,
		5.2 * f,
		Vector3(0.0, -1.6, 0.0),
		0.18,
		0.55,
		Color(0.68, 0.64, 0.58, 0.65)
	)


static func emit_pad_smoke(parent_3d: Node, world_pos: Vector3, intensity: float) -> GPUParticles3D:
	if intensity <= 0.1 or not _throttle_ok("pad_smoke", 150):
		return null
	return _spawn_burst(
		parent_3d,
		world_pos,
		18,
		1.15,
		Vector3(0.0, 0.2, 0.0),
		85.0,
		2.2,
		6.0 * clampf(intensity, 0.4, 1.4),
		Vector3(0.0, 0.6, 0.0),
		0.28,
		0.85,
		Color(0.88, 0.90, 0.94, 0.72)
	)


static func emit_reentry_plasma(parent_3d: Node, world_pos: Vector3, temp_c: float, vel: Vector3) -> GPUParticles3D:
	if temp_c < 260.0 or not _throttle_ok("plasma", 95):
		return null
	var dir := -vel.normalized() if vel.length_squared() > 0.1 else Vector3.UP
	var hot := clampf((temp_c - 260.0) / 600.0, 0.2, 1.0)
	return _spawn_burst(
		parent_3d,
		world_pos,
		int(round(14.0 + hot * 14.0)),
		0.45,
		dir,
		32.0,
		2.5,
		7.5 * hot,
		Vector3.ZERO,
		0.14,
		0.42,
		Color(1.0, 0.52 - hot * 0.2, 0.15, 0.90)
	)


static func emit_tank_leak(parent_3d: Node, world_pos: Vector3) -> GPUParticles3D:
	if not _throttle_ok("tank_leak", 180):
		return null
	return _spawn_burst(
		parent_3d,
		world_pos,
		10,
		0.55,
		Vector3(0.8, 0.25, 0.0),
		24.0,
		2.0,
		4.8,
		Vector3.ZERO,
		0.10,
		0.26,
		Color(0.82, 0.94, 1.0, 0.72)
	)


static func emit_cme_flare(parent_3d: Node, world_pos: Vector3, dir: Vector3) -> GPUParticles3D:
	if not _throttle_ok("cme_flare", 180):
		return null
	return _spawn_burst(
		parent_3d,
		world_pos,
		28,
		0.95,
		dir,
		45.0,
		5.0,
		14.0,
		Vector3.ZERO,
		0.22,
		0.72,
		Color(1.0, 0.68, 0.22, 0.92)
	)


static func emit_ocean_splash(parent_3d: Node, world_pos: Vector3, intensity: float = 1.0) -> GPUParticles3D:
	if not _throttle_ok("splash", 200):
		return null
	return _spawn_burst(
		parent_3d,
		world_pos,
		26,
		1.0,
		Vector3.UP,
		62.0,
		2.8,
		8.2 * clampf(intensity, 0.5, 1.6),
		Vector3(0.0, -5.5, 0.0),
		0.16,
		0.46,
		Color(0.84, 0.95, 1.0, 0.88)
	)
