---
type: verification
slug: widgets-anuncios
date: 2026-12-10
branch: feature/widget-anuncios
---

# Verificación — widgets-anuncios (2026-12-10)

| Comprobación | Resultado |
|---|---|
| `flutter analyze` | sin avisos |
| `flutter test` (rama con `main` al día) | 1523 en verde |
| `flutter build macos --debug` (incluye el widget) | OK (agente desarrollador) y la app arrancada por `flutter run` |
| `flutter build ios --simulator --debug --no-codesign` | OK (agente desarrollador) |
| `swiftc -typecheck` del widget, macOS e iOS simulador | OK |
| Programa Swift de comprobación (cobertura y «Datos hasta» solo con tiendas) | pasa; falla con el fichero anterior |
| `rsc risk --base main` | tier 1; un revisor (2 hallazgos corregidos) |
| Prueba manual en el Mac (CA7) | Manel: «Se ve bien» |
| Prueba manual en el iPhone (CA8) | **no hecha** |

## Criterios

- CA1–CA6, CA9: tests de Dart (`widget_snapshot_test`, `ad_revenue_test`, `widget_bridge_test`).
- CA7: Mac confirmado a ojo; iPhone pendiente.
- CA8: tests de Dart de la descarga en iOS; sin prueba en dispositivo.

## Vuelta atrás

Revertir el merge. El formato del resumen sigue en v1 con claves opcionales: un widget anterior ignora los
anuncios y uno nuevo lee un resumen anterior como «sin AdMob». El histórico de AdMob de iOS es un fichero nuevo
en la carpeta de la app; quedarse sin él no rompe nada.
