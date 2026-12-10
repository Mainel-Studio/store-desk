---
author: Manel Fernandez
branch: claude/project-thread-32wwgh
status: in-review
---
# URL de privacidad y de soporte en los idiomas de App Store

## Intent

Manel (2026-12-10): «al crear un idioma nuevo en la App Store falta añadir la url de privacidad y la
url de soporte, así que se debería mostrar la opción para copiarlo de algún otro idioma o
personalizar».

## Scope

Dentro:
- Campos nuevos en Textos: `applePrivacyPolicyUrl` (localización de la info, `privacyPolicyUrl`) y
  `appleSupportUrl` (localización de la versión, `supportUrl`). Se leen, se editan y se envían como
  los demás. Verificado en el OpenAPI de App Store Connect 4.6.1: los dos atributos existen en
  `AppInfoLocalizationCreate/UpdateRequest` y `AppStoreVersionLocalizationCreate/UpdateRequest`, y
  ninguno es obligatorio para la API.
- Aviso (no bloquea) en un idioma nuevo de App Store sin URL, y en la confirmación de Aplicar.
- Botón «Copiar URL a otros idiomas»: elige el idioma de origen y si se copian solo a los idiomas
  que no tienen o a todos. Quedan en el borrador y se pueden personalizar en cada idioma.
- Importar borrador: `ios.privacy_url` e `ios.support_url`.

Fuera: URL de marketing y de opciones de privacidad.

## Checklist

- [x] Core: campos, lectura, peticiones, aviso `missingUrl` — prueba: `test/core/listing_text_test.dart`.
- [x] Pantalla: copiar URL y aviso al confirmar — prueba: `test/features/listing_apply_flow_test.dart`
  (grupo «URL»).
- [x] Importar — prueba: `test/domain/draft_import_test.dart`.
- [ ] Prueba con la cuenta real en el Mac de Manel.
