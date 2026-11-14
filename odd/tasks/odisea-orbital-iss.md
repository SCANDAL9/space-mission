# Odisea Orbital — Primer Diseño (Ensamblaje ISS)

Feature tracking document for **Odisea Orbital** (*Orbital Odyssey*), implementing the project foundation and Mission 5 (**Ensamblaje ISS — Estación en Órbita**) as the first playable vertical slice.

## Specs

- **S1**: Guardar `PROJECT_CONTEXT.md` en la raíz del repositorio y establecer la estructura Godot 4.3+ (`autoload/GameState.gd`, `scenes/hangar/`, `scenes/nave/`, `scenes/misiones/`, `scenes/ui/`, `assets/`), física 2.5D en `RigidBody3D` (`Axis Lock -> Linear Z = true`, `Angular X = true`, `Angular Y = true`), exportación Web (`gl_compatibility`) y sintaxis Godot 4 exclusiva (`@export`, `@onready`, `instantiate()`, `create_tween()`, `.connect()`).
- **S2**: Implementar el contrato de datos `autoload/GameState.gd`: señales `stats_actualizados`, `alerta_mision(mensaje: String, tipo: String)` (`"info"`, `"warning"`, `"danger"`), `mision_finalizada(exito: bool, resumen: Dictionary)`; propiedades `mision_actual`, `presupuesto_max`, `masa_maxima`, `catalogo_piezas`, `piezas_instaladas` (`{ "id_pieza": String, "grid_pos": Vector2i }`), y `telemetria` (`costo_total`, `masa_total`, `centro_masa_offset`, `combustible`, `combustible_max`, `energia`, `energia_max`, `temperatura`, `senal_tierra`, `velocidad`, `altitud`, `ciencia_obtenida`, `decisiones_log`).
- **S3**: Selector de Misión (`scenes/ui/SelectorMision.tscn`) y Hangar 3D (`scenes/hangar/Hangar3D.tscn`, `HangarUI.gd`, `CatalogoPiezas.gd`) con cuadrícula/ranuras 3D (Núcleo, Arriba, Abajo, Izquierda, Derecha), vista previa 3D modular en tiempo real, tecla `C` para cámara orbital libre, trade-offs en tiempo real (costo, masa total, balance energético y `centro_masa_offset`), y piezas necesarias para la ISS (módulos por fases Energía, Habitación, Laboratorio y propulsores RCS finos).
- **S4**: Nave del Jugador (`scenes/nave/NaveJugador.tscn`, `ControlVuelo.gd`, `SistemaDanos.gd`) como `RigidBody3D` 2.5D construida dinámicamente desde `GameState.piezas_instaladas`, con propulsores principales y laterales (RCS) incluyendo modo fino, consumo de combustible/energía, par de giro cuando la nave es asimétrica, cámara de juego + alternancia orbital con tecla `C`, y registro educativo en `GameState.telemetria["decisiones_log"]`.
- **S5**: Misión 5 **Ensamblaje ISS** (`scenes/misiones/MisionISS.tscn`): gravedad cero (`0G`), maniobras de precisión a baja velocidad (`< 0.5 m/s`) para alinear y acoplar módulos de la estación por fases (Energía, Habitación, Laboratorio) en órbita, alteración del centro de masa y giro de la estación al acoplar cada módulo, y emisión de `mision_finalizada` con diagnóstico en `decisiones_log`.
- **S6**: HUD en vivo (`scenes/ui/HUD.tscn`) con telemetría y alertas visuales/sonoras, y Reporte Post-Misión (`scenes/ui/ReporteFinal.tscn`) con desglose analítico de `decisiones_log` explicando por qué las decisiones del Hangar y vuelo provocaron el resultado.

## Tasks

- [x] **T1** (`S1, S2`) | Route: `inline` | Commit: `d6179e2` — Bootstrap repo (`PROJECT_CONTEXT.md`, `.gitignore`, `project.godot`, `autoload/GameState.gd`, `assets/PartMeshFactory.gd`, y pruebas unitarias de `GameState`).
- [x] **T2** (`S3`) | Route: `delegated` (Disjoint surface: `scenes/hangar/`) | Commit: `233abe3` — Hangar 3D modular, catálogo extendido con módulos ISS y RCS finos, cálculo de stats y centro de masa, cámara `C`.
- [x] **T3** (`S4`) | Route: `inline` (resumed after stalled subagent; surface: `scenes/nave/`) | Commit: `5b4b594` — `NaveJugador.tscn`, `ControlVuelo.gd`, `SistemaDanos.gd`: construcción 3D desde `GameState`, propulsión + RCS fino, física 2.5D, cámara `C` y colisiones.
- [x] **T4** (`S5`) | Route: `delegated` (Disjoint surface: `scenes/misiones/`) | Commit: `2aedac0` — `MisionISS.tscn` y `MisionISS.gd`: entorno 0G, estación ISS por fases (Energía, Habitación, Laboratorio), validación de acoplamiento `< 0.5 m/s` y actualización de masa/centro de masa de la estación.
- [x] **T5** (`S3, S6`) | Route: `inline` (resumed after stalled subagent; surface: `scenes/ui/`) | Commit: `8245406` — `SelectorMision.tscn`, `HUD.tscn`, `ReporteFinal.tscn` conectados a `GameState`.
- [x] **T6** (`S1-S6`) | Route: `inline` | Commit: `pending` — Seam integration, scene flow wiring (`SelectorMision` -> `Hangar3D` -> `MisionISS` -> `ReporteFinal`), y suite headless de verificación en Godot (`TEST_GAMESTATE_OK`, `TEST_E2E_ISS_OK`).

## Log

- **L1**: `si adelante, empiezaa a implementar ademas como primer diseño haremos el que incluye de la estacion espacial`
