---
author: Manel Fernandez
branch: feature/admob-ignorar-apps
status: review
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
- [x] Anuncios dentro de la tarjeta de cada tienda del Resumen de una app: App Store, los de iOS; Google Play, los de Android. Misma ventana de 30 días que la tarjeta (su `dataUntil`), cambio frente a los 30 anteriores y «estimado» si la ventana toca los últimos 3 días. Sin app de AdMob de esa plataforma, nada extra. Núcleo: `adRevenueByAppPlatform`.
- [x] Resumen de todas las apps: cada app muestra sus ventas y el total de sus anuncios (iOS + Android) en el periodo elegido, con el mismo formato.
- [x] Fuera la fila «Ventas / Anuncios / Ventas + anuncios» (`OverviewAdsRow`), `previousSales`, `adsFigureFor` y su provider. `adRevenueByApp` se queda: lo usan las consultas de la CLI y el aviso de apps sin asignar.
- [x] Ingresos de anuncios solo en US$; otras monedas, con la nota ya existente.
- [x] Resumen de todas las apps: anuncios dentro de cada tarjeta de tienda (periodo elegido, con cambio), sin fila aparte; el total de todas las apps suma los anuncios de las apps asociadas (30b04f6, 810208e). Suite: 1498 verdes.
- [x] Anuncios convertidos a US$ con la tabla de cambio de las ventas (tests en `test/features/admob_overview_test.dart`).
- [x] Probado por Manel en su Mac (2026-12-10): «Todo bien», dos veces (la segunda con portafolio, total y conversión).

## Evidence
- Tests nuevos: JSON/merge/deshacer de `ignored`, `adRevenueByApp` sin ignoradas, «Ignorar» por la ruta real (banner y deshacer), diálogo con solo «Cerrar».
- Anuncios por tienda y por plataforma: 4 pruebas de `adRevenueByAppPlatform` (separa iOS y Android, sin entrada si falta la plataforma, ignoradas y sin asociar fuera, asociación a mano). Primero en rojo.
- `test/features/overview_ads_test.dart` reescrito (8 pruebas): iOS en App Store y Android en Google Play, solo iOS, ignorada, sin AdMob, «estimado», cambio, portafolio (total y sin AdMob). Primero en rojo.
- `test/features/overview_page_test.dart`: la prueba de 200 px ahora sustituye las credenciales (la tarjeta consulta AdMob y dejaba un temporizador pendiente).
- Goldens del Resumen (`overview-*`, `all-apps-overview-*`): sin cambios, no se regeneraron.
- Suite completa: 1497 pruebas en verde. `flutter analyze`: sin avisos. `rsc risk`: tier 1.
- Por confirmar: `flutter analyze` y la suite se pasaron sobre el árbol con commits ajenos (`750e820`, `c49406d`, `7901746`) que aparecieron durante el trabajo; ninguno toca los archivos de esta FTD.

## Next
Revisión y PR. Los widgets de iOS y macOS con «Anuncios» quedan fuera de este cambio (decisión registrada en `sdd/decisions.md`).
