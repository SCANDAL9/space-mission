extends SceneTree

## Unit & integration tests for S5/T5:
## Multi-bus AudioServer (Master/SFX_Mundo/SFX_Cabina_UI/Ambiente_Musica),
## vacuum LowPass filter, physical SFX cues, PauseMenu SldVolMusica binding,
## VFXPool3D GPUParticles3D emitters, and extended ScreenFX shader uniforms.

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("AUDIO/VFX ASSERT FAILED: %s" % msg)
		_failures += 1


func _init() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	var afx: Node = root.get_node_or_null("AudioFX")
	_check(gs != null and afx != null, "Autoloads GameState y AudioFX deben existir")
	if gs == null or afx == null:
		quit(1)
		return

	# 1. Buses AudioServer
	for bname in ["Master", "SFX_Mundo", "SFX_Cabina_UI", "Ambiente_Musica"]:
		_check(AudioServer.get_bus_index(bname) != -1, "Debe existir bus de audio '%s'" % bname)

	# 2. Volumen música slider en PauseMenu + reactividad del bus Ambiente_Musica
	_check(gs.settings.has("volumen_musica"), "GameState.settings debe incluir volumen_musica")
	gs.actualizar_setting("volumen_musica", 0.2)
	var db_low: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambiente_Musica"))
	gs.actualizar_setting("volumen_musica", 0.95)
	var db_high: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambiente_Musica"))
	_check(db_high > db_low + 4.0, "Subir volumen_musica debe incrementar ganancia del bus Ambiente_Musica (%.1f -> %.1f dB)" % [db_low, db_high])

	var pm: Control = (load("res://scenes/ui/PauseMenu.tscn") as PackedScene).instantiate() as Control
	root.add_child(pm)
	await process_frame
	var sld_mus := pm.get_node_or_null("%SldVolMusica") as HSlider
	_check(sld_mus != null, "PauseMenu debe exponer SldVolMusica")
	if sld_mus != null:
		sld_mus.value = 0.4
		_check(is_equal_approx(float(gs.settings.get("volumen_musica", -1.0)), 0.4), "Mover SldVolMusica debe persistir volumen_musica en GameState")
	pm.queue_free()
	await process_frame

	# 3. Filtro LowPass vacío vs atmósfera
	var lp_vac: float = float(afx.update_atmosphere_filter(0.0, 0.0))
	var lp_atm: float = float(afx.update_atmosphere_filter(1.0, 60.0))
	_check(lp_vac <= 500.0, "En vacío el filtro pasa-bajos debe atenuar <= 500 Hz (got %.1f Hz)" % lp_vac)
	_check(lp_atm >= 15000.0, "En atmósfera densa el filtro pasa-bajos debe abrir >= 15000 Hz (got %.1f Hz)" % lp_atm)

	# 4. Catálogo completo de SFX físicos y música por capas
	var cues: PackedStringArray = afx.get_available_fx_cues()
	for req_cue in ["ignition", "shutdown", "stage_sep", "impact", "latch_iss", "chute_snap", "cme_roar", "splashdown", "leak_hiss", "static_noise", "explosion", "wind_loop", "music_base", "music_tension"]:
		_check(req_cue in cues, "AudioFX debe sintetizar cue '%s'" % req_cue)

	# 5. VFXPool3D: regolito (<12m sí, >12m no), humo, plasma, fuga, CME, océano
	var vfx_cls := load("res://core/VFXPool3D.gd") as GDScript
	var host := Node3D.new()
	root.add_child(host)
	var p_reg_high: Variant = vfx_cls.emit_regolith_dust(host, Vector3.ZERO, 1.0, 20.0)
	_check(p_reg_high == null, "Polvo de regolito no debe emitirse por encima de 12 m")
	var p_reg_low: Variant = vfx_cls.emit_regolith_dust(host, Vector3.ZERO, 1.0, 4.0)
	var p_pad: Variant = vfx_cls.emit_pad_smoke(host, Vector3.ZERO, 1.0)
	var p_plasma: Variant = vfx_cls.emit_reentry_plasma(host, Vector3.ZERO, 650.0, Vector3(0.0, -5.0, 0.0))
	var p_leak: Variant = vfx_cls.emit_tank_leak(host, Vector3.ZERO)
	var p_cme: Variant = vfx_cls.emit_cme_flare(host, Vector3.ZERO, Vector3.DOWN)
	var p_ocean: Variant = vfx_cls.emit_ocean_splash(host, Vector3.ZERO, 1.0)
	for p in [p_reg_low, p_pad, p_plasma, p_leak, p_cme, p_ocean]:
		_check(p != null and p is GPUParticles3D, "VFXPool3D debe emitir GPUParticles3D válido")
	host.queue_free()
	await process_frame

	# 6. ScreenFX shader uniforms (frost, heat, static, aberration)
	gs.configurar_mision("lado_oscuro")
	gs.preparar_vuelo()
	gs.telemetria["temperatura"] = -80.0
	gs.telemetria["senal_tierra"] = 10.0
	var hud: CanvasLayer = (load("res://scenes/ui/HUD.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame
	var sfx_rect := hud.get_node_or_null("%ScreenFX") as ColorRect
	var mat := sfx_rect.material as ShaderMaterial if sfx_rect != null else null
	_check(mat != null, "HUD ScreenFX debe tener ShaderMaterial activo")
	if mat != null:
		_check(float(mat.get_shader_parameter("frost_intensity")) > 0.3, "Frío extremo (< -30°C) debe activar frost_intensity en ScreenFX")
		_check(float(mat.get_shader_parameter("static_intensity")) > 0.3, "Señal baja/apagón debe activar static_intensity en ScreenFX")
		var chm := root.get_node_or_null("ComponentHealthManager")
		if chm != null:
			chm.explosion_generada.emit(Vector3.ZERO, 1.0)
		hud._refrescar_telemetria()
		_check(float(mat.get_shader_parameter("aberration_intensity")) > 0.3, "Explosión cercana debe activar aberration_intensity en ScreenFX")
	hud.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_AUDIO_VFX_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_AUDIO_VFX_OK")
		quit(0)
