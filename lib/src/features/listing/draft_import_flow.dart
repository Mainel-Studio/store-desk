// «Importar borrador…» de Textos (02-DOCS/wiki/ftd/importar-borrador.md):
// lee una carpeta con un JSON de fichas y capturas por idioma, enseña un
// resumen y, si se confirma, lo guarda en el borrador local. Nunca envía.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/shot_library.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';

/// JSON de fichas más grande que se intenta leer.
const _maxJsonBytes = 5 * 1024 * 1024;

/// Imagen más grande que se lee: ninguna tienda admite más.
const _maxImageBytes = 50 * 1024 * 1024;

/// Lo leído de la carpeta: fichas, capturas descritas y sus bytes.
class _Folder {
  _Folder(this.source, this.locales, this.shots, this.bytes,
      {this.tooBig = const []});
  final String source;
  final List<ImportedLocale> locales;
  final List<ImportedShot> shots;
  final Map<String, (String, Uint8List)> bytes;

  /// Imágenes que no se leyeron por tamaño.
  final List<String> tooBig;
}

/// La carpeta no tiene un JSON de fichas válido; [reason]: por qué falló
/// el último que lo parecía.
class _NoListings implements Exception {
  const _NoListings(this.reason);
  final String? reason;
}

Future<_Folder> _readFolder(String root) async {
  final dir = Directory(root);
  final files = await dir
      .list(recursive: true, followLinks: false)
      .where((e) => e is File)
      .cast<File>()
      .toList();
  List<String> rel(File f) => f.path
      .substring(dir.path.length)
      .split(Platform.pathSeparator)
      .where((s) => s.isNotEmpty)
      .toList();

  final jsons = files
      .where((f) => f.path.toLowerCase().endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  String? source;
  String? reason;
  List<ImportedLocale>? locales;
  for (final f in jsons) {
    if (await f.length() > _maxJsonBytes) continue;
    try {
      locales = parseListingImport(jsonDecode(await f.readAsString()));
      source = rel(f).join('/');
      break;
    } on FormatException catch (e) {
      reason = '${rel(f).join('/')}: ${e.message}';
      continue;
    }
  }
  if (locales == null) throw _NoListings(reason);

  final langs = {for (final l in locales) l.lang};
  final now = DateTime.now();
  final shots = <ImportedShot>[];
  final bytes = <String, (String, Uint8List)>{};
  final tooBig = <String>[];
  for (final f in files) {
    final segments = rel(f);
    final kind = shotKindOf(segments, langs);
    if (kind == null) continue;
    if (await f.length() > _maxImageBytes) {
      tooBig.add(segments.join('/'));
      continue;
    }
    final data = await f.readAsBytes();
    final LibraryImage img;
    try {
      img = ShotLibrary.describe(segments.last, data, now);
    } on NotAnImage {
      continue;
    }
    shots.add(ImportedShot(kind.$1, kind.$2, img));
    bytes[img.id] = (segments.last, data);
  }
  return _Folder(source!, locales, shots, bytes, tooBig: tooBig);
}

/// Pide la carpeta, lee las fichas de las tiendas y guarda el borrador si
/// la persona lo confirma. [platform]: plataforma de App Store que se ve.
Future<void> runDraftImport(BuildContext context, WidgetRef ref, LinkedApp app,
    String? platform) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  void snack(String t) => messenger.showSnackBar(SnackBar(content: Text(t)));

  final path = await ref.read(importFolderPickerProvider)();
  if (path == null || !context.mounted) return;

  final nav = Navigator.of(context, rootNavigator: true);
  unawaited(showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: DeskSpace.md),
          Flexible(child: Text(l.draftImportReading)),
        ]),
      ),
    ),
  ));

  _Folder? folder;
  String? noListings;
  Object? groupsError;
  ListingSnapshots? appleListing;
  ListingSnapshots? googleListing;
  var groups = const <AppleShotGroup>[];
  Object? error;
  final key = (app.id, platform);
  final keep = [
    ref.listenManual(appleListingProvider(key), (_, __) {}),
    ref.listenManual(googleListingProvider(app.id), (_, __) {}),
    ref.listenManual(appleShotsProvider(key), (_, __) {}),
  ];
  try {
    final read = folder = await _readFolder(path);
    {
      if (app.appleAppId != null) {
        appleListing = await ref.read(appleListingProvider(key).future);
      }
      if (app.googlePackage?.isNotEmpty ?? false) {
        googleListing = await ref.read(googleListingProvider(app.id).future);
      }
      final wantsApple = read.shots.any((s) =>
          s.kind != ImportShotKind.google &&
          s.kind != ImportShotKind.googleFeature);
      if (wantsApple && app.appleAppId != null) {
        try {
          groups = (await ref.read(appleShotsProvider(key).future))?.groups ??
              const [];
        } catch (e) {
          // Sin grupos: importDraft avisa de cada carpeta de App Store.
          groupsError = e;
        }
      }
    }
  } on _NoListings catch (e) {
    noListings = e.reason ?? '';
  } catch (e) {
    error = e;
  } finally {
    for (final s in keep) {
      s.close();
    }
    nav.pop();
  }
  if (!context.mounted) return;
  if (error != null) {
    snack(l.draftImportReadError(errorText(l, error)));
    return;
  }
  if (noListings != null || folder == null) {
    snack(noListings == null || noListings.isEmpty
        ? l.draftImportNoJson
        : '${l.draftImportNoJson} $noListings');
    return;
  }
  final f = folder;
  String? why(Object? e) => e == null ? null : errorText(l, e);

  DraftImportResult compute(LocalData d) => importDraft(
        locales: f.locales,
        draft: d.listingDrafts[app.id] ?? ListingDraft(),
        shots: d.screenshots[app.id] ?? AppScreenshots(),
        apple: appleListing?.apple,
        google: googleListing?.google,
        appleError: why(appleListing?.appleError),
        googleError: why(googleListing?.googleError),
        images: f.shots,
        appleGroups: groups,
        hasApple: app.appleAppId != null,
        hasGoogle: app.googlePackage?.isNotEmpty ?? false,
      );

  final local = ref.read(localDataProvider).valueOrNull;
  if (local == null) return;
  final base = compute(local);
  final preview = DraftImportResult(
    listing: base.listing,
    shots: base.shots,
    textEdits: base.textEdits,
    newLocales: base.newLocales,
    slots: base.slots,
    images: base.images,
    skipped: [
      if (groupsError != null)
        'App Store: no se leyeron los dispositivos '
            '(${errorText(l, groupsError)}); imágenes sin importar.',
      ...base.skipped,
      for (final p in f.tooBig) '$p: más de 50 MB; no se lee.',
    ],
  );
  final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(l.draftImportTitle(app.name)),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.draftImportSummary(
                      f.source,
                      preview.textEdits,
                      preview.newLocales.length,
                      preview.slots.length,
                      preview.images)),
                  if (preview.newLocales.isNotEmpty) ...[
                    const SizedBox(height: DeskSpace.md),
                    Text(l.draftImportNewLocales,
                        style: Theme.of(c).textTheme.titleSmall),
                    Text(preview.newLocales.join(', ')),
                  ],
                  if (preview.skipped.isNotEmpty) ...[
                    const SizedBox(height: DeskSpace.md),
                    Text(l.draftImportSkipped,
                        style: Theme.of(c).textTheme.titleSmall),
                    for (final s in preview.skipped) Text('• $s'),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(l.cancel)),
            FilledButton(
                key: const ValueKey('draft-import-confirm'),
                onPressed: preview.textEdits == 0 &&
                        preview.slots.isEmpty &&
                        preview.newLocales.isEmpty
                    ? null
                    : () => Navigator.pop(c, true),
                child: Text(l.draftImportConfirm)),
          ],
        ),
      ) ??
      false;
  if (!ok || !context.mounted) return;

  try {
    final library = ref.read(shotLibraryProvider);
    final used = {for (final s in preview.slots) ...?preview.shots.draft[s]};
    for (final id in used) {
      final (name, data) = f.bytes[id]!;
      await library.add(app.id, name, data, DateTime.now());
    }
    late DraftImportResult saved;
    await ref.read(localDataProvider.notifier).mutateOrRevert((d) {
      saved = compute(d);
      return withScreenshots(
          d.withListingDraft(app.id, saved.listing), app.id, saved.shots);
    });
    snack(l.draftImportDone(saved.textEdits, saved.slots.length));
  } catch (e) {
    snack(l.listingSaveError(errorText(l, e)));
  }
}
