# Odisea Orbital — Modo Automático / Manual e Idioma Español / Inglés

Feature tracking document for dual Pilot Mode (**Automático** vs **Manual** across all 5 missions + extensible future-mission fallback) and full **Español / Inglés (`es` / `en`)** localization across UI, catalog, missions, and reports.

## Specs

- **S1**: Añadir `idioma` (`"es"` / `"en"`, default `"es"`) y `modo_piloto` (`"manual"` / `"auto"`, default `"manual"`) en `GameState.gd` junto con señales `idioma_cambiado` y `modo_piloto_cambiado`, métodos `alternar_idioma()`, `establecer_idioma()`, `alternar_modo_piloto()`, `establecer_modo_piloto()`, `tr_ui()` y módulo `autoload/Localization.gd` con traducciones completas ES/EN para misiones, catálogo de piezas y mensajes del sistema/vuelo.
- **S2**: Extender `ControlVuelo.gd`, `NaveJugador.gd` y `SistemaDanos.gd` para soportar modo `auto` (delegando en `obtener_comando_autopiloto(nave, delta)` de la escena activa o usando controlador genérico PD para cualquier misión futura, respetando físicas, combustible, batería y latencia marciana) y alternancia rápida `[F]` / botón PS3 Options, manteniendo todos los mensajes bilingües ES/EN.
- **S3**: Implementar `obtener_comando_autopiloto(nave, delta)` en `MisionLuna.gd`, `MisionOscuro.gd`, `MisionSol.gd`, `MisionMarte.gd` y `MisionISS.gd`, además de localizar todas sus alertas, eventos de diagnóstico y motivos finales a ES/EN.
- **S4**: Actualizar `CatalogoPiezas.gd`, `Hangar3D.gd` y `HangarUI.gd` con soporte dinámico completo ES/EN (categorías por ID estable, nombres, descripciones, ranuras 3D, trade-offs, validaciones, botones `[Idioma: ES/EN]` y `[Piloto: Manual/Auto]`).
- **S5**: Actualizar `SelectorMision.tscn/.gd`, `HUD.tscn/.gd` y `ReporteFinal.tscn/.gd` con botones accesibles para alternar **Español / English** y **Manual / Automático**, refrescando en vivo toda la telemetría, badges, controles y diagnósticos sin reiniciar escena.
- **S6**: Añadir pruebas headless (`test_autopilot_and_i18n.gd` validando cambio ES/EN en todas las pantallas, autopiloto en misiones y fallback genérico para misiones futuras) más regresión completa de las suites previas y playtest gráfico en vivo.

## Tasks

- [x] **T1** (`S1`) | Route: `inline` | Commit: `810c62e` — Crear `autoload/Localization.gd` y extender `autoload/GameState.gd` con `idioma`, `modo_piloto` y traducciones de catálogo/misiones/diagnósticos.
- [x] **T2** (`S2`) | Route: `inline` | Commit: `fb780da` — Extender `ControlVuelo.gd`, `NaveJugador.gd` y `SistemaDanos.gd` con autopiloto extensible (contrato + fallback) y mensajes ES/EN.
- [x] **T3** (`S3`) | Route: `inline` | Commit: `b8c662a`, `28de764` — Implementar `obtener_comando_autopiloto` y mensajes bilingües ES/EN en las 5 misiones (`MisionLuna`, `MisionOscuro`, `MisionSol`, `MisionMarte`, `MisionISS`).
- [x] **T4** (`S4`) | Route: `inline` | Commit: `b3e7c88`, `28de764` — Traducir y añadir toggles ES/EN y Manual/Auto en `CatalogoPiezas.gd`, `Hangar3D.gd` y `HangarUI.gd`.
- [x] **T5** (`S5`) | Route: `inline` | Commit: `b7e5384` — Actualizar `SelectorMision`, `HUD` y `ReporteFinal` con toggles ES/EN y Manual/Auto en vivo y soporte bilingüe completo.
- [x] **T6** (`S6`) | Route: `inline` | Commit: `5b96c81` — Pruebas `test_autopilot_and_i18n.gd`, ampliación de `test_gamestate.gd`, batería completa de regresión y playtest gráfico en inglés y modo automático.

## Log

- **L1**: `quiero que añadas un modo automatico y uno manual, en el automatico juega solo, y en manual juego yo, para cada mision y futuras, ademas añade el boton para elegir entre ver el juego en español y ingles, eso incluye que edites todo para que tenga soporte para ingles y español`
- **L2**: Verificación completa tras `28de764` y `5b96c81`: 8/8 suites headless en verde (`test_gamestate`, `test_ps3_input`, `test_e2e_iss`, `test_e2e_luna`, `test_e2e_oscuro`, `test_e2e_sol`, `test_e2e_marte`, `test_autopilot_and_i18n` con las 5 misiones completadas en automático e inglés + fallback genérico en misión futura) y playtest gráfico en OpenGL (`SelectorMision`, `Hangar3D`, `MisionMarte`).
