# PLAN MAESTRO DEL PROYECTO: "ODISEA ORBITAL" (NASA Space Apps Challenge)

> **INSTRUCCIÓN PARA EL AGENTE IA:**
> Lee y analiza este documento completo para comprender la arquitectura, objetivos, mecánicas y reglas del proyecto. **TODAVÍA NO GENERES CÓDIGO NI ARCHIVOS.** Limítate a confirmar que has comprendido el contexto, la estructura de carpetas y el contrato de datos (`GameState.gd`), y espera a que te asigne mi módulo o *issue* específico.

---

## 1. Resumen Ejecutivo y Objetivo del Reto

* **Nombre del Proyecto:** Odisea Orbital (*Orbital Odyssey*).
* **Desafío NASA Space Apps:** Crear un juego interactivo que permita a los participantes diseñar, gestionar y simular una misión espacial completa, tomando decisiones de ingeniería con recursos limitados y evaluando cómo cada elección determina el éxito o fracaso de la misión.
* **Propuesta de Valor:** En lugar de un simulador pasivo basado en formularios, es un **juego 2.5D de construcción modular y pilotaje con físicas reales**. El jugador ensambla su nave en un hangar respetando presupuesto, peso, energía y balance de masa, y luego la pilotea manualmente en 5 misiones espaciales con reglas físicas distintas.

---

## 2. Stack Tecnológico y Arquitectura Visual (2.5D)

* **Motor:** Godot Engine 4.3+ (Lenguaje: **GDScript** con tipado estático recomendado).
* **Paradigma Visual y Físico (2.5D):**
  * **Renderizado 3D:** Escenas en `Node3D`, luces direccionales con sombras, cámaras con perspectiva y materiales metálicos/emisivos (`StandardMaterial3D`).
  * **Física Bloqueada en 2D:** La nave y cuerpos espaciales usan `RigidBody3D` con los ejes bloqueados (`Axis Lock -> Linear Z = true`, `Angular X = true`, `Angular Y = true`). El jugador solo se desplaza en el plano X/Y y rota sobre el eje Z, logrando estética 3D con jugabilidad accesible.
  * **Cámara de Exhibición:** Tecla `C` alterna entre la vista lateral de juego y una cámara orbital libre alrededor de la nave para inspección visual.
  * **Modelos 3D:** Construidos modularmente con primitivas de Godot (`MeshInstance3D`: cilindros, conos, cajas, esferas) y materiales PBR, complementados opcionalmente con modelos `.glb` de `NASA-3D-Resources`.
* **Interfaz (UI/HUD):** Nodos `Control` en 2D superpuestos sobre el viewport 3D.
* **Plataforma Destino:** Exportación a **Web (HTML5 / WebAssembly)** para ejecución directa en navegador (itch.io / GitHub Pages).

---

## 3. Flujo del Juego (Core Loop)

El juego se divide en 3 pantallas principales:

1. **Selector de Misión y Hangar (Fase de Ingeniería):**
   * El jugador elige una de las 5 misiones (cada una define un presupuesto máximo `$`, un límite de masa `kg` y objetivos científicos).
   * Ensambla su nave colocando piezas en una cuadrícula/ranuras 3D (Núcleo, Arriba, Abajo, Izquierda, Derecha).
   * **Trade-offs en tiempo real:** Cada pieza modifica el costo, el peso total, el consumo/generación eléctrica y el **centro de masa** de la nave. Si la nave se arma asimétrica, girará descontrolada al acelerar en el espacio.

2. **Simulación y Pilotaje (Fase de Operación):**
   * El jugador controla la nave en el entorno 3D de la misión elegida usando propulsores principales y laterales (RCS).
   * Debe cumplir los objetivos (aterrizar suave, desplegar satélite, sobrevivir radiación, acoplar módulos) gestionando combustible, batería, temperatura y señal en vivo.

3. **Reporte Post-Misión (Fase de Evaluación):**
   * Al completar los objetivos o sufrir un fallo crítico (explosión, sin energía, fuera de órbita), se muestra un desglose analítico explicando **por qué** las decisiones tomadas en el Hangar provocaron ese resultado.

---

## 4. Diseño de las 5 Misiones

| # | Misión | Reto de Diseño (Hangar) | Mecánica Especial en Vuelo (Gameplay) |
| --- | --- | --- | --- |
| **1** | **Alunizaje Clásico** *(Cara visible de la Luna)* | Equilibrar empuje de motores, combustible y patas de aterrizaje resistentes dentro del límite de peso. | Gravedad lunar constante sin atmósfera. Descenso vertical controlado (`W/A/D`). Tocar el suelo a más de `5 m/s` rompe las patas o destruye la nave. |
| **2** | **El Lado Oscuro** *(Cara oculta de la Luna)* | Equipar un **micro-satélite repetidor** extra (sacrificando carga útil) o baterías de alta capacidad. | Al cruzar detrás de la Luna se pierde línea de vista con la Tierra: se apaga el minimapa y telemetría (vuelo a ciegas), salvo que se suelte previamente el satélite repetidor en órbita. |
| **3** | **Sonda al Sol** *(Estilo Parker Probe)* | Obligatorio instalar **Escudo Térmico** frontal y radiadores; limitar piezas frágiles expuestas. | Radiación térmica extrema que sube según cercanía al Sol. La nariz con el escudo debe apuntar siempre al Sol; girar para usar sensores laterales eleva la temperatura hasta derretir módulos. |
| **4** | **Descenso en Marte** *(Atmósfera y Latencia)* | Combinar paracaídas, retropropulsores y computadora de vuelo avanzada. | Entrada atmosférica con fricción/turbulencia y despliegue de paracaídas. **Input Lag real de 1.5 segundos** entre pulsar una tecla y la respuesta de la nave debido a la distancia con la Tierra (reducido si se compró mejor computadora). |
| **5** | **Ensamblaje ISS** *(Estación en Órbita)* | Construir módulos de la estación por fases (Energía, Habitación, Laboratorio) y equipar propulsores RCS finos. | Gravedad cero (`0G`). Maniobras de precisión a baja velocidad (`< 0.5 m/s`) para alinear y acoplar módulos en órbita. Cada módulo unido altera el centro de masa y giro de toda la estación. |

---

## 5. Arquitectura de Carpetas y División del Equipo (4 Desarrolladores)

Para evitar conflictos de merge en archivos `.tscn` de Godot, **cada integrante es dueño exclusivo de su carpeta** y la comunicación entre módulos se realiza únicamente mediante señales y el Autoload `GameState.gd`.

```text
/
├── autoload/
│   └── GameState.gd          # [COMPARTIDO - CONTRATO BASE] Datos de piezas, nave armada y estado en vivo
├── scenes/
│   ├── hangar/               # [DEV 1] Hangar3D.tscn, HangarUI.gd, CatalogoPiezas.gd
│   ├── nave/                 # [DEV 2] NaveJugador.tscn (RigidBody3D), ControlVuelo.gd, SistemaDanos.gd
│   ├── misiones/             # [DEV 3] MisionLuna.tscn, MisionOscuro.tscn, MisionSol.tscn, MisionMarte.tscn, MisionISS.tscn
│   └── ui/                   # [DEV 4] HUD.tscn (telemetría en vivo), ReporteFinal.tscn, SelectorMision.tscn
└── assets/                   # Materiales compartidos, sonidos y modelos .glb
```

### Responsabilidades por Frente:

* **Dev 1 (Hangar e Ingeniería):** UI de selección de piezas, vista previa 3D de la nave ensamblándose en tiempo real, validación de presupuesto/peso y cálculo de centro de masa.
* **Dev 2 (Motor de Vuelo y Física):** Construcción dinámica de la `RigidBody3D` a partir de `GameState`, propulsión, inercia, consumo de combustible/energía, línea predictiva de trayectoria y colisiones.
* **Dev 3 (Escenarios y Reglas de Misión):** Entornos 3D de los 5 destinos, zonas de aterrizaje, zona de sombra lunar, cálculo de ángulo/calor solar, atmósfera/lag marciano y lógica de acoplamiento (`docking`) de la ISS.
* **Dev 4 (Cabina HUD, Feedback y Evaluador):** Medidores en tiempo real (velocidad, altitud, combustible, calor, señal), alertas visuales/sonoras y pantalla de reporte final con diagnóstico de decisiones.

---

## 6. Contrato de Datos (`autoload/GameState.gd`)

Todas las implementaciones deben respetar esta estructura de datos compartida:

```gdscript
extends Node

# Señales globales para desacoplar UI y Físicas
signal stats_actualizados
signal alerta_mision(mensaje: String, tipo: String) # tipo: "info", "warning", "danger"
signal mision_finalizada(exito: bool, resumen: Dictionary)

# Configuración de la misión seleccionada
var mision_actual: String = "luna" # "luna", "lado_oscuro", "sol", "marte", "iss"
var presupuesto_max: int = 10000
var masa_maxima: float = 2500.0

# Catálogo base de piezas (ejemplo de estructura)
# Tipos: "nucleo", "motor", "tanque", "panel_solar", "bateria", "escudo_termico", "antena", "sensor", "paracaidas", "repetidor", "modulo_iss"
var catalogo_piezas: Dictionary = {
	"motor_quimico": {"nombre": "Motor Químico", "tipo": "motor", "costo": 1500, "masa": 400.0, "empuje": 1200.0, "consumo_comb": 15.0, "energia": 0.0, "ciencia": 0},
	"motor_ionico": {"nombre": "Motor Iónico", "tipo": "motor", "costo": 2500, "masa": 200.0, "empuje": 350.0, "consumo_comb": 2.0, "energia": -25.0, "ciencia": 0},
	"tanque_std": {"nombre": "Tanque Combustible", "tipo": "tanque", "costo": 800, "masa": 500.0, "capacidad_comb": 100.0, "energia": 0.0, "ciencia": 0},
	"panel_solar": {"nombre": "Panel Solar", "tipo": "panel_solar", "costo": 1000, "masa": 120.0, "energia": 40.0, "ciencia": 0},
	"bateria_li": {"nombre": "Batería Litio", "tipo": "bateria", "costo": 900, "masa": 180.0, "capacidad_bat": 100.0, "energia": 0.0, "ciencia": 0},
	"escudo_carbono": {"nombre": "Escudo Térmico", "tipo": "escudo_termico", "costo": 2000, "masa": 350.0, "resistencia_calor": 100.0, "energia": 0.0, "ciencia": 0},
	"espectrometro": {"nombre": "Espectrómetro", "tipo": "sensor", "costo": 1800, "masa": 150.0, "energia": -15.0, "ciencia": 50},
	"satelite_rep": {"nombre": "Satélite Repetidor", "tipo": "repetidor", "costo": 2200, "masa": 300.0, "energia": -5.0, "ciencia": 20}
}

# Configuración de la nave armada en el Hangar
# Formato de cada elemento: { "id_pieza": String, "grid_pos": Vector2i }
var piezas_instaladas: Array[Dictionary] = []

# Variables en tiempo real durante el vuelo (leídas por el HUD, escritas por Nave/Misión)
var telemetria: Dictionary = {
	"costo_total": 0,
	"masa_total": 0.0,
	"centro_masa_offset": Vector2.ZERO,
	"combustible": 100.0,
	"combustible_max": 100.0,
	"energia": 100.0,
	"energia_max": 100.0,
	"temperatura": 20.0, # En grados C; > 1000 peligro crítico
	"senal_tierra": 100.0, # 0.0 a 100.0 %
	"velocidad": Vector2.ZERO,
	"altitud": 0.0,
	"ciencia_obtenida": 0,
	"decisiones_log": [] # Registro de eventos para el reporte final
}
```

---

## 7. Reglas Estrictas de Desarrollo para Agentes IA

1. **Sintaxis Godot 4 Exclusiva:** Usar `@export`, `@onready`, `instantiate()`, `Tween` vía `create_tween()`, y señales con `.connect()`. Prohibido usar sintaxis obsoleta de Godot 3 (`export`, `onready`, `instance()`, `yield`).
2. **Aislamiento de Escenas:** Nunca editar archivos `.tscn` pertenecientes a otro desarrollador. Si un módulo necesita interactuar con otro, hacerlo a través de `GameState.gd` o grupos de nodos (`add_to_group("jugador")`).
3. **Trazabilidad Educativa:** Cada evento crítico (ej. quedarse sin batería en sombra, sobrecalentamiento por falta de escudo, choque por exceso de masa) debe registrar un string explicativo en `GameState.telemetria["decisiones_log"]` para alimentar el Reporte Post-Misión.
4. **Código Autocontenido y Funcional:** Al implementar un *issue*, entregar scripts completos, sin `TODO` vacíos ni funciones simuladas que rompan la compilación.
