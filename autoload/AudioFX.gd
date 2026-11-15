extends Node

## Procedural Audio Synthesizer, Multi-Bus Mixer (Master / SFX_Mundo / SFX_Cabina_UI / Ambiente_Musica),
## Dynamic Vacuum LowPass Filter, Adaptive Music Stems, Gamepad Haptics, Scene Fade Transitions,
## and Pause/Settings Overlay trigger for Odisea Orbital.

const SAMPLE_RATE := 22050
const SCENE_PAUSE := "res://scenes/ui/PauseMenu.tscn"

const BUS_MASTER := "Master"
const BUS_WORLD := "SFX_Mundo"
const BUS_UI := "SFX_Cabina_UI"
const BUS_MUSIC := "Ambiente_Musica"

var _ui_player: AudioStreamPlayer
var _alert_player: AudioStreamPlayer
var _fx_player: AudioStreamPlayer
var _thrust_player: AudioStreamPlayer
var _rcs_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _music_base_player: AudioStreamPlayer
var _music_tension_player: AudioStreamPlayer

var _streams: Dictionary = {}
var _transition_layer: CanvasLayer
var _fade_rect: ColorRect
var _transitioning: bool = false
var _pause_instance: Control = null
var _world_lp_filter: AudioEffectLowPassFilter = null
var _world_lp_cutoff_hz: float = 18000.0
var _music_state: String = "hangar"
var _music_tension: float = 0.0
var _last_fx_played: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_build_streams()
	_setup_players()
	_setup_transition_layer()
	apply_bus_volumes()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("settings_cambiados") and not gs.settings_cambiados.is_connected(apply_bus_volumes):
		gs.settings_cambiados.connect(apply_bus_volumes)


func _ensure_bus(bus_name: String, send_to: String = BUS_MASTER) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
	if bus_name != BUS_MASTER and AudioServer.get_bus_index(send_to) != -1:
		AudioServer.set_bus_send(idx, send_to)
	return idx


func _setup_buses() -> void:
	var world_idx := _ensure_bus(BUS_WORLD, BUS_MASTER)
	_ensure_bus(BUS_UI, BUS_MASTER)
	_ensure_bus(BUS_MUSIC, BUS_MASTER)

	_world_lp_filter = null
	for i in range(AudioServer.get_bus_effect_count(world_idx)):
		var fx := AudioServer.get_bus_effect(world_idx, i)
		if fx is AudioEffectLowPassFilter:
			_world_lp_filter = fx
			break
	if _world_lp_filter == null:
		_world_lp_filter = AudioEffectLowPassFilter.new()
		_world_lp_filter.cutoff_hz = _world_lp_cutoff_hz
		_world_lp_filter.resonance = 0.6
		AudioServer.add_bus_effect(world_idx, _world_lp_filter, 0)


func apply_bus_volumes() -> void:
	var m_gain := 0.85
	var s_gain := 0.90
	var mu_gain := 0.75
	var gs := get_node_or_null("/root/GameState")
	if gs != null and "settings" in gs:
		m_gain = clampf(float(gs.settings.get("volumen_master", 0.85)), 0.0, 1.0)
		s_gain = clampf(float(gs.settings.get("volumen_sfx", 0.90)), 0.0, 1.0)
		mu_gain = clampf(float(gs.settings.get("volumen_musica", 0.75)), 0.0, 1.0)
	var m_idx := AudioServer.get_bus_index(BUS_MASTER)
	var w_idx := AudioServer.get_bus_index(BUS_WORLD)
	var u_idx := AudioServer.get_bus_index(BUS_UI)
	var mu_idx := AudioServer.get_bus_index(BUS_MUSIC)
	if m_idx != -1:
		AudioServer.set_bus_volume_db(m_idx, _gain_to_db(m_gain))
	if w_idx != -1:
		AudioServer.set_bus_volume_db(w_idx, _gain_to_db(s_gain))
	if u_idx != -1:
		AudioServer.set_bus_volume_db(u_idx, _gain_to_db(s_gain))
	if mu_idx != -1:
		AudioServer.set_bus_volume_db(mu_idx, _gain_to_db(mu_gain * 0.65))


func update_atmosphere_filter(rho: float, _q_dyn: float = 0.0) -> float:
	# En vacío (rho <= 0.005) el filtro pasa-bajos atenúa frecuencias altas a ~450 Hz (sonido interno estructural)
	var atm_ratio := clampf(rho / 0.15, 0.0, 1.0)
	_world_lp_cutoff_hz = lerpf(450.0, 18000.0, atm_ratio)
	if _world_lp_filter != null:
		_world_lp_filter.cutoff_hz = _world_lp_cutoff_hz
	return _world_lp_cutoff_hz


func get_world_lp_cutoff_hz() -> float:
	return _world_lp_cutoff_hz


func get_available_fx_cues() -> PackedStringArray:
	return PackedStringArray(_streams.keys())


func _build_streams() -> void:
	# UI & Alerts (Cabina)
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

	# World Physical SFX cues
	_streams["ignition"] = _synth_burst_mix(85.0, 220.0, 0.28, 0.42)
	_streams["shutdown"] = _synth_tone(180.0, 62.0, 0.22, 0.28, "triangle")
	_streams["stage_sep"] = _synth_burst_mix(140.0, 420.0, 0.24, 0.40)
	_streams["impact"] = _synth_burst_mix(65.0, 145.0, 0.22, 0.46)
	_streams["latch_iss"] = _synth_chord([240.0, 480.0, 960.0], 0.20, 0.32)
	_streams["chute_snap"] = _synth_burst_mix(360.0, 920.0, 0.26, 0.38)
	_streams["cme_roar"] = _synth_burst_mix(90.0, 280.0, 0.55, 0.44)
	_streams["splashdown"] = _synth_burst_mix(240.0, 620.0, 0.42, 0.42)
	_streams["leak_hiss"] = _synth_noise_loop(0.35, 2200.0, 0.14)
	_streams["static_noise"] = _synth_noise_loop(0.30, 3400.0, 0.16)
	_streams["explosion"] = _synth_burst_mix(45.0, 195.0, 0.52, 0.55)

	# Loops & Adaptive Ambient Stems
	_streams["thrust_loop"] = _synth_noise_loop(0.75, 110.0, 0.32)
	_streams["rcs_loop"] = _synth_noise_loop(0.45, 780.0, 0.16)
	_streams["wind_loop"] = _synth_noise_loop(0.85, 520.0, 0.20)
	_streams["music_base"] = _synth_ambient_pad([110.0, 164.81, 220.0, 261.63], 3.2, 0.14)
	_streams["music_tension"] = _synth_ambient_pad([146.83, 207.65, 293.66], 2.4, 0.16)


func _setup_players() -> void:
	_ui_player = AudioStreamPlayer.new()
	_ui_player.name = "UIPlayer"
	_ui_player.bus = BUS_UI
	add_child(_ui_player)

	_alert_player = AudioStreamPlayer.new()
	_alert_player.name = "AlertPlayer"
	_alert_player.bus = BUS_UI
	add_child(_alert_player)

	_fx_player = AudioStreamPlayer.new()
	_fx_player.name = "WorldFXPlayer"
	_fx_player.bus = BUS_WORLD
	add_child(_fx_player)

	_thrust_player = AudioStreamPlayer.new()
	_thrust_player.name = "ThrustLoopPlayer"
	_thrust_player.bus = BUS_WORLD
	_thrust_player.stream = _streams.get("thrust_loop")
	add_child(_thrust_player)

	_rcs_player = AudioStreamPlayer.new()
	_rcs_player.name = "RcsLoopPlayer"
	_rcs_player.bus = BUS_WORLD
	_rcs_player.stream = _streams.get("rcs_loop")
	add_child(_rcs_player)

	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "WindLoopPlayer"
	_wind_player.bus = BUS_WORLD
	_wind_player.stream = _streams.get("wind_loop")
	add_child(_wind_player)

	_music_base_player = AudioStreamPlayer.new()
	_music_base_player.name = "MusicBasePlayer"
	_music_base_player.bus = BUS_MUSIC
	_music_base_player.stream = _streams.get("music_base")
	add_child(_music_base_player)

	_music_tension_player = AudioStreamPlayer.new()
	_music_tension_player.name = "MusicTensionPlayer"
	_music_tension_player.bus = BUS_MUSIC
	_music_tension_player.stream = _streams.get("music_tension")
	add_child(_music_tension_player)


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


func play_fx(cue: String, vol_offset_db: float = 0.0) -> void:
	_last_fx_played = cue
	var gain := _effective_gain()
	if gain <= 0.01 or not _streams.has(cue) or _fx_player == null:
		return
	_fx_player.stream = _streams[cue]
	_fx_player.volume_db = clampf(_gain_to_db(gain * 0.82) + vol_offset_db, -80.0, 0.0)
	_fx_player.pitch_scale = randf_range(0.95, 1.05)
	_fx_player.play()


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


func set_wind_loop(q_dyn: float) -> void:
	if _wind_player == null:
		return
	var gain := _effective_gain()
	if gain <= 0.01 or get_tree().paused or q_dyn < 12.0:
		if _wind_player.playing:
			_wind_player.stop()
		return
	var w_lvl := clampf((q_dyn - 12.0) / 140.0, 0.05, 1.0)
	if not _wind_player.playing:
		_wind_player.play()
	_wind_player.volume_db = _gain_to_db(gain * w_lvl * 0.42)
	_wind_player.pitch_scale = lerpf(0.85, 1.35, w_lvl)


func set_music_state(state: String, tension: float = 0.0) -> void:
	_music_state = state
	_music_tension = clampf(tension, 0.0, 1.0)
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	var gs := get_node_or_null("/root/GameState")
	var m_vol := float(gs.settings.get("volumen_musica", 0.75)) if (gs != null and "settings" in gs) else 0.75
	if m_vol <= 0.02:
		if _music_base_player and _music_base_player.playing:
			_music_base_player.stop()
		if _music_tension_player and _music_tension_player.playing:
			_music_tension_player.stop()
		return
	if _music_base_player and not _music_base_player.playing:
		_music_base_player.play()
	if _music_base_player:
		_music_base_player.pitch_scale = 0.94 if state == "hangar" else 1.0
		_music_base_player.volume_db = _gain_to_db(0.65)
	if _music_tension_player:
		if _music_tension > 0.18:
			if not _music_tension_player.playing:
				_music_tension_player.play()
			_music_tension_player.volume_db = _gain_to_db(_music_tension * 0.72)
		elif _music_tension_player.playing:
			_music_tension_player.stop()


func stop_all_loops() -> void:
	if _thrust_player and _thrust_player.playing:
		_thrust_player.stop()
	if _rcs_player and _rcs_player.playing:
		_rcs_player.stop()
	if _wind_player and _wind_player.playing:
		_wind_player.stop()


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


func _synth_burst_mix(f_low: float, f_high: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(32, int(dur * SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_low + f_high)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		phase += TAU * lerpf(f_high, f_low, t) / float(SAMPLE_RATE)
		var tone := sin(phase)
		var grit := rng.randf_range(-1.0, 1.0) * (1.0 - t * 0.7)
		var env := minf(1.0, t * 18.0) * pow(1.0 - t, 1.7)
		var v := int(clampf((tone * 0.55 + grit * 0.45) * env * amp, -1.0, 1.0) * 32767.0)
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


func _synth_ambient_pad(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(256, int(dur * SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(n)
		var time_s := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for j in range(freqs.size()):
			var f := float(freqs[j])
			acc += sin(TAU * f * time_s) * (0.7 + 0.3 * sin(TAU * 0.25 * time_s + float(j)))
		acc /= maxf(1.0, float(freqs.size()))
		# Envelope suave con crossfade al final para loop limpio
		var loop_env := sin(PI * t)
		var v := int(clampf(acc * (0.35 + 0.65 * loop_env) * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav
