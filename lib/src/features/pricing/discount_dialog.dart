import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/store_theme.dart';
import '../../core/core_text.dart';
import '../../core/discount_engine.dart';
import '../../data/api_exception.dart';
import '../../data/google/play_client.dart';
import '../../domain/discount_apply.dart';
import '../../domain/discount_service.dart';
import '../../domain/models.dart';
import '../../domain/pricing_service.dart';
import '../../providers.dart';
import '../../l10n.dart';
import '../../design_system/desk_layout.dart';

/// Reloj de la pantalla de descuentos (los tests lo sustituyen).
final discountClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

// ------------------------------------------------------------ Utilidades

const _monthsEs = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic'
];
const _monthsEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];

bool _spanish(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'es';

DateTime? _parseDay(String? ymd) {
  if (ymd == null) return null;
  final d = DateTime.tryParse(ymd);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

/// «1–8 dic 2026», «28 nov – 3 dic 2026», «desde 1 dic 2026».
String formatPeriod(BuildContext context, String start, String? end) {
  final l = context.l10n;
  final months = _spanish(context) ? _monthsEs : _monthsEn;
  String short(DateTime d, bool year) =>
      '${d.day} ${months[d.month - 1]}${year ? ' ${d.year}' : ''}';
  final s = _parseDay(start);
  final e = _parseDay(end);
  if (s == null) return e == null ? '—' : l.periodUntil(short(e, true));
  if (e == null) return l.periodFrom(short(s, true));
  if (s.year == e.year && s.month == e.month) {
    return s.day == e.day
        ? short(s, true)
        : '${s.day}–${e.day} ${months[e.month - 1]} ${e.year}';
  }
  if (s.year == e.year) {
    return '${short(s, false)} – ${short(e, true)}';
  }
  return '${short(s, true)} – ${short(e, true)}';
}

String _ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A day for the discount fields: `01/12/2026` in Spanish; in English the
/// month is spelled out (`1 Dec 2026`), because 01/12 reads differently in
/// the US and in the UK.
String _day(BuildContext context, DateTime d) => _spanish(context)
    ? '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}'
    : '${d.day} ${_monthsEn[d.month - 1]} ${d.year}';

/// Suma días de calendario (no 24 h: un cambio de hora local los desfasaría).
DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Marker in `_storeErrors` for a missing Google regions version.
const _missingRegions = '\u0000missing-regions';

String _pct(double x, {required bool comma}) {
  final r = x.roundToDouble();
  final s = (x - r).abs() < 0.05 ? r.toStringAsFixed(0) : x.toStringAsFixed(1);
  return comma ? s.replaceAll('.', ',') : s;
}

String productLabel(StoreProduct p) => p.name.isEmpty ? p.productId : p.name;

/// Motivo por el que la tienda del producto no admite un descuento nuevo, o null.
String? storeBlockReason(
    AppLocalizations l, StoreProduct p, List<Discount> existing) {
  final u = unsupportedText(p);
  if (u != null) return coreText(l, u);
  if (p.store == Store.apple && p.state != 'APPROVED') {
    return l.appleIapNotApproved;
  }
  if (hasBlockingDiscount(existing)) {
    return l.discountAlreadyRunning;
  }
  return null;
}

String draftErrorText(AppLocalizations l, DraftError e) => switch (e) {
      DraftError.percentOutOfRange => l.draftPercentOutOfRange,
      DraftError.endBeforeStart => l.draftEndBeforeStart,
      DraftError.startInPast => l.draftStartInPast(l.pacificTimeZone),
      DraftError.tooLong => l.draftTooLong,
      DraftError.startTooFar => l.draftStartTooFar,
      DraftError.alreadyHasDiscount => l.draftAlreadyHasDiscount,
      DraftError.startTooSoon => l.draftStartTooSoon,
    };

// ------------------------------------------------------ Envío (un solo sitio)

/// Resultado de una operación de descuento: una línea por tienda y, si falló
/// guardar o borrar el registro local de Apple o apuntar el historial, el aviso.
class DiscountOutcome {
  final List<DiscountSendResult> results;
  final CoreText? recordError;

  /// Fallo al apuntar el historial (las tiendas ya habían respondido).
  final String? historyError;
  const DiscountOutcome(this.results, {this.recordError, this.historyError});

  DiscountOutcome withHistoryError(String error) =>
      DiscountOutcome(results, recordError: recordError, historyError: error);
}

/// Único punto que llama a `applyDiscountCreate`.
Future<DiscountOutcome> sendDiscountCreate(
  AppLocalizations l,
  WidgetRef ref,
  DiscountCreatePlan plan,
  Map<Store, DiscountTarget> targets,
  String? googlePackage,
) async {
  final notifier = ref.read(localDataProvider.notifier);
  final asc = ref.read(ascClientProvider);
  final play = ref.read(playClientProvider);
  final now = ref.read(discountClockProvider);
  final apple = targets[Store.apple];
  final google = targets[Store.google];
  final googleUpsert = plan.plans[Store.google]?.writes.first.request;
  Future<void> checkGoogle(
      PlayClient client, DiscountTarget target, String pkg) async {
    final List<GoogleOffer> offers;
    try {
      offers = await client.listOffers(pkg, target.product);
    } catch (e) {
      throw ApiException(0, l.googleOffersCheckFailed(errorText(l, e)));
    }
    final existing = readDiscounts(
      product: target.product,
      data: target.data!,
      records: const [],
      offers: offers,
      nowUtc: now().toUtc(),
    );
    if (offers.any((offer) => offer.offerId == plan.googleOfferId) ||
        hasBlockingDiscount(existing)) {
      throw ApiException(0, l.googleOffersChanged);
    }
  }

  final o = await applyDiscountCreate(
      plan,
      {
        if (asc != null && apple != null)
          Store.apple: (request) => asc.send(request,
              beforeWrite: () =>
                  asc.ensureIapScheduleUnchanged(apple.product, apple.data!)),
        if (play != null && google != null && googlePackage != null)
          Store.google: (request) => play.send(request,
              beforeWrite: identical(request, googleUpsert)
                  ? () => checkGoogle(play, google, googlePackage)
                  : null),
      },
      record: notifier.addAppleDiscount);
  return DiscountOutcome(o.results, recordError: o.recordErrorText);
}

/// Único punto que llama a `applyDiscountRemove`.
Future<DiscountOutcome> sendDiscountRemove(WidgetRef ref, WritePlan plan,
    Discount d, StoreProduct product, ProductPricingData reviewed) async {
  final notifier = ref.read(localDataProvider.notifier);
  final asc = ref.read(ascClientProvider);
  final play = ref.read(playClientProvider);
  final o = await applyDiscountRemove({
    plan.store: plan
  }, {
    if (asc != null)
      Store.apple: (request) => asc.send(request,
          beforeWrite: () => asc.ensureIapScheduleUnchanged(product, reviewed)),
    if (play != null) Store.google: play.send,
  }, appleRecord: d.appleRecord, forget: notifier.forgetAppleDiscount);
  return DiscountOutcome(o.results, recordError: o.recordErrorText);
}

/// Apunta en el historial una entrada por tienda. Nunca lanza: las tiendas ya
/// respondieron y el resultado debe verse siempre; si guardar falla, el fallo
/// vuelve dentro del resultado devuelto (`historyError`).
Future<DiscountOutcome> recordDiscountHistory(
  AppLocalizations l,
  WidgetRef ref, {
  required LinkedApp app,
  required Map<Store, StoreProduct> products,
  required String action,
  required int? percent,
  required String? startDay,
  required String? endDay,
  required DiscountOutcome outcome,
  String? offerId,
}) async {
  final errors = <String>[];
  for (final r in outcome.results) {
    final p = products[r.store];
    if (p == null) continue;
    try {
      await ref
          .read(localDataProvider.notifier)
          .addHistory(discountHistoryEntry(
            app: app,
            product: p,
            action: action,
            percent: percent,
            startDay: startDay,
            endDay: endDay,
            result: r,
            offerId: offerId,
            now: ref.read(discountClockProvider)(),
          ));
    } catch (e) {
      errors.add('$e');
    }
  }
  return errors.isEmpty
      ? outcome
      : outcome.withHistoryError(l.historySaveError(errors.join('; ')));
}

// -------------------------------------------------------- Diálogos comunes

/// Confirmación previa a una escritura: lista de lo que va a pasar.
Future<bool> confirmChanges(
  BuildContext context, {
  required String title,
  required List<String> lines,
  required String confirmLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final l in lines)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(l)),
              ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  return ok == true;
}

/// Muestra un diálogo de progreso mientras dura [job].
Future<T> withProgress<T>(
    BuildContext context, String message, Future<T> Function() job) async {
  final nav = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 16),
          Flexible(child: Text(message)),
        ]),
      ),
    ),
  );
  try {
    return await job();
  } finally {
    nav.pop();
  }
}

/// Resultado por tienda, con el mensaje de la tienda tal cual si falló.
Future<void> showDiscountOutcome(
    BuildContext context, String title, DiscountOutcome outcome) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in outcome.results)
                    ListTile(
                      dense: true,
                      leading: Icon(
                          r.ok ? Icons.check_circle_outline : Icons.error,
                          color: r.ok ? null : cs.error),
                      title: Text(r.ok
                          ? context.l10n
                              .outcomeDone(r.store.label, r.sent, r.total)
                          : context.l10n
                              .outcomeError(r.store.label, r.sent, r.total)),
                      subtitle: r.errorText == null
                          ? null
                          : SelectableText(coreText(context.l10n, r.errorText!),
                              style: TextStyle(color: cs.error)),
                    ),
                  if (outcome.recordError != null)
                    ListTile(
                      dense: true,
                      leading:
                          Icon(Icons.warning_amber_rounded, color: cs.error),
                      title: Text(context.l10n.localRecordWarning),
                      subtitle: SelectableText(
                          coreText(context.l10n, outcome.recordError!)),
                    ),
                  if (outcome.historyError != null)
                    ListTile(
                      dense: true,
                      leading:
                          Icon(Icons.warning_amber_rounded, color: cs.error),
                      title: Text(context.l10n.historyWarning),
                      subtitle: SelectableText(outcome.historyError!),
                    ),
                ]),
          ),
        ),
        actions: [
          FilledButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.l10n.close)),
        ],
      );
    },
  );
}

// ------------------------------------------------------------ Objetivos

/// Un producto de una tienda candidato a recibir el descuento.
class DiscountTarget {
  final StoreProduct product;
  final ProductPricingData? data;
  final List<GoogleOffer> offers;
  final List<Discount> existing;

  /// Motivo por el que no se puede usar; null si sí.
  final String? unavailable;
  const DiscountTarget({
    required this.product,
    this.data,
    this.offers = const [],
    this.existing = const [],
    this.unavailable,
  });
  bool get usable => data != null && unavailable == null;
  Store get store => product.store;
}

Future<DiscountTarget> loadDiscountTarget(
    AppLocalizations l, WidgetRef ref, LinkedApp app, StoreProduct p) async {
  try {
    final ProductPricingData data;
    var offers = const <GoogleOffer>[];
    if (p.store == Store.apple) {
      final asc = ref.read(ascClientProvider);
      if (asc == null) {
        return DiscountTarget(product: p, unavailable: l.missingAppleKey);
      }
      data = await asc.loadPricing(p);
    } else {
      final play = ref.read(playClientProvider);
      final pkg = app.googlePackage;
      if (play == null || pkg == null || pkg.isEmpty) {
        return DiscountTarget(
            product: p, unavailable: l.missingGoogleServiceAccount);
      }
      data = await play.loadPricing(pkg, p);
      offers = await play.listOffers(pkg, p);
    }
    final records =
        ref.read(localDataProvider).valueOrNull?.appleDiscounts ?? const [];
    final existing = readDiscounts(
        product: p,
        data: data,
        records: records,
        offers: offers,
        nowUtc: ref.read(discountClockProvider)().toUtc());
    return DiscountTarget(
        product: p,
        data: data,
        offers: offers,
        existing: existing,
        unavailable: storeBlockReason(l, p, existing));
  } catch (e) {
    return DiscountTarget(
        product: p,
        unavailable: l.storeReadError(p.store.label, errorText(l, e)));
  }
}

/// Abre «Nuevo descuento». Devuelve true si se escribió algo (hay que recargar).
Future<bool> showNewDiscountDialog(
  BuildContext context, {
  required LinkedApp app,
  required DiscountTarget current,
  DateTime? initialStart,
  DateTime? initialEnd,
  int initialPercent = 30,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (_) => NewDiscountDialog(
      app: app,
      current: current,
      initialStart: initialStart,
      initialEnd: initialEnd,
      initialPercent: initialPercent,
    ),
  );
  return r == true;
}

// ------------------------------------------------------- Nuevo descuento

class NewDiscountDialog extends ConsumerStatefulWidget {
  const NewDiscountDialog({
    super.key,
    required this.app,
    required this.current,
    this.initialStart,
    this.initialEnd,
    this.initialPercent = 30,
  });
  final LinkedApp app;
  final DiscountTarget current;
  final DateTime? initialStart;
  final DateTime? initialEnd;
  final int initialPercent;
  @override
  ConsumerState<NewDiscountDialog> createState() => _NewDiscountState();
}

class _NewDiscountState extends ConsumerState<NewDiscountDialog> {
  late final TextEditingController _percent;
  late DateTime _start;
  late DateTime _end;
  DiscountTarget? _other;
  bool _otherLoading = false;

  /// Productos de la otra tienda con el mismo identificador. Google lista uno
  /// por opción de compra; Apple, uno.
  List<StoreProduct> _otherOptions = const [];
  final Map<String, DiscountTarget> _otherTargets = {};
  final Set<Store> _selected = {};
  bool _busy = false;
  String? _otherWanted;

  /// Aviso tras revalidar con la hora de ahora (el plan cambió o dejó de valer).
  String? _notice;

  // Resultado de la validación (se recalcula al cambiar algo).
  Map<Store, DiscountCreatePlan> _plans = {};
  Set<DraftError> _draftErrors = {};

  /// Per store: a [CoreText], an error, a plain message or [_missingRegions].
  Map<Store, Object> _storeErrors = {};
  DiscountCreatePlan? _merged;

  DateTime get _now => ref.read(discountClockProvider)();
  DateTime get _today => DiscountEngine.todayInDiscountZone(_now.toUtc());

  @override
  void initState() {
    super.initState();
    final today = _today;
    _start = widget.initialStart ?? _addDays(today, 1);
    _end = widget.initialEnd ?? _addDays(_start, 7);
    _percent = TextEditingController(text: '${widget.initialPercent}');
    if (widget.current.usable) _selected.add(widget.current.store);
    _findOther();
    _recalc();
  }

  @override
  void dispose() {
    _percent.dispose();
    super.dispose();
  }

  StoreProduct get _p => widget.current.product;

  Future<void> _findOther() async {
    if (_p.kind != ProductKind.iap) return;
    List<StoreProduct> all;
    try {
      all = (await ref.read(productsProvider.future)).products;
    } catch (_) {
      return; // la lista de productos ya muestra su propio error
    }
    if (!mounted) return;
    final options = [
      for (final x in all)
        if (x.store != _p.store &&
            x.kind == ProductKind.iap &&
            x.productId == _p.productId)
          x
    ];
    if (options.isEmpty) return;
    _otherOptions = options;
    await _loadOther(options.first);
  }

  /// Lee (una vez) la opción elegida de la otra tienda y la deja como objetivo.
  Future<void> _loadOther(StoreProduct option) async {
    _otherWanted = option.key;
    setState(() => _otherLoading = true);
    final t = _otherTargets[option.key] ??
        await loadDiscountTarget(context.l10n, ref, widget.app, option);
    if (!mounted) return;
    _otherTargets[option.key] = t;
    if (_otherWanted != option.key) return; // llegó tarde: se eligió otra
    setState(() {
      _other = t;
      _otherLoading = false;
      _recalc();
    });
  }

  List<DiscountTarget> get _targets => [
        widget.current,
        if (_other != null) _other!,
      ];

  int? get _percentValue => int.tryParse(_percent.text.trim());

  /// Construye los planes con los mismos datos que usará Aplicar.
  void _recalc() {
    _plans = {};
    _draftErrors = {};
    _storeErrors = {};
    _merged = null;
    _notice = null;
    final pct = _percentValue;
    if (pct == null) _draftErrors.add(DraftError.percentOutOfRange);
    final draft =
        DiscountDraft(percent: pct ?? 0, startDay: _start, endDay: _end);
    final nowUtc = _now.toUtc();
    final local = ref.read(localDataProvider).valueOrNull;
    for (final t in _targets) {
      if (!_selected.contains(t.store) || !t.usable) continue;
      if (pct == null) continue;
      final String? regions = t.store == Store.google
          ? (t.data!.googleRegionsVersion ?? local?.googleRegionsVersion)
          : null;
      if (t.store == Store.google && (regions == null || regions.isEmpty)) {
        // Translated in build: this also runs from initState.
        _storeErrors[t.store] = _missingRegions;
        continue;
      }
      try {
        _plans[t.store] = buildCreate(
          product: t.product,
          data: t.data!,
          draft: draft,
          existing: t.existing,
          offers: t.offers,
          regionsVersion: regions ?? '',
          nowUtc: nowUtc,
          googlePackage: widget.app.googlePackage,
        );
      } on DiscountDraftException catch (e) {
        _draftErrors.addAll(e.errors);
      } on CoreStateError catch (e) {
        _storeErrors[t.store] = e.text;
      } on StateError catch (e) {
        _storeErrors[t.store] = e.message;
      } catch (e) {
        _storeErrors[t.store] = e;
      }
    }
    if (_plans.isNotEmpty && _draftErrors.isEmpty && _storeErrors.isEmpty) {
      _merged = DiscountCreatePlan(
        plans: {for (final e in _plans.entries) ...e.value.plans},
        appleRecord: _plans[Store.apple]?.appleRecord,
        googleOfferId: _plans[Store.google]?.googleOfferId,
        rows: {for (final e in _plans.entries) ...e.value.rows},
      );
    }
  }

  bool get _valid => _merged != null && !_busy && !_otherLoading;

  /// Opción de compra de Google que recibirá el descuento, si Google va.
  String? get _googleOption {
    if (!_plans.containsKey(Store.google)) return null;
    for (final t in _targets) {
      if (t.store == Store.google) return t.product.googleSubId;
    }
    return null;
  }

  static String _signature(DiscountCreatePlan p) => [
        for (final s in Store.values)
          if (p.plans[s] != null) '${s.name}\n${p.plans[s]!.toText()}'
      ].join('\n--\n');

  /// Recalcula con el reloj de ahora. Solo devuelve true si el plan sigue
  /// siendo válido y es el mismo que enseñaba la pantalla ([shown]); si no,
  /// la pantalla pasa a mostrar el estado nuevo y no se envía nada.
  bool _revalidate(String shown) {
    setState(_recalc);
    final fresh = _merged;
    if (fresh == null) {
      setState(() => _notice = context.l10n.revalidateInvalid);
      return false;
    }
    if (_signature(fresh) != shown) {
      setState(() => _notice = context.l10n.revalidateChanged);
      return false;
    }
    return true;
  }

  void _change(VoidCallback f) => setState(() {
        f();
        _recalc();
      });

  Future<void> _pickDay(bool start) async {
    final today = _today;
    final initial = (start ? _start : _end);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: DateTime(today.year + 3, 12, 31),
      helpText:
          start ? context.l10n.discountFirstDay : context.l10n.lastDayIncluded,
    );
    if (picked == null || !mounted) return;
    _change(() => start ? _start = picked : _end = picked);
  }

  Map<Store, StoreProduct> get _products =>
      {for (final t in _targets) t.store: t.product};

  List<Store> get _chosen => [
        for (final s in Store.values)
          if (_plans.containsKey(s)) s
      ];

  Future<void> _simulate() async {
    final plan = _merged!;
    final parts = <String>[];
    var count = 0;
    for (final s in _chosen) {
      final wp = plan.plans[s]!;
      count += wp.writes.length;
      parts.add(
          '— ${s.label} —\n${wp.toText(text: (t) => coreText(context.l10n, t), country: (r) => countryName(context, r.iso2))}');
    }
    final text = parts.join('\n\n');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.discountSimulationTitle(
            context.l10n.requestCount(count),
            context.l10n.storeCount(_chosen.length))),
        content: SizedBox(
          width: 720,
          height: 480,
          child: ListView(children: [
            Text(context.l10n.simulationNothingSent),
            const SizedBox(height: 12),
            SelectableText(text, style: DeskType.technical),
          ]),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(ctx.l10n.requestsCopied)));
              }
            },
            icon: const Icon(Icons.copy),
            label: Text(context.l10n.copy),
          ),
          FilledButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.l10n.close)),
        ],
      ),
    );
  }

  Future<void> _apply() async {
    final first = _merged;
    if (first == null || _busy) return;
    final shown = _signature(first);
    // Primera revalidación, antes de pedir confirmación.
    if (!_revalidate(shown)) return;
    final plan = _merged!;
    final pct = _percentValue!;
    final targets = {for (final target in _targets) target.store: target};
    final option = _googleOption;
    final flagged = [
      for (final s in _chosen)
        (plan.rows[s] ?? const []).where((r) => r.flagged).length
    ].fold<int>(0, (a, b) => a + b);
    final l = context.l10n;
    final lines = <String>[
      l.productOfApp(productLabel(_p), _p.productId, widget.app.name),
      l.discountPercentLine('$pct'),
      l.discountDaysLine(
          _day(context, _start), _day(context, _end), l.pacificTimeZone),
      for (final s in _chosen)
        s == Store.google && option != null
            ? l.storeCountriesWithOption(
                s.label, (plan.rows[s] ?? const []).length, option)
            : l.storeCountries(s.label, (plan.rows[s] ?? const []).length),
      if (flagged > 0) l.flaggedRowsLine(flagged),
      l.storesWrittenSeparately,
    ];
    final ok = await confirmChanges(context,
        title: l.applyDiscountTitle(_chosen.length),
        lines: lines,
        confirmLabel: l.apply);
    if (!ok || !mounted || _busy) return;
    // Segunda revalidación, justo antes de enviar: lo que se envía es la
    // instancia que acaba de validarse (la misma que enseña Simular).
    if (!_revalidate(shown)) return;
    final sendPlan = _merged!;
    setState(() => _busy = true);
    try {
      var outcome = await withProgress(
          context,
          l.applyingDiscount,
          () => sendDiscountCreate(
              l, ref, sendPlan, targets, widget.app.googlePackage));
      // Nunca lanza: un fallo del historial viaja dentro del resultado.
      outcome = await recordDiscountHistory(l, ref,
          app: widget.app,
          products: _products,
          action: 'create',
          percent: pct,
          startDay: _ymd(_start),
          endDay: _ymd(_end),
          outcome: outcome);
      if (!mounted) return;
      await showDiscountOutcome(context, l.discountOutcome, outcome);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    // Tras cualquier intento, incluido un resultado incierto, se descarta
    // el plan y se recarga el panel antes de dejar crear otro.
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final errorStyle = TextStyle(color: cs.error);
    final rows = <(Store, DiscountRow)>[
      for (final s in _chosen)
        for (final r in _plans[s]!.rows[s] ?? const <DiscountRow>[]) (s, r)
    ];
    final flagged = rows.where((r) => r.$2.flagged).length;
    final n = _selected.length;
    final l = context.l10n;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(l.newDiscountTitle(productLabel(_p))),
        content: SizedBox(
          width: 860,
          height: 560,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(
                spacing: 16,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  SizedBox(
                    width: 120,
                    child: DeskField(
                      label: l.discountPercentLabel,
                      child: TextField(
                        controller: _percent,
                        autofocus: true,
                        style: DeskType.numeric,
                        decoration: const InputDecoration(suffixText: '%'),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        onChanged: (_) => setState(_recalc),
                        onSubmitted: (_) {
                          if (_valid) _apply();
                        },
                      ),
                    ),
                  ),
                  _DayField(
                      label: l.firstDay,
                      value: _start,
                      onTap: () => _pickDay(true)),
                  _DayField(
                      label: l.lastDayIncluded,
                      value: _end,
                      onTap: () => _pickDay(false)),
                  Padding(
                    padding: const EdgeInsets.only(bottom: DeskSpace.xs),
                    child: Tooltip(
                      message: l.timeZoneHelp,
                      child: Text(l.timeZone(l.pacificTimeZone),
                          style: theme.textTheme.bodySmall),
                    ),
                  ),
                ]),
            const SizedBox(height: DeskSpace.lg),
            Text(l.stores, style: theme.textTheme.titleSmall),
            const SizedBox(height: DeskSpace.xxs),
            Wrap(spacing: 24, runSpacing: 4, children: [
              for (final t in _targets) _storeChoice(t),
              if (_otherLoading)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(l.readingOtherStore),
                ),
            ]),
            const SizedBox(height: 8),
            for (final e in DraftError.values)
              if (_draftErrors.contains(e))
                Text(draftErrorText(l, e), style: errorStyle),
            for (final e in _storeErrors.entries)
              Text(
                  '${e.key.label}: ${e.value == _missingRegions ? l.missingRegionsVersion : errorText(l, e.value)}',
                  style: errorStyle),
            if (_selected.isEmpty)
              Text(l.chooseAtLeastOneStore, style: errorStyle),
            if (_notice != null) Text(_notice!, style: errorStyle),
            const SizedBox(height: 8),
            if (rows.isNotEmpty) ...[
              Text(l.previewSummary(rows.length, flagged),
                  style: theme.textTheme.bodySmall),
              if (_googleOption != null)
                Text(l.googlePurchaseOption(_googleOption!),
                    style: theme.textTheme.bodySmall),
              const SizedBox(height: DeskSpace.xs),
              Expanded(
                child: DeskListBox(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _PreviewHeader(),
                        Expanded(
                          child: ListView.builder(
                            itemCount: rows.length,
                            itemExtent: 34,
                            itemBuilder: (_, i) =>
                                _PreviewRow(store: rows[i].$1, row: rows[i].$2),
                          ),
                        ),
                      ]),
                ),
              ),
            ] else
              const Spacer(),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context, false),
              child: Text(l.cancel)),
          OutlinedButton.icon(
              onPressed: _valid ? _simulate : null,
              icon: const Icon(Icons.preview_outlined),
              label: Text(l.simulate)),
          FilledButton.icon(
              onPressed: _valid ? _apply : null,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(n == 0 ? l.apply : l.applyInStores(n))),
        ],
      ),
    );
  }

  Widget _storeChoice(DiscountTarget t) {
    final theme = Theme.of(context);
    final on = _selected.contains(t.store);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Checkbox(
        value: on,
        onChanged: t.usable && !_busy
            ? (v) => _change(() =>
                v == true ? _selected.add(t.store) : _selected.remove(t.store))
            : null,
      ),
      Text(t.store.label),
      if (t.store == Store.google &&
          identical(t, _other) &&
          _otherOptions.length > 1)
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(context.l10n.purchaseOption,
                style: const TextStyle(fontSize: 13)),
            const SizedBox(width: DeskSpace.xs),
            DeskSelect<String>(
              key: const ValueKey('purchase-option'),
              width: 200,
              value: t.product.key,
              options: {
                for (final o in _otherOptions)
                  o.key: o.googleSubId ?? o.productId,
              },
              onChanged: _busy || _otherLoading
                  ? null
                  : (k) {
                      final o =
                          _otherOptions.where((x) => x.key == k).firstOrNull;
                      if (o != null && o.key != t.product.key) {
                        _loadOther(o);
                      }
                    },
            ),
          ]),
        ),
      if (t.unavailable != null)
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text('(${t.unavailable})',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error)),
          ),
        ),
    ]);
  }
}

class _DayField extends StatelessWidget {
  const _DayField(
      {required this.label, required this.value, required this.onTap});
  final String label;
  final DateTime value;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        child: DeskField(
          label: label,
          child: DeskPickerField(
            text: _day(context, value),
            icon: Icons.calendar_today,
            onTap: onTap,
          ),
        ),
      );
}

class _PreviewHeader extends StatelessWidget {
  const _PreviewHeader();
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).textTheme.labelMedium;
    final l = context.l10n;
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      padding: const EdgeInsets.symmetric(
          horizontal: DeskSpace.md, vertical: DeskSpace.xs),
      child: Row(children: [
        Expanded(flex: 4, child: Text(l.country, style: s)),
        Expanded(
            flex: 3,
            child: Text(l.regularPrice, style: s, textAlign: TextAlign.right)),
        Expanded(
            flex: 3,
            child:
                Text(l.discountedPrice, style: s, textAlign: TextAlign.right)),
        Expanded(
            flex: 2,
            child: Text(l.realPercent, style: s, textAlign: TextAlign.right)),
        Expanded(flex: 2, child: Text('  ${l.store}', style: s)),
      ]),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.store, required this.row});
  final Store store;
  final DiscountRow row;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ns = theme.textTheme.bodyMedium
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final r = row;
    final name = countryName(context, r.iso2);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md),
        decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(
                    color: theme.dividerColor.withValues(alpha: .7)))),
        child: Row(children: [
          Expanded(
            flex: 4,
            child: Row(children: [
              Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
              if (r.flagged)
                Tooltip(
                  message: r.atMinimum
                      ? context.l10n.storeMinimumPrice
                      : context.l10n.outsideFivePoints,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text('⚠',
                        style: TextStyle(color: theme.colorScheme.error)),
                  ),
                ),
            ]),
          ),
          Expanded(
              flex: 3,
              child: Text(
                  money(context.l10n, r.normal.amount, r.normal.currency,
                      decimals: r.normal.decimals),
                  style: ns,
                  textAlign: TextAlign.right)),
          Expanded(
              flex: 3,
              child: Text(
                  money(
                      context.l10n, r.discounted.amount, r.discounted.currency,
                      decimals: r.discounted.decimals),
                  style: ns?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary),
                  textAlign: TextAlign.right)),
          Expanded(
              flex: 2,
              child: Text('−${_pct(r.realPercent, comma: _spanish(context))} %',
                  style: ns, textAlign: TextAlign.right)),
          Expanded(flex: 2, child: Text('  ${store.label}')),
        ]));
  }
}
