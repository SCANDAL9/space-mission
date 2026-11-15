extends Control

## Global Pause & Settings modal overlay for Odisea Orbital.
## Accessible from flight via Esc / Start / HUD Pause button, and as Settings from Selector/Hangar.

const OrbitalThemeScript := preload("res://assets/ui/OrbitalTheme.gd")
const OrbitalIconsScript := preload("res://assets/ui/OrbitalIcons.gd")

@onready var _backdrop: ColorRect = $Backdrop
@onready var _card: PanelContainer = $Center/Card
@onready var _lbl_title: Label = %PauseTitulo
@onready var _lbl_subtitle: Label = %PauseSubtitulo
@onready var _lbl_master: Label = %LblVolMaster
@onready var _sld_master: HSlider = %SldVolMaster
@onready var _lbl_sfx: Label = %LblVolSFX
@onready var _sld_sfx: HSlider = %SldVolSFX
@onready var _lbl_music: Label = %LblVolMusica
@onready var _sld_music: HSlider = %SldVolMusica
@onready var _chk_vib: CheckButton = %ChkVibracion
@onready var _chk_motion: CheckButton = %ChkReducirMov
@onready var _btn_resume: Button = %BtnReanudar
@onready var _btn_retry: Button = %BtnReintentarRapido
@onready var _btn_hangar: Button = %BtnIrHangar
@onready var _btn_selector: Button = %BtnIrSelector

var _allow_mission_actions: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_styles()
	_sync_from_settings()
	_actualizar_textos()

	_sld_master.value_changed.connect(func(val: float):
		GameState.actualizar_setting("volumen_master", val)
	)
	_sld_sfx.value_changed.connect(func(val: float):
		GameState.actualizar_setting("volumen_sfx", val)
	)
	if _sld_music != null:
		_sld_music.value_changed.connect(func(val: float):
			GameState.actualizar_setting("volumen_musica", val)
		)
	_chk_vib.toggled.connect(func(on: bool):
		GameState.actualizar_setting("vibracion", on)
	)
	_chk_motion.toggled.connect(func(on: bool):
		GameState.actualizar_setting("reducir_movimiento", on)
	)
	_btn_resume.pressed.connect(_on_resume)
	_btn_retry.pressed.connect(_on_retry)
	_btn_hangar.pressed.connect(_on_hangar)
	_btn_selector.pressed.connect(_on_selector)

	if not GameState.idioma_cambiado.is_connected(_on_idioma_cambiado):
		GameState.idioma_cambiado.connect(_on_idioma_cambiado)


func abrir(allow_abort: bool = true) -> void:
	_allow_mission_actions = allow_abort
	get_tree().paused = true
	AudioFX.stop_all_loops()
	_btn_retry.visible = allow_abort
	_btn_hangar.visible = allow_abort
	_sync_from_settings()
	_actualizar_textos()
	visible = true
	_btn_resume.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause_game") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_resume()


func _apply_styles() -> void:
	_card.add_theme_stylebox_override("panel", OrbitalThemeScript.make_card_style(OrbitalThemeScript.PALETTE["accent_soft"], OrbitalThemeScript.PALETTE["bg_panel"], 12))
	OrbitalThemeScript.apply_button_variant(_btn_resume, "primary")
	OrbitalThemeScript.apply_button_variant(_btn_retry, "warning")
	OrbitalThemeScript.apply_button_variant(_btn_hangar, "default")
	OrbitalThemeScript.apply_button_variant(_btn_selector, "ghost")


func _sync_from_settings() -> void:
	_sld_master.set_value_no_signal(float(GameState.settings.get("volumen_master", 0.85)))
	_sld_sfx.set_value_no_signal(float(GameState.settings.get("volumen_sfx", 0.90)))
	if _sld_music != null:
		_sld_music.set_value_no_signal(float(GameState.settings.get("volumen_musica", 0.75)))
	_chk_vib.set_pressed_no_signal(bool(GameState.settings.get("vibracion", true)))
	_chk_motion.set_pressed_no_signal(bool(GameState.settings.get("reducir_movimiento", false)))


func _on_idioma_cambiado(_lang: String) -> void:
	_actualizar_textos()


func _actualizar_textos() -> void:
	_lbl_title.text = GameState.tr_ui("pause_title") if _allow_mission_actions else GameState.tr_ui("settings_title")
	_lbl_subtitle.text = GameState.tr_ui("pause_subtitle")
	_lbl_master.text = GameState.tr_ui("set_master_vol")
	_lbl_sfx.text = GameState.tr_ui("set_sfx_vol")
	if _lbl_music != null:
		_lbl_music.text = GameState.tr_ui("set_music_vol")
	_chk_vib.text = GameState.tr_ui("set_vibration")
	_chk_motion.text = GameState.tr_ui("set_reduce_motion")
	_btn_resume.text = GameState.tr_ui("pause_resume")
	_btn_retry.text = GameState.tr_ui("pause_retry")
	_btn_hangar.text = GameState.tr_ui("rep_hangar")
	_btn_selector.text = GameState.tr_ui("rep_selector") if _allow_mission_actions else GameState.tr_ui("btn_close")


func _on_resume() -> void:
	AudioFX.play_ui("click")
	AudioFX.close_pause_menu()


func _on_retry() -> void:
	AudioFX.play_ui("confirm")
	var cfg: Dictionary = GameState.obtener_config_mision_actual()
	var scene_path := str(cfg.get("escena", GameState.SCENE_HANGAR))
	GameState.preparar_vuelo()
	AudioFX.transition_to_scene(scene_path)


func _on_hangar() -> void:
	AudioFX.play_ui("click")
	AudioFX.transition_to_scene(GameState.SCENE_HANGAR)


func _on_selector() -> void:
	AudioFX.play_ui("click")
	if not _allow_mission_actions:
		AudioFX.close_pause_menu()
		return
	AudioFX.transition_to_scene(GameState.SCENE_SELECTOR)
