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

		var detalle := contexto if contexto != "" else "Impacto estructural"
		var com: Vector2 = GameState.telemetria.get("centro_masa_offset", Vector2.ZERO)
		var pista_com := " (Posible influencia de asimetría CoM %.2f m)" % com.length() if com.length() >= 0.2 else ""

		GameState.registrar_decision(
			"%s a %.2f m/s (límite %.2f m/s): -%.0f%% integridad (restante %.0f%%)%s."
			% [detalle, velocidad_impacto, limite, dano, integridad_casco, pista_com]
		)

		if integridad_casco <= 0.0 and not _mision_fallida_emitida:
			_mision_fallida_emitida = true
			GameState.emitir_alerta("¡FALLO CRÍTICO! Integridad del casco destruida (0%).", "danger")
			GameState.finalizar_mision(false, {
				"motivo": "Colisión a %.2f m/s superó el límite de seguridad (%.2f m/s)." % [velocidad_impacto, limite],
				"velocidad_impacto": velocidad_impacto,
				"integridad_final": 0.0
			})
		else:
			GameState.emitir_alerta(
				"Daño estructural (-%.0f%%). Casco al %.0f%%." % [dano, integridad_casco],
				"warning"
			)

	return {
		"dano": dano,
		"integridad": integridad_casco,
		"destruida": integridad_casco <= 0.0
	}
