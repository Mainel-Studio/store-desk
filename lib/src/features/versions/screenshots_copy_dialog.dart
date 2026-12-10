import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';

// «Copiar las capturas de <idioma> a otros idiomas» (rediseño, fase 3). Se
// abre desde un grupo de la vista de un idioma o desde la selección de la
// matriz. Solo cambia el borrador local: el cálculo es
// `copyShotsToLocales`.

/// Una ranura de una tienda que se puede copiar.
class ShotCopySlot {
  const ShotCopySlot(this.slot, this.label, {this.main = true});
  final String slot;
  final String label;

  /// Se ve aunque el origen no tenga borrador (desactivada, con el motivo).
  final bool main;
}

/// Lo que el diálogo necesita saber de una tienda.
class ShotCopyStore {
  const ShotCopyStore({
    required this.store,
    required this.locales,
    required this.slots,
    required this.inStore,
    this.version,
  });
  final Store store;

  /// Idiomas de la tienda: los posibles destinos.
  final List<String> locales;

  /// Ranuras, en el orden de la pantalla.
  final List<ShotCopySlot> slots;

  /// Capturas en la tienda de una ranura (0 si no hay o no se ha leído).
  final int Function(String locale, String slot) inStore;

  /// Versión de App Store, para la etiqueta de alcance.
  final String? version;
}

/// Lo elegido en el diálogo.
class ShotCopyRequest {
  const ShotCopyRequest({
    required this.store,
    required this.from,
    required this.slots,
    required this.to,
    required this.mode,
  });
  final ShotCopyStore store;
  final String from;
  final Set<String> slots;
  final Set<String> to;
  final ShotCopyMode mode;

  /// Aplica la copia a [shots] (lo guardado en el momento de guardar).
  ShotCopyResult apply(AppScreenshots shots) => copyShotsToLocales(shots,
      store: store.store,
      from: from,
      slots: slots,
      to: to,
      mode: mode,
      inStore: store.inStore);
}

/// Abre el diálogo. Con [pickSource], se elige también la tienda y el
/// idioma de origen (desde la matriz); [targets] son los idiomas marcados
/// al abrir (si no, «Solo los vacíos»).
Future<ShotCopyRequest?> showShotsCopyDialog(
  BuildContext context, {
  required AppScreenshots shots,
  required List<ShotCopyStore> stores,
  required Store store,
  String? from,
  Set<String> slots = const {},
  Set<String>? targets,
  bool pickSource = false,
}) =>
    showDialog<ShotCopyRequest>(
      context: context,
      builder: (_) => ShotsCopyDialog(
        shots: shots,
        stores: stores,
        store: store,
        from: from,
        slots: slots,
        targets: targets,
        pickSource: pickSource,
      ),
    );

class ShotsCopyDialog extends StatefulWidget {
  const ShotsCopyDialog({
    super.key,
    required this.shots,
    required this.stores,
    required this.store,
    this.from,
    this.slots = const {},
    this.targets,
    this.pickSource = false,
  });

  final AppScreenshots shots;
  final List<ShotCopyStore> stores;
  final Store store;
  final String? from;
  final Set<String> slots;
  final Set<String>? targets;
  final bool pickSource;

  @override
  State<ShotsCopyDialog> createState() => _ShotsCopyDialogState();
}

enum _Pick { all, empty, noDraft, none }

class _ShotsCopyDialogState extends State<ShotsCopyDialog> {
  late ShotCopyStore _store = widget.stores.firstWhere(
      (s) => s.store == widget.store,
      orElse: () => widget.stores.first);
  String? _from;
  Set<String> _slots = {};
  Set<String> _to = {};
  var _mode = ShotCopyMode.fillEmpty;

  AppScreenshots get shots => widget.shots;

  @override
  void initState() {
    super.initState();
    _from = widget.from ?? _sources().firstOrNull;
    _resetSlots(widget.slots);
    _to = _initialTargets();
  }

  /// Los idiomas marcados al abrir (o al cambiar de tienda).
  Set<String> _initialTargets() {
    final t = widget.targets;
    return t == null
        ? _picked(_Pick.empty)
        : _targets().where(t.contains).toSet();
  }

  /// Idiomas con borrador en la tienda elegida.
  List<String> _sources() => {
        for (final k in shots.draft.keys)
          if (k.store == _store.store) k.locale
      }.toList()
        ..sort();

  bool _hasDraft(String slot) =>
      _from != null &&
      shots.draft.containsKey(ShotSlot(_store.store, _from!, slot));

  /// Ranuras que se ven: las principales y las que el origen tiene en el
  /// borrador.
  List<ShotCopySlot> _shownSlots() => [
        for (final s in _store.slots)
          if (s.main || _hasDraft(s.slot)) s,
        for (final k in shots.draft.keys)
          if (k.store == _store.store &&
              k.locale == _from &&
              !_store.slots.any((s) => s.slot == k.slot))
            ShotCopySlot(k.slot, k.slot),
      ];

  void _resetSlots(Set<String> wanted) {
    final enabled = [
      for (final s in _shownSlots())
        if (_hasDraft(s.slot)) s.slot
    ];
    final keep = enabled.where(wanted.contains).toSet();
    _slots = keep.isNotEmpty ? keep : enabled.toSet();
  }

  /// Destinos posibles: los idiomas de la tienda menos el origen.
  List<String> _targets() => [
        for (final loc in _store.locales)
          if (loc != _from) loc
      ];

  bool _empty(String loc, String slot) =>
      shotSlotEmpty(shots, ShotSlot(_store.store, loc, slot),
          inStore: _store.inStore(loc, slot));

  Set<String> _picked(_Pick p) => switch (p) {
        _Pick.all => _targets().toSet(),
        _Pick.empty => {
            for (final loc in _targets())
              if (_slots.any((s) => _empty(loc, s))) loc
          },
        _Pick.noDraft => {
            for (final loc in _targets())
              if (!_slots.any((s) =>
                  shots.draft.containsKey(ShotSlot(_store.store, loc, s))))
                loc
          },
        _Pick.none => <String>{},
      };

  ShotCopyRequest? _request() => _from == null
      ? null
      : ShotCopyRequest(
          store: _store, from: _from!, slots: _slots, to: _to, mode: _mode);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final from = _from;
    final request = _request();
    final result = request?.apply(shots);
    final shownSlots = _shownSlots();
    final first = shownSlots.where((s) => _slots.contains(s.slot)).firstOrNull;
    final targets = _targets();
    Widget heading(String text) => Padding(
          padding:
              const EdgeInsets.only(top: DeskSpace.md, bottom: DeskSpace.xs),
          child: Text(text,
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        );

    final summary = result == null || result.changesNothing
        ? Text(l.shotsCopyNothing)
        : Text.rich(TextSpan(children: [
            TextSpan(
                text: l.shotsCopySummaryLocales(result.locales),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            TextSpan(
                text: ' · ${l.shotsCopySummaryImages(result.images)}'
                    ' · ${l.shotsCopySummaryReplaced(result.replaced)}'),
          ]));

    return AlertDialog(
      key: const ValueKey('shots-copy-dialog'),
      title: Text(l.shotsCopyTitle(from ?? '…')),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: DeskSpace.xs,
                runSpacing: DeskSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(_store.store.label, style: theme.textTheme.titleSmall),
                  DeskScopeTag(
                      scope: _store.store == Store.apple
                          ? VersionScope.version
                          : VersionScope.app,
                      version: _store.version),
                ],
              ),
              const SizedBox(height: DeskSpace.xs),
              Text(l.shotsCopyNote, style: theme.textTheme.bodySmall),
              if (widget.pickSource) ..._sourcePicker(),
              if (from == null)
                Padding(
                  padding: const EdgeInsets.only(top: DeskSpace.md),
                  child: Text(l.shotsCopyNoSource),
                )
              else ...[
                heading(l.shotsCopyWhat),
                for (final s in shownSlots) _slotRow(s),
                heading(l.shotsCopyTo),
                if (targets.isEmpty)
                  Text(l.shotsCopyNoTargets)
                else ...[
                  Wrap(
                      spacing: DeskSpace.xs,
                      runSpacing: DeskSpace.xs,
                      children: [
                        for (final (p, key, label) in [
                          (_Pick.all, 'all', l.shotsCopyPickAll),
                          (_Pick.empty, 'empty', l.shotsCopyPickEmpty),
                          (_Pick.noDraft, 'nodraft', l.shotsCopyPickNoDraft),
                          (_Pick.none, 'none', l.shotsCopyPickNone),
                        ])
                          OutlinedButton(
                            key: ValueKey('shots-copy-pick-$key'),
                            onPressed: () => setState(() => _to = _picked(p)),
                            child: Text(p == _Pick.none
                                ? label
                                : '$label · ${_picked(p).length}'),
                          ),
                      ]),
                  const SizedBox(height: DeskSpace.sm),
                  Wrap(spacing: DeskSpace.sm, children: [
                    for (final loc in targets) _targetBox(loc, first),
                  ]),
                  if (first != null)
                    Text(l.shotsCopyCountNote(first.label),
                        style: theme.textTheme.bodySmall),
                ],
                heading(l.shotsCopyIfHas),
                RadioGroup<ShotCopyMode>(
                  groupValue: _mode,
                  onChanged: (v) => setState(() => _mode = v ?? _mode),
                  child: Column(children: [
                    RadioListTile<ShotCopyMode>(
                      key: const ValueKey('shots-copy-fill'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: ShotCopyMode.fillEmpty,
                      title: Text(l.shotsCopyFill),
                    ),
                    RadioListTile<ShotCopyMode>(
                      key: const ValueKey('shots-copy-replace'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: ShotCopyMode.replace,
                      title: Text(l.shotsCopyReplace),
                    ),
                  ]),
                ),
                const Divider(height: DeskSpace.lg),
                summary,
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('shots-copy-confirm'),
          onPressed: result == null || result.changesNothing
              ? null
              : () => Navigator.pop(context, request),
          child: Text(l.shotsCopyConfirm),
        ),
      ],
    );
  }

  List<Widget> _sourcePicker() {
    final l = context.l10n;
    final sources = _sources();
    return [
      const SizedBox(height: DeskSpace.sm),
      Wrap(
        spacing: DeskSpace.md,
        runSpacing: DeskSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.stores.length > 1)
            SegmentedButton<Store>(
              key: const ValueKey('shots-copy-store'),
              segments: [
                for (final s in widget.stores)
                  ButtonSegment(value: s.store, label: Text(s.store.label)),
              ],
              selected: {_store.store},
              onSelectionChanged: (v) => setState(() {
                _store = widget.stores.firstWhere((s) => s.store == v.first);
                _from = _sources().firstOrNull;
                _resetSlots(const {});
                _to = _initialTargets();
              }),
            ),
          if (sources.isNotEmpty)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l.shotsCopySource),
              const SizedBox(width: DeskSpace.xs),
              DropdownButton<String>(
                key: const ValueKey('shots-copy-source'),
                value: _from,
                items: [
                  for (final s in sources)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() {
                  _from = v;
                  _resetSlots(const {});
                  _to.remove(v);
                }),
              ),
            ]),
        ],
      ),
    ];
  }

  Widget _slotRow(ShotCopySlot s) {
    final l = context.l10n;
    final ids = shots.draft[ShotSlot(_store.store, _from!, s.slot)];
    final enabled = ids != null;
    final text = enabled
        ? '${s.label} · ${l.shotsPendingImages(ids.length)}'
        : '${s.label} · ${l.shotsCopySlotEmpty}';
    return MergeSemantics(
      child: InkWell(
        key: ValueKey('shots-copy-slot-${s.slot}'),
        onTap: enabled ? () => _toggleSlot(s.slot) : null,
        child: Row(children: [
          Checkbox(
            value: _slots.contains(s.slot),
            onChanged: enabled ? (_) => _toggleSlot(s.slot) : null,
          ),
          Expanded(
            child: Text(text,
                style: enabled
                    ? null
                    : TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        ]),
      ),
    );
  }

  void _toggleSlot(String slot) => setState(() {
        if (!_slots.remove(slot)) _slots.add(slot);
      });

  Widget _targetBox(String loc, ShotCopySlot? first) {
    final n = first == null
        ? null
        : shots.draft[ShotSlot(_store.store, loc, first.slot)]?.length ??
            _store.inStore(loc, first.slot);
    void toggle() => setState(() {
          if (!_to.remove(loc)) _to.add(loc);
        });
    return SizedBox(
      width: 150,
      child: MergeSemantics(
        child: InkWell(
          key: ValueKey('shots-copy-to-$loc'),
          onTap: toggle,
          child: Row(children: [
            Checkbox(value: _to.contains(loc), onChanged: (_) => toggle()),
            Flexible(
              child: Text(n == null ? loc : '$loc · $n',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ]),
        ),
      ),
    );
  }
}
