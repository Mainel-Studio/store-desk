---
title: Modo demo en Store Desk
status: approved
date: 2026-12-04
branch: main
---

# Modo demo en Store Desk

## Qué puede hacer la persona

Activar y desactivar Modo demo desde Ajustes → General de la app de escritorio. Abrir la app desde la compilación habitual, recorrer el catálogo de ejemplo y preparar capturas o revisar los flujos de la interfaz.

## Qué resultado obtiene

Al entrar, el Resumen muestra Demo Notes y Demo Focus como publicadas en App Store y Google Play, con descargas, ingresos y valoraciones sintéticas. La referencia visual son las [capturas de Microsoft Store](../../../microsoft-store-screenshots/01-store-overview.png). Precios incluye productos y tarifas regionales de ejemplo para calcular una simulación. Textos incluye fichas localizadas y borradores editables. Historial incluye operaciones de ejemplo. La interfaz identifica el modo activo. Al salir, se recupera el espacio habitual.

## Qué debe respetar

Un único punto de entrada de producción. Inicio en el espacio habitual. Los cambios de la demo viven en memoria y se descartan al salir. La demo no lee credenciales reales, ni envía peticiones a las tiendas, ni escribe en los datos habituales. Los controles de publicación real quedan deshabilitados en demo. Reutilizar el sistema de diseño, las traducciones y los modelos existentes.

## Cómo se comprueba

Pruebas de integración de widgets para activar y salir de demo, verificar las cuatro pantallas, modificar un borrador sintético y comprobar el aislamiento de almacenamiento, credenciales y clientes. Verificar arranque normal en Windows, vista en ambos temas y redimensionado de escritorio. Documentar el recorrido para revisión.

## Fuera de alcance

Demo para CLI o MCP, reproducción completa de las API de las tiendas y publicación de una nueva versión.

## Aclaración aprobada

El modo demo empieza apagado después de cerrar y volver a abrir la app. Los datos vuelven al estado inicial cada vez que se activa.
