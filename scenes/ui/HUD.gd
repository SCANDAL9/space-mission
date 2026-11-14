extends CanvasLayer

## Live flight telemetry HUD reading GameState.telemetria, GameState.iss_progreso,
## and listening to GameState.alerta_mision and GameState.stats_actualizados.

const FASES_NOMBRES := ["Energía", "Habitación", "Laboratorio", "Completada"]

@onready var _lbl_velocidad: Label = %LblVelocidad
@onready var _lbl_distancia: Label = %LblDistancia
@onready var _lbl_combustible: Label = %LblCombustible
@onready var _lbl_energia: Label = %LblEnergia
@onready var _lbl_fase_iss: Label = %LblFaseISS
@onready var _lbl_estacion_com: Label = %LblEstacionCoM
@onready var _lbl_temp_senal: Label = %LblTempSenal
@onready var _lbl_ciencia_casco: Label = %LblCienciaCasco
@onready var _lbl_modo_fino: Label = %LblModoFino
@onready var _btn_abortar: Button = %BtnAbortar
@onready var _panel_alerta: PanelContainer = %PanelAlerta
@onready var _lbl_alerta: Label = %LblAlerta

var _alerta_tween: Tween = null


func _ready() -> void:
	if not GameState.stats_actualizados.is_connected(_refrescar_telemetria):
		GameState.stats_actualizados.connect(_refrescar_telemetria)
	if not GameState.alerta_mision.is_connected(_on_alerta_mision):
		GameState.alerta_mision.connect(_on_alerta_mision)

	_btn_abortar.pressed.connect(_on_abortar_pressed)
	_panel_alerta.visible = false
	_refrescar_telemetria()


func _process(_delta: float) -> void:
	_refrescar_telemetria()


func _refrescar_telemetria() -> void:
	var tel: Dictionary = GameState.telemetria
	var iss: Dictionary = GameState.iss_progreso

	var vel_vec: Vector2 = tel.get("velocidad", Vector2.ZERO)
	var rapidez: float = vel_vec.length()
	_lbl_velocidad.text = "VEL: %.2f m/s" % rapidez

	if GameState.mision_actual == "iss":
		if rapidez < 0.5:
			_lbl_velocidad.add_theme_color_override("font_color", Color(0.32, 0.95, 0.65))
		elif rapidez < 1.5:
			_lbl_velocidad.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
		else:
			_lbl_velocidad.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
	else:
		_lbl_velocidad.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))

	var dist: float = float(iss.get("distancia_puerto", 0.0))
	_lbl_distancia.text = "PUERTO: %.2f m" % dist

	var comb: float = float(tel.get("combustible", 0.0))
	var comb_max: float = float(tel.get("combustible_max", 0.0))
	_lbl_combustible.text = "COMB: %.0f / %.0f" % [comb, comb_max]
	_lbl_combustible.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35) if comb <= 10.0 else Color(0.92, 0.96, 1.0))

	var eng: float = float(tel.get("energia", 0.0))
	var eng_max: float = float(tel.get("energia_max", 0.0))
	_lbl_energia.text = "ENERGÍA: %.0f / %.0f" % [eng, eng_max]
	_lbl_energia.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35) if eng <= 15.0 else Color(0.92, 0.96, 1.0))

	var fase_idx: int = clampi(int(iss.get("fase_actual", 0)), 0, FASES_NOMBRES.size() - 1)
	var fase_mostrar := mini(fase_idx + 1, 3)
	_lbl_fase_iss.text = "FASE ISS: %d/3 (%s)" % [fase_mostrar, FASES_NOMBRES[fase_idx]]

	var est_com: Vector2 = iss.get("estacion_centro_masa", Vector2.ZERO)
	var est_masa: float = float(iss.get("estacion_masa", 1200.0))
	_lbl_estacion_com.text = "ISS %.0fkg | CoM (%.2f, %.2f)" % [est_masa, est_com.x, est_com.y]

	var temp: float = float(tel.get("temperatura", 20.0))
	var senal: float = float(tel.get("senal_tierra", 100.0))
	_lbl_temp_senal.text = "TEMP: %.0f°C | SEÑAL: %.0f%%" % [temp, senal]

	var integridad := _obtener_integridad_jugador()
	var ciencia: int = int(tel.get("ciencia_obtenida", 0))
	_lbl_ciencia_casco.text = "CIENCIA: %d | CASCO: %.0f%%" % [ciencia, integridad]

	var modo_fino: bool = bool(iss.get("modo_fino_activo", false))
	_lbl_modo_fino.text = "RCS FINO [Shift]: %s" % ("ON" if modo_fino else "OFF")
	_lbl_modo_fino.add_theme_color_override("font_color", Color(0.32, 0.95, 0.72) if modo_fino else Color(0.76, 0.82, 0.9))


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
