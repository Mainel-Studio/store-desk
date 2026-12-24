import 'dart:convert';
import 'dart:typed_data';

import '../core/game_services.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import '../core/zip_store.dart';
import 'game_rules.dart';

// El ZIP de «Importar logros» de Play Console (spec juegos): es la única
// forma de poner iconos en Google sin subirlos uno a uno. Formato:
// https://support.google.com/googleplay/android-developer/answer/2990418

const kPlayImportMaxFileSize = 1024 * 1024;

/// Por qué un logro no puede ir en el ZIP.
enum GameZipIssue { noDefaultLocale, comma, notReady, iconSize, iconTooBig }

/// Los logros nuevos de Google del borrador, con lo que les impide ir.
class GameZipPlan {
  const GameZipPlan(this.defaultLocale, this.ready, this.skipped);
  final String defaultLocale;
  final List<GameView> ready;
  final List<(GameView, GameZipIssue)> skipped;
}

/// Reparte los logros nuevos entre los que pueden ir y los que no. Los que ya
/// existen no van: Google no dice que la importación los actualice.
GameZipPlan planGameZip(GameDraft draft, GameSnapshot? google,
    {required String defaultLocale}) {
  final all = gameViews(Store.google, GameItemKind.achievement, google, draft);
  final ready = <GameView>[];
  final skipped = <(GameView, GameZipIssue)>[];
  for (final v in all.where((v) => v.isNew)) {
    final issue = _issue(v, all, draft, defaultLocale);
    if (issue == null) {
      ready.add(v);
    } else {
      skipped.add((v, issue));
    }
  }
  return GameZipPlan(defaultLocale, ready, skipped);
}

GameZipIssue? _issue(
    GameView v, List<GameView> all, GameDraft draft, String locale) {
  if (v.text(locale, GameField.name).trim().isEmpty) {
    return GameZipIssue.noDefaultLocale;
  }
  if (gameProblems(v, all, draft).isNotEmpty) return GameZipIssue.notReady;
  // Google no admite comas, y no dice que las comillas las salven.
  for (final l in v.locales) {
    for (final f in const [GameField.name, GameField.description]) {
      if (RegExp('[,\n\r"]').hasMatch(v.text(l, f).trim())) {
        return GameZipIssue.comma;
      }
    }
  }
  final icon = v.draft?.icons[''];
  if (icon != null) {
    final img = draft.image(icon);
    if (gameImageProblems(img, Store.google).isNotEmpty) {
      return GameZipIssue.iconSize;
    }
    if (img!.fileSize >= kPlayImportMaxFileSize) return GameZipIssue.iconTooBig;
  }
  return null;
}

/// El ZIP con los logros listos de [plan].
Future<Uint8List> buildGameZip(GameZipPlan plan, GameDraft draft,
    {required Future<Uint8List> Function(LibraryImage) bytesOf,
    DateTime? at}) async {
  final meta = StringBuffer();
  final words = StringBuffer();
  final icons = StringBuffer();
  final files = <String, List<int>>{};
  for (final (i, v) in plan.ready.indexed) {
    String text(String l, GameField f) => v.text(l, f).trim();
    final name = text(plan.defaultLocale, GameField.name);
    final steps = v.flag(GameField.incremental);
    meta.writeln([
      name,
      text(plan.defaultLocale, GameField.description),
      steps ? 'True' : 'False',
      steps ? v.value(GameField.steps).trim() : '',
      v.flag(GameField.hidden) ? 'Hidden' : 'Revealed',
      v.value(GameField.points).trim(),
      '${i + 1}',
    ].join(','));
    for (final l in v.locales) {
      if (l == plan.defaultLocale || text(l, GameField.name).isEmpty) continue;
      words.writeln([
        name,
        text(l, GameField.name),
        text(l, GameField.description),
        l,
      ].join(','));
    }
    final img = draft.image(v.draft?.icons[''] ?? '');
    if (img != null) {
      final file = 'icon-${i + 1}.${img.extension}';
      files[file] = await bytesOf(img);
      icons.writeln('$name,$file');
    }
  }
  return storedZip({
    'AchievementsMetadata.csv': utf8.encode('$meta'),
    if (words.isNotEmpty)
      'AchievementsLocalizations.csv': utf8.encode('$words'),
    if (icons.isNotEmpty) 'AchievementsIconMappings.csv': utf8.encode('$icons'),
    ...files,
  }, at: at);
}

/// El idioma que tienen más logros nuevos, para proponerlo por defecto.
String? commonGameLocale(GameDraft draft, GameSnapshot? google) {
  final count = <String, int>{};
  for (final v
      in gameViews(Store.google, GameItemKind.achievement, google, draft)) {
    for (final l in v.locales) {
      if (v.text(l, GameField.name).trim().isNotEmpty) {
        count[l] = (count[l] ?? 0) + 1;
      }
    }
  }
  final sorted = count.keys.toList()
    ..sort((a, b) =>
        count[b] != count[a] ? count[b]!.compareTo(count[a]!) : a.compareTo(b));
  return sorted.firstOrNull;
}
