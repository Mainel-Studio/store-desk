import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../listing/listing_flow.dart';
import 'versions_overview.dart' show versionTrackLabel;
import 'versions_page.dart' show versionPlatformLabel;

// Los textos de «Preparar versión»: líneas del plan y del historial,
// motivos y la vista del plan simulado.

/// Un paso de textos (alta de versión o novedades) en una línea.
String listingStepLine(AppLocalizations l, ListingStep s) {
  if (s.kind == ListingStepKind.createVersion) {
    final a = (s.request.body['data'] as Map?)?['attributes'] as Map? ??
        const <String, Object?>{};
    return l.releaseStepCreateVersion(
        '${a['versionString']}', versionPlatformLabel('${a['platform']}'));
  }
  final locales = {for (final c in s.changes) c.key.locale}.join(', ');
  return l.releaseStepWhatsNew(locales);
}

String _releaseTypeLabel(AppLocalizations l, String? t) => switch (t) {
      'MANUAL' => l.releaseTypeManual,
      'AFTER_APPROVAL' => l.releaseTypeAfterApproval,
      'SCHEDULED' => l.releaseTypeScheduled,
      null => '—',
      _ => t,
    };

/// Un paso propio en una línea.
String releaseStepLine(AppLocalizations l, ReleaseStep s) {
  String change(String? Function(String?) label) {
    final before = s.before;
    final after = label(s.after) ?? '';
    return before == null || before.isEmpty
        ? after
        : '${label(before)} → $after';
  }

  return switch (s.kind) {
    ReleaseStepKind.appleReleaseType =>
      l.releaseStepReleaseType(change((v) => _releaseTypeLabel(l, v))),
    ReleaseStepKind.appleAttachBuild => l.releaseStepBuild(change((v) => v)),
    ReleaseStepKind.applePhasedOn => l.releaseStepPhasedOn,
    ReleaseStepKind.applePhasedOff => l.releaseStepPhasedOff,
    ReleaseStepKind.googleInsertEdit => l.releaseStepGoogleEdit,
    ReleaseStepKind.googleUploadBundle =>
      l.releaseStepGoogleUpload(s.after ?? ''),
    ReleaseStepKind.googleUpdateTrack => [
        l.releaseStepGoogleDraft(
            versionTrackLabel(l, s.track ?? 'production'), s.after ?? ''),
        if (s.before != null) l.releaseStepGoogleReplaces(s.before!),
      ].join(' · '),
    ReleaseStepKind.googleCommit => l.releaseStepGoogleCommit,
  };
}

/// Un detalle del historial `versions` en una línea.
String releaseHistoryLine(AppLocalizations l, Map<String, dynamic> d) {
  if (d['step'] == 'microsoftSubmission') return Store.microsoft.label;
  final kind =
      ReleaseStepKind.values.where((k) => k.name == d['step']).firstOrNull;
  if (kind == null) return '${d['step']}';
  final before = '${d['before'] ?? ''}';
  return releaseStepLine(
      l,
      ReleaseStep(
        store: d['store'] == 'google' ? Store.google : Store.apple,
        kind: kind,
        request: const WriteRequest('GET', '', {}),
        before: before.isEmpty ? null : before,
        after: '${d['after'] ?? ''}',
        track: d['track'] as String?,
      ));
}

/// Motivo de un bloqueo, una omisión o un paso no enviado, traducido.
String releaseReasonText(AppLocalizations l, String reason, [String? detail]) {
  final d = detail ?? '';
  return switch (reason) {
    'noVersionString' => l.releaseBlockNoVersionString,
    'otherEditableVersion' => l.releaseBlockOtherEditable(d),
    'textsPendingVersionDiffers' => l.releaseBlockTextsPending(d),
    'versionAlreadyExists' => l.releaseBlockVersionExists(d),
    'scheduledWithoutDate' => l.releaseBlockScheduledNoDate,
    'noVersionCodes' => l.releaseBlockNoVersionCodes,
    'badVersionCode' => l.releaseBlockBadVersionCode(d),
    'unknownVersionCode' => l.releaseBlockUnknownVersionCode(d),
    'alreadyInProduction' => l.releaseBlockAlreadyInProduction(d),
    'alreadyInTrack' => l.releaseBlockAlreadyInTrack(d),
    'noTrack' => l.releaseBlockNoTrack,
    'bundleOtherPackage' => l.releaseBlockBundleOtherPackage(d),
    'bundleAlreadyUploaded' => l.releaseBlockBundleAlreadyUploaded(d),
    'bundleCodeNotInRelease' => l.releaseBlockBundleCodeNotInRelease(d),
    'bundleCodeChanged' => l.releaseSkipBundleCodeChanged,
    'notesTooLong' => l.releaseBlockNotesTooLong(d),
    'readingOutdated' => l.releaseBlockReadingOutdated,
    'unchanged' ||
    'releaseTypeUnchanged' ||
    'buildUnchanged' ||
    'phasedUnchanged' =>
      l.releaseSkipUnchanged,
    'phasedStarted' => l.releaseSkipPhasedStarted,
    'newVersionNotFound' => l.releaseSkipNewVersionNotFound,
    'trackChanged' => l.releaseSkipTrackChanged,
    _ => detail == null
        ? listingReasonText(l, reason)
        : '${listingReasonText(l, reason)} ($detail)',
  };
}

/// Lo que haría el plan: pasos, bloqueos, omisiones y las peticiones tal cual.
class ReleasePlanView extends StatelessWidget {
  const ReleasePlanView({super.key, required this.plan});
  final ReleasePlan plan;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final error = Theme.of(context).colorScheme.error;
    final bold = const TextStyle(fontWeight: FontWeight.w600);
    final requests = [
      for (final s in plan.listing.steps) s.request.toText(),
      for (final s in plan.steps) s.request.toText(),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (plan.blockers.isNotEmpty) ...[
        Text(l.releaseBlocked, style: bold.copyWith(color: error)),
        for (final b in plan.blockers)
          Text('${b.store.label} · ${releaseReasonText(l, b.reason, b.detail)}',
              style: TextStyle(color: error)),
        const SizedBox(height: DeskSpace.sm),
      ],
      if (plan.isEmpty && plan.blockers.isEmpty) Text(l.releaseNothing),
      for (final s in plan.listing.steps)
        Text('${s.store.label} · ${listingStepLine(l, s)}'),
      for (final s in plan.steps)
        Text('${s.store.label} · ${releaseStepLine(l, s)}'),
      if (plan.skipped.isNotEmpty) ...[
        const SizedBox(height: DeskSpace.sm),
        Text(l.releaseNotSent, style: bold),
        for (final s in plan.skipped)
          Text(
              '${s.store.label} · ${releaseReasonText(l, s.reason, s.detail)}'),
      ],
      if (requests.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(l.releaseRequests),
          children: [
            for (final r in requests)
              Padding(
                padding: const EdgeInsets.only(bottom: DeskSpace.sm),
                child: Text(r, style: DeskType.numeric),
              ),
          ],
        ),
    ]);
  }
}
