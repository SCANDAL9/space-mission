# Odisea Orbital — Misión 4: Descenso en Marte

Feature tracking document for **Misión 4: Descenso en Marte** (*Atmósfera y Latencia*) in Odisea Orbital.

## Specs

- **S1**: Habilitar Misión 4 (`marte`) en `GameState.MISIONES_CONFIG` (`presupuesto_max: 13500`, `masa_maxima: 3000.0`, `gravedad: 3.71`, `escena: "res://scenes/misiones/MisionMarte.tscn"`, `habilitada: true`), añadir `"paracaidas_supersonico"` (`tipo: "paracaidas"`) y `"computadora_vuelo"` (`tipo: "avionica"`) al catálogo y sus mallas 3D en `PartMeshFactory.gd`, añadir `marte_progreso`, `cargar_preset_marte()`, y cálculo de `tiene_paracaidas`, `tiene_computadora`, `latencia_entrada_seg` (1.5 s base, reducida por `computadora_vuelo`) y validaciones/decisiones marcianas en `calcular_estadisticas_nave()` y `preparar_vuelo()`.
- **S2**: Adaptar `CatalogoPiezas.gd` (categoría `"avionica"`, resúmenes de `frenado_aero` y `reduccion_lag`) y `HangarUI.gd` (botón `"Cargar Preset Marte (Recomendado)"`, métricas de latencia Tierra-Marte, paracaídas/patas y advertencias por ausencia de paracaídas/patas/computadora/escudo).
- **S3**: Implementar buffer real de latencia en `ControlVuelo.gd` activo cuando `GameState.mision_actual == "marte"` (retardo de 1.5 s sin computadora avanzada, reducido a ~0.5 s con `computadora_vuelo`), sin alterar las misiones 1, 2, 3 ni 5, y soportar límite de impacto marciano en `SistemaDanos.gd`.
- **S4**: Implementar `scenes/misiones/MisionMarte.tscn` y `MisionMarte.gd` (atmósfera marciana densa progresiva, fricción térmica de entrada atenuada por `escudo_carbono`, turbulencia lateral reducida por `computadora_vuelo`, despliegue de paracaídas con `[P]` / botón PS3 Círculo `○` y malla visual de canopia con arrastre aerodinámico y auto-adrizamiento, aterrizaje suave en cráter Jezero `< 5.0 m/s` con patas / `< 2.5 m/s` sin patas).
- **S5**: Adaptar `SelectorMision.gd`/`SelectorMision.tscn` (5/5 misiones activas), `HUD.gd` (`LATENCIA`, `PARACAÍDAS`, `DENSIDAD ATM`, aviso de comando en cola) y `ReporteFinal.gd` (métricas de `Velocidad de Aterrizaje`, `Paracaídas`, `Latencia Tierra-Marte`, `Patas`).
- **S6**: Pruebas headless (`test_gamestate.gd`, `test_e2e_marte.gd` verificando retardo real de input lag, mejora con computadora, despliegue de paracaídas, fallo sin frenado y victoria controlada, y regresiones `test_ps3_input.gd`, `test_e2e_iss.gd`, `test_e2e_luna.gd`, `test_e2e_oscuro.gd`, `test_e2e_sol.gd`) más playtest gráfico en vivo sobre `MisionMarte`.

## Tasks

- [x] **T1** (`S1`) | Route: `inline` | Commit: `57b78ad` — Extender `GameState.gd` y `PartMeshFactory.gd` con `"paracaidas_supersonico"`, `"computadora_vuelo"`, `MISIONES_CONFIG["marte"]`, `marte_progreso` y `cargar_preset_marte()`.
- [x] **T2** (`S2`) | Route: `inline` | Commit: `8829a64` — Actualizar `CatalogoPiezas.gd` y `HangarUI.gd` para aviónica, paracaídas, latencia estimada y preset Marte.
- [x] **T3** (`S3`) | Route: `inline` | Commit: `87706b3` — Añadir cola real de latencia Tierra-Marte en `ControlVuelo.gd` y soporte de patas marcianas en `SistemaDanos.gd`.
- [x] **T4** (`S4`) | Route: `inline` | Commit: `0429e5e` — Implementar `scenes/misiones/MisionMarte.tscn` y `MisionMarte.gd` (atmósfera, turbulencia, fricción térmica, paracaídas desplegable y aterrizaje).
- [x] **T5** (`S5`) | Route: `inline` | Commit: `208f527` — Adaptar `SelectorMision.gd`/`SelectorMision.tscn`, `HUD.gd` y `ReporteFinal.gd` para Misión 4 (5/5 campaña activa).
- [x] **T6** (`S6`) | Route: `inline` | Commit: `pending (this commit)` — Pruebas unitarias, E2E Descenso en Marte + regresiones de toda la campaña, y playtest visual en vivo.

## Log

- **L1**: `arranca` (autorización del usuario tras finalizar Misión 3 para arrancar Misión 4: Descenso en Marte).
- **L2**: `tests/test_gamestate.gd` + `tests/test_e2e_marte.gd` + suites de regresión (`test_ps3_input.gd`, `test_e2e_iss.gd`, `test_e2e_luna.gd`, `test_e2e_oscuro.gd`, `test_e2e_sol.gd`) y playtest visual en vivo (`MARTE_RESULT: terminada=true exito=true para=true lag=0.5 temp_pico=20`).
