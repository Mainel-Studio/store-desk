---
type: plan
title: Plan — Ingresos de AdMob, ciclo 2 (interfaz, enlace y credencial)
slug: admob-ciclo2
status: approved-autopilot
timestamp: 2026-12-10T09:30:00Z
---

# Plan — admob-ciclo2

> Spec: [admob-ciclo2](../specs/admob-ciclo2.md) · Aprobado en autopiloto.

## Arquitectura

- `packages/store_desk_core/lib/src/data/google/admob_oauth.dart` — flujo de enlace OAuth de escritorio
  (loopback 127.0.0.1, PKCE S256, alcance `admob.readonly`). Seams inyectados: cliente HTTP, abrir
  navegador, reloj, y el servidor de retorno. Devuelve `AdMobCredentials` con el id de editor de la API de cuentas.
- Lista blanca del llavero nativo: `admob.credentials` en `macos/Runner/MainFlutterWindow.swift` e
  `ios/Runner/AppDelegate.swift`, y en `CredentialWriter.accounts`.
- `lib/src/features/accounts/admob_card.dart` — tarjeta de Ajustes → Cuentas (C) y lista de asociación.
- `lib/src/features/overview/` — tres tarjetas de anuncios (A) y banner de sin asignar (B).
- Estado en `lib/src/providers.dart`: proveedor de cifras de anuncios (solo lectura de lo guardado) y acciones
  de enlazar, actualizar, desenlazar y asociar.
- Textos: `lib/l10n/app_es.arb` y `app_en.arb`, `flutter gen-l10n`.

## Tareas

| # | Tarea | Criterio | Riesgo | Hecho cuando | Depende |
|---|---|---|---|---|---|
| T1 | `AdMobOAuth`: URL de consentimiento, PKCE, retorno, cambio de código, id de editor | CA9, CA10, CA13 | 2 | `test/data/admob_oauth_test.dart` verde | — |
| T2 | Lista blanca del llavero (macOS, iOS, `CredentialWriter`) | CA9, CA12 | 2 | `test/data/credential_writer_test.dart` verde | — |
| T3 | Acciones y estado (enlazar, actualizar, desenlazar, asociar) en providers | CA6, CA9, CA11 | 1 | tests de providers verdes | T1, T2 |
| T4 | Tarjeta AdMob en Ajustes (C) y lista de asociación | CA5, CA9, CA11 | 1 | widget tests verdes | T3 |
| T5 | Tres tarjetas de anuncios en el overview de app (A) | CA2, CA7 | 1 | widget test verde | T3 |
| T6 | Banner de sin asignar en el portafolio (B) | CA5 | 1 | widget test verde | T3, T4 |

## Riesgos
- Credenciales: T1, T2 son tier 2 (always-human). No se fusionan sin aprobación humana.
- La importación en iOS reutiliza el mecanismo existente; si no encaja, queda como pregunta para el siguiente ciclo.
