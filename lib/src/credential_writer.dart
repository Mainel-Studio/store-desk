import 'package:flutter/services.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show CoreCode, CoreText, Keychain, KeychainException;

/// Writes credentials to the login keychain through the native channel in
/// `macos/Runner/MainFlutterWindow.swift`. Reading and deleting stay in
/// [Keychain], which the CLI and MCP share.
class CredentialWriter {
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

  /// Saves [value] under [account]. A native failure becomes a
  /// [KeychainException] whose message follows the app language.
  static Future<void> write(String account, String value) async {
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
