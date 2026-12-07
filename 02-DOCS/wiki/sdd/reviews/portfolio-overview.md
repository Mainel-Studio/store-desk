# Revisión final: Overview de todas las apps

- Cálculo: admite separadores de miles en Estimated Sales, estado de cobro sin depender de mayúsculas, unidades enteras expresadas con decimales y exportaciones de instalaciones por país sin duplicarlas con el total por día. Si falta parte de un periodo, no se contabiliza como cero.
- Seguridad: no añade escrituras, destinatarios ni almacenamiento de credenciales. Las consultas de Google para rangos finitos se limitan a los meses correspondientes; el cambio de cuenta oculta resultados anteriores y espera a que las credenciales se estabilicen. Los ZIP procesan solo CSV y tienen un tope a la expansión; la descarga de bytes sigue usando el transporte existente.
- Pruebas: ingresos del total y de cada ficha recorren el mismo cambio de rango; regresiones para fechas Apple diarias/mensuales/anuales, Google por país, formatos de importes y carga o error sin cifras antiguas.
- No se usaron datos reales de las tiendas. La compilación de simulador no equivale a probar la interfaz en un dispositivo físico.
- Manel aprobó las tres revisiones y push a feature/ios-target (Sentinel_3eb7dead85488191a1f4d43debec783a). No aprobó merge ni publicación.
