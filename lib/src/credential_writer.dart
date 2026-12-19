import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage_windows/flutter_secure_storage_windows.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show CoreCode, CoreText, KeychainException;

/// Credential storage. macOS and iOS use the keychain through [channel]: on
/// macOS the data protection keychain, which only this app can read, without
/// prompts (security review 2026-12-16). Windows uses a
/// DPAPI-encrypted store scoped to the Windows user.
class CredentialWriter {
  static final _windows = FlutterSecureStorageWindows();
  static const _windowsOptions = {'useBackwardCompatibility': 'false'};

  static const channel = MethodChannel('store_desk/keychain');

  static const appleIssuer = 'apple.issuer';
  static const appleKeyId = 'apple.keyId';
  static const applePem = 'apple.p8';
  static const googleServiceAccount = 'google.serviceAccount';
  static const admobCredentials = 'admob.credentials';

  /// Credencial de Microsoft Store (Partner Center): un JSON con el ID de
  /// inquilino, el de cliente y la clave secreta.
  static const microsoftCredentials = 'microsoft.credentials';

  /// La clave del servidor MCP de la app (spec mcp-en-ajustes).
  static const mcpKey = 'mcp.key';

  /// The accounts the native side accepts; it rejects any other name.
  static const accounts = [
    appleIssuer,
    appleKeyId,
    applePem,
    googleServiceAccount,
    microsoftCredentials,
    admobCredentials,
    mcpKey,
  ];

  /// Lectura alternativa para los tests (sustituye al llavero del sistema).
  @visibleForTesting
  static Future<String?> Function(String account)? readOverride;

  static Future<String?> read(String account) async {
    if (readOverride != null) return readOverride!(account);
    if (Platform.isWindows) {
      return _windows.read(key: account, options: _windowsOptions);
    }
    if (Platform.isIOS) return readNative(account);
    // macOS keeps the old contract: a locked or unreadable keychain reads as
    // missing.
    try {
      return await readNative(account);
    } on KeychainException {
      return null;
    }
  }

  /// Like [read], but only a missing item gives null: a locked keychain or
  /// a denied read throws [KeychainException] (spec mcp-en-ajustes).
  static Future<String?> readOrThrow(String account) {
    if (readOverride != null) return readOverride!(account);
    return Platform.isWindows
        ? _windows.read(key: account, options: _windowsOptions)
        : readNative(account);
  }

  static Future<void> delete(String account) => Platform.isWindows
      ? _windows.delete(key: account, options: _windowsOptions)
      : deleteNative(account);

  /// Keychain read on macOS and iOS. Channel failures become [KeychainException]s that
  /// carry only the native error code, never the stored value.
  @visibleForTesting
  static Future<String?> readNative(String account) =>
      _native(() => channel.invokeMethod<String>('read', {'account': account}));

  /// Keychain delete on macOS and iOS, with the same error contract as [readNative].
  @visibleForTesting
  static Future<void> deleteNative(String account) =>
      _native(() => channel.invokeMethod<void>('delete', {'account': account}));

  static Future<T> _native<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (e) {
      throw KeychainException.coded(CoreText.raw(_detail(e)));
    } on MissingPluginException {
      throw KeychainException.coded(
          const CoreText(CoreCode.raw, ['missing_plugin']));
    }
  }

  static String _detail(PlatformException e) =>
      e.details == null ? e.code : '${e.code} ${e.details}';

  /// Whether this device keeps its keys in iCloud Keychain (macOS and iOS).
  static Future<bool> syncEnabled() async {
    final on = await _native(() => channel.invokeMethod<bool>('syncEnabled'));
    return on ?? false;
  }

  /// Turns iCloud Keychain sync on or off for this device. The native side
  /// copies and checks every key before it deletes the old copies, so a
  /// failure leaves the keys as they were.
  static Future<void> setSync(bool enabled) => _native(() => channel
      .invokeMethod<void>('setSync', {'enabled': enabled ? 'true' : 'false'}));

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
      throw KeychainException.coded(
          CoreText(CoreCode.keychainSaveFailed, [_detail(e)]));
    } on MissingPluginException {
      // No native handler (tests, or a build without the macOS runner).
      throw KeychainException.coded(
          const CoreText(CoreCode.keychainSaveFailed, ['missing_plugin']));
    }
  }
}
