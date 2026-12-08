---
type: plan
title: Plan — Copia local de informes de las tiendas
slug: cache-informes-tiendas
branch: feature/ios-target
status: done
timestamp: 2026-12-08T10:00:00Z
---

# Plan — Copia local de informes de las tiendas

> [Especificación aprobada](../specs/cache-informes-tiendas.md) · Aprobado en autopiloto (Manel, 2026-12-08), para revisar después.

## 0. Fuentes y reglas de vigencia

Consultadas el 2026-12-08:
- **Apple**, [disponibilidad de Sales and Trends](https://developer.apple.com/help/app-store-connect/reference/reporting/sales-and-trends-reports-availability):
  - el informe diario sale «the following day», en general hacia las 8:00 PT;
  - los diarios, semanales y mensuales se guardan un año.
  - No dice si un diario publicado puede cambiar.
- **Google**, [informes mensuales de Play Console](https://support.google.com/googleplay/android-developer/answer/6135870):
  - los datos se publican «within 3 to 7 days» en CSV mensuales;
  - recomienda no depender de una hora concreta.
  - No dice cuándo un mes queda cerrado.

Como las fuentes no dicen cuándo un informe deja de cambiar, uso reglas prudentes:
- **Apple diario:**
  - Con informe, es **provisional** si el día es de los últimos 3 y **definitivo** si es anterior.
  - Un 404 en un día de hace 8 días o más es **definitivo sin ventas**.
  - Un 404 o un 5xx en hoy, ayer o anteayer es **sin publicar**.
  - Cualquier otro fallo es **fallido**.
- **Apple mensual y anual:** con informe es **definitivo**. Un 404 no se guarda y se mantiene la vuelta a los diarios que ya existe.
- **Google, mes M** (instalaciones y ventas): es **definitivo** desde el día 15 del mes siguiente, que deja margen sobre los 3 a 7 días de publicación. Antes es **provisional**.
- **Provisional:** se reutiliza durante 60 minutos, la misma regla de antigüedad que el resumen de cada app.
- **Sin publicar y fallido:** no se guardan en disco. En memoria se recuerdan 2 minutos, para que una misma apertura no repita la petición (CA2). Un reintento explícito ignora ese recuerdo.

## 1. Arquitectura

```text
refreshOverview ─┐                         ┌─► AscClient.portfolioSalesSummary
                 ├─► ReportLibrary (core) ─┤
readPortfolio ───┘   · memoria + una      └─► PlayClient.listReports / downloadReport
                       petición por clave
                     · ReportCacheStore ─► archivos JSON por cuenta (app)
```

- **`ReportLibrary`** (core, Dart puro):
  - `appleRows(asc, vendor, frequency, date, {retry})` → filas, `null` si no hay informe, o lanza `ApiException`.
  - `googleInstalls(play, bucket, pkg, month)` → filas o `null`.
  - `googleSales(play, bucket, month)` → filas agregadas por paquete, día y moneda, o `null`.
  - `clearApple(vendor)`, `clearGoogle(bucket)`.
  - Comparte la petición en curso por clave y aplica las reglas de vigencia.
- **`ReportCacheStore`:** interfaz `read`/`write`/`clear` por espacio de cuenta.
  - `FileReportCacheStore` (core, `dart:io`): un archivo JSON por entrada, escrito en un temporal y renombrado. Un archivo ilegible cuenta como ausente.
  - `MemoryReportCacheStore` para las pruebas.
  - Sin almacén, la biblioteca no persiste nada (modo demo).
- **Espacio de cuenta:** `apple-<h>` y `google-<h>`, donde `<h>` es el hash FNV-1a de 64 bits del vendedor o del bucket. El valor no aparece en ninguna ruta.
- **Contenido:** solo filas interpretadas.
  - Apple: id, padre, tipo, unidades, precio, moneda y fecha.
  - Google instalaciones: fecha, paquete, país e instalaciones.
  - Google ventas: paquete, día, moneda e importe sumado.
- **App:**
  - `reportLibraryProvider` crea una sola biblioteca con `FileReportCacheStore` en `Application Support/report_cache`.
  - En iOS marca la carpeta fuera de la copia de iCloud con el canal `store_desk/backup` del `AppDelegate` (`isExcludedFromBackup`).
  - El modo demo la sustituye por una biblioteca sin almacén.

## 2. Contratos

- **`refreshOverview` y `readPortfolioOverview`** reciben `reports` (opcional; por defecto, una biblioteca sin almacén) y piden todos los informes a través de ella.
- **Resumen de cada app:** conserva su comportamiento (último informe, ventana de 30 días hasta ese día, 5xx = aún no publicado al buscar). La elección del archivo de instalaciones de Google pasa a la del filtro: `_overview`, si no `_country`.
- **Filtro:**
  - Un día definitivo sin ventas cuenta como cubierto.
  - Los días sin publicar al final de la ventana dan `downloadsThrough`/`revenueThrough` (último día con datos) en lugar de «parcial».
  - Un día fallido se reintenta una vez en la misma lectura; si sigue fallando, «parcial».
- **`PortfolioMetrics`:** añade `downloadsThrough` y `revenueThrough`. `combine` toma el más antiguo.
- **UI:** la tarjeta y los totales muestran «Datos hasta {fecha}» con la cadena existente `overviewDataUntil`.
- **Ajustes:** en la fila de acceso a informes de cada tienda hay un botón «Borrar copia local de informes». Llama a `clear*` e invalida el filtro.

## 3. Pruebas

Sin red, con `MockClient` contando peticiones:
- **CA1, CA2:** segunda lectura y varias apps.
- **CA3, CA5:** fallos y reintento.
- **CA4:** días sin publicar.
- **CA6:** resumen frente a filtro.
- **CA7:** vigencia de Google.
- **CA8:** separación de cuentas.
- **CA9, CA10:** borrar y credenciales.
- **CA11:** archivo dañado.
- **CA12:** modo demo.
- **CA13:** prueba Dart del canal y prueba nativa en el simulador existente.
- **CA14:** contenido sin secretos.

## 4. Riesgos

- **Que Apple o Google rehagan informes más tarde de lo supuesto.** Se mitiga con las ventanas provisionales y el botón de borrar.
- **Muchos archivos pequeños.** Son unos 365 por cuenta y año; aceptable.
- **Concurrencia de escritura.** Se mitiga con una petición en curso por clave y el renombrado atómico.

## 5. Tareas

| ID | Tarea | CA | Riesgo | Comprobación |
|---|---|---|---|---|
| T1 ✅ | `ReportLibrary`, almacenes y reglas de vigencia | CA1, CA3, CA7, CA8, CA11, CA14 | 2 | pruebas de la biblioteca |
| T2 ✅ | Filtro y resumen sobre la biblioteca; `*Through` | CA2, CA4, CA5, CA6 | 2 | pruebas de dominio |
| T3 ✅ | Proveedor, demo, Ajustes, «Datos hasta» e iCloud | CA9, CA10, CA12, CA13 | 2 | pruebas de widgets y nativa |
| T4 ✅ | Política de privacidad y verificación final | todas | 1 | verify.sh, compilación iOS, registro |

Rollback: revertir los commits de este slug. La copia es una carpeta aparte; borrarla no afecta a `store_desk.json`.

## Rediseño tras la revisión (2026-12-08)

Tres rondas de revisión encontraron carreras sucesivas entre leer, escribir y borrar. Manel aprobó cambiar el diseño en lugar de seguir parcheando:

- **Una cola por cuenta:** las lecturas, escrituras y borrados en disco de una cuenta se ejecutan de uno en uno, en orden. Un borrado espera a lo pedido antes y lo borra; lo pedido después va detrás. Sustituye la coordinación de escrituras y borrados en curso.
- **Solo la cuenta actual:** `ReportLibrary(keeps:)` decide qué cuentas se guardan. La app guarda solo el vendedor y el bucket de Ajustes, así que una petición tardía de una cuenta sustituida no deja nada (CA15).
- Se mantiene el contador de generación: una petición que empezó antes de un borrado no guarda nada.

