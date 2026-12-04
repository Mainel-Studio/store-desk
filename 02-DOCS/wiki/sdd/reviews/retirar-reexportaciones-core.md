# Revisión ASDD de la retirada de reexportaciones

0 hallazgos. El panel autoriza la retirada local según el alcance de la [ficha FTD](../../ftd/retirar-reexportaciones-core.md). RSC clasifica el cambio como tier 2 por las rutas protegidas. La integración queda sujeta a revisión humana.

## Candidato

- Base `45d320ba9795db8b341ddfb5a51bf1359a6b2aa2` en la rama `retirar-reexportaciones-core`.
- SHA-256 del diff Dart final `7a19b702154de563f990304a7fc6e2aef52f51c5828588498611e5af8c8e7097`.
- La revisión usa el alcance acordado en la ficha FTD y las reglas de `REVIEW.md`. El cambio retira 19 reexportaciones de una sola línea y modifica solo los imports de 43 consumidores.

## Panel

- **Corrección.** Las 19 bajas coinciden con el inventario original. Los tipos de credenciales y el comportamiento del adaptador se conservan.
- **Seguridad.** Canal nativo, cuentas admitidas, validación, acceso al llavero y conversión de errores conservan el mismo código. Las pruebas usan datos simulados.
- **Pruebas.** La comprobación de referencias detectó 141 directivas antiguas en la base y cero en el candidato, usando las 19 rutas originales como referencia en ambos casos. Las pruebas existentes conservan sus aserciones.

## Consumidores externos

El paquete de aplicación declara `publish_to: none`. GitHub informa de un repositorio privado y cero forks. Las búsquedas de imports y dependencias en GitHub y en los checkouts locales accesibles no encontraron consumidores. La comprobación directa de las ramas principales de los otros dos repositorios visibles de Mainel Studio encontró un manifiesto Dart sin dependencia de Store Desk en Pixel Ritual y ningún manifiesto Dart en Investing Portal.

La búsqueda de código de GitHub tampoco devolvió un símbolo conocido y por eso sirve solo como señal auxiliar. La inspección directa de manifiestos y el inventario local son las comprobaciones principales. Los clones privados fuera del acceso disponible quedan sin verificar.
