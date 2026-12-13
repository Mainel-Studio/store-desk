import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import 'screenshots_labels.dart';
import 'screenshots_matrix.dart';
import 'screenshots_pieces.dart';
import 'versions_page.dart' show versionPlatformLabel;

// Los diálogos y avisos de Capturas. Solo enseñan lo que reciben y devuelven
// lo que la persona elige: qué se envía lo decide la página con su flujo.

/// Lo que se enviaría: no envía nada.
Future<void> showShotPlanDialog(
    BuildContext context, ShotPlan plan, AppScreenshots shots) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('shots-plan-dialog'),
      title: Text(l.releaseSimulateTitle),
      content: SizedBox(
        width: 720,
        height: 480,
        child: SelectionArea(
          child: ListView(children: [
            Text(l.simulationNothingSent),
            const SizedBox(height: DeskSpace.sm),
            ShotPlanView(plan: plan, shots: shots),
          ]),
        ),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
      ],
    ),
  );
}

/// La confirmación antes de enviar: true solo si la persona acepta.
Future<bool> confirmShotPlan(BuildContext context, String appName,
    ShotPlan plan, AppScreenshots shots) async {
  final l = context.l10n;
  final hasGoogle = plan.changes.any((s) => s.slot.store == Store.google);
  final hasApple = plan.changes.any((s) => s.slot.store == Store.apple);
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('shots-confirm-dialog'),
          title: Text(l.shotsConfirmTitle(appName)),
          content: SizedBox(
            width: 720,
            height: 520,
            child: SelectionArea(
              child: ListView(children: [
                Text(hasGoogle ? l.shotsGoogleStageNote : l.shotsApplyAppleNote,
                    style: TextStyle(color: DeskStatus.of(ctx).warning)),
                const SizedBox(height: DeskSpace.sm),
                ShotPlanView(plan: plan, shots: shots),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel)),
            FilledButton(
                key: const ValueKey('shots-confirm-apply'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(hasGoogle && !hasApple
                    ? l.shotsGoogleStageAction
                    : l.apply)),
          ],
        ),
      ) ??
      false;
}

/// Segunda confirmación de Google Play: lo preparado se envía a revisión
/// solo si la persona lo dice; si no, se queda en borrador.
Future<bool?> confirmGoogleShotReview(BuildContext context, String appName,
    ShotPlan plan, AppScreenshots staged) {
  final l = context.l10n;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('shots-google-review-dialog'),
      title: Text('$appName · ${l.shotsGoogleReviewAction}'),
      content: SizedBox(
        width: 720,
        height: 480,
        child: ListView(children: [
          Text(l.shotsGoogleStageReady),
          const SizedBox(height: DeskSpace.sm),
          Text(l.shotsConfirmNote),
          const SizedBox(height: DeskSpace.sm),
          ShotPlanView(plan: plan, shots: staged),
        ]),
      ),
      actions: [
        TextButton(
          key: const ValueKey('shots-google-keep-draft'),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.shotsGoogleKeepDraft),
        ),
        FilledButton(
          key: const ValueKey('shots-google-send-review'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l.shotsGoogleReviewAction),
        ),
      ],
    ),
  );
}

/// El resultado del envío, casilla a casilla.
Future<void> showShotResultDialog(BuildContext context, ShotApplyResult r,
    AppScreenshots shots, List<String> warnings) {
  final l = context.l10n;
  final theme = Theme.of(context);
  final status = DeskStatus.of(context);
  Widget row(String title, bool? ok, String detail) => Padding(
        padding: const EdgeInsets.symmetric(vertical: DeskSpace.xxs),
        child: Text(
          detail.isEmpty ? title : '$title: $detail',
          style: TextStyle(
              color: ok == true
                  ? status.success
                  : ok == false
                      ? theme.colorScheme.error
                      : status.warning),
        ),
      );
  final rows = <Widget>[
    for (final s in r.slots)
      row(
          shotSlotLine(l, s.plan.slot),
          s.outcome == ShotOutcome.ok
              ? true
              : s.outcome == ShotOutcome.failed
                  ? false
                  : null,
          [
            switch (s.outcome) {
              ShotOutcome.ok => l.listingStatusApplied,
              ShotOutcome.failed => l.listingStatusFailed(
                  s.error == null ? '' : errorText(l, s.error!)),
              ShotOutcome.conflict => l.listingStatusConflict,
              ShotOutcome.skipped => l.listingStatusSkipped(''),
            },
            if (s.reason == 'googleReviewNotConfirmed')
              l.shotsGoogleKeptDraft
            else if (s.reason != null)
              shotIssueText(l, s.reason!, shots),
          ].where((x) => x.trim().isNotEmpty).join(' · ')),
    if (r.googleCleanupError != null)
      row(Store.google.label, false, errorText(l, r.googleCleanupError!)),
    for (final w in warnings) row(w, false, ''),
  ];
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('shots-result-dialog'),
      title: Text(l.releaseResultTitle),
      content: SizedBox(
          width: 720,
          height: 420,
          child: SelectionArea(child: ListView(children: rows))),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
      ],
    ),
  );
}

/// Avisos del App Store sobre la matriz: plataforma, lectura y si la
/// versión se puede editar.
List<Widget> appleShotNotices(
    BuildContext context,
    AsyncValue<AppleShotsState?> async,
    List<String> platforms,
    String? platform,
    {required ValueChanged<String> onPlatform}) {
  final l = context.l10n;
  final state = async.valueOrNull;
  return [
    if (platforms.length > 1)
      Padding(
        padding: const EdgeInsets.only(bottom: DeskSpace.sm),
        child: Wrap(spacing: DeskSpace.xs, children: [
          for (final p in platforms)
            ChoiceChip(
              label: Text(versionPlatformLabel(p)),
              selected: platform == p,
              onSelected: (_) => onPlatform(p),
            ),
        ]),
      ),
    if (async.isLoading) const LinearProgressIndicator(),
    if (async.hasError)
      ShotNotice(l.shotsReadError(errorText(l, async.error!)), error: true),
    if (state == null && async.hasValue) ShotNotice(l.shotsNoAppleVersion),
    if (state != null)
      ShotNotice(
        state.editable
            ? l.shotsAppleEditable(state.versionString)
            : l.shotsAppleNotEditable(state.versionString),
        warning: !state.editable,
      ),
  ];
}

/// Avisos de Google Play sobre la matriz.
List<Widget> googleShotNotices(
    BuildContext context, AsyncValue<GoogleShotsSnapshot?> async) {
  final l = context.l10n;
  return [
    ShotNotice(l.shotsGoogleWholeListing, warning: true),
    if (async.isLoading) const LinearProgressIndicator(),
    if (async.hasError)
      ShotNotice(l.shotsReadError(errorText(l, async.error!)), error: true),
  ];
}

/// «Dejar como en la tienda» de la selección: true si la persona acepta
/// quitar del borrador esas [count] casillas.
Future<bool> confirmLeaveShotSelection(
    BuildContext context, int count, List<String> locales) async {
  final l = context.l10n;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.shotsSelLeaveTitle),
          content: Text(l.shotsSelLeaveBody(count, locales.join(', '))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel)),
            FilledButton(
                key: const ValueKey('shots-sel-leave-confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.shotsLeaveAsStore)),
          ],
        ),
      ) ??
      false;
}

/// «Vaciar ranura…» de la selección: qué columna se vacía en los idiomas
/// marcados; null si se cancela.
Future<ShotMatrixColumn?> pickShotColumnToEmpty(BuildContext context,
    List<ShotMatrixColumn> columns, List<String> locales) {
  final l = context.l10n;
  var pick = columns.first;
  return showDialog<ShotMatrixColumn>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setInner) => AlertDialog(
        title: Text(l.shotsSelEmptyTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.shotsSelEmptyBody(locales.length, locales.join(', '))),
              const SizedBox(height: DeskSpace.sm),
              RadioGroup<ShotMatrixColumn>(
                groupValue: pick,
                onChanged: (v) => setInner(() => pick = v ?? pick),
                child: Column(children: [
                  for (final (i, c) in columns.indexed)
                    RadioListTile<ShotMatrixColumn>(
                      key: ValueKey('shots-sel-empty-$i'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: c,
                      title: Text(
                          '${c.store.label} · ${c.label.replaceAll('\n', ' · ')}'),
                    ),
                ]),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(
              key: const ValueKey('shots-sel-empty-confirm'),
              onPressed: () => Navigator.pop(ctx, pick),
              child: Text(l.shotsSelEmpty)),
        ],
      ),
    ),
  );
}
