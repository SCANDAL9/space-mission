extends Node

## Per-part structural health, thermal ablator, aerodynamic/G stress,
## fuel leak simulation, physical RigidBody3D breakup, and multi-layer explosions.

signal salud_actualizada()
signal pieza_desprendida(grid_pos: Vector2i, id_pieza: String, causa: String)
signal explosion_generada(world_pos: Vector3, escala: float)

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const RocketSolverScript := preload("res://core/RocketSolver.gd")

var estados_piezas: Dictionary = {} # Vector2i -> Dictionary
var _nave: RigidBody3D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func vincular_nave(nave: RigidBody3D) -> void:
	_nave = nave
	inicializar_desde_gamestate()


func inicializar_desde_gamestate() -> void:
	estados_piezas.clear()
	if not has_node("/root/GameState"):
		return
	var gs := get_node("/root/GameState")
	for item in gs.piezas_instaladas:
		var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
		var id_p := RocketSolverScript.resolve_part_id(str(item.get("id_pieza", "")))
		var datos: Dictionary = gs.catalogo_piezas.get(id_p, {})
		var abl_max := float(datos.get("ablativo_max", datos.get("ablator_max", datos.get("ablativo", 0.0))))
		estados_piezas[gp] = {
			"grid_pos": gp,
			"id_pieza": id_p,
			"tipo": str(datos.get("tipo", "estructura")),
			"salud": 100.0,
			"ablator": abl_max,
			"ablator_max": abl_max,
			"fuga_activa": false,
			"quemando": false
		}
	salud_actualizada.emit()


func obtener_estado_slot(gp: Vector2i) -> Dictionary:
	return estados_piezas.get(gp, {})


func obtener_factor_rendimiento_slot(gp: Vector2i) -> float:
	if not estados_piezas.has(gp):
		return 1.0
	var s := float(estados_piezas[gp].get("salud", 100.0))
	if s <= 0.0:
		return 0.0
	if s < 50.0:
		return clampf(0.32 + (s / 50.0) * 0.48, 0.25, 0.80)
	return 1.0


func _categoria_subsistema(tipo_p: String) -> String:
	match tipo_p:
		"motor", "tanque":
			return "propulsion"
		"termica", "escudo", "escudo_termico", "radiador":
			return "termica"
		"energia", "panel_solar", "bateria", "generador":
			return "energia"
		"ciencia", "sensor", "modulo_iss", "antena", "repetidor", "rover", "eva":
			return "ciencia"
		_:
			return "estructura"


func obtener_factor_salud_tipo(tipo_buscado: String) -> float:
	var sum := 0.0
	var cnt := 0
	for gp in estados_piezas.keys():
		var est: Dictionary = estados_piezas[gp]
		var t_est := str(est.get("tipo", ""))
		if t_est == tipo_buscado or _categoria_subsistema(t_est) == tipo_buscado:
			cnt += 1
			sum += float(est.get("salud", 100.0)) / 100.0
	if cnt == 0:
		return 1.0
	return clampf(sum / float(cnt), 0.0, 1.0)


func obtener_resumen_subsistemas() -> Dictionary:
	var grupos := {
		"propulsion": {"sum": 0.0, "cnt": 0},
		"estructura": {"sum": 0.0, "cnt": 0},
		"termica": {"sum": 0.0, "cnt": 0},
		"energia": {"sum": 0.0, "cnt": 0},
		"ciencia": {"sum": 0.0, "cnt": 0}
	}
	var suma_total := 0.0
	var count_total := 0
	for gp in estados_piezas.keys():
		var est: Dictionary = estados_piezas[gp]
		var hp := float(est.get("salud", 100.0))
		suma_total += hp
		count_total += 1
		var t := str(est.get("tipo", "estructura"))
		var cat := _categoria_subsistema(t)
		grupos[cat]["sum"] = float(grupos[cat]["sum"]) + hp
		grupos[cat]["cnt"] = int(grupos[cat]["cnt"]) + 1

	var res := {
		"promedio_total": (suma_total / float(count_total)) if count_total > 0 else 100.0,
		"fugas_activas": 0,
		"piezas_danadas": 0
	}
	for k in grupos.keys():
		var c := int(grupos[k]["cnt"])
		res[k] = (float(grupos[k]["sum"]) / float(c)) if c > 0 else 100.0
	for gp in estados_piezas.keys():
		var est2: Dictionary = estados_piezas[gp]
		if bool(est2.get("fuga_activa", false)):
			res["fugas_activas"] = int(res["fugas_activas"]) + 1
		if float(est2.get("salud", 100.0)) < 80.0:
			res["piezas_danadas"] = int(res["piezas_danadas"]) + 1
	return res


func procesar_tick(delta: float, temp_c: float, q_dyn: float, shield_aligned: bool = true) -> void:
	if _nave == null or not is_instance_valid(_nave) or estados_piezas.is_empty():
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return

	# Fugas de combustible de tanques fisurados
	var fuga_rate := 0.0
	for gp in estados_piezas.keys():
		var est: Dictionary = estados_piezas[gp]
		if bool(est.get("fuga_activa", false)) and float(est.get("salud", 0.0)) > 0.0:
			fuga_rate += 1.6
	if fuga_rate > 0.0:
		var comb := float(gs.telemetria.get("combustible", 0.0))
		if comb > 0.0:
			gs.telemetria["combustible"] = maxf(0.0, comb - fuga_rate * delta)
			if _nave.has_method("recalcular_masa_y_com_en_vivo"):
				_nave.recalcular_masa_y_com_en_vivo(float(gs.telemetria["combustible"]), float(gs.telemetria.get("combustible_max", 1.0)))

	# Estrés aerodinámico sobre paneles desplegados y paracaídas si q_dyn es extremo
	if q_dyn > 120.0:
		for gp in estados_piezas.keys().duplicate():
			var est: Dictionary = estados_piezas.get(gp, {})
			if est.is_empty():
				continue
			var id_p := str(est.get("id_pieza", ""))
			if id_p in ["panel_solar", "panel_solar_fijo", "panel_retractil", "paracaidas_principal"]:
				var q_lim := 145.0 if id_p != "panel_retractil" else 220.0
				if q_dyn > q_lim:
					aplicar_dano_slot(gp, (q_dyn - q_lim) * 0.28 * delta, "Desgarro aerodinámico (q=%.0f)" % q_dyn)

	# Estrés térmico / ablación solar o reentrada
	if temp_c > 240.0:
		var hay_escudo_activo := false
		for gp_s in estados_piezas.keys():
			var est_s: Dictionary = estados_piezas[gp_s]
			if str(est_s.get("tipo", "")) in ["escudo", "escudo_termico"] and float(est_s.get("salud", 0.0)) > 0.0:
				hay_escudo_activo = true
				break
		var severidad_t := (temp_c - 240.0) * 0.035 * delta
		if not shield_aligned:
			severidad_t *= 2.4
		for gp in estados_piezas.keys().duplicate():
			var est: Dictionary = estados_piezas.get(gp, {})
			if est.is_empty():
				continue
			var tipo_p := str(est.get("tipo", ""))
			var abl := float(est.get("ablator", 0.0))
			if abl > 0.0:
				est["ablator"] = maxf(0.0, abl - severidad_t * 1.1)
			else:
				var factor_res := 1.0
				if tipo_p in ["escudo", "escudo_termico"]:
					factor_res = 0.25
				elif shield_aligned and hay_escudo_activo:
					# Un escudo frontal alineado absorbe la mayor parte del flujo térmico de los subsistemas internos
					factor_res = 0.05
				aplicar_dano_slot(gp, severidad_t * factor_res, "Sobrecarga térmica %.0f°C" % temp_c)


func aplicar_dano_slot(gp: Vector2i, cantidad: float, causa: String = "") -> float:
	if cantidad <= 0.0 or not estados_piezas.has(gp):
		return 0.0
	var est: Dictionary = estados_piezas[gp]
	var prev := float(est.get("salud", 100.0))
	if prev <= 0.0:
		return 0.0
	var nueva := maxf(0.0, prev - cantidad)
	est["salud"] = nueva

	var id_p := str(est.get("id_pieza", ""))
	var tipo := str(est.get("tipo", ""))
	if tipo == "tanque" and nueva < 65.0 and not bool(est.get("fuga_activa", false)):
		est["fuga_activa"] = true
		_log_evento("AVISO", "Fuga en %s (%d,%d): pérdida de propelente." % [id_p, gp.x, gp.y], "leak_%d_%d" % [gp.x, gp.y])
	elif tipo == "motor" and prev >= 50.0 and nueva < 50.0:
		_log_evento("AVISO", "Motor %s degradado (<50%%): caída de empuje." % id_p, "motor_%d_%d" % [gp.x, gp.y])
	elif prev >= 40.0 and nueva < 40.0 and nueva > 0.0:
		_log_evento("AVISO", "Pieza %s al %.0f%% (%s)" % [id_p, nueva, causa], "warn_%d_%d" % [gp.x, gp.y])

	salud_actualizada.emit()
	if nueva <= 0.0:
		desprender_y_explotar_pieza(gp, causa)
	return nueva


func reparar_slot_eva(gp: Vector2i, cantidad: float = 45.0, tope_salud: float = 75.0) -> float:
	if not estados_piezas.has(gp):
		return 0.0
	var est: Dictionary = estados_piezas[gp]
	var cur := float(est.get("salud", 100.0))
	if cur <= 0.0:
		return 0.0
	var nueva := minf(tope_salud, cur + cantidad)
	est["salud"] = nueva
	if nueva >= 65.0:
		est["fuga_activa"] = false
	_log_evento("INFO", "Reparación EVA en (%d,%d) hasta %.0f%%." % [gp.x, gp.y, nueva], "")
	salud_actualizada.emit()
	return nueva


func desprender_y_explotar_pieza(gp: Vector2i, causa: String = "") -> void:
	if not estados_piezas.has(gp):
		return
	var est: Dictionary = estados_piezas[gp]
	var id_p := str(est.get("id_pieza", ""))
	var world_pos := _nave.to_global(Vector3(gp.x * 0.9, gp.y * 0.9, 0.0)) if (_nave != null and is_instance_valid(_nave)) else Vector3.ZERO
	_spawn_explosion_multicapa(world_pos, 1.85 if gp == Vector2i.ZERO else 1.05)
	_log_evento("FALLO", "Fallo catastrófico de %s (%d,%d): %s" % [id_p, gp.x, gp.y, causa], "")
	pieza_desprendida.emit(gp, id_p, causa)

	if gp == Vector2i.ZERO:
		var extra_gps: Array = []
		for k in estados_piezas.keys():
			if k != Vector2i.ZERO:
				extra_gps.append(k)
		estados_piezas.clear()
		if _nave != null and is_instance_valid(_nave):
			if _nave.has_method("desacoplar_submodulo"):
				for k2 in extra_gps:
					var p2: Vector3 = _nave.to_global(Vector3(float(k2.x) * 0.9, float(k2.y) * 0.9, 0.0))
					_spawn_explosion_multicapa(p2, 0.78)
				_nave.desacoplar_submodulo(func(_it: Dictionary) -> bool:
					return true,
					Vector3(_rng.randf_range(-3.6, 3.6), _rng.randf_range(1.6, 4.4), 0.0)
				)
			_nave.visible = false
		salud_actualizada.emit()
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			gs.marte_progreso["paracaidas_desplegado"] = false
			gs.emitir_alerta(
				gs.tr_es_en(
					"¡FALLO ESTRUCTURAL CRÍTICO! Desintegración de la nave (%s)" % causa,
					"CRITICAL STRUCTURAL FAILURE! Vehicle breakup (%s)" % causa
				),
				"danger"
			)
			if not bool(gs.telemetria.get("_mision_ya_finalizada", false)):
				gs.telemetria["_mision_ya_finalizada"] = true
				gs.finalizar_mision(false, {"motivo": "Destrucción del núcleo de comando (%s)" % causa})
		return

	var gs_part := get_node_or_null("/root/GameState")
	if gs_part != null:
		gs_part.emitir_alerta(
			gs_part.tr_es_en(
				"¡DESPRENDIMIENTO! Falla estructural de %s (%d,%d)" % [id_p, gp.x, gp.y],
				"STRUCTURAL BREAKUP! %s failed at (%d,%d)" % [id_p, gp.x, gp.y]
			),
			"danger"
		)

	estados_piezas.erase(gp)
	if _nave != null and is_instance_valid(_nave) and _nave.has_method("desacoplar_submodulo"):
		var dir_exp := Vector3(float(gp.x), float(gp.y), 0.0).normalized()
		if dir_exp.length() < 0.1:
			dir_exp = Vector3(1.0, 0.4, 0.0)
		_nave.desacoplar_submodulo(func(it: Dictionary) -> bool:
			return it.get("grid_pos", Vector2i.ZERO) == gp,
			dir_exp * _rng.randf_range(3.0, 5.5)
		)
		# Limpiar también ramas que hayan quedado desconectadas del núcleo
		var gs2 := get_node_or_null("/root/GameState")
		if gs2 != null:
			var norm := RocketSolverScript.normalize_parts(gs2.piezas_instaladas, gs2.catalogo_piezas)
			var conn := RocketSolverScript.compute_connectivity(norm, gs2.catalogo_piezas)
			if bool(conn.get("has_disconnected", false)):
				var keep_map := {}
				for idx_k in conn.get("connected_indices", []):
					keep_map[int(idx_k)] = true
				_nave.desacoplar_submodulo(func(it2: Dictionary) -> bool:
					for idx_d in conn.get("disconnected_indices", []):
						if norm[int(idx_d)].get("grid_pos", Vector2i.ZERO) == it2.get("grid_pos", Vector2i.ZERO):
							estados_piezas.erase(it2.get("grid_pos", Vector2i.ZERO))
							return true
					return false,
					Vector3(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.0, 2.0), 0.0)
				)
	salud_actualizada.emit()


func _spawn_explosion_multicapa(world_pos: Vector3, escala: float = 1.0) -> void:
	explosion_generada.emit(world_pos, escala)
	if _nave != null and _nave.has_method("trigger_shake"):
		_nave.trigger_shake(clampf(0.45 * escala, 0.25, 1.0))
	var afx := get_node_or_null("/root/AudioFX")
	if afx != null and afx.has_method("play_fx"):
		afx.play_fx("explosion", -1.0)

	var parent_3d: Node = _nave.get_parent() if (_nave != null and is_instance_valid(_nave) and _nave.get_parent() != null) else null
	if parent_3d == null:
		return

	var fx_root := Node3D.new()
	fx_root.name = "ExplosionFX_%d" % Time.get_ticks_msec()
	parent_3d.add_child(fx_root)
	fx_root.global_position = world_pos

	# Capa 1: Luz flash OmniLight3D con decaimiento rápido
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.62, 0.22)
	flash.light_energy = 7.5 * escala
	flash.omni_range = 12.0 * escala
	fx_root.add_child(flash)

	# Capa 2: Halo de choque aditivo suave (sin discos planos translúcidos)
	var shock := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.72 * escala
	sph.height = 1.44 * escala
	shock.mesh = sph
	var shock_sh := Shader.new()
	shock_sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform float alpha_mult = 1.0;
void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core = pow(ndv, 2.2);
	vec3 col = mix(vec3(1.0, 0.35, 0.06), vec3(1.0, 0.88, 0.45), core);
	ALBEDO = col * 2.6;
	ALPHA = core * 0.55 * alpha_mult;
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = shock_sh
	shock.material_override = smat
	fx_root.add_child(shock)

	# Capa 3: Partículas GPUParticles3D (bola de fuego + brasas + humo oscuro)
	var pts := GPUParticles3D.new()
	pts.amount = int(round(56.0 * escala))
	pts.lifetime = 0.95
	pts.one_shot = true
	pts.explosiveness = 0.95
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.25, 0.0)
	pmat.spread = 180.0
	pmat.initial_velocity_min = 4.5 * escala
	pmat.initial_velocity_max = 13.5 * escala
	pmat.gravity = Vector3.ZERO
	pmat.scale_min = 0.14
	pmat.scale_max = 0.46
	pmat.color = Color(1.0, 0.56, 0.14, 0.96)
	var fire_grad := Gradient.new()
	fire_grad.set_color(0, Color(1.0, 0.92, 0.52, 0.98))
	fire_grad.add_point(0.32, Color(1.0, 0.42, 0.08, 0.92))
	fire_grad.add_point(0.68, Color(0.28, 0.20, 0.18, 0.65))
	fire_grad.set_color(fire_grad.get_point_count() - 1, Color(0.16, 0.16, 0.18, 0.0))
	var fire_tex := GradientTexture1D.new()
	fire_tex.gradient = fire_grad
	pmat.color_ramp = fire_tex
	pts.process_material = pmat
	var qm := SphereMesh.new()
	qm.radius = 0.18
	qm.height = 0.36
	var fbm := StandardMaterial3D.new()
	fbm.vertex_color_use_as_albedo = true
	fbm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fbm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fbm.emission_enabled = true
	fbm.emission = Color(1.0, 0.48, 0.12)
	fbm.emission_energy_multiplier = 2.4
	qm.material = fbm
	pts.draw_pass_1 = qm
	pts.emitting = true
	fx_root.add_child(pts)

	# Capa 3b: Chispas incandescentes de alta velocidad
	var sparks := GPUParticles3D.new()
	sparks.amount = int(round(36.0 * escala))
	sparks.lifetime = 0.65
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	var sp_mat := ParticleProcessMaterial.new()
	sp_mat.particle_flag_align_y = true
	sp_mat.direction = Vector3(0.0, 0.2, 0.0)
	sp_mat.spread = 180.0
	sp_mat.initial_velocity_min = 8.0 * escala
	sp_mat.initial_velocity_max = 18.0 * escala
	sp_mat.gravity = Vector3.ZERO
	sp_mat.scale_min = 0.5
	sp_mat.scale_max = 1.2
	sp_mat.color = Color(1.0, 0.82, 0.35, 1.0)
	sparks.process_material = sp_mat
	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(0.045, 0.24, 0.045)
	var sp_surf := StandardMaterial3D.new()
	sp_surf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_surf.albedo_color = Color(1.0, 0.88, 0.48)
	sp_surf.emission_enabled = true
	sp_surf.emission = Color(1.0, 0.72, 0.22)
	sp_surf.emission_energy_multiplier = 3.8
	sp_mesh.material = sp_surf
	sparks.draw_pass_1 = sp_mesh
	sparks.emitting = true
	fx_root.add_child(sparks)

	# Capa 4: Fragmentos radiales con giro
	for i in range(4):
		var frag := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.14, 0.14) * escala
		frag.mesh = bm
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(0.75, 0.38, 0.22) if i % 2 == 0 else Color(0.26, 0.29, 0.34)
		fmat.metallic = 0.65
		frag.material_override = fmat
		var ang := float(i) * TAU / 4.0 + _rng.randf_range(-0.3, 0.3)
		var dst := Vector3(cos(ang), sin(ang), _rng.randf_range(-0.4, 0.4)) * (3.2 * escala)
		fx_root.add_child(frag)
		var tw_f := fx_root.create_tween()
		tw_f.set_parallel(true)
		tw_f.tween_property(frag, "position", dst, 0.75)
		tw_f.tween_property(frag, "rotation", Vector3(4.0, 6.0, 5.0), 0.75)
		tw_f.tween_property(frag, "scale", Vector3.ONE * 0.05, 0.75)

	var tw := fx_root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "light_energy", 0.0, 0.42)
	tw.tween_property(shock, "scale", Vector3.ONE * 3.8, 0.48)
	tw.tween_method(func(a: float) -> void: smat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.48)
	tw.set_parallel(false)
	tw.tween_interval(0.55)
	tw.tween_callback(fx_root.queue_free)


func _log_evento(sev: String, msg: String, key: String) -> void:
	var bus := get_node_or_null("/root/MissionLogBus")
	if bus != null and bus.has_method("registrar"):
		bus.registrar(sev, msg, key, 2.0, sev == "FALLO")
	elif has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		gs.emitir_alerta(msg, "danger" if sev == "FALLO" else "warning")
