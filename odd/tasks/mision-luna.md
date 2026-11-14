# Odisea Orbital — Misión 1: Alunizaje Clásico

Feature tracking document for **Misión 1: Alunizaje Clásico** (*Cara visible de la Luna*) in Odisea Orbital.

## Specs

- **S1**: Habilitar Misión 1 (`luna`) en `GameState.MISIONES_CONFIG` (`presupuesto_max: 10000`, `masa_maxima: 2500.0`, `gravedad: 1.62`, `escena: "res://scenes/misiones/MisionLuna.tscn"`, `habilitada: true`), añadir la pieza `patas_aterrizaje` al catálogo y su malla 3D en `PartMeshFactory.gd`, más `cargar_preset_luna()` y cálculo de `tiene_patas` / `twr_mision`.
- **S2**: Adaptar Hangar (`CatalogoPiezas.gd`, `HangarUI.gd`) y Selector (`SelectorMision.gd`) para mostrar Misión 1 como jugable, listar y previsualizar `patas_aterrizaje`, cargar Preset Lunar en Hangar, y advertir si faltan patas de aterrizaje o el empuje es insuficiente para la gravedad lunar (`TWR < 1.1`).
- **S3**: Adaptar `ControlVuelo.gd` y `SistemaDanos.gd` para física lunar (`gravedad = 1.62 m/s²`, empuje escalado a potencia real del motor para que el Motor Químico sea clave frente a gravedad lunar, y umbral de impacto lunar de `5.0 m/s` con patas vs `2.5 m/s` sin patas, rompiendo patas/casco y registrando en `decisiones_log`).
- **S4**: Implementar `scenes/misiones/MisionLuna.tscn` y `scenes/misiones/MisionLuna.gd`: entorno lunar sin atmósfera con gravedad constante `1.62 m/s²`, terreno y Zona de Alunizaje iluminada, descenso controlado (`W/A/D`), detección de alunizaje seguro (`< 5.0 m/s`, inclinación estable) vs fallo por choque/volcadura, y emisión de `mision_finalizada`.
- **S5**: Adaptar `HUD.gd` y `ReporteFinal.gd` para telemetría lunar (altitud, velocidad vs `< 5.00 m/s`, dirección a zona de alunizaje, estado de patas) y diagnóstico post-misión específico para Misión 1.
- **S6**: Pruebas headless (`test_gamestate.gd`, `test_e2e_luna.gd` y regresión `test_e2e_iss.gd`) más prueba de vuelo real controlada sobre `MisionLuna`.

## Tasks

- [x] **T1** (`S1`) | Route: `inline` | Commit: `7bcf849` — Extender `GameState.gd` y `PartMeshFactory.gd` con `patas_aterrizaje`, `MISIONES_CONFIG["luna"]`, `cargar_preset_luna()` y `luna_progreso`.
- [x] **T2** (`S2, S3`) | Route: `inline` | Commit: `fc87936` — Actualizar `CatalogoPiezas.gd`, `HangarUI.gd`, `ControlVuelo.gd` y `SistemaDanos.gd` para trade-offs lunares (TWR, patas, umbral `5.0 m/s`).
- [x] **T3** (`S4`) | Route: `inline` | Commit: `888c17a` — Implementar `scenes/misiones/MisionLuna.tscn` y `MisionLuna.gd`.
- [x] **T4** (`S5`) | Route: `inline` | Commit: `4f14348` — Adaptar `SelectorMision.gd`, `HUD.gd` y `ReporteFinal.gd` para soportar tanto Misión 1 (Luna) como Misión 5 (ISS).
- [x] **T5** (`S6`) | Route: `inline` | Commit: pending (T5 cierre) — Pruebas unitarias, E2E Luna + regresión ISS, y prueba de pilotaje visual en vivo.

## Log

- **L1**: `empieza` (autorización tras confirmar `Misión 1: Alunizaje Clásico` como siguiente fase).
- **L2**: Tests headless (`test_gamestate.gd`, `test_e2e_iss.gd`, `test_e2e_luna.gd`) aprobados y prueba gráfica en vivo (`playtest_luna.gd`) completada con alunizaje en plataforma a `0.00 m/s` y patas intactas.
