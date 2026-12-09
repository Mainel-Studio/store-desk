import Flutter
import Security
import UIKit
import WidgetKit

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
    let backup = FlutterMethodChannel(
      name: "store_desk/backup", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    backup.setMethodCallHandler { call, result in
      Self.handleBackup(call, result: result)
    }
    let widgets = FlutterMethodChannel(
      name: "store_desk/widgets", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    widgets.setMethodCallHandler { call, result in
      Self.handleWidgets(call, result: result)
    }
  }

  /// App Group compartido con el widget.
  static let widgetGroup = "group.com.mainelstudio.store-desk"

  /// `save`: guarda el resumen de cifras para los widgets en el App Group y
  /// les pide recargarse (spec widgets-metricas). Sin App Group configurado
  /// falla con `no_group` y la app sigue igual.
  static func handleWidgets(_ call: FlutterMethodCall, result: FlutterResult) {
    guard call.method == "save" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: String], let json = args["json"],
      let data = json.data(using: .utf8)
    else {
      result(FlutterError(code: "invalid_snapshot", message: nil, details: nil))
      return
    }
    guard
      let url = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: widgetGroup)?
        .appendingPathComponent("widget-snapshot.json")
    else {
      result(FlutterError(code: "no_group", message: nil, details: nil))
      return
    }
    do {
      try data.write(to: url, options: .atomic)
    } catch {
      result(FlutterError(code: "write_failed", message: nil, details: nil))
      return
    }
    if #available(iOS 14, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    result(nil)
  }

  /// `exclude`: keeps a folder of the app's own container (the local copy of
  /// store reports) out of the iCloud backup. It can be downloaded again.
  static func handleBackup(_ call: FlutterMethodCall, result: FlutterResult) {
    guard call.method == "exclude" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
      .standardizedFileURL.path
    guard let args = call.arguments as? [String: String], let path = args["path"],
      !path.isEmpty
    else {
      result(FlutterError(code: "invalid_path", message: nil, details: nil))
      return
    }
    var url = URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
    guard url.path.hasPrefix(home + "/") else {
      result(FlutterError(code: "invalid_path", message: nil, details: nil))
      return
    }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    do {
      try url.setResourceValues(values)
      result(nil)
    } catch {
      result(FlutterError(code: "exclude_failed", message: nil, details: nil))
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
