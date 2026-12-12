---
type: constitution
title: store_desk — Constitución
description: Los principios no negociables que obedece cada fase rsc-sdd en store_desk.
tags: [sdd, constitution]
timestamp: 2026-11-29T11:30:00Z
topic: sdd
version: v1.1.0
---

# store_desk — Constitución

> Versión: v1.1.0 · Ratificada: 2026-11-29 · Última enmienda: 2026-12-12
> Objetivo: app de Mac en Flutter para gestionar los precios de IAP y suscripciones en App Store
> Connect y Google Play, con ajuste por poder adquisitivo (uso interno de Mainel Studio).
> Tipo: software · alcance: growing · los cambios van directos a `main`.
> La mecánica de cada stack vive en la skill `flutter` y en `02-DOCS/wiki/stack/*`; aquí solo se
> ratifica el principio.

## 1. Canon de stack

1. Dart + Flutter, solo escritorio macOS. Flutter stable (3.50 en la máquina de desarrollo); SDK de
   Dart fijado en `pubspec.yaml` (`>=3.4.0 <4.0.0`). Detalle: skill `flutter`.
2. Estado con `flutter_riverpod` 2.x; HTTP con `package:http`; JWT con `dart_jsonwebtoken`.
   Cambiar el gestor de estado o la librería HTTP es una enmienda MAJOR. Toda dependencia nueva se
   registra en `decisions.md` (principio 17).
3. `pubspec.lock` se versiona; `flutter pub get` debe reproducir el mismo árbol.

## 2. Listón de calidad

4. `dart format --set-exit-if-changed lib test` limpio y `flutter analyze` con 0 errores y 0 avisos
   (`flutter_lints` + `analysis_options.yaml`) en cada commit.
5. Todo cambio en `lib/src/core/`, `lib/src/domain/` o `lib/src/data/` llega con tests en `test/`
   que corren sin red y sin claves reales (`MockClient` de `package:http/testing.dart`, respuestas en
   `test/fixtures/`). `flutter test` en verde. La UI (`lib/src/features/`) no exige tests. Sin
   umbral de cobertura.
6. Un bug en `core/`, `domain/` o `data/` se corrige con un test que primero lo reproduce en rojo.

## 3. Convenciones

7. Arquitectura hexagonal en `packages/store_desk_core/lib/src`, con las dependencias siempre
   hacia dentro: `core/` (modelos y lógica pura) ← `domain/` (reglas y planes) ← `application/`
   (casos de uso: `ApplyFlow`, registro de conexiones); `ports/` son los contratos que el dominio
   pide; `adapters/` y `data/` los cumplen y son los únicos que hablan HTTP, llavero o disco.
   Ningún archivo de `core/`, `domain/`, `application/` o `ports/` importa `adapters/` ni `data/`:
   lo vigila `test/architecture/layers_test.dart`, sin excepciones. En la app, `features/` monta los
   adaptadores (`kPricePlanners`, `kListingRequests`…) y la lógica de cada pantalla que envía vive
   en su controlador, no en el widget.
8. Una tienda o un servicio nuevo es una carpeta en `adapters/` más una línea de registro
   (`kConnections` en el núcleo, `kConnectionUis` en la app); no se añaden ramas por tienda en el
   dominio ni en las pantallas. `AscClient` y `PlayClient` son solo transporte: autenticación,
   peticiones y parseo, sin lógica de precios ni de planes. Las peticiones de escritura se
   construyen tras un puerto (`ports/*_writing.dart`), y Simular y Aplicar usan el mismo.
9. Todo fallo de API se convierte en `ApiException` con tienda, estado HTTP y mensaje de la tienda.
   Nunca se traga un error ni se sustituye por un valor por defecto en silencio.
10. Commits: gitmoji + Conventional Commits (`✨ feat(scope): asunto`). Lo impone
    `.rsc/gitmoji-guard.mjs`.

## 4. Ramas y entrega

11. Los cambios van directos a `main`. Cada commit deja los principios 4 y 5 en verde.
12. **La autoría de git es del humano.** Sin `Co-Authored-By` de una IA ni pie "generated with".
    Se aplica en la fase `ship`.

## 5. Suelo de seguridad y privacidad

13. Nunca se versiona un secreto (`.p8`, JSON de cuenta de servicio, tokens). Las credenciales
    viven solo en el llavero de macOS (servicio `com.mainelstudio.storedesk`); nunca en
    `store_desk.json`, el historial, los logs ni un `print`. `.gitignore` excluye `*.p8`.
    Base: `security-audit`.
14. Ninguna escritura real contra App Store Connect o Google Play sin un OK explícito de Manel que
    nombre producto y países. El modo Simular construye exactamente las mismas peticiones que
    Aplicar.
15. Las rutas que escriben en las tiendas o tocan credenciales y entitlements son *always-human*
    (tier 2 en `rsc risk`, vía `.rsc/sello-config.json`): nunca se dan por buenas sin revisión
    humana. Lista en `REVIEW.md`.
16. El comportamiento de las APIs de las tiendas (endpoints, esquemas de cuerpo, límites,
    `regionsVersion`) se verifica contra la documentación oficial vigente antes de cambiarlo, y el
    enlace queda en el commit o en el documento de la feature. Skill:
    `source-grounded-development`.

## 6. Suelo de UX / accesibilidad

17. Material 3. Todas las pantallas se usan con teclado (Tab, Enter, Esc). Toda acción de escritura
    o destructiva muestra antes una confirmación con la lista de cambios. Todo error de API se ve
    en pantalla con el mensaje de la tienda.

## 7. Conocimiento y decisiones

18. Toda decisión significativa se añade a `02-DOCS/wiki/sdd/decisions.md` (fecha, opciones, por
    qué). La constitución es el registro de decisiones de mayor rango.

## Definition of Done (el listón contra el que corre `verify`)

Un cambio se da por terminado solo si se cumple TODO:

- [ ] `dart format` y `flutter analyze` limpios (principio 4).
- [ ] `flutter test` en verde; cambios en core/domain/data con tests sin red (principios 5-6).
- [ ] Capas, clientes y errores según las convenciones; commit gitmoji (principios 7-10).
- [ ] En `main`, con autoría humana (principios 11-12).
- [ ] Ningún secreto versionado ni filtrado a logs o JSON (principio 13).
- [ ] Ninguna escritura real sin OK; rutas always-human revisadas por una persona; API verificada
      contra la doc oficial (principios 14-16).
- [ ] Confirmación previa y errores visibles en la UI tocada (principio 17).
- [ ] Decisiones significativas registradas (principio 18).

## Registro de enmiendas (solo se añade)

| Fecha | Versión | Cambio | Por qué |
|-------|---------|--------|---------|
| 2026-11-29 | draft | Borrador generado por `rsc onboard`. | El suelo SDD necesita una constitución; ratificarla es de la fase `constitution`. |
| 2026-11-29 | v1.0.0 | Ratificada la constitución inicial (18 principios) y `REVIEW.md`. | Arranque del proyecto; ratificada por Manel. |
| 2026-12-12 | v1.1.0 | Principios 7 y 8: capas hexagonales con puertos y adaptadores, prueba de capas sin excepciones, registro de conexiones y controladores por pantalla. | La revisión de arquitectura del 2026-12-12 (spec `arquitectura-puertos-y-adaptadores`): añadir una tienda o un conector no debe obligar a tocar el dominio ni las pantallas. Pendiente de ratificar por Manel al fusionar. |
