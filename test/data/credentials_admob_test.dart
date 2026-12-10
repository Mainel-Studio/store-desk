import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/credential_writer.dart';
import 'package:store_desk/src/providers.dart';

// Las credenciales de la app leen la cuenta `admob.credentials` del llavero
// (spec admob-ciclo2, CA9/CA13): el llavero se sustituye por un mapa.

const _json = {
  'clientId': 'cid',
  'clientSecret': 'sec',
  'refreshToken': 'rt',
  'publisherId': 'pub-9',
};

void _fakeKeychain(Map<String, String> items) {
  CredentialWriter.readOverride = (account) async => items[account];
}

void main() {
  tearDown(() => CredentialWriter.readOverride = null);

  test('el estado de credenciales lee admob.credentials del llavero', () async {
    _fakeKeychain({'admob.credentials': jsonEncode(_json)});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final creds = await container.read(credentialsProvider.future);

    expect(creds.admob?.publisherId, 'pub-9');
    expect(creds.admob?.refreshToken, 'rt');
  });

  test('una credencial de AdMob corrupta queda como no enlazada', () async {
    _fakeKeychain({'admob.credentials': '{"clientId": 3}'});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final creds = await container.read(credentialsProvider.future);

    expect(creds.admob, isNull);
  });

  test('sin credencial de AdMob, las demás credenciales siguen igual',
      () async {
    _fakeKeychain({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final creds = await container.read(credentialsProvider.future);

    expect(creds.admob, isNull);
    expect(creds.apple, isNull);
    expect(creds.google, isNull);
  });
}
