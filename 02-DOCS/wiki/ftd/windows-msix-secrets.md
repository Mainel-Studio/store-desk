---
author: Manel Fernandez
branch: main
status: in-progress
---
# Identidad MSIX desde Repository Secrets

## Intent

Usar los tres secretos de repositorio ya configurados para la identidad MSIX de Store Desk.

## Scope

Ajustar el paso manual de empaquetado y la guía. La prueba nativa de Windows queda pendiente.

## Checklist

- [x] Comprobar que los tres secretos se pasan solo al paso de empaquetado opcional y que la guía los documenta.
- [ ] Ejecutar el flujo en Windows y comprobar el MSIX generado.

## Evidence

El YAML se pudo cargar y se confirmó que los tres campos apuntan a Repository Secrets. Solo el paso de empaquetado opcional recibe los valores. La guía enumera los tres nombres.

## Next

Ejecutar el flujo manual en Windows cuando esté disponible en GitHub.
