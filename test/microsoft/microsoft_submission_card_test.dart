import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/versions/microsoft_submission_card.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

const _app = LinkedApp(id: 'a1', name: 'Store Desk', microsoftStoreId: '9N1');

void main() {
  testWidgets('Versiones › Microsoft: envío pendiente y enviar a certificación',
      (tester) async {
    final sent = <String>[];
    var status = 'PendingCommit';
    final client = MsClient(const MicrosoftCredentials('t', 'c', 's'),
        httpClient: MockClient((r) async {
      if (r.url.host == 'login.microsoftonline.com') {
        return http.Response(
            jsonEncode({'access_token': 'x', 'expires_in': '3600'}), 200);
      }
      sent.add('${r.method} ${r.url.path}');
      final p = r.url.path;
      if (p.endsWith('/commit')) {
        status = 'CommitStarted';
        return http.Response(jsonEncode({'status': 'CommitStarted'}), 202);
      }
      if (p.endsWith('/applications/9N1')) {
        return http.Response(
            jsonEncode({
              'id': '9N1',
              'pendingApplicationSubmission': {'id': '200'},
            }),
            200);
      }
      return http.Response(
          jsonEncode({
            'id': '200',
            'status': status,
            'targetPublishMode': 'Manual',
            'applicationPackages': [
              {'fileName': 'StoreDesk.msix', 'version': '1.0.3.0'}
            ],
          }),
          200);
    }));
    final store = _MemoryStore(const LocalData(apps: [_app]));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        msClientProvider.overrideWithValue(client),
      ],
      child: MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: const Scaffold(body: MicrosoftSubmissionCard(app: _app)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('sin enviar'), findsOneWidget);
    expect(find.textContaining('StoreDesk.msix'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ms-commit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ms-confirm')), findsOneWidget);
    expect(sent.where((s) => s.endsWith('/commit')), isEmpty);
    await tester.tap(find.byKey(const ValueKey('ms-confirm-ok')));
    await tester.pumpAndSettle();
    expect(sent,
        contains('POST /v1.0/my/applications/9N1/submissions/200/commit'));
    expect(find.text('Enviado a certificación.'), findsOneWidget);
    expect(store.data.history.single.store, Store.microsoft);
    expect(store.data.history.single.changed, 1);
  });
}
