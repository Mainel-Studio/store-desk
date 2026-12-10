import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../credential_writer.dart';
import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../data/local/report_cache.dart';
import '../../widget_bridge.dart' show kMetricsAutoRefresh;
import '../overview/overview_provider.dart'
    show kMetricsHistoryLife, overviewClockProvider;
import 'accounts_page.dart' show credentialFilePickerProvider;
import 'admob_association.dart';

// Tarjeta de AdMob en Ajustes → Cuentas (spec admob-ciclo2). El enlace de
// macOS y Windows abre Google en el navegador; iOS importa la credencial del Mac. La
// credencial vive en el llavero (cuenta `admob.credentials`).

/// Cliente OAuth de escritorio, pasado al compilar (no se versiona).
const kAdMobOAuthClientId = String.fromEnvironment('ADMOB_OAUTH_CLIENT_ID');
const kAdMobOAuthClientSecret =
    String.fromEnvironment('ADMOB_OAUTH_CLIENT_SECRET');

/// La compilación no trae el cliente OAuth: no se puede enlazar.
class AdMobNoClientException implements Exception {
  const AdMobNoClientException();
}

/// Dónde se guarda la credencial. Seam para los tests. La lectura va por
/// [credentialsProvider].
abstract interface class AdMobVault {
  Future<void> save(AdMobCredentials credentials);
  Future<void> remove();
}

class KeychainAdMobVault implements AdMobVault {
  @override
  Future<void> save(AdMobCredentials credentials) => CredentialWriter.write(
      CredentialWriter.admobCredentials, jsonEncode(credentials.toJson()));

  @override
  Future<void> remove() =>
      CredentialWriter.delete(CredentialWriter.admobCredentials);
}

/// macOS y Windows enlazan con el navegador; iOS solo importa desde el Mac.
bool admobCanLink({required bool macOS, required bool windows}) =>
    macOS || windows;

/// Verdadero donde se enlaza y se trae el histórico (macOS y Windows).
final admobOnMacProvider = Provider<bool>((ref) =>
    admobCanLink(macOS: Platform.isMacOS, windows: Platform.isWindows));

final admobVaultProvider = Provider<AdMobVault>((ref) => KeychainAdMobVault());

/// La credencial de AdMob guardada, o null si no está enlazada.
final admobCredentialsProvider = Provider<AsyncValue<AdMobCredentials?>>(
    (ref) => ref.watch(credentialsProvider).whenData((c) => c.admob));

/// El programa que abre [url] en el navegador del sistema. Sin shell: la
/// URL va como un solo argumento.
(String, List<String>) browserCommand(Uri url, {required bool windows}) =>
    windows
        ? ('rundll32', ['url.dll,FileProtocolHandler', url.toString()])
        : ('/usr/bin/open', [url.toString()]);

Future<void> _openInBrowser(Uri url) async {
  final (exe, args) = browserCommand(url, windows: Platform.isWindows);
  await Process.run(exe, args);
}

/// El enlace en curso: cómo cortar su espera, o null si no hay ninguno.
class AdMobLinkSession {
  Future<void> Function()? cancel;
}

final admobLinkSessionProvider =
    Provider<AdMobLinkSession>((ref) => AdMobLinkSession());

final admobLinkProvider = Provider<Future<AdMobCredentials> Function()>((ref) {
  return () {
    if (kAdMobOAuthClientId.isEmpty || kAdMobOAuthClientSecret.isEmpty) {
      throw const AdMobNoClientException();
    }
    final oauth = AdMobOAuth(
      clientId: kAdMobOAuthClientId,
      clientSecret: kAdMobOAuthClientSecret,
      openBrowser: _openInBrowser,
    );
    return startAdMobLink(oauth, ref.read(admobLinkSessionProvider));
  };
});

/// Deja en [session] cómo cancelar [oauth] y empieza el enlace.
Future<AdMobCredentials> startAdMobLink(
    AdMobOAuth oauth, AdMobLinkSession session) {
  session.cancel = oauth.cancel;
  return oauth.link();
}

/// Trae el histórico con [creds] y lo guarda. Devuelve el error, o null. En
/// iOS no hace nada: el histórico se trae desde el Mac.
final admobSyncProvider =
    Provider<Future<Object?> Function(AdMobCredentials)>((ref) {
  return (creds) async {
    if (!ref.read(admobOnMacProvider)) return null;
    final local = ref.read(admobLocalHistoryProvider);
    final saved = await local.read();
    final r = await syncAds(AdMobClient(creds), saved,
        publisherId: creds.publisherId, now: DateTime.now());
    if (r.error == null) await local.write(r.history);
    return r.error;
  };
});

/// El histórico de AdMob: en macOS, la copia que comparten la CLI y el MCP;
/// en Windows, la carpeta de datos de la app.
LocalAdHistory admobLocalHistoryFor({
  required bool windows,
  ReportCacheStore Function()? appStore,
  Future<String?> Function()? publisher,
}) {
  if (!windows) return LocalAdHistory.macOS();
  return LocalAdHistory(
    (appStore ?? AppReportCacheStore.new)(),
    publisher ??
        () async {
          final raw =
              await CredentialWriter.read(CredentialWriter.admobCredentials);
          if (raw == null) return null;
          try {
            return AdMobCredentials.parse(raw).publisherId;
          } on FormatException {
            return null;
          }
        },
  );
}

/// El histórico de AdMob de este equipo. Seam para los tests.
final admobLocalHistoryProvider = Provider<LocalAdHistory>(
    (ref) => admobLocalHistoryFor(windows: Platform.isWindows));

/// Verdadero si la última sincronización de AdMob de esta sesión falló
/// (la barra lateral la pinta en rojo).
final admobSyncFailedProvider = StateProvider<bool>((ref) => false);

/// Si toca pedir a AdMob: nunca se ha leído o lo guardado tiene más de
/// [kMetricsHistoryLife], como las tiendas.
bool admobSyncDue(AdHistory? saved, DateTime now) {
  final at = saved?.syncedAt;
  return at == null || now.difference(at) > kMetricsHistoryLife;
}

/// Mientras se escucha y hay cuenta de AdMob (macOS y Windows), la actualiza
/// al empezar si toca y después cada [kMetricsAutoRefresh]. Un fallo deja
/// [admobSyncFailedProvider] en verdadero.
final admobAutoRefreshProvider = Provider<void>((ref) {
  if (!ref.watch(admobOnMacProvider)) return;
  final creds = ref.watch(admobCredentialsProvider).valueOrNull;
  if (creds == null) return;
  var closed = false;
  Future<void> run() async {
    if (closed || ref.read(admobLinkingProvider)) return;
    final saved = await ref.read(admobLocalHistoryProvider).read();
    if (closed || !admobSyncDue(saved, ref.read(overviewClockProvider)())) {
      return;
    }
    final err = await ref.read(admobSyncProvider)(creds);
    if (closed) return;
    if (err != null) {
      debugPrint('AdMob: la actualización falló: ${err.runtimeType}');
    }
    ref.read(admobSyncFailedProvider.notifier).state = err != null;
    ref.invalidate(admobLastSyncProvider);
    ref.invalidate(admobHistoryProvider);
  }

  final first = Timer(Duration.zero, run);
  final every = Timer.periodic(kMetricsAutoRefresh, (_) => run());
  ref.onDispose(() {
    closed = true;
    first.cancel();
    every.cancel();
  });
});

/// Verdadero mientras se espera a que Google devuelva la vuelta del enlace.
final admobLinkingProvider = StateProvider<bool>((ref) => false);

final admobLastSyncProvider = FutureProvider<DateTime?>((ref) async {
  if (!ref.watch(admobOnMacProvider)) return null;
  if (ref.watch(admobCredentialsProvider).valueOrNull == null) return null;
  return (await ref.watch(admobLocalHistoryProvider).read())?.syncedAt;
});

class AdMobCard extends ConsumerWidget {
  const AdMobCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creds = ref.watch(admobCredentialsProvider);
    return creds.when(
      loading: () => SizedBox(height: DeskSize.button),
      error: (e, _) =>
          Text(context.l10n.keychainError(errorText(context.l10n, e))),
      data: (c) => _AdMobBody(creds: c),
    );
  }
}

class _AdMobBody extends ConsumerWidget {
  const _AdMobBody({required this.creds});

  final AdMobCredentials? creds;

  void _refresh(WidgetRef ref) {
    ref.invalidate(credentialsProvider);
    ref.invalidate(admobLastSyncProvider);
  }

  String _errorFor(AppLocalizations l, Object e, {required bool update}) {
    if (e is ApiException && e.text?.code == CoreCode.adMobRelink) {
      return l.admobRelink;
    }
    if (e is AdMobNoClientException) return l.admobNoClient;
    final text = e is AdMobLinkException ? e.message : errorText(l, e);
    return update ? l.admobUpdateFailed(text) : l.admobLinkFailed(text);
  }

  void _snack(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _link(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    ref.read(admobLinkingProvider.notifier).state = true;
    try {
      final fresh = await ref.read(admobLinkProvider)();
      await ref.read(admobVaultProvider).save(fresh);
      _refresh(ref);
      final err = await ref.read(admobSyncProvider)(fresh);
      ref.read(admobSyncFailedProvider.notifier).state = err != null;
      if (err != null && context.mounted) {
        _snack(context, _errorFor(l, err, update: true));
      }
    } on AdMobLinkException catch (e) {
      // Cancelar a propósito no es un fallo: no se avisa.
      if (e.reason == AdMobLinkReason.cancelled &&
          e.message == 'Se canceló el enlace.') {
        return;
      }
      // Estos mensajes son textos fijos, sin código, token ni secreto.
      debugPrint('AdMob: el enlace falló: ${e.reason.name}: ${e.message}');
      if (context.mounted) _snack(context, _errorFor(l, e, update: false));
    } catch (e) {
      // Otros errores pueden llevar trozos de la respuesta: solo el tipo.
      debugPrint('AdMob: el enlace falló: ${e.runtimeType}');
      if (context.mounted) _snack(context, _errorFor(l, e, update: false));
    } finally {
      ref.read(admobLinkSessionProvider).cancel = null;
      ref.read(admobLinkingProvider.notifier).state = false;
    }
    _refresh(ref);
  }

  Future<void> _importFromMac(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    try {
      final file = await ref.read(credentialFilePickerProvider)(
          const XTypeGroup(label: 'JSON', extensions: ['json']));
      if (file == null) return;
      final parsed = AdMobCredentials.parse(await file.readAsString());
      await ref.read(admobVaultProvider).save(parsed);
    } on FormatException {
      if (context.mounted) _snack(context, l.admobNoMacCredential);
    } catch (e) {
      if (context.mounted) {
        _snack(context, l.admobLinkFailed(errorText(l, e)));
      }
    }
    _refresh(ref);
  }

  Future<void> _update(BuildContext context, WidgetRef ref) async {
    final c = creds;
    if (c == null) return;
    final err = await ref.read(admobSyncProvider)(c);
    ref.read(admobSyncFailedProvider.notifier).state = err != null;
    if (context.mounted && err != null) {
      _snack(context, _errorFor(context.l10n, err, update: true));
    }
    ref.invalidate(admobLastSyncProvider);
  }

  Future<void> _unlink(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.admobUnlinkTitle),
        content: Text(l.admobUnlinkBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.admobUnlink)),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(admobVaultProvider).remove();
    _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final onMac = ref.watch(admobOnMacProvider);
    final last = ref.watch(admobLastSyncProvider);
    final linking = ref.watch(admobLinkingProvider);
    final c = creds;
    return Container(
      padding: EdgeInsets.all(DeskSpace.md),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child: Text(l.admobTitle, style: theme.textTheme.titleMedium)),
            DeskStatusLabel(
                on: c != null, text: c != null ? l.connected : l.notConnected),
          ]),
          SizedBox(height: DeskSpace.xxs),
          Text(l.admobHelp, style: theme.textTheme.bodySmall),
          if (c != null) ...[
            SizedBox(height: DeskSpace.xs),
            Text(l.admobPublisher(c.publisherId)),
            Text(l.admobLastUpdate(last.valueOrNull == null
                ? l.admobNever
                : DateFormat.yMd(l.localeName)
                    .add_Hm()
                    .format(last.valueOrNull!.toLocal()))),
            if (!onMac) Text(l.admobDataOnMac),
          ],
          if (c == null && linking) ...[
            SizedBox(height: DeskSpace.xs),
            Row(children: [
              Expanded(
                child: Text(l.admobWaitingGoogle,
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(admobLinkSessionProvider).cancel?.call(),
                child: Text(l.cancel),
              ),
            ]),
          ],
          SizedBox(height: DeskSpace.md),
          Row(children: [
            if (c != null)
              TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error),
                onPressed: () => _unlink(context, ref),
                child: Text(l.admobUnlink),
              ),
            const Spacer(),
            if (c != null && onMac) ...[
              TextButton(
                onPressed: () => showAdMobAssociationDialog(context),
                child: Text(l.admobAssociate),
              ),
              OutlinedButton(
                onPressed: () => _update(context, ref),
                child: Text(l.admobUpdate),
              ),
            ],
            if (c == null)
              FilledButton(
                onPressed: linking
                    ? null
                    : () => onMac
                        ? _link(context, ref)
                        : _importFromMac(context, ref),
                child: Text(onMac ? l.admobLink : l.admobImportFromMac),
              ),
          ]),
        ],
      ),
    );
  }
}
