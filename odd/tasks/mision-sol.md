# Odisea Orbital — Misión 3: Sonda al Sol

Feature tracking document for **Misión 3: Sonda al Sol** (*Estilo Parker Probe*) in Odisea Orbital.

## Specs

- **S1**: Habilitar Misión 3 (`sol`) en `GameState.MISIONES_CONFIG` (`presupuesto_max: 13000`, `masa_maxima: 2400.0`, `gravedad: 0.5`, `escena: "res://scenes/misiones/MisionSol.tscn"`, `habilitada: true`), añadir `"radiador_termico"` al catálogo y su malla 3D en `PartMeshFactory.gd`, añadir `sol_progreso`, `cargar_preset_sol()`, cálculo de `tiene_escudo_frontal`, `tiene_radiador`, `enfriamiento_total`, `tiene_espectrometro` y validaciones solares en `calcular_estadisticas_nave()` y `preparar_vuelo()`.
- **S2**: Adaptar `CatalogoPiezas.gd` y `HangarUI.gd` para Misión 3: exigir `Escudo Térmico` frontal en ranura Arriba `(0, 1)`, mostrar botón `"Cargar Preset Sonda Solar (Recomendado)"`, mostrar capacidad de enfriamiento de radiadores y advertir sobre piezas frágiles expuestas o falta de radiadores/espectrómetro.
- **S3**: Implementar `scenes/misiones/MisionSol.tscn` y `MisionSol.gd`: Sol con corona emisiva en `(0, 30, 0)`, atracción solar radial (`0.5 m/s²`), flujo térmico inverso a distancia, bloqueo térmico cuando la nariz con `escudo_carbono` apunta al Sol (`dot >= 0.88`), calentamiento acelerado al girar para exponer el `Espectrómetro` lateral en zona de perihelio, daño/fusión estructural por encima de `1000 °C` y victoria al completar `100%` de escaneo solar y estabilizar temperatura (`< 650 °C`).
- **S4**: Adaptar `SelectorMision.gd`/`SelectorMision.tscn`, `HUD.gd` (mostrar `ESCANEO SOL: %`, `ESCUDO: ALINEADO / EXPUESTO`, `TEMP` con alerta térmica `> 750 °C` / `> 1000 °C`, `FLUJO: °C/s`), y `ReporteFinal.gd` (métricas de `Temperatura Pico`, `Escaneo Solar`, `Radiación Bloqueada`).
- **S5**: Pruebas headless (`test_gamestate.gd`, `test_e2e_sol.gd` cubriendo fallo por calor > 1000°C y éxito con escudo + giro lateral + enfriamiento, y regresiones `test_e2e_iss.gd`, `test_e2e_luna.gd`, `test_e2e_oscuro.gd`, `test_ps3_input.gd`) más playtest gráfico en vivo sobre `MisionSol`.

## Tasks

- [x] **T1** (`S1`) | Route: `inline` | Commit: `2ad6838` — Extender `GameState.gd` y `PartMeshFactory.gd` con `radiador_termico`, `MISIONES_CONFIG["sol"]`, `sol_progreso`, `cargar_preset_sol()` y validaciones térmicas.
- [x] **T2** (`S2`) | Route: `inline` | Commit: `1823163` — Actualizar `CatalogoPiezas.gd` y `HangarUI.gd` para radiadores, escudo frontal obligatorio y métricas solares.
- [x] **T3** (`S3`) | Route: `inline` | Commit: `d89c157` — Implementar `scenes/misiones/MisionSol.tscn` y `MisionSol.gd` (Sol, zona de perihelio, cálculo térmico direccional, daño > 1000°C y escaneo lateral).
- [x] **T4** (`S4`) | Route: `inline` | Commit: `5054695` — Adaptar `SelectorMision.gd`/`SelectorMision.tscn`, `HUD.gd` y `ReporteFinal.gd` para Misión 3 (Sonda al Sol).
- [x] **T5** (`S5`) | Route: `inline` | Commit: `pending (this commit)` — Pruebas unitarias, E2E Sonda al Sol + regresiones, y playtest visual en vivo.

## Log

- **L1**: `Adelante` (autorización tras confirmar **Misión 3: Sonda al Sol** como siguiente paso).
- **L2**: `tests/test_gamestate.gd` + `tests/test_e2e_sol.gd` + suites de regresión (`test_ps3_input.gd`, `test_e2e_iss.gd`, `test_e2e_luna.gd`, `test_e2e_oscuro.gd`) y playtest visual en vivo (`SOL_RESULT: terminada=true exito=true scan=100 temp=400 temp_pico=400`).