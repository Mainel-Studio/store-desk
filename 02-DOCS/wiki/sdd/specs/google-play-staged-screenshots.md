---
type: spec
title: Subir capturas de Google Play sin enviarlas a revisión
description: Subida secuencial a una edición temporal y envío bajo confirmación separada.
tags: [sdd, spec]
timestamp: 2026-12-11T17:23:08Z
topic: sdd
slug: google-play-staged-screenshots
branch: feat/google-play-staged-screenshots
status: approved
---

# Subir capturas de Google Play sin enviarlas a revisión

## Problema y por qué

Google Play puede enviar el primer lote a revisión y bloquear los siguientes. La ficha no tiene un borrador duradero que la API pueda crear de forma fiable. Manel pidió un flujo genérico y autorizó preparar el PR el 11 de diciembre.

## Objetivos

Separar la subida y validación de la confirmación final. Conservar el borrador local hasta que Google confirme la recepción definitiva.

## Fuera de alcance

No se cambia App Store, CI, textos de ficha ni binarios. El edit temporal no se conserva al cerrar el flujo. No se escribe contra cuentas reales para verificar este PR.

## Usuarios y contexto

Desarrolladores con apps vinculadas a Store Desk y capturas de la ficha principal en varios idiomas o tipos.

## Comportamiento

Abrir un único edit para el paquete. Comprobar las capturas de cada ranura antes de alterar el edit. Subir en orden con progreso y validar el conjunto. Mostrar una confirmación separada con todas las ranuras y un aviso del posible envío a revisión. Solo al aceptar se ejecuta el commit protegido. Cancelar, conflicto, caducidad o fallo previo al commit descartan el edit y conservan el borrador. Un commit de resultado incierto no se repite ni se borra automáticamente.

## Criterios de aceptación

- Dos idiomas: un edit, dos lotes, validación y cero commits antes de confirmar.
- Cancelar: no hay commit, se descarta el edit y se preserva el borrador.
- Confirmar: un solo commit protegido; nunca se cancela una revisión previa.
- Fallo o conflicto en un lote: ninguno se confirma; App Store sigue su flujo actual.

## Puntos a clarificar

| Tipo | Punto |
| --- | --- |
| decisión diferida | Elegir app y momento para la futura prueba con Google real. La creación de un edit puede invalidar otro y requiere autorización separada. |

## Qué pasa si no lo construimos

La publicación multiidioma puede quedar parcialmente enviada.

## La alternativa más barata

Mantener el borrador local y usar Play Console a mano. No permite subir y validar los lotes desde Store Desk, que es el objetivo.

## Qué podrá hacer el usuario

Subir las capturas y decidir por separado si quiere enviarlas o descartar la edición sin perder el borrador local.

## Qué resultado obtiene

Una edición temporal validada, seguida de un único envío explícito o un descarte sin revisión.

## Qué debe respetar

No hay commits durante la preparación, ni cancelación automática de revisiones. Los archivos no salen del flujo existente. No tocar apps o ranuras ajenas.

Fuentes: [edits](https://developers.google.com/android-publisher/edits), [validate](https://developers.google.com/android-publisher/api-ref/rest/v3/edits/validate), [commit](https://developers.google.com/android-publisher/api-ref/rest/v3/edits/commit), [concurrencia](https://developers.google.com/android-publisher/concurrency-considerations).

## Cómo lo demuestra

Dobles de la API verifican orden, ausencia de commit antes del segundo consentimiento y descarte en cancelación o error. Prueba real y revisión humana quedan pendientes antes de integrar.

