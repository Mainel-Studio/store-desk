---
type: plan
title: Plan — Ingresos de AdMob por app y día (ciclo 1: núcleo, CLI y MCP)
slug: ingresos-admob
status: approved-autopilot
timestamp: 2026-12-09T14:00:00Z
---

# Plan — ingresos-admob (ciclo 1)

> Spec: [ingresos-admob](../specs/ingresos-admob.md) · Aprobado en autopiloto.

## Arquitectura

Sigue el patrón del histórico de tiendas: lógica pura en `core/`, red en `data/`, orquestación en `domain/`.

- `core/ad_history.dart` — `AdHistory`: por app de AdMob, nombre, plataforma, id de tienda y una
  `MetricSeries<Map<String,double>>` de ganancias por moneda (reutiliza `MetricSeries.merge` y
  `filterSeries`). Guarda también las asociaciones manuales (`links`: app de AdMob → app enlazada).
  JSON versionado propio. Días estimados: los `kAdMobEstimatedDays` (3) últimos respecto a `syncedAt`.
- `data/google/admob_client.dart` — `AdMobClient`: credencial de usuario OAuth (client id, secret,
  refresh token, publisher id) → token de acceso; `listApps()` y `networkReport(from, through)` con
  dimensiones DATE+APP y métrica ESTIMATED_EARNINGS (micros → unidades). Errores → `ApiException`;
  `invalid_grant` → código `adMobRelink`.
- `domain/ad_sync.dart` — `syncAds(client, saved, today)`: primera vez, 3 años; después, desde el
  último día guardado menos 3. Con fallo, devuelve lo guardado y el error.
- `domain/ad_revenue.dart` — `adRevenueByApp(history, apps, window)`: asocia por id de tienda
  (Apple ID o paquete) o por `links`; da cifra por app enlazada (`PeriodFigure` + `estimated`) y la
  lista de apps «sin asignar».
- `DeskQueries.adRevenue` + `ads revenue` / `ads link` en la CLI + herramienta MCP `ads_revenue`.
  La lectura es solo de lo guardado (sin red).
- Persistencia: `ReportLibrary.readHistory/writeHistory` con el espacio `admobReportSpace(publisher)`.

## Riesgos
- OAuth de usuario: el refresh token es secreto → Llavero, nunca en ficheros ni en salidas.
- Sin interfaz en este ciclo: el enlace (obtener refresh token) queda parqueado para el ciclo 2.

## Tareas

| # | Tarea | Criterio | Riesgo | Hecho cuando | Depende | ∥ |
|---|---|---|---|---|---|---|
| T1 | `AdHistory` + JSON + merge + estimados | CA3, CA4 | 1 | `flutter test test/core/ad_history_test.dart` verde | — | sí |
| T2 | `AdMobClient` (token, apps, informe) | CA1, CA6 | 2 (credenciales) | `test/data/admob_client_test.dart` verde | — | sí |
| T3 | `syncAds` | CA4, CA6 | 1 | `test/domain/ad_sync_test.dart` verde | T1, T2 | no |
| T4 | `adRevenueByApp` + asociaciones | CA1, CA5 | 1 | `test/domain/ad_revenue_test.dart` verde | T1 | sí |
| T5 | DeskQueries + CLI + MCP | CA8 | 1 | tests de CLI verdes | T4 | no |
