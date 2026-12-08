---
title: Credenciales en iOS
branch: feature/ios-target
status: approved
---
# Credenciales en iOS

## Problema y objetivo
La aplicación debe poder guardar y recuperar credenciales de las tiendas en iOS. La implementación anterior dependía de herramientas y canales exclusivos de escritorio.

## Qué puede hacer la persona
Añadir, actualizar y eliminar las credenciales de Apple y Google desde la aplicación de iOS. La aplicación puede recuperar los valores guardados para conectar con las tiendas.

## Resultado esperado
Cada valor guardado se recupera íntegro, incluidos saltos de línea. Actualizarlo reemplaza el anterior. Eliminarlo hace que deje de estar disponible; eliminar uno inexistente no falla. Los errores de almacenamiento se comunican y no se presentan como éxito.

## Restricciones
Los secretos se guardan en el llavero del dispositivo, accesibles con el dispositivo desbloqueado y sin migración a otros dispositivos. Solo se aceptan las cuatro cuentas de credenciales previstas. No se alteran los mecanismos de macOS ni Windows. No se crean simuladores nuevos.

## Pruebas y evidencia
La prueba nativa ejecuta lectura inexistente, alta, lectura, reemplazo y borrado en un servicio de prueba aislado, además de entradas inválidas, usando un simulador existente. Las pruebas de Flutter comprueban el canal y la propagación de errores. La compilación iOS debe terminar correctamente.

## Fuera de alcance
Adaptación de la interfaz móvil, distribución, sincronización de credenciales entre dispositivos y cambios a las tiendas.

## Estado
Especificación aprobada por la persona usuaria el 6 de diciembre de 2026. La implementación preliminar requiere revisión de seguridad y cierre.
