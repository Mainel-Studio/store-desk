# Revisión final de descuentos temporales en IAP

0 hallazgos abiertos. Veredicto final: **APPROVE**.

T013 · 2026-11-30 · `feat/descuentos` · base inicial `92a7023` · tier 2.
Panel independiente de corrección, seguridad y tests. Alcance: la rama y los
contratos T005, T007 y T008.

## Primera ronda

Veredicto inicial: **CHANGES REQUESTED**. Se detectaron un bloqueante y cuatro correcciones requeridas.

### Verificación local

- Formato correcto en 56 archivos y análisis sin avisos.
- 421 tests con cobertura en verde. El script de verificación terminó con código 0.
- La verificación y la revisión se hicieron en local. No se escribieron cambios
  en App Store Connect ni en Google Play.

### Hallazgos de la primera ronda

1. **Bloqueante · Apple puede sobrescribir cambios posteriores a la carga.**
   La ficha reutiliza el calendario cargado en Aplicar precios normales,
   Nuevo descuento y Retirar. Las validaciones comprueban esa copia. Tras
   confirmar se envía un POST de reemplazo completo sin volver a comprobar
   el calendario. Un precio con fecha añadido desde la consola mientras la
   ficha está abierta puede desaparecer. Releer el calendario, comparar el
   resultado con el plan confirmado y cancelar el envío si cambió.
   [Precios normales](../../../../lib/src/features/pricing/pricing_page.dart#L702)
   · [Crear](../../../../lib/src/features/pricing/discount_dialog.dart#L598)
   · [Retirar](../../../../lib/src/features/pricing/discount_panel.dart#L91)
   · CA-2b, CA-6 y CA-7.
2. **Corrección requerida · Google ignora IDs ya usados por otros tipos de oferta.**
   `listOffers` descarta las ofertas sin `discountedOffer` antes de
   construir la lista de IDs reservados. El plan puede dirigir el
   `batchUpdate` a una oferta existente de otro tipo. Reservar los IDs de
   todas las ofertas de la opción de compra y volver a comprobar la
   disponibilidad al enviar. [Cliente](../../../../lib/src/data/google/play_client.dart#L443)
   · [Plan](../../../../lib/src/domain/discount_service.dart#L388)
   · CA-4.
3. **Corrección requerida · Aplicar puede reutilizar el plan de Google tras un
   envío parcial.** Si la creación funciona y la activación falla en la
   única tienda elegida, el diálogo vuelve a habilitar Aplicar con el mismo
   plan. El panel tampoco se recarga para mostrar el borrador. Invalidar el
   plan y refrescar el estado de la tienda antes de permitir otro intento.
   [Resultado de Aplicar](../../../../lib/src/features/pricing/discount_dialog.dart#L633)
   · CA-4 y CA-9.
4. **Corrección requerida · La suite no ejecuta el contrato de los fixtures
   aprobados de T011.** Los tests actuales comprueban cuerpos sintéticos y
   campos individuales. Ningún test referencia los tres fixtures de
   Founder’s Edition. Comparar las peticiones generadas con los fixtures
   aprobados usando entradas de prueba independientes.
   [Estrategia de tests](../plans/descuentos-temporales.md#5-testing-strategy)
   · CA-3 y CA-4.

5. **Corrección requerida · El panel omite los temporales terminados de Apple
   procedentes de la consola.** El cliente descarta las entradas vencidas
   antes de construir el calendario que recibe el panel. El estado Terminado
   solo se puede mostrar desde los registros locales. Conservar los datos
   vencidos para la vista y mantenerlos fuera del plan de escritura.
   [Lectura del calendario](../../../../lib/src/data/apple/asc_client.dart#L281)
   · CA-5.

## Correcciones y revisión final

| Hallazgo | Resolución verificada |
| --- | --- |
| Reemplazo con datos obsoletos en Apple | Los tres recorridos releen el calendario y el territorio base antes de cada intento de escritura. Cualquier diferencia o error impide el envío. |
| IDs ocupados en Google Play | Se reservan los IDs de todos los tipos de oferta y se comprueba la disponibilidad antes de cada intento de creación. |
| Envío parcial en Google Play | Al mostrar el resultado se descarta el plan del diálogo y se recarga la ficha. Un intento posterior usa las ofertas actualizadas. |
| Contrato T011 | Los tests reconstruyen las peticiones con precios consultados por separado y comparan método, URL y cuerpo completos contra los tres fixtures aprobados. |
| Historial de Apple | Las entradas vencidas quedan fuera del calendario de escritura. La tercera ronda comprobó que una bajada con restauración se distingue de un periodo de precio cuyo propósito no se puede determinar. |

Corrección, seguridad y tests aprobaron la revisión final. El script de
Flutter terminó con código 0, 57 archivos con formato correcto, análisis
sin avisos y 430 tests con cobertura en verde. `flutter analyze --no-pub`
también pasó. Los tests de regresión confirman que, frente a un
calendario modificado o un ID ocupado, no se envía la petición.

La comprobación detecta cambios observables antes del envío. Las operaciones
documentadas no ofrecen una precondición atómica que cubra el intervalo
entre esa lectura y la escritura.
[Calendarios de Apple](https://developer.apple.com/documentation/appstoreconnectapi/in-app-purchase-price-schedules)
· [Actualización de ofertas de Google](https://developers.google.com/android-publisher/api-ref/rest/v3/monetization.onetimeproducts.purchaseOptions.offers/batchUpdate)

La evidencia de T012 registra Enter, Escape y la confirmación manual de
Retirar. La confirmación de Aplicar se verificó con clientes simulados y
el avance de foco con Tab no quedó confirmado en la revisión manual.
