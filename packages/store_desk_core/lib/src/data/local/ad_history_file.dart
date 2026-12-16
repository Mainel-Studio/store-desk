// Dónde se guarda el histórico de AdMob (spec ingresos-admob): en la copia
// local de informes, en el espacio de la cuenta de AdMob. La cuenta sale de
// la credencial guardada en el llavero.

import 'dart:convert';
import 'dart:io';

import '../../core/ad_history.dart';
import '../../core/keychain.dart';
import '../../adapters/admob/admob_client.dart';
import '../../domain/report_library.dart';
import 'report_cache_file.dart';
import 'mac_paths.dart';

/// Cuenta del llavero con la credencial de AdMob (JSON de
/// [AdMobCredentials]).
const kAdMobKeychainAccount = 'admob.credentials';

const _key = 'ad-history';

class LocalAdHistory {
  LocalAdHistory(this.store, this.publisher);

  final ReportCacheStore store;

  /// La cuenta de AdMob, o null si no hay ninguna enlazada.
  final Future<String?> Function() publisher;

  /// La copia de la app de macOS, que comparten la CLI y el MCP. La cuenta se
  /// lee con [readSecret]: la app pasa su lectura nativa del llavero, que no
  /// muestra el aviso de macOS; la CLI y el MCP aparte usan [Keychain.read].
  factory LocalAdHistory.macOS(
      {Future<String?> Function(String account) readSecret = Keychain.read}) {
    return LocalAdHistory(
      FileReportCacheStore(
          Directory('${storeDeskSupportDirForThisUser()}/report_cache')),
      () async {
        final raw = await readSecret(kAdMobKeychainAccount);
        if (raw == null) return null;
        try {
          return AdMobCredentials.parse(raw).publisherId;
        } on FormatException {
          return null;
        }
      },
    );
  }

  /// Lo guardado, o null si no hay cuenta, ni histórico, o está dañado.
  Future<AdHistory?> read() async {
    final pub = await publisher();
    if (pub == null) return null;
    final raw = await store.read(admobReportSpace(pub), _key);
    if (raw == null) return null;
    try {
      final h = AdHistory.fromJson(jsonDecode(raw));
      return h.publisherId == pub ? h : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> write(AdHistory history) => store.write(
      admobReportSpace(history.publisherId),
      _key,
      jsonEncode(history.toJson()));
}
