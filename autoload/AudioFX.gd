extends Node

## Procedural Web/PCM Audio Synthesizer, Gamepad Haptics, Scene Fade Transitions,
## and Pause/Settings Overlay trigger for Odisea Orbital.

const SAMPLE_RATE := 22050
const SCENE_PAUSE := "res://scenes/ui/PauseMenu.tscn"

var _ui_player: AudioStreamPlayer
var _alert_player: AudioStreamPlayer
var _thrust_player: AudioStreamPlayer
var _rcs_player: AudioStreamPlayer

var _streams: Dictionary = {}
var _transition_layer: CanvasLayer
var _fade_rect: ColorRect
var _transitioning: bool = false
var _pause_instance: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_streams()
	_setup_players()
	_setup_transition_layer()


func _build_streams() -> void:
	_streams["hover"] = _synth_tone(640.0, 760.0, 0.045, 0.14, "sine")
	_streams["click"] = _synth_tone(480.0, 620.0, 0.065, 0.22, "triangle")
	_streams["confirm"] = _synth_chord([440.0, 554.37, 659.25], 0.16, 0.24)
	_streams["error"] = _synth_tone(240.0, 145.0, 0.18, 0.28, "saw")
	_streams["snap"] = _synth_tone(320.0, 720.0, 0.09, 0.28, "triangle")
	_streams["remove"] = _synth_tone(420.0, 210.0, 0.08, 0.20, "sine")
	_streams["alert_info"] = _synth_tone(587.33, 880.0, 0.11, 0.20, "sine")
	_streams["alert_warning"] = _synth_tone(520.0, 390.0, 0.16, 0.26, "triangle")
	_streams["alert_danger"] = _synth_tone(340.0, 180.0, 0.24, 0.34, "saw")
	_streams["deploy"] = _synth_chord([293.66, 440.0, 587.33], 0.24, 0.28)
	_streams["success"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.42, 0.26)
	_streams["fail"] = _synth_chord([220.0, 207.65, 164.81], 0.45, 0.30)
	_streams["thrust_loop"] = _synth_noise_loop(0.75, 110.0, 0.32)
	_streams["rcs_loop"] = _synth_noise_loop(0.45, 780.0, 0.16)


func _setup_players() -> void:
	_ui_player = AudioStreamPlayer.new()
	_ui_player.name = "UIPlayer"
	add_child(_ui_player)

	_alert_player = AudioStreamPlayer.new()
	_alert_player.name = "AlertPlayer"
	add_child(_alert_player)

	_thrust_player = AudioStreamPlayer.new()
	_thrust_player.name = "ThrustLoopPlayer"
	_thrust_player.stream = _streams.get("thrust_loop")
	add_child(_thrust_player)

	_rcs_player = AudioStreamPlayer.new()
	_rcs_player.name = "RcsLoopPlayer"
	_rcs_player.stream = _streams.get("rcs_loop")
	add_child(_rcs_player)


func _setup_transition_layer() -> void:
	_transition_layer = CanvasLayer.new()
	_transition_layer.name = "TransitionLayer"
	_transition_layer.layer = 120
	add_child(_transition_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = Color(0.03, 0.05, 0.09, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.visible = false
	_transition_layer.add_child(_fade_rect)


func _effective_gain() -> float:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return 0.0
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not ("settings" in gs):
		return 0.85
	return clampf(float(gs.settings.get("volumen_master", 0.85)) * float(gs.settings.get("volumen_sfx", 0.9)), 0.0, 1.0)


func _gain_to_db(gain: float) -> float:
	if gain <= 0.01:
		return -80.0
	return linear_to_db(gain)


func play_ui(id: String) -> void:
	var gain := _effective_gain()
	if gain <= 0.01 or not _streams.has(id) or _ui_player == null:
		return
	_ui_player.stream = _streams[id]
	_ui_player.volume_db = _gain_to_db(gain * 0.75)
	_ui_player.pitch_scale = randf_range(0.97, 1.03)
	_ui_player.play()


func play_alert(tipo: String) -> void:
	var key := "alert_info"
	if tipo == "warning":
		key = "alert_warning"
	elif tipo == "danger":
		key = "alert_danger"
		trigger_rumble(0.35, 0.55, 0.22)
	var gain := _effective_gain()
	if gain <= 0.01 or not _streams.has(key) or _alert_player == null:
		return
	_alert_player.stream = _streams[key]
	_alert_player.volume_db = _gain_to_db(gain * 0.85)
	_alert_player.play()


func set_thruster_loop(main_power: float, rcs_power: float) -> void:
	var gain := _effective_gain()
	if _thrust_player == null or _rcs_player == null:
		return
	if gain <= 0.01 or get_tree().paused:
		if _thrust_player.playing:
			_thrust_player.stop()
		if _rcs_player.playing:
			_rcs_player.stop()
		return

	if main_power > 0.05:
		if not _thrust_player.playing:
			_thrust_player.play()
		_thrust_player.volume_db = _gain_to_db(gain * clampf(main_power, 0.1, 1.0) * 0.55)
		_thrust_player.pitch_scale = lerpf(0.85, 1.18, clampf(main_power, 0.0, 1.0))
	elif _thrust_player.playing:
		_thrust_player.stop()

	if rcs_power > 0.05:
		if not _rcs_player.playing:
			_rcs_player.play()
		_rcs_player.volume_db = _gain_to_db(gain * clampf(rcs_power, 0.1, 1.0) * 0.35)
	elif _rcs_player.playing:
		_rcs_player.stop()


func stop_all_loops() -> void:
	if _thrust_player and _thrust_player.playing:
		_thrust_player.stop()
	if _rcs_player and _rcs_player.playing:
		_rcs_player.stop()


func trigger_rumble(weak: float, strong: float, duration: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs and "settings" in gs and not bool(gs.settings.get("vibracion", true)):
		return
	var joy_ids := Input.get_connected_joypads()
	if joy_ids.is_empty():
		return
	Input.start_joy_vibration(int(joy_ids[0]), clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), maxf(0.05, duration))


func transition_to_scene(scene_path: String) -> void:
	stop_all_loops()
	get_tree().paused = false
	close_pause_menu()
	var gs := get_node_or_null("/root/GameState")
	var reduce_motion := false
	if gs and "settings" in gs:
		reduce_motion = bool(gs.settings.get("reducir_movimiento", false))
	if DisplayServer.get_name() == "headless" or reduce_motion or _transitioning:
		get_tree().change_scene_to_file(scene_path)
		return
	_transitioning = true
	_fade_rect.visible = true
	_fade_rect.color = Color(0.03, 0.05, 0.09, 0.0)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.92, 0.16)
	tw.tween_callback(func():
		get_tree().change_scene_to_file(scene_path)
	)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.20)
	tw.tween_callback(func():
		_fade_rect.visible = false
		_transitioning = false
	)


func open_pause_menu(allow_abort: bool = true) -> void:
	if _pause_instance != null and is_instance_valid(_pause_instance):
		_pause_instance.visible = true
		if _pause_instance.has_method("abrir"):
			_pause_instance.abrir(allow_abort)
		return
	if not ResourceLoader.exists(SCENE_PAUSE):
		return
	var packed := load(SCENE_PAUSE) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	if host == null:
		return
	var canvas := CanvasLayer.new()
	canvas.name = "PauseOverlayLayer"
	canvas.layer = 110
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(canvas)
	canvas.add_child(inst)
	_pause_instance = inst
	if inst.has_method("abrir"):
		inst.abrir(allow_abort)


func close_pause_menu() -> void:
	if _pause_instance != null and is_instance_valid(_pause_instance):
		var parent := _pause_instance.get_parent()
		_pause_instance.queue_free()
		if parent and parent.name == "PauseOverlayLayer":
			parent.queue_free()
	_pause_instance = null
	get_tree().paused = false


func _synth_tone(f_start: float, f_end: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var n := maxi(16, int(dur * SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sample := 0.0
		match wave:
			"triangle":
				sample = 2.0 * absf(2.0 * (phase / TAU - floorf(phase / TAU + 0.5))) - 1.0
			"saw":
				sample = 2.0 * (phase / TAU - floorf(phase / TAU + 0.5))
			_:
				sample = sin(phase)
		var env := minf(1.0, t * 12.0) * pow(1.0 - t, 1.4)
		var v := int(clampf(sample * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav


func _synth_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(16, int(dur * SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(n)
		var time_s := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for f in freqs:
			acc += sin(TAU * float(f) * time_s)
		acc /= maxf(1.0, float(freqs.size()))
		var env := minf(1.0, t * 14.0) * pow(1.0 - t, 1.35)
		var v := int(clampf(acc * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav


func _synth_noise_loop(dur: float, lp_hz: float, amp: float) -> AudioStreamWAV:
	var n := maxi(64, int(dur * SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lp_hz) + 77
	var dt := 1.0 / float(SAMPLE_RATE)
	var rc := 1.0 / (TAU * maxf(20.0, lp_hz))
	var alpha := dt / (rc + dt)
	var prev := 0.0
	for i in range(n):
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev + alpha * (white - prev)
		var v := int(clampf(prev * amp * 2.5, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav
