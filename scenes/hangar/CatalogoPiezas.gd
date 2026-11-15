extends RefCounted

## Wrapper de catálogo de piezas para el Hangar 3D.
## Lee GameState.catalogo_piezas, agrupa por categoría técnica y formatea resúmenes.

const CATEGORIAS_ORDEN: Array[String] = [
	"Todas",
	"Núcleo",
	"Estructura/Aero",
	"Propulsión/RCS",
	"Energía/Combustible",
	"Térmica/Aterrizaje",
	"Módulos ISS",
	"Ciencia/Defensa"
]

const TIPO_A_CATEGORIA: Dictionary = {
	"nucleo": "Núcleo",
	"eva": "Núcleo",
	"desacoplador": "Estructura/Aero",
	"estructura": "Estructura/Aero",
	"aerodinamica": "Estructura/Aero",
	"puerto": "Estructura/Aero",
	"motor": "Propulsión/RCS",
	"tanque": "Energía/Combustible",
	"panel_solar": "Energía/Combustible",
	"bateria": "Energía/Combustible",
	"generador": "Energía/Combustible",
	"escudo_termico": "Térmica/Aterrizaje",
	"radiador": "Térmica/Aterrizaje",
	"aterrizaje": "Térmica/Aterrizaje",
	"flotacion": "Térmica/Aterrizaje",
	"paracaidas": "Térmica/Aterrizaje",
	"modulo_iss": "Módulos ISS",
	"rover": "Ciencia/Defensa",
	"sensor": "Ciencia/Defensa",
	"repetidor": "Ciencia/Defensa",
	"antena": "Ciencia/Defensa",
	"avionica": "Ciencia/Defensa"
}

const CATEGORIA_A_ICONO: Dictionary = {
	"Todas": "blueprint",
	"Núcleo": "nucleo",
	"Estructura/Aero": "carga",
	"Propulsión/RCS": "propulsion",
	"Energía/Combustible": "energia",
	"Térmica/Aterrizaje": "termica",
	"Módulos ISS": "iss",
	"Ciencia/Defensa": "sensores"
}

var _catalogo_personalizado: Dictionary = {}


func _init(catalogo_override: Dictionary = {}) -> void:
	_catalogo_personalizado = catalogo_override


func _gs() -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("GameState")
	return null


func _tr_es_en(es_text: String, en_text: String) -> String:
	var gs := _gs()
	if gs != null:
		return gs.tr_es_en(es_text, en_text)
	return es_text


func obtener_catalogo() -> Dictionary:
	if not _catalogo_personalizado.is_empty():
		return _catalogo_personalizado
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var gs := (loop as SceneTree).root.get_node_or_null("GameState")
		if gs != null:
			return gs.catalogo_piezas
	return {}


func obtener_categoria_de_tipo(tipo: String) -> String:
	return str(TIPO_A_CATEGORIA.get(tipo, "Ciencia/Defensa"))


func obtener_categoria_pieza(id_pieza: String) -> String:
	var datos := obtener_pieza(id_pieza)
	if datos.is_empty():
		return "Ciencia/Defensa"
	return obtener_categoria_de_tipo(str(datos.get("tipo", "")))


func obtener_icono_pieza(id_pieza: String) -> String:
	var datos := obtener_pieza(id_pieza)
	var tipo := str(datos.get("tipo", ""))
	match tipo:
		"nucleo", "eva":
			return "nucleo"
		"motor":
			return "propulsion"
		"tanque":
			return "recursos"
		"panel_solar", "bateria", "generador":
			return "energia"
		"escudo_termico", "radiador":
			return "termica"
		"modulo_iss":
			return "iss"
		"paracaidas", "aterrizaje", "flotacion", "desacoplador", "estructura", "aerodinamica", "puerto":
			return "carga"
		_:
			return "sensores"


func obtener_icono_categoria(cat_id: String) -> String:
	return str(CATEGORIA_A_ICONO.get(cat_id, "sensores"))


func obtener_pieza(id_pieza: String) -> Dictionary:
	var catalogo := obtener_catalogo()
	if not catalogo.has(id_pieza):
		return {}
	var entrada: Dictionary = catalogo[id_pieza].duplicate(true)
	entrada["id"] = id_pieza
	entrada["categoria"] = obtener_categoria_de_tipo(str(entrada.get("tipo", "")))
	var gs := _gs()
	if gs != null and _catalogo_personalizado.is_empty():
		entrada["nombre"] = gs.obtener_texto_pieza(id_pieza, "nombre")
		entrada["descripcion"] = gs.obtener_texto_pieza(id_pieza, "descripcion")
	return entrada


func obtener_piezas_filtradas(categoria: String = "Todas") -> Array[Dictionary]:
	var catalogo := obtener_catalogo()
	var resultado: Array[Dictionary] = []

	for id_pieza in catalogo.keys():
		var datos := obtener_pieza(str(id_pieza))
		if datos.is_empty():
			continue
		if categoria == "Todas" or str(datos.get("categoria", "")) == categoria:
			resultado.append(datos)

	resultado.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var idx_a := CATEGORIAS_ORDEN.find(str(a.get("categoria", "")))
		var idx_b := CATEGORIAS_ORDEN.find(str(b.get("categoria", "")))
		if idx_a != idx_b:
			return idx_a < idx_b
		var costo_a := int(a.get("costo", 0))
		var costo_b := int(b.get("costo", 0))
		if costo_a != costo_b:
			return costo_a < costo_b
		return str(a.get("nombre", "")) < str(b.get("nombre", ""))
	)
	return resultado


func obtener_piezas_agrupadas() -> Dictionary:
	var grupos: Dictionary = {}
	for cat in CATEGORIAS_ORDEN:
		if cat != "Todas":
			grupos[cat] = []

	for pieza in obtener_piezas_filtradas("Todas"):
		var cat := str(pieza.get("categoria", "Ciencia/Defensa"))
		if not grupos.has(cat):
			grupos[cat] = []
		grupos[cat].append(pieza)

	return grupos


func formatear_resumen_corto(id_pieza: String) -> String:
	var datos := obtener_pieza(id_pieza)
	if datos.is_empty():
		return id_pieza

	var partes: Array[String] = [
		"$%d" % int(datos.get("costo", 0)),
		"%.0f kg" % float(datos.get("masa", 0.0))
	]

	var empuje := float(datos.get("empuje", 0.0))
	if empuje > 0.0:
		if bool(datos.get("es_rcs_fino", false)):
			partes.append(_tr_es_en("Emp %.0f (RCS Fino)" % empuje, "Thrust %.0f (Fine RCS)" % empuje))
		else:
			partes.append(_tr_es_en("Emp %.0f" % empuje, "Thrust %.0f" % empuje))

	var comb := float(datos.get("capacidad_comb", 0.0))
	if comb > 0.0:
		partes.append(_tr_es_en("Comb +%.0f" % comb, "Fuel +%.0f" % comb))

	var bat := float(datos.get("capacidad_bat", 0.0))
	if bat > 0.0:
		partes.append("Bat +%.0f" % bat)

	var energia := float(datos.get("energia", 0.0))
	if not is_zero_approx(energia):
		var signo := "+" if energia > 0.0 else ""
		partes.append(_tr_es_en("E %s%.0f/s" % [signo, energia], "Pwr %s%.0f/s" % [signo, energia]))

	var ciencia := int(datos.get("ciencia", 0))
	if ciencia > 0:
		partes.append(_tr_es_en("Ciencia +%d" % ciencia, "Science +%d" % ciencia))

	var amort := float(datos.get("amortiguacion", 0.0))
	if amort > 0.0:
		partes.append(_tr_es_en("Soporta %.1f m/s" % amort, "Survives %.1f m/s" % amort))

	var enf := float(datos.get("enfriamiento", 0.0))
	if enf > 0.0:
		partes.append(_tr_es_en("Disipa -%.0f°C/s" % enf, "Cools -%.0f°C/s" % enf))

	var frenado := float(datos.get("frenado_aero", 0.0))
	if frenado > 0.0:
		partes.append("Aero %.0f" % frenado)

	var lag_red := float(datos.get("reduccion_lag", 0.0))
	if lag_red > 0.0:
		partes.append("Lag -%.1fs" % lag_red)

	var isp_vac := float(datos.get("isp_vac", 0.0))
	if isp_vac > 0.0:
		partes.append("Isp %.0fs" % isp_vac)

	var ablativo := float(datos.get("ablator_max", datos.get("ablativo", 0.0)))
	if ablativo > 0.0:
		partes.append("Abl %.0f" % ablativo)

	var gs := _gs()
	if gs != null and not gs.esta_pieza_desbloqueada(id_pieza):
		var uc := int(datos.get("unlock_cost", 0))
		partes.append(_tr_es_en("Bloqueada (%d Ci)" % uc, "Locked (%d Sci)" % uc))

	return " | ".join(partes)


func formatear_detalle(id_pieza: String) -> String:
	var datos := obtener_pieza(id_pieza)
	if datos.is_empty():
		return _tr_es_en("Selecciona una pieza del catálogo.", "Select a part from the catalog.")

	var gs := _gs()
	var cat_id := str(datos.get("categoria", ""))
	var cat_nombre: String = str(gs.obtener_nombre_categoria(cat_id)) if gs != null else cat_id

	var lineas: Array[String] = []
	lineas.append("%s [%s]" % [str(datos.get("nombre", id_pieza)), cat_nombre])
	lineas.append(_tr_es_en(
		"Costo: $%d   |   Masa: %.0f kg" % [int(datos.get("costo", 0)), float(datos.get("masa", 0.0))],
		"Cost: $%d   |   Mass: %.0f kg" % [int(datos.get("costo", 0)), float(datos.get("masa", 0.0))]
	))

	var empuje := float(datos.get("empuje", 0.0))
	if empuje > 0.0:
		var extra_rcs := ""
		if bool(datos.get("es_rcs_fino", false)):
			extra_rcs = _tr_es_en(
				" (Modo Fino: %.0f N)" % float(datos.get("empuje_fino", 90.0)),
				" (Fine Mode: %.0f N)" % float(datos.get("empuje_fino", 90.0))
			)
		lineas.append(_tr_es_en(
			"Empuje: %.0f N%s   |   Consumo Comb.: %.1f/s" % [
				empuje,
				extra_rcs,
				float(datos.get("consumo_comb", 0.0))
			],
			"Thrust: %.0f N%s   |   Fuel Burn: %.1f/s" % [
				empuje,
				extra_rcs,
				float(datos.get("consumo_comb", 0.0))
			]
		))

	var comb := float(datos.get("capacidad_comb", 0.0))
	if comb > 0.0:
		lineas.append(_tr_es_en("Capacidad de Combustible: +%.0f" % comb, "Fuel Capacity: +%.0f" % comb))

	var bat := float(datos.get("capacidad_bat", 0.0))
	if bat > 0.0:
		lineas.append(_tr_es_en("Capacidad de Batería: +%.0f" % bat, "Battery Capacity: +%.0f" % bat))

	var energia := float(datos.get("energia", 0.0))
	if not is_zero_approx(energia):
		var signo := "+" if energia > 0.0 else ""
		lineas.append(_tr_es_en("Balance Eléctrico: %s%.1f /s" % [signo, energia], "Power Balance: %s%.1f /s" % [signo, energia]))

	var calor := float(datos.get("resistencia_calor", 0.0))
	if calor > 0.0:
		lineas.append(_tr_es_en("Resistencia Térmica: %.0f" % calor, "Thermal Resistance: %.0f" % calor))

	var ciencia := int(datos.get("ciencia", 0))
	if ciencia > 0:
		lineas.append(_tr_es_en("Aporte Científico: +%d" % ciencia, "Science Value: +%d" % ciencia))

	var fase_iss := str(datos.get("fase_iss", ""))
	if fase_iss != "":
		var fase_txt := fase_iss.capitalize()
		match fase_iss:
			"energia":
				fase_txt = _tr_es_en("Energía", "Power")
			"comunicaciones":
				fase_txt = _tr_es_en("Comunicaciones", "Comms")
			"ciencia":
				fase_txt = _tr_es_en("Ciencia", "Science")
		lineas.append(_tr_es_en("Fase ISS requerida: %s" % fase_txt, "Required ISS Phase: %s" % fase_txt))

	var amort := float(datos.get("amortiguacion", 0.0))
	if amort > 0.0:
		lineas.append(_tr_es_en("Amortiguación de aterrizaje: hasta %.1f m/s" % amort, "Landing Cushioning: up to %.1f m/s" % amort))

	var isp_atm := float(datos.get("isp_atm", 0.0))
	var isp_vac2 := float(datos.get("isp_vac", 0.0))
	if isp_vac2 > 0.0:
		lineas.append("Isp: %.0f s atm / %.0f s vac" % [isp_atm, isp_vac2])

	var ablativo2 := float(datos.get("ablator_max", datos.get("ablativo", 0.0)))
	if ablativo2 > 0.0:
		lineas.append(_tr_es_en("Escudo Ablativo: %.0f pts" % ablativo2, "Ablative Shielding: %.0f pts" % ablativo2))

	if bool(datos.get("crossfeed", false)):
		lineas.append(_tr_es_en("Crossfeed: Alimentación de combustible entre ramas", "Crossfeed: Inter-branch fuel transfer"))
	if bool(datos.get("retractil", false)):
		lineas.append(_tr_es_en("Mecanismo retráctil / desplegable", "Retractable / deployable mechanism"))
	if bool(datos.get("estanco", false)):
		lineas.append(_tr_es_en("Cápsula estanca: flotabilidad en amerizaje", "Watertight hull: ocean splashdown buoyancy"))
	if bool(datos.get("es_rover", false)):
		lineas.append(_tr_es_en("Despliega Rover de superficie para exploración y reparaciones", "Deploys surface Rover for exploration & repairs"))
	if bool(datos.get("es_eva", false)):
		lineas.append(_tr_es_en("Habilita EVA espacial con RCS y kit de soldadura", "Enables space EVA with RCS & welding repair kit"))

	if gs != null:
		var unlock_cost := int(datos.get("unlock_cost", 0))
		if gs.esta_pieza_desbloqueada(id_pieza):
			if unlock_cost > 0:
				lineas.append(_tr_es_en("Estado I+D: Desbloqueada (%d Ci)" % unlock_cost, "R&D Status: Unlocked (%d Sci)" % unlock_cost))
		else:
			lineas.append(_tr_es_en("Estado I+D: BLOQUEADA — Desbloqueo: %d Ciencia" % unlock_cost, "R&D Status: LOCKED — Unlock cost: %d Science" % unlock_cost))

	var desc := str(datos.get("descripcion", ""))
	if desc != "":
		lineas.append(desc)

	return "\n".join(lineas)
