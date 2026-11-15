extends Node3D

## Mission 2: El Lado Oscuro (Cara oculta de la Luna).
## Crosses the lunar terminator from sunlight/Earth line-of-sight into lunar shadow.
## Deploying the Satélite Repetidor in sunlit orbit preserves telemetry (85% signal);
## crossing without a relay triggers a signal blackout (0% / blind flight).

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")
const VFXPoolScript := preload("res://core/VFXPool3D.gd")

const SCENE_NAVE := "res://scenes/nave/NaveJugador.tscn"
const SCENE_HUD := "res://scenes/ui/HUD.tscn"

const GRAVEDAD_LUNAR: float = 1.62
const ZONA_OBJETIVO_X: float = 13.0
const TERMINADOR_X: float = 0.0
const RADIO_ZONA_SEGURA: float = 3.6
const VELOCIDAD_MAX_CON_PATAS: float = 5.0
const VELOCIDAD_MAX_SIN_PATAS: float = 2.5
const INCLINACION_MAX_RAD: float = 0.45
const TIEMPO_ESTABILIZACION: float = 0.5
const CONSUMO_SOMBRA_ENERGIA: float = 1.6
const POSICION_INICIO_NAVE := Vector3(-10.5, 7.6, 0.0)

@onready var superficie_lunar: StaticBody3D = $SuperficieLunar
@onready var sol_lunar: DirectionalLight3D = $SolLunar
@onready var luz_relleno: Light3D = $LuzRelleno
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var fallback_camera: Camera3D = $FallbackCamera

var jugador: Node3D = null
var hud_instance: Node = null
var repetidor_orbital: Node3D = null
var pad_mat: StandardMaterial3D = null
var beacon_mats: Array[StandardMaterial3D] = []
var terminator_mat: StandardMaterial3D = null

var mision_terminada: bool = false
var _altura_piezas_bajas: float = -1.27
var _vel_previa_frame: Vector2 = Vector2.ZERO
var _tiempo_en_suelo_estable: float = 0.0
var _cooldown_impacto: float = 0.0
var _telemetria_sync_timer: float = 0.0
var _pulse_time: float = 0.0
var _apagon_loggeado: bool = false
var _sombra_loggeada: bool = false
var _frio_extremo_loggeado: bool = false


func _ready() -> void:
	VisualFX.apply_world_environment(world_env, "lado_oscuro")
	_inicializar_gamestate()
	_configurar_tierra_cielo()
	_crear_campo_estrellas()
	_construir_terreno_y_zonas()
	_instanciar_jugador()
	_instanciar_hud()
	_configurar_camara_respaldo()

	if not GameState.mision_finalizada.is_connected(_on_mision_finalizada):
		GameState.mision_finalizada.connect(_on_mision_finalizada)

	var tiene_rep := bool(GameState.oscuro_progreso.get("repetidor_equipado", false))
	if tiene_rep:
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"Cara Oculta: pulsa [R] para soltar el Repetidor en órbita iluminada antes de cruzar el terminador (X > 0).",
				"Far Side: press [R] to deploy the Relay in sunlit orbit before crossing the terminator (X > 0)."
			),
			"info"
		)
	else:
		GameState.emitir_alerta(
			GameState.tr_es_en(
				"Sin Repetidor: entrarás en apagón detrás de la Luna. Guía visualmente hacia la baliza al este (X +13).",
				"No Relay: you will hit blackout behind the Moon. Visually guide toward the eastern beacon (X +13)."
			),
			"warning"
		)


func _unhandled_input(event: InputEvent) -> void:
	if mision_terminada:
		return
	if event.is_action_pressed("deploy_relay") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_R):
		attempt_deploy_relay()
		get_viewport().set_input_as_handled()


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "lado_oscuro":
		GameState.configurar_mision("lado_oscuro")

	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_lado_oscuro()
		GameState.preparar_vuelo()
	elif GameState.telemetria.get("decisiones_log", []).is_empty():
		GameState.preparar_vuelo()

	var min_grid_y: int = 0
	for item in GameState.piezas_instaladas:
		if item is Dictionary:
			var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
			min_grid_y = mini(min_grid_y, gp.y)
	_altura_piezas_bajas = float(min_grid_y) * 0.9 - 0.37

	mision_terminada = false
	_tiempo_en_suelo_estable = 0.0
	_cooldown_impacto = 0.0
	_apagon_loggeado = false
	_sombra_loggeada = false
	_frio_extremo_loggeado = false

	GameState.telemetria["iluminacion_solar"] = 1.0
	GameState.telemetria["senal_tierra"] = 100.0
	GameState.luna_progreso["zona_objetivo"] = Vector2(ZONA_OBJETIVO_X, 0.0)
	GameState.luna_progreso["aterrizado"] = false
	GameState.oscuro_progreso["zona_objetivo"] = Vector2(ZONA_OBJETIVO_X, 0.0)
	GameState.oscuro_progreso["repetidor_desplegado"] = false
	GameState.oscuro_progreso["repetidor_en_linea_vista"] = false
	GameState.oscuro_progreso["en_sombra"] = false
	GameState.oscuro_progreso["en_apagon"] = false
	GameState.oscuro_progreso["tiempo_apagon"] = 0.0
	GameState.stats_actualizados.emit()


func _configurar_tierra_cielo() -> void:
	var tierra := get_node_or_null("TierraCielo") as MeshInstance3D
	if tierra == null:
		return
	var pos := tierra.position
	tierra.visible = false
	var res := VisualFX.create_earth_backdrop(self, pos, 4.2, "TierraOrbitalRig")
	var rig := res.get("rig") as Node3D
	if rig != null:
		var planeta := rig.get_node_or_null("Planeta") as MeshInstance3D
		if planeta != null and planeta.material_override is StandardMaterial3D:
			var pmat := planeta.material_override as StandardMaterial3D
			# Keep Earth visibly sunlit from afar even when ship crosses behind lunar shadow
			pmat.emission = Color(0.12, 0.36, 0.78)
			pmat.emission_energy_multiplier = 0.85


func _crear_campo_estrellas() -> void:
	VisualFX.create_spherical_starfield(self, 920, 155.0, 20260208, true)


func _construir_terreno_y_zonas() -> void:
	var terreno := VisualFX.create_terrain_ground(
		superficie_lunar,
		Vector3(120.0, 2.0, 12.0),
		Color(0.18, 0.19, 0.22),
		Color(0.45, 0.47, 0.52),
		0.94,
		"oscuro_regolith"
	)
	if terreno != null and terreno.material_override is ShaderMaterial:
		var tmat := terreno.material_override as ShaderMaterial
		tmat.set_shader_parameter("use_terminator", 1.0)
		tmat.set_shader_parameter("terminator_x", TERMINADOR_X)
		tmat.set_shader_parameter("terminator_softness", 2.8)

	# Pequeñas balizas topográficas sobre el suelo marcando el límite del terminador (sin tabla plana)
	var b_mat := VisualFX.make_textured_pbr(Color(0.95, 0.62, 0.22), 0.35, 0.35, Color(1.0, 0.54, 0.16), 1.15)
	for bz in [-2.6, 2.6]:
		var pylon := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.14
		pm.height = 0.42
		pylon.mesh = pm
		pylon.position = Vector3(TERMINADOR_X, 1.12, bz)
		pylon.material_override = b_mat
		add_child(pylon)

	if luz_relleno != null:
		luz_relleno.light_energy = 0.58
		if luz_relleno is OmniLight3D:
			(luz_relleno as OmniLight3D).omni_range = 75.0

	VisualFX.create_displaced_rocks(superficie_lunar, 24, -36.0, 36.0, ZONA_OBJETIVO_X, 5.4, Color(0.27, 0.29, 0.34), 8041969, true)
	OrbitalDepotScript.spawnear_depositos_en_mision(self, "lado_oscuro")
	var pad_info: Dictionary = VisualFX.create_landing_pad_visual(superficie_lunar, Vector3(ZONA_OBJETIVO_X, 1.06, 0.0), RADIO_ZONA_SEGURA, "PlataformaCaraOculta")
	pad_mat = pad_info.get("pad_mat")
	beacon_mats = pad_info.get("beacon_mats", [])


func _instanciar_jugador() -> void:
	if not ResourceLoader.exists(SCENE_NAVE):
		push_warning("MisionOscuro: No se encontró %s." % SCENE_NAVE)
		return

	var packed := load(SCENE_NAVE) as PackedScene
	if packed == null:
		return

	var inst := packed.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return

	jugador = inst as Node3D
	jugador.position = POSICION_INICIO_NAVE
	if not jugador.is_in_group("jugador"):
		jugador.add_to_group("jugador")

	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		rb.gravity_scale = GRAVEDAD_LUNAR / 9.8
		rb.linear_velocity = Vector3(1.55, -0.05, 0.0)
		rb.angular_velocity = Vector3.ZERO
		rb.axis_lock_linear_z = true
		rb.axis_lock_angular_x = true
		rb.axis_lock_angular_y = true

	add_child(jugador)
	if jugador.has_method("set_camera_framing"):
		jugador.set_camera_framing(Vector3(0.8, -0.4, 19.5), Vector3(0.8, -1.6, 0.0), 50.0)


func _instanciar_hud() -> void:
	if not ResourceLoader.exists(SCENE_HUD):
		return
	var packed := load(SCENE_HUD) as PackedScene
	if packed == null:
		return
	hud_instance = packed.instantiate()
	add_child(hud_instance)


func _configurar_camara_respaldo() -> void:
	if fallback_camera == null:
		return
	var viewport_cam := get_viewport().get_camera_3d()
	if viewport_cam != null and viewport_cam != fallback_camera:
		fallback_camera.current = false
	else:
		fallback_camera.current = true


func attempt_deploy_relay() -> Dictionary:
	if mision_terminada or jugador == null:
		return {"deployed": false, "en_linea_vista": false, "motivo": GameState.tr_es_en("Misión inactiva.", "Mission inactive.")}

	if not bool(GameState.oscuro_progreso.get("repetidor_equipado", false)):
		GameState.emitir_alerta(GameState.tr_es_en("No equipaste un Satélite Repetidor en el Hangar.", "You did not equip a Relay Satellite in Hangar."), "warning")
		return {"deployed": false, "en_linea_vista": false, "motivo": GameState.tr_es_en("Sin repetidor equipado.", "No relay equipped.")}

	if bool(GameState.oscuro_progreso.get("repetidor_desplegado", false)):
		return {"deployed": false, "en_linea_vista": bool(GameState.oscuro_progreso.get("repetidor_en_linea_vista", false)), "motivo": GameState.tr_es_en("Repetidor ya desplegado.", "Relay already deployed.")}

	var altitud := get_altitud()
	var en_vista := jugador.global_position.x <= TERMINADOR_X - 0.5 and altitud >= 2.5

	GameState.oscuro_progreso["repetidor_desplegado"] = true
	GameState.oscuro_progreso["repetidor_en_linea_vista"] = en_vista

	# Desacoplar físicamente satelite_rep de la nave (reduce masa y actualiza CoM)
	if jugador.has_method("desacoplar_submodulo"):
		var detached_rep := [false]
		var rep_body: Variant = jugador.desacoplar_submodulo(func(item: Dictionary) -> bool:
			if detached_rep[0]:
				return false
			if str(item.get("id_pieza", "")) == "satelite_rep":
				detached_rep[0] = true
				return true
			return false
		, Vector3(0.0, 1.4, 0.0))
		if rep_body != null and is_instance_valid(rep_body):
			rep_body.queue_free()

	_crear_repetidor_orbital(jugador.global_position + Vector3(0.0, 1.4, -0.4), en_vista)

	if en_vista:
		GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + 50
		GameState.registrar_decision(GameState.tr_es_en(
			"Satélite Repetidor desplegado en órbita iluminada (X=%.1f m, Alt=%.1f m): enlace con Tierra asegurado (+50 Ciencia).",
			"Relay Satellite deployed in sunlit orbit (X=%.1f m, Alt=%.1f m): Earth telemetry link secured (+50 Science)."
		) % [jugador.global_position.x, altitud])
		GameState.emitir_alerta(GameState.tr_es_en("¡Repetidor en órbita! Enlace garantizado en la cara oculta (+50 Ciencia).", "Relay in orbit! Far side link guaranteed (+50 Science)."), "info")
	else:
		GameState.registrar_decision(GameState.tr_es_en(
			"Satélite Repetidor soltado tarde (X=%.1f m, Alt=%.1f m): sin línea de vista con la Tierra.",
			"Relay Satellite deployed late (X=%.1f m, Alt=%.1f m): no line of sight to Earth."
		) % [jugador.global_position.x, altitud])
		GameState.emitir_alerta(GameState.tr_es_en("Repetidor liberado en sombra/baja altura: no alcanza señal terrestre.", "Relay deployed in shadow/low altitude: Earth link lost."), "warning")

	GameState.stats_actualizados.emit()
	return {"deployed": true, "en_linea_vista": en_vista, "motivo": GameState.tr_es_en("Desplegado", "Deployed")}


func _crear_repetidor_orbital(pos: Vector3, en_vista: bool) -> void:
	if repetidor_orbital != null and is_instance_valid(repetidor_orbital):
		repetidor_orbital.queue_free()

	repetidor_orbital = PartMeshFactoryScript.create_part_visual("satelite_rep")
	repetidor_orbital.name = "RepetidorOrbitalDesplegado"
	repetidor_orbital.position = pos

	var beacon := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	beacon.mesh = sph
	beacon.position = Vector3(0.0, 0.55, 0.0)
	var col := Color(0.25, 0.95, 0.85) if en_vista else Color(1.0, 0.55, 0.25)
	beacon.material_override = PartMeshFactoryScript.make_material(col, 0.1, 0.2, col, 2.2)
	repetidor_orbital.add_child(beacon)

	# Ring antenna pulse wave around deployed relay
	var ring_m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 0.78
	tm.rings = 24
	tm.ring_segments = 8
	ring_m.mesh = tm
	ring_m.material_override = PartMeshFactoryScript.make_material(col, 0.1, 0.2, col, 1.65)
	repetidor_orbital.add_child(ring_m)

	AudioFX.play_ui("deploy")
	add_child(repetidor_orbital)


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	if _cooldown_impacto > 0.0:
		_cooldown_impacto = maxf(0.0, _cooldown_impacto - delta)

	if repetidor_orbital != null and is_instance_valid(repetidor_orbital):
		repetidor_orbital.position.y += sin(_pulse_time * 1.8) * 0.004
		repetidor_orbital.rotate_y(delta * 0.7)

	if mision_terminada or jugador == null:
		return

	_actualizar_iluminacion_y_senal(delta)

	var altitud := get_altitud()
	var vel_actual := _obtener_velocidad_vector2()
	var rapidez := vel_actual.length()
	var limite := _obtener_limite_alunizaje()

	_actualizar_color_pad(rapidez, limite)
	_actualizar_telemetria(altitud, delta)

	if altitud < 6.5 and float(GameState.telemetria.get("combustible", 0.0)) > 0.0:
		var ctrl := jugador.get_node_or_null("ControlVuelo")
		var th := float(ctrl.get("throttle_actual")) if ctrl != null and "throttle_actual" in ctrl else 0.0
		if th > 0.15:
			VFXPoolScript.emit_regolith_dust(self, Vector3(jugador.global_position.x, 1.08, 0.0), th, altitud)

	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		var tocando_suelo := altitud <= 0.16 or rb.get_contact_count() > 0

		if tocando_suelo:
			var vel_impacto := maxf(_vel_previa_frame.length(), rapidez)
			if _cooldown_impacto <= 0.0 and vel_impacto > limite:
				_cooldown_impacto = 0.65
				_tiempo_en_suelo_estable = 0.0
				_procesar_impacto_duro(vel_impacto, limite)
			elif rapidez < 0.45 and altitud <= 0.25:
				var tilt := absf(wrapf(rb.rotation.z, -PI, PI))
				if tilt > INCLINACION_MAX_RAD:
					_procesar_volcadura(tilt)
				else:
					_tiempo_en_suelo_estable += delta
					if _tiempo_en_suelo_estable >= TIEMPO_ESTABILIZACION:
						_completar_alunizaje(vel_impacto)
			else:
				_tiempo_en_suelo_estable = 0.0
		else:
			_tiempo_en_suelo_estable = 0.0

		_vel_previa_frame = vel_actual


func _actualizar_iluminacion_y_senal(delta: float) -> void:
	var pos_x := jugador.global_position.x
	var iluminacion := clampf(1.0 - (pos_x - (TERMINADOR_X - 1.5)) / 3.0, 0.0, 1.0)
	var en_sombra := pos_x > TERMINADOR_X
	var rep_ok := bool(GameState.oscuro_progreso.get("repetidor_en_linea_vista", false))

	GameState.telemetria["iluminacion_solar"] = iluminacion
	GameState.oscuro_progreso["en_sombra"] = en_sombra

	if sol_lunar != null:
		sol_lunar.light_energy = 0.08 + 1.82 * iluminacion
	if luz_relleno != null:
		luz_relleno.light_energy = 0.14 + 0.18 * iluminacion
	if world_env != null and world_env.environment != null:
		world_env.environment.ambient_light_energy = 0.18 + 0.34 * iluminacion

	if en_sombra:
		if not _sombra_loggeada:
			_sombra_loggeada = true
			GameState.registrar_decision(GameState.tr_es_en(
				"Entrada en zona de sombra lunar (X=%.1f m): paneles solares sin generación.",
				"Entered lunar shadow zone (X=%.1f m): solar panels offline."
			) % pos_x)

		# Drenaje eléctrico por calefacción y aviónica nocturna criogénica (< -60°C)
		var temp_now := maxf(-110.0, float(GameState.telemetria.get("temperatura", 20.0)) - 18.0 * delta)
		GameState.telemetria["temperatura"] = temp_now
		var frio_extremo := temp_now < -60.0
		GameState.oscuro_progreso["frio_extremo_activo"] = frio_extremo
		var consumo_mult := 2.2 if frio_extremo else 1.0
		var eng: float = float(GameState.telemetria.get("energia", 0.0))
		GameState.telemetria["energia"] = maxf(0.0, eng - CONSUMO_SOMBRA_ENERGIA * consumo_mult * delta)
		if frio_extremo and not _frio_extremo_loggeado:
			_frio_extremo_loggeado = true
			GameState.emitir_alerta(
				GameState.tr_es_en(
					"¡Frío criogénico (< -60°C)! Calefacción térmica consumiendo batería al 220%.",
					"Cryogenic cold (< -60°C)! Thermal heaters drawing 220% battery."
				),
				"warning"
			)
			GameState.registrar_decision(
				GameState.tr_es_en(
					"Eclipse lunar extremo (%.0f°C): activada calefacción criogénica de respaldo.",
					"Deep lunar eclipse (%.0f°C): backup cryogenic heaters active."
				) % temp_now
			)

		if rep_ok:
			GameState.telemetria["senal_tierra"] = 85.0
			GameState.oscuro_progreso["en_apagon"] = false
		else:
			GameState.telemetria["senal_tierra"] = 0.0
			GameState.oscuro_progreso["en_apagon"] = true
			GameState.oscuro_progreso["tiempo_apagon"] = float(GameState.oscuro_progreso.get("tiempo_apagon", 0.0)) + delta
			if not _apagon_loggeado:
				_apagon_loggeado = true
				GameState.registrar_decision(GameState.tr_es_en(
					"Apagón en cara oculta (0% señal): telemetría y guía perdidas por falta de repetidor orbital.",
					"Far-side blackout (0% signal): telemetry and guidance lost without orbital relay."
				))
				GameState.emitir_alerta(GameState.tr_es_en("¡SEÑAL PERDIDA! Vuelo a ciegas en cara oculta.", "SIGNAL LOST! Flying blind on far side."), "danger")
	else:
		GameState.telemetria["senal_tierra"] = 100.0
		var temp_sun := minf(20.0, float(GameState.telemetria.get("temperatura", 20.0)) + 10.0 * delta)
		GameState.telemetria["temperatura"] = temp_sun
		GameState.oscuro_progreso["frio_extremo_activo"] = temp_sun < -60.0
		GameState.oscuro_progreso["en_apagon"] = false


func _actualizar_color_pad(rapidez: float, limite: float) -> void:
	var col := Color(0.25, 0.95, 0.78)
	if rapidez > limite:
		col = Color(1.0, 0.32, 0.24)
	elif rapidez > limite * 0.75:
		col = Color(1.0, 0.76, 0.22)

	var energy := 1.5 + 0.65 * sin(_pulse_time * 4.0)
	for b_mat in beacon_mats:
		b_mat.albedo_color = col
		b_mat.emission = col
		b_mat.emission_energy_multiplier = energy


func _actualizar_telemetria(altitud: float, delta: float) -> void:
	var objetivo := get_landing_zone_position()
	var delta_vec := Vector2(objetivo.x - jugador.global_position.x, objetivo.y - jugador.global_position.y)
	GameState.telemetria["altitud"] = altitud
	GameState.luna_progreso["distancia_zona"] = delta_vec.length()
	GameState.oscuro_progreso["distancia_zona"] = delta_vec.length()
	if delta_vec.length() > 0.01:
		var dir_norm := delta_vec.normalized()
		GameState.luna_progreso["zona_direccion"] = dir_norm
		GameState.oscuro_progreso["zona_direccion"] = dir_norm

	_telemetria_sync_timer += delta
	if _telemetria_sync_timer >= 0.1:
		_telemetria_sync_timer = 0.0
		GameState.stats_actualizados.emit()


func get_landing_zone_position() -> Vector3:
	return Vector3(ZONA_OBJETIVO_X, 0.0, 0.0)


func get_altitud() -> float:
	if jugador == null:
		return 0.0
	return maxf(0.0, jugador.global_position.y + _altura_piezas_bajas)


func _obtener_velocidad_vector2() -> Vector2:
	if jugador is RigidBody3D:
		var v := (jugador as RigidBody3D).linear_velocity
		return Vector2(v.x, v.y)
	return Vector2.ZERO


func _obtener_limite_alunizaje() -> float:
	var tiene_patas: bool = bool(GameState.luna_progreso.get("patas_equipadas", false))
	var patas_ok: bool = bool(GameState.luna_progreso.get("patas_intactas", false))
	return VELOCIDAD_MAX_CON_PATAS if (tiene_patas and patas_ok) else VELOCIDAD_MAX_SIN_PATAS


func attempt_landing_check(override_speed: float = -1.0) -> Dictionary:
	if mision_terminada or jugador == null:
		return {"attempted": false, "success": false}

	var limite := _obtener_limite_alunizaje()
	var speed := override_speed if override_speed >= 0.0 else _obtener_velocidad_vector2().length()
	var tilt := absf(wrapf(jugador.rotation.z, -PI, PI))

	if speed > limite:
		_procesar_impacto_duro(speed, limite)
		return {"attempted": true, "success": false, "speed": speed, "limite": limite}

	if tilt > INCLINACION_MAX_RAD:
		_procesar_volcadura(tilt)
		return {"attempted": true, "success": false, "speed": speed, "limite": limite}

	_completar_alunizaje(speed)
	return {"attempted": true, "success": true, "speed": speed, "limite": limite}


func _procesar_impacto_duro(vel_impacto: float, limite: float) -> void:
	GameState.luna_progreso["velocidad_impacto_final"] = vel_impacto
	var sistema_danos := jugador.get_node_or_null("SistemaDanos")
	if sistema_danos != null and sistema_danos.has_method("evaluar_impacto"):
		var res: Dictionary = sistema_danos.evaluar_impacto(vel_impacto, GameState.tr_es_en("Impacto en cara oculta", "Far-side impact"))
		if not bool(res.get("destruida", false)) and jugador is RigidBody3D:
			var rb := jugador as RigidBody3D
			rb.linear_velocity = Vector3(rb.linear_velocity.x * 0.4, 1.35, 0.0)
	else:
		GameState.registrar_decision(GameState.tr_es_en("Impacto en cara oculta a %.2f m/s superó %.2f m/s.", "Far-side impact at %.2f m/s exceeded %.2f m/s.") % [vel_impacto, limite])
		GameState.finalizar_mision(false, {"motivo": GameState.tr_es_en("Aterrizaje brusco en cara oculta (%.2f m/s).", "Hard far-side landing (%.2f m/s).") % vel_impacto})


func _procesar_volcadura(tilt_rad: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	var grados := rad_to_deg(tilt_rad)
	GameState.registrar_decision(GameState.tr_es_en("La nave volcó en la cara oculta (%.0f°).", "Spacecraft tipped over on far side (%.0f°).") % grados)
	GameState.emitir_alerta(GameState.tr_es_en("¡Nave volcada en la cara oculta (%.0f°)!", "Spacecraft tipped over on far side (%.0f°)!") % grados, "danger")
	GameState.finalizar_mision(false, {
		"motivo": GameState.tr_es_en("Nave volcada en cara oculta con %.0f° de inclinación.", "Spacecraft tipped over on far side at %.0f° tilt.") % grados,
		"velocidad_impacto": _obtener_velocidad_vector2().length()
	})


func _completar_alunizaje(vel_impacto: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	GameState.luna_progreso["aterrizado"] = true
	GameState.luna_progreso["velocidad_impacto_final"] = vel_impacto

	var en_plataforma := absf(jugador.global_position.x - ZONA_OBJETIVO_X) <= RADIO_ZONA_SEGURA
	var patas_ok := bool(GameState.luna_progreso.get("patas_intactas", false))
	var rep_ok := bool(GameState.oscuro_progreso.get("repetidor_en_linea_vista", false))
	var tiempo_apagon := float(GameState.oscuro_progreso.get("tiempo_apagon", 0.0))

	var ciencia_base := 120
	var bonus_pad := 40 if en_plataforma else 0
	var bonus_patas := 20 if patas_ok else 0
	var total_ciencia := ciencia_base + bonus_pad + bonus_patas
	GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + total_ciencia

	var zona_txt := GameState.tr_es_en("en la Baliza de la Cara Oculta", "on the Far Side Beacon") if en_plataforma else GameState.tr_es_en("fuera de la baliza (terreno oscuro)", "off-beacon (dark regolith)")
	var rep_txt := GameState.tr_es_en("con enlace de repetidor", "with relay link") if rep_ok else GameState.tr_es_en("a ciegas (%.1fs en apagón)", "blind (%.1fs blackout)") % tiempo_apagon
	GameState.registrar_decision(
		GameState.tr_es_en("Misión Cara Oculta completada %s a %.2f m/s %s (+%d Ciencia).", "Far Side Mission completed %s at %.2f m/s %s (+%d Science).") % [zona_txt, vel_impacto, rep_txt, total_ciencia]
	)
	GameState.emitir_alerta(GameState.tr_es_en("¡Cara oculta alcanzada con éxito!", "Far side reached successfully!"), "info")
	GameState.finalizar_mision(true, {
		"motivo": GameState.tr_es_en("Descenso exitoso %s a %.2f m/s (%s).", "Successful touchdown %s at %.2f m/s (%s).") % [zona_txt, vel_impacto, rep_txt],
		"en_plataforma": en_plataforma,
		"patas_intactas": patas_ok,
		"repetidor_en_linea_vista": rep_ok,
		"tiempo_apagon": tiempo_apagon,
		"velocidad_alunizaje": vel_impacto
	})


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if mision_terminada or nave == null:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": false}
	var alt := get_altitud()
	if bool(GameState.oscuro_progreso.get("repetidor_equipado", false)) and not bool(GameState.oscuro_progreso.get("repetidor_desplegado", false)):
		if nave.global_position.x <= TERMINADOR_X - 0.5 and alt >= 2.5:
			attempt_deploy_relay()
	var err_x := ZONA_OBJETIVO_X - nave.global_position.x
	if alt <= 0.25 and absf(err_x) < 2.0 and nave.linear_velocity.length() < 1.2:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": true}
	var vx := clampf(err_x * 0.55, -2.5, 2.5)
	var vy := 0.0
	if absf(err_x) > 3.0:
		vy = clampf((9.0 - alt) * 0.65, -1.6, 2.0)
	elif alt <= 3.0:
		vy = -clampf(0.35 + alt * 0.35, 0.4, 1.45)
	else:
		vy = -clampf(0.55 + alt * 0.18, 0.7, 2.4)
	return ControlVueloScript.calcular_autopiloto_velocidad(nave, Vector2(vx, vy), 0.0, alt <= 2.4, false, GRAVEDAD_LUNAR * 0.45)


func _on_mision_finalizada(exito: bool, resumen: Dictionary) -> void:
	mision_terminada = true
	if hud_instance != null and hud_instance.has_method("mostrar_banner_resultado"):
		hud_instance.mostrar_banner_resultado(exito, str(resumen.get("motivo", "")))
	if not is_inside_tree():
		return
	var delay := 0.25 if DisplayServer.get_name() == "headless" else 1.2
	var timer := get_tree().create_timer(delay)
	await timer.timeout
	if not is_inside_tree():
		return
	if ResourceLoader.exists(GameState.SCENE_REPORTE):
		AudioFX.transition_to_scene(GameState.SCENE_REPORTE)
