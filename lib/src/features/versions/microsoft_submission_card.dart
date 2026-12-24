import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';

/// Estado de un envío de Microsoft en palabras.
String msStatusText(AppLocalizations l, String status) => switch (status) {
      'PendingCommit' => l.msStatusDraft,
      'CommitStarted' ||
      'PreProcessing' ||
      'Certification' =>
        l.msStatusInReview,
      'PendingPublication' || 'Publishing' || 'Release' => l.msStatusPublishing,
      'Published' => l.msStatusPublished,
      'CommitFailed' ||
      'PreProcessingFailed' ||
      'CertificationFailed' ||
      'PublishFailed' ||
      'ReleaseFailed' =>
        l.msStatusFailed(status),
      _ => status,
    };

/// Versiones › Microsoft Store: el envío en curso (o el último publicado),
/// subir un paquete MSIX y mandarlo a certificación. Nunca publica.
class MicrosoftSubmissionCard extends ConsumerStatefulWidget {
  const MicrosoftSubmissionCard({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<MicrosoftSubmissionCard> createState() =>
      _MicrosoftSubmissionCardState();
}

class _MicrosoftSubmissionCardState
    extends ConsumerState<MicrosoftSubmissionCard> {
  /// Avance de la subida (0–1); null cuando no se sube nada.
  double? _progress;
  bool _busy = false;
  String? _message;
  Object? _error;

  LinkedApp get app => widget.app;

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('ms-confirm'),
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ctx.l10n.cancel)),
            FilledButton(
                key: const ValueKey('ms-confirm-ok'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(ctx.l10n.apply)),
          ],
        ),
      ) ??
      false;

  Future<void> _record(String line, {required bool ok, String? message}) =>
      ref.read(historyLogProvider).add(HistoryEntry(
            date: DateTime.now(),
            appId: app.id,
            productKey: 'microsoftSubmission',
            productName: context.l10n.msHistoryName(app.name),
            store: Store.microsoft,
            changed: ok ? 1 : 0,
            failed: ok ? 0 : 1,
            details: [
              {
                'store': Store.microsoft.name,
                'step': 'microsoftSubmission',
                'version': line,
                'ok': ok,
                'message': message ?? '',
              }
            ],
            kind: 'versions',
          ));

  Future<void> _upload() async {
    final l = context.l10n;
    final ms = ref.read(msClientProvider);
    final storeId = app.microsoftStoreId;
    if (ms == null || storeId == null) return;
    final file = await ref.read(msixFilePickerProvider)();
    if (file == null || !mounted) return;
    if (!await _confirm(
        l.msUploadConfirmTitle(file.name), l.msUploadConfirmBody)) {
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0;
      _message = null;
      _error = null;
    });
    try {
      final bytes = await file.readAsBytes();
      await uploadMicrosoftPackage(ms,
          storeId: storeId,
          fileName: file.name,
          bytes: bytes, onProgress: (step, f) {
        if (!mounted) return;
        setState(() => _progress = switch (step) {
              MicrosoftUploadStep.submission => 0.02,
              MicrosoftUploadStep.upload => 0.05 + 0.9 * f,
              MicrosoftUploadStep.update => 0.97,
            });
      });
      await _record(l.msHistoryUpload(file.name), ok: true);
      if (mounted) setState(() => _message = l.msUploaded);
    } catch (e) {
      await _record(l.msHistoryUpload(file.name), ok: false, message: '$e');
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
      ref.invalidate(microsoftSubmissionsProvider(app.id));
    }
  }

  Future<void> _commit() async {
    final l = context.l10n;
    final ms = ref.read(msClientProvider);
    final storeId = app.microsoftStoreId;
    if (ms == null || storeId == null) return;
    if (!await _confirm(
        l.msCommitConfirmTitle(app.name), l.msCommitConfirmBody)) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      await commitMicrosoftSubmission(ms, storeId);
      await _record(l.msHistoryCommit, ok: true);
      if (mounted) setState(() => _message = l.msCommitted);
    } catch (e) {
      await _record(l.msHistoryCommit, ok: false, message: '$e');
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
      ref.invalidate(microsoftSubmissionsProvider(app.id));
      ref.invalidate(microsoftListingProvider(app.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    // La demo no tiene cliente, pero su cuenta cuenta como conectada; y en la
    // demo no se escribe nada.
    final demo = ref.watch(demoModeProvider);
    final connected = demo || ref.watch(msClientProvider) != null;
    final read = connected
        ? ref.watch(microsoftSubmissionsProvider(app.id))
        : const AsyncValue<MicrosoftSubmissionPair?>.data(null);
    final pair = read.value;
    final pending = pair?.pending;
    final canUpload =
        connected && !_busy && (pending == null || pending.editable);
    final canCommit = connected && !_busy && (pending?.editable ?? false);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);

    Widget submission(String title, MicrosoftSubmission s) => Padding(
          padding: const EdgeInsets.only(top: DeskSpace.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              Text(
                  s.packages.isEmpty
                      ? l.msNoPackages
                      : l.msPackages(s.packages
                          .map((p) => [
                                p.fileName,
                                if (p.version != null) p.version!,
                                if (p.architecture != null) p.architecture!,
                              ].join(' · '))
                          .join(', ')),
                  style: muted),
              if (s.errors.isNotEmpty)
                Text(l.msIssues(s.errors.join('; ')),
                    style: TextStyle(color: theme.colorScheme.error)),
              if (s.warnings.isNotEmpty)
                Text(l.msIssues(s.warnings.join('; ')),
                    style: TextStyle(color: DeskStatus.of(context).warning)),
            ],
          ),
        );

    return Card(
      key: const ValueKey('ms-submission-card'),
      margin: const EdgeInsets.only(bottom: DeskSpace.lg),
      child: Padding(
        padding: const EdgeInsets.all(DeskSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const DeskStoreLabel(Store.microsoft),
              const SizedBox(width: DeskSpace.sm),
              Expanded(
                  child: Text(l.msSubmissionTitle,
                      style: theme.textTheme.titleMedium)),
            ]),
            if (!connected)
              Text('${Store.microsoft.label}: ${l.listingNotConnected}',
                  style: muted)
            else if (read.isLoading && pair == null)
              const Padding(
                  padding: EdgeInsets.all(DeskSpace.sm),
                  child: LinearProgressIndicator())
            else if (read.hasError)
              Text(
                  l.versionsStoreError(
                      Store.microsoft.label, errorText(l, read.error!)),
                  style: TextStyle(color: theme.colorScheme.error))
            else ...[
              if (pending != null)
                submission(
                    l.msSubmissionPending(msStatusText(l, pending.status)),
                    pending)
              else
                Text(l.msSubmissionNone, style: muted),
              if (pair?.published != null)
                submission(l.msSubmissionPublished, pair!.published!),
            ],
            if (_progress != null)
              Padding(
                padding: const EdgeInsets.only(top: DeskSpace.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.msUploading),
                    LinearProgressIndicator(value: _progress),
                  ],
                ),
              ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: DeskSpace.sm),
                child: Text(_message!,
                    style: TextStyle(color: DeskStatus.of(context).success)),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: DeskSpace.sm),
                child: SelectableText(errorText(l, _error!),
                    style: TextStyle(color: theme.colorScheme.error)),
              ),
            if (!ref.watch(viewOnlyProvider)) ...[
              const SizedBox(height: DeskSpace.sm),
              Wrap(spacing: DeskSpace.sm, runSpacing: DeskSpace.xs, children: [
                OutlinedButton.icon(
                  key: const ValueKey('ms-upload'),
                  onPressed: canUpload ? _upload : null,
                  icon: const Icon(Icons.upload_file, size: DeskSize.smallIcon),
                  label: Text(l.msUploadPackage),
                ),
                FilledButton.icon(
                  key: const ValueKey('ms-commit'),
                  onPressed: canCommit ? _commit : null,
                  icon: const Icon(Icons.send, size: DeskSize.smallIcon),
                  label: Text(l.msCommit),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
