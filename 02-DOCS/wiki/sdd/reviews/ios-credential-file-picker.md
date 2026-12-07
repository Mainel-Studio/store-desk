# Revisión y verificación del selector de iOS

Tier 2, panel independiente de corrección, seguridad y pruebas. Veredicto: sin bloqueos tras corregir el filtro.

- Hallazgo reproducido: el plugin de macOS combina extensiones con identificadores de tipo. Si se propaga `public.data`, el panel ofrecería archivos distintos a .p8. Corregido: ambos identificadores se añaden solo en iOS, con una prueba de regresión para macOS y otra para Windows.
- El panel inspeccionó validación de extensión antes de leer, selección sin guardar al cancelar y manejo de excepciones sin divulgar rutas ni el texto de una clave.
- Pruebas: ocho de selección de archivos más cuatro de navegación móvil, con archivos ficticios; todas pasan. Análisis estático de los archivos modificados sin incidencias.
- Compilación iOS para simulador completada sin firma. Las pruebas de widget pulsan ambos botones y comprueban los filtros que recibe el selector. No se verificó la interacción con la hoja nativa Archivos en un dispositivo ni se distribuyó una build.
