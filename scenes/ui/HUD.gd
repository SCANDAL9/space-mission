extends CanvasLayer

## Live flight telemetry HUD reading GameState.telemetria, GameState.iss_progreso,
## and listening to GameState.alerta_mision and GameState.stats_actualizados.

const FASES_NOMBRES := ["Energía", "Habitación", "Laboratorio", "Completada"]
const FASES_NOMBRES_EN := ["Power", "Habitation", "Laboratory", "Completed"]
const FLECHAS_DIR := ["→", "↗", "↑", "↖", "←", "↙", "↓", "↘"]

@onready var _lbl_velocidad: Label = %LblVelocidad
@onready var _lbl_distancia: Label = %LblDistancia
@onready var _lbl_combustible: Label = %LblCombustible
@onready var _bar_comb: ProgressBar = %BarComb
@onready var _lbl_energia: Label = %LblEnergia
@onready var _bar_energia: ProgressBar = %BarEnergia
@onready var _lbl_fase_iss: Label = %LblFaseISS
@onready var _lbl_estacion_com: Label = %LblEstacionCoM
@onready var _lbl_temp_senal: Label = %LblTempSenal
@onready var _lbl_ciencia_casco: Label = %LblCienciaCasco
@onready var _lbl_modo_fino: Label = %LblModoFino
@onready var _btn_modo_piloto: Button = %BtnModoPiloto
@onready var _btn_idioma: Button = %BtnIdioma
@onready var _btn_abortar: Button = %BtnAbortar
@onready var _panel_alerta: PanelContainer = %PanelAlerta
@onready var _lbl_alerta: Label = %LblAlerta
@onready var _lbl_controles_hint: Label = %ControlesHint

var _alerta_tween: Tween = null


func _ready() -> void:
	if not GameState.stats_actualizados.is_connected(_refrescar_telemetria):
		GameState.stats_actualizados.connect(_refrescar_telemetria)
	if not GameState.alerta_mision.is_connected(_on_alerta_mision):
		GameState.alerta_mision.connect(_on_alerta_mision)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)
	if not GameState.modo_piloto_cambiado.is_connected(_on_modo_piloto_cambiado):
		GameState.modo_piloto_cambiado.connect(_on_modo_piloto_cambiado)
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)

	_btn_modo_piloto.pressed.connect(_on_modo_piloto_pressed)
	_btn_idioma.pressed.connect(_on_idioma_pressed)
	_btn_abortar.pressed.connect(_on_abortar_pressed)
	_panel_alerta.visible = false
	_actualizar_controles_idioma()
	_refrescar_telemetria()


func _process(_delta: float) -> void:
	_refrescar_telemetria()


func _refrescar_telemetria() -> void:
	var tel: Dictionary = GameState.telemetria
	var iss: Dictionary = GameState.iss_progreso
	var luna: Dictionary = GameState.luna_progreso
	var oscuro: Dictionary = GameState.oscuro_progreso
	var sol: Dictionary = GameState.sol_progreso
	var marte: Dictionary = GameState.marte_progreso
	var es_luna := GameState.mision_actual == "luna"
	var es_oscuro := GameState.mision_actual == "lado_oscuro"
	var es_sol := GameState.mision_actual == "sol"
	var es_marte := GameState.mision_actual == "marte"
	var apagon := es_oscuro and (bool(oscuro.get("en_apagon", false)) or float(tel.get("senal_tierra", 100.0)) <= 5.0)

	var vel_vec: Vector2 = tel.get("velocidad", Vector2.ZERO)
	var rapidez: float = vel_vec.length()

	if apagon:
		_lbl_velocidad.text = GameState.tr_es_en("VEL: --- (SIN SEÑAL)", "VEL: --- (NO SIGNAL)")
		_lbl_velocidad.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
		_lbl_distancia.text = GameState.tr_es_en("ZONA: -- (A CIEGAS)", "ZONE: -- (BLIND)")
		_lbl_distancia.add_theme_color_override("font_color", Color(1.0, 0.52, 0.36))
	elif es_luna or es_oscuro or es_marte:
		var patas_ok := bool(luna.get("patas_intactas", false)) and bool(luna.get("patas_equipadas", false))
		var vel_lim: float = 5.0 if patas_ok else 2.5
		_lbl_velocidad.text = "VEL: %.2f m/s (< %.2f)" % [rapidez, vel_lim]
		if rapidez < vel_lim:
			_lbl_velocidad.add_theme_color_override("font_color", Color(0.32, 0.95, 0.65))
		elif rapidez < vel_lim + 2.0:
			_lbl_velocidad.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
		else:
			_lbl_velocidad.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))

		var dist_zona: float = float(luna.get("distancia_zona", 0.0))
		var dir_zona: Vector2 = luna.get("zona_direccion", Vector2.DOWN)
		var flecha_zona := _flecha_para_vector(dir_zona)
		_lbl_distancia.text = GameState.tr_es_en("ZONA %s %.2f m" % [flecha_zona, dist_zona], "ZONE %s %.2f m" % [flecha_zona, dist_zona])
		_lbl_distancia.add_theme_color_override("font_color", Color(0.35, 0.95, 0.82) if dist_zona < 3.6 else Color(0.86, 0.94, 1.0))
	elif es_sol:
		var dist_sol: float = float(sol.get("distancia_sol", 30.0))
		_lbl_velocidad.text = GameState.tr_es_en("VEL: %.2f m/s | SOL %.1fm" % [rapidez, dist_sol], "VEL: %.2f m/s | SUN %.1fm" % [rapidez, dist_sol])
		_lbl_velocidad.add_theme_color_override("font_color", Color(0.35, 0.95, 0.72) if dist_sol <= 20.5 else Color(0.92, 0.96, 1.0))

		var scan_prog: float = float(sol.get("escaneo_progreso", 0.0))
		var scan_act := bool(sol.get("escaneo_activo", false))
		var estado_scan := "100% OK" if scan_prog >= 100.0 else (GameState.tr_es_en("%.0f%% [ESCANEANDO]" % scan_prog, "%.0f%% [SCANNING]" % scan_prog) if scan_act else GameState.tr_es_en("%.0f%% [GIRA LADO]" % scan_prog, "%.0f%% [TURN SIDE]" % scan_prog))
		_lbl_distancia.text = "CORONA: %s" % estado_scan
		_lbl_distancia.add_theme_color_override("font_color", Color(0.32, 0.95, 0.72) if (scan_act or scan_prog >= 100.0) else Color(1.0, 0.82, 0.32))
	elif GameState.mision_actual == "iss":
		_lbl_velocidad.text = "VEL: %.2f m/s (< 0.50)" % rapidez
		if rapidez < 0.5:
			_lbl_velocidad.add_theme_color_override("font_color", Color(0.32, 0.95, 0.65))
		elif rapidez < 1.5:
			_lbl_velocidad.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
		else:
			_lbl_velocidad.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))

		var dist: float = float(iss.get("distancia_puerto", 0.0))
		var dir: Vector2 = iss.get("puerto_direccion", Vector2.RIGHT)
		var flecha := _flecha_para_vector(dir)
		_lbl_distancia.text = GameState.tr_es_en("PUERTO %s %.2f m" % [flecha, dist], "PORT %s %.2f m" % [flecha, dist])
		_lbl_distancia.add_theme_color_override("font_color", Color(0.35, 0.95, 0.82) if dist < 2.2 else Color(0.86, 0.94, 1.0))
	else:
		_lbl_velocidad.text = "VEL: %.2f m/s" % rapidez
		_lbl_velocidad.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
		_lbl_distancia.text = GameState.tr_es_en("OBJETIVO: EN RUTA", "TARGET: EN ROUTE")
		_lbl_distancia.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))

	var comb: float = float(tel.get("combustible", 0.0))
	var comb_max: float = maxf(1.0, float(tel.get("combustible_max", 100.0)))
	var eng: float = float(tel.get("energia", 0.0))
	var eng_max: float = maxf(1.0, float(tel.get("energia_max", 100.0)))
	if apagon:
		_lbl_combustible.text = GameState.tr_es_en("COMB: --- / ---", "FUEL: --- / ---")
		_lbl_combustible.add_theme_color_override("font_color", Color(1.0, 0.45, 0.38))
		_bar_comb.max_value = comb_max
		_bar_comb.value = 0.0
		_bar_comb.modulate = Color(0.5, 0.2, 0.2)

		_lbl_energia.text = GameState.tr_es_en("ENERGÍA: --- / ---", "POWER: --- / ---")
		_lbl_energia.add_theme_color_override("font_color", Color(1.0, 0.45, 0.38))
		_bar_energia.max_value = eng_max
		_bar_energia.value = 0.0
		_bar_energia.modulate = Color(0.5, 0.2, 0.2)
	else:
		_lbl_combustible.text = GameState.tr_es_en("COMB: %.0f / %.0f" % [comb, comb_max], "FUEL: %.0f / %.0f" % [comb, comb_max])
		_lbl_combustible.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35) if comb <= 10.0 else Color(0.92, 0.96, 1.0))
		_bar_comb.max_value = comb_max
		_bar_comb.value = clampf(comb, 0.0, comb_max)
		_bar_comb.modulate = Color(1.0, 0.4, 0.35) if comb <= 15.0 else Color(0.95, 0.68, 0.25)

		_lbl_energia.text = GameState.tr_es_en("ENERGÍA: %.0f / %.0f" % [eng, eng_max], "POWER: %.0f / %.0f" % [eng, eng_max])
		_lbl_energia.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35) if eng <= 15.0 else Color(0.92, 0.96, 1.0))
		_bar_energia.max_value = eng_max
		_bar_energia.value = clampf(eng, 0.0, eng_max)
		_bar_energia.modulate = Color(1.0, 0.4, 0.35) if eng <= 15.0 else Color(0.32, 0.88, 1.0)

	if apagon:
		_lbl_fase_iss.text = GameState.tr_es_en("ALTITUD: --- | EN SOMBRA", "ALTITUDE: --- | IN SHADOW")
		_lbl_estacion_com.text = GameState.tr_es_en("REPETIDOR: SIN ENLACE", "RELAY: NO LINK")
	elif es_oscuro:
		var altitud: float = float(tel.get("altitud", 0.0))
		var zona_luz := GameState.tr_es_en("SOMBRA", "SHADOW") if bool(oscuro.get("en_sombra", false)) else GameState.tr_es_en("SOLAR", "SUNLIT")
		_lbl_fase_iss.text = GameState.tr_es_en("ALTITUD: %.1f m | %s" % [altitud, zona_luz], "ALTITUDE: %.1f m | %s" % [altitud, zona_luz])
		var rep_eq := bool(oscuro.get("repetidor_equipado", false))
		var rep_desp := bool(oscuro.get("repetidor_desplegado", false))
		var rep_los := bool(oscuro.get("repetidor_en_linea_vista", false))
		if rep_los:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: EN ÓRBITA (OK)", "RELAY: IN ORBIT (OK)")
		elif rep_desp:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: TARDÍO (SIN LoS)", "RELAY: LATE (NO LoS)")
		elif rep_eq:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: PULSA [R] ÓRBITA", "RELAY: PRESS [R] ORBIT")
		else:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: NO EQUIPADO", "RELAY: NOT EQUIPPED")
	elif es_sol:
		var esc_ok := bool(sol.get("escudo_alineado", true))
		_lbl_fase_iss.text = GameState.tr_es_en("ESCUDO: ALINEADO", "SHIELD: ALIGNED") if esc_ok else GameState.tr_es_en("ESCUDO: ¡EXPUESTO!", "SHIELD: EXPOSED!")
		_lbl_fase_iss.add_theme_color_override("font_color", Color(0.35, 0.95, 0.72) if esc_ok else Color(1.0, 0.4, 0.32))
		var flujo: float = float(sol.get("flujo_neto", 0.0))
		_lbl_estacion_com.text = GameState.tr_es_en("FLUJO: %+.0f°C/s" % flujo, "FLUX: %+.0f°C/s" % flujo)
		_lbl_estacion_com.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32) if flujo > 40.0 else (Color(1.0, 0.78, 0.25) if flujo > 0.0 else Color(0.45, 0.92, 1.0)))
	elif es_marte:
		var altitud: float = float(tel.get("altitud", 0.0))
		var dens: float = float(marte.get("densidad_atm", 0.0)) * 100.0
		_lbl_fase_iss.text = "ALT: %.1f m | ATM %.0f%%" % [altitud, dens]
		_lbl_fase_iss.add_theme_color_override("font_color", Color(0.95, 0.78, 0.6))

		var para_eq := bool(marte.get("tiene_paracaidas", false))
		var para_on := bool(marte.get("paracaidas_desplegado", false))
		var para_pend := bool(marte.get("despliegue_pendiente", false))
		var lag: float = float(marte.get("latencia_seg", 1.5))
		var en_cola: int = int(marte.get("comandos_en_cola", 0))
		var para_txt := GameState.tr_es_en("PARA: ABIERTO", "CHUTE: OPEN") if para_on else (GameState.tr_es_en("PARA: ABRIENDO...", "CHUTE: OPENING...") if para_pend else (GameState.tr_es_en("PARA: [P/○]", "CHUTE: [P/○]") if para_eq else GameState.tr_es_en("SIN PARA", "NO CHUTE")))
		var lag_txt := GameState.tr_es_en("LAG %.1fs [COLA]" % lag, "LAG %.1fs [QUEUE]" % lag) if en_cola > 0 else "LAG %.1fs" % lag
		_lbl_estacion_com.text = "%s | %s" % [para_txt, lag_txt]
		_lbl_estacion_com.add_theme_color_override("font_color", Color(1.0, 0.75, 0.28) if en_cola > 0 else (Color(0.35, 0.95, 0.72) if para_on else Color(0.9, 0.94, 1.0)))
	elif es_luna:
		var altitud: float = float(tel.get("altitud", 0.0))
		_lbl_fase_iss.text = GameState.tr_es_en("ALTITUD: %.1f m | GRAV 1.62" % altitud, "ALTITUDE: %.1f m | GRAV 1.62" % altitud)
		var patas_eq := bool(luna.get("patas_equipadas", false))
		var patas_int := bool(luna.get("patas_intactas", false))
		var estado_patas := "OK" if (patas_eq and patas_int) else (GameState.tr_es_en("ROTAS", "BROKEN") if patas_eq else GameState.tr_es_en("SIN PATAS", "NO LEGS"))
		_lbl_estacion_com.text = GameState.tr_es_en("PATAS: %s" % estado_patas, "LEGS: %s" % estado_patas)
	else:
		var fases_lista := FASES_NOMBRES_EN if GameState.idioma == "en" else FASES_NOMBRES
		var fase_idx: int = clampi(int(iss.get("fase_actual", 0)), 0, fases_lista.size() - 1)
		var fase_mostrar := mini(fase_idx + 1, 3)
		_lbl_fase_iss.text = GameState.tr_es_en(
			"FASE ISS: %d/3 (%s)" % [fase_mostrar, fases_lista[fase_idx]],
			"ISS PHASE: %d/3 (%s)" % [fase_mostrar, fases_lista[fase_idx]]
		)

		var est_com: Vector2 = iss.get("estacion_centro_masa", Vector2.ZERO)
		var est_masa: float = float(iss.get("estacion_masa", 1200.0))
		_lbl_estacion_com.text = "ISS %.0fkg | CoM (%.2f, %.2f)" % [est_masa, est_com.x, est_com.y]

	var temp: float = float(tel.get("temperatura", 20.0))
	var senal: float = float(tel.get("senal_tierra", 100.0))
	if apagon:
		_lbl_temp_senal.text = GameState.tr_es_en("TEMP: --- | SEÑAL: 0%", "TEMP: --- | SIGNAL: 0%")
		_lbl_temp_senal.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
	else:
		_lbl_temp_senal.text = GameState.tr_es_en("TEMP: %.0f°C | SEÑAL: %.0f%%" % [temp, senal], "TEMP: %.0f°C | SIGNAL: %.0f%%" % [temp, senal])
		if (es_sol or es_marte) and temp >= 750.0:
			_lbl_temp_senal.add_theme_color_override("font_color", Color(1.0, 0.32, 0.28))
		elif (es_sol or es_marte) and temp >= 450.0:
			_lbl_temp_senal.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28))
		else:
			_lbl_temp_senal.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))

	var integridad := _obtener_integridad_jugador()
	var ciencia: int = int(tel.get("ciencia_obtenida", 0))
	_lbl_ciencia_casco.text = GameState.tr_es_en("CIENCIA: %d | CASCO: %.0f%%" % [ciencia, integridad], "SCIENCE: %d | HULL: %.0f%%" % [ciencia, integridad])
	_lbl_ciencia_casco.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38) if integridad < 50.0 else Color(0.9, 0.96, 1.0))

	var modo_fino: bool = bool(iss.get("modo_fino_activo", false))
	var hay_mando := not Input.get_connected_joypads().is_empty()
	var etiqueta_fino := "Shift / □" if hay_mando else "Shift"
	_lbl_modo_fino.text = GameState.tr_es_en("RCS FINO [%s]: %s" % [etiqueta_fino, "ON" if modo_fino else "OFF"], "FINE RCS [%s]: %s" % [etiqueta_fino, "ON" if modo_fino else "OFF"])
	_lbl_modo_fino.add_theme_color_override("font_color", Color(0.32, 0.95, 0.72) if modo_fino else Color(0.76, 0.82, 0.9))


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_actualizar_hints_controles()
	_refrescar_telemetria()


func _on_idioma_pressed() -> void:
	GameState.alternar_idioma()


func _on_modo_piloto_pressed() -> void:
	GameState.alternar_modo_piloto()


func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	_actualizar_controles_idioma()
	_refrescar_telemetria()


func _on_modo_piloto_cambiado(_nuevo_modo: String) -> void:
	_actualizar_controles_idioma()


func _actualizar_controles_idioma() -> void:
	if _btn_idioma != null:
		_btn_idioma.text = GameState.tr_es_en("ES → EN", "EN → ES")
	if _btn_modo_piloto != null:
		var auto := GameState.es_modo_automatico()
		if auto:
			_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Auto [F]", "Pilot: Auto [F]")
			_btn_modo_piloto.modulate = Color(0.45, 0.96, 0.72)
		else:
			_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Manual [F]", "Pilot: Manual [F]")
			_btn_modo_piloto.modulate = Color(0.88, 0.94, 1.0)
	if _btn_abortar != null:
		_btn_abortar.text = GameState.tr_es_en("Abortar al Hangar", "Abort to Hangar")
	_actualizar_hints_controles()


func _actualizar_hints_controles() -> void:
	if _lbl_controles_hint == null:
		return
	var extra_act := ""
	if GameState.mision_actual == "lado_oscuro":
		extra_act = GameState.tr_es_en("  |  R: Soltar Repetidor", "  |  R: Deploy Relay")
	elif GameState.mision_actual == "marte":
		var tecla_p := "○" if not Input.get_connected_joypads().is_empty() else "P"
		extra_act = GameState.tr_es_en("  |  %s: Desplegar Paracaídas" % tecla_p, "  |  %s: Deploy Parachute" % tecla_p)
	if GameState.es_modo_automatico():
		_lbl_controles_hint.text = GameState.tr_es_en(
			"AUTOPILOTO ACTIVO [F]: Control automático en curso  |  C: Cámara",
			"AUTOPILOT ACTIVE [F]: Automated control engaged  |  C: Camera"
		)
	elif Input.get_connected_joypads().is_empty():
		_lbl_controles_hint.text = GameState.tr_es_en(
			"WASD: Empuje/RCS  |  Q/E: Rotar  |  Shift: RCS Fino  |  Espacio: Freno  |  F: Autopiloto  |  C: Cámara%s" % extra_act,
			"WASD: Thrust/RCS  |  Q/E: Rotate  |  Shift: Fine RCS  |  Space: Brake  |  F: Autopilot  |  C: Camera%s" % extra_act
		)
	else:
		_lbl_controles_hint.text = GameState.tr_es_en(
			"Stick Izq / R2-L2: Empuje/RCS  |  Stick Der / L1-R1: Rotar  |  Cuadrado: RCS Fino  |  Cruz: Freno  |  F: Autopiloto  |  Triángulo: Cámara%s" % extra_act,
			"Left Stick / R2-L2: Thrust/RCS  |  Right Stick / L1-R1: Rotate  |  Square: Fine RCS  |  Cross: Brake  |  F: Autopilot  |  Triangle: Camera%s" % extra_act
		)


func _flecha_para_vector(v: Vector2) -> String:
	if v.length_squared() < 0.0001:
		return "•"
	var ang := atan2(v.y, v.x)
	var idx := posmod(int(round(ang / (TAU / 8.0))), 8)
	return FLECHAS_DIR[idx]


func _obtener_integridad_jugador() -> float:
	var jugadores := get_tree().get_nodes_in_group("jugador")
	if not jugadores.is_empty() and jugadores[0].has_method("obtener_integridad"):
		return float(jugadores[0].obtener_integridad())
	return 100.0


func _on_alerta_mision(mensaje: String, tipo: String) -> void:
	_lbl_alerta.text = mensaje
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(6)
	style.set_border_width_all(2)
	style.set_content_margin_all(8)

	match tipo:
		"danger":
			style.bg_color = Color(0.32, 0.07, 0.09, 0.95)
			style.border_color = Color(1.0, 0.35, 0.35, 1.0)
			_lbl_alerta.add_theme_color_override("font_color", Color(1.0, 0.88, 0.88))
		"warning":
			style.bg_color = Color(0.28, 0.2, 0.05, 0.95)
			style.border_color = Color(1.0, 0.76, 0.22, 1.0)
			_lbl_alerta.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
		_:
			style.bg_color = Color(0.06, 0.18, 0.28, 0.95)
			style.border_color = Color(0.28, 0.85, 1.0, 1.0)
			_lbl_alerta.add_theme_color_override("font_color", Color(0.86, 0.97, 1.0))

	_panel_alerta.add_theme_stylebox_override("panel", style)
	_panel_alerta.visible = true
	_panel_alerta.modulate.a = 1.0

	if _alerta_tween != null and _alerta_tween.is_valid():
		_alerta_tween.kill()
	_alerta_tween = create_tween()
	_alerta_tween.tween_interval(2.6)
	_alerta_tween.tween_property(_panel_alerta, "modulate:a", 0.0, 0.6)
	_alerta_tween.finished.connect(func() -> void:
		if is_instance_valid(_panel_alerta):
			_panel_alerta.visible = false
	)


func _on_abortar_pressed() -> void:
	if ResourceLoader.exists(GameState.SCENE_HANGAR):
		get_tree().change_scene_to_file(GameState.SCENE_HANGAR)
