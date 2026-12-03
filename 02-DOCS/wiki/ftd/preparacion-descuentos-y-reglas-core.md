---
author: Manel Fernandez
branch: main
status: done
---
# Preparación de descuentos y reglas compartidas

## Intent

Compartir las reglas de preparación de descuentos, textos e historial local que siguen en Flutter.

## Scope

Mantener en Flutter la confirmación, la traducción, el estado de pantalla y la persistencia coordinada. Consumir las reglas desde la API pública del paquete.

## Checklist

- [x] Verificar la preparación y revalidación de descuentos con tiendas simuladas.
- [x] Verificar la sugerencia de versión, el historial y las transformaciones de datos locales.
- [x] Verificar las importaciones, el análisis y la suite de pruebas.

## Evidence

- La primera migración de las reglas de Aplicar textos quedó en el commit local `3026ef2`.
- La suite de Flutter pasó 1161 pruebas. Las pruebas desde el panel y los diálogos cubren confirmación, simulación, cambio de ofertas al confirmar y resultados parciales con tiendas simuladas.
- La prueba de retención del historial falló al compilar antes de añadir `prependHistory` y pasó con la transformación en core.
- La suite de procesos de CLI y MCP pasó 27 pruebas. Flutter y el paquete de herramientas pasaron el análisis estático. La comprobación del diff salió limpia.
- RSC clasificó la migración como tier 1. La revisión independiente encontró cero hallazgos.
- Quedan los archivos de reexportación transitoria para consumidores existentes y el adaptador nativo de credenciales. La confirmación, las traducciones y la persistencia coordinada siguen en la aplicación.
- Build nativo y escaneo de seguridad no ejecutados.

## Next

Migración cerrada y verificada con las pruebas de la aplicación y las herramientas.
