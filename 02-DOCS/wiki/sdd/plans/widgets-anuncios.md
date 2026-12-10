---
type: plan
title: Plan — Anuncios en los widgets de iOS y macOS
slug: widgets-anuncios
branch: feature/widget-anuncios
status: approved-autopilot
timestamp: 2026-12-10T23:30:00Z
---

# Plan — Anuncios en los widgets de iOS y macOS

Spec: [widgets-anuncios](../specs/widgets-anuncios.md). Modo: autopilot.

## Arquitectura

1. **Núcleo (Dart, puro).** Una función nueva da los anuncios del portafolio por tramo de días: recorre las apps de
   AdMob del histórico con las mismas reglas que `adRevenueByAppPlatform` (asociadas, no ignoradas, solo iOS y
   Android) y suma sus importes por tramo, en su moneda. El resumen del widget gana:
   - `ads` por tramo, en US$ (convertido con la tabla predeterminada, `sumUsd`), solo cuando hay dato;
   - `ads: true` arriba cuando AdMob está conectado (hay histórico), para distinguir «sin AdMob» (dos cifras) de
     «sin anuncios en el periodo» («—»);
   - `adsUnconverted` cuando algún importe no tiene tipo.
   La versión del formato sigue en 1: todo es opcional, así un widget antiguo ignora lo nuevo y uno nuevo lee un
   resumen antiguo como «sin AdMob».
2. **App (Dart).** `widgetSyncProvider` y el refresco en segundo plano pasan el histórico de AdMob al resumen y
   lo reescriben cuando cambia.
3. **iOS descarga AdMob.** Se separa «puede enlazar» (macOS, Windows) de «puede descargar» (macOS, Windows, iOS).
   En iOS el histórico va en la carpeta de datos de la app, con la cuenta sacada de la credencial importada (como
   Windows). La actualización automática, el refresco en segundo plano (dentro de los 25 s, a la vez que las
   tiendas) y «Asociar apps» funcionan también en iOS. La tarjeta de iOS enlazada ofrece «Actualizar».
4. **Widget (Swift).** Lee `ads`, `adsUnconverted` y los `ads` por tramo; suma el periodo y el anterior con las
   mismas reglas que ventas; vista: mediano en fila de tres, pequeño en columna de tres, «Ads» → «Anuncios» en
   `Localizable.xcstrings`. Sin `ads: true`, como hoy.

## Riesgos

- Swift sin tests: se comprueba compilando el widget en macOS e iOS y con la prueba manual.
- El pequeño puede no caber: tipografía más compacta solo cuando hay tres cifras.
- iOS en segundo plano: AdMob comparte los 25 s con las tiendas; si no le da tiempo, se queda lo último.

## Tareas

| # | Tarea | CA | Riesgo | Comprobación |
|---|---|---|---|---|
| T1 | Núcleo: anuncios del portafolio por tramo (`adEarningsBySpan`) | CA1, CA2 | 1 | `flutter test test/domain/ad_revenue_test.dart` |
| T2 | Resumen del widget con `ads`, `adsUnconverted` y `ads: true` | CA1–CA5 | 1 | `flutter test test/domain/widget_snapshot_test.dart` |
| T3 | La app pasa AdMob al resumen (abierta y en segundo plano) | CA1, CA9 | 1 | `flutter test test/widget_bridge_test.dart` |
| T4 | iOS descarga AdMob (histórico propio, automática, Asociar, Actualizar) | CA8 | 1 | `flutter test test/features/admob_*` |
| T5 | Refresco en segundo plano de iOS incluye AdMob | CA8 | 1 | `flutter test test/widget_bridge_test.dart` |
| T6 | Widget Swift: lectura, suma y vista de tres cifras | CA5–CA7 | 1 | `flutter build macos --debug` y `flutter build ios --simulator --debug` |
| T7 | Verificación de cierre y prueba manual de Manel | todos | — | suite completa, analyze, capturas |

T1→T2→T3; T4→T5; T6 depende de T2 (formato). T4 es independiente de T1–T3.
