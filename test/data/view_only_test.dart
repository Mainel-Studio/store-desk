import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/local_repositories.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Modo consulta (spec modo-consulta): con la misma clave, los clientes de las
// tiendas leen pero no envían ningún cambio.

class _Store extends LocalStore {
  LocalData data = const LocalData();
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _Creds extends CredentialsNotifier {
  _Creds(this.creds);
  final Credentials creds;
  @override
  Future<Credentials> build() async => creds;
}

final _blocked = throwsA(isA<ApiException>()
    .having((e) => e.text?.code, 'código', CoreCode.viewOnly));

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  late List<String> sent;
  late bool viewOnly;
  late http.Client net;

  setUp(() {
    sent = [];
    viewOnly = true;
    net = MockClient((r) async {
      sent.add('${r.method} ${r.url.path}');
      return http.Response(
          jsonEncode({
            // Google lo manda como número; Entra ID, como texto.
            'access_token': 't',
            'expires_in': 3600,
            'id': 'e1',
            'data': <Object>[],
          }),
          200);
    });
  });

  Future<void> noWait(Duration _) async {}

  test('App Store: ni peticiones ni subidas; leer sí', () async {
    final asc = AscClient(AppleCredentials('i', 'k', keys.ecPem),
        httpClient: net, retryDelay: noWait, viewOnly: () => viewOnly);
    const url = 'https://api.appstoreconnect.apple.com/v1/x';
    for (final m in ['POST', 'PATCH', 'DELETE']) {
      await expectLater(asc.send(WriteRequest(m, url, const {})), _blocked);
    }
    await expectLater(asc.uploadParts(const [], const []), _blocked);
    expect(sent, isEmpty);

    await asc.listApps();
    expect(sent, ['GET /v1/apps']);

    // Se pregunta en cada envío: activar la edición no crea otro cliente.
    viewOnly = false;
    await asc.send(const WriteRequest('PATCH', url, {}));
    expect(sent.last, 'PATCH /v1/x');
  });

  test('Google Play: nada de cambios, subidas ni Play Games', () async {
    final play = PlayClient(
        GoogleCredentials(
            'a@b.c', keys.rsaPem, 'https://oauth2.googleapis.com/token'),
        httpClient: net,
        retryDelay: noWait,
        viewOnly: () => viewOnly);
    const base =
        'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';
    await expectLater(
        play.send(const WriteRequest('POST', '$base/p/edits/e:commit', {})),
        _blocked);
    await expectLater(
        play.uploadShot('p', 'e', 'es', 'icon', const [], 'image/png'),
        _blocked);
    await expectLater(
        play.uploadBundle(
            'p',
            'e',
            const GoogleBundleFile(
                path: '/no-existe.aab',
                size: 1,
                sha256: 's',
                packageName: 'p',
                versionCode: '1',
                versionName: '1')),
        _blocked);
    const games = '${PlayClient.gamesBase}/applications/1/achievements';
    await expectLater(play.gamesCall('POST', games, const {}), _blocked);
    expect(sent, isEmpty);

    await play.gamesCall('GET', games, null);
    expect(sent.last, startsWith('GET '));
    // Leer la ficha abre y borra una edición: tiene que seguir funcionando.
    await play.readListings('p');
    expect(sent.where((s) => s.startsWith('POST') && s.endsWith('/edits')),
        hasLength(1));
    expect(sent.any((s) => s.contains(':commit')), isFalse);
    // Los informes de Analytics se piden con POST, pero solo leen.
    await play.analyticsCall(
        'POST',
        Uri.parse(
            'https://analyticsdata.googleapis.com/v1beta/properties/1:runReport'),
        const {});
    expect(sent.last, 'POST /v1beta/properties/1:runReport');
  });

  test('Microsoft Store: ni crear, ni cambiar, ni enviar, ni subir', () async {
    final ms = MsClient(const MicrosoftCredentials('t', 'c', 's'),
        httpClient: net, retryDelay: noWait, viewOnly: () => viewOnly);
    await expectLater(ms.createSubmission('1'), _blocked);
    await expectLater(ms.updateSubmission('1', '2', const {}), _blocked);
    await expectLater(ms.commitSubmission('1', '2'), _blocked);
    await expectLater(
        ms.uploadZip('https://x.blob.core.windows.net/z', const [1]), _blocked);
    expect(sent, isEmpty);
    await ms.readApp('1');
    expect(sent.last, startsWith('GET '));
  });

  test('los clientes de la app siguen el ajuste, sin crearse de nuevo',
      () async {
    final c = ProviderContainer(retry: noRetry, overrides: [
      localStoreProvider.overrideWithValue(_Store()),
      credentialsProvider.overrideWith(() => _Creds(Credentials(
            apple: AppleCredentials('i', 'k', keys.ecPem),
            google: GoogleCredentials('a@b.c', keys.rsaPem, 'https://x/token'),
            microsoft: const MicrosoftCredentials('t', 'c', 's'),
          ))),
    ]);
    addTearDown(c.dispose);
    await c.read(localDataProvider.future);
    await c.read(credentialsProvider.future);
    final asc = c.read(ascClientProvider)!;
    List<bool> now() => [
          asc.viewOnly!(),
          c.read(playClientProvider)!.viewOnly!(),
          c.read(msClientProvider)!.viewOnly!(),
        ];
    expect(now(), [false, false, false]);
    await c.read(settingsStoreProvider).setViewOnly(true);
    expect(now(), [true, true, true]);
    expect(identical(c.read(ascClientProvider), asc), isTrue);
  });
}
