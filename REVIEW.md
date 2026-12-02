# REVIEW.md — lo que el revisor lee primero

Ratificado con la constitución (`02-DOCS/wiki/sdd/constitution.md`). Cita principios como
"constitución vX.Y.Z, principio N".

## El resumen empieza con un recuento

"3 hallazgos: 1 bloqueante, 2 nits", antes de nada más.

## Cómo es un fallo aquí

- **Precio mal calculado**: factor de poder adquisitivo fuera de mínimo/máximo, EE. UU. distinto de 1,
  punto de Apple que no es el más cercano en escala logarítmica, terminación de Google errónea,
  mínimo oficial de la moneda o tope de Corea ignorados.
- **Escritura que toca más de lo seleccionado**: el calendario de precios de Apple sustituye todos los
  territorios; un territorio no seleccionado que no conserva su precio actual es un bloqueante.
  Google solo puede cambiar regiones ya configuradas en el producto.
- **Dinero mal convertido**: unidades/nanos de Google con monedas de 0, 2 o 3 decimales (JOD).
- **Lectura incompleta**: paginación de `pricePoints` o de listados cortada en silencio.
- **Error tragado**: un fallo de API que no llega a `ApiException` ni a la pantalla.
- **Secreto filtrado**: clave `.p8`, JSON de cuenta de servicio o token en logs, historial,
  `store_desk.json` o en el repo.
- **Simular ≠ Aplicar**: el modo Simular construye peticiones distintas de las que se envían.
- **Capa cruzada**: `data/` que importa `features/` o `domain/`, o lógica de precios dentro de
  `AscClient`/`PlayClient`.

## Rutas que se saltan

`build/`, `.dart_tool/`, `macos/` generado (salvo los `.entitlements`), `pubspec.lock`,
`.rsc/`, `.claude/`, `test/fixtures/` (datos, no código).

## Tope de nits

Máximo 3 nits por revisión; el resto se descarta.

## Rutas always-human

Nunca se integran sin revisión de una persona. Se imponen como tier 2 en `.rsc/sello-config.json`
(`risk.raise`), que lee `rsc risk`:

- `lib/src/data/apple/` — cliente de App Store Connect (JWT y escrituras de precios).
- `lib/src/data/google/` — cliente de Google Play (cuenta de servicio y PATCH de productos).
- `lib/src/domain/pricing_service.dart` — `applyChanges`, lo que se envía a las tiendas.
- `lib/src/domain/listing_service.dart` — `planListingChanges` y `applyListingChanges`, los textos de ficha y las versiones que se envían a App Store y Google Play.
- `lib/src/core/keychain.dart` — credenciales.
- `macos/Runner/*.entitlements` — sandbox y acceso a red.
