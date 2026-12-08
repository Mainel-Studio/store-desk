---
type: plan
title: Totales del Overview
branch: feature/ios-target
status: approved
---
# Plan
1. Modelar rango y cobertura. Leer informes de cuenta una vez por periodo; no sumar periodos que se solapan. Aplicar definiciones de descarga e ingresos existentes y una tabla de cambio común.
2. Conectar el filtro y el resumen con los mismos datos por tienda y app, dejando las valoraciones fuera y conservando el resumen individual.
3. Verificar con fuentes ficticias, analizar y registrar resultado y límites de datos reales. Sin merge ni publicación.


### Ajuste de fechas comunes
1. Llevar el selector al encabezado de página, no a la tarjeta de totales.
2. Consultar una ventana común anclada a hoy; derivar Todo de los informes
   válidos disponibles, sin convertir huecos en ceros.
3. Verificar los límites exactos, fechas bisiestas, histórico sin informes,
   y los estados de carga y filtro en escritorio/móvil.

### Corrección de paridad de informes
1. Reproducir con los archivos de ambas lecturas y fechas coincidentes.
2. Compartir la selección de CSV de instalaciones. Filtrar ventas por fecha de
   cobro y desduplicar transacciones identificables entre archivos.
3. Compartir las peticiones Apple en curso, sin caché persistente, y respetar
   límites y permisos. Volver a ejecutar pruebas de ambos proveedores.
