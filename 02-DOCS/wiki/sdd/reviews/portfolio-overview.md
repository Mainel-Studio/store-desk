# Revisión final: Overview de todas las apps

- Cálculo: admite separadores de miles en Estimated Sales, estado de cobro sin depender de mayúsculas, unidades enteras expresadas con decimales y exportaciones de instalaciones por país sin duplicarlas con el total por día. Si falta parte de un periodo, no se contabiliza como cero.
- Seguridad: no añade escrituras, destinatarios ni almacenamiento de credenciales. Las consultas de Google para rangos finitos se limitan a los meses correspondientes; el cambio de cuenta oculta resultados anteriores y espera a que las credenciales se estabilicen. Los ZIP procesan solo CSV y tienen un tope a la expansión; la descarga de bytes sigue usando el transporte existente.
- Pruebas: ingresos del total y de cada ficha recorren el mismo cambio de rango; regresiones para fechas Apple diarias/mensuales/anuales, Google por país, formatos de importes y carga o error sin cifras antiguas.
- No se usaron datos reales de las tiendas. La compilación de simulador no equivale a probar la interfaz en un dispositivo físico.
- Manel aprobó las tres revisiones y push a feature/ios-target (Sentinel_3eb7dead85488191a1f4d43debec783a). No aprobó merge ni publicación.

## Corrección de paridad de informes
- Corrección: aprobada; no se descartan desgloses de instalaciones disponibles ni fechas de cobro válidas. Un cargo identificable repetido entre ZIP se cuenta una sola vez.
- Seguridad: aprobada; la reutilización Apple es solo en curso y dentro del mismo cliente/vendedor/fecha/frecuencia. Sin archivos, credenciales o llamadas de escritura nuevas.
- Pruebas: aprobada; 97 pruebas focalizadas con análisis estático limpio. Las regresiones fallaron antes del cambio. Sin datos de producción ni simuladores.
