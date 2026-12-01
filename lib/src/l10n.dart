import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:store_desk/src/core/pricing_engine.dart' show formatMoney;
import 'package:store_desk_core/store_desk_core.dart' show ProductKind;

import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';
export 'l10n_core.dart';
export 'l10n_places.dart';

/// Delegates every MaterialApp of the app needs: its own strings plus the
/// Material, Widgets and Cupertino ones for the same locales.
const deskLocalizationsDelegates = <LocalizationsDelegate<Object?>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

extension L10nContext on BuildContext {
  /// The UI strings for the current locale.
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Singular name of a product kind, for a product header.
String kindLabel(AppLocalizations l, ProductKind kind) => switch (kind) {
      ProductKind.app => l.kindApp,
      ProductKind.iap => l.kindIap,
      ProductKind.subscription => l.kindSubscription,
    };

/// An amount with its currency in the UI language: `1.234,56 EUR` in
/// Spanish, `1,234.56 EUR` in English.
String money(AppLocalizations l, double v, String currency, {int? decimals}) {
  final spanish = formatMoney(v, currency, decimals: decimals);
  if (l.localeName.startsWith('es')) return spanish;
  return spanish.replaceAllMapped(
      RegExp(r'[.,]'), (m) => m[0] == '.' ? ',' : '.');
}
