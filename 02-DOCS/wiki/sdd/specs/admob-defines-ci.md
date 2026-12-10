---
type: spec
title: Spec — Cliente OAuth de AdMob en las compilaciones de CI
description: QUÉ y POR QUÉ de que las compilaciones de Xcode Cloud y GitHub Actions lleven el cliente OAuth de AdMob sin versionarlo.
tags: [sdd, spec, admob, ci]
timestamp: 2026-12-10T18:00:00Z
topic: sdd
slug: admob-defines-ci
branch: ci/admob-defines
status: approved (pedido por Manel el 2026-12-10: «prepara las modificaciones de los scripts, para macos, ios, y la build de windows»)
---

# Cliente OAuth de AdMob en las compilaciones de CI

## Problem & why
La app solo puede enlazar AdMob si se compila con `ADMOB_OAUTH_CLIENT_ID` y `ADMOB_OAUTH_CLIENT_SECRET` (spec `admob-ciclo2`, D1). Las compilaciones de Xcode Cloud (macOS, iOS) y de GitHub Actions (Windows) no los pasan, así que las versiones publicadas muestran «falta el cliente» al pulsar Enlazar.

## Cost of not building it
Las versiones publicadas en macOS y Windows no pueden enlazar AdMob. Solo funciona compilando a mano en local.

## The cheapest alternative
Compilar y publicar a mano con `--dart-define-from-file=.env.admob`. Funciona, pero saca la publicación de la CI y depende de un fichero local.

## Goals
- Las compilaciones de macOS y Windows llevan el cliente OAuth y fallan pronto, con mensaje claro, si falta.
- iOS lo lleva si se define; si no, compila igual.

## Non-goals / out of scope
- Crear el cliente en Google Cloud o los secretos en Xcode Cloud y GitHub (lo hace Manel).
- Cambiar el código de la app o el flujo OAuth.
- Firmar, notarizar o publicar.

## Users & context
Manel, que publica Store Desk con Xcode Cloud (macOS, iOS) y con el workflow manual `windows-release.yml` (Windows).

## What the user can do
Definir dos secretos en Xcode Cloud y en GitHub, lanzar la compilación y obtener una app que enlaza AdMob.

## What result they get
- macOS: sin las dos variables, el script se detiene con «Set ADMOB_OAUTH_CLIENT_ID in the Xcode Cloud workflow» (o la del secreto). Con ellas, `DART_DEFINES` las contiene.
- iOS: sin ninguna, compila igual; con una sola, falla; con las dos, las incluye.
- Windows: sin los secretos, el paso lanza «Missing secrets …»; con ellos, la compilación y el MSIX las llevan.
Referencia escrita por el agente (salidas esperadas de arriba): review-after.

## What it must respect
- D1 de `admob-ciclo2`: el cliente no se versiona; solo entra al compilar.
- Ningún valor secreto en registros. Los secretos de Windows solo en el paso de compilación; el workflow sigue siendo solo manual.
- La revisión de Flutter fijada en los scripts no cambia.

## How it proves it
- `flutter build macos --release --config-only` con las dos `--dart-define`: decodificar `DART_DEFINES` de `macos/Flutter/ephemeral/Flutter-Generated.xcconfig` y ver las dos claves exactas.
- Ejecutar las guardas bajo `set -e`: sin variables, con una, con una vacía → salida 1.
- `bash -n` de los scripts y carga del YAML del workflow.
- Pendiente: una compilación real en Xcode Cloud y en el runner de Windows.

## Behaviour
Los scripts leen las variables de entorno de la CI y las pasan a `flutter build` como `--dart-define`. No las imprimen.

## Acceptance criteria
- CA1: Dado macOS sin alguna variable, cuando corre `ci_post_clone.sh`, entonces sale con código distinto de 0 antes de `flutter build`.
- CA2: Dado macOS con las dos, cuando corre, entonces `DART_DEFINES` contiene las dos claves con sus valores.
- CA3: Dado iOS sin ninguna, compila; con una sola, falla; con las dos, las incluye.
- CA4: Dado Windows sin secretos, el paso falla con «Missing secrets»; con ellos, `flutter build windows` recibe las dos `--dart-define`.

## Points to clarify
- **suposición tomada** — en iOS las variables son opcionales. *Base:* iOS importa la credencial del Mac (`admob-ciclo2`). *Riesgo:* si un día iOS enlaza solo, pasan a obligatorias.
- **decisión diferida** — compilación real en Xcode Cloud y en Windows: la hace Manel tras crear los secretos.
