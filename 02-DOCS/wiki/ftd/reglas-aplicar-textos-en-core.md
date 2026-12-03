---
author: Manel Fernandez
branch: main
status: done
---
# Reglas de Aplicar textos en core

## Intent

Compartir las reglas de cobertura del plan confirmado y limpieza del borrador después de aplicar.

## Scope

Trasladar `planCovers` y `draftAfterApply` y exponerlas en la API pública de core. La pantalla conserva la coordinación del envío y la persistencia.

## Checklist

- [x] Verificar que las dos funciones mantienen sus cuerpos y que la pantalla las consume desde core.
- [x] Ejecutar las pruebas del flujo de Textos y el análisis estático.

## Evidence

- La comparación con la versión anterior confirmó que el cuerpo de ambas funciones y el de sus auxiliares son idénticos.
- Las pruebas de Textos pasaron (203). La suite completa de Flutter también pasó (1160). Las pruebas de envío usan respuestas simuladas.
- El análisis estático de Flutter y la comprobación de espacios del diff terminaron sin errores.
- RSC clasificó los archivos de código como tier 1. La revisión independiente encontró cero hallazgos.
- Build nativo y escaneo de seguridad no ejecutados.

## Next

Migración verificada y cerrada.
