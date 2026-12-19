import Cocoa
import FlutterMacOS
import Security
import WidgetKit

class MainFlutterWindow: NSWindow {
  /// Native menu commands sent to Dart (see lib/src/app.dart).
  private(set) var menuChannel: FlutterMethodChannel?

  private static let keychainService = "com.mainelstudio.storedesk"
  /// App Group compartido con el widget (en macOS lleva delante el Team ID).
  static let widgetGroup = "MJ9P3QK34V.com.mainelstudio.store-desk"
  private static let credentialAccounts = [
    "apple.issuer", "apple.keyId", "apple.p8", "google.serviceAccount",
    "admob.credentials", "microsoft.credentials", "mcp.key",
  ]

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    menuChannel = FlutterMethodChannel(
      name: "store_desk/menu",
      binaryMessenger: flutterViewController.engine.binaryMessenger)

    let keychainChannel = FlutterMethodChannel(
      name: "store_desk/keychain",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    Self.migrateCredentialAccess()
    keychainChannel.setMethodCallHandler { call, result in
      Self.handleCredential(call, result: result)
    }

    let widgetsChannel = FlutterMethodChannel(
      name: "store_desk/widgets",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    widgetsChannel.setMethodCallHandler { call, result in
      Self.handleWidgets(call, result: result)
    }

    super.awakeFromNib()
  }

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
    if #available(macOS 11, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    result(nil)
  }

  /// `write`, `read` and `delete` on the login keychain. Only the accounts in
  /// [credentialAccounts] are accepted. Errors carry the OSStatus, never a value.
  static func handleCredential(_ call: FlutterMethodCall, result: FlutterResult) {
    guard
      let arguments = call.arguments as? [String: String],
      let account = arguments["account"],
      Self.credentialAccounts.contains(account)
    else {
      result(FlutterError(code: "invalid_credential", message: "Credencial inválida.", details: nil))
      return
    }
    let status: OSStatus
    switch call.method {
    case "write":
      guard let value = arguments["value"], !value.isEmpty else {
        result(FlutterError(code: "invalid_credential", message: "Credencial inválida.", details: nil))
        return
      }
      status = writeCredential(account: account, value: value)
    case "read":
      switch readCredential(account: account) {
      case .found(let value): result(value)
      case .missing: result(nil)
      case .unreadable:
        result(FlutterError(code: "keychain_invalid_data", message: nil, details: nil))
      case .failed(let code):
        result(FlutterError(code: "keychain_read_failed", message: nil, details: Int(code)))
      }
      return
    case "delete":
      let deleted = SecItemDelete(identity(account) as CFDictionary)
      status = deleted == errSecItemNotFound ? errSecSuccess : deleted
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    if status == errSecSuccess {
      result(nil)
    } else if call.method == "write" {
      result(
        FlutterError(
          code: "keychain_write_failed",
          message: "No se pudo guardar la credencial en el Llavero.",
          details: Int(status)))
    } else {
      result(FlutterError(code: "keychain_\(call.method)_failed", message: nil, details: Int(status)))
    }
  }

  private static func identity(_ account: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: account,
    ]
  }

  /// Values are stored as base64 of their UTF-8 bytes, the encoding the CLI
  /// and MCP (`/usr/bin/security -w`) already decode.
  private static func payload(_ value: String) -> Data {
    Data(Data(value.utf8).base64EncodedString().utf8)
  }

  /// Updates the value in place (its access list stays), or adds a new item
  /// with the default access list: only this app reads it without asking.
  /// Any other program, the CLI and MCP included, gets the macOS prompt.
  private static func writeCredential(account: String, value: String) -> OSStatus {
    let values = [kSecValueData as String: payload(value)]
    let update = SecItemUpdate(identity(account) as CFDictionary, values as CFDictionary)
    if update != errSecItemNotFound { return update }
    let added = add(account, value)
    return added == errSecDuplicateItem
      ? SecItemUpdate(identity(account) as CFDictionary, values as CFDictionary) : added
  }

  private enum ReadResult {
    case found(String)
    case missing
    case unreadable
    case failed(OSStatus)
  }

  private static func readCredential(account: String) -> ReadResult {
    var query = identity(account)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound { return .missing }
    guard status == errSecSuccess else { return .failed(status) }
    guard
      let data = item as? Data,
      let text = String(data: data, encoding: .utf8)?
        .trimmingCharacters(in: .whitespacesAndNewlines),
      let decoded = Data(base64Encoded: text),
      let value = String(data: decoded, encoding: .utf8)
    else { return .unreadable }
    return value.isEmpty ? .missing : .found(value)
  }

  /// Until 1.0.2 every item also trusted `/usr/bin/security`, so any program
  /// of this user could read the keys without a prompt (security review
  /// 2026-12-16). Re-creates each existing item once with the default access
  /// list. The value is first copied to a `.migrating` item, so a failure
  /// between delete and add loses nothing: the next launch restores it and
  /// tries again. The flag is set only when every item made it.
  static func migrateCredentialAccess(defaults: UserDefaults = .standard) {
    let flag = "keychainAppOnlyAccess"
    if defaults.bool(forKey: flag) { return }
    var done = true
    for account in credentialAccounts where !migrate(account) {
      done = false
    }
    if done { defaults.set(true, forKey: flag) }
  }

  private static func migrate(_ account: String) -> Bool {
    let spare = "\(account).migrating"
    if case .found(let saved) = readCredential(account: spare),
      case .missing = readCredential(account: account)
    {
      guard add(account, saved) == errSecSuccess else { return false }
    }
    switch readCredential(account: account) {
    case .missing, .unreadable:
      return true
    case .failed:
      return false
    case .found(let value):
      SecItemDelete(identity(spare) as CFDictionary)
      guard add(spare, value) == errSecSuccess,
        SecItemDelete(identity(account) as CFDictionary) == errSecSuccess,
        add(account, value) == errSecSuccess
      else { return false }
      SecItemDelete(identity(spare) as CFDictionary)
      return true
    }
  }

  private static func add(_ account: String, _ value: String) -> OSStatus {
    var item = identity(account)
    item[kSecValueData as String] = payload(value)
    return SecItemAdd(item as CFDictionary, nil)
  }
}
