---
type: spec
title: Totales y periodos en el Overview de todas las apps
timestamp: 2026-12-07T11:36:00Z
branch: feature/ios-target
slug: portfolio-overview
status: approved
---
# Totales y periodos en el Overview de todas las apps

## Problem & why
Las tarjetas obligan a sumar manualmente cifras que pueden corresponder a fechas distintas.

## What the user can do
Elegir 7 días, 30 días (por defecto), 90 días, 1 año o Todo en el Overview de todas las apps.

## What result they get
El resumen de descargas e instalaciones e ingresos brutos estimados de tiendas y las cifras por app usan la misma ventana. Ejemplo: dos apps con 3 y 7 descargas en el rango visible dan 10. Si una fuente falta, la contribución disponible se marca parcial; no se presenta ausencia como cero. Los ingresos se expresan en USD estimados y las monedas que no puedan convertirse se mantienen aparte. Todo significa el historial disponible, no desde lanzamiento garantizado.

## What it must respect
Sin cambios en valoración, reseñas, Overview individual, precios, cuentas ni escrituras en tiendas. No se incluyen anuncios. Manel confirmó alcance y continuidad en feature/ios-target en el mensaje Sentinel_fe2925a1893881918346a652f2e8bba6 el 7 de diciembre.

## How it proves it
Pruebas sin credenciales reales: fechas inclusivas, cambio de rango, no duplicación, totales parciales, monedas separadas y fuentes ausentes. Verificar interfaz compacta y amplia.

## Acceptance criteria
- Una ventana para resumen y cifras de cada app; cambiar rango no presenta las cifras de otro.
- Cifras disponibles sobreviven a la falta de otra fuente, con aviso de cobertura.
- Valoraciones y reseñas quedan fuera del cálculo.

## Out of scope
AdMob, reseñas, histórico de valoraciones, cambios de Firebase, publicación y merge.

## Cost of not building it
Seguir sumando cifras a mano y comparar por error periodos distintos en cada tienda.

## The cheapest alternative
Sumar las cifras ya visibles. Se descarta porque una tienda puede tener una fecha de cierre diferente.

## Goals
- Comparar descargas e instalaciones e ingresos brutos estimados sin salir de la pantalla.
- Mostrar el mismo rango exacto en el total y en todas las apps.

## Users & context
Desarrollador que abre Overview sin seleccionar una app, en macOS, Windows o iOS.

## Behaviour
- El selector empieza en 30 días; todos los indicadores de descargas e ingresos de la página cambian juntos. Valoraciones y reseñas quedan fuera.
- Si no hay datos del periodo, se muestra un guion. Si hay datos parciales se identifican.
- Las cifras de ingresos no incluyen AdMob, ajustes contables ni monedas no convertibles.
- Cambiar filtro durante una consulta no mezcla datos de rangos distintos.

## Points to clarify
Sin decisión de producto pendiente. La cobertura de fuentes y la validación con datos reales quedan como comprobaciones de entrega.


## Revisión aprobada: fechas comunes
El filtro global está encima de los totales. Para 7/30/90 días, el rango
visible comienza hoy menos la cantidad elegida y termina hoy, según el
calendario local. Para 1 año, comienza en la fecha equivalente del año anterior
(el último día del mes si no existe esa fecha). Ambos extremos se consultan.
La falta de informes recientes no desplaza esa ventana ni se suma como cero.
Todo muestra el mayor intervalo respaldado por informes legibles, sin una
fecha de inicio ficticia visible. Los huecos conservan el aviso de datos parciales.
Aprobado por Manel en Sentinel_38e344193aa88191b8f9827a247bb484.

## Corrección aprobada: paridad de informes por fecha
Con los mismos días y datos, la lectura del resumen no descarta instalaciones
válidas por no disponer del CSV general o del desglose por país, ni cobros
cuya fecha válida difiere del mes del ZIP. Se usa un solo informe de
instalaciones por paquete/mes y un cobro identificable repetido en distintos
ZIP no se suma dos veces. La ventana común, el selector y Todo se mantienen.
Apple comparte peticiones simultáneas idénticas dentro del mismo cliente y
deja de abrir nuevos lotes ante límites agotados o falta de permisos.
