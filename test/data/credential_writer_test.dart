@TestOn('!windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/credential_writer.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart'
    show admobLocalHistoryFor;
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// The account names the native side accepts, read from the Swift source.
List<String> _swiftAccounts(
    [String path = 'macos/Runner/MainFlutterWindow.swift']) {
  final swift = File(path).readAsStringSync();
  final list = RegExp(r'credentialAccounts\s*=\s*\[([^\]]*)\]', dotAll: true)
      .firstMatch(swift)!
      .group(1)!;
  return RegExp(r'"([^"]+)"').allMatches(list).map((m) => m.group(1)!).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  tearDown(() {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, null);
    calls.clear();
  });

  test('the Dart accounts are exactly the ones the native side accepts', () {
    expect(CredentialWriter.accounts.toSet(), _swiftAccounts().toSet());
    expect(CredentialWriter.accounts.toSet(),
        _swiftAccounts('ios/Runner/AppDelegate.swift').toSet());
    expect(CredentialWriter.accounts, [
      'apple.issuer',
      'apple.keyId',
      'apple.p8',
      'google.serviceAccount',
      'microsoft.credentials',
      'admob.credentials',
      'mcp.key',
    ]);
  });

  group('macOS keychain access (security review 2026-12-16)', () {
    final swift =
        File('macos/Runner/MainFlutterWindow.swift').readAsStringSync();

    test('new items no longer trust /usr/bin/security', () {
      // That access list let any program of the user read every key without
      // a prompt. Only the app reads them silently now.
      expect(swift, isNot(contains('SecTrustedApplicationCreateFromPath')));
      expect(swift, isNot(contains('kSecAttrAccess as String')));
      expect(swift, isNot(contains('/usr/bin/security"')));
    });

    test('keys live in the data protection keychain, with no prompts', () {
      // An access list names one build, so every `flutter run` prompted
      // once per key. The data protection keychain goes by team instead.
      expect(swift, contains('kSecUseDataProtectionKeychain as String: true'));
      expect(
          swift, contains('kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly'));
      for (final name in ['DebugProfile', 'Release']) {
        final xml = File('macos/Runner/$name.entitlements').readAsStringSync();
        expect(
            RegExp(r'<key>keychain-access-groups</key>\s*<array>\s*'
                    r'<string>\$\(AppIdentifierPrefix\)com\.mainelstudio\.store-desk</string>')
                .hasMatch(xml),
            isTrue,
            reason: name);
      }
    });

    test('existing items are migrated at launch and the channel reads', () {
      expect(swift, contains('Self.migrateCredentialAccess()'));
      expect(swift, contains('case "read":'));
      expect(swift, contains('case "delete":'));
    });

    test('the app reads through the native channel, not `security`', () async {
      messenger.setMockMethodCallHandler(CredentialWriter.channel,
          (call) async {
        calls.add(call);
        return call.method == 'read' ? 'PEM' : null;
      });
      expect(await CredentialWriter.read(CredentialWriter.applePem), 'PEM');
      expect(
          await CredentialWriter.readOrThrow(CredentialWriter.mcpKey), 'PEM');
      await CredentialWriter.delete(CredentialWriter.applePem);
      expect(calls.map((c) => c.method), ['read', 'read', 'delete']);
    });

    test('a failed read is missing for read, an error for readOrThrow',
        () async {
      messenger.setMockMethodCallHandler(CredentialWriter.channel,
          (call) async {
        throw PlatformException(code: 'keychain_read_failed', details: -25308);
      });
      expect(await CredentialWriter.read(CredentialWriter.applePem), isNull);
      await expectLater(CredentialWriter.readOrThrow(CredentialWriter.mcpKey),
          throwsA(isA<KeychainException>()));
    });

    test('the AdMob history on the Mac reads its account through the app',
        () async {
      const creds = AdMobCredentials(
          clientId: 'cid',
          clientSecret: 'secret',
          refreshToken: 'refresh',
          publisherId: 'pub-7');
      final asked = <String>[];
      CredentialWriter.readOverride = (account) async {
        asked.add(account);
        return jsonEncode(creds.toJson());
      };
      addTearDown(() => CredentialWriter.readOverride = null);
      final local = admobLocalHistoryFor(windows: false);
      expect(await local.publisher(), 'pub-7');
      expect(asked, [CredentialWriter.admobCredentials]);
    });
  });

  group('iCloud Keychain sync (Manel, 2026-12-19)', () {
    String block(String path) {
      final swift = File(path).readAsStringSync();
      final start = swift.indexOf('// BEGIN synced keychain');
      final end = swift.indexOf('// END synced keychain');
      if (start < 0 || end <= start) {
        throw StateError('no synced keychain block in $path');
      }
      return swift.substring(start, end);
    }

    final mac = block('macos/Runner/MainFlutterWindow.swift');
    final ios = block('ios/Runner/AppDelegate.swift');

    test('the Mac and iOS share one copy of the synced keychain code', () {
      expect(ios, mac);
    });

    test('synced items are their own, synchronizable and opt-in', () {
      expect(mac, contains('"com.mainelstudio.storedesk.sync"'));
      expect(mac, contains('kSecAttrSynchronizable as String: true'));
      expect(mac, contains('kSecUseDataProtectionKeychain as String: true'));
      expect(mac, contains('static let flag = "keychainICloudSync"'));
      expect(mac, contains('localOnly: Set<String> = ["mcp.key"]'));
      // Synced items cannot be ThisDeviceOnly.
      expect(mac, isNot(contains('ThisDeviceOnly')));
      for (final path in [
        'macos/Runner/MainFlutterWindow.swift',
        'ios/Runner/AppDelegate.swift',
      ]) {
        final swift = File(path).readAsStringSync();
        expect(swift, contains('case "syncEnabled":'), reason: path);
        expect(swift, contains('case "setSync":'), reason: path);
        expect(swift, contains('SyncedKeychain.applies(to: account)'),
            reason: path);
      }
    });

    test('iOS uses the same keychain group as the Mac', () {
      final xml = File('ios/Runner/Runner.entitlements').readAsStringSync();
      expect(
          RegExp(r'<key>keychain-access-groups</key>\s*<array>\s*'
                  r'<string>\$\(AppIdentifierPrefix\)com\.mainelstudio\.store-desk</string>')
              .hasMatch(xml),
          isTrue);
    });

    test('the switch goes through the native channel', () async {
      messenger.setMockMethodCallHandler(CredentialWriter.channel,
          (call) async {
        calls.add(call);
        return call.method == 'syncEnabled' ? true : null;
      });
      expect(await CredentialWriter.syncEnabled(), isTrue);
      await CredentialWriter.setSync(false);
      expect(calls.map((c) => c.method), ['syncEnabled', 'setSync']);
      expect(calls.last.arguments, {'enabled': 'false'});
    });

    test('a failed switch is an error the card can show', () async {
      messenger.setMockMethodCallHandler(CredentialWriter.channel,
          (call) async {
        throw PlatformException(code: 'keychain_sync_failed', details: -34018);
      });
      await expectLater(CredentialWriter.setSync(true), throwsA(anything));
    });
  });

  test('a credential is written through the native channel', () async {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, (call) async {
      calls.add(call);
      return null;
    });
    await CredentialWriter.write(CredentialWriter.applePem, 'PEM');
    expect(calls, hasLength(1));
    expect(calls.single.method, 'write');
    expect(calls.single.arguments, {'account': 'apple.p8', 'value': 'PEM'});
  });

  test('iOS reads and deletes credentials through the native channel',
      () async {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, (call) async {
      calls.add(call);
      return call.method == 'read' ? 'secret\nline' : null;
    });
    expect(await CredentialWriter.readNative(CredentialWriter.applePem),
        'secret\nline');
    await CredentialWriter.deleteNative(CredentialWriter.applePem);
    expect(calls.map((call) => call.method), ['read', 'delete']);
    expect(calls.map((call) => call.arguments), [
      {'account': 'apple.p8'},
      {'account': 'apple.p8'},
    ]);
  });

  test('iOS read and delete failures are not silently treated as success',
      () async {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, (call) async {
      throw PlatformException(code: 'keychain_${call.method}_failed');
    });
    final failure = isA<KeychainException>()
        .having((e) => e.text?.code, 'code', CoreCode.raw);
    await expectLater(
        CredentialWriter.readNative(CredentialWriter.applePem),
        throwsA(failure
            .having((e) => e.text?.args, 'args', ['keychain_read_failed'])));
    await expectLater(
        CredentialWriter.deleteNative(CredentialWriter.applePem),
        throwsA(failure
            .having((e) => e.text?.args, 'args', ['keychain_delete_failed'])));
  });

  test('iOS read failures keep the native status but never a stored value',
      () async {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, (call) async {
      throw PlatformException(
          code: 'keychain_read_failed',
          message: 'secret\nline',
          details: -25308);
    });
    await expectLater(
        CredentialWriter.readNative(CredentialWriter.applePem),
        throwsA(isA<KeychainException>().having((e) => e.text?.args, 'args', [
          'keychain_read_failed -25308'
        ]).having((e) => e.message, 'message', isNot(contains('secret')))));
  });

  test('iOS read and delete without a native handler fail with a coded error',
      () async {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, null);
    await expectLater(
        CredentialWriter.readNative(CredentialWriter.applePem),
        throwsA(isA<KeychainException>()
            .having((e) => e.text?.args, 'args', ['missing_plugin'])));
    await expectLater(
        CredentialWriter.deleteNative(CredentialWriter.applePem),
        throwsA(isA<KeychainException>()
            .having((e) => e.text?.args, 'args', ['missing_plugin'])));
  });

  test('a native failure becomes a translated keychain error', () async {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, (call) async {
      throw PlatformException(
          code: 'keychain_write_failed',
          message: 'texto nativo',
          details: -25293);
    });
    final error =
        await CredentialWriter.write(CredentialWriter.appleIssuer, 'issuer')
            .then<Object?>((_) => null, onError: (Object e) => e);
    expect(error, isA<KeychainException>());
    final en = lookupAppLocalizations(const Locale('en'));
    final es = lookupAppLocalizations(const Locale('es'));
    expect(errorText(en, error!),
        'Could not save to the keychain: keychain_write_failed -25293');
    expect(errorText(es, error),
        'No se pudo guardar en el llavero: keychain_write_failed -25293');
    expect(errorText(en, error), isNot(contains('texto nativo')));
  });

  test('a failure without details shows only its code', () async {
    messenger.setMockMethodCallHandler(CredentialWriter.channel, (call) async {
      throw PlatformException(code: 'invalid_credential');
    });
    final error = await CredentialWriter.write(CredentialWriter.appleKeyId, 'k')
        .then<Object?>((_) => null, onError: (Object e) => e);
    final en = lookupAppLocalizations(const Locale('en'));
    expect(errorText(en, error!),
        'Could not save to the keychain: invalid_credential');
  });

  test('a missing native handler is a translated error too', () async {
    // No mock handler: the channel has no implementation.
    final error = await CredentialWriter.write(CredentialWriter.appleKeyId, 'k')
        .then<Object?>((_) => null, onError: (Object e) => e);
    expect(error, isA<KeychainException>());
    final es = lookupAppLocalizations(const Locale('es'));
    expect(errorText(es, error!),
        'No se pudo guardar en el llavero: missing_plugin');
  });
}
