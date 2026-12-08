---
author: Manel Fernandez
branch: main
status: done
---

# Fase 1 — que compile y arranque

## Intent

Store Desk 0.1 se escribió sin Flutter a mano. Esta fase la deja compilando, sin avisos del
analizador y arrancando en macOS, sin cambiar su comportamiento (TAREA.md, Fase 1).

## Scope

- Dentro: carpeta `macos/` generada y entitlements (sin sandbox, `network.client`); `flutter pub get`;
  `flutter analyze` sin errores y sin avisos razonables; `flutter run -d macos`; navegar las cuatro
  pantallas; crear una app en el registro local sin claves.
- Fuera: tests del núcleo (Fase 2), modo Simular y llamadas reales (Fase 3), mejoras (Fase 4).

## Checklist

- [x] `macos/` existe; ambos entitlements con `app-sandbox=false` y `network.client=true` — prueba: plutil.
- [x] `flutter pub get` OK — prueba: salida del comando.
- [x] `flutter analyze` sin errores — prueba: salida del comando.
- [x] Compila y arranca en macOS — prueba: `flutter build macos --debug` y la app abierta.
- [x] Cuatro pantallas navegables y app creada en el registro local — prueba: `test/app_smoke_test.dart`
      (sin control de escritorio en la sesión no hubo capturas; el recorrido manual queda para Manel).

## Evidence

- `macos/` ya estaba generada. `plutil -p`: DebugProfile y Release con `app-sandbox=false`,
  `network.client=true` (DebugProfile además `allow-jit` y `network.server`).
- `flutter pub get`: «Got dependencies!».
- `flutter analyze` inicial: 4 errores, 12 infos. Corregido:
  - `LocalDataNotifier.update` chocaba con `AsyncNotifier.update` de Riverpod → renombrado a `mutate`
    (3 llamadas en `settings_page.dart`).
  - `test/widget_test.dart` era la plantilla del contador (`MyApp`) → borrado; sustituido por
    `test/app_smoke_test.dart`.
  - `package:flutter/material.dart` obsoleto desde 3.47 → `package:material_ui/material_ui.dart`
    (dependencia nueva `material_ui: ^1.11.1`, paquete oficial de Flutter).
  - `DropdownButtonFormField.value` obsoleto → `initialValue`.
  - `<app>` en comentario de doc → entre backticks.
  - `dart format lib` (principio 4) y `dart fix --code=curly_braces_in_flow_control_structures`
    (22 llaves que el formateo hizo necesarias).
- `flutter analyze` final: «No issues found!». `dart format --set-exit-if-changed`: 0 cambiados.
- Equivalencia: los 16 archivos de `lib/`, sin espacios, llaves ni comas, son idénticos al original
  tras aplicar solo las sustituciones previstas (import, `update→mutate`, `initialValue`, backticks).
- `flutter build macos --debug`: «✓ Built build/macos/Build/Products/Debug/store_desk.app».
- `flutter run -d macos`: arranca (Impeller/Metal, VM service activo), sin excepciones en el log;
  proceso vivo.
- `flutter test`: «+1: All tests passed!» — arranca sin claves (llavero y disco sustituidos),
  recorre Cuentas, Historial, Ajustes y Precios sin excepciones, crea «Juego de prueba» con package
  `com.ejemplo.juego` y queda guardada en el registro local.
- `rsc risk`: **tier 2** (clase `store-writes`: `asc_client.dart`, `play_client.dart`,
  `pricing_service.dart`, solo formato y llaves). Exige spec ASDD + aprobación humana.

- Promovida a ASDD por tier 2: spec `02-DOCS/wiki/sdd/specs/fase-1-compilar-y-arrancar.md`,
  `rsc spec gate`: PASS.
- Panel de tres refuters:
  - seguridad: 0 hallazgos (`material_ui` de pub.dev con sha256; nada secreto en el commit).
  - correctness: 0 bloqueantes; 1 nit (`initialValue` no se re-evalúa si la lista de Apple se
    recarga con el diálogo abierto; hoy inalcanzable: diálogo modal). Queda como suposición en la spec.
  - tests: 3 should-fix, 2 preguntas. Corregidos los dos primeros: el test ahora comprueba que cada
    pestaña muestra su pantalla y oculta las otras, y el aviso de «sin claves» en Cuentas. Mutantes
    `onDestinationSelected: (i) {}`, `IndexedStack(index: 0)` y `isLabelVisible: false`: los tres
    KILLED (antes sobrevivían). El tercero (sin tests en rutas de escritura) es alcance de la Fase 2.
    La equivalencia «sin llaves» era débil: sustituida por la prueba de abajo.
- Prueba fuerte en las rutas always-human: `dart format` del original de `HEAD` contra el actual.
  La única diferencia son 10 llaves que envuelven el cuerpo de una sola sentencia de un `if`
  (`asc_client.dart` 3, `play_client.dart` 3, `pricing_service.dart` 4). Ningún `else`.
- `flutter test` +1 verde, `flutter analyze` sin issues tras las correcciones.

## Next

Fase cerrada (2026-12-08). Aprobada por Manel el 2026-11-29 (diff de las rutas always-human) y en main.
Siguió la Fase 2, tests del núcleo.
