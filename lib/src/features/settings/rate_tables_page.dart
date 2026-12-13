import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';

/// Nombre visible de una tabla: la integrada se traduce.
String rateTableLabel(AppLocalizations l, String id, String name) =>
    id == kBuiltInRateTableId ? l.builtInTableName : name;

/// Ajustes › Tablas: tablas de índices y tipos de cambio, con versiones.
class RateTablesSettings extends ConsumerStatefulWidget {
  const RateTablesSettings({super.key});
  @override
  ConsumerState<RateTablesSettings> createState() => _RateTablesState();
}

class _RateTablesState extends ConsumerState<RateTablesSettings> {
  String? _selected;
  int? _version;
  String? _loadedKey;
  final _name = TextEditingController();
  final _source = TextEditingController();
  final _plr = TextEditingController();
  final _fx = TextEditingController();
  String Function(AppLocalizations)? _msg;
  bool _downloading = false;

  static final _isoCodes = {for (final c in kCountries) c.iso2};

  @override
  void dispose() {
    _name.dispose();
    _source.dispose();
    _plr.dispose();
    _fx.dispose();
    super.dispose();
  }

  String _plrText(RateSet r) =>
      kCountries.map((c) => '${c.iso2};${r.plrFor(c)}').join('\n');

  String _fxText(RateSet r) {
    final fx = r.effectiveFx;
    return (fx.keys.toList()..sort())
        .where((k) => k != 'USD')
        .map((k) => '$k;${fx[k]}')
        .join('\n');
  }

  void _load(LocalData local, String id, RateSet rates) {
    final table = local.rateTable(id);
    _name.text = table?.name ?? '';
    _source.text = table?.source ?? '';
    _plr.text = _plrText(rates);
    _fx.text = _fxText(rates);
  }

  Future<bool> _mutate(Future<void> Function(RateTables tables) change) async {
    try {
      await change(ref.read(rateTablesProvider));
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.tableSaveError)));
      }
      return false;
    }
  }

  void _select(String id) => setState(() {
        _selected = id;
        _version = null;
        _msg = null;
      });

  String _newId() => 't${DateTime.now().microsecondsSinceEpoch}';

  Future<void> _create(String name, RateSet from) async {
    final id = _newId();
    final ok = await _mutate((t) => t.create(
        id: id, name: name, plr: from.plr, fx: from.fx, now: DateTime.now()));
    if (ok && mounted) _select(id);
  }

  /// Avisa de los valores nuevos muy alejados de los de fábrica (un error al
  /// teclear o una relación invertida). Lo que ya estaba guardado no avisa.
  Future<bool> _confirmFarValues(
      RateSet? latest, Map<String, double> plr, Map<String, double> fx) async {
    bool changed(Map<String, double> saved, FarValue v) =>
        saved[v.code] == null || (saved[v.code]! - v.value).abs() > 1e-9;
    final far = [
      for (final v in farFromFactory(plr, const {}))
        if (latest == null || changed(latest.plr, v)) v,
      for (final v in farFromFactory(const {}, fx))
        if (latest == null || changed(latest.fx, v)) v,
    ];
    if (far.isEmpty) return true;
    final l = context.l10n;
    const shown = 8;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.farValuesTitle),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.farValuesBody),
              const SizedBox(height: DeskSpace.md),
              for (final v in far.take(shown))
                Text(l.farValueLine(v.code, '${v.value}', '${v.factory}'),
                    style: DeskType.technical),
              if (far.length > shown) Text(l.farValuesMore(far.length - shown)),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel)),
          FilledButton(
              key: const ValueKey('save-far-values'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.saveAnyway)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _save(String id) async {
    final plr = parseRateLines(_plr.text, validCodes: _isoCodes).values;
    final fx = parseRateLines(_fx.text, validCodes: kKnownCurrencies).values;
    final before = ref.read(localDataProvider).valueOrNull;
    if (!await _confirmFarValues(before?.ratesFor(id), plr, fx)) return;
    if (!mounted) return;
    final name = _name.text.trim();
    RateTable? newT;
    final ok = await _mutate((t) async => newT = await t.saveDetails(id,
        name: name,
        source: _source.text.trim(),
        plr: plr,
        fx: fx,
        now: DateTime.now()));
    if (!ok || !mounted) return;
    final oldT = before?.rateTable(id);
    final newN = newT?.latest.number;
    final detailsChanged =
        oldT?.name != newT?.name || oldT?.source != newT?.source;
    setState(() {
      _version = null;
      _loadedKey = null;
      _msg = newN != oldT?.latest.number
          ? (l) => l.versionSaved(newN!)
          : detailsChanged
              ? (l) => l.tableDetailsSaved
              : (l) => l.noChangesToSave;
    });
  }

  Future<void> _import(TextEditingController target, Set<String> codes) async {
    final key = _loadedKey;
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'CSV', extensions: ['csv', 'txt']),
    ]);
    if (file == null || !mounted) return;
    final text = await file.readAsString();
    // Si mientras tanto se cambió de tabla o de versión, no se mezcla.
    if (!mounted || _loadedKey != key) return;
    final merged = mergeRateLines(target.text, text, validCodes: codes);
    setState(() {
      target.text = merged.text;
      _msg = (l) => l.csvImported(merged.imported, merged.ignored);
    });
  }

  /// Descarga valores de una fuente pública y los mezcla en el editor, como
  /// un CSV importado: no se guarda nada hasta «Guardar como versión nueva»,
  /// que avisa de los valores muy alejados de los de fábrica.
  Future<void> _download(
      TextEditingController target,
      Set<String> codes,
      Future<RateSyncResult> Function() fetch,
      String Function(AppLocalizations, RateSyncResult) done) async {
    final key = _loadedKey;
    setState(() {
      _downloading = true;
      _msg = null;
    });
    try {
      final result = await fetch();
      // Si mientras tanto se cambió de tabla o de versión, no se mezcla.
      if (!mounted || _loadedKey != key) return;
      final merged =
          mergeRateLines(target.text, result.lines, validCodes: codes);
      setState(() {
        target.text = merged.text;
        _msg = (l) => done(l, result);
      });
    } catch (e) {
      if (mounted) {
        setState(() => _msg = (l) => l.rateDownloadFailed(errorText(l, e)));
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _downloadFx(MaterialLocalizations materialL) => _download(
      _fx,
      kKnownCurrencies,
      () async => fxSyncResult(
          await ref.read(exchangeRateSourceProvider).latestPerUsd()),
      (l, r) => l.fxDownloaded(r.values.length,
          materialL.formatMediumDate(r.updated!.toLocal()), r.missing.length));

  Future<void> _downloadPlr() => _download(
      _plr,
      _isoCodes,
      () async => plrSyncResult(
          await ref.read(priceLevelSourceProvider).latestPriceLevels()),
      (l, r) => l.plrDownloaded(
          r.values.length, '${r.year ?? '—'}', r.missing.length));

  Future<void> _delete(LocalData local, String id) async {
    final l = context.l10n;
    final table = local.rateTable(id)!;
    final apps = local.appsUsingTable(id).map((a) => a.name).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteTableTitle(table.name)),
        content: Text([
          l.deleteTableBody,
          if (apps.isNotEmpty) l.deleteTableApps(apps.join(', ')),
        ].join('\n\n')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel)),
          FilledButton(
              key: const ValueKey('confirm-delete-table'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (await _mutate((t) => t.delete(id)) && mounted) {
      _select(ref.read(localDataProvider).valueOrNull?.defaultRateTableId ??
          kBuiltInRateTableId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = ref.watch(localDataProvider).valueOrNull;
    if (local == null) return const Center(child: CircularProgressIndicator());
    final l = context.l10n;
    final theme = Theme.of(context);
    final materialL = MaterialLocalizations.of(context);

    var id = _selected ?? local.defaultRateTableId;
    if (id != kBuiltInRateTableId && local.rateTable(id) == null) {
      id = local.defaultRateTableId;
    }
    final table = local.rateTable(id);
    final builtIn = table == null;
    if (builtIn) id = kBuiltInRateTableId;
    final rates =
        builtIn ? RateSet.builtIn : local.ratesOfVersion(id, _version);
    final key = '$id/${rates.version}/${table?.latest.number}';
    if (_loadedKey != key) {
      _load(local, id, rates);
      _loadedKey = key;
    }
    final older = table != null && rates.version != table.latest.number;
    final readOnly = builtIn;

    Widget tableRow(String rowId, String name, String subtitle) {
      final selected = rowId == id;
      return DeskRow(
        key: ValueKey('rate-table-$rowId'),
        title: name,
        subtitle: subtitle,
        titleStyle: selected ? DeskType.semibold(13) : null,
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_off,
          size: DeskSize.icon,
          color: selected ? theme.colorScheme.primary : null,
        ),
        trailing: rowId == local.defaultRateTableId
            ? Text(l.defaultTableBadge,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.primary))
            : null,
        onTap: () => _select(rowId),
      );
    }

    Widget editor(String title, String format, TextEditingController c,
            Set<String> codes, String importKey,
            {required String downloadKey,
            required String downloadLabel,
            required VoidCallback onDownload}) =>
        // Como mucho 320: en una ventana estrecha se encoge.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: DeskGroup(
            header: title,
            footer: format,
            children: [
              TextField(
                key: ValueKey('$importKey-editor'),
                controller: c,
                readOnly: readOnly,
                maxLines: 14,
                style: DeskType.technical,
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.all(DeskSpace.md),
                ),
              ),
              if (!readOnly)
                Padding(
                  padding: const EdgeInsets.all(DeskSpace.xs),
                  child: Wrap(
                    spacing: DeskSpace.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(
                        key: ValueKey(importKey),
                        onPressed: () => _import(c, codes),
                        child: Text(l.importCsv),
                      ),
                      TextButton.icon(
                        key: ValueKey(downloadKey),
                        icon: const Icon(Icons.cloud_download_outlined,
                            size: DeskSize.icon),
                        onPressed: _downloading ? null : onDownload,
                        label: Text(downloadLabel),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DeskGroup(
                    footer: l.rateTablesHelp,
                    children: [
                      tableRow(kBuiltInRateTableId, l.builtInTableName,
                          l.builtInTableHelp),
                      for (final t in local.rateTables)
                        tableRow(
                            t.id,
                            t.name,
                            [
                              l.tableVersionInfo(t.latest.number,
                                  materialL.formatMediumDate(t.latest.date)),
                              if (t.source.isNotEmpty) t.source,
                            ].join(' · ')),
                    ],
                  ),
                  const SizedBox(height: DeskSpace.sm),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const ValueKey('new-rate-table'),
                      icon: const Icon(Icons.add, size: DeskSize.icon),
                      label: Text(l.newRateTable),
                      onPressed: () =>
                          _create(l.newRateTableName, RateSet.builtIn),
                    ),
                  ),
                  const SizedBox(height: DeskSpace.xl),
                  if (!builtIn)
                    DeskGroup(children: [
                      DeskRow(
                        title: l.name,
                        trailing: SizedBox(
                          width: 200,
                          child: TextField(
                            key: const ValueKey('rate-table-name'),
                            controller: _name,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                      DeskRow(
                        title: l.tableSource,
                        trailing: SizedBox(
                          width: 200,
                          child: TextField(
                            key: const ValueKey('rate-table-source'),
                            controller: _source,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                      DeskRow(
                        title: l.tableVersion,
                        subtitle: older ? l.olderVersionNote : null,
                        trailing: DeskSelect<int>(
                          width: 200,
                          value: rates.version,
                          options: {
                            for (final v in table.versions.reversed)
                              v.number: l.tableVersionInfo(
                                  v.number, materialL.formatMediumDate(v.date)),
                          },
                          onChanged: (n) => setState(() {
                            _version = n;
                            _msg = null;
                          }),
                        ),
                      ),
                    ]),
                ],
              ),
            ),
          ),
          if (!builtIn) const SizedBox(height: DeskSpace.xl),
          Wrap(spacing: DeskSpace.xl, runSpacing: DeskSpace.xl, children: [
            editor(l.plrTitle, l.plrFormat, _plr, _isoCodes, 'import-plr',
                downloadKey: 'download-plr',
                downloadLabel: l.downloadPlr,
                onDownload: _downloadPlr),
            editor(l.fxTitle, l.fxFormat, _fx, kKnownCurrencies, 'import-fx',
                downloadKey: 'download-fx',
                downloadLabel: l.downloadFx,
                onDownload: () => _downloadFx(materialL)),
          ]),
          if (readOnly) ...[
            const SizedBox(height: DeskSpace.sm),
            Text(l.downloadNeedsOwnTable, style: theme.textTheme.bodySmall),
          ] else ...[
            const SizedBox(height: DeskSpace.sm),
            Text(l.rateSourcesAttribution, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: DeskSpace.lg),
          Wrap(
            spacing: DeskSpace.xs,
            runSpacing: DeskSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!builtIn)
                FilledButton(
                  key: const ValueKey('save-rate-version'),
                  onPressed: () => _save(id),
                  child: Text(l.saveNewVersion),
                ),
              OutlinedButton(
                key: const ValueKey('duplicate-rate-table'),
                onPressed: () => _create(
                    l.copyOfTable(rateTableLabel(l, id, table?.name ?? '')),
                    rates),
                child: Text(l.duplicateTable),
              ),
              OutlinedButton(
                key: const ValueKey('default-rate-table'),
                onPressed: id == local.defaultRateTableId
                    ? null
                    : () => _mutate((t) => t.setDefault(id)),
                child: Text(l.useAsDefault),
              ),
              if (!builtIn)
                OutlinedButton(
                  key: const ValueKey('delete-rate-table'),
                  onPressed: id == local.defaultRateTableId
                      ? null
                      : () => _delete(local, id),
                  child: Text(l.delete),
                ),
              if (_msg != null)
                Padding(
                  padding:
                      const EdgeInsetsDirectional.only(start: DeskSpace.xs),
                  child: Text(_msg!(l), style: theme.textTheme.bodySmall),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
