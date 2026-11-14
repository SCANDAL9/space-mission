# Odisea Orbital — Misión 2: El Lado Oscuro

Feature tracking document for **Misión 2: El Lado Oscuro** (*Cara oculta de la Luna*) in Odisea Orbital.

## Specs

- **S1**: Habilitar Misión 2 (`lado_oscuro`) en `GameState.MISIONES_CONFIG` (`presupuesto_max: 12000`, `masa_maxima: 2800.0`, `gravedad: 1.62`, `velocidad_aterrizaje_max: 5.0`, `escena: "res://scenes/misiones/MisionOscuro.tscn"`, `habilitada: true`), añadir `oscuro_progreso`, `telemetria["iluminacion_solar"]`, `cargar_preset_lado_oscuro()`, cálculo de `tiene_repetidor` / `repetidor_count` en `calcular_estadisticas_nave()` y trazabilidad en `preparar_vuelo()`.
- **S2**: Adaptar `HangarUI.gd` y `CatalogoPiezas.gd` para Misión 2: mostrar botón `"Cargar Preset Lado Oscuro"`, métricas de TWR lunar, patas de aterrizaje, detección de `Satélite Repetidor`, y advertencias educativas si falta repetidor o capacidad de batería suficiente para la zona de sombra.
- **S3**: Adaptar `ControlVuelo.gd` para respetar `telemetria["iluminacion_solar"]` en la recarga solar (los paneles solares dejan de generar en sombra lunar, haciendo críticas las baterías) y ocultar la línea predictiva de trayectoria durante pérdida total de señal (`senal_tierra <= 5.0`).
- **S4**: Implementar `scenes/misiones/MisionOscuro.tscn` y `MisionOscuro.gd`: entorno lunar día -> terminador -> cara oculta oscura (`iluminacion_solar = 0.0` y corte de línea de vista terrestre detrás de la Luna), mecánica de despliegue orbital del `Satélite Repetidor` (`[R]` o `attempt_deploy_relay()`), mantenimiento de enlace (`85%` señal) si se soltó en órbita iluminada vs apagón (`0%` señal / vuelo a ciegas) sin él, y aterrizaje en la Baliza de la Cara Oculta (`< 5.0 m/s` con patas, `< 2.5 m/s` sin patas).
- **S5**: Adaptar `SelectorMision.gd`/`SelectorMision.tscn`, `HUD.gd` (incluyendo apagón real de telemetría cuando `senal_tierra <= 5.0` y estado/botón de repetidor) y `ReporteFinal.gd` para Misión 2.
- **S6**: Pruebas headless (`test_gamestate.gd`, `test_e2e_oscuro.gd` cubriendo ruta con repetidor + apagón sin repetidor, y regresión `test_e2e_iss.gd` / `test_e2e_luna.gd`) más prueba gráfica en vivo sobre `MisionOscuro`.

## Tasks

- [x] **T1** (`S1`) | Route: `inline` | Commit: `13bda98` — Extender `GameState.gd` con `MISIONES_CONFIG["lado_oscuro"]`, `oscuro_progreso`, `iluminacion_solar`, `tiene_repetidor` y `cargar_preset_lado_oscuro()`.
- [x] **T2** (`S2, S3`) | Route: `inline` | Commit: `add206f` — Actualizar `CatalogoPiezas.gd`, `HangarUI.gd` y `ControlVuelo.gd` para trade-offs de repetidor/batería, sombra solar y apagón de trayectoria.
- [x] **T3** (`S4`) | Route: `inline` | Commit: `3d539a0` — Implementar `scenes/misiones/MisionOscuro.tscn` y `MisionOscuro.gd` (zona iluminada, despliegue orbital de repetidor, zona de sombra/apagón y baliza en cara oculta).
- [x] **T4** (`S5`) | Route: `inline` | Commit: `0cf82e5` — Adaptar `SelectorMision.gd`/`SelectorMision.tscn`, `HUD.gd` y `ReporteFinal.gd` para Misión 2 y apagón de telemetría.
- [x] **T5** (`S6`) | Route: `inline` | Commit: cierre T5 — Pruebas unitarias, E2E Lado Oscuro + regresión ISS/Luna, y playtest visual en vivo.

## Log

- **L1**: `revisa, guarda en un commit y luego arranca con la mision 2` (autorización explícita para Misión 2 tras guardar el commit `3acf4ce` del soporte para mando).
- **L2**: Tests headless (`test_gamestate.gd`, `test_ps3_input.gd`, `test_e2e_iss.gd`, `test_e2e_luna.gd`, `test_e2e_oscuro.gd`) aprobados y prueba gráfica en vivo (`playtest_oscuro.gd`) completada con repetidor en órbita (85% señal en sombra) y alunizaje a `0.00 m/s` en la baliza oculta.