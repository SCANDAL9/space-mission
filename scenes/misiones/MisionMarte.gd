extends Node3D

## Mission 4: Descenso en Marte (Atmósfera y Latencia).
## Simulates Martian gravity (3.71 m/s^2), progressive atmospheric density,
## lateral wind turbulence (mitigated by Computadora de Vuelo), entry friction heating
## (mitigated by Escudo Térmico), deployable supersonic parachute ([P] / Circle),
## and real Earth-Mars command latency handled in ControlVuelo.gd.

const PartMeshFactoryScript := preload("res://assets/PartMeshFactory.gd")
const ControlVueloScript := preload("res://scenes/nave/ControlVuelo.gd")
const VisualFX := preload("res://assets/VisualFXLibrary.gd")
const OrbitalDepotScript := preload("res://core/OrbitalDepotManager.gd")
const VFXPoolScript := preload("res://core/VFXPool3D.gd")

const SCENE_NAVE := "res://scenes/nave/NaveJugador.tscn"
const SCENE_HUD := "res://scenes/ui/HUD.tscn"

const GRAVEDAD_MARTE: float = 3.71
const ALTITUD_ATMOSFERA_TOPE: float = 24.0
const RADIO_ZONA_SEGURA: float = 3.8
const VELOCIDAD_MAX_CON_PATAS: float = 5.0
const VELOCIDAD_MAX_SIN_PATAS: float = 2.5
const INCLINACION_MAX_RAD: float = 0.45
const TIEMPO_ESTABILIZACION: float = 0.45
const TEMP_CRITICA_MARTE: float = 1000.0
const POSICION_INICIO_NAVE := Vector3(-6.2, 22.0, 0.0)

@onready var superficie_marte: StaticBody3D = $SuperficieMarte
@onready var fallback_camera: Camera3D = $FallbackCamera

var jugador: Node3D = null
var hud_instance: Node = null
var pad_mat: StandardMaterial3D = null
var beacon_mats: Array[StandardMaterial3D] = []
var paracaidas_visual: Node3D = null

var mision_terminada: bool = false
var _altura_piezas_bajas: float = -1.27
var _vel_previa_frame: Vector2 = Vector2.ZERO
var _tiempo_en_suelo_estable: float = 0.0
var _cooldown_impacto: float = 0.0
var _telemetria_sync_timer: float = 0.0
var _pulse_time: float = 0.0
var _aviso_paracaidas_enviado: bool = false
var _aviso_calor_enviado: bool = false
var _tiempo_sobre_critica: float = 0.0
var _paracaidas_etapa: String = "none"


func _ready() -> void:
	VisualFX.apply_world_environment(get_node_or_null("WorldEnvironment") as WorldEnvironment, "marte")
	_esculpir_fobos_visual()
	_inicializar_gamestate()
	_crear_campo_polvo_y_estrellas()
	_construir_terreno_y_pad()
	_instanciar_jugador()
	_crear_visual_paracaidas()
	_instanciar_hud()
	_configurar_camara_respaldo()

	if not GameState.mision_finalizada.is_connected(_on_mision_finalizada):
		GameState.mision_finalizada.connect(_on_mision_finalizada)

	var lag: float = float(GameState.marte_progreso.get("latencia_seg", 1.5))
	var limite := _obtener_limite_aterrizaje()
	GameState.emitir_alerta(
		GameState.tr_es_en(
			"Entrada en Marte (3.71 m/s², lag %.1fs): Despliega paracaídas [P / ○] y aterriza a < %.1f m/s.",
			"Mars Entry (3.71 m/s², %.1fs lag): Deploy chute [P / ○] and touch down under %.1f m/s."
		) % [lag, limite],
		"info"
	)


func _inicializar_gamestate() -> void:
	if GameState.mision_actual != "marte":
		GameState.configurar_mision("marte")

	if GameState.piezas_instaladas.is_empty():
		GameState.cargar_preset_marte()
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
	_aviso_paracaidas_enviado = false
	_aviso_calor_enviado = false
	_tiempo_sobre_critica = 0.0
	_paracaidas_etapa = "none"
	GameState.luna_progreso["zona_objetivo"] = Vector2.ZERO
	GameState.luna_progreso["aterrizado"] = false
	GameState.marte_progreso["paracaidas_desplegado"] = false
	GameState.marte_progreso["paracaidas_etapa"] = "none"
	GameState.marte_progreso["despliegue_pendiente"] = false
	GameState.marte_progreso["despliegue_timer"] = 0.0
	GameState.marte_progreso["aterrizado"] = false
	GameState.marte_progreso["temp_pico"] = 20.0
	GameState.stats_actualizados.emit()


func _esculpir_fobos_visual() -> void:
	var fobos := get_node_or_null("FobosCielo") as MeshInstance3D
	if fobos == null:
		return
	fobos.mesh = VisualFX.create_cratered_moonlet_mesh(2.5, 1877)
	fobos.material_override = VisualFX.make_textured_pbr(Color(0.44, 0.35, 0.30), 0.06, 0.94, Color(0.08, 0.04, 0.03), 0.08, "phobos_regolith", 0.26, 2.6, 0.62, Vector3(2.4, 2.4, 2.4), true)


func _crear_campo_polvo_y_estrellas() -> void:
	# Alta atmósfera y estrellas tenues sobre el cielo marciano (con neblina exponencial y degradado de horizonte)
	VisualFX.create_spherical_starfield(self, 440, 155.0, 20210218, false)
	VisualFX.create_mars_horizon_haze(self)


func _construir_terreno_y_pad() -> void:
	VisualFX.create_terrain_ground(
		superficie_marte,
		Vector3(96.0, 2.0, 14.0),
		Color(0.42, 0.16, 0.08),
		Color(0.75, 0.35, 0.17),
		0.92,
		"mars_terrain"
	)
	VisualFX.create_displaced_rocks(superficie_marte, 22, -36.0, 36.0, 0.0, 5.2, Color(0.45, 0.18, 0.10), 19760720, true)
	OrbitalDepotScript.spawnear_depositos_en_mision(self, "marte")
	var pad_info: Dictionary = VisualFX.create_landing_pad_visual(superficie_marte, Vector3(0.0, 1.05, 0.0), RADIO_ZONA_SEGURA, "PlataformaJezero")
	pad_mat = pad_info.get("pad_mat")
	beacon_mats = pad_info.get("beacon_mats", [])


func _instanciar_jugador() -> void:
	if not ResourceLoader.exists(SCENE_NAVE):
		push_warning("MisionMarte: No se encontró %s." % SCENE_NAVE)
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
		rb.gravity_scale = GRAVEDAD_MARTE / 9.8
		rb.linear_velocity = Vector3(1.85, -1.65, 0.0)
		rb.angular_velocity = Vector3.ZERO
		rb.axis_lock_linear_z = true
		rb.axis_lock_angular_x = true
		rb.axis_lock_angular_y = true

	add_child(jugador)
	if jugador.has_method("set_camera_framing"):
		jugador.set_camera_framing(Vector3(0.0, -0.4, 20.0), Vector3(0.0, -1.8, 0.0), 50.0)


func _crear_visual_paracaidas() -> void:
	if jugador == null:
		return
	var anchor := Vector3(0.0, 1.2, 0.0)
	for item in GameState.piezas_instaladas:
		if item is Dictionary and str(item.get("id_pieza", "")) in ["paracaidas", "paracaidas_supersonico", "paracaidas_principal", "paracaidas_drogue"]:
			var gp: Vector2i = item.get("grid_pos", Vector2i.ZERO)
			anchor = Vector3(float(gp.x) * 0.9, float(gp.y) * 0.9 + 0.38, 0.0)
			break

	paracaidas_visual = Node3D.new()
	paracaidas_visual.name = "ParacaidasVisual"
	paracaidas_visual.position = anchor
	paracaidas_visual.visible = false
	paracaidas_visual.scale = Vector3.ONE

	var domo := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 1.68
	cone.bottom_radius = 0.62
	cone.height = 0.72
	domo.mesh = cone
	domo.position = Vector3(0.0, 1.56, 0.0)
	domo.material_override = VisualFX.make_textured_pbr(Color(0.96, 0.44, 0.14), 0.1, 0.72, Color(0.45, 0.16, 0.04), 0.14, "chute_ripstop", 0.3, 1.6, 0.25, Vector3(4.0, 2.0, 4.0))
	paracaidas_visual.add_child(domo)

	var banda := MeshInstance3D.new()
	var banda_cyl := CylinderMesh.new()
	banda_cyl.top_radius = 1.74
	banda_cyl.bottom_radius = 1.32
	banda_cyl.height = 0.22
	banda.mesh = banda_cyl
	banda.position = Vector3(0.0, 1.82, 0.0)
	banda.material_override = VisualFX.make_ceramic_material(Color(0.96, 0.96, 0.98))
	paracaidas_visual.add_child(banda)

	# 4 articulated risers fanned cleanly from ship slot harness to the canopy skirt
	var cuerda_mat := PartMeshFactoryScript.make_material(Color(0.88, 0.90, 0.94), 0.3, 0.45)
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
		paracaidas_visual.add_child(cuerda)

	jugador.add_child(paracaidas_visual)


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


func _unhandled_input(event: InputEvent) -> void:
	if mision_terminada:
		return
	var pulsar_despliegue: bool = false
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_P:
			pulsar_despliegue = true
	elif event is InputEventJoypadButton and event.pressed:
		if (event as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			pulsar_despliegue = true

	if pulsar_despliegue:
		attempt_deploy_parachute(false)


func attempt_deploy_parachute(immediate: bool = false) -> Dictionary:
	if mision_terminada:
		return {"deployed": false, "pending": false, "motivo": GameState.tr_es_en("Misión finalizada.", "Mission ended.")}
	if not bool(GameState.marte_progreso.get("tiene_paracaidas", false)):
		GameState.emitir_alerta(GameState.tr_es_en("No hay Paracaídas Supersónico equipado en esta nave.", "No Supersonic Parachute equipped on this ship."), "danger")
		return {"deployed": false, "pending": false, "motivo": GameState.tr_es_en("Sin paracaídas equipado.", "No parachute equipped.")}
	if _paracaidas_etapa == "main":
		return {"deployed": true, "pending": false, "etapa": "main", "motivo": GameState.tr_es_en("Paracaídas ya desplegado.", "Parachute already deployed.")}

	if immediate:
		_activar_paracaidas_ahora(true)
		return {"deployed": true, "pending": false, "etapa": _paracaidas_etapa, "motivo": GameState.tr_es_en("Paracaídas desplegado.", "Parachute deployed.")}

	if not bool(GameState.marte_progreso.get("despliegue_pendiente", false)):
		var retardo: float = float(GameState.marte_progreso.get("latencia_seg", 1.5)) * 0.5
		GameState.marte_progreso["despliegue_pendiente"] = true
		GameState.marte_progreso["despliegue_timer"] = retardo
		GameState.emitir_alerta(GameState.tr_es_en("Señal de paracaídas enviada (llegada en %.2fs)...", "Parachute signal sent (arrival in %.2fs)...") % retardo, "info")
	return {"deployed": false, "pending": true, "motivo": GameState.tr_es_en("Despliegue en tránsito Tierra-Marte.", "Deploy signal in Earth-Mars transit.")}


func _activar_paracaidas_ahora(force_main: bool = false) -> void:
	var alt := get_altitud()
	var etapa := "main" if (force_main or alt <= 8.5 or _paracaidas_etapa == "drogue") else "drogue"
	_paracaidas_etapa = etapa
	GameState.marte_progreso["despliegue_pendiente"] = false
	GameState.marte_progreso["despliegue_timer"] = 0.0
	GameState.marte_progreso["paracaidas_desplegado"] = true
	GameState.marte_progreso["paracaidas_etapa"] = etapa
	if paracaidas_visual != null:
		paracaidas_visual.visible = true
		paracaidas_visual.scale = Vector3(0.15, 0.25, 0.15)
		var target_scale := Vector3.ONE if etapa == "main" else Vector3(0.56, 0.72, 0.56)
		var tw := create_tween()
		tw.tween_property(paracaidas_visual, "scale", target_scale, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if jugador != null and jugador.has_method("set_camera_framing"):
		jugador.set_camera_framing(Vector3(0.0, 0.9, 23.8), Vector3(0.0, 0.3, 0.0), 54.0)
	if has_node("/root/AudioFX"):
		get_node("/root/AudioFX").play_fx("chute_snap", -1.5 if etapa == "drogue" else 0.0)

	if etapa == "drogue":
		GameState.registrar_decision(
			GameState.tr_es_en(
				"Paracaídas Drogue abierto a %.1f m de altitud: estabilizando descenso antes de canopia principal.",
				"Drogue chute deployed at %.1f m altitude: stabilizing descent prior to main canopy."
			) % alt
		)
		GameState.emitir_alerta(GameState.tr_es_en("¡Drogue desplegado! Canopia principal armada a <= 8.5 m.", "Drogue chute out! Main canopy armed below 8.5 m."), "info")
	else:
		GameState.registrar_decision(
			GameState.tr_es_en(
				"Paracaídas Principal desplegado a %.1f m de altitud: frenado aerodinámico completo activo.",
				"Main Parachute deployed at %.1f m altitude: full aerodynamic braking active."
			) % alt
		)
		GameState.emitir_alerta(GameState.tr_es_en("¡Canopia principal abierta! Frenado máximo activo.", "Main canopy deployed! Full atmospheric drag active."), "info")
	GameState.stats_actualizados.emit()


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	if paracaidas_visual != null and paracaidas_visual.visible:
		paracaidas_visual.rotation_degrees.z = sin(_pulse_time * 3.1) * 3.4
	if _cooldown_impacto > 0.0:
		_cooldown_impacto = maxf(0.0, _cooldown_impacto - delta)

	if mision_terminada or jugador == null:
		return

	if bool(GameState.marte_progreso.get("despliegue_pendiente", false)):
		var t_rest: float = float(GameState.marte_progreso.get("despliegue_timer", 0.0)) - delta
		if t_rest <= 0.0:
			_activar_paracaidas_ahora()
		else:
			GameState.marte_progreso["despliegue_timer"] = t_rest

	var altitud := get_altitud()
	if _paracaidas_etapa == "drogue" and altitud <= 8.5:
		_activar_paracaidas_ahora(true)
	var densidad_atm := clampf((ALTITUD_ATMOSFERA_TOPE - altitud) / ALTITUD_ATMOSFERA_TOPE, 0.0, 1.0)
	GameState.marte_progreso["densidad_atm"] = densidad_atm

	if altitud <= 16.0 and not _aviso_paracaidas_enviado and bool(GameState.marte_progreso.get("tiene_paracaidas", false)) and not bool(GameState.marte_progreso.get("paracaidas_desplegado", false)):
		_aviso_paracaidas_enviado = true
		GameState.emitir_alerta(GameState.tr_es_en("Atmósfera densa: ¡Pulsa [P] o [○] para abrir el paracaídas!", "Dense atmosphere: Press [P] or [○] to open parachute!"), "warning")

	var vel_actual := _obtener_velocidad_vector2()
	var rapidez := vel_actual.length()
	var limite := _obtener_limite_aterrizaje()

	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		_aplicar_fuerzas_atmosfericas(rb, altitud, densidad_atm, vel_actual, delta)
		_actualizar_calor_atmosferico(rapidez, densidad_atm, delta)

	_actualizar_color_pad(rapidez, limite)
	_actualizar_telemetria(altitud, delta)

	if altitud < 6.8 and float(GameState.telemetria.get("combustible", 0.0)) > 0.0:
		var ctrl := jugador.get_node_or_null("ControlVuelo")
		var th := float(ctrl.get("throttle_actual")) if ctrl != null and "throttle_actual" in ctrl else 0.0
		if th > 0.15:
			VFXPoolScript.emit_regolith_dust(self, Vector3(jugador.global_position.x, 1.08, 0.0), th, altitud)

	if mision_terminada:
		return

	if jugador is RigidBody3D:
		var rb := jugador as RigidBody3D
		var tocando_suelo := altitud <= 0.16 or rb.get_contact_count() > 0

		if tocando_suelo:
			var vel_impacto := maxf(_vel_previa_frame.length(), rapidez)
			if _cooldown_impacto <= 0.0 and vel_impacto > limite:
				_cooldown_impacto = 0.65
				_tiempo_en_suelo_estable = 0.0
				_procesar_impacto_duro(vel_impacto, limite)
			elif rapidez < 0.85 and altitud <= 0.25:
				var tilt := absf(wrapf(rb.rotation.z, -PI, PI))
				if tilt > INCLINACION_MAX_RAD:
					_procesar_volcadura(tilt)
				else:
					_tiempo_en_suelo_estable += delta
					if _tiempo_en_suelo_estable >= TIEMPO_ESTABILIZACION:
						_completar_aterrizaje_marte(vel_impacto)
			else:
				_tiempo_en_suelo_estable = 0.0
		else:
			_tiempo_en_suelo_estable = 0.0

		_vel_previa_frame = vel_actual


func _aplicar_fuerzas_atmosfericas(rb: RigidBody3D, altitud: float, densidad: float, vel: Vector2, _delta: float) -> void:
	# Turbulencia lateral y ráfagas de viento en capa media (reducida por Computadora de Vuelo)
	var turb_factor: float = 0.0
	if altitud > 1.8 and altitud < ALTITUD_ATMOSFERA_TOPE - 1.0:
		var est := float(GameState.marte_progreso.get("estabilizacion_avionica", 0.0))
		var onda := sin(_pulse_time * 1.45) * 0.65 + cos(_pulse_time * 2.7) * 0.35
		var rafaga := maxf(0.0, sin(_pulse_time * 0.85)) * 0.65
		turb_factor = (onda + rafaga) * densidad * (1.0 - est) * 1.45
		rb.apply_central_force(Vector3(turb_factor * rb.mass, 0.0, 0.0))
	GameState.marte_progreso["turbulencia_actual"] = turb_factor

	# Arrastre aerodinámico progresivo (drogue -> main)
	var para_abierto := bool(GameState.marte_progreso.get("paracaidas_desplegado", false))
	if para_abierto and densidad > 0.05:
		var frenado := float(GameState.marte_progreso.get("frenado_aero_total", 18.0))
		var escala_etapa := 0.48 if _paracaidas_etapa == "drogue" else 1.05
		var coeff_v: float = (frenado / 18.0) * 1.55 * escala_etapa * clampf(densidad, 0.3, 1.0)
		var drag_force := Vector3(-vel.x * coeff_v * 0.9 * rb.mass, -vel.y * coeff_v * rb.mass, 0.0)
		rb.apply_central_force(drag_force)

		# Auto-adrizamiento suave pendular bajo la canopia
		var torque_pendulo := (-rb.rotation.z * 4.8 - rb.angular_velocity.z * 2.0) * rb.mass
		rb.apply_torque(Vector3(0.0, 0.0, torque_pendulo))
	elif densidad > 0.1:
		# Arrastre atmosférico ligero del casco sin paracaídas
		rb.apply_central_force(Vector3(-vel.x * 0.14 * densidad * rb.mass, -vel.y * 0.09 * densidad * rb.mass, 0.0))


func _actualizar_calor_atmosferico(rapidez: float, densidad: float, delta: float) -> void:
	var temp := float(GameState.telemetria.get("temperatura", 20.0))
	var tiene_escudo := bool(GameState.marte_progreso.get("tiene_escudo", false))
	var tilt := absf(wrapf(jugador.rotation.z, -PI, PI)) if jugador != null else 0.0
	var escudo_alineado := tiene_escudo and tilt <= 0.72
	GameState.marte_progreso["escudo_alineado"] = escudo_alineado
	var factor_escudo := 0.25 if escudo_alineado else (0.72 if tiene_escudo else 1.0)

	if rapidez > 4.2 and densidad > 0.1:
		var exceso := rapidez - 4.2
		var tasa_calor := densidad * (exceso * exceso) * 14.0 * factor_escudo
		temp += tasa_calor * delta
		if jugador != null:
			var vel_dir := _obtener_velocidad_vector2().normalized()
			VFXPoolScript.emit_reentry_plasma(self, jugador.global_position + Vector3(0.0, -0.7, 0.0), temp, Vector3(vel_dir.x, vel_dir.y, 0.0))
	else:
		temp = maxf(18.0, temp - 35.0 * delta)

	GameState.telemetria["temperatura"] = temp
	if temp > float(GameState.marte_progreso.get("temp_pico", 20.0)):
		GameState.marte_progreso["temp_pico"] = temp

	if temp >= 720.0 and not _aviso_calor_enviado:
		_aviso_calor_enviado = true
		GameState.emitir_alerta(GameState.tr_es_en("¡Fricción atmosférica elevada (%.0f°C)! Frena o despliega el paracaídas.", "High entry friction (%.0f°C)! Brake or deploy parachute.") % temp, "warning")

	if temp >= TEMP_CRITICA_MARTE:
		_tiempo_sobre_critica += delta
		if _tiempo_sobre_critica >= 0.85 and not mision_terminada:
			mision_terminada = true
			GameState.registrar_decision(
				GameState.tr_es_en(
					"Fallo térmico en entrada marciana (%.0f°C > 1000°C): faltó Escudo Térmico o frenado a tiempo.",
					"Thermal failure during Mars entry (%.0f°C > 1000°C): missing Heat Shield or timely braking."
				) % temp
			)
			GameState.emitir_alerta(GameState.tr_es_en("¡FALLO CRÍTICO! Casco fundido en entrada atmosférica.", "CRITICAL FAILURE! Hull melted during atmospheric entry."), "danger")
			GameState.finalizar_mision(false, {
				"motivo": GameState.tr_es_en("Sobrecalentamiento por fricción atmosférica (%.0f°C).", "Atmospheric friction overheating (%.0f°C).") % temp,
				"temp_pico": GameState.marte_progreso.get("temp_pico", temp),
				"paracaidas_desplegado": GameState.marte_progreso.get("paracaidas_desplegado", false),
				"latencia_seg": GameState.marte_progreso.get("latencia_seg", 1.5)
			})
	else:
		_tiempo_sobre_critica = maxf(0.0, _tiempo_sobre_critica - delta)


func _actualizar_color_pad(rapidez: float, limite: float) -> void:
	var col := Color(0.2, 0.95, 0.72)
	if rapidez > limite:
		col = Color(1.0, 0.32, 0.24)
	elif rapidez > limite * 0.75:
		col = Color(1.0, 0.76, 0.22)

	var energy := 1.2 + 0.5 * sin(_pulse_time * 4.0)
	for b_mat in beacon_mats:
		b_mat.albedo_color = col
		b_mat.emission = col
		b_mat.emission_energy_multiplier = energy


func _actualizar_telemetria(altitud: float, delta: float) -> void:
	var objetivo := get_landing_zone_position()
	var delta_vec := Vector2(objetivo.x - jugador.global_position.x, objetivo.y - jugador.global_position.y)
	GameState.telemetria["altitud"] = altitud
	GameState.luna_progreso["distancia_zona"] = delta_vec.length()
	if delta_vec.length() > 0.01:
		GameState.luna_progreso["zona_direccion"] = delta_vec.normalized()

	_telemetria_sync_timer += delta
	if _telemetria_sync_timer >= 0.1:
		_telemetria_sync_timer = 0.0
		GameState.stats_actualizados.emit()


func get_landing_zone_position() -> Vector3:
	return Vector3.ZERO


func get_altitud() -> float:
	if jugador == null:
		return 0.0
	return maxf(0.0, jugador.global_position.y + _altura_piezas_bajas)


func _obtener_velocidad_vector2() -> Vector2:
	if jugador is RigidBody3D:
		var v := (jugador as RigidBody3D).linear_velocity
		return Vector2(v.x, v.y)
	return Vector2.ZERO


func _obtener_limite_aterrizaje() -> float:
	var tiene_patas: bool = bool(GameState.luna_progreso.get("patas_equipadas", false))
	var patas_ok: bool = bool(GameState.luna_progreso.get("patas_intactas", false))
	return VELOCIDAD_MAX_CON_PATAS if (tiene_patas and patas_ok) else VELOCIDAD_MAX_SIN_PATAS


func attempt_landing_check(override_speed: float = -1.0) -> Dictionary:
	if mision_terminada or jugador == null:
		return {"attempted": false, "success": false}

	var limite := _obtener_limite_aterrizaje()
	var speed := override_speed if override_speed >= 0.0 else _obtener_velocidad_vector2().length()
	var tilt := absf(wrapf(jugador.rotation.z, -PI, PI))

	if speed > limite:
		_procesar_impacto_duro(speed, limite)
		return {"attempted": true, "success": false, "speed": speed, "limite": limite}

	if tilt > INCLINACION_MAX_RAD:
		_procesar_volcadura(tilt)
		return {"attempted": true, "success": false, "speed": speed, "limite": limite}

	_completar_aterrizaje_marte(speed)
	return {"attempted": true, "success": true, "speed": speed, "limite": limite}


func _procesar_impacto_duro(vel_impacto: float, limite: float) -> void:
	GameState.luna_progreso["velocidad_impacto_final"] = vel_impacto
	var sistema_danos := jugador.get_node_or_null("SistemaDanos")
	if sistema_danos != null and sistema_danos.has_method("evaluar_impacto"):
		var res: Dictionary = sistema_danos.evaluar_impacto(vel_impacto, GameState.tr_es_en("Impacto en Marte", "Mars impact"))
		if not bool(res.get("destruida", false)) and jugador is RigidBody3D:
			var rb := jugador as RigidBody3D
			rb.linear_velocity = Vector3(rb.linear_velocity.x * 0.4, 1.35, 0.0)
	else:
		GameState.registrar_decision(GameState.tr_es_en("Impacto en Marte a %.2f m/s superó %.2f m/s.", "Mars impact at %.2f m/s exceeded %.2f m/s.") % [vel_impacto, limite])
		GameState.finalizar_mision(false, {"motivo": GameState.tr_es_en("Aterrizaje demasiado brusco en Marte (%.2f m/s).", "Landing too hard on Mars (%.2f m/s).") % vel_impacto})


func _procesar_volcadura(tilt_rad: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	var grados := rad_to_deg(tilt_rad)
	GameState.registrar_decision(GameState.tr_es_en(
		"La nave volcó al tocar Marte (inclinación %.0f°): mantén estabilidad con paracaídas o Q/E.",
		"Spacecraft tipped over on Mars (tilt %.0f°): stabilize with parachute or Q/E."
	) % grados)
	GameState.emitir_alerta(GameState.tr_es_en("¡Nave volcada en superficie marciana (%.0f°)!", "Spacecraft tipped over on Mars surface (%.0f°)!") % grados, "danger")
	GameState.finalizar_mision(false, {
		"motivo": GameState.tr_es_en("Nave volcada al aterrizar en Marte con %.0f° de inclinación.", "Spacecraft tipped over on Mars touchdown at %.0f° tilt.") % grados,
		"velocidad_aterrizaje": _obtener_velocidad_vector2().length()
	})


func _completar_aterrizaje_marte(vel_impacto: float) -> void:
	if mision_terminada:
		return
	mision_terminada = true
	GameState.luna_progreso["aterrizado"] = true
	GameState.luna_progreso["velocidad_impacto_final"] = vel_impacto
	GameState.marte_progreso["aterrizado"] = true
	if paracaidas_visual != null:
		paracaidas_visual.visible = false

	var en_plataforma := absf(jugador.global_position.x) <= RADIO_ZONA_SEGURA
	var patas_ok := bool(GameState.luna_progreso.get("patas_intactas", false))
	var para_ok := bool(GameState.marte_progreso.get("paracaidas_desplegado", false))
	var comp_ok := bool(GameState.marte_progreso.get("tiene_computadora", false))

	var ciencia_base := 120
	var bonus_pad := 40 if en_plataforma else 0
	var bonus_para := 30 if para_ok else 0
	var bonus_patas := 20 if patas_ok else 0
	var bonus_comp := 20 if comp_ok else 0
	var total_ciencia := ciencia_base + bonus_pad + bonus_para + bonus_patas + bonus_comp
	GameState.telemetria["ciencia_obtenida"] = int(GameState.telemetria.get("ciencia_obtenida", 0)) + total_ciencia

	var zona_txt := GameState.tr_es_en("en Cráter Jezero", "in Jezero Crater") if en_plataforma else GameState.tr_es_en("fuera de la plataforma (suelo marciano)", "off-pad (Martian regolith)")
	GameState.registrar_decision(
		GameState.tr_es_en("Descenso en Marte exitoso %s a %.2f m/s (+%d Ciencia).", "Successful Mars descent %s at %.2f m/s (+%d Science).") % [zona_txt, vel_impacto, total_ciencia]
	)
	GameState.emitir_alerta(GameState.tr_es_en("¡Aterrizaje en Marte completado! Datos atmosféricos transmitidos.", "Mars touchdown complete! Atmospheric telemetry transmitted."), "info")
	GameState.finalizar_mision(true, {
		"motivo": GameState.tr_es_en("Aterrizaje controlado en Marte (%s) a %.2f m/s.", "Controlled Mars touchdown (%s) at %.2f m/s.") % [zona_txt, vel_impacto],
		"en_plataforma": en_plataforma,
		"patas_intactas": patas_ok,
		"paracaidas_desplegado": para_ok,
		"latencia_seg": GameState.marte_progreso.get("latencia_seg", 1.5),
		"velocidad_aterrizaje": vel_impacto
	})


func obtener_comando_autopiloto(nave: RigidBody3D, _delta: float) -> Dictionary:
	if mision_terminada or nave == null:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": false}
	var alt := get_altitud()
	if bool(GameState.marte_progreso.get("tiene_paracaidas", false)) and not bool(GameState.marte_progreso.get("paracaidas_desplegado", false)) and not bool(GameState.marte_progreso.get("despliegue_pendiente", false)) and alt <= 18.5:
		attempt_deploy_parachute(false)
	var err_x := -nave.global_position.x
	if alt <= 0.25 and absf(err_x) < 2.0 and nave.linear_velocity.length() < 1.2:
		return {"main": 0.0, "rev": 0.0, "left": 0.0, "right": 0.0, "rot_l": 0.0, "rot_r": 0.0, "brake": true, "fine": true}
	var vx := clampf(err_x * 0.65, -2.0, 2.0)
	var para_abierto := bool(GameState.marte_progreso.get("paracaidas_desplegado", false))
	var vy := -2.2 if para_abierto else -1.8
	if alt <= 4.5:
		vy = -1.35
	return ControlVueloScript.calcular_autopiloto_velocidad(nave, Vector2(vx, vy), 0.0, false, false, 1.35 if not para_abierto else 0.55)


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
