---
author: Manel Fernandez
branch: claude/project-thread-g24nwq
status: in-progress
---
# Modo demo con datos en toda la interfaz

## Intent
Poder sacar capturas de toda la UI desde el modo demo (pedido por Manel el 2026-12-15 para el
proceso de generación de capturas). Antes Versiones salía vacía («cuenta no conectada»), Capturas
daba error, Cuentas era un aviso vacío y no había AdMob, borradores ni iconos.

## Scope
- Dentro: 4 apps (dos en las dos tiendas, una solo App Store, una solo Google Play) con icono pintado;
  fichas en 6 idiomas (en-US, es-ES, de-DE, fr-FR, nl-NL, pt-BR); versiones de App Store (en
  preparación, publicándose en 7 días, macOS), pistas de Google Play y builds; capturas de ejemplo
  pintadas en Dart en una carpeta temporal propia; borradores de textos, versión y capturas;
  histórico de AdMob con una app sin asociar; Cuentas visibles y conectadas con aviso; historial de
  todos los tipos; más productos y mercados en Precios.
- La demo sigue sin red ni llavero: los clientes de tienda siguen siendo null, lo que escribiría en
  una tienda lanza `UnsupportedError`, y «Aplicar» está desactivado en Capturas y Versiones (como ya
  lo estaba en Textos y Precios).
- Fuera: descuentos de ejemplo, tablas PPA propias, widgets (siguen sin tocar la demo).

## Checklist
- [x] Datos en `lib/src/features/demo/` (`demo_data.dart`, `demo_catalog.dart`, `demo_images.dart`).
- [x] Miniaturas de la tienda con URL `file:` (solo las usa la demo).
- [x] Versiones no dice «cuenta no conectada» en la demo.
- [x] Fila de plataforma de Textos en `Wrap`: en un iPhone de 320 px desbordaba con iOS + macOS.
- [x] Test nuevo `demo_screens_test.dart`; tres tests de la demo ajustados a que ahora hay borradores.
- [ ] Manel lo recorre en su Mac y saca capturas.

## Evidence
- `flutter test --exclude-tags golden`: todo pasa (los 3 tests que fallaban se ajustaron y pasan); `flutter analyze`: sin problemas.
- Controles por tarea (verify, 2026-12-15, sobre 0248fe8 + cambios sin commit): tests PASS
  (1.974, corrida completa tras el último cambio de código); build/analyze PASS; `dart format` sin
  cambios; seguridad: sin dependencias nuevas, sin red ni llavero en la demo (clientes null,
  escrituras con `UnsupportedError`, `demo_screens_test` lo comprueba); trazabilidad: este documento.
- No ejecutado: goldens de macOS (HERRAMIENTA-AUSENTE en Linux; ningún golden usa la demo).
- Recorrido de 15 pantallas renderizado en Linux con fuentes reales para revisarlas.

## Next
Prueba de Manel en el Mac; si alguna pantalla necesita otro estado para las capturas, se añade aquí.
