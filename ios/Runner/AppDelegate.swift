import Flutter
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "store_desk/keychain", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      Self.handleCredential(call, result: result)
    }
  }

  static func handleCredential(_ call: FlutterMethodCall, result: FlutterResult,
                               service: String = "com.mainelstudio.storedesk") {
      let credentialAccounts = ["apple.issuer", "apple.keyId", "apple.p8", "google.serviceAccount"]
      guard let args = call.arguments as? [String: String],
        let account = args["account"], credentialAccounts.contains(account)
      else {
        result(FlutterError(code: "invalid_credential", message: nil, details: nil))
        return
      }
      let identity: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: service,
        kSecAttrAccount as String: account,
      ]
      var status: OSStatus
      switch call.method {
      case "write":
        guard let value = args["value"], !value.isEmpty else {
          result(FlutterError(code: "invalid_credential", message: nil, details: nil))
          return
        }
        let data = Data(value.utf8)
        status = SecItemUpdate(identity as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
          var item = identity
          item[kSecValueData as String] = data
          item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
          status = SecItemAdd(item as CFDictionary, nil)
          if status == errSecDuplicateItem {
            status = SecItemUpdate(identity as CFDictionary, [kSecValueData as String: data] as CFDictionary)
          }
        }
      case "read":
        var query = identity
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { result(nil); return }
        if status == errSecSuccess {
          guard let data = item as? Data, let value = String(data: data, encoding: .utf8) else {
            result(FlutterError(code: "keychain_invalid_data", message: nil, details: nil))
            return
          }
          result(value)
          return
        }
      case "delete":
        status = SecItemDelete(identity as CFDictionary)
        if status == errSecItemNotFound { result(nil); return }
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      if status == errSecSuccess {
        result(nil)
      } else {
        result(FlutterError(code: "keychain_\(call.method)_failed", message: nil, details: Int(status)))
      }
  }
}
