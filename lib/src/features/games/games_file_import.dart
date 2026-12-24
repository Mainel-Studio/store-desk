// «Importar logros de un archivo…» de Juegos (spec juegos): lee un CSV con sus
// iconos, enseña qué entra y qué no y, si se confirma, lo añade al borrador.
// Nunca envía nada.

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' show XFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/shot_library.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';

/// Lo más grande que se lee de un CSV, de una imagen y de todo junto.
const _maxCsvBytes = 5 * 1024 * 1024;
const _maxImageBytes = 50 * 1024 * 1024;
const _maxTotalBytes = 500 * 1024 * 1024;

/// Por qué no sirve lo elegido.
enum _Refused { noCsv, manyCsv, badZip, tooBig }

class _RefusedFiles implements Exception {
  const _RefusedFiles(this.reason, [this.name = '']);
  final _Refused reason;
  final String name;
}

/// Lo elegido, ya leído.
class GameFileRead {
  const GameFileRead(this.source, this.plan, this.images, this.bytes);
  final String source;
  final GameFilePlan plan;

  /// Los iconos que usa el archivo, por nombre.
  final Map<String, LibraryImage> images;
  final Map<String, Uint8List> bytes;
}

String _baseName(String path) => path.split(RegExp(r'[/\\]')).last;

Future<GameFileRead> _read(
    LinkedApp app, List<XFile> files, List<GameView> existing) async {
  final all = <String, Uint8List>{};
  var left = _maxTotalBytes;
  for (final f in files) {
    if (await f.length() > left) {
      throw _RefusedFiles(_Refused.tooBig, f.name);
    }
    final data = await f.readAsBytes();
    if (!f.name.toLowerCase().endsWith('.zip')) {
      all[f.name] = data;
      left -= data.length;
      continue;
    }
    try {
      for (final e in readZip(data, maxBytes: left).entries) {
        final name = _baseName(e.key);
        // El Finder mete copias ocultas de cada archivo («._x»).
        if (name.startsWith('.') || e.key.startsWith('__MACOSX/')) continue;
        all[name] = e.value;
        left -= e.value.length;
      }
    } on FormatException {
      throw _RefusedFiles(_Refused.badZip, f.name);
    }
  }
  final tables = [
    for (final n in all.keys)
      if (n.toLowerCase().endsWith('.csv')) n
  ];
  if (tables.isEmpty) throw const _RefusedFiles(_Refused.noCsv);
  if (tables.length > 1) {
    throw _RefusedFiles(_Refused.manyCsv, tables.join(', '));
  }
  final source = tables.single;
  if (all[source]!.length > _maxCsvBytes) {
    throw _RefusedFiles(_Refused.tooBig, source);
  }
  final now = DateTime.now();
  final images = <String, LibraryImage>{};
  for (final e in all.entries) {
    if (e.key == source || e.value.length > _maxImageBytes) continue;
    try {
      images[e.key] = ShotLibrary.describe(e.key, e.value, now);
    } on NotAnImage {
      // Lo que no es una imagen cuenta como icono que falta.
      continue;
    }
  }
  final plan =
      planGameFile(app, all[source]!, existing: existing, images: images);
  final used = plan.iconNames;
  images.removeWhere((n, _) => !used.contains(n.toLowerCase()));
  return GameFileRead(
      source, plan, images, {for (final n in images.keys) n: all[n]!});
}

String _refusal(AppLocalizations l, Object e) => switch (e) {
      _RefusedFiles(:final reason, :final name) =>
        l.gamesFileRefused(reason.name, name),
      GameFileException(:final error, :final detail) =>
        l.gamesFileRefused(error.name, detail),
      _ => errorText(l, e),
    };

/// Enseña el diálogo. Devuelve lo leído si se confirma. [existing]: los
/// logros de App Store que ya hay, también los del borrador.
Future<GameFileRead?> showGameFileImport(
        BuildContext context, LinkedApp app, List<GameView> existing) =>
    showDialog<GameFileRead>(
        context: context, builder: (_) => _GameFileDialog(app, existing));

class _GameFileDialog extends ConsumerStatefulWidget {
  const _GameFileDialog(this.app, this.existing);
  final LinkedApp app;
  final List<GameView> existing;

  @override
  ConsumerState<_GameFileDialog> createState() => _GameFileDialogState();
}

class _GameFileDialogState extends ConsumerState<_GameFileDialog> {
  GameFileRead? _file;
  String? _error;
  String? _saved;
  bool _busy = false;

  Future<void> _pick() async {
    final l = context.l10n;
    setState(() => _busy = true);
    GameFileRead? file;
    String? error;
    var picked = false;
    try {
      final files = await ref.read(gameFilePickerProvider)();
      picked = files.isNotEmpty;
      if (picked) file = await _read(widget.app, files, widget.existing);
    } catch (e) {
      picked = true;
      error = _refusal(l, e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!picked) return;
      _file = file;
      _error = error;
    });
  }

  Future<void> _template() async {
    final l = context.l10n;
    String? saved;
    String? error;
    try {
      final path = await ref.read(gameZipSaverProvider)(
          'game-center-achievements.csv',
          Uint8List.fromList(utf8.encode(gameFileTemplate(widget.app))));
      if (path != null) saved = l.gamesFileTemplateSaved(path);
    } catch (e) {
      error = errorText(l, e);
    }
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final file = _file;
    final plan = file?.plan;
    final warning = TextStyle(color: DeskStatus.of(context).warning);
    final locales = {
      for (final i in plan?.items ?? const <GameFileItem>[]) ...i.texts.keys
    };
    return AlertDialog(
      key: const ValueKey('games-file-dialog'),
      title: Text(l.gamesFileTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (plan == null) ...[
                Text(l.gamesFileIntro),
                const SizedBox(height: DeskSpace.sm),
                Text(l.gamesFileIcons),
                const SizedBox(height: DeskSpace.xs),
                // iOS no tiene dónde elegir que se guarde un archivo.
                if (Theme.of(context).platform != TargetPlatform.iOS)
                  TextButton.icon(
                    key: const ValueKey('games-file-template'),
                    onPressed: _busy ? null : _template,
                    icon: const Icon(Icons.download, size: DeskSize.smallIcon),
                    label: Text(l.gamesFileTemplate),
                  ),
                if (_saved != null) Text(_saved!),
              ] else ...[
                Text(file!.source),
                const SizedBox(height: DeskSpace.xs),
                Text(
                    l.gamesFileFound(
                        plan.items.length, locales.length, file.images.length),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: DeskSpace.xs),
                for (final i in plan.items)
                  Text([
                    i.title.isEmpty ? l.gamesUntitled : i.title,
                    i.existing == null ? l.gamesFileNew : l.gamesFileUpdates,
                    if (i.texts.isNotEmpty) i.texts.keys.join(', '),
                    if (i.existing == null && i.icons.isEmpty) l.gamesZipNoIcon,
                  ].join(' · ')),
                if (plan.notes.isNotEmpty) ...[
                  const SizedBox(height: DeskSpace.sm),
                  for (final n in plan.notes)
                    Text(
                        l.gamesFileLine(
                            n.line, l.gamesFileIssue(n.issue.name, n.detail)),
                        style: warning),
                ],
                const SizedBox(height: DeskSpace.sm),
                Text(l.gamesFileNext),
              ],
              if (_error != null) ...[
                const SizedBox(height: DeskSpace.sm),
                Text(_error!,
                    key: const ValueKey('games-file-error'),
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        if (plan == null)
          FilledButton(
              key: const ValueKey('games-file-pick'),
              onPressed: _busy ? null : _pick,
              child: Text(l.gamesFilePick))
        else ...[
          OutlinedButton(
              key: const ValueKey('games-file-pick'),
              onPressed: _busy ? null : _pick,
              child: Text(l.gamesFilePickOther)),
          FilledButton(
              key: const ValueKey('games-file-import'),
              onPressed: _busy || plan.items.isEmpty
                  ? null
                  : () => Navigator.pop(context, file),
              child: Text(l.gamesFileImport(plan.items.length))),
        ],
      ],
    );
  }
}
