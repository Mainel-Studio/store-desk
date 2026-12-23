import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../l10n_locales.dart';
import '../../providers.dart';
import 'games_controller.dart';
import 'games_labels.dart';

/// Un logro, leaderboard o grupo: sus datos y sus textos en cada tienda.
class GameEditor extends StatefulWidget {
  const GameEditor({
    super.key,
    required this.controller,
    required this.row,
    required this.draft,
    required this.apple,
    required this.google,
    required this.stores,
    required this.onBack,
    required this.onMessage,
    required this.onMembers,
  });

  final GamesController controller;
  final GameRow row;
  final GameDraft draft;
  final List<GameView> apple;
  final List<GameView> google;

  /// Tiendas en las que se puede crear.
  final List<Store> stores;
  final VoidCallback onBack;

  final ValueChanged<String> onMessage;

  /// Edita los leaderboards de un grupo.
  final ValueChanged<GameView> onMembers;

  @override
  State<GameEditor> createState() => _GameEditorState();
}

class _GameEditorState extends State<GameEditor> {
  Store? _store;

  GamesController get _c => widget.controller;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final row = widget.row;
    final view = (_store == null ? null : row.of(_store!)) ?? row.views.first;
    final all = view.store == Store.apple ? widget.apple : widget.google;
    final problems = gameProblems(view, all, widget.draft);
    final other = view.store == Store.apple ? Store.google : Store.apple;
    final canCopy = view.kind != GameItemKind.set &&
        row.of(other) == null &&
        widget.stores.contains(other);
    final general = problems.where((p) => p.field == null && p.locale == null);
    return ListView(
      key: const ValueKey('game-editor'),
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.sm, DeskSpace.xl, DeskSpace.xl),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('game-back'),
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back, size: DeskSize.smallIcon),
            label: Text(gameKindLabel(l, view.kind)),
          ),
        ),
        Text(row.title.isEmpty ? l.gamesUntitled : row.title,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: DeskSpace.sm),
        Wrap(
          spacing: DeskSpace.sm,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (row.views.length > 1)
              DeskStoreSelector(
                options: [
                  for (final v in row.views)
                    DeskStoreOption(v.store,
                        note: gameStateLabel(l, v),
                        key: ValueKey('game-store-${v.store.name}')),
                ],
                selected: view.store,
                onSelected: (s) => setState(() => _store = s),
              )
            else
              DeskStoreLabel(view.store, suffix: gameStateLabel(l, view)),
            if (canCopy)
              OutlinedButton(
                key: const ValueKey('game-copy'),
                onPressed: () async {
                  final key = await _c.copyTo(view, other,
                      other == Store.apple ? widget.apple : widget.google);
                  if (!mounted) return;
                  setState(() => _store = key.store);
                },
                child: Text(l.gamesCreateIn(other.label)),
              ),
            if (view.changed)
              TextButton(
                key: const ValueKey('game-discard'),
                onPressed: () {
                  _c.update((d) => d.withoutItem(view.key));
                  if (view.isNew && row.views.length == 1) widget.onBack();
                },
                child: Text(
                    view.isNew ? l.gamesDiscardNew : l.gamesDiscardChanges),
              ),
          ],
        ),
        const SizedBox(height: DeskSpace.md),
        for (final p in general)
          _Line(gameProblemText(l, p), Theme.of(context).colorScheme.error),
        for (final w in gameWarnings(view, widget.draft))
          _Line(gameProblemText(l, w, store: view.store, kind: view.kind),
              DeskStatus.of(context).warning),
        if (row.apple != null && view.kind != GameItemKind.set) _pair(l),
        _data(l, view, problems),
        if (view.kind == GameItemKind.set) ...[
          const SizedBox(height: DeskSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const ValueKey('game-members'),
              onPressed: () => widget.onMembers(view),
              icon: const Icon(Icons.playlist_add_check,
                  size: DeskSize.smallIcon),
              label: Text(l.gamesEditMembers),
            ),
          ),
        ],
        const SizedBox(height: DeskSpace.lg),
        for (final loc in view.locales) ...[
          _locale(l, view, loc, problems),
          const SizedBox(height: DeskSpace.lg),
        ],
        _AddLocale(
          key: ValueKey('game-add-locale-${view.key}'),
          options: [
            for (final x in gameStoreLocales(view.store))
              if (!view.locales.contains(x)) x
          ],
          // Un idioma existe en el borrador desde que tiene un campo; se
          // parte de los textos de la otra tienda si los hay.
          onAdd: (x) => _addLocale(view, row.of(other), x),
        ),
      ],
    );
  }

  void _addLocale(GameView view, GameView? other, String locale) {
    final from = other?.locales
        .where((o) => gameLocaleFor(view.store, o) == locale)
        .firstOrNull;
    final texts = from == null
        ? const <GameField, String>{}
        : gameTextsFor(other!, from, view.store);
    _c.update((d) => d.withItem(view.key, (i) {
          var next = i.copyWith(texts: {
            ...i.texts,
            // Vacío a propósito: es un idioma nuevo por rellenar.
            (locale, GameField.name): const DraftValue(base: '', value: ''),
          });
          for (final t in texts.entries) {
            next = next.withText(locale, t.key, '', t.value);
          }
          return next;
        }));
  }

  Widget _pair(AppLocalizations l) {
    final a = widget.row.apple!;
    final g = widget.row.google;
    // Las de Google que no son de otra fila elegida a mano.
    final options = {
      '': l.gamesNoPair,
      for (final v in widget.google) v.key.id: v.title,
    };
    if (widget.google.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.md),
      child: DeskField(
        label: l.gamesPair,
        helper: l.gamesPairHelp,
        child: DeskSelect<String>(
          key: const ValueKey('game-pair'),
          width: double.infinity,
          value: g?.key.id ?? '',
          options: options,
          onChanged: (id) => _c.pair(a, id.isEmpty ? null : id),
        ),
      ),
    );
  }

  static const _recurrence = {
    GameField.recurrenceStart,
    GameField.recurrenceDuration,
    GameField.recurrenceRule,
  };

  Widget _data(AppLocalizations l, GameView v, List<GameProblem> problems) {
    final locked = lockedGameFields(v);
    final format = v.value(GameField.numberFormat);
    bool shown(GameField f) => switch (f) {
          GameField.archived => !v.isNew,
          GameField.steps => v.flag(GameField.incremental),
          GameField.currency => format == 'CURRENCY',
          GameField.decimals => format != 'TIME_DURATION',
          _ => !_recurrence.contains(f),
        };
    return DeskGroup(
      header: l.gamesData,
      children: [
        for (final f in gameFields(v.store, v.kind))
          if (!f.localized && shown(f))
            _GameFieldRow(
              key: ValueKey('game-${v.key}-${f.name}'),
              view: v,
              field: f,
              locked: locked.contains(f),
              problems: [
                for (final p in problems)
                  if (p.field == f && p.locale == null) p
              ],
              onChanged: (x) => _c.setData(v, f, x),
            ),
        if (v.store == Store.apple && v.kind == GameItemKind.leaderboard)
          _GameRecurrenceRow(
            key: ValueKey('game-${v.key}-recurrence'),
            view: v,
            problems: [
              for (final p in problems)
                if (_recurrence.contains(p.field)) p
            ],
            onChanged: (values) => _c.update((d) => d.withItem(
                v.key,
                (i) => values.entries.fold(
                    i,
                    (x, e) => x.withData(e.key,
                        x.data[e.key]?.base ?? v.stored(e.key), e.value)))),
          ),
        if (v.store == Store.google && v.kind == GameItemKind.achievement)
          if (v.isNew)
            _icon(l, v, '')
          else
            DeskRow(title: l.gamesIcon, subtitle: l.gamesGoogleIconNote),
      ],
    );
  }

  Widget _locale(AppLocalizations l, GameView v, String locale,
      List<GameProblem> problems) {
    final isNew = v.item?.locales[locale] == null;
    return DeskGroup(
      header: '${localeName(context, locale)} · $locale',
      children: [
        for (final f in gameFields(v.store, v.kind))
          if (f.localized && f != GameField.formatterOverride)
            _GameTextField(
              key: ValueKey('game-${v.key}-$locale-${f.name}'),
              label: gameFieldLabel(l, f, store: v.store, kind: v.kind),
              value: v.text(locale, f),
              stored: isNew ? null : v.storedText(locale, f),
              limit: v.store != Store.google
                  ? null
                  : f == GameField.name
                      ? kGoogleGameNameMax
                      : f == GameField.description
                          ? kGoogleGameDescriptionMax
                          : null,
              problems: [
                for (final p in problems)
                  if (p.field == f && p.locale == locale) p
              ],
              onChanged: (x) => _c.setText(v, locale, f, x),
            ),
        if (v.store == Store.apple) _icon(l, v, locale),
        if (isNew)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: ValueKey('game-remove-$locale'),
              onPressed: () => _c.update(
                  (d) => d.withItem(v.key, (i) => i.withoutLocale(locale))),
              child: Text(l.gamesRemoveLocale),
            ),
          ),
      ],
    );
  }

  Widget _icon(AppLocalizations l, GameView v, String locale) {
    final id = v.draft?.icons[locale];
    final img = id == null ? null : widget.draft.image(id);
    final inStore = v.item?.locales[locale];
    final size =
        v.store == Store.apple ? kAppleGameImageSize : kGoogleGameIconSize;
    Future<void> pick(List<String> locales) async {
      final bad = await _c.pickIcon(l, v, locales);
      if (bad != null) widget.onMessage(bad);
    }

    return DeskRow(
      leading: _GameIcon(
          app: _c.app, image: img, url: img == null ? inStore?.imageUrl : null),
      title: v.store == Store.apple ? l.gamesIcon : l.gamesZipIcon,
      subtitle: img?.fileName ??
          (inStore?.imageId != null
              ? l.gamesIconInStore
              : l.gamesIconNone(size)),
      trailing: Wrap(spacing: DeskSpace.xs, children: [
        if (img != null)
          TextButton(
              key: ValueKey('game-icon-clear-$locale'),
              onPressed: () => _c.update(
                  (d) => d.withItem(v.key, (i) => i.withIcon(locale, null))),
              child: Text(l.gamesIconUndo)),
        if (img != null && v.locales.length > 1)
          TextButton(
              key: ValueKey('game-icon-all-$locale'),
              onPressed: () => _c.update((d) => d.withItem(
                  v.key,
                  (i) =>
                      v.locales.fold(i, (x, loc) => x.withIcon(loc, img.id)))),
              child: Text(l.gamesIconAll)),
        OutlinedButton(
            key: ValueKey('game-icon-pick-$locale'),
            onPressed: () => pick([locale]),
            child: Text(l.gamesIconPick)),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: DeskSpace.xs),
        child: Text(text, style: TextStyle(color: color)),
      );
}

/// Miniatura del icono elegido o del que hay en la tienda.
class _GameIcon extends ConsumerWidget {
  const _GameIcon({required this.app, this.image, this.url});
  final LinkedApp app;
  final LibraryImage? image;
  final String? url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const side = DeskSpace.s40;
    final empty = Icon(Icons.emoji_events_outlined,
        color: Theme.of(context).colorScheme.onSurfaceVariant);
    final img = image;
    final u = url;
    return ExcludeSemantics(
      child: SizedBox(
        width: side,
        height: side,
        child: img != null
            ? FutureBuilder<File>(
                future: ref.read(shotLibraryProvider).file(app.id, img),
                builder: (_, s) => s.data == null
                    ? empty
                    : Image.file(s.data!, errorBuilder: (_, __, ___) => empty))
            : u != null
                ? Image.network(u, errorBuilder: (_, __, ___) => empty)
                : empty,
      ),
    );
  }
}

/// Un dato: interruptor, lista o texto.
class _GameFieldRow extends StatelessWidget {
  const _GameFieldRow({
    super.key,
    required this.view,
    required this.field,
    required this.locked,
    required this.problems,
    required this.onChanged,
  });
  final GameView view;
  final GameField field;
  final bool locked;
  final List<GameProblem> problems;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final label = gameFieldLabel(l, field, store: view.store, kind: view.kind);
    final value = view.value(field);
    final help = problems.isNotEmpty
        ? problems.map((p) => l.gamesIssue(p.issue.name, '${p.limit ?? ''}'))
        : [if (locked) l.gamesLocked];
    final options = switch (field) {
      GameField.formatter => kAppleGameFormatters,
      GameField.numberFormat => kGoogleGameFormats,
      GameField.submission => const ['BEST_SCORE', 'MOST_RECENT_SCORE'],
      GameField.sort => const ['desc', 'asc'],
      _ => null,
    };
    final control = switch (field) {
      GameField.hidden ||
      GameField.repeatable ||
      GameField.archived ||
      GameField.incremental ||
      GameField.visible =>
        Semantics(
          label: label,
          child: DeskSwitch(
              value: value == 'true',
              onChanged: locked ? null : (v) => onChanged('$v')),
        ),
      _ when options != null => DeskSelect<String>(
          value: value,
          width: 240,
          options: {
            // Un valor que Store Desk no conoce se enseña tal cual.
            for (final o in {...options, value}) o: l.gamesOption(o),
          },
          onChanged: locked ? null : onChanged),
      _ => SizedBox(
          width: 240,
          child: _ValueField(
              value: value,
              enabled: !locked,
              label: label,
              onChanged: onChanged)),
    };
    return DeskRow(
      title: label,
      subtitle: help.isEmpty ? null : help.join(' · '),
      titleStyle: problems.isEmpty
          ? null
          : TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.error),
      trailing: control,
    );
  }
}

/// Un campo de texto que sigue al valor guardado sin mover el cursor
/// mientras se escribe.
class _ValueField extends StatefulWidget {
  const _ValueField(
      {super.key,
      required this.value,
      required this.onChanged,
      required this.label,
      this.enabled = true,
      this.maxLines = 1,
      this.hint});
  final String value;
  final String label;
  final String? hint;
  final bool enabled;
  final int maxLines;
  final ValueChanged<String> onChanged;

  @override
  State<_ValueField> createState() => _ValueFieldState();
}

class _ValueFieldState extends State<_ValueField> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_ValueField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label,
        child: TextField(
          controller: _text,
          enabled: widget.enabled,
          minLines: 1,
          maxLines: widget.maxLines,
          onChanged: widget.onChanged,
          decoration: InputDecoration(isDense: true, hintText: widget.hint),
        ),
      );
}

/// Un texto de un idioma, con lo que hay en la tienda si ha cambiado.
class _GameTextField extends StatelessWidget {
  const _GameTextField({
    super.key,
    required this.label,
    required this.value,
    required this.stored,
    required this.limit,
    required this.problems,
    required this.onChanged,
  });
  final String label;
  final String value;

  /// Null: el idioma no existe aún en la tienda.
  final String? stored;
  final int? limit;
  final List<GameProblem> problems;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final before = stored;
    final helper = [
      for (final p in problems) l.gamesIssue(p.issue.name, '${p.limit ?? ''}'),
      if (limit != null) '${listingLength(value)}/$limit',
      if (before != null && before != value)
        l.gamesStored(before.isEmpty ? l.listingNoValue : before),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: DeskSpace.md, vertical: DeskSpace.xs),
      child: DeskField(
        label: label,
        helper: helper.isEmpty ? null : helper,
        child: _ValueField(
            value: value, label: label, maxLines: 4, onChanged: onChanged),
      ),
    );
  }
}

/// Cuándo empieza un leaderboard periódico, cuánto dura y cada cuánto se
/// repite. Los tres datos van juntos.
class _GameRecurrenceRow extends StatelessWidget {
  const _GameRecurrenceRow(
      {super.key,
      required this.view,
      required this.problems,
      required this.onChanged});
  final GameView view;
  final List<GameProblem> problems;
  final ValueChanged<Map<GameField, String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String v(GameField f) => view.value(f);
    final rule = v(GameField.recurrenceRule);
    final duration = v(GameField.recurrenceDuration);
    final on = rule.isNotEmpty ||
        duration.isNotEmpty ||
        v(GameField.recurrenceStart).isNotEmpty;
    final parsed = GameRecurrence.parse(rule);
    final length = parseIsoDuration(duration);
    // La unidad más grande que da un número entero.
    final (int, String) amount = length == null
        ? (0, 'days')
        : length.inMinutes % 1440 == 0
            ? (length.inDays, 'days')
            : length.inMinutes % 60 == 0
                ? (length.inHours, 'hours')
                : (length.inMinutes, 'minutes');
    Duration of(int n, String unit) => switch (unit) {
          'days' => Duration(days: n),
          'hours' => Duration(hours: n),
          _ => Duration(minutes: n),
        };
    void setDuration(int n, String unit) => onChanged(
        {GameField.recurrenceDuration: n < 1 ? '' : isoDuration(of(n, unit))});
    Widget number(String key, int value, String label, void Function(int) f) =>
        SizedBox(
          width: 72,
          child: _ValueField(
              key: ValueKey(key),
              value: value < 1 ? '' : '$value',
              label: label,
              onChanged: (x) => f(int.tryParse(x.trim()) ?? 0)),
        );
    final error = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DeskSpace.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeskRow(
            title: l.gamesRecurring,
            subtitle: l.gamesRecurringHelp,
            trailing: Semantics(
              label: l.gamesRecurring,
              child: DeskSwitch(
                key: const ValueKey('game-recurring'),
                value: on,
                onChanged: (x) {
                  final tomorrow = DateTime.now().toUtc();
                  onChanged(x
                      ? {
                          GameField.recurrenceStart: gameDateText(DateTime.utc(
                              tomorrow.year, tomorrow.month, tomorrow.day + 1)),
                          GameField.recurrenceDuration: 'P7D',
                          GameField.recurrenceRule:
                              const GameRecurrence(GameRecurrenceUnit.weekly, 1)
                                  .rule,
                        }
                      : {
                          GameField.recurrenceStart: '',
                          GameField.recurrenceDuration: '',
                          GameField.recurrenceRule: '',
                        });
                },
              ),
            ),
          ),
          if (on) ...[
            DeskRow(
              title: l.gamesField(GameField.recurrenceStart.name),
              trailing: SizedBox(
                width: 240,
                child: _ValueField(
                    value: v(GameField.recurrenceStart),
                    label: l.gamesField(GameField.recurrenceStart.name),
                    hint: '2027-01-01T00:00:00Z',
                    onChanged: (x) =>
                        onChanged({GameField.recurrenceStart: x.trim()})),
              ),
            ),
            DeskRow(
              title: l.gamesField(GameField.recurrenceDuration.name),
              trailing: Wrap(spacing: DeskSpace.xs, children: [
                number(
                    'game-duration',
                    amount.$1,
                    l.gamesField(GameField.recurrenceDuration.name),
                    (n) => setDuration(n, amount.$2)),
                DeskSelect<String>(
                  value: amount.$2,
                  options: {
                    for (final u in const ['minutes', 'hours', 'days'])
                      u: l.gamesOption(u)
                  },
                  onChanged: (u) => setDuration(amount.$1, u),
                ),
              ]),
            ),
            // Una regla que no conocemos se conserva: solo se enseña.
            if (rule.isNotEmpty && parsed == null)
              DeskRow(
                  title: l.gamesField(GameField.recurrenceRule.name),
                  subtitle: rule)
            else
              DeskRow(
                title: l.gamesField(GameField.recurrenceRule.name),
                trailing: Wrap(spacing: DeskSpace.xs, children: [
                  number(
                      'game-every',
                      parsed?.interval ?? 0,
                      l.gamesField(GameField.recurrenceRule.name),
                      (n) => onChanged({
                            GameField.recurrenceRule: n < 1
                                ? ''
                                : GameRecurrence(
                                        parsed?.unit ??
                                            GameRecurrenceUnit.weekly,
                                        n)
                                    .rule
                          })),
                  DeskSelect<GameRecurrenceUnit>(
                    value: parsed?.unit ?? GameRecurrenceUnit.weekly,
                    options: {
                      for (final u in GameRecurrenceUnit.values)
                        u: l.gamesOption(u.name)
                    },
                    onChanged: (u) => onChanged({
                      GameField.recurrenceRule:
                          GameRecurrence(u, parsed?.interval ?? 1).rule
                    }),
                  ),
                ]),
              ),
            for (final p in problems)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md),
                child:
                    Text(gameProblemText(l, p), style: TextStyle(color: error)),
              ),
          ],
        ],
      ),
    );
  }
}

/// `2027-01-01T00:00:00Z`, sin milisegundos.
String gameDateText(DateTime d) =>
    '${d.toUtc().toIso8601String().split('.').first}Z';

class _AddLocale extends StatefulWidget {
  const _AddLocale({super.key, required this.options, required this.onAdd});
  final List<String> options;
  final ValueChanged<String> onAdd;

  @override
  State<_AddLocale> createState() => _AddLocaleState();
}

class _AddLocaleState extends State<_AddLocale> {
  String? _pick;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (widget.options.isEmpty) return const SizedBox.shrink();
    final value = widget.options.contains(_pick)
        ? _pick!
        : widget.options.contains('en-US')
            ? 'en-US'
            : widget.options.first;
    return Wrap(
      spacing: DeskSpace.xs,
      runSpacing: DeskSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DeskSelect<String>(
          width: 260,
          value: value,
          options: {
            for (final o in widget.options) o: '${localeName(context, o)} · $o'
          },
          onChanged: (v) => setState(() => _pick = v),
        ),
        OutlinedButton.icon(
          key: const ValueKey('game-add-locale'),
          onPressed: () => widget.onAdd(value),
          icon: const Icon(Icons.add, size: DeskSize.smallIcon),
          label: Text(l.gamesAddLocale),
        ),
      ],
    );
  }
}
