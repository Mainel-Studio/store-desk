import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/l10n/app_localizations.dart';

// Manel, 2026-12-11: en Google Play aplicar envía a revisión, y los avisos lo
// dicen (y remiten a la publicación gestionada).
void main() {
  test('es: los avisos de Google dicen que se envía a revisión', () {
    final l = lookupAppLocalizations(const Locale('es'));
    for (final t in [
      l.listingConfirmGoogleWarning,
      l.shotsIntro,
      l.shotsConfirmNote,
      l.shotsGoogleWholeListing,
      l.releaseStepGoogleCommit,
    ]) {
      expect(t, contains('revisión'), reason: t);
      expect(t, isNot(contains('sin enviar a revisión')), reason: t);
      expect(t, isNot(contains('pendiente')), reason: t);
    }
    expect(l.listingConfirmGoogleWarning, contains('publicación gestionada'));
    expect(l.shotsConfirmNote, contains('publicación gestionada'));
    expect(l.releaseConfirmNote, contains('publicación gestionada'));
  });

  test('en: Google warnings say changes are sent for review', () {
    final l = lookupAppLocalizations(const Locale('en'));
    for (final t in [
      l.listingConfirmGoogleWarning,
      l.shotsIntro,
      l.shotsConfirmNote,
      l.shotsGoogleWholeListing,
      l.releaseStepGoogleCommit,
    ]) {
      expect(t, matches(RegExp(r'for review|does send')), reason: t);
      expect(t, isNot(contains('without being sent')), reason: t);
      expect(t, isNot(contains('waiting to be sent')), reason: t);
    }
    expect(l.listingConfirmGoogleWarning, contains('managed publishing'));
    expect(l.shotsConfirmNote, contains('managed publishing'));
    expect(l.releaseConfirmNote, contains('managed publishing'));
  });
}
