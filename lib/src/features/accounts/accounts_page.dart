import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../providers.dart';
import '../../l10n.dart';
import 'admob_card.dart';
import 'firebase_estimate_row.dart';
import 'icloud_sync_card.dart';
import 'mcp_card.dart';
import 'mcp_server.dart' show mcpSupportedProvider;
import '../overview/estimate_provider.dart' show firstOpensProvider;
import '../overview/overview_provider.dart' show metricsSyncErrorProvider;
import 'report_access_row.dart';

/// Opens the platform file picker for a single credentials file.
/// Lee el texto de una credencial elegida, con tiempo máximo: un fichero de
/// iCloud sin descargar deja la lectura esperando para siempre y la tarjeta
/// se quedaba con los botones desactivados (Manel, 2026-12-19). Pasado
/// [timeout] lanza [TimeoutException], que se muestra como «no se pudo leer».
Future<String> readCredentialFile(XFile file,
        {Duration timeout = const Duration(seconds: 15)}) =>
    file.readAsString().timeout(timeout);

final credentialFilePickerProvider =
    Provider<Future<XFile?> Function(XTypeGroup)>((ref) {
  return (group) => openFile(acceptedTypeGroups: [group]);
});

/// Cuentas de las tiendas. Se muestra como pestaña de Ajustes.
/// Lo que la interfaz añade a una conexión del registro: cómo se sabe que
/// está enlazada, si está fallando y su tarjeta en Cuentas. Una conexión
/// nueva se apunta en [kConnectionUis] y aparece en Cuentas y en la barra
/// lateral sin tocar esas pantallas.
class ConnectionUi {
  const ConnectionUi({
    required this.connection,
    required this.connected,
    required this.card,
    this.failing,
    this.keepAlive,
    this.backgroundSync,
    this.listedWhenOff = true,
  });

  /// Una tienda sin conectar sale en la barra lateral como «sin conectar»
  /// si esto es cierto; si no, solo sale cuando está conectada (las tiendas
  /// que no todo el mundo usa, como Microsoft Store).
  final bool listedWhenOff;

  final ConnectionDescriptor connection;

  /// Si hay credencial válida.
  final bool Function(Credentials creds) connected;

  /// Su tarjeta en Cuentas.
  final Widget Function(Credentials creds) card;

  /// Verdadero mientras su última sincronización haya fallado; null si la
  /// conexión no sincroniza por su cuenta.
  final ProviderListenable<bool>? failing;

  /// Lo que la app mantiene escuchado mientras está abierta (su refresco
  /// automático); null si no tiene.
  final ProviderListenable<void>? keepAlive;

  /// Su parte del refresco en segundo plano; no lanza. Null si no tiene.
  final Future<void> Function(Reader read)? backgroundSync;
}

/// Las conexiones con interfaz, en el orden del registro.
final kConnectionUis = <ConnectionUi>[
  ConnectionUi(
    connection: appleConnection,
    connected: (c) => c.apple != null,
    card: (c) => _AppleCard(
        current: c.apple, hasStored: c.hasAppleStored || c.apple != null),
  ),
  ConnectionUi(
    connection: googlePlayConnection,
    connected: (c) => c.google != null,
    card: (c) => _GoogleCard(current: c.google),
  ),
  ConnectionUi(
    connection: microsoftConnection,
    connected: (c) => c.microsoft != null,
    card: (c) => _MicrosoftCard(current: c.microsoft),
    listedWhenOff: false,
  ),
  ConnectionUi(
    connection: admobConnection,
    connected: (c) => c.admob != null,
    card: (_) => const AdMobCard(),
    failing: admobSyncFailedProvider,
    keepAlive: admobAutoRefreshProvider,
    backgroundSync: admobBackgroundSync,
  ),
];

class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creds = ref.watch(credentialsProvider);
    final l = context.l10n;
    return creds.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
          child: Text(Platform.isWindows
              ? l.windowsCredentialsReadError
              : l.keychainError(errorText(l, e)))),
      data: (c) => ListView(
        padding: const EdgeInsets.fromLTRB(
            DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
        children: [
          Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Una tarjeta por conexión del registro, en su orden.
                  for (final (i, ui) in kConnectionUis.indexed) ...[
                    if (i > 0) const SizedBox(height: DeskSpace.xl),
                    ui.card(c),
                  ],
                  if (ref.watch(icloudSyncSupportedProvider)) ...[
                    const SizedBox(height: DeskSpace.xl),
                    const IcloudSyncCard(),
                  ],
                  if (ref.watch(mcpSupportedProvider)) ...[
                    const SizedBox(height: DeskSpace.xl),
                    const McpCard(),
                  ],
                  const SizedBox(height: DeskSpace.md),
                  Row(children: [
                    Icon(Icons.lock_outline,
                        size: DeskSize.smallIcon,
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                    const SizedBox(width: DeskSpace.xs),
                    Expanded(
                      child: Text(
                          Platform.isWindows
                              ? l.windowsCredentialsStorage
                              : Platform.isIOS
                                  ? l.keysInIosKeychain
                                  : l.keysInKeychain,
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppleCard extends ConsumerStatefulWidget {
  const _AppleCard({this.current, required this.hasStored});
  final AppleCredentials? current;
  final bool hasStored;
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
  bool _picking = false;

  /// La persona pulsó «Cambiar». Sin cuenta guardada el formulario se ve
  /// siempre.
  bool _editing = false;
  bool get _showForm => _editing || widget.current == null;

  /// Deja el formulario como estaba guardado y vuelve al estado.
  void _cancelEdit() => setState(() {
        _issuer.text = widget.current?.issuerId ?? '';
        _keyId.text = widget.current?.keyId ?? '';
        _pem = null;
        _pemName = null;
        _status = null;
        _editing = false;
      });

  @override
  void dispose() {
    _issuer.dispose();
    _keyId.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_busy || _picking) return;
    setState(() => _picking = true);
    try {
      final f = await ref.read(credentialFilePickerProvider)(XTypeGroup(
        label: context.l10n.p8Key,
        extensions: const ['p8'],
        // File providers can classify .p8 differently, so check the extension
        // after selection instead of requiring an iOS-specific .p8 type.
        uniformTypeIdentifiers: defaultTargetPlatform == TargetPlatform.iOS
            ? const ['public.data']
            : null,
      ));
      if (!mounted || f == null) return;
      if (!f.name.toLowerCase().endsWith('.p8')) {
        setState(() => _status = (l) => l.chooseP8FileError);
        return;
      }
      final text = await readCredentialFile(f);
      if (!mounted) return;
      setState(() {
        _pem = text;
        _pemName = f.name;
        _status = null;
        final m = RegExp(r'AuthKey_([A-Z0-9]+)\.p8').firstMatch(f.name);
        if (m != null && _keyId.text.isEmpty) _keyId.text = m.group(1)!;
      });
    } catch (_) {
      if (mounted) setState(() => _status = (l) => l.credentialFileReadError);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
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
      if (mounted) {
        setState(() {
          _status = (l) => l.connectedAndSaved;
          _editing = false;
          _pem = null;
          _pemName = null;
        });
      }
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
    final l = context.l10n;
    final current = widget.current;
    final connected = current != null;
    final form = _showForm;
    final remove = widget.hasStored
        ? () => _removeCredentials(context, 'App Store Connect',
            () => ref.read(credentialsProvider.notifier).clearApple())
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskGroup(
          children: [
            AccountHeaderRow(
              icon: Icons.apple,
              title: 'App Store Connect',
              help: form ? l.appleKeyHelp : 'Key ID ${current!.keyId}',
              connected: connected,
              warning: accountHasWarning(ref, Store.apple),
            ),
            if (!form)
              AccountStatsRow(
                store: Store.apple,
                source: l.reportsVendorNumber,
                read: (d) => d.appleVendorNumber,
              )
            else ...[
              DeskRow(
                title: 'Issuer ID',
                trailing: SizedBox(
                  width: 300,
                  child: TextField(
                      controller: _issuer,
                      style: DeskType.technical,
                      decoration: const InputDecoration(hintText: 'Issuer ID')),
                ),
              ),
              DeskRow(
                title: 'Key ID',
                trailing: SizedBox(
                  width: 300,
                  child: TextField(
                      controller: _keyId,
                      style: DeskType.technical,
                      decoration: const InputDecoration(hintText: 'Key ID')),
                ),
              ),
              DeskRow(
                title: l.p8Key,
                subtitle: _pemName,
                trailing: OutlinedButton(
                  onPressed: _busy || _picking ? null : _pick,
                  child: Text(
                      connected && _pemName == null ? l.changeP8 : l.chooseP8),
                ),
              ),
              ReportAccessRow(
                title: l.reportsVendorNumber,
                help: l.reportsVendorHelp,
                fieldKey: const ValueKey('vendor-number'),
                read: (d) => d.appleVendorNumber,
                write: (d, v) => d.withReportAccess(
                    appleVendorNumber: v,
                    googleReportsBucket: d.googleReportsBucket),
                normalize: normalizeVendorNumber,
                isValid: isValidVendorNumber,
                invalidMessage: (l) => l.reportsVendorInvalid,
                check: (ref) {
                  final asc = ref.read(ascClientProvider);
                  if (asc == null) return null;
                  return (v) => checkAppleSalesAccess(asc, v, DateTime.now());
                },
                clearCopy: (library, vendor) => library.clearApple(vendor),
                accessKey: Store.apple.name,
              ),
            ],
          ],
        ),
        const SizedBox(height: DeskSpace.sm),
        AccountCardActions(
          onRemove: remove,
          secondary: form && connected
              ? TextButton(
                  onPressed: _busy ? null : _cancelEdit, child: Text(l.cancel))
              : null,
          primary: form
              ? FilledButton(
                  onPressed: _busy || _picking ? null : _save,
                  child: Text(l.testAndSave))
              : AccountChangeButton(
                  store: Store.apple,
                  onPressed: () => setState(() {
                        _editing = true;
                        _status = null;
                      })),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xs),
            child: SelectableText(_status!(l),
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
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

  /// La persona pulsó «Cambiar». Sin cuenta el formulario se ve siempre.
  bool _editing = false;

  Future<void> _pickAndSave() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final String json;
      try {
        final f = await ref.read(credentialFilePickerProvider)(XTypeGroup(
          label: 'JSON',
          extensions: const ['json'],
          uniformTypeIdentifiers: defaultTargetPlatform == TargetPlatform.iOS
              ? const ['public.json']
              : null,
        ));
        if (!mounted || f == null) return;
        if (!f.name.toLowerCase().endsWith('.json')) {
          setState(() => _status = (l) => l.invalidGoogleCredentialFile);
          return;
        }
        json = await readCredentialFile(f);
      } catch (_) {
        if (mounted) setState(() => _status = (l) => l.credentialFileReadError);
        return;
      }
      if (!mounted) return;
      final GoogleCredentials creds;
      try {
        creds = PlayClient.parseServiceAccount(json);
      } catch (_) {
        // JSON parse exceptions can quote the file contents.
        setState(() => _status = (l) => l.invalidGoogleCredentialFile);
        return;
      }
      setState(() => _status = (l) => l.testing);
      final client = PlayClient(creds);
      try {
        await client.authenticate();
      } finally {
        client.close();
      }
      if (!mounted) return;
      await ref.read(credentialsProvider.notifier).saveGoogle(json);
      if (mounted) {
        setState(() {
          _status = (l) => l.connectedAs(creds.clientEmail);
          _editing = false;
        });
      }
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
    final l = context.l10n;
    final current = widget.current;
    final form = _editing || current == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskGroup(
          children: [
            AccountHeaderRow(
              icon: Icons.android,
              title: 'Google Play Console',
              help: form ? l.googleKeyHelp : current.clientEmail,
              connected: current != null,
              warning: accountHasWarning(ref, Store.google),
            ),
            if (!form)
              AccountStatsRow(
                store: Store.google,
                source: l.reportsBucket,
                read: (d) => d.googleReportsBucket,
              )
            else ...[
              if (current != null)
                DeskRow(
                  title: l.account(current.clientEmail),
                ),
              ReportAccessRow(
                title: l.reportsBucket,
                help: l.reportsBucketHelp,
                fieldKey: const ValueKey('reports-bucket'),
                read: (d) => d.googleReportsBucket,
                write: (d, v) => d.withReportAccess(
                    appleVendorNumber: d.appleVendorNumber,
                    googleReportsBucket: v),
                normalize: normalizeReportsBucket,
                isValid: isValidReportsBucket,
                invalidMessage: (l) => l.reportsBucketInvalid,
                check: (ref) {
                  final play = ref.read(playClientProvider);
                  if (play == null) return null;
                  return (v) => checkGoogleReportsAccess(play, v);
                },
                clearCopy: (library, bucket) => library.clearGoogle(bucket),
                accessKey: Store.google.name,
              ),
            ],
            if (!form) FirebaseEstimateRow(email: current.clientEmail),
          ],
        ),
        const SizedBox(height: DeskSpace.sm),
        AccountCardActions(
          onRemove: current != null
              ? () =>
                  _removeCredentials(context, 'Google Play Console', () async {
                    // Lo leído de Google Analytics es de esta cuenta.
                    final estimates = ref.read(firstOpensProvider.notifier);
                    await ref.read(credentialsProvider.notifier).clearGoogle();
                    await estimates.forget(current.clientEmail);
                  })
              : null,
          secondary: form && current != null
              ? TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _editing = false;
                            _status = null;
                          }),
                  child: Text(l.cancel))
              : null,
          primary: form
              ? FilledButton.icon(
                  onPressed: _busy ? null : _pickAndSave,
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(
                      current != null ? l.changeJson : l.chooseJsonAndSave),
                )
              : AccountChangeButton(
                  store: Store.google,
                  onPressed: () => setState(() {
                        _editing = true;
                        _status = null;
                      })),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xs),
            child: SelectableText(_status!(l),
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}

/// Microsoft Store: la aplicación de Entra ID asociada a Partner Center.
/// Son tres textos (no hay archivo de clave), así que se escriben aquí.
class _MicrosoftCard extends ConsumerStatefulWidget {
  const _MicrosoftCard({this.current});
  final MicrosoftCredentials? current;
  @override
  ConsumerState<_MicrosoftCard> createState() => _MicrosoftCardState();
}

class _MicrosoftCardState extends ConsumerState<_MicrosoftCard> {
  late final _tenant =
      TextEditingController(text: widget.current?.tenantId ?? '');
  late final _client =
      TextEditingController(text: widget.current?.clientId ?? '');
  final _secret = TextEditingController();
  String Function(AppLocalizations)? _status;
  bool _busy = false;

  /// La persona pulsó «Cambiar». Sin cuenta el formulario se ve siempre.
  bool _editing = false;

  void _cancelEdit() => setState(() {
        _tenant.text = widget.current?.tenantId ?? '';
        _client.text = widget.current?.clientId ?? '';
        _secret.clear();
        _status = null;
        _editing = false;
      });

  @override
  void dispose() {
    _tenant.dispose();
    _client.dispose();
    _secret.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // La clave guardada no se enseña: sin escribir otra, se conserva.
    final secret = _secret.text.trim().isEmpty
        ? widget.current?.clientSecret ?? ''
        : _secret.text.trim();
    final creds =
        MicrosoftCredentials(_tenant.text.trim(), _client.text.trim(), secret);
    if (!creds.complete) {
      setState(() => _status = (l) => l.microsoftMissingFields);
      return;
    }
    setState(() {
      _busy = true;
      _status = (l) => l.testing;
    });
    try {
      await ref.read(credentialsProvider.notifier).saveMicrosoft(creds);
      ref.invalidate(microsoftAppsProvider);
      _secret.clear();
      if (mounted) {
        setState(() {
          _status = (l) => l.connectedAndSaved;
          _editing = false;
        });
      }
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
    final l = context.l10n;
    final connected = widget.current != null;
    Widget field(TextEditingController c, String hint, Key key,
            {bool obscure = false}) =>
        SizedBox(
          width: 300,
          child: TextField(
              key: key,
              controller: c,
              obscureText: obscure,
              style: DeskType.technical,
              decoration: InputDecoration(hintText: hint)),
        );
    final form = _editing || !connected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskGroup(
          children: [
            AccountHeaderRow(
              icon: Icons.window,
              title: 'Microsoft Partner Center',
              help: form
                  ? l.microsoftKeyHelp
                  : '${l.microsoftClientId}: ${widget.current!.clientId}',
              connected: connected,
              warning: accountHasWarning(ref, Store.microsoft),
            ),
            if (form) ...[
              DeskRow(
                title: l.microsoftTenantId,
                trailing: field(_tenant, l.microsoftTenantId,
                    const ValueKey('microsoft-tenant')),
              ),
              DeskRow(
                title: l.microsoftClientId,
                trailing: field(_client, l.microsoftClientId,
                    const ValueKey('microsoft-client')),
              ),
              DeskRow(
                title: l.microsoftClientSecret,
                subtitle: connected ? l.microsoftSecretKept : null,
                trailing: field(_secret, l.microsoftClientSecret,
                    const ValueKey('microsoft-secret'),
                    obscure: true),
              ),
            ],
          ],
        ),
        const SizedBox(height: DeskSpace.sm),
        AccountCardActions(
          onRemove: connected
              ? () => _removeCredentials(context, 'Microsoft Partner Center',
                  () => ref.read(credentialsProvider.notifier).clearMicrosoft())
              : null,
          secondary: form && connected
              ? TextButton(
                  onPressed: _busy ? null : _cancelEdit, child: Text(l.cancel))
              : null,
          primary: form
              ? FilledButton(
                  key: const ValueKey('microsoft-save'),
                  onPressed: _busy ? null : _save,
                  child: Text(l.testAndSave))
              : AccountChangeButton(
                  store: Store.microsoft,
                  onPressed: () => setState(() {
                        _editing = true;
                        _status = null;
                      })),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xs),
            child: SelectableText(_status!(l),
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}

/// Quita la cuenta [name] tras pedir confirmación: borrar la clave no se
/// puede deshacer desde la app (Manel, 2026-12-19).
Future<void> _removeCredentials(
    BuildContext context, String name, Future<void> Function() remove) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = context.l10n;
  if (!await confirmRemoveAccount(context, name)) return;
  try {
    await remove();
  } catch (error) {
    messenger.showSnackBar(
        SnackBar(content: Text(l.keychainError(errorText(l, error)))));
  }
}

/// Pregunta antes de quitar la cuenta [name]. Verdadero si se confirma.
Future<bool> confirmRemoveAccount(BuildContext context, String name) async {
  final l = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.removeAccountTitle(name)),
      content: SizedBox(width: 420, child: Text(l.removeAccountBody)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
        FilledButton(
            key: const ValueKey('confirm-remove-account'),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.remove)),
      ],
    ),
  );
  return ok == true;
}

/// «Cambiar»: abre el formulario de una cuenta ya guardada.
class AccountChangeButton extends StatelessWidget {
  const AccountChangeButton(
      {super.key, required this.store, required this.onPressed});
  final Store store;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: ValueKey('account-change-${store.name}'),
        onPressed: onPressed,
        icon: const Icon(Icons.edit_outlined, size: DeskSize.smallIcon),
        label: Text(context.l10n.accountChange),
      );
}

/// Fila de estado de las estadísticas del Resumen de una cuenta: si tiene
/// su dato de informes (número de vendedor, bucket) y si funciona. No
/// enseña el dato: para verlo o cambiarlo, «Cambiar».
class AccountStatsRow extends ConsumerWidget {
  const AccountStatsRow(
      {super.key,
      required this.store,
      required this.source,
      required this.read});
  final Store store;

  /// Qué dato las activa («Número de vendedor»).
  final String source;
  final String? Function(LocalData) read;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final on =
        read(ref.watch(localDataProvider).value ?? const LocalData()) != null;
    final warning = on && accountHasWarning(ref, store);
    final state = !on
        ? DeskCellState.absent
        : warning
            ? DeskCellState.missing
            : DeskCellState.same;
    return DeskRow(
      title: l.accountStats,
      subtitle: source,
      trailing: _AccountStatus(
          key: ValueKey('account-stats-${store.name}'),
          state: state,
          text: !on
              ? l.accountStatsOff
              : warning
                  ? l.accountStatsWarning
                  : l.accountStatsOn),
    );
  }
}

/// Si la cuenta de [store] tiene un aviso que la app ya conoce: los informes
/// no se pudieron descargar la última vez, o «Guardar y comprobar» dijo que
/// no hay permiso. No pregunta nada a la tienda.
bool accountHasWarning(WidgetRef ref, Store store) =>
    ref.watch(metricsSyncErrorProvider.select((e) => e.containsKey(store))) ||
    ref.watch(reportAccessResultProvider.select((r) => r[store.name])) ==
        ReportAccess.noPermission;

/// First row of an account group (App Store, Google Play, AdMob): the
/// account, what its key is, and whether it is connected.
class AccountHeaderRow extends StatelessWidget {
  const AccountHeaderRow({
    super.key,
    required this.icon,
    required this.title,
    required this.help,
    required this.connected,
    this.connectedText,
    this.disconnectedText,
    this.warning = false,
    this.failing = false,
  });

  final IconData icon;
  final String title, help;
  final bool connected;

  /// Conectada, pero con un aviso (informes sin permiso o sin descargar).
  final bool warning;

  /// Conectada, pero lo último que hizo falló.
  final bool failing;

  /// El texto del estado, si no es «Conectado» / «No conectado».
  final String? connectedText, disconnectedText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DeskRow(
      leading: Container(
        width: DeskSize.button,
        height: DeskSize.button,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(DeskRadius.md),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Icon(icon, size: DeskSize.largeIcon - 4),
      ),
      title: title,
      titleStyle: theme.textTheme.titleMedium,
      subtitle: help,
      trailing: _AccountStatus(
          state: !connected
              ? DeskCellState.absent
              : failing
                  ? DeskCellState.problem
                  : warning
                      ? DeskCellState.missing
                      : DeskCellState.same,
          text: !connected
              ? disconnectedText ?? context.l10n.notConnected
              : failing
                  ? context.l10n.accountFailing
                  : warning
                      ? context.l10n.accountWarning
                      : connectedText ?? context.l10n.connected),
    );
  }
}

/// Estado de una cuenta: punto y píldora con los colores de las pantallas
/// de revisión.
class _AccountStatus extends StatelessWidget {
  const _AccountStatus({super.key, required this.state, required this.text});
  final DeskCellState state;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (state != DeskCellState.absent) ...[
        DeskStatusDot(state: state),
        const SizedBox(width: DeskSpace.xxs),
      ],
      Flexible(child: DeskStatusPill(state: state, label: text)),
    ]);
  }
}

/// Actions under an account group: remove on the leading side, the main
/// actions on the trailing side.
class AccountCardActions extends StatelessWidget {
  const AccountCardActions(
      {super.key,
      required this.primary,
      this.secondary,
      this.onRemove,
      this.removeLabel});

  final Widget primary;

  /// Botón junto al principal (p. ej. «Cancelar» mientras se cambia).
  final Widget? secondary;
  final VoidCallback? onRemove;

  /// Text of the remove button; «Eliminar» when null.
  final String? removeLabel;

  @override
  Widget build(BuildContext context) => Row(children: [
        if (onRemove != null)
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: onRemove,
            child: Text(removeLabel ?? context.l10n.remove),
          ),
        const Spacer(),
        if (secondary != null) ...[
          secondary!,
          const SizedBox(width: DeskSpace.xs),
        ],
        primary,
      ]);
}
