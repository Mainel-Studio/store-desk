---
type: spec
title: Spec — Error del Llavero traducido y tests más fuertes
description: WHAT y WHY de traducir el fallo al guardar credenciales, testear el guardado nativo y ampliar el contrato de descuentos.
tags: [sdd, spec, keychain, tests, i18n]
timestamp: 2026-12-01T20:00:00Z
topic: sdd
slug: llavero-y-contrato
branch: fix/arreglos-pendientes
status: approved
---

# Spec — Error del Llavero traducido y tests más fuertes

> Slug: `llavero-y-contrato` · Status: aprobada por Manel (2026-12-01: «Sí, arréglalos»).
> Origen: hallazgos no bloqueantes del panel de [unificar-mainel](unificar-mainel.md).
> Created: 2026-12-01 · Inherits: [constitution](../constitution.md)

## Problem & why

Tras la unificación, las credenciales se guardan por un canal nativo. Tres huecos quedaron:
si el guardado falla, la persona ve un `PlatformException(...)` en crudo y en español aunque use la
app en inglés; ningún test cubre ese guardado (renombrar una cuenta no rompía nada); y el contrato
de descuentos solo probaba dos regiones en USD y CAD.

## Cost of not building it

Un fallo del Llavero se muestra ilegible, y un cambio de nombre de cuenta rompería el guardado de
la clave de Apple sin que ningún test lo avise. Regresiones en territorios manuales no base o en
monedas sin decimales pasarían el contrato.

## The cheapest alternative

Traducir el mensaje en Swift. No basta: el idioma lo decide la app, no macOS, y el test seguiría
sin existir.

## Goals

- El fallo del Llavero se muestra con el mensaje traducido del núcleo (`keychainSaveFailed`).
- Un test fija las cuatro cuentas y las une a la lista que acepta Swift.
- El contrato de descuentos cubre un precio manual fuera del territorio base, JPY y KWD.

## Non-goals / out of scope

- Cambiar el ACL del Llavero o la lectura por `/usr/bin/security`.
- Guardado atómico de las tres credenciales de Apple (comportamiento previo, sin regresión).
- Tests nativos en Swift.

## Users & context

Manel, en macOS, guardando credenciales en Cuentas; y quien cambie el código del Llavero o de
descuentos.

## What the user can do

Guardar las credenciales de Apple o Google en Cuentas, en español o en inglés.

## What result they get

Si macOS rechaza el guardado, Cuentas muestra «Could not save to the keychain: <código> <estado>»
en inglés o «No se pudo guardar en el llavero: …» en español, nunca `PlatformException(...)`.

## What it must respect

- La lectura y el borrado siguen en `Keychain` (CLI y MCP los comparten).
- Codificación y nombres de cuenta idénticos a los que lee la CLI.
- Las expectativas del contrato son datos independientes, comprobados a mano, no copiados a ciegas.

## How it proves it

`test/data/credential_writer_test.dart` (cuentas = lista de Swift; escritura por el canal; error
traducido en en/es) y `test/domain/demo_discount_contract_test.dart` ampliado. Mutante
`apple.p8 → apple.p9` detectado. `flutter analyze`, `flutter test` (514), tests de herramientas (11)
y `flutter build macos --debug` en verde.

## Behaviour

`CredentialWriter.write` llama al canal `store_desk/keychain`; un `PlatformException` se convierte en
`KeychainException` con `CoreCode.keychainSaveFailed` y el detalle `<código> <estado>`.

## Acceptance criteria

```text
Given el canal nativo falla con keychain_write_failed y estado -25293
When se guarda una credencial con la app en inglés
Then el texto es "Could not save to the keychain: keychain_write_failed -25293"
```

```text
Given la lista credentialAccounts de MainFlutterWindow.swift
When se compara con CredentialWriter.accounts
Then son el mismo conjunto
```

## Points to clarify

- **decisión diferida** — guardado atómico de las tres credenciales de Apple.

## Revisions

- 2026-12-01 — creada.
