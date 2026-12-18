import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage_windows/flutter_secure_storage_windows.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show CoreCode, CoreText, Keychain, KeychainException;

/// Credential storage. macOS shares the login keychain with the CLI and MCP.
/// iOS uses the device keychain through [channel]. Windows uses a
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

  static Future<String?> read(String account) => readOverride != null
      ? readOverride!(account)
      : Platform.isWindows
          ? _windows.read(key: account, options: _windowsOptions)
          : Platform.isIOS
              ? readNative(account)
              : Keychain.read(account);

  static Future<void> delete(String account) => Platform.isWindows
      ? _windows.delete(key: account, options: _windowsOptions)
      : Platform.isIOS
          ? deleteNative(account)
          : Keychain.delete(account);

  /// iOS keychain read. Channel failures become [KeychainException]s that
  /// carry only the native error code, never the stored value.
  @visibleForTesting
  static Future<String?> readNative(String account) =>
      _native(() => channel.invokeMethod<String>('read', {'account': account}));

  /// iOS keychain delete, with the same error contract as [readNative].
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
