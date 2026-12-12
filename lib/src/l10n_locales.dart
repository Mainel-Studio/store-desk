import 'package:flutter/widgets.dart';

import 'l10n_places.dart';

/// Nombre de un idioma de ficha en el idioma de la interfaz: «Español
/// (España)» para `es-ES`. Si no se conoce el idioma, devuelve el código.
String localeName(BuildContext context, String code) =>
    localeNameIn(Localizations.localeOf(context).languageCode, code);

/// [localeName] para un código de idioma de la interfaz, sin [BuildContext].
String localeNameIn(String uiLanguage, String code) {
  final spanish = uiLanguage == 'es';
  final parts = code.split('-');
  final names = _languages[parts.first];
  if (names == null) return code;
  final language = spanish ? names.$1 : names.$2;
  if (parts.length < 2) return language;
  final region = _regionName(uiLanguage, parts[1]);
  return '$language ($region)';
}

String _regionName(String uiLanguage, String region) {
  final special = _regions[region];
  if (special != null) return uiLanguage == 'es' ? special.$1 : special.$2;
  return countryNameIn(uiLanguage, region);
}

/// Regiones y escrituras que no son un país del catálogo de precios.
const _regions = {
  'AF': ('Afganistán', 'Afghanistan'),
  'IR': ('Irán', 'Iran'),
  'RU': ('Rusia', 'Russia'),
  '419': ('Latinoamérica', 'Latin America'),
  'Hans': ('simplificado', 'Simplified'),
  'Hant': ('tradicional', 'Traditional'),
};

/// Idioma por código: (español, inglés). Cubre las listas de App Store
/// Connect y de Play Console (`listing_locales.dart`).
const _languages = {
  'af': ('Afrikáans', 'Afrikaans'),
  'am': ('Amárico', 'Amharic'),
  'ar': ('Árabe', 'Arabic'),
  'az': ('Azerí', 'Azerbaijani'),
  'be': ('Bielorruso', 'Belarusian'),
  'bg': ('Búlgaro', 'Bulgarian'),
  'bn': ('Bengalí', 'Bengali'),
  'ca': ('Catalán', 'Catalan'),
  'cs': ('Checo', 'Czech'),
  'da': ('Danés', 'Danish'),
  'de': ('Alemán', 'German'),
  'el': ('Griego', 'Greek'),
  'en': ('Inglés', 'English'),
  'es': ('Español', 'Spanish'),
  'et': ('Estonio', 'Estonian'),
  'eu': ('Euskera', 'Basque'),
  'fa': ('Persa', 'Persian'),
  'fi': ('Finés', 'Finnish'),
  'fil': ('Filipino', 'Filipino'),
  'fr': ('Francés', 'French'),
  'gl': ('Gallego', 'Galician'),
  'gu': ('Guyaratí', 'Gujarati'),
  'he': ('Hebreo', 'Hebrew'),
  'hi': ('Hindi', 'Hindi'),
  'hr': ('Croata', 'Croatian'),
  'hu': ('Húngaro', 'Hungarian'),
  'hy': ('Armenio', 'Armenian'),
  'id': ('Indonesio', 'Indonesian'),
  'is': ('Islandés', 'Icelandic'),
  'it': ('Italiano', 'Italian'),
  'iw': ('Hebreo', 'Hebrew'),
  'ja': ('Japonés', 'Japanese'),
  'ka': ('Georgiano', 'Georgian'),
  'kk': ('Kazajo', 'Kazakh'),
  'km': ('Jemer', 'Khmer'),
  'kn': ('Canarés', 'Kannada'),
  'ko': ('Coreano', 'Korean'),
  'ky': ('Kirguís', 'Kyrgyz'),
  'lo': ('Lao', 'Lao'),
  'lt': ('Lituano', 'Lithuanian'),
  'lv': ('Letón', 'Latvian'),
  'mk': ('Macedonio', 'Macedonian'),
  'ml': ('Malabar', 'Malayalam'),
  'mn': ('Mongol', 'Mongolian'),
  'mr': ('Maratí', 'Marathi'),
  'ms': ('Malayo', 'Malay'),
  'my': ('Birmano', 'Burmese'),
  'ne': ('Nepalí', 'Nepali'),
  'nl': ('Neerlandés', 'Dutch'),
  'no': ('Noruego', 'Norwegian'),
  'pa': ('Panyabí', 'Punjabi'),
  'pl': ('Polaco', 'Polish'),
  'pt': ('Portugués', 'Portuguese'),
  'rm': ('Romanche', 'Romansh'),
  'ro': ('Rumano', 'Romanian'),
  'ru': ('Ruso', 'Russian'),
  'si': ('Cingalés', 'Sinhala'),
  'sk': ('Eslovaco', 'Slovak'),
  'sl': ('Esloveno', 'Slovenian'),
  'sq': ('Albanés', 'Albanian'),
  'sr': ('Serbio', 'Serbian'),
  'sv': ('Sueco', 'Swedish'),
  'sw': ('Suajili', 'Swahili'),
  'ta': ('Tamil', 'Tamil'),
  'te': ('Telugu', 'Telugu'),
  'th': ('Tailandés', 'Thai'),
  'tr': ('Turco', 'Turkish'),
  'uk': ('Ucraniano', 'Ukrainian'),
  'ur': ('Urdu', 'Urdu'),
  'vi': ('Vietnamita', 'Vietnamese'),
  'zh': ('Chino', 'Chinese'),
};
