---
author: Manel Fernandez
branch: claude/project-thread-739vhm
status: review
---
# Modo consulta

## Intención
Que Manel pueda usar las mismas claves en todos sus dispositivos y, en los que solo mira descargas e
ingresos, no pueda cambiar nada por error. La edición se activa cuando hace falta y se vuelve a quitar.

## Alcance
- Ajuste «Modo consulta» en Ajustes › General, por dispositivo, en todas las plataformas. Viene desactivado.
- Con él activado, cada sección de una app (menos Resumen) muestra una barra con «Activar edición».
- Se oculta la edición de precios, descuentos, textos, capturas, versiones, envíos de Microsoft y juegos.
- Los clientes de App Store Connect, Google Play y Microsoft Store rechazan cualquier escritura, venga de donde venga.
- Los borradores se conservan. Lo que solo cambia datos locales (apps, cuentas, tablas PPP) sigue permitido.

Fuera: permisos distintos por clave, bloquear con contraseña, y la CLI y el MCP, que no leen este ajuste.

## Checklist
- [x] Ajuste guardado en los datos locales; se deshace si no se puede guardar.
- [x] Guarda en los tres clientes, con las lecturas funcionando (también las de Google que abren una edición y la descartan).
- [x] Interruptor, barra y controles ocultos, en escritorio y móvil.
- [x] Textos en español e inglés, y ayuda en los dos idiomas.
- [ ] Goldens de macOS revisados: Ajustes › General tiene una fila más.
- [ ] Probado por Manel con cuentas reales.

## Evidencia (2026-12-24)
- `test/data/view_only_test.dart`: ninguna escritura llega a la red en las tres tiendas y los clientes siguen el ajuste sin crearse de nuevo.
- `test/features/view_only_test.dart`: escritorio, iPhone y panel de preparar versión.
- Suite sin goldens: 2205 en verde. `store_desk_tools`: 50 en verde. `flutter analyze`: sin avisos.

## Siguiente
Revisión y prueba de Manel. Para volver atrás basta con revertir el commit: el campo nuevo se ignora al leer.
