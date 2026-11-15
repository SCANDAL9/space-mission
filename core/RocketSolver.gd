class_name RocketSolver
extends RefCounted

## Engineering solver for Odisea Orbital:
## - Unbounded orthogonal assembly graph with BFS connectivity validation from Core
## - Cantilever bending / structural flex analysis (requiring struts/trusses for long arms)
## - Per-part parameter defaults & clamping
## - Stage-by-stage Tsiolkovsky Delta-V, burn time, CoM shift, and TWR across all bodies

const G0: float = 9.80665
const ENGINE_FORCE_SCALE: float = 4.8 # Consistent with runtime thrust scaling (N per catalog unit)
const GRID_MIN_X: int = -12
const GRID_MAX_X: int = 12
const GRID_MIN_Y: int = -16
const GRID_MAX_Y: int = 16
const MAX_UNSUPPORTED_CANTILEVER: int = 3

const ALIAS_IDS: Dictionary = {
	"propulsor_principal": "motor_quimico",
	"propulsor_rcs": "rcs_fino"
}


static func resolve_part_id(id_pieza: String) -> String:
	return str(ALIAS_IDS.get(id_pieza, id_pieza))


static func is_within_bay(pos: Vector2i) -> bool:
	return pos.x >= GRID_MIN_X and pos.x <= GRID_MAX_X and pos.y >= GRID_MIN_Y and pos.y <= GRID_MAX_Y


static func default_params_for(id_pieza: String, datos: Dictionary) -> Dictionary:
	var tipo := str(datos.get("tipo", ""))
	var defaults := {}
	match tipo:
		"motor":
			defaults = {
				"thrust_limit": 1.0,
				"gimbal_deg": float(datos.get("gimbal_max", 4.0)),
				"mixture_mode": "standard"
			}
			if not bool(datos.get("throttleable", true)):
				defaults["thrust_limit"] = 1.0
		"tanque":
			defaults = {
				"fuel_fill": 1.0
			}
		"aterrizaje":
			defaults = {
				"leg_angle_deg": 30.0
			}
		"paracaidas":
			defaults = {
				"deploy_alt_m": float(datos.get("altitud_armado", 1800.0)),
				"pressure_limit": float(datos.get("vel_max_segura", 45.0))
			}
		"desacoplador", "puerto":
			defaults = {
				"crossfeed": false
			}
		_:
			defaults = {}
	return defaults


static func sanitize_params(id_pieza: String, datos: Dictionary, raw_params: Variant) -> Dictionary:
	var out := default_params_for(id_pieza, datos)
	if not (raw_params is Dictionary):
		return out
	var p: Dictionary = raw_params
	var tipo := str(datos.get("tipo", ""))
	match tipo:
		"motor":
			if bool(datos.get("throttleable", true)):
				out["thrust_limit"] = clampf(float(p.get("thrust_limit", out["thrust_limit"])), 0.2, 1.0)
			else:
				out["thrust_limit"] = 1.0
			var max_g := float(datos.get("gimbal_max", 8.0))
			out["gimbal_deg"] = clampf(float(p.get("gimbal_deg", out["gimbal_deg"])), 0.0, maxf(0.0, max_g))
			var mm := str(p.get("mixture_mode", out["mixture_mode"]))
			out["mixture_mode"] = mm if mm in ["standard", "rich", "lean"] else "standard"
		"tanque":
			out["fuel_fill"] = clampf(float(p.get("fuel_fill", out["fuel_fill"])), 0.25, 1.0)
		"aterrizaje":
			out["leg_angle_deg"] = clampf(float(p.get("leg_angle_deg", out["leg_angle_deg"])), 15.0, 45.0)
		"paracaidas":
			out["deploy_alt_m"] = clampf(float(p.get("deploy_alt_m", out["deploy_alt_m"])), 350.0, 12000.0)
			out["pressure_limit"] = clampf(float(p.get("pressure_limit", out["pressure_limit"])), 15.0, 90.0)
		"desacoplador", "puerto":
			out["crossfeed"] = bool(p.get("crossfeed", out["crossfeed"]))
	return out


static func normalize_parts(raw_parts: Array, catalog: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in raw_parts:
		if not (item is Dictionary):
			continue
		var id_pieza := resolve_part_id(str(item.get("id_pieza", "")))
		var gp_raw: Variant = item.get("grid_pos", Vector2i.ZERO)
		var gp := Vector2i.ZERO
		if gp_raw is Vector2i:
			gp = gp_raw
		elif gp_raw is Vector2:
			gp = Vector2i(int(round(gp_raw.x)), int(round(gp_raw.y)))
		var rot_deg := int(round(float(item.get("rot_deg", 0)) / 90.0)) * 90
		rot_deg = posmod(rot_deg, 360)
		var stage := maxi(1, int(item.get("stage", 1)))
		var datos: Dictionary = catalog.get(id_pieza, {})
		var params := sanitize_params(id_pieza, datos, item.get("params", {}))
		out.append({
			"id_pieza": id_pieza,
			"grid_pos": gp,
			"rot_deg": rot_deg,
			"stage": stage,
			"params": params
		})
	return out


static func part_masses(id_pieza: String, datos: Dictionary, params: Dictionary) -> Dictionary:
	var nominal_mass := float(datos.get("masa", 0.0))
	var fuel_fill := float(params.get("fuel_fill", 1.0))
	var tipo := str(datos.get("tipo", ""))
	if datos.has("masa_propelente"):
		var prop_max := maxf(0.0, float(datos.get("masa_propelente", 0.0)))
		var dry := maxf(0.0, float(datos.get("masa_seca", nominal_mass - prop_max)))
		var prop := prop_max * (fuel_fill if tipo == "tanque" else 1.0)
		return {
			"dry": dry,
			"prop": prop,
			"wet": dry + prop,
			"fuel_units": float(datos.get("capacidad_comb", 0.0)) * (fuel_fill if tipo == "tanque" else 1.0)
		}
	return {
		"dry": nominal_mass,
		"prop": 0.0,
		"wet": nominal_mass,
		"fuel_units": float(datos.get("capacidad_comb", 0.0))
	}


static func compute_connectivity(parts: Array[Dictionary], catalog: Dictionary) -> Dictionary:
	var pos_to_idx: Dictionary = {}
	var core_indices: Array[int] = []
	var brace_bonus: Dictionary = {}
	for i in range(parts.size()):
		var gp: Vector2i = parts[i].get("grid_pos", Vector2i.ZERO)
		pos_to_idx[gp] = i
		var id_pieza := str(parts[i].get("id_pieza", ""))
		var datos: Dictionary = catalog.get(id_pieza, {})
		if str(datos.get("tipo", "")) == "nucleo":
			core_indices.append(i)
		if bool(datos.get("refuerzo", false)) or id_pieza in ["puntal_refuerzo", "viga_truss"]:
			brace_bonus[gp] = true

	var visited: Dictionary = {}
	var depths: Dictionary = {}
	var cantilever: Dictionary = {}
	var queue: Array[int] = []

	for ci in core_indices:
		visited[ci] = true
		depths[ci] = 0
		cantilever[ci] = 0
		queue.append(ci)

	var head := 0
	var dirs := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cur_gp: Vector2i = parts[cur].get("grid_pos", Vector2i.ZERO)
		var cur_depth: int = int(depths.get(cur, 0))
		var cur_cant: int = int(cantilever.get(cur, 0))
		for d in dirs:
			var n_gp: Vector2i = cur_gp + d
			if not pos_to_idx.has(n_gp):
				continue
			var ni: int = int(pos_to_idx[n_gp])
			if visited.has(ni):
				continue
			visited[ni] = true
			depths[ni] = cur_depth + 1
			var n_id := str(parts[ni].get("id_pieza", ""))
			var n_datos: Dictionary = catalog.get(n_id, {})
			var is_braced := bool(n_datos.get("refuerzo", false)) or brace_bonus.has(cur_gp) or _has_adjacent_brace(n_gp, brace_bonus)
			# Vertical centerline stack below/above core handles axial load better than horizontal cantilevers
			var next_cant: int = 0 if is_braced else (cur_cant + (2 if abs(n_gp.x) > abs(cur_gp.x) else 1))
			cantilever[ni] = next_cant
			queue.append(ni)

	var connected: Array[int] = []
	var disconnected: Array[int] = []
	var flex_risk_indices: Array[int] = []
	var max_cantilever := 0
	var free_map: Dictionary = {}

	for i in range(parts.size()):
		if visited.has(i):
			connected.append(i)
			var gp: Vector2i = parts[i].get("grid_pos", Vector2i.ZERO)
			var cant := int(cantilever.get(i, 0))
			max_cantilever = maxi(max_cantilever, cant)
			# Unsupported horizontal arms > 3 steps (cant > 4) or long vertical chains without brace
			if (abs(gp.x) > MAX_UNSUPPORTED_CANTILEVER or cant > MAX_UNSUPPORTED_CANTILEVER + 1) and not _has_adjacent_brace(gp, brace_bonus):
				flex_risk_indices.append(i)
			for d in dirs:
				var adj: Vector2i = gp + d
				if not pos_to_idx.has(adj) and is_within_bay(adj):
					free_map[adj] = true
		else:
			disconnected.append(i)

	var free_slots: Array[Vector2i] = []
	for k in free_map.keys():
		free_slots.append(k)
	free_slots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a.y < b.y) or (a.y == b.y and a.x < b.x)
	)

	var core_pos: Vector2i = parts[core_indices[0]].get("grid_pos", Vector2i.ZERO) if not core_indices.is_empty() else Vector2i.ZERO
	return {
		"connected_indices": connected,
		"disconnected_indices": disconnected,
		"has_disconnected": not disconnected.is_empty(),
		"depths": depths,
		"cantilever": cantilever,
		"max_cantilever": max_cantilever,
		"flex_risk_indices": flex_risk_indices,
		"flex_penalty": clampf(float(flex_risk_indices.size()) * 0.18, 0.0, 0.9),
		"free_adjacent_slots": free_slots,
		"core_pos": core_pos
	}


static func _has_adjacent_brace(gp: Vector2i, brace_bonus: Dictionary) -> bool:
	if brace_bonus.has(gp):
		return true
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if brace_bonus.has(gp + d):
			return true
	return false


static func thrust_vector_for_rotation(rot_deg: int) -> Vector2:
	# 0 deg points exhaust DOWN (thrust UP = Vector2(0, 1))
	var rad := deg_to_rad(float(rot_deg))
	var local_up := Vector2(0.0, 1.0)
	return local_up.rotated(-rad)


static func solve_staging(raw_parts: Array, catalog: Dictionary, gravity: float) -> Dictionary:
	var parts := normalize_parts(raw_parts, catalog)
	var conn := compute_connectivity(parts, catalog)
	var connected_set: Dictionary = {}
	for ci in conn["connected_indices"]:
		connected_set[ci] = true

	var stages_map: Dictionary = {}
	var wet_total := 0.0
	var dry_total := 0.0
	var prop_total := 0.0
	var crossfeed_global := false

	for i in range(parts.size()):
		var p: Dictionary = parts[i]
		var id_pieza := str(p.get("id_pieza", ""))
		if not catalog.has(id_pieza):
			continue
		var datos: Dictionary = catalog[id_pieza]
		var params: Dictionary = p.get("params", {})
		var masses := part_masses(id_pieza, datos, params)
		wet_total += float(masses["wet"])
		dry_total += float(masses["dry"])
		prop_total += float(masses["prop"])
		var st := maxi(1, int(p.get("stage", 1)))
		if not stages_map.has(st):
			stages_map[st] = []
		stages_map[st].append({"index": i, "part": p, "datos": datos, "masses": masses})
		if str(datos.get("tipo", "")) in ["desacoplador", "puerto"] and bool(params.get("crossfeed", false)):
			crossfeed_global = true

	var stage_numbers: Array[int] = []
	for k in stages_map.keys():
		stage_numbers.append(int(k))
	stage_numbers.sort() # Stage 1 ignites first -> Stage 2 next -> Stage 3...

	# Compute remaining wet mass above/including stage k in ascending execution order
	var stage_reports: Array[Dictionary] = []
	var total_dv := 0.0
	var total_burn := 0.0

	# Track remaining propellant from upper stages (available only if single stage or crossfeed or own stage)
	for s_idx in range(stage_numbers.size()):
		var st_num: int = stage_numbers[s_idx]
		var current_ship_wet := 0.0
		var stage_dropped_dry := 0.0
		var stage_prop_mass := 0.0
		var stage_fuel_units := 0.0
		var stage_thrust := 0.0
		var stage_isp_num := 0.0
		var stage_burn_rate_prop := 0.0
		var weighted_moment := Vector2.ZERO

		# All parts belonging to stages >= st_num are still attached to the vehicle during stage st_num
		for rem_j in range(s_idx, stage_numbers.size()):
			var rem_num: int = stage_numbers[rem_j]
			for entry in stages_map[rem_num]:
				var m_info: Dictionary = entry["masses"]
				var w := float(m_info["wet"])
				current_ship_wet += w
				var gp: Vector2i = entry["part"].get("grid_pos", Vector2i.ZERO)
				weighted_moment += Vector2(gp.x, gp.y) * w

		for entry in stages_map[st_num]:
			var part: Dictionary = entry["part"]
			var datos: Dictionary = entry["datos"]
			var params: Dictionary = part.get("params", {})
			var m_info: Dictionary = entry["masses"]
			var tipo := str(datos.get("tipo", ""))
			stage_dropped_dry += float(m_info["dry"])

			# Tanks/SRBs in this stage supply propellant to this stage
			if float(m_info["prop"]) > 0.0:
				if tipo != "motor" or int(part.get("stage", 1)) == st_num:
					stage_prop_mass += float(m_info["prop"])
					stage_fuel_units += float(m_info["fuel_units"])

			if tipo == "motor":
				var limit := float(params.get("thrust_limit", 1.0))
				var e_thrust := float(datos.get("empuje", 0.0)) * limit
				var isp := float(datos.get("isp_vac", 320.0))
				var mix := str(params.get("mixture_mode", "standard"))
				if mix == "rich":
					e_thrust *= 1.08
					isp *= 0.93
				elif mix == "lean":
					e_thrust *= 0.88
					isp *= 1.06
				stage_thrust += e_thrust
				stage_isp_num += e_thrust * isp
				var flow_units := float(datos.get("consumo_comb", 10.0)) * limit
				# Convert catalog fuel flow rate into kg/s consistently (~3.4 kg per unit)
				stage_burn_rate_prop += flow_units * 3.4

		# If engines in this stage have no stage-local tanks, allow upper-stage tanks when crossfeed OR if only engines exist in stage 1 above core
		if stage_prop_mass <= 0.0 and stage_thrust > 0.0 and (crossfeed_global or s_idx == stage_numbers.size() - 1 or not _stage_has_decoupler(stages_map[st_num])):
			for rem_j in range(s_idx + 1, stage_numbers.size()):
				var rem_num: int = stage_numbers[rem_j]
				for entry in stages_map[rem_num]:
					if str(entry["datos"].get("tipo", "")) == "tanque":
						stage_prop_mass += float(entry["masses"]["prop"])
						stage_fuel_units += float(entry["masses"]["fuel_units"])
						# Zero out upper tank mass already counted only via dv accounting guard:
						entry["masses"]["prop"] = 0.0

		var isp_eff := (stage_isp_num / stage_thrust) if stage_thrust > 0.0 else 0.0
		var stage_dry_at_end := maxf(1.0, current_ship_wet - stage_prop_mass)
		var dv := 0.0
		var burn_s := 0.0
		if stage_thrust > 0.0 and stage_prop_mass > 0.0 and current_ship_wet > stage_dry_at_end:
			dv = isp_eff * G0 * log(current_ship_wet / stage_dry_at_end)
			burn_s = stage_prop_mass / maxf(0.1, stage_burn_rate_prop)
		var twr := 0.0
		if current_ship_wet > 0.0:
			var g_ref := gravity if gravity > 0.0 else G0
			twr = (stage_thrust * ENGINE_FORCE_SCALE) / (current_ship_wet * g_ref)
		var com := (weighted_moment / current_ship_wet) if current_ship_wet > 0.0 else Vector2.ZERO
		total_dv += dv
		total_burn += burn_s
		stage_reports.append({
			"stage": st_num,
			"wet_mass_kg": current_ship_wet,
			"dry_mass_kg": stage_dry_at_end,
			"propellant_kg": stage_prop_mass,
			"fuel_units": stage_fuel_units,
			"thrust": stage_thrust,
			"isp_eff": isp_eff,
			"deltav": dv,
			"burn_time_s": burn_s,
			"twr": twr,
			"com": com,
			"part_count": stages_map[st_num].size()
		})

	return {
		"parts": parts,
		"connectivity": conn,
		"stages": stage_reports,
		"stage_count": stage_numbers.size(),
		"total_deltav": total_dv,
		"total_burn_time_s": total_burn,
		"wet_mass_kg": wet_total,
		"dry_mass_kg": dry_total,
		"propellant_mass_kg": prop_total
	}


static func _stage_has_decoupler(entries: Array) -> bool:
	for e in entries:
		if str(e["datos"].get("tipo", "")) == "desacoplador":
			return true
	return false
