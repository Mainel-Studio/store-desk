---
title: Interfaz móvil de Store Desk
status: approved
date: 2026-12-06
branch: feature/ios-target
---
# Interfaz móvil de Store Desk

## Problema y objetivo
Store Desk dispone de una compilación para iOS, pero su interfaz está diseñada para ventanas de escritorio. En un teléfono, las barras laterales ocupan gran parte del ancho y algunos formularios y diálogos son demasiado anchos. La persona necesita consultar sus apps y completar sus tareas sin perder el contexto ni ver controles recortados.

## Qué puede hacer la persona
- Navegar entre las apps, el resumen, precios, textos, historial y ajustes en iPhone y iPad.
- Ver qué app y sección están abiertas, cambiar de app y volver a la lista sin perder el contexto del trabajo.
- Elegir un producto, revisar precios y descuentos, editar textos y consultar el historial con controles utilizables al tacto.
- Configurar las cuentas y los ajustes, incluidos estados de carga, ausencia de datos y errores.
- Simular y revisar cambios antes de confirmar una operación real; distinguir las modificaciones locales, las simulaciones, la demo y las escrituras confirmadas.

## Resultado esperado
- En iPhone la navegación ocupa el espacio necesario solo cuando se abre; el contenido es la prioridad. Los paneles que hoy aparecen uno junto a otro se presentan como pasos o secciones navegables, conservando selección y borradores.
- En iPad la disposición aprovecha el ancho disponible y se adapta al cambiar tamaño u orientación. En escritorio se conserva el comportamiento existente.
- Formularios, tablas y diálogos se ajustan al espacio, permiten desplazarse cuando sea necesario y mantienen visibles las acciones principales. El teclado no tapa el campo o la acción activa.
- El diseño respeta áreas seguras, ambos temas, español e inglés, textos ampliados y controles accesibles al tacto. No hay contenido recortado ni errores de disposición durante los flujos comprobados.

## Restricciones
Reutilizar el sistema visual, los colores semánticos y las traducciones del proyecto. No cambiar el cálculo de precios, la semántica de las tiendas ni el requisito de confirmación de escrituras reales. No exponer secretos ni mezclar el modo demo con datos reales. Mantener la app seleccionada y diferenciar borrador local, simulación y operación confirmada. No crear simuladores: usar los existentes.

## Cómo se comprueba
Recorrer en un simulador existente: inicio sin apps y modo demo; selección de app y producto; simulación; edición de textos; historial; ajustes y cuentas. Verificar carga, vacío y fallo, navegación de vuelta y conservación de borradores. Comprobar tamaños de teléfono e iPad disponibles, ambas orientaciones cuando sea posible, temas claro y oscuro, español e inglés y texto ampliado. Añadir pruebas de widgets para navegación y estados adaptativos y ejecutar análisis y pruebas relevantes. Registrar por separado los tamaños o dispositivos que no puedan comprobarse.

## Fuera de alcance
Publicar en App Store, rediseñar la marca, modificar las reglas comerciales o enviar cambios reales a las tiendas. La revisión y la prueba integrada pendientes de las credenciales iOS siguen su propio plan.

## Decisiones para la revisión
Se propone conservar toda la funcionalidad existente en móvil, adaptando primero navegación y flujos principales. Una alternativa sería limitar inicialmente el móvil a consulta y simulación, lo que reduce alcance pero impediría editar desde el teléfono. La propuesta no autoriza publicar ni confirmar cambios reales en tiendas.

La persona usuaria aprobó esta especificación el 6 de diciembre de 2026.
