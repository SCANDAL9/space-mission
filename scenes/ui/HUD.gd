extends CanvasLayer

## Live aerospace flight telemetry HUD (10 Hz throttled), FIFO alert queue,
## ScreenFX vignette shader, offscreen objective arrow, SAS/Pause/Abort actions,
## and mission-end banner overlay.

const FASES_NOMBRES := ["Energía", "Habitación", "Laboratorio", "Completada"]
const FASES_NOMBRES_EN := ["Power", "Habitation", "Laboratory", "Completed"]
const FLECHAS_DIR := ["→", "↗", "↑", "↖", "←", "↙", "↓", "↘"]

@onready var _screen_fx: ColorRect = %ScreenFX
@onready var _offscreen_arrow: TextureRect = %OffscreenArrow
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
@onready var _lbl_tiempo: Label = %LblTiempo
@onready var _lbl_modo_fino: Label = %LblModoFino
@onready var _btn_sas: Button = %BtnSAS
@onready var _btn_modo_piloto: Button = %BtnModoPiloto
@onready var _btn_idioma: Button = %BtnIdioma
@onready var _btn_abortar: Button = %BtnAbortar
@onready var _btn_bitacora: Button = %BtnBitacora
@onready var _btn_pausa: Button = %BtnPausa
@onready var _panel_bitacora: PanelContainer = %PanelBitacora
@onready var _lbl_bitacora_titulo: Label = %LblBitacoraTitulo
@onready var _lbl_subsistemas: Label = %LblSubsistemas
@onready var _bitacora_vbox: VBoxContainer = %BitacoraVBox
@onready var _btn_filtro_todas: Button = %BtnFiltroTodas
@onready var _btn_filtro_info: Button = %BtnFiltroInfo
@onready var _btn_filtro_aviso: Button = %BtnFiltroAviso
@onready var _btn_filtro_fallo: Button = %BtnFiltroFallo
@onready var _panel_alerta: PanelContainer = %PanelAlerta
@onready var _alert_icon: TextureRect = %AlertIcon
@onready var _lbl_alerta: Label = %LblAlerta
@onready var _banner_resultado: PanelContainer = %BannerResultado
@onready var _lbl_banner_titulo: Label = %LblBannerTitulo
@onready var _lbl_banner_sub: Label = %LblBannerSub
@onready var _lbl_controles_hint: Label = %ControlesHint

var _alerta_tween: Tween = null
var _alerta_activa: bool = false
var _ultimo_mensaje_activo: String = ""
var _cola_alertas: Array[Dictionary] = []
var _hud_accum: float = 0.0
var _fx_mat: ShaderMaterial = null
var _confirm_abort: ConfirmationDialog = null
var _filtro_bitacora: String = "TODAS"
var _bitacora_abierta: bool = false
var _aberration_pulse: float = 0.0


func _ready() -> void:
	_configurar_estilo()

	if not GameState.stats_actualizados.is_connected(_on_stats_actualizados):
		GameState.stats_actualizados.connect(_on_stats_actualizados)
	if not GameState.alerta_mision.is_connected(_on_alerta_mision):
		GameState.alerta_mision.connect(_on_alerta_mision)
	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)
	if not GameState.modo_piloto_cambiado.is_connected(_on_modo_piloto_cambiado):
		GameState.modo_piloto_cambiado.connect(_on_modo_piloto_cambiado)
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)

	_btn_sas.pressed.connect(_on_sas_pressed)
	_btn_modo_piloto.pressed.connect(_on_modo_piloto_pressed)
	_btn_idioma.pressed.connect(_on_idioma_pressed)
	_btn_abortar.pressed.connect(_on_abortar_pressed)
	if _btn_bitacora != null:
		_btn_bitacora.pressed.connect(toggle_bitacora)
	_btn_pausa.pressed.connect(_on_pausa_pressed)

	if _btn_filtro_todas != null:
		_btn_filtro_todas.pressed.connect(_on_filtro_bitacora.bind("TODAS"))
		_btn_filtro_info.pressed.connect(_on_filtro_bitacora.bind("INFO"))
		_btn_filtro_aviso.pressed.connect(_on_filtro_bitacora.bind("AVISO"))
		_btn_filtro_fallo.pressed.connect(_on_filtro_bitacora.bind("FALLO"))

	var bus := get_node_or_null("/root/MissionLogBus")
	if bus != null:
		if bus.has_signal("log_agregado") and not bus.log_agregado.is_connected(_on_log_agregado):
			bus.log_agregado.connect(_on_log_agregado)
		if bus.has_signal("log_limpiado") and not bus.log_limpiado.is_connected(_refrescar_bitacora):
			bus.log_limpiado.connect(_refrescar_bitacora)
	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm != null:
		if chm.has_signal("salud_actualizada") and not chm.salud_actualizada.is_connected(_refrescar_subsistemas):
			chm.salud_actualizada.connect(_refrescar_subsistemas)
		if chm.has_signal("explosion_generada") and not chm.explosion_generada.is_connected(_on_explosion_generada):
			chm.explosion_generada.connect(_on_explosion_generada)

	if _panel_bitacora != null:
		_panel_bitacora.visible = false
	_panel_alerta.visible = false
	_banner_resultado.visible = false
	_offscreen_arrow.visible = false
	_actualizar_controles_idioma()
	_refrescar_telemetria()
	_refrescar_subsistemas()
	_refrescar_bitacora()


func _configurar_estilo() -> void:
	for lbl in [
		_lbl_velocidad, _lbl_distancia, _lbl_combustible, _lbl_energia,
		_lbl_fase_iss, _lbl_estacion_com, _lbl_temp_senal, _lbl_ciencia_casco,
		_lbl_tiempo, _lbl_modo_fino
	]:
		OrbitalTheme.apply_mono(lbl, 11)

	OrbitalTheme.apply_button_variant(_btn_sas, "ghost")
	OrbitalTheme.apply_button_variant(_btn_modo_piloto, "default")
	OrbitalTheme.apply_button_variant(_btn_idioma, "ghost")
	if _btn_bitacora != null:
		OrbitalTheme.apply_button_variant(_btn_bitacora, "ghost")
		_btn_bitacora.focus_mode = Control.FOCUS_NONE
	OrbitalTheme.apply_button_variant(_btn_abortar, "danger")
	OrbitalTheme.apply_button_variant(_btn_pausa, "ghost")

	_btn_sas.focus_mode = Control.FOCUS_NONE
	_btn_modo_piloto.focus_mode = Control.FOCUS_NONE
	_btn_idioma.focus_mode = Control.FOCUS_NONE
	_btn_abortar.focus_mode = Control.FOCUS_NONE
	_btn_pausa.focus_mode = Control.FOCUS_NONE

	_btn_sas.icon = OrbitalIcons.get_icon("sas", 14, OrbitalTheme.PALETTE["accent"])
	_btn_idioma.icon = OrbitalIcons.get_icon("lang", 14, OrbitalTheme.PALETTE["text_secondary"])
	_btn_pausa.icon = OrbitalIcons.get_icon("pause", 14, OrbitalTheme.PALETTE["text_primary"])
	_offscreen_arrow.texture = OrbitalIcons.get_icon("arrow", 26, OrbitalTheme.PALETTE["accent"])

	if _screen_fx != null:
		_fx_mat = ShaderMaterial.new()
		_fx_mat.shader = VisualFXLibrary.SHADER_SCREEN_FX
		_fx_mat.set_shader_parameter("vignette_strength", 0.16)
		_fx_mat.set_shader_parameter("danger_intensity", 0.0)
		_fx_mat.set_shader_parameter("heat_intensity", 0.0)
		_screen_fx.material = _fx_mat


func _process(delta: float) -> void:
	if _aberration_pulse > 0.0:
		_aberration_pulse = maxf(0.0, _aberration_pulse - delta * 1.45)
	_hud_accum += delta
	if _hud_accum >= 0.1:
		_hud_accum = 0.0
		_refrescar_telemetria()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		AudioFX.open_pause_menu(true)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quick_retry"):
		AudioFX.play_ui("confirm")
		GameState.preparar_vuelo()
		var escena: String = str(GameState.obtener_config_mision_actual().get("escena", ""))
		if escena != "" and ResourceLoader.exists(escena):
			AudioFX.transition_to_scene(escena)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_L:
		toggle_bitacora()
		get_viewport().set_input_as_handled()


func _on_stats_actualizados() -> void:
	_hud_accum = 0.0
	_refrescar_telemetria()


func _refrescar_telemetria() -> void:
	var tel: Dictionary = GameState.telemetria
	var iss: Dictionary = GameState.iss_progreso
	var luna: Dictionary = GameState.luna_progreso
	var oscuro: Dictionary = GameState.oscuro_progreso
	var sol: Dictionary = GameState.sol_progreso
	var marte: Dictionary = GameState.marte_progreso
	var es_lanzamiento := GameState.mision_actual == "lanzamiento"
	var es_retorno := GameState.mision_actual == "retorno_tierra"
	var es_luna := GameState.mision_actual == "luna"
	var es_oscuro := GameState.mision_actual == "lado_oscuro"
	var es_sol := GameState.mision_actual == "sol"
	var es_marte := GameState.mision_actual == "marte"
	var apagon := es_oscuro and (bool(oscuro.get("en_apagon", false)) or float(tel.get("senal_tierra", 100.0)) <= 5.0)

	var t_seg: float = maxf(0.0, float(tel.get("tiempo_mision_seg", 0.0)))
	var mins: int = int(t_seg) / 60
	var secs: int = int(t_seg) % 60
	if _lbl_tiempo != null:
		_lbl_tiempo.text = "T+ %02d:%02d" % [mins, secs]

	var vel_vec: Vector2 = tel.get("velocidad", Vector2.ZERO)
	var rapidez: float = vel_vec.length()
	var dir_objetivo := Vector2.ZERO
	var dist_objetivo := 0.0

	if apagon:
		_lbl_velocidad.text = GameState.tr_es_en("VEL: --- (SIN SEÑAL)", "VEL: --- (NO SIGNAL)")
		_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])
		_lbl_distancia.text = GameState.tr_es_en("ZONA: -- (A CIEGAS)", "ZONE: -- (BLIND)")
		_lbl_distancia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["amber"])
	elif es_lanzamiento:
		var alt_m := float(tel.get("altitud", 0.0))
		_lbl_velocidad.text = "VEL: %.2f | VX %.1f/8.0" % [rapidez, absf(vel_vec.x)]
		_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"] if alt_m >= 38.0 else OrbitalTheme.PALETTE["text_primary"])
		dir_objetivo = Vector2(0.0, 1.0)
		dist_objetivo = maxf(0.0, 38.0 - alt_m)
		_lbl_distancia.text = GameState.tr_es_en("ÓRBITA LEO: %.1f / 38m" % alt_m, "LEO ORBIT: %.1f / 38m" % alt_m)
		_lbl_distancia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["accent"] if alt_m >= 30.0 else OrbitalTheme.PALETTE["text_primary"])
	elif es_retorno:
		var alt_m := float(tel.get("altitud", 0.0))
		_lbl_velocidad.text = "VEL: %.2f (< 7.0)" % rapidez
		_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"] if rapidez <= 7.0 else OrbitalTheme.PALETTE["amber"])
		dir_objetivo = Vector2(0.0, -1.0)
		dist_objetivo = alt_m
		_lbl_distancia.text = GameState.tr_es_en("REENTRADA: %.1f m" % alt_m, "REENTRY: %.1f m" % alt_m)
		_lbl_distancia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["accent"])
	elif es_luna or es_oscuro or es_marte:
		var patas_ok := bool(luna.get("patas_intactas", false)) and bool(luna.get("patas_equipadas", false))
		var vel_lim: float = 5.0 if patas_ok else 2.5
		_lbl_velocidad.text = "VEL: %.2f (< %.1f)" % [rapidez, vel_lim]
		if rapidez < vel_lim:
			_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"])
		elif rapidez < vel_lim + 2.0:
			_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["amber"])
		else:
			_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])

		var dist_zona: float = float(luna.get("distancia_zona", 0.0))
		var dir_zona: Vector2 = luna.get("zona_direccion", Vector2(0.0, -1.0))
		dir_objetivo = dir_zona
		dist_objetivo = dist_zona
		var flecha_zona := _flecha_para_vector(dir_zona)
		_lbl_distancia.text = GameState.tr_es_en("ZONA %s %.1f m" % [flecha_zona, dist_zona], "ZONE %s %.1f m" % [flecha_zona, dist_zona])
		_lbl_distancia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["accent"] if dist_zona < 3.6 else OrbitalTheme.PALETTE["text_primary"])
	elif es_sol:
		var dist_sol: float = float(sol.get("distancia_sol", 30.0))
		dir_objetivo = Vector2(0.0, 1.0) # 3D World Y-up points toward the Sun above
		dist_objetivo = maxf(0.0, dist_sol - 10.5) # Hide offscreen arrow once Sun/perihelion is framed on screen
		_lbl_velocidad.text = GameState.tr_es_en("VEL: %.2f | SOL %.1fm" % [rapidez, dist_sol], "VEL: %.2f | SUN %.1fm" % [rapidez, dist_sol])
		_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"] if dist_sol <= 20.5 else OrbitalTheme.PALETTE["text_primary"])

		var scan_prog: float = float(sol.get("escaneo_progreso", 0.0))
		var scan_act := bool(sol.get("escaneo_activo", false))
		var estado_scan := "100% OK" if scan_prog >= 100.0 else (GameState.tr_es_en("%.0f%% [ESCANEO]" % scan_prog, "%.0f%% [SCAN]" % scan_prog) if scan_act else GameState.tr_es_en("%.0f%% [GIRA]" % scan_prog, "%.0f%% [TURN]" % scan_prog))
		_lbl_distancia.text = "CORONA: %s" % estado_scan
		_lbl_distancia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"] if (scan_act or scan_prog >= 100.0) else OrbitalTheme.PALETTE["amber"])
	elif GameState.mision_actual == "iss":
		_lbl_velocidad.text = "VEL: %.2f (< 0.5)" % rapidez
		if rapidez < 0.5:
			_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"])
		elif rapidez < 1.5:
			_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["amber"])
		else:
			_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])

		var dist: float = float(iss.get("distancia_puerto", 0.0))
		var dir: Vector2 = iss.get("puerto_direccion", Vector2.RIGHT)
		dir_objetivo = dir
		dist_objetivo = dist
		var flecha := _flecha_para_vector(dir)
		_lbl_distancia.text = GameState.tr_es_en("PUERTO %s %.1f m" % [flecha, dist], "PORT %s %.1f m" % [flecha, dist])
		_lbl_distancia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["accent"] if dist < 2.2 else OrbitalTheme.PALETTE["text_primary"])
	else:
		_lbl_velocidad.text = "VEL: %.2f m/s" % rapidez
		_lbl_velocidad.add_theme_color_override("font_color", OrbitalTheme.PALETTE["text_primary"])
		_lbl_distancia.text = GameState.tr_es_en("OBJ: EN RUTA", "OBJ: EN ROUTE")

	var comb: float = float(tel.get("combustible", 0.0))
	var comb_max: float = maxf(1.0, float(tel.get("combustible_max", 100.0)))
	var eng: float = float(tel.get("energia", 0.0))
	var eng_max: float = maxf(1.0, float(tel.get("energia_max", 100.0)))
	if apagon:
		_lbl_combustible.text = GameState.tr_es_en("COMB: ---", "FUEL: ---")
		_lbl_combustible.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])
		_bar_comb.max_value = comb_max
		_bar_comb.value = 0.0
		OrbitalTheme.apply_progress_color(_bar_comb, OrbitalTheme.PALETTE["danger"])

		_lbl_energia.text = GameState.tr_es_en("ENERGÍA: ---", "POWER: ---")
		_lbl_energia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])
		_bar_energia.max_value = eng_max
		_bar_energia.value = 0.0
		OrbitalTheme.apply_progress_color(_bar_energia, OrbitalTheme.PALETTE["danger"])
	else:
		_lbl_combustible.text = GameState.tr_es_en("COMB: %.0f/%.0f" % [comb, comb_max], "FUEL: %.0f/%.0f" % [comb, comb_max])
		var comb_col := OrbitalTheme.PALETTE["danger"] if comb <= 15.0 else Color("#F59E0B")
		_lbl_combustible.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"] if comb <= 10.0 else OrbitalTheme.PALETTE["text_primary"])
		_bar_comb.max_value = comb_max
		_bar_comb.value = clampf(comb, 0.0, comb_max)
		OrbitalTheme.apply_progress_color(_bar_comb, comb_col)

		_lbl_energia.text = GameState.tr_es_en("ENERG: %.0f/%.0f" % [eng, eng_max], "PWR: %.0f/%.0f" % [eng, eng_max])
		var eng_col := OrbitalTheme.PALETTE["danger"] if eng <= 15.0 else OrbitalTheme.PALETTE["accent"]
		_lbl_energia.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"] if eng <= 15.0 else OrbitalTheme.PALETTE["text_primary"])
		_bar_energia.max_value = eng_max
		_bar_energia.value = clampf(eng, 0.0, eng_max)
		OrbitalTheme.apply_progress_color(_bar_energia, eng_col)

	if apagon:
		_lbl_fase_iss.text = GameState.tr_es_en("ALT: --- | SOMBRA", "ALT: --- | SHADOW")
		_lbl_estacion_com.text = GameState.tr_es_en("REP: SIN ENLACE", "RELAY: NO LINK")
	elif es_oscuro:
		var altitud: float = float(tel.get("altitud", 0.0))
		var zona_luz := GameState.tr_es_en("SOMBRA", "SHADOW") if bool(oscuro.get("en_sombra", false)) else GameState.tr_es_en("SOLAR", "SUNLIT")
		_lbl_fase_iss.text = GameState.tr_es_en("ALT: %.1fm | %s" % [altitud, zona_luz], "ALT: %.1fm | %s" % [altitud, zona_luz])
		var rep_eq := bool(oscuro.get("repetidor_equipado", false))
		var rep_desp := bool(oscuro.get("repetidor_desplegado", false))
		var rep_los := bool(oscuro.get("repetidor_en_linea_vista", false))
		if rep_los:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: EN ÓRBITA (OK)", "RELAY: IN ORBIT (OK)")
		elif rep_desp:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: TARDÍO (SIN LoS)", "RELAY: LATE (NO LoS)")
		elif rep_eq:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: PULSA [R]", "RELAY: PRESS [R]")
		else:
			_lbl_estacion_com.text = GameState.tr_es_en("REP: AUSENTE", "RELAY: MISSING")
	elif es_sol:
		var esc_ok := bool(sol.get("escudo_alineado", true))
		_lbl_fase_iss.text = GameState.tr_es_en("ESCUDO: OK", "SHIELD: OK") if esc_ok else GameState.tr_es_en("ESCUDO: EXPUESTO", "SHIELD: EXPOSED")
		_lbl_fase_iss.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"] if esc_ok else OrbitalTheme.PALETTE["danger"])
		var flujo: float = float(sol.get("flujo_neto", 0.0))
		_lbl_estacion_com.text = GameState.tr_es_en("FLUJO: %+.0f°C/s" % flujo, "FLUX: %+.0f°C/s" % flujo)
		_lbl_estacion_com.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"] if flujo > 40.0 else (OrbitalTheme.PALETTE["amber"] if flujo > 0.0 else OrbitalTheme.PALETTE["accent"]))
	elif es_marte:
		var altitud: float = float(tel.get("altitud", 0.0))
		var dens: float = float(marte.get("densidad_atm", 0.0)) * 100.0
		_lbl_fase_iss.text = "ALT: %.1fm | ATM %.0f%%" % [altitud, dens]
		_lbl_fase_iss.add_theme_color_override("font_color", Color(0.96, 0.80, 0.62))

		var para_eq := bool(marte.get("tiene_paracaidas", false))
		var para_on := bool(marte.get("paracaidas_desplegado", false))
		var para_pend := bool(marte.get("despliegue_pendiente", false))
		var lag: float = float(marte.get("latencia_seg", 1.5))
		var en_cola: int = int(marte.get("comandos_en_cola", 0))
		var para_txt := GameState.tr_es_en("PARA: ABIERTO", "CHUTE: OPEN") if para_on else (GameState.tr_es_en("PARA: ABRIENDO", "CHUTE: OPENING") if para_pend else (GameState.tr_es_en("PARA: [P]", "CHUTE: [P]") if para_eq else GameState.tr_es_en("SIN PARA", "NO CHUTE")))
		var lag_txt := "LAG %.1fs [Q]" % lag if en_cola > 0 else "LAG %.1fs" % lag
		_lbl_estacion_com.text = "%s | %s" % [para_txt, lag_txt]
		_lbl_estacion_com.add_theme_color_override("font_color", OrbitalTheme.PALETTE["amber"] if en_cola > 0 else (OrbitalTheme.PALETTE["emerald"] if para_on else OrbitalTheme.PALETTE["text_primary"]))
	elif es_lanzamiento:
		var altitud: float = float(tel.get("altitud", 0.0))
		var dens_atm: float = float(tel.get("densidad_atmosferica", 1.0)) * 100.0
		_lbl_fase_iss.text = GameState.tr_es_en("ASCENSO: ALT %.1fm | ATM %.0f%%" % [altitud, dens_atm], "ASCENT: ALT %.1fm | ATM %.0f%%" % [altitud, dens_atm])
		_lbl_fase_iss.add_theme_color_override("font_color", OrbitalTheme.PALETTE["accent"])
		_lbl_estacion_com.text = GameState.tr_es_en("G 9.81 m/s² | MAX-Q", "G 9.81 m/s² | MAX-Q")
		_lbl_estacion_com.add_theme_color_override("font_color", OrbitalTheme.PALETTE["text_primary"])
	elif es_retorno:
		var altitud: float = float(tel.get("altitud", 0.0))
		var para_on := bool(marte.get("paracaidas_desplegado", false))
		_lbl_fase_iss.text = GameState.tr_es_en("ALT: %.1fm | RECUPERACIÓN" % altitud, "ALT: %.1fm | RECOVERY" % altitud)
		_lbl_fase_iss.add_theme_color_override("font_color", OrbitalTheme.PALETTE["accent"])
		_lbl_estacion_com.text = GameState.tr_es_en("PARA: %s | OCÉANO/TIERRA" % ("ABIERTO" if para_on else "[P]"), "CHUTE: %s | OCEAN/LAND" % ("OPEN" if para_on else "[P]"))
		_lbl_estacion_com.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"] if para_on else OrbitalTheme.PALETTE["amber"])
	elif es_luna:
		var altitud: float = float(tel.get("altitud", 0.0))
		_lbl_fase_iss.text = GameState.tr_es_en("ALT: %.1fm | G 1.62" % altitud, "ALT: %.1fm | G 1.62" % altitud)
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
		_lbl_estacion_com.text = "ISS %.0fkg (%.1f,%.1f)" % [est_masa, est_com.x, est_com.y]

	var temp: float = float(tel.get("temperatura", 20.0))
	var senal: float = float(tel.get("senal_tierra", 100.0))
	if apagon:
		_lbl_temp_senal.text = GameState.tr_es_en("TEMP: --- | SEÑAL: 0%", "TEMP: --- | SIG: 0%")
		_lbl_temp_senal.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])
	else:
		_lbl_temp_senal.text = GameState.tr_es_en("TEMP: %.0f°C | SEÑAL: %.0f%%" % [temp, senal], "TEMP: %.0f°C | SIG: %.0f%%" % [temp, senal])
		if (es_sol or es_marte or es_retorno) and temp >= 750.0:
			_lbl_temp_senal.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"])
		elif (es_sol or es_marte or es_retorno) and temp >= 400.0:
			_lbl_temp_senal.add_theme_color_override("font_color", OrbitalTheme.PALETTE["amber"])
		elif temp <= -20.0:
			_lbl_temp_senal.add_theme_color_override("font_color", OrbitalTheme.PALETTE["accent"])
		else:
			_lbl_temp_senal.add_theme_color_override("font_color", OrbitalTheme.PALETTE["text_primary"])

	var integridad := _obtener_integridad_jugador()
	var ciencia: int = int(tel.get("ciencia_obtenida", 0))
	_lbl_ciencia_casco.text = GameState.tr_es_en("CIEN: %d | CASCO: %.0f%%" % [ciencia, integridad], "SCI: %d | HULL: %.0f%%" % [ciencia, integridad])
	_lbl_ciencia_casco.add_theme_color_override("font_color", OrbitalTheme.PALETTE["danger"] if integridad < 50.0 else OrbitalTheme.PALETTE["text_primary"])

	var modo_fino: bool = bool(iss.get("modo_fino_activo", false))
	var thr_pct := roundi(clampf(float(tel.get("throttle", 1.0)), 0.0, 1.0) * 100.0)
	var etapa_idx := maxi(1, int(tel.get("etapa_actual", 1)))
	var hay_mando := not Input.get_connected_joypads().is_empty()
	var etiqueta_fino := "□" if hay_mando else "Shift"
	_lbl_modo_fino.text = "S%d %d%% | RCS[%s]:%s" % [etapa_idx, thr_pct, etiqueta_fino, "ON" if modo_fino else "OFF"]
	_lbl_modo_fino.add_theme_color_override("font_color", OrbitalTheme.PALETTE["emerald"] if modo_fino else OrbitalTheme.PALETTE["text_secondary"])
	_refrescar_subsistemas()

	if _btn_sas != null:
		var sas_on := bool(tel.get("sas_activo", false))
		_btn_sas.text = "SAS: ON [T]" if sas_on else "SAS: OFF [T]"
		OrbitalTheme.apply_button_variant(_btn_sas, "primary" if sas_on else "ghost")
		_btn_sas.focus_mode = Control.FOCUS_NONE

	_actualizar_screen_fx(integridad, apagon, temp, es_sol or es_marte or es_retorno)
	_actualizar_flecha_objetivo(dir_objetivo, dist_objetivo, apagon)


func _actualizar_screen_fx(integridad: float, apagon: bool, temp: float, calor_activo: bool) -> void:
	if _fx_mat == null:
		return
	var tel: Dictionary = GameState.telemetria
	var senal := float(tel.get("senal_tierra", 100.0))
	var blackout := bool(tel.get("blackout_plasma", false))
	var danger := 0.0
	if apagon:
		danger = 0.65
	elif integridad < 60.0:
		danger = clampf((60.0 - integridad) / 55.0, 0.0, 1.0)
	var heat := 0.0
	if calor_activo and temp >= 320.0:
		heat = clampf((temp - 320.0) / 520.0, 0.0, 1.0)
	var frost := clampf((-10.0 - temp) / 65.0, 0.0, 1.0) if temp < -10.0 else 0.0
	var static_fx := 0.72 if (apagon or blackout) else (clampf((45.0 - senal) / 45.0, 0.0, 0.65) if senal < 45.0 else 0.0)
	var aberr := maxf(_aberration_pulse, clampf((50.0 - integridad) / 60.0, 0.0, 0.85) if integridad < 50.0 else 0.0)
	_fx_mat.set_shader_parameter("danger_intensity", danger)
	_fx_mat.set_shader_parameter("heat_intensity", heat)
	_fx_mat.set_shader_parameter("frost_intensity", frost)
	_fx_mat.set_shader_parameter("static_intensity", static_fx)
	_fx_mat.set_shader_parameter("aberration_intensity", aberr)


func _on_explosion_generada(_world_pos: Vector3, escala: float) -> void:
	_aberration_pulse = clampf(0.65 * escala, 0.45, 1.0)


func _actualizar_flecha_objetivo(dir_obj: Vector2, dist_obj: float, apagon: bool) -> void:
	if _offscreen_arrow == null:
		return
	if apagon or dist_obj < 3.5 or dir_obj.length_squared() < 0.01:
		_offscreen_arrow.visible = false
		return
	var vp := get_viewport()
	if vp == null:
		_offscreen_arrow.visible = false
		return
	var sz: Vector2 = vp.get_visible_rect().size
	if sz.x < 100.0 or sz.y < 100.0:
		_offscreen_arrow.visible = false
		return
	var d := dir_obj.normalized()
	# World Y is up, Canvas Y is down
	var screen_dir := Vector2(d.x, -d.y)
	var center := sz * 0.5
	var radius_x := sz.x * 0.42
	var radius_y := sz.y * 0.34
	var pos := center + Vector2(screen_dir.x * radius_x, screen_dir.y * radius_y) - Vector2(14.0, 14.0)
	pos.x = clampf(pos.x, 28.0, sz.x - 56.0)
	pos.y = clampf(pos.y, 128.0, sz.y - 72.0)
	_offscreen_arrow.position = pos
	_offscreen_arrow.rotation = atan2(screen_dir.x, -screen_dir.y)
	_offscreen_arrow.visible = true


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_actualizar_hints_controles()
	_refrescar_telemetria()


func _on_sas_pressed() -> void:
	var nuevo_sas := not bool(GameState.telemetria.get("sas_activo", false))
	GameState.telemetria["sas_activo"] = nuevo_sas
	AudioFX.play_ui("click")
	GameState.stats_actualizados.emit()


func _on_idioma_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_idioma()


func _on_modo_piloto_pressed() -> void:
	AudioFX.play_ui("click")
	GameState.alternar_modo_piloto()


func _on_pausa_pressed() -> void:
	AudioFX.open_pause_menu(true)


func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	_actualizar_controles_idioma()
	_refrescar_telemetria()


func _on_modo_piloto_cambiado(_nuevo_modo: String) -> void:
	_actualizar_controles_idioma()


func _actualizar_controles_idioma() -> void:
	if _btn_idioma != null:
		_btn_idioma.text = GameState.tr_es_en("ES→EN", "EN→ES")
	if _btn_modo_piloto != null:
		var auto := GameState.es_modo_automatico()
		if auto:
			_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Auto [F]", "Pilot: Auto [F]")
			OrbitalTheme.apply_button_variant(_btn_modo_piloto, "success")
		else:
			_btn_modo_piloto.text = GameState.tr_es_en("Piloto: Manual [F]", "Pilot: Manual [F]")
			OrbitalTheme.apply_button_variant(_btn_modo_piloto, "default")
		_btn_modo_piloto.focus_mode = Control.FOCUS_NONE
	if _btn_abortar != null:
		_btn_abortar.text = GameState.tr_es_en("Abortar al Hangar", "Abort to Hangar")
	if _btn_bitacora != null:
		_btn_bitacora.text = GameState.tr_es_en("Log [L]", "Log [L]")
	if _btn_pausa != null:
		_btn_pausa.text = GameState.tr_es_en("Pausa", "Pause")
	if _lbl_bitacora_titulo != null:
		_lbl_bitacora_titulo.text = GameState.tr_es_en("STATUS & BITÁCORA [L]", "SHIP STATUS & LOG [L]")
	if _btn_filtro_todas != null:
		_btn_filtro_todas.text = GameState.tr_es_en("TODAS", "ALL")
		_btn_filtro_info.text = "INFO"
		_btn_filtro_aviso.text = GameState.tr_es_en("AVISO", "WARN")
		_btn_filtro_fallo.text = GameState.tr_es_en("FALLO", "FAIL")
	_actualizar_hints_controles()
	_refrescar_subsistemas()


func _actualizar_hints_controles() -> void:
	if _lbl_controles_hint == null:
		return
	var extra_act := ""
	if GameState.mision_actual == "lado_oscuro":
		extra_act = GameState.tr_es_en(" | R: Repetidor", " | R: Relay")
	elif GameState.mision_actual == "marte" or GameState.mision_actual == "retorno_tierra":
		var tecla_p := "○" if not Input.get_connected_joypads().is_empty() else "P"
		extra_act = GameState.tr_es_en(" | %s: Paracaídas" % tecla_p, " | %s: Chute" % tecla_p)

	if GameState.es_modo_automatico():
		_lbl_controles_hint.text = GameState.tr_es_en(
			"AUTOPILOTO ACTIVO [F]: Control automático | L: Bitácora | C: Cámara | Esc: Pausa",
			"AUTOPILOT ACTIVE [F]: Automated flight | L: Log | C: Camera | Esc: Pause"
		)
	elif Input.get_connected_joypads().is_empty():
		_lbl_controles_hint.text = GameState.tr_es_en(
			"WASD: Empuje | Q/E: Rot | Shift/Z: Throttle | Esp: Etapa | T/V: SAS | F: Auto | L: Log%s" % extra_act,
			"WASD: Thrust | Q/E: Rot | Shift/Z: Throttle | Space: Stage | T/V: SAS | F: Auto | L: Log%s" % extra_act
		)
	else:
		_lbl_controles_hint.text = GameState.tr_es_en(
			"Stick Izq/R2: Empuje | Stick Der/L1-R1: Rot | □: Fino | ✕: Etapa | F: Auto | L: Log | △: Cám%s" % extra_act,
			"Stick Izq/R2: Thrust | R-Stick/L1-R1: Rot | □: Fine | ✕: Stage | F: Auto | L: Log | △: Cam%s" % extra_act
		)


func _flecha_para_vector(v: Vector2) -> String:
	if v.length_squared() < 0.0001:
		return "•"
	var ang := atan2(v.y, v.x)
	var idx := posmod(int(round(ang / (TAU / 8.0))), 8)
	return FLECHAS_DIR[idx]


func _obtener_integridad_jugador() -> float:
	var integridad := 100.0
	var jugadores := get_tree().get_nodes_in_group("jugador")
	if not jugadores.is_empty() and jugadores[0].has_method("obtener_integridad"):
		integridad = float(jugadores[0].obtener_integridad())
	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm != null:
		var ests: Variant = chm.get("estados_piezas")
		if ests is Dictionary:
			if ests.is_empty():
				if not jugadores.is_empty() and not (jugadores[0] as Node3D).visible:
					return 0.0
			elif not ests.has(Vector2i.ZERO):
				return 0.0
			else:
				var sum_h := 0.0
				for v in ests.values():
					sum_h += float((v as Dictionary).get("salud", 100.0))
				integridad = minf(integridad, sum_h / float(ests.size()))
	return integridad


func _on_alerta_mision(mensaje: String, tipo: String) -> void:
	if _alerta_activa and mensaje == _ultimo_mensaje_activo:
		return
	if _cola_alertas.size() >= 4:
		_cola_alertas.pop_front()
	_cola_alertas.append({"msg": mensaje, "tipo": tipo})
	if not _alerta_activa:
		_mostrar_siguiente_alerta()


func _mostrar_siguiente_alerta() -> void:
	if _cola_alertas.is_empty():
		_alerta_activa = false
		_ultimo_mensaje_activo = ""
		return
	var entry: Dictionary = _cola_alertas.pop_front()
	var mensaje: String = str(entry.get("msg", ""))
	var tipo: String = str(entry.get("tipo", "info"))
	_alerta_activa = true
	_ultimo_mensaje_activo = mensaje
	AudioFX.play_alert(tipo)

	_lbl_alerta.text = mensaje
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(8)
	style.set_border_width_all(2)
	style.set_content_margin_all(8)

	match tipo:
		"danger":
			style.bg_color = Color(0.28, 0.06, 0.08, 0.95)
			style.border_color = OrbitalTheme.PALETTE["danger"]
			_lbl_alerta.add_theme_color_override("font_color", Color(1.0, 0.88, 0.88))
			if _alert_icon != null:
				_alert_icon.texture = OrbitalIcons.get_icon("danger", 18, OrbitalTheme.PALETTE["danger"])
		"warning":
			style.bg_color = Color(0.25, 0.17, 0.04, 0.95)
			style.border_color = OrbitalTheme.PALETTE["amber"]
			_lbl_alerta.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
			if _alert_icon != null:
				_alert_icon.texture = OrbitalIcons.get_icon("warn", 18, OrbitalTheme.PALETTE["amber"])
		_:
			style.bg_color = Color(0.05, 0.16, 0.26, 0.95)
			style.border_color = OrbitalTheme.PALETTE["accent"]
			_lbl_alerta.add_theme_color_override("font_color", OrbitalTheme.PALETTE["text_primary"])
			if _alert_icon != null:
				_alert_icon.texture = OrbitalIcons.get_icon("info", 18, OrbitalTheme.PALETTE["accent"])

	_panel_alerta.add_theme_stylebox_override("panel", style)
	_panel_alerta.visible = true
	_panel_alerta.modulate.a = 0.0

	if _alerta_tween != null and _alerta_tween.is_valid():
		_alerta_tween.kill()
	_alerta_tween = create_tween()
	_alerta_tween.tween_property(_panel_alerta, "modulate:a", 1.0, 0.16)
	_alerta_tween.tween_interval(2.0)
	_alerta_tween.tween_property(_panel_alerta, "modulate:a", 0.0, 0.45)
	_alerta_tween.finished.connect(func() -> void:
		if is_instance_valid(_panel_alerta):
			_panel_alerta.visible = false
		_mostrar_siguiente_alerta()
	)


func mostrar_banner_resultado(exito: bool, subtitulo: String = "") -> void:
	if _banner_resultado == null:
		return
	AudioFX.stop_all_loops()
	AudioFX.play_ui("success" if exito else "fail")
	var accent := OrbitalTheme.PALETTE["emerald"] if exito else OrbitalTheme.PALETTE["danger"]
	var bg := Color(0.03, 0.18, 0.14, 0.94) if exito else Color(0.24, 0.05, 0.07, 0.94)
	_banner_resultado.add_theme_stylebox_override("panel", OrbitalTheme.make_box(bg, accent, 2, 10, 18, 12, 0.5))
	_lbl_banner_titulo.text = GameState.tr_es_en("MISIÓN COMPLETADA", "MISSION ACCOMPLISHED") if exito else GameState.tr_es_en("MISIÓN FALLIDA", "MISSION FAILED")
	_lbl_banner_titulo.add_theme_color_override("font_color", accent.lightened(0.25))
	_lbl_banner_sub.text = subtitulo if subtitulo != "" else GameState.tr_es_en("Compilando reporte de ingeniería...", "Compiling engineering report...")
	_lbl_banner_sub.add_theme_color_override("font_color", OrbitalTheme.PALETTE["text_primary"])
	_banner_resultado.visible = true
	_banner_resultado.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_banner_resultado, "modulate:a", 1.0, 0.25)


func _on_abortar_pressed() -> void:
	AudioFX.play_ui("click")
	if DisplayServer.get_name() == "headless":
		AudioFX.stop_all_loops()
		if ResourceLoader.exists(GameState.SCENE_HANGAR):
			get_tree().change_scene_to_file(GameState.SCENE_HANGAR)
		return
	if _confirm_abort == null:
		_confirm_abort = ConfirmationDialog.new()
		_confirm_abort.confirmed.connect(func() -> void:
			AudioFX.stop_all_loops()
			if ResourceLoader.exists(GameState.SCENE_HANGAR):
				AudioFX.transition_to_scene(GameState.SCENE_HANGAR)
		)
		add_child(_confirm_abort)
	_confirm_abort.title = GameState.tr_es_en("Abortar Misión", "Abort Mission")
	_confirm_abort.dialog_text = GameState.tr_es_en(
		"¿Abortar el vuelo actual y regresar al Hangar?",
		"Abort the current flight and return to the Hangar?"
	)
	_confirm_abort.ok_button_text = GameState.tr_es_en("Abortar", "Abort")
	_confirm_abort.cancel_button_text = GameState.tr_es_en("Continuar", "Continue")
	_confirm_abort.popup_centered()


func toggle_bitacora() -> void:
	_bitacora_abierta = not _bitacora_abierta
	if _panel_bitacora != null:
		_panel_bitacora.visible = _bitacora_abierta
	if _btn_bitacora != null:
		OrbitalTheme.apply_button_variant(_btn_bitacora, "primary" if _bitacora_abierta else "ghost")
		_btn_bitacora.focus_mode = Control.FOCUS_NONE
	if _bitacora_abierta:
		_refrescar_subsistemas()
		_refrescar_bitacora()


func _on_filtro_bitacora(filtro: String) -> void:
	_filtro_bitacora = filtro
	AudioFX.play_ui("click")
	_refrescar_bitacora()


func _on_log_agregado(_entrada: Dictionary) -> void:
	if _bitacora_abierta:
		_refrescar_bitacora()


func _refrescar_subsistemas() -> void:
	if _lbl_subsistemas == null:
		return
	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm == null or not chm.has_method("obtener_resumen_subsistemas"):
		_lbl_subsistemas.text = GameState.tr_es_en("Subsistemas: 100%", "Subsystems: 100%")
		return
	var r: Dictionary = chm.obtener_resumen_subsistemas()
	var fugas := int(r.get("fugas_activas", 0))
	var leak_tag := (GameState.tr_es_en(" | FUGAS:%d" % fugas, " | LEAKS:%d" % fugas)) if fugas > 0 else ""
	_lbl_subsistemas.text = GameState.tr_es_en(
		"Prop:%d%% Estr:%d%% Térm:%d%% Ener:%d%% Cien:%d%%%s" % [
			roundi(float(r.get("propulsion", 100.0))),
			roundi(float(r.get("estructura", 100.0))),
			roundi(float(r.get("termica", 100.0))),
			roundi(float(r.get("energia", 100.0))),
			roundi(float(r.get("ciencia", 100.0))),
			leak_tag
		],
		"Prop:%d%% Struct:%d%% Therm:%d%% Pow:%d%% Sci:%d%%%s" % [
			roundi(float(r.get("propulsion", 100.0))),
			roundi(float(r.get("estructura", 100.0))),
			roundi(float(r.get("termica", 100.0))),
			roundi(float(r.get("energia", 100.0))),
			roundi(float(r.get("ciencia", 100.0))),
			leak_tag
		]
	)
	var avg := float(r.get("promedio_total", 100.0))
	_lbl_subsistemas.add_theme_color_override(
		"font_color",
		OrbitalTheme.PALETTE["danger"] if (avg < 55.0 or fugas > 0) else (OrbitalTheme.PALETTE["amber"] if avg < 85.0 else Color(0.78, 0.94, 0.96))
	)


func _refrescar_bitacora() -> void:
	if _bitacora_vbox == null:
		return
	for c in _bitacora_vbox.get_children():
		_bitacora_vbox.remove_child(c)
		c.queue_free()

	var bus := get_node_or_null("/root/MissionLogBus")
	var entradas: Array = bus.obtener_entradas(_filtro_bitacora) if (bus != null and bus.has_method("obtener_entradas")) else []
	if entradas.is_empty():
		var empty := Label.new()
		empty.text = GameState.tr_es_en("Sin eventos registrados en este filtro.", "No events recorded for this filter.")
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", OrbitalTheme.PALETTE["text_secondary"])
		_bitacora_vbox.add_child(empty)
		return

	var start_idx := maxi(0, entradas.size() - 40)
	for i in range(entradas.size() - 1, start_idx - 1, -1):
		var ent: Dictionary = entradas[i]
		var sev := str(ent.get("severidad", "INFO"))
		var ts := str(ent.get("timestamp", "T+00:00"))
		var msg := str(ent.get("mensaje", ""))
		var row := Label.new()
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_font_size_override("font_size", 11)
		row.text = "[%s] [%s] %s" % [ts, sev, msg]
		var col := OrbitalTheme.PALETTE["danger"] if sev == "FALLO" else (OrbitalTheme.PALETTE["amber"] if sev == "AVISO" else Color(0.84, 0.94, 1.0))
		row.add_theme_color_override("font_color", col)
		_bitacora_vbox.add_child(row)
