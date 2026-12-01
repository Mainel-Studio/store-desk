import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/store_theme.dart';
import '../../data/apple/asc_client.dart';
import '../../data/google/play_client.dart';
import '../../domain/models.dart';
import '../../providers.dart';
import '../../l10n.dart';

/// Cuentas de las tiendas. Se muestra como pestaña de Ajustes.
class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creds = ref.watch(credentialsProvider);
    return creds.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
          child: Text(context.l10n.keychainError(errorText(context.l10n, e)))),
      data: (c) => ListView(
        padding: const EdgeInsets.all(DeskSpace.xl),
        children: [
          Text(context.l10n.keysInKeychain),
          const SizedBox(height: 24),
          _AppleCard(current: c.apple),
          const SizedBox(height: DeskSpace.md),
          _GoogleCard(current: c.google),
        ],
      ),
    );
  }
}

class _AppleCard extends ConsumerStatefulWidget {
  const _AppleCard({this.current});
  final AppleCredentials? current;
  @override
  ConsumerState<_AppleCard> createState() => _AppleCardState();
}

class _AppleCardState extends ConsumerState<_AppleCard> {
  late final _issuer =
      TextEditingController(text: widget.current?.issuerId ?? '');
  late final _keyId = TextEditingController(text: widget.current?.keyId ?? '');
  String? _pem;
  String? _pemName;
  String Function(AppLocalizations)? _status;
  bool _busy = false;

  @override
  void dispose() {
    _issuer.dispose();
    _keyId.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await openFile(acceptedTypeGroups: [
      XTypeGroup(label: context.l10n.p8Key, extensions: const ['p8']),
    ]);
    if (f == null) return;
    final text = await File(f.path).readAsString();
    setState(() {
      _pem = text;
      _pemName = f.name;
      final m = RegExp(r'AuthKey_([A-Z0-9]+)\.p8').firstMatch(f.name);
      if (m != null && _keyId.text.isEmpty) _keyId.text = m.group(1)!;
    });
  }

  Future<void> _save() async {
    final pem = _pem ?? widget.current?.privateKeyPem;
    if (_issuer.text.trim().isEmpty ||
        _keyId.text.trim().isEmpty ||
        pem == null) {
      setState(() => _status = (l) => l.appleMissingFields);
      return;
    }
    setState(() {
      _busy = true;
      _status = (l) => l.testing;
    });
    try {
      final creds =
          AppleCredentials(_issuer.text.trim(), _keyId.text.trim(), pem);
      final client = AscClient(creds);
      await client.ping();
      client.close();
      await ref
          .read(credentialsProvider.notifier)
          .saveApple(creds.issuerId, creds.keyId, pem);
      ref.invalidate(appleAppsProvider);
      setState(() => _status = (l) => l.connectedAndSaved);
    } catch (e) {
      if (mounted) {
        setState(() => _status = (l) => l.notWorking(errorText(l, e)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.apple),
              const SizedBox(width: DeskSpace.xs),
              Text('App Store Connect',
                  style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              if (widget.current != null)
                Chip(label: Text(context.l10n.connected)),
            ]),
            const SizedBox(height: 8),
            Text(context.l10n.appleKeyHelp),
            const SizedBox(height: DeskSpace.md),
            TextField(
                controller: _issuer,
                decoration: const InputDecoration(labelText: 'Issuer ID')),
            const SizedBox(height: 8),
            TextField(
                controller: _keyId,
                decoration: const InputDecoration(labelText: 'Key ID')),
            const SizedBox(height: 12),
            Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pick,
                    icon: const Icon(Icons.file_open_outlined),
                    label: Text(_pemName ??
                        (widget.current != null
                            ? context.l10n.changeP8
                            : context.l10n.chooseP8)),
                  ),
                  FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(context.l10n.testAndSave)),
                  if (widget.current != null)
                    TextButton(
                      onPressed: () =>
                          ref.read(credentialsProvider.notifier).clearApple(),
                      child: Text(context.l10n.remove),
                    ),
                ]),
            if (_status != null) ...[
              const SizedBox(height: 12),
              SelectableText(_status!(context.l10n))
            ],
          ],
        ),
      ),
    );
  }
}

class _GoogleCard extends ConsumerStatefulWidget {
  const _GoogleCard({this.current});
  final GoogleCredentials? current;
  @override
  ConsumerState<_GoogleCard> createState() => _GoogleCardState();
}

class _GoogleCardState extends ConsumerState<_GoogleCard> {
  String Function(AppLocalizations)? _status;
  bool _busy = false;

  Future<void> _pickAndSave() async {
    final f = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'JSON', extensions: ['json']),
    ]);
    if (f == null) return;
    setState(() {
      _busy = true;
      _status = (l) => l.testing;
    });
    try {
      final json = await File(f.path).readAsString();
      final creds = PlayClient.parseServiceAccount(json);
      final client = PlayClient(creds);
      await client.authenticate();
      client.close();
      await ref.read(credentialsProvider.notifier).saveGoogle(json);
      setState(() => _status = (l) => l.connectedAs(creds.clientEmail));
    } catch (e) {
      if (mounted) {
        setState(() => _status = (l) => l.notWorking(errorText(l, e)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.android),
              const SizedBox(width: DeskSpace.xs),
              Text('Google Play Console',
                  style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              if (widget.current != null)
                Chip(label: Text(context.l10n.connected)),
            ]),
            const SizedBox(height: 8),
            Text(context.l10n.googleKeyHelp),
            if (widget.current != null) ...[
              const SizedBox(height: 8),
              Text(context.l10n.account(widget.current!.clientEmail)),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 12, children: [
              FilledButton.icon(
                onPressed: _busy ? null : _pickAndSave,
                icon: const Icon(Icons.file_open_outlined),
                label: Text(widget.current != null
                    ? context.l10n.changeJson
                    : context.l10n.chooseJsonAndSave),
              ),
              if (widget.current != null)
                TextButton(
                  onPressed: () =>
                      ref.read(credentialsProvider.notifier).clearGoogle(),
                  child: Text(context.l10n.remove),
                ),
            ]),
            if (_status != null) ...[
              const SizedBox(height: 12),
              SelectableText(_status!(context.l10n))
            ],
          ],
        ),
      ),
    );
  }
}
