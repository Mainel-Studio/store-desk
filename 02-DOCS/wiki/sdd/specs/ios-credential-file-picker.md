---
type: spec
title: Selector de archivos de credenciales en iOS
timestamp: 2026-12-07T10:05:00Z
branch: feature/ios-target
status: approved
---
# Selector de archivos de credenciales en iOS

## Problem & why
Los dos botones de Cuentas solo pasan extensiones. El adaptador iOS de File Selector rechaza esos grupos antes de presentar Archivos porque exige identificadores uniformes de tipo.

## Cost of not building it
Los usuarios de iOS no pueden configurar sus cuentas desde los archivos que ofrecen Apple y Google.

## The cheapest alternative
No filtrar ninguno de los dos selectores. Se descarta para JSON porque el sistema sí reconoce ese tipo. Para P8 se admite el tipo de datos genérico y se verifica la extensión localmente antes de leer el archivo.

## Goals
- Abrir Archivos desde ambos botones y seguir usando el flujo de guardado existente.
- Si el archivo es incorrecto o no se puede abrir, mostrar un mensaje claro sin exponer su contenido.

## Non-goals / out of scope
No cambiar claves, llavero, red, configuración de tiendas ni distribución. No usar claves reales en pruebas.

## Users & context
Personas que configuran App Store Connect y Google Play en Store Desk para iPhone y iPad; la versión de escritorio conserva sus filtros.

## What the user can do
Elegir el archivo .p8 o JSON con la hoja del sistema, o cancelarla sin modificar la configuración.

## What result they get
El archivo de Apple se selecciona y, si su nombre sigue el patrón AuthKey, se completa el ID vacío. El archivo de Google conserva la validación/autenticación previa al guardado.

## What it must respect
Solo leer tras selección explícita y validación de la extensión; nunca mostrar el contenido del archivo en errores. Mantener los filtros de escritorio y las credenciales guardadas cuando se cancela o falla la selección.

## How it proves it
Pruebas de widget pulsan ambos botones con un selector de prueba y archivos ficticios; verifican selección, filtros, cancelación y errores. La comprobación nativa registra por separado lo que se ejecutó en iOS.

## Behaviour
Apple abre Archivos con el tipo genérico de datos, ya que no todos los proveedores asignan el mismo tipo a .p8. Google usa el tipo de JSON. Ambos conservan las extensiones que usa el selector de escritorio y verifican la extensión antes de leer.

## Acceptance criteria
- CA1: ambos botones suministran tipos válidos a iOS y conservan sus extensiones de escritorio.
- CA2: un .p8 ficticio completa el ID sin iniciar autenticación; cancelar no altera el formulario ni guarda.
- CA3: los errores de apertura/lectura y JSON inválido muestran mensajes en español e inglés sin contenido de excepción ni de archivo.
- CA4: seleccionar un archivo con extensión incorrecta no lo lee ni guarda nada.

## Points to clarify
Ninguno. Se propone aprobar este alcance para continuar en la rama iOS; publicar queda excluido.

## Approval
Manel aprobó validar con archivos ficticios y subir la corrección a `feature/ios-target` el 7 de diciembre de 2026. No incluye merge ni publicación.
