extends Node

## Centralized flight Mission Log Bus (T+MM:SS, INFO/AVISO/FALLO) feeding live HUD
## and post-mission ReporteFinal. Never blocks flight loop.

signal log_agregado(entrada: Dictionary)
signal log_limpiado()

const MAX_ENTRADAS: int = 160

var entradas: Array[Dictionary] = []
var _ultimo_por_clave: Dictionary = {} # String -> float (tiempo_mision_seg)


func _ready() -> void:
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if gs.has_signal("alerta_mision") and not gs.alerta_mision.is_connected(_on_gamestate_alerta):
			gs.alerta_mision.connect(_on_gamestate_alerta)


func _on_gamestate_alerta(mensaje: String, severidad: String) -> void:
	var sev := _normalizar_severidad(severidad)
	registrar(sev, mensaje, "alert:" + mensaje.left(32), 2.5, false)


func _normalizar_severidad(severidad: String) -> String:
	var low := severidad.to_lower().strip_edges()
	match low:
		"fallo", "danger", "error", "critico", "crítico":
			return "FALLO"
		"aviso", "warn", "warning", "alerta":
			return "AVISO"
		_:
			return "INFO"


func formatear_tiempo(t_seg: float) -> String:
	var s := maxi(0, int(floor(t_seg)))
	var mins := s / 60
	var rem := s % 60
	return "T+%02d:%02d" % [mins, rem]


func limpiar() -> void:
	entradas.clear()
	_ultimo_por_clave.clear()
	log_limpiado.emit()


func registrar(severidad: String, mensaje: String, debounce_key: String = "", cooldown_seg: float = 0.0, mirror_decision: bool = false) -> Dictionary:
	if mensaje.strip_edges() == "":
		return {}
	var t_seg := 0.0
	if has_node("/root/GameState"):
		t_seg = float(get_node("/root/GameState").telemetria.get("tiempo_mision_seg", 0.0))

	if debounce_key != "" and cooldown_seg > 0.0 and _ultimo_por_clave.has(debounce_key):
		var prev_t := float(_ultimo_por_clave[debounce_key])
		if t_seg >= prev_t and (t_seg - prev_t) < cooldown_seg:
			return {}
	if debounce_key != "":
		_ultimo_por_clave[debounce_key] = t_seg

	var sev := _normalizar_severidad(severidad)
	var entry := {
		"timestamp": formatear_tiempo(t_seg),
		"tiempo_seg": t_seg,
		"severidad": sev,
		"mensaje": mensaje
	}
	entradas.append(entry)
	if entradas.size() > MAX_ENTRADAS:
		entradas.pop_front()

	log_agregado.emit(entry)
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if gs.has_signal("bitacora_actualizada"):
			gs.bitacora_actualizada.emit(entry)
		if mirror_decision:
			gs.registrar_decision("[%s] %s" % [entry["timestamp"], mensaje])
	return entry


func obtener_entradas(filtro: String = "TODAS") -> Array[Dictionary]:
	if filtro == "" or filtro == "TODAS" or filtro == "ALL":
		return entradas.duplicate(true)
	var sev_f := _normalizar_severidad(filtro)
	var res: Array[Dictionary] = []
	for e in entradas:
		if str(e.get("severidad", "INFO")) == sev_f:
			res.append(e)
	return res
