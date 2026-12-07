import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage_windows/flutter_secure_storage_windows.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show CoreCode, CoreText, Keychain, KeychainException;

/// Desktop credential storage. macOS shares the login keychain with the CLI
/// and MCP. Windows uses a DPAPI-encrypted store scoped to the Windows user.
class CredentialWriter {
  static final _windows = FlutterSecureStorageWindows();
  static const _windowsOptions = {'useBackwardCompatibility': 'false'};

  static const channel = MethodChannel('store_desk/keychain');

  static const appleIssuer = 'apple.issuer';
  static const appleKeyId = 'apple.keyId';
  static const applePem = 'apple.p8';
  static const googleServiceAccount = 'google.serviceAccount';

  /// The accounts the native side accepts; it rejects any other name.
  static const accounts = [
    appleIssuer,
    appleKeyId,
    applePem,
    googleServiceAccount,
  ];

  static Future<String?> read(String account) => Platform.isWindows
      ? _windows.read(key: account, options: _windowsOptions)
      : Platform.isIOS
          ? readNative(account)
          : Keychain.read(account);

  static Future<void> delete(String account) => Platform.isWindows
      ? _windows.delete(key: account, options: _windowsOptions)
      : Platform.isIOS
          ? deleteNative(account)
          : Keychain.delete(account);

  @visibleForTesting
  static Future<String?> readNative(String account) =>
      channel.invokeMethod<String>('read', {'account': account});

  @visibleForTesting
  static Future<void> deleteNative(String account) =>
      channel.invokeMethod<void>('delete', {'account': account});

  /// Saves [value] under [account]. macOS channel failures become localized
  /// [KeychainException]s.
  static Future<void> write(String account, String value) async {
    if (Platform.isWindows) {
      await _windows.write(
          key: account, value: value, options: _windowsOptions);
      return;
    }
    try {
      await channel
          .invokeMethod<void>('write', {'account': account, 'value': value});
    } on PlatformException catch (e) {
      final detail = e.details == null ? e.code : '${e.code} ${e.details}';
      throw KeychainException.coded(
          CoreText(CoreCode.keychainSaveFailed, [detail]));
    } on MissingPluginException {
      // No native handler (tests, or a build without the macOS runner).
      throw KeychainException.coded(
          const CoreText(CoreCode.keychainSaveFailed, ['missing_plugin']));
    }
  }
}
