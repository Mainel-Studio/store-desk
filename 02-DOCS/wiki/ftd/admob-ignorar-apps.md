---
author: Manel Fernandez
branch: feature/admob-ignorar-apps
status: in-progress
---
# AdMob: ignorar apps y diálogo de asociación

## Intent
Poder dejar fuera las apps de AdMob ocultas, y que la lista de asociación siga la estética de la app.

## Scope
La API de AdMob no dice qué apps están ocultas (v1 y v1beta, campos de App revisados). El usuario las marca con «Ignorar esta app» en la lista de asociación. Una app ignorada no cuenta: ni sin asignar, ni en ingresos. Se deshace eligiendo «Sin asociar» o una app.

## Checklist
- [x] `AdHistory.ignored` (JSON `ignored`, opcional, compatible con históricos anteriores); `withIgnored`; asociar deja de ignorar; el refresco lo conserva.
- [x] `adRevenueByApp` salta las ignoradas.
- [x] Lista: opción «Ignorar esta app», ignoradas al final y atenuadas con «Ignorada».
- [x] Diálogo con `DeskGroup`/`DeskRow`/`DeskSelect` y un único botón «Cerrar» (las elecciones se guardan al momento).
- [x] AdMob en las cuentas de la barra lateral: solo si está conectada; verde si va, rojo si la última actualización falló.
- [x] AdMob se actualiza sola: al abrir la app si lo guardado tiene más de una hora, y cada 3 horas (como las tiendas).
- [x] Tarjeta de AdMob en Ajustes con el mismo formato que Apple y Google (`AccountHeaderRow` + `DeskGroup` + `AccountCardActions`).
- [ ] Probado por Manel en su Mac.

## Evidence
- Tests nuevos: JSON/merge/deshacer de `ignored`, `adRevenueByApp` sin ignoradas, «Ignorar» por la ruta real (banner y deshacer), diálogo con solo «Cerrar».
- `flutter test`: pasa la suite. `flutter analyze`: sin avisos. `rsc risk`: tier 1.

## Next
Revisión y PR. Después, mover los anuncios dentro de las tarjetas (por tienda y en el portafolio).
