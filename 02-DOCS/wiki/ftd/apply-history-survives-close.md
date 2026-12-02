---
author: Manel Fernandez
branch: main
status: done
---

# El historial de Aplicar no se pierde si se cierra Precios

Intent: si la página de Precios se cierra mientras se aplican cambios, la entrada del Historial se perdía aunque las tiendas sí cambiaron. Cierra Q8 de `sdd/progress/tablas-ppa-fx.md` (hallazgo L17).

Scope: `_apply` en `lib/src/features/pricing/pricing_page.dart`. Lo que el historial necesita (el guardado local, la app, el producto, la PPP usada y los clientes de las tiendas) se toma antes de escribir en las tiendas. Las peticiones a las tiendas no cambian.

## Checklist

- [x] Arreglo: nada después de la escritura usa `ref` ni `widget` sin comprobar `mounted`.
- [x] Test `test/features/apply_history_test.dart`: la tienda falsa retiene el PATCH, se cierra toda la interfaz, la tienda responde y la entrada del historial está guardada. Falla con el código anterior (historial vacío), comprobado. `FakeStore` gana `Route.hold` para retener una respuesta.
- [x] `rsc risk` → tier 1; un revisor (corrección): sin bloqueos. Detalle: tras cerrar toda la ventana, `log.dispose()` podría no ejecutarse (una fuga mínima, sin pérdida de datos), anotado como irrelevante.
- [x] Gate verde (565 tests).

Next: ninguno.
