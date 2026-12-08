---
type: plan
title: Plan — Interfaz móvil de Store Desk
description: Adaptación de navegación y flujos de Store Desk a iPhone y iPad.
tags: [sdd, plan]
timestamp: 2026-12-06T00:00:00Z
topic: sdd
slug: interfaz-movil
branch: feature/ios-target
status: approved
---

# Plan — Interfaz móvil de Store Desk

> [Especificación aprobada](../specs/interfaz-movil.md) · [Constitución](../constitution.md) · Estado: aprobado por la persona usuaria el 6 de diciembre de 2026.

## 0. Restricciones globales

- «No crear simuladores: usar los existentes.»
- «No cambiar el cálculo de precios, la semántica de las tiendas ni el requisito de confirmación de escrituras reales.»
- «No exponer secretos ni mezclar el modo demo con datos reales.»
- Mantener el sistema de diseño, colores semánticos, separación entre simulación y escritura, español e inglés y el comportamiento de escritorio.
- La constitución describe originalmente el producto como solo macOS; la aprobación explícita de la especificación móvil amplía el alcance para iOS sin alterar las demás reglas de seguridad.

## 1. Contexto y límites

La navegación global usa una barra lateral persistente; precios y textos añaden paneles laterales propios, y cuentas y diálogos contienen anchos fijos. La especificación exige una experiencia completa en iPhone y iPad con selección y borradores conservados. La adaptación de credenciales y su prueba integrada siguen bajo su plan independiente.

## 2. Arquitectura

```text
[Navegación adaptable] → [Pantalla activa] → [Proveedores existentes] → [datos locales / tiendas]
        ↓                    ↓
  selector de app     listas, formularios y diálogos adaptables
```

- **Navegación adaptable** (interna): presenta el acceso a secciones y app seleccionada según el ancho disponible.
- **Pantallas** (internas): reorganizan paneles, formularios y acciones sin duplicar reglas de dominio.
- **Proveedores** (internos): conservan selección, borradores y estados existentes.
- **Tiendas** (externas): conservan contratos y confirmaciones actuales; las pruebas usan datos demo o falsos.

Decisión principal: adaptar las pantallas existentes por ancho disponible, en vez de crear una segunda aplicación. Esto conserva las reglas de negocio y reduce divergencias entre plataformas. En teléfono se propone un menú de navegación y vistas de lista/detalle; en ancho amplio se mantiene la barra lateral existente.

## 3. Interfaces y contratos

- Navegación: seleccionar sección o app actualiza el contexto existente; volver desde detalle recupera la lista y no descarta borradores.
- Precios: elegir producto abre su detalle en espacio estrecho; simular y aplicar conservan el flujo y la confirmación actuales.
- Textos: selección de tienda e idioma accesible sin panel permanente; borradores y errores sobreviven a cambios de disposición.
- Ajustes y cuentas: campos y acciones se ajustan al ancho y al teclado; los errores permanecen visibles.
- Diálogos: contenido desplazable y acciones accesibles dentro de las áreas seguras; no se ejecuta ninguna escritura por adaptar la presentación.

## 4. Datos y flujo

Se reutilizan app, producto, borrador y estado de operación de los proveedores actuales; no se modifica el formato persistido. Flujo principal: abrir navegación → elegir app → elegir producto → revisar o simular → volver conservando contexto. Las acciones reales siguen requiriendo confirmación explícita. No se prevé migración de datos.

## 5. Estrategia de pruebas

- Widgets: navegación y selección en ancho de teléfono y escritorio; lista/detalle y retorno; estados vacío, carga y error; conservación de selección y borradores; límites de disposición y teclado.
- Flujos: precios y textos con datos falsos o demo; verificar que simular y navegar no escriben en tiendas y que aplicar mantiene su confirmación.
- Visual: comprobar modo claro y oscuro, español e inglés, texto ampliado, orientación y áreas seguras en simuladores existentes; documentar los casos no disponibles.
- Regresión: análisis, pruebas relevantes y compilación iOS; comprobar redimensionado de escritorio.

## 6. Secuencia y dependencias

1. Preparar pruebas y adaptar navegación global y selector de app.
2. Adaptar listas, detalle y precios, con sus diálogos y simulación.
3. Adaptar textos y sus borradores, historial y estados.
4. Adaptar cuentas, ajustes y formularios compartidos.
5. Ejecutar recorridos en simuladores existentes, comprobar ambos temas y escritorio, corregir regresiones y documentar evidencia.

Cada etapa conserva el estado y los controles de seguridad previos y se verifica antes de avanzar.

## 7. Riesgos y decisiones

- **Pérdida de borradores o selección:** evitar reconstruir el estado al pasar entre lista y detalle; probar ida y vuelta y cambios de ancho.
- **Confirmación accidental o confusa:** conservar la separación entre simulación y escritura y probarla con clientes falsos.
- **Contenido inaccesible con teclado o texto grande:** revisar desplazamiento, áreas seguras y acciones en pantalla estrecha.
- **Cobertura de dispositivos:** existen un iPhone Air iniciado, un iPhone Duo y un iPad A16 apagados; se usarán sin crear dispositivos. Las verificaciones no ejecutadas quedarán registradas.
- **Credenciales:** la prueba integrada y revisión humana anteriores siguen pendientes; esta tarea no las declara completadas.

## 8. Tareas verificables

| ID | Tarea | Requisito | Riesgo | Dependencia | Comprobación |
| --- | --- | --- | --- | --- | --- |
| T001 | Adaptar navegación global y selector | Contexto y navegación móvil | 1 | — | Prueba en ancho de teléfono abre menú, cambia sección y conserva app; escritorio mantiene barra. |
| T002 | Adaptar precios y selección de producto | Flujo de producto y simulación | 1 | T001 | Pruebas de lista/detalle, retorno y simulación sin escritura. |
| T003 | Adaptar textos e historial | Edición y continuidad de borrador | 1 | T001 | Pruebas de navegación de tienda, borrador y acciones en teléfono. |
| T004 | Adaptar ajustes, cuentas y diálogos | Formularios, errores y teclado | 1 | T001 | Pruebas de controles y disposición estrecha sin pérdidas. |
| T005 | Verificar recorridos y regresiones | Temas, tamaños, idiomas y seguridad | 1 | T001–T004 | Análisis y pruebas verdes; recorrido en dispositivos existentes y evidencia de límites. |
