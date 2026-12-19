import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';

// La poda vive en el núcleo; se reexporta para quien ya la importaba de aquí.
export 'package:store_desk_core/store_desk_core.dart' show pruneUnchanged;

// ----------------------------------------------------------------- Puros

String listingFieldLabel(AppLocalizations l, ListingField f) => switch (f) {
      ListingField.appleName => l.listingFieldAppleName,
      ListingField.appleSubtitle => l.listingFieldAppleSubtitle,
      ListingField.appleDescription => l.listingFieldAppleDescription,
      ListingField.appleKeywords => l.listingFieldAppleKeywords,
      ListingField.applePromotionalText => l.listingFieldApplePromotionalText,
      ListingField.appleWhatsNew => l.listingFieldAppleWhatsNew,
      ListingField.applePrivacyPolicyUrl => l.listingFieldApplePrivacyUrl,
      ListingField.appleSupportUrl => l.listingFieldAppleSupportUrl,
      ListingField.googleTitle => l.listingFieldGoogleTitle,
      ListingField.googleShortDescription =>
        l.listingFieldGoogleShortDescription,
      ListingField.googleFullDescription => l.listingFieldGoogleFullDescription,
      ListingField.microsoftDescription => l.listingFieldMicrosoftDescription,
      ListingField.microsoftShortDescription =>
        l.listingFieldMicrosoftShortDescription,
      ListingField.microsoftFeatures => l.listingFieldMicrosoftFeatures,
      ListingField.microsoftKeywords => l.listingFieldMicrosoftKeywords,
      ListingField.microsoftReleaseNotes => l.listingFieldMicrosoftReleaseNotes,
    };

String _fieldByName(AppLocalizations l, String name) {
  for (final f in ListingField.values) {
    if (f.name == name) return listingFieldLabel(l, f);
  }
  return name;
}

/// Motivo de omisión (token estable en inglés) en el idioma de la pantalla.
/// Lo que no se conoce se devuelve tal cual: nunca se traga.
String listingReasonText(AppLocalizations l, String reason) {
  final i = reason.indexOf(':');
  final code = (i < 0 ? reason : reason.substring(0, i)).trim();
  final detail = i < 0 ? '' : reason.substring(i + 1).trim();
  return switch (code) {
    'noAppleApp' => l.listingReasonNoAppleApp,
    'noAppleReading' => l.listingReasonNoAppleReading,
    'noGoogleApp' => l.listingReasonNoGoogleApp,
    'noGoogleReading' => l.listingReasonNoGoogleReading,
    'noMicrosoftApp' => l.listingReasonNoMicrosoftApp,
    'noMicrosoftReading' => l.listingReasonNoMicrosoftReading,
    'microsoftNotPublished' => l.listingReasonMicrosoftNotPublished,
    'microsoftSubmissionBusy' => l.listingReasonMicrosoftBusy(detail),
    'tooManyLines' => l.listingTooManyLines(detail),
    'lineTooLong' => l.listingLineTooLong(detail),
    'tooManyWords' => l.listingTooManyWords(detail),
    'unknownLocale' => l.listingReasonUnknownLocale,
    'noLocalizationId' => l.listingReasonNoLocalizationId,
    'platformMismatch' => l.listingReasonPlatformMismatch(detail),
    'locked' => switch (detail) {
        'appInfo' => l.listingReasonLockedInfo,
        'version' => l.listingReasonLockedVersion,
        _ => l.listingReasonLocked,
      },
    'newLocaleIncomplete' => l.listingReasonNewLocaleIncomplete(
        detail.split(',').map((f) => _fieldByName(l, f.trim())).join(', ')),
    'newLocaleNoTarget' => l.listingReasonNewLocaleNoTarget,
    'overLimit' => l.listingOverLimit(detail),
    'missingRequired' => l.listingMissingRequired(_fieldByName(l, detail)),
    'unresolvedPlaceholder' => l.listingReasonUnresolvedPlaceholder,
    'createVersionFailed' => l.listingReasonCreateVersionFailed,
    'rereadFailed' => l.listingReasonRereadFailed(detail),
    'noEditableInfo' => l.listingReasonNoEditableInfo,
    'targetChanged' => l.listingReasonTargetChanged,
    'storeChanged' => l.listingReasonStoreChanged,
    'localeInfoNotCreated' => l.listingReasonLocaleInfoNotCreated,
    'googleEditFailed' => l.listingReasonGoogleEditFailed,
    'editDiscarded' => l.listingReasonEditDiscarded,
    'commitOutcomeUnknown' => l.listingReasonCommitOutcomeUnknown,
    _ => reason,
  };
}

// ------------------------------------------------------------------ Plan

/// Un plan listo para mostrar: el de `planListingChanges` + `reconcile` y las
/// celdas que no entran porque falta un obligatorio sin que nadie lo haya
/// escrito (un idioma nuevo sin ediciones no pasa por el plan).
class ListingComputed {
  ListingComputed({
    required this.plan,
    required this.draft,
    this.missing = const [],
    this.appleError,
    this.googleError,
    this.microsoftError,
  });
  final ListingPlan plan;

  /// Borrador con el que se calculó (ya sin lo que iguala a la tienda).
  final ListingDraft draft;
  final List<ListingSkip> missing;
  final Object? appleError;
  final Object? googleError;
  final Object? microsoftError;

  List<ListingSkip> get skipped => [...plan.skipped, ...missing];
  bool get hasSteps => plan.steps.isNotEmpty;
}

ListingComputed computeListingPlan(
  LinkedApp app, {
  required ListingDraft draft,
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
  Object? appleError,
  Object? googleError,
  Object? microsoftError,
}) {
  final preview = previewListingPlan(
      requests: kListingRequests,
      app,
      apple: apple,
      google: google,
      microsoft: microsoft,
      draft: draft);
  return ListingComputed(
    plan: preview.plan,
    draft: preview.draft,
    missing: preview.missing,
    appleError: appleError,
    googleError: googleError,
    microsoftError: microsoftError,
  );
}

String _platformName(String p) => switch (p) {
      'IOS' => 'iOS',
      'MAC_OS' => 'macOS',
      'TV_OS' => 'tvOS',
      'VISION_OS' => 'visionOS',
      _ => p,
    };

Map<String, dynamic> _attrs(ListingStep s) {
  final d = s.request.body['data'];
  final a = d is Map ? d['attributes'] : null;
  return a is Map ? a.cast<String, dynamic>() : const {};
}

String listingStepTitle(AppLocalizations l, ListingStep s) => switch (s.kind) {
      ListingStepKind.createVersion => l.listingStepCreateVersion(
          '${_attrs(s)['versionString']}',
          _platformName('${_attrs(s)['platform']}')),
      ListingStepKind.createInfoLoc => l.listingStepCreateInfoLoc,
      ListingStepKind.createVersionLoc => l.listingStepCreateVersionLoc,
      ListingStepKind.patchInfoLoc => l.listingStepPatchInfoLoc,
      ListingStepKind.patchVersionLoc => l.listingStepPatchVersionLoc,
      ListingStepKind.insertEdit => l.listingStepInsertEdit,
      ListingStepKind.putListing => l.listingStepPutListing,
      ListingStepKind.patchListing => l.listingStepPatchListing,
      ListingStepKind.validate => l.listingStepValidate,
      ListingStepKind.commit => l.listingStepCommit,
      ListingStepKind.createSubmission => l.listingStepCreateSubmission,
      ListingStepKind.updateSubmissionListing =>
        l.listingStepUpdateSubmissionListing,
    };

String _cellName(AppLocalizations l, DraftKey k) =>
    '${k.locale} · ${listingFieldLabel(l, k.field)}';

/// Lo que cambia, para la confirmación: tiendas, idiomas, campos y altas.
class ListingSummary {
  ListingSummary(AppLocalizations l, ListingPlan plan) {
    final stores = <Store>{};
    final locales = <String>{};
    final fields = <String>{};
    for (final s in plan.steps) {
      stores.add(s.store);
      for (final c in s.changes) {
        locales.add(c.key.locale);
        fields.add(listingFieldLabel(l, c.key.field));
      }
      switch (s.kind) {
        case ListingStepKind.createVersion:
          additions.add(l.listingConfirmAddVersion(
              '${_attrs(s)['versionString']}',
              _platformName('${_attrs(s)['platform']}')));
        case ListingStepKind.createInfoLoc:
        case ListingStepKind.createVersionLoc:
        case ListingStepKind.putListing:
          for (final loc in {for (final c in s.changes) c.key.locale}) {
            additions.add(l.listingConfirmAddLocale(loc, s.store.label));
          }
        case ListingStepKind.updateSubmissionListing:
          for (final loc in {
            for (final c in s.changes)
              if (c.before == null) c.key.locale
          }) {
            additions.add(l.listingConfirmAddLocale(loc, s.store.label));
          }
        default:
      }
    }
    this.stores = [
      for (final s in Store.values)
        if (stores.contains(s)) s
    ];
    this.locales = locales.toList()..sort();
    this.fields = fields.toList();
  }
  late final List<Store> stores;
  late final List<String> locales;
  late final List<String> fields;
  final Set<String> additions = <String>{};

  /// App Store se queda solo con «crear versión» (cola #10) y el borrador
  /// tenía textos de App Store que han quedado todos fuera del plan. Sin
  /// textos de App Store en el borrador no hay nada que avisar.
  static bool onlyCreateVersion(ListingPlan plan, ListingDraft draft) {
    final apple = plan.steps.where((s) => s.store == Store.apple).toList();
    return apple.length == 1 &&
        apple.single.kind == ListingStepKind.createVersion &&
        draft.edits.keys.any((k) => k.store == Store.apple);
  }
}

/// La lista de cambios, igual en Simular y en la confirmación: pasos con su
/// petición (los marcadores tal cual), lo omitido con su motivo y los
/// conflictos con base, tienda y mío.
class ListingPlanView extends StatelessWidget {
  const ListingPlanView({super.key, required this.computed});
  final ListingComputed computed;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final plan = computed.plan;
    final mono = TextStyle(
        fontFamily: DeskType.technical.fontFamily,
        fontSize: 12,
        color: theme.colorScheme.onSurfaceVariant);
    Widget heading(String t) => Padding(
          padding:
              const EdgeInsets.only(top: DeskSpace.md, bottom: DeskSpace.xs),
          child: Text(t, style: theme.textTheme.titleSmall),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in [
          (Store.apple, computed.appleError),
          (Store.google, computed.googleError),
          (Store.microsoft, computed.microsoftError),
        ])
          if (e.$2 != null)
            Padding(
              padding: const EdgeInsets.only(bottom: DeskSpace.xs),
              child: Text(l.listingStoreError(e.$1.label, errorText(l, e.$2!)),
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
        if (plan.steps.isEmpty &&
            computed.skipped.isEmpty &&
            plan.conflicts.isEmpty)
          Text(l.listingNothingToSend),
        if (plan.steps.isNotEmpty) heading(l.listingPlanSend),
        for (final s in plan.steps) ...[
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xs),
            child: Text('${s.store.label} · ${listingStepTitle(l, s)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Text('${s.request.method} ${s.request.url}', style: mono),
          for (final c in s.changes)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: DeskSpace.sm),
              child: Text('${_cellName(l, c.key)}: '
                  '${c.before ?? l.listingNoValue} → ${c.after}'),
            ),
        ],
        if (computed.skipped.isNotEmpty) heading(l.listingPlanSkipped),
        for (final s in computed.skipped)
          Text('${_cellName(l, s.key)}: ${listingReasonText(l, s.reason)}'),
        if (plan.conflicts.isNotEmpty) heading(l.listingPlanConflicts),
        for (final c in plan.conflicts) ConflictRows(conflict: c),
      ],
    );
  }
}

class ConflictRows extends StatelessWidget {
  const ConflictRows({super.key, required this.conflict});
  final ListingConflict conflict;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String v(String? s) => s ?? l.listingNoValue;
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_cellName(l, conflict.key),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: DeskSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.listingConflictBase(v(conflict.base))),
                Text(l.listingConflictCurrent(v(conflict.current))),
                Text(l.listingConflictMine(conflict.mine)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Simular (y «Nada que aplicar»): no se envía nada.
Future<void> showListingPlanDialog(BuildContext context,
    {required ListingComputed computed, bool nothingToApply = false}) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('listing-plan-dialog'),
      title: Text(nothingToApply
          ? l.listingNothingToApplyTitle
          : l.listingSimulateTitle),
      content: SizedBox(
        width: 720,
        height: 480,
        child: SelectionArea(
          child: ListView(children: [
            Text(l.simulationNothingSent),
            ListingPlanView(computed: computed),
          ]),
        ),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
      ],
    ),
  );
}

/// Idiomas de App Store que el plan da de alta sin URL de privacidad (alta
/// en la info) o sin URL de soporte (alta en la versión).
List<String> localesMissingUrls(ListingPlan plan) {
  final out = <String>{};
  for (final s in plan.steps) {
    final key = switch (s.kind) {
      ListingStepKind.createInfoLoc => 'privacyPolicyUrl',
      ListingStepKind.createVersionLoc => 'supportUrl',
      _ => null,
    };
    if (key == null) continue;
    final at = (s.request.body['data'] as Map?)?['attributes'] as Map?;
    final locale = at?['locale'];
    final v = at?[key];
    if (locale is String && (v is! String || v.trim().isEmpty)) out.add(locale);
  }
  return out.toList()..sort();
}

/// Confirmación de Aplicar: nombra app, tiendas, idiomas, campos y altas, y
/// avisa de lo que Manel no ve en la lista.
Future<bool> showListingConfirmDialog(BuildContext context,
    {required LinkedApp app, required ListingComputed computed}) async {
  final l = context.l10n;
  final plan = computed.plan;
  final summary = ListingSummary(l, plan);
  final hasGoogle = plan.steps.any((s) => s.store == Store.google);
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('listing-confirm-dialog'),
          title: Text(l.listingConfirmTitle(app.name)),
          content: SizedBox(
            width: 720,
            height: 520,
            child: SelectionArea(
              child: ListView(children: [
                Text(l.listingConfirmStores(
                    summary.stores.map((s) => s.label).join(', '))),
                Text(l.listingConfirmLocales(summary.locales.join(', '))),
                Text(l.listingConfirmFields(summary.fields.join(', '))),
                for (final a in summary.additions)
                  Text(a, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (ListingSummary.onlyCreateVersion(plan, computed.draft))
                  _Warning(l.listingConfirmOnlyVersion),
                if (localesMissingUrls(plan).isNotEmpty)
                  _Warning(l.listingConfirmMissingUrls(
                      localesMissingUrls(plan).join(', '))),
                if (hasGoogle) _Warning(l.listingConfirmGoogleWarning),
                if (plan.steps.any((s) => s.store == Store.microsoft))
                  _Warning(l.listingMicrosoftPending),
                _Warning(l.listingConfirmNote),
                ListingPlanView(computed: computed),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.apply)),
          ],
        ),
      ) ??
      false;
}

class _Warning extends StatelessWidget {
  const _Warning(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: DeskSpace.sm),
        child:
            Text(text, style: TextStyle(color: DeskStatus.of(context).warning)),
      );
}

// ------------------------------------------------------- Después de aplicar

List<HistoryEntry> textsHistory(
  AppLocalizations l,
  LinkedApp app,
  ListingApplyResult result,
  DateTime now,
) =>
    listingHistoryEntries(
      app,
      result,
      now,
      productName: l.listingHistoryName(app.name),
      describeAppleSkip: (reason) => listingReasonText(l, reason),
    );

/// Resultado de Aplicar: por cambio, con el mensaje de la tienda tal cual, y
/// los avisos de relectura, limpieza y commit dudoso.
Future<void> showListingResultDialog(
  BuildContext context, {
  required ListingApplyResult result,
  required ListingPlan plan,
  List<String> warnings = const [],
}) {
  final l = context.l10n;
  final theme = Theme.of(context);
  final status = DeskStatus.of(context);

  String statusText(ListingStepResult r) => switch (r.outcome) {
        ListingStepOutcome.ok => l.listingStatusApplied,
        ListingStepOutcome.failed =>
          l.listingStatusFailed(r.error == null ? '' : errorText(l, r.error!)),
        ListingStepOutcome.conflict => l.listingStatusConflict,
        ListingStepOutcome.skipped =>
          l.listingStatusSkipped(listingReasonText(l, r.reason ?? '')),
      };
  Color? colorOf(ListingStepResult r) => switch (r.outcome) {
        ListingStepOutcome.ok => status.success,
        ListingStepOutcome.failed => theme.colorScheme.error,
        _ => status.warning,
      };

  final rows = <Widget>[];
  for (final r in result.perStep) {
    final s = r.step;
    final style = TextStyle(color: colorOf(r));
    if (s.kind == ListingStepKind.createVersion) {
      rows.add(Text(
          l.listingResultVersionRow(
              s.store.label, '${_attrs(s)['versionString']}', statusText(r)),
          style: style));
    }
    for (final c in s.changes) {
      rows.add(Text(
          '${s.store.label} · ${_cellName(l, c.key)}: ${statusText(r)}',
          style: style));
    }
    // Un paso sin cambios solo se cuenta si falló (p. ej. el commit).
    if (s.changes.isEmpty &&
        s.kind != ListingStepKind.createVersion &&
        r.outcome == ListingStepOutcome.failed) {
      rows.add(Text(
          '${s.store.label} · ${listingStepTitle(l, s)}: ${statusText(r)}',
          style: style));
    }
  }
  // Conflictos del plan y los de cada paso, sin repetir.
  final conflicts = <ListingConflict>{
    ...plan.conflicts,
    for (final r in result.perStep) ...r.conflicts,
  };
  final unknown = result.perStep.any((r) => r.reason == 'commitOutcomeUnknown');

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('listing-result-dialog'),
      title: Text(l.listingResultTitle),
      content: SizedBox(
        width: 720,
        height: 480,
        child: SelectionArea(
          child: ListView(children: [
            ...rows,
            if (unknown) _Banner(l.listingResultCommitUnknown),
            if (result.rereadError != null)
              _Banner(l
                  .listingResultRereadError(errorText(l, result.rereadError!))),
            if (result.googleCleanupError != null)
              _Banner(l.listingResultCleanupError(
                  errorText(l, result.googleCleanupError!))),
            if (conflicts.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(
                    top: DeskSpace.md, bottom: DeskSpace.xs),
                child: Text(l.listingPlanConflicts,
                    style: theme.textTheme.titleSmall),
              ),
              for (final c in conflicts) ConflictRows(conflict: c),
            ],
            if (plan.skipped.isNotEmpty)
              for (final s in plan.skipped)
                Text('${_cellName(l, s.key)}: '
                    '${listingReasonText(l, s.reason)}'),
            for (final w in warnings) _Banner(w),
            const SizedBox(height: DeskSpace.sm),
            Text(l.listingResultDraftNote,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          ]),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(
                text: [
              for (final r in result.perStep)
                for (final c in r.step.changes)
                  '${r.step.store.label} · ${_cellName(l, c.key)}: ${statusText(r)}',
            ].join('\n')));
          },
          icon: const Icon(Icons.copy),
          label: Text(l.copy),
        ),
        FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: DeskSpace.sm),
        child: Text(text,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.error)),
      );
}
