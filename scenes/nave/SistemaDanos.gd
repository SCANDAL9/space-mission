extends Node

## Collision detection, hull integrity tracking, and educational failure logging
## for NaveJugador.

var integridad_casco: float = 100.0
var _nave: RigidBody3D = null
var _mision_fallida_emitida: bool = false
var _ultimo_impacto_ms: int = 0


func vincular_nave(nave: RigidBody3D) -> void:
	_nave = nave
	integridad_casco = 100.0
	_mision_fallida_emitida = false
	if not _nave.body_entered.is_connected(_on_nave_body_entered):
		_nave.body_entered.connect(_on_nave_body_entered)
	var chm := get_node_or_null("/root/ComponentHealthManager")
	if chm != null and chm.has_method("vincular_nave"):
		chm.vincular_nave(_nave)


func _obtener_limite_impacto() -> float:
	if GameState.mision_actual == "iss":
		return 0.5
	if GameState.mision_actual == "luna" or GameState.mision_actual == "lado_oscuro" or GameState.mision_actual == "marte":
		var tiene_patas: bool = bool(GameState.luna_progreso.get("patas_equipadas", false))
		var patas_ok: bool = bool(GameState.luna_progreso.get("patas_intactas", false))
		return 5.0 if (tiene_patas and patas_ok) else 2.5
	return 5.0


func _on_nave_body_entered(body: Node) -> void:
	if _nave == null or _mision_fallida_emitida:
		return
	var ahora := Time.get_ticks_msec()
	if ahora - _ultimo_impacto_ms < 450:
		return
	_ultimo_impacto_ms = ahora

	var vel_impacto: float = _nave.linear_velocity.length()
	var limite: float = _obtener_limite_impacto()
	if vel_impacto >= limite:
		evaluar_impacto(vel_impacto, "Colisión física contra %s" % body.name)


func evaluar_impacto(velocidad_impacto: float, contexto: String = "") -> Dictionary:
	var limite: float = _obtener_limite_impacto()
	var dano: float = 0.0

	if velocidad_impacto >= limite:
		var exceso: float = velocidad_impacto - limite
		if GameState.mision_actual == "luna" or GameState.mision_actual == "lado_oscuro" or GameState.mision_actual == "marte":
			if velocidad_impacto >= 8.5:
				dano = 100.0
			else:
				dano = clampf(55.0 + exceso * 18.0, 55.0, 100.0)
			if bool(GameState.luna_progreso.get("patas_intactas", false)):
				GameState.luna_progreso["patas_intactas"] = false
		else:
			dano = clampf(15.0 + exceso * 28.0, 15.0, 100.0)
		integridad_casco = maxf(0.0, integridad_casco - dano)
		if _nave != null and _nave.has_method("trigger_shake"):
			_nave.trigger_shake(clampf(dano * 0.012, 0.25, 1.0))
		var audio_fx := get_node_or_null("/root/AudioFX")
		if audio_fx != null:
			if audio_fx.has_method("play_fx"):
				audio_fx.play_fx("impact", -1.5)
			if audio_fx.has_method("trigger_rumble"):
				audio_fx.trigger_rumble(0.4, clampf(dano * 0.012, 0.35, 1.0), 0.3)

		var detalle := contexto if contexto != "" else GameState.tr_es_en("Impacto estructural", "Structural impact")
		var com: Vector2 = GameState.telemetria.get("centro_masa_offset", Vector2.ZERO)
		var pista_com := (GameState.tr_es_en(" (Posible influencia de asimetría CoM %.2f m)", " (Possible CoM asymmetry %.2f m effect)") % com.length()) if com.length() >= 0.2 else ""

		GameState.registrar_decision(
			GameState.tr_es_en(
				"%s a %.2f m/s (límite %.2f m/s): -%.0f%% integridad (restante %.0f%%)%s.",
				"%s at %.2f m/s (limit %.2f m/s): -%.0f%% integrity (remaining %.0f%%)%s."
			) % [detalle, velocidad_impacto, limite, dano, integridad_casco, pista_com]
		)

		GameState.telemetria["integridad_casco"] = integridad_casco
		var chm := get_node_or_null("/root/ComponentHealthManager")
		if chm != null and chm.has_method("aplicar_dano_slot") and not chm.estados_piezas.is_empty():
			var slots: Array = chm.estados_piezas.keys()
			var target_gp: Vector2i = Vector2i.ZERO
			var lowest_y := 999
			for k in slots:
				var gp: Vector2i = k
				if gp != Vector2i.ZERO and gp.y < lowest_y:
					lowest_y = gp.y
					target_gp = gp
			if target_gp == Vector2i.ZERO and not slots.is_empty():
				target_gp = slots[0]
			var motivo_col := detalle if detalle != "" else GameState.tr_es_en("Impacto %.2f m/s" % velocidad_impacto, "Impact %.2f m/s" % velocidad_impacto)
			chm.aplicar_dano_slot(target_gp, clampf(dano * 1.15, 5.0, 100.0), motivo_col)
			if target_gp != Vector2i.ZERO and chm.estados_piezas.has(Vector2i.ZERO):
				chm.aplicar_dano_slot(Vector2i.ZERO, dano * 0.35, motivo_col)

		var bus := get_node_or_null("/root/MissionLogBus")
		if bus != null and bus.has_method("registrar"):
			bus.registrar(
				"FALLO" if integridad_casco <= 0.0 else "AVISO",
				GameState.tr_es_en("Colisión %.2f m/s (-%.0f%% casco): %s" % [velocidad_impacto, dano, detalle], "Collision %.2f m/s (-%.0f%% hull): %s" % [velocidad_impacto, dano, detalle]),
				"impact",
				0.5,
				false
			)

		if integridad_casco <= 0.0 and not _mision_fallida_emitida:
			_mision_fallida_emitida = true
			if chm != null and chm.has_method("desprender_y_explotar_pieza") and chm.estados_piezas.has(Vector2i.ZERO):
				chm.desprender_y_explotar_pieza(Vector2i.ZERO, detalle)
			GameState.emitir_alerta(GameState.tr_ui("dmg_crit_al"), "danger")
			GameState.finalizar_mision(false, {
				"motivo": GameState.tr_ui("dmg_crit_mot", [velocidad_impacto, limite]),
				"velocidad_impacto": velocidad_impacto,
				"integridad_final": 0.0
			})
		else:
			GameState.emitir_alerta(
				GameState.tr_ui("dmg_warn", [dano, integridad_casco]),
				"warning"
			)

	return {
		"dano": dano,
		"integridad": integridad_casco,
		"destruida": integridad_casco <= 0.0
	}
