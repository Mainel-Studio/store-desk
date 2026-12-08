---
branch: feature/ios-target
status: in-progress
---
# Plan: credenciales en iOS

## Restricciones
Mantener los mecanismos de escritorio. Usar solo el simulador existente. Los datos de prueba usan un servicio aislado.

## Arquitectura y contrato
La capa Flutter selecciona el canal nativo en iOS para leer y borrar; la escritura utiliza el canal ya existente. El receptor iOS valida las cuatro cuentas, implementa las operaciones con el llavero y devuelve errores explícitos. Los valores son UTF-8 y se almacenan con accesibilidad limitada al dispositivo desbloqueado.

## Comprobaciones
Ejecutar pruebas Dart del canal y pruebas nativas del ciclo de vida en el simulador existente. Compilar para iOS. Revisar de forma independiente corrección, seguridad y validez de pruebas; verificar y resolver hallazgos.

## Tareas
- [x] Crear el canal y las pruebas iniciales: compilación, siete pruebas Dart y prueba nativa superadas.
- [x] Revisar corrección, seguridad y pruebas; corregir el borrado parcial y volver a comprobar los cambios.
- [ ] Verificar la ruta completa Flutter → canal registrado → llavero en iOS y obtener revisión humana de los cambios de credenciales.

## Evidencia y límites
Análisis sin incidencias; 1168 pruebas Flutter superadas. La prueba nativa del llavero y su atributo de accesibilidad pasó en el iPhone Air ya iniciado. La revisión de seguridad no encontró defectos verificables. Se corrigió el error de borrado y el reintento tras borrado parcial. No hay aún prueba integrada de la ruta completa ni prueba que fuerce un fallo parcial real y compruebe el reintento.
