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
import 'accounts_page.dart'
    show
        AccountCardActions,
        AccountHeaderRow,
        credentialFilePickerProvider,
        readCredentialFile;
import 'admob_association.dart';

// Tarjeta de AdMob en Ajustes → Cuentas (spec admob-ciclo2, widgets-anuncios).
// El enlace de macOS y Windows abre Google en el navegador; iOS importa la
// credencial del Mac y trae el histórico por sí mismo. La credencial vive en
// el llavero (cuenta `admob.credentials`).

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

/// Guarda [json] (la credencial de AdMob) donde elija el usuario, para
/// «Importar desde el Mac» en el iPhone. Devuelve la ruta, o null si cancela.
final admobExportProvider =
    Provider<Future<String?> Function(String json)>((ref) => (json) async {
          final loc = await getSaveLocation(
            suggestedName: 'admob-credential.json',
            acceptedTypeGroups: const [
              XTypeGroup(label: 'JSON', extensions: ['json'])
            ],
          );
          if (loc == null) return null;
          await writePrivateFile(loc.path, json);
          return loc.path;
        });

/// Escribe [content] en [path] de modo que solo lo lea su dueño (600 en macOS):
/// se cierran los permisos antes de escribir el secreto, también si el fichero
/// ya existía. En Windows manda la carpeta elegida.
Future<void> writePrivateFile(String path, String content) async {
  final file = File(path);
  if (!Platform.isWindows) {
    if (!await file.exists()) await file.create();
    final r = await Process.run('chmod', ['600', path]);
    if (r.exitCode != 0) {
      throw FileSystemException('No se pudieron cerrar los permisos', path);
    }
  }
  await file.writeAsString(content, flush: true);
}

/// macOS y Windows enlazan con el navegador; iOS solo importa desde el Mac.
bool admobCanLink({required bool macOS, required bool windows}) =>
    macOS || windows;

/// Verdadero donde se enlaza con el navegador (macOS y Windows).
final admobOnMacProvider = Provider<bool>((ref) =>
    admobCanLink(macOS: Platform.isMacOS, windows: Platform.isWindows));

/// iOS no enlaza, pero trae el histórico con la credencial importada.
bool admobCanSync({required bool linkable, required bool ios}) =>
    linkable || ios;

/// Verdadero donde se trae el histórico de AdMob: lo que enlaza y iOS.
final admobCanSyncProvider = Provider<bool>((ref) =>
    admobCanSync(linkable: ref.watch(admobOnMacProvider), ios: Platform.isIOS));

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

/// Trae el histórico con [creds] y lo guarda. Devuelve el error, o null. Sin
/// capacidad de traerlo (ni macOS, ni Windows, ni iOS), no hace nada.
final admobSyncProvider =
    Provider<Future<Object?> Function(AdMobCredentials)>((ref) {
  return (creds) async {
    if (!ref.read(admobCanSyncProvider)) return null;
    final local = ref.read(admobLocalHistoryProvider);
    final saved = await local.read();
    final r = await syncAds(AdMobClient(creds), saved,
        publisherId: creds.publisherId, now: DateTime.now());
    if (r.error == null) {
      await local.write(r.history);
      // Lo que lee la app y los widgets se relee del disco en la próxima vez.
      ref.invalidate(admobHistoryProvider);
      ref.invalidate(admobLastSyncProvider);
    }
    return r.error;
  };
});

/// Como [admobSyncProvider], pero una sola petición a la vez: si ya hay una
/// en marcha con la misma cuenta (la automática y «Actualizar»), se usa esa;
/// con otra cuenta (un enlace nuevo), se espera a que acabe y se pide aparte.
final admobSyncOnceProvider =
    Provider<Future<Object?> Function(AdMobCredentials)>((ref) {
  ({AdMobCredentials creds, Future<Object?> done})? running;
  bool same(AdMobCredentials a, AdMobCredentials b) =>
      a.publisherId == b.publisherId && a.refreshToken == b.refreshToken;
  Future<Object?> start(AdMobCredentials creds) {
    final started = ref.read(admobSyncProvider)(creds);
    final mine = (creds: creds, done: started);
    running = mine;
    return started.whenComplete(() {
      if (identical(running, mine)) running = null;
    });
  }

  Future<Object?> once(AdMobCredentials creds) async {
    final current = running;
    if (current == null) return start(creds);
    if (same(current.creds, creds)) return current.done;
    try {
      await current.done;
    } catch (_) {
      // El fallo de la otra cuenta no es de esta.
    }
    return once(creds);
  }

  return once;
});

/// El histórico de AdMob: en macOS, la copia que comparten la CLI y el MCP;
/// en Windows e iOS, la carpeta de datos de la app.
LocalAdHistory admobLocalHistoryFor({
  required bool windows,
  bool ios = false,
  ReportCacheStore Function()? appStore,
  Future<String?> Function()? publisher,
}) {
  if (!windows && !ios) {
    return LocalAdHistory.macOS(readSecret: CredentialWriter.read);
  }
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
final admobLocalHistoryProvider = Provider<LocalAdHistory>((ref) =>
    admobLocalHistoryFor(windows: Platform.isWindows, ios: Platform.isIOS));

/// Verdadero si la última sincronización de AdMob de esta sesión falló
/// (la barra lateral la pinta en rojo).
final admobSyncFailedProvider =
    NotifierProvider<ValueState<bool>, bool>(() => ValueState(false));

/// Si toca pedir a AdMob: nunca se ha leído o lo guardado tiene más de
/// [kMetricsHistoryLife], como las tiendas.
bool admobSyncDue(AdHistory? saved, DateTime now) {
  final at = saved?.syncedAt;
  return at == null || now.difference(at) > kMetricsHistoryLife;
}

/// Mientras se escucha y hay cuenta de AdMob (donde se trae el histórico), la
/// actualiza al empezar si toca y después cada [kMetricsAutoRefresh]. Un fallo
/// deja [admobSyncFailedProvider] en verdadero.
final admobAutoRefreshProvider = Provider<void>((ref) {
  if (!ref.watch(admobCanSyncProvider)) return;
  final creds = ref.watch(admobCredentialsProvider).value;
  if (creds == null) return;
  var closed = false;
  Future<void> run() async {
    if (closed || ref.read(admobLinkingProvider)) return;
    final saved = await ref.read(admobLocalHistoryProvider).read();
    if (closed || !admobSyncDue(saved, ref.read(overviewClockProvider)())) {
      return;
    }
    final err = await ref.read(admobSyncOnceProvider)(creds);
    if (closed) return;
    if (err != null) {
      debugPrint('AdMob: la actualización falló: ${err.runtimeType}');
    }
    ref.read(admobSyncFailedProvider.notifier).value = err != null;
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
final admobLinkingProvider =
    NotifierProvider<ValueState<bool>, bool>(() => ValueState(false));

final admobLastSyncProvider = FutureProvider<DateTime?>((ref) async {
  if (!ref.watch(admobCanSyncProvider)) return null;
  if (ref.watch(admobCredentialsProvider).value == null) return null;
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
    ref.read(admobLinkingProvider.notifier).value = true;
    try {
      final fresh = await ref.read(admobLinkProvider)();
      await ref.read(admobVaultProvider).save(fresh);
      _refresh(ref);
      final err = await ref.read(admobSyncOnceProvider)(fresh);
      ref.read(admobSyncFailedProvider.notifier).value = err != null;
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
      ref.read(admobLinkingProvider.notifier).value = false;
    }
    _refresh(ref);
  }

  Future<void> _importFromMac(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    try {
      final file = await ref.read(credentialFilePickerProvider)(
          // iOS no abre el selector sin un tipo del sistema (UTI).
          const XTypeGroup(
              label: 'JSON',
              extensions: ['json'],
              uniformTypeIdentifiers: ['public.json']));
      if (file == null) return;
      // Una credencial ocupa menos de 1 KB: un fichero grande no lo es.
      if (await file.length() > 64 * 1024) throw const FormatException('size');
      final parsed = AdMobCredentials.parse(await readCredentialFile(file));
      await ref.read(admobVaultProvider).save(parsed);
    } on FormatException {
      if (context.mounted) _snack(context, l.admobNoMacCredential);
    } on TimeoutException {
      if (context.mounted) _snack(context, l.credentialFileReadError);
    } catch (e) {
      if (context.mounted) {
        _snack(context, l.admobLinkFailed(errorText(l, e)));
      }
    }
    _refresh(ref);
  }

  /// Exporta la credencial para el iPhone, tras avisar de lo que lleva.
  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final c = creds;
    if (c == null) return;
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.admobExportTitle),
        content: Text(l.admobExportBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.admobExport)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final path = await ref.read(admobExportProvider)(jsonEncode(c.toJson()));
      if (path != null && context.mounted) {
        _snack(context, l.admobExported(path));
      }
    } catch (e) {
      if (context.mounted) {
        _snack(context, l.admobExportFailed(errorText(l, e)));
      }
    }
  }

  Future<void> _update(BuildContext context, WidgetRef ref) async {
    final c = creds;
    if (c == null) return;
    final err = await ref.read(admobSyncOnceProvider)(c);
    ref.read(admobSyncFailedProvider.notifier).value = err != null;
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
    final onMac = ref.watch(admobOnMacProvider);
    final canSync = ref.watch(admobCanSyncProvider);
    final last = ref.watch(admobLastSyncProvider);
    final linking = ref.watch(admobLinkingProvider);
    final c = creds;
    final when = last.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskGroup(
          children: [
            AccountHeaderRow(
              icon: Icons.campaign_outlined,
              title: l.admobTitle,
              help: l.admobHelp,
              connected: c != null,
              failing: ref.watch(admobSyncFailedProvider),
            ),
            if (c != null) ...[
              DeskRow(title: l.admobPublisher(c.publisherId)),
              DeskRow(
                title: l.admobLastUpdate(when == null
                    ? l.admobNever
                    : DateFormat.yMd(l.localeName)
                        .add_Hm()
                        .format(when.toLocal())),
              ),
              if (canSync)
                DeskRow(
                  title: l.admobAssociateTitle,
                  trailing: TextButton(
                    onPressed: () => showAdMobAssociationDialog(context),
                    child: Text(l.admobAssociate),
                  ),
                ),
              if (onMac)
                DeskRow(
                  title: l.admobExportRow,
                  subtitle: l.admobExportHelp,
                  trailing: TextButton(
                    onPressed: () => _export(context, ref),
                    child: Text(l.admobExport),
                  ),
                ),
            ],
            if (c == null && linking)
              DeskRow(
                title: l.admobWaitingGoogle,
                trailing: TextButton(
                  onPressed: () =>
                      ref.read(admobLinkSessionProvider).cancel?.call(),
                  child: Text(l.cancel),
                ),
              ),
          ],
        ),
        SizedBox(height: DeskSpace.sm),
        AccountCardActions(
          onRemove: c != null ? () => _unlink(context, ref) : null,
          removeLabel: l.admobUnlink,
          primary: c == null
              ? FilledButton.icon(
                  onPressed: linking
                      ? null
                      : () => onMac
                          ? _link(context, ref)
                          : _importFromMac(context, ref),
                  icon: Icon(onMac ? Icons.link : Icons.download_outlined),
                  label: Text(onMac ? l.admobLink : l.admobImportFromMac),
                )
              : canSync
                  ? FilledButton.icon(
                      onPressed: () => _update(context, ref),
                      icon: const Icon(Icons.refresh),
                      label: Text(l.admobUpdate),
                    )
                  : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// Trae AdMob si este equipo lo trae y toca (como al abrir la app). No lanza:
/// un fallo queda en la tarjeta de AdMob y no toca las cifras de las tiendas.
Future<void> admobBackgroundSync(Reader read) async {
  try {
    if (!read(admobCanSyncProvider)) return;
    final creds = (await read(credentialsProvider.future)).admob;
    if (creds == null) return;
    final saved = await read(admobLocalHistoryProvider).read();
    if (!admobSyncDue(saved, read(overviewClockProvider)())) return;
    final err = await read(admobSyncOnceProvider)(creds);
    read(admobSyncFailedProvider.notifier).value = err != null;
  } catch (e) {
    deskLogger('app')
        .warning('refresco en segundo plano: AdMob ${e.runtimeType}');
  }
}
