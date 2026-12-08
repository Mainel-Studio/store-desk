# Portfolio Overview: verificación y entrega

- Alcance: selector global de 7/30/90 días, 1 año y Todo. Total y tarjetas consumen la misma ventana y la misma fuente. No se cambian valoraciones, reseñas ni fichas individuales.
- Evidencia: pruebas de selector, fallback sin metadatos por app, cobertura de Google, informes de Apple sin solapamientos, datos de prueba y referencias visuales en claro y oscuro.
- El selector no afirma que los informes incluyan todo el historial de lanzamiento. Los intervalos faltantes se muestran como parciales; no se convierten en cero.
- API de Apple Sales and Trends: https://developer.apple.com/documentation/appstoreconnectapi/get-v1-salesreports . Retención: https://developer.apple.com/help/app-store-connect/reference/reporting/sales-and-trends-reports-availability/ .
- Informes detallados de Google: https://support.google.com/googleplay/android-developer/answer/6135870 .
- Revisión de corrección: se atendieron las observaciones sobre cobertura real de Google y sobre la visibilidad de las contribuciones históricas aunque la app ya no esté publicada o aún no tenga una ficha local.
- Riesgo RSC 2 por regla de ruta del cliente de Apple. La nueva consulta es GET, sin escrituras en tiendas. Las revisiones independientes y correcciones están en [la revisión final](../reviews/portfolio-overview.md).
- No se consultaron informes con credenciales reales, ni se publicaron cambios. Reversión: revertir solo el commit de Portfolio Overview.

## Ajuste visual tras probar TestFlight
El total reutiliza el componente de descargas e ingresos de las tarjetas de
tienda: dos columnas, divisor, tipografía numérica y advertencia ámbar
«Datos parciales». El filtro conserva sus rangos y usa el selector compartido.
Sin cambios en los datos, las peticiones ni los cálculos. Referencias visuales
con datos ficticios en claro, oscuro y ancho iOS de 390 puntos; las referencias
del Overview individual se conservan sin cambios.

## Filtro arriba y alcance temporal común
El selector y sus fechas están en el encabezado global. Los periodos fijos
cierran hoy e incluyen la fecha de inicio pedida; el año respeta el calendario.
Todo muestra los límites exteriores de informes legibles que corresponden a
las apps vinculadas, sin incluir periodos de otras apps. Si hay huecos, los
totales siguen siendo parciales. Se reintentan los informes agregados de Apple
con la representación de fecha alternativa indicada por su respuesta y se
recuperan los días recientes cuando falta un agregado, sin volver a leer días
de un agregado válido. No se hacen escrituras en las tiendas. La cobertura
real queda pendiente de contrastar con las cuentas de producción del usuario.

## Corrección de métricas descartadas
Aprobado en la misma rama, sin merge ni publicación. Con informes ficticios
idénticos y transacciones dentro de ambos rangos, la rama inicial mostraba
10 de 100 descargas y 2 de 11 USD. La causa fue el filtro de variantes de CSV
y la igualdad entre el mes del nombre del ZIP y la fecha del cobro.
La regresión cubre el desglose por dispositivo, cobros tardíos, exclusión de
días fuera del rango y deduplicación identificable entre ZIP. Se comprueba
además que las lecturas simultáneas de Apple no duplican el GET del mismo
informe y que un límite agotado impide lanzar más lotes. No se validaron
cuentas reales ni se hizo una compilación iOS.
