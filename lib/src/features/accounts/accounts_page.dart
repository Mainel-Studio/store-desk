import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/apple/asc_client.dart';
import '../../data/google/play_client.dart';
import '../../domain/models.dart';
import '../../providers.dart';

class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creds = ref.watch(credentialsProvider);
    return creds.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('No se pudo leer el llavero: $e')),
      data: (c) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Cuentas', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          const Text(
              'Las claves se guardan en el llavero de macOS, nunca en archivos de la app.'),
          const SizedBox(height: 24),
          _AppleCard(current: c.apple),
          const SizedBox(height: 16),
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
  String? _status;
  bool _busy = false;

  @override
  void dispose() {
    _issuer.dispose();
    _keyId.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Clave .p8', extensions: ['p8']),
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
      setState(
          () => _status = 'Faltan el Issuer ID, el Key ID o el archivo .p8.');
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Probando…';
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
      setState(() => _status = 'Conectado y guardado.');
    } catch (e) {
      if (mounted) setState(() => _status = 'No funciona: $e');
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
              const SizedBox(width: 8),
              Text('App Store Connect',
                  style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              if (widget.current != null) const Chip(label: Text('Conectada')),
            ]),
            const SizedBox(height: 8),
            const Text(
                'Usuarios y acceso › Integraciones › App Store Connect API. '
                'Crea una clave de equipo con rol App Manager o Admin y descarga el .p8.'),
            const SizedBox(height: 16),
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
                            ? 'Cambiar .p8'
                            : 'Elegir .p8')),
                  ),
                  FilledButton(
                      onPressed: _busy ? null : _save,
                      child: const Text('Probar y guardar')),
                  if (widget.current != null)
                    TextButton(
                      onPressed: () =>
                          ref.read(credentialsProvider.notifier).clearApple(),
                      child: const Text('Quitar'),
                    ),
                ]),
            if (_status != null) ...[
              const SizedBox(height: 12),
              SelectableText(_status!)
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
  String? _status;
  bool _busy = false;

  Future<void> _pickAndSave() async {
    final f = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'JSON', extensions: ['json']),
    ]);
    if (f == null) return;
    setState(() {
      _busy = true;
      _status = 'Probando…';
    });
    try {
      final json = await File(f.path).readAsString();
      final creds = PlayClient.parseServiceAccount(json);
      final client = PlayClient(creds);
      await client.authenticate();
      client.close();
      await ref.read(credentialsProvider.notifier).saveGoogle(json);
      setState(() => _status = 'Conectado como ${creds.clientEmail}.');
    } catch (e) {
      if (mounted) setState(() => _status = 'No funciona: $e');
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
              const SizedBox(width: 8),
              Text('Google Play Console',
                  style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              if (widget.current != null) const Chip(label: Text('Conectada')),
            ]),
            const SizedBox(height: 8),
            const Text(
                'Crea una cuenta de servicio en Google Cloud con la Google Play Android Developer API activada, '
                'descarga su clave JSON e invítala en Play Console (Usuarios y permisos) con permiso para gestionar '
                'productos y precios.'),
            if (widget.current != null) ...[
              const SizedBox(height: 8),
              Text('Cuenta: ${widget.current!.clientEmail}'),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 12, children: [
              FilledButton.icon(
                onPressed: _busy ? null : _pickAndSave,
                icon: const Icon(Icons.file_open_outlined),
                label: Text(widget.current != null
                    ? 'Cambiar JSON'
                    : 'Elegir JSON y guardar'),
              ),
              if (widget.current != null)
                TextButton(
                  onPressed: () =>
                      ref.read(credentialsProvider.notifier).clearGoogle(),
                  child: const Text('Quitar'),
                ),
            ]),
            if (_status != null) ...[
              const SizedBox(height: 12),
              SelectableText(_status!)
            ],
          ],
        ),
      ),
    );
  }
}
