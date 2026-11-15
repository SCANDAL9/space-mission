class_name OrbitalPhysics2D5
extends RefCounted

## 2.5D orbital & ballistic math library for Odisea Orbital:
## - Central 1/r^2 gravity vector (solar & orbital frames)
## - Two-body Keplerian apsides (Ap/Pe), eccentricity, circular/escape speeds
## - Ballistic trajectory & ground/atmospheric impact predictor


static func compute_central_gravity(pos_rel: Vector2, mu: float, min_radius: float = 6.0) -> Vector2:
	var r := pos_rel.length()
	var r_safe := maxf(r, min_radius)
	if r_safe <= 0.0001:
		return Vector2.ZERO
	var accel_mag := mu / (r_safe * r_safe)
	return -pos_rel.normalized() * accel_mag


static func compute_orbit_state(pos_rel: Vector2, vel: Vector2, mu: float, body_radius: float = 0.0) -> Dictionary:
	var r := maxf(pos_rel.length(), 0.001)
	var v2 := vel.length_squared()
	var v := sqrt(v2)
	var mu_safe := maxf(0.001, mu)

	var specific_energy := 0.5 * v2 - mu_safe / r
	var h_z := pos_rel.x * vel.y - pos_rel.y * vel.x # 2D angular momentum
	var e_vec := ((v2 - mu_safe / r) * pos_rel - pos_rel.dot(vel) * vel) / mu_safe
	var e := e_vec.length()

	var is_bound := specific_energy < -0.0001 and e < 0.999
	var periapsis_r := (h_z * h_z / mu_safe) / (1.0 + e)
	var apoapsis_r := INF
	if is_bound:
		var a := -mu_safe / (2.0 * specific_energy)
		apoapsis_r = maxf(periapsis_r, a * (1.0 + e))

	var prograde := vel.normalized() if v > 0.01 else Vector2(-pos_rel.y, pos_rel.x).normalized()
	var retrograde := -prograde
	var radial_out := pos_rel.normalized()
	var radial_vel := vel.dot(radial_out)

	return {
		"radius": r,
		"altitude_m": maxf(0.0, r - body_radius),
		"apoapsis_m": maxf(0.0, apoapsis_r - body_radius) if is_bound else INF,
		"periapsis_m": maxf(0.0, periapsis_r - body_radius),
		"eccentricity": e,
		"orbital_speed": v,
		"circular_speed": sqrt(mu_safe / r),
		"escape_speed": sqrt(2.0 * mu_safe / r),
		"is_bound": is_bound,
		"radial_vel": radial_vel,
		"prograde_dir": prograde,
		"retrograde_dir": retrograde
	}


static func predict_trajectory(
	pos_world: Vector3,
	vel_world: Vector3,
	steps: int,
	dt: float,
	accel_fn: Callable,
	ground_y: float = 0.0,
	check_ground: bool = true
) -> Dictionary:
	var points := PackedVector3Array()
	var p := Vector3(pos_world.x, pos_world.y, 0.0)
	var v := Vector3(vel_world.x, vel_world.y, 0.0)
	var hit_ground := false
	var impact_world := Vector3.ZERO

	points.append(p)
	for i in range(steps):
		var a1 := Vector2.ZERO
		if accel_fn.is_valid():
			a1 = accel_fn.call(Vector2(p.x, p.y), Vector2(v.x, v.y))
		var v_mid := Vector2(v.x + 0.5 * a1.x * dt, v.y + 0.5 * a1.y * dt)
		var p_mid := Vector2(p.x + 0.5 * v.x * dt, p.y + 0.5 * v.y * dt)
		var a2 := a1
		if accel_fn.is_valid():
			a2 = accel_fn.call(p_mid, v_mid)

		var next_p := Vector3(p.x + v_mid.x * dt, p.y + v_mid.y * dt, 0.0)
		var next_v := Vector3(v.x + a2.x * dt, v.y + a2.y * dt, 0.0)

		if check_ground and next_p.y <= ground_y and p.y > ground_y:
			var dy := next_p.y - p.y
			var frac := clampf((ground_y - p.y) / dy, 0.0, 1.0) if absf(dy) > 0.0001 else 1.0
			impact_world = p.lerp(next_p, frac)
			hit_ground = true
			points.append(impact_world)
			break

		points.append(next_p)
		p = next_p
		v = next_v

	return {
		"points": points,
		"hit_ground": hit_ground,
		"impact_world": impact_world
	}
