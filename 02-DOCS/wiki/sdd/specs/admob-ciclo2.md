---
type: spec
title: Spec — Ingresos de AdMob, ciclo 2 (interfaz, enlace y credencial)
description: QUÉ y POR QUÉ de ver y enlazar los ingresos de AdMob desde la app, sobre el núcleo del ciclo 1.
tags: [sdd, spec, admob]
timestamp: 2026-12-10T09:00:00Z
topic: sdd
slug: admob-ciclo2
branch: feature/admob-ciclo2
status: approved-autopilot (boceto visual aprobado por Manel el 2026-12-10; resto aprobado en autopiloto, no punto por punto)
---

# Spec — Ingresos de AdMob, ciclo 2 (interfaz, enlace y credencial)

> Slug: `admob-ciclo2` · Estado: aprobada en autopiloto (petición de Manel, 10 dic 2026) · Creada: 2026-12-10
> Hereda: [constitución](../constitution.md) · Continúa [ingresos-admob](ingresos-admob.md) (ciclo 1: núcleo, CLI y MCP)

## Problem & why

El ciclo 1 guarda los ingresos de AdMob por app y día, pero no hay forma de enlazar la cuenta desde la app
ni de verlos. Sin el enlace, la credencial solo se puede crear a mano (Q6 bloqueante). Y la pantalla
no enseña ventas y anuncios juntos.

## Cost of not building it

Sin la interfaz, el histórico del ciclo 1 solo lo ven la CLI y el MCP. Manel sigue abriendo la consola de
AdMob y sumando a mano. El ciclo 1 queda sin uso diario.

## The cheapest alternative

Crear la credencial a mano con el Playground de OAuth de Google y pegarla en el llavero con la CLI. Sirve
para una vez, no para desenlazar, actualizar ni asociar apps desde la pantalla, y no deja ver nada en el
overview.

## Goals

- Enlazar la cuenta de AdMob desde Ajustes con el navegador, una sola vez, y desenlazarla.
- Ver, en el overview de cada app, «Ventas», «Anuncios» y «Ventas + anuncios», con cambio frente al periodo anterior.
- Ver en el portafolio las apps de AdMob sin asignar y asociarlas a mano.
- En iOS, traer la credencial ya guardada en el Mac.

## Non-goals / out of scope

- Widgets que sumen anuncios (diferido desde el ciclo 1).
- Métricas extra (impresiones, eCPM, tasa de relleno) en pantalla.
- Varias cuentas de AdMob a la vez: solo una.
- Cambiar nada en AdMob (solo lectura), ni cuentas de servicio para AdMob.
- Crear OAuth clients en Google Cloud desde la app: lo crea Manel una vez, fuera de la app.
- Refresco automático en segundo plano: «Actualizar» lo dispara el usuario.
- Cambiar la política de acceso del llavero ni los mecanismos de macOS o Windows más allá de admitir una cuenta nueva.

## Users & context

Manel, dueño de las apps y de la cuenta de AdMob. Usa Store Desk en macOS (enlace en el navegador) y en
iOS (importa la credencial desde el Mac).

## What the user can do

- Con AdMob sin enlazar: en Ajustes → Cuentas → AdMob, pulsar «Enlazar AdMob»; se abre el navegador, Manel
  inicia sesión en Google y concede lectura. Solo Manel, con su cuenta.
- Con AdMob enlazada: «Actualizar» (trae días nuevos y vuelve a traer los que aún pueden cambiar),
  «Desenlazar» (borra la credencial del llavero; el histórico guardado se conserva), y asociar a mano
  una app de AdMob con una app de la tienda desde la lista de asociación.
- En iOS sin enlazar: «Importar desde el Mac» trae la credencial guardada en el Mac, por el mecanismo de
  importación que ya existe para las credenciales de iOS.
- Nadie más puede hacer nada de esto: la app no tiene cuentas de usuario.

## What result they get

Referencia aprobada por Manel (boceto visual, 2026-12-10). La referencia es el boceto, no un juicio del agente:

- **A. Overview de app**: tres tarjetas de métricas, «Ventas», «Anuncios» y «Ventas + anuncios», en US$, cada
  una con su cambio frente al periodo anterior, con el mismo estilo que las tarjetas existentes. «Anuncios»
  lleva la marca «estimado» cuando el periodo toca los últimos 3 días.
- **B. Overview de portafolio**: banner de aviso «N apps de AdMob sin asignar» con un botón «Asignar» que abre la
  lista de asociación de C.
- **C. Ajustes → Cuentas → tarjeta AdMob**: estado, id de editor, última actualización, botones «Actualizar» y
  «Desenlazar»; y la lista de asociación: app de AdMob → app de la tienda, con la coincidencia automática
  mostrada y, si no la hay, un desplegable para elegir.
- Sin cuenta enlazada, la tarjeta ofrece «Enlazar AdMob» (o «Importar desde el Mac» en iOS) y no aparece
  ninguna fila de anuncios en ningún overview.

## What it must respect

- Ciclo 1: histórico local por día, filtrado sin red, días estimados, asociaciones a mano (`links`). La
  lista de asociación usa el mismo modelo que la CLI (`ads link`).
- Las credenciales van al llavero (`admob.credentials`) y nunca a ficheros, logs ni pantallas. Un token
  nunca se muestra.
- Constitución §5: ningún secreto versionado. El secreto del cliente OAuth no entra en el repositorio.
- Constitución §6: todo error de API se ve en pantalla con el mensaje, y las acciones destructivas
  (desenlazar) piden confirmación.
- Sin cuenta enlazada, todo se ve y funciona igual que hoy (CA7 del ciclo 1).
- Modo demo: enseña anuncios simulados sin red.
- Moneda de presentación y conversión de las ventas: los anuncios se convierten igual.

## How it proves it

- Tests de widget para A, B y C con los proveedores sustituidos (sin red).
- Tests unitarios del enlace OAuth con seams inyectados (HTTP, navegador, reloj): sin red real.
- Captura del overview con anuncios en el fichero de verificación (manual, después del cierre).
- `flutter analyze` limpio, `flutter test` en verde, `dart test` de herramientas en verde.

## Behaviour

- **Enlazar (macOS)**: se abre el navegador en la página de consentimiento de Google, con un enlace de
  retorno en la máquina local. Al volver con el código, se cambia por la credencial y se guarda en el llavero.
  Después se trae el histórico (primera vez, 3 años). Si el usuario cierra el navegador o pasan 5 minutos
  sin respuesta, el enlace se cancela y no se guarda nada.
- **Enlazar (iOS)**: «Importar desde el Mac» lee la credencial del Mac con el mecanismo de importación de
  iOS y la guarda en el llavero del dispositivo. Después trae el histórico.
- **Actualizar**: como en el ciclo 1. Con fallo de red, se muestran los datos guardados y el error.
- **Desenlazar**: pide confirmación; borra la credencial; conserva el histórico; la tarjeta vuelve a «Enlazar».
- **Asociar**: la coincidencia automática se muestra; si el usuario elige otra app, se guarda la asociación a mano.
- **Errores**: credencial revocada → «Vuelve a enlazar AdMob»; cancelación del enlace → mensaje, sin cambios;
  fallo del llavero → el mensaje del sistema, sin valores.

## Acceptance criteria

- CA2 — Dada una app con ventas y anuncios, cuando abro su overview, entonces veo «Ventas», «Anuncios» y
  «Ventas + anuncios», cada uno con su cambio frente al periodo anterior.
- CA5 — Dada una app de AdMob sin app de tienda asociada, cuando abro el portafolio, entonces aparece como
  «sin asignar»; y al elegir una app en la lista, la asociación se guarda y se recuerda tras reiniciar.
- CA6 — Dada una credencial revocada, cuando pulso «Actualizar», entonces veo «Vuelve a enlazar AdMob» y las
  cifras guardadas siguen visibles.
- CA7 — Sin cuenta de AdMob enlazada, cuando uso la app, entonces no aparece ninguna fila ni aviso de anuncios.
- CA9 — Dada una cuenta sin enlazar, cuando pulso «Enlazar AdMob» y completo el consentimiento, entonces la
  credencial queda en el llavero con el id de editor y se trae el histórico.
- CA10 — Dado el consentimiento cancelado o caducado (5 minutos), cuando vuelvo a la app, entonces no se guarda
  nada y veo un mensaje; el llavero no cambia.
- CA11 — Dada una cuenta enlazada, cuando pulso «Desenlazar» y confirmo, entonces la credencial desaparece del
  llavero, la tarjeta vuelve a «Enlazar» y el histórico guardado sigue ahí. Si cancelo, no cambia nada.
- CA12 — En iOS, dada una credencial guardada en el Mac, cuando pulso «Importar desde el Mac», entonces queda
  en el llavero del dispositivo; sin credencial en el Mac, veo el aviso correspondiente.
- CA13 — Ninguna pantalla, log ni excepción muestra el token, el secreto del cliente ni el refresh token.

## Points to clarify

- **suposición tomada** — El cliente OAuth de escritorio (id y secreto) lo crea Manel una vez en su proyecto de
  Google Cloud y se pasa al compilar como definiciones de entorno (`ADMOB_OAUTH_CLIENT_ID`,
  `ADMOB_OAUTH_CLIENT_SECRET`); no se versiona. *Base:* constitución §5 y el patrón de la credencial de
  Apple (fuera del repositorio). *Riesgo:* sin esas definiciones, «Enlazar AdMob» muestra «Falta la
  configuración del cliente OAuth» y no hace nada; la app compilada sin ellas no puede enlazar.
- **suposición tomada** — La cuenta de AdMob es la primera que devuelve la API de cuentas (una sola). *Base:*
  ciclo 1, Manel publica todo con Mainel Studio. *Riesgo:* con varias cuentas, habría que elegir.
- **suposición tomada** — Desenlazar borra solo la credencial y conserva el histórico. *Base:* el histórico es
  dato de la cuenta y se puede volver a enlazar sin volver a pedirlo todo. *Riesgo:* si se quiere borrar también
  el histórico, es un cambio de una línea en el borrado.
- **suposición tomada** — La lista de asociación en iOS usa el mismo modelo que en macOS. *Base:* el histórico y
  las asociaciones son datos del núcleo. *Riesgo:* la pantalla de iOS puede pedir ajustes de tamaño; no se
  incluyen en este ciclo (ver `credenciales-ios`).
- **suposición tomada** — El enlace de macOS escucha en el bucle local (127.0.0.1) con un puerto libre y
  usa PKCE; el alcance es solo lectura (`admob.readonly`). *Base:* documentación de la API de AdMob y de
  OAuth para apps de escritorio. *Riesgo:* si Google cambia el alcance requerido, cambia CA9.
- **suposición tomada** — La referencia de «Anuncios» en el overview es la del boceto aprobado; las cifras
  de ejemplo son las del demo. *Base:* decisión de Manel del boceto. *Riesgo:* ninguno conocido.
- **decisión diferida** — Widgets que sumen anuncios: fuera de este ciclo (ciclo 1).
- **decisión diferida** — Métricas extra y desglose por formato o país.
- **área no formulable** — Cómo encaja AdMob en la simulación de precios y descuentos (ya anotado en el ciclo 1).

## Revisiones

- 2026-12-10 — Borrador del ciclo 2 en autopiloto. Boceto visual aprobado por Manel (A, B, C). Aprobación del resto
  en autopiloto, no punto por punto; las suposiciones quedan en la cola de decisiones de `progress/admob-ciclo2.md`.
