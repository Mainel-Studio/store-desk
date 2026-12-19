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

  /// `write`, `read` and `delete` on the keychain, plus `syncEnabled` and
  /// `setSync` for iCloud Keychain. Only the accounts in [credentialAccounts]
  /// are accepted. Errors carry the OSStatus, never a value.
  static func handleCredential(_ call: FlutterMethodCall, result: FlutterResult) {
    switch call.method {
    case "syncEnabled":
      result(SyncedKeychain.enabled)
      return
    case "setSync":
      let on = (call.arguments as? [String: String])?["enabled"] == "true"
      let status = SyncedKeychain.set(
        on, accounts: credentialAccounts,
        readLocal: { account in
          if case .found(let value) = readLocal(account: account) { return value }
          return nil
        },
        writeLocal: { account, value in writeLocal(account: account, value: value) },
        deleteLocal: { account in _ = deleteLocal(account) })
      if status == errSecSuccess {
        result(nil)
      } else {
        result(FlutterError(code: "keychain_sync_failed", message: nil, details: Int(status)))
      }
      return
    default:
      break
    }
    guard
      let arguments = call.arguments as? [String: String],
      let account = arguments["account"],
      Self.credentialAccounts.contains(account)
    else {
      result(FlutterError(code: "invalid_credential", message: "Credencial inválida.", details: nil))
      return
    }
    let synced = SyncedKeychain.applies(to: account)
    let status: OSStatus
    switch call.method {
    case "write":
      guard let value = arguments["value"], !value.isEmpty else {
        result(FlutterError(code: "invalid_credential", message: "Credencial inválida.", details: nil))
        return
      }
      if synced {
        status = SyncedKeychain.write(account, value)
        if status == errSecSuccess { _ = deleteLocal(account) }
      } else {
        status = writeLocal(account: account, value: value)
      }
    case "read":
      if synced {
        let copy = SyncedKeychain.read(account)
        if let value = copy.value {
          result(value)
          return
        }
        if copy.status != errSecSuccess { log("read \(account): synced failed \(copy.status)") }
      }
      switch readLocal(account: account) {
      case .found(let value): result(value)
      case .missing: result(nil)
      case .unreadable:
        result(FlutterError(code: "keychain_invalid_data", message: nil, details: nil))
      case .failed(let code):
        result(FlutterError(code: "keychain_read_failed", message: nil, details: Int(code)))
      }
      return
    case "delete":
      status = synced ? SyncedKeychain.delete(account) : errSecSuccess
      let local = deleteLocal(account)
      if status == errSecSuccess && local != errSecSuccess {
        result(FlutterError(code: "keychain_delete_failed", message: nil, details: Int(local)))
        return
      }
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

  /// Deletes this Mac's own copy (data protection and login keychain).
  private static func deleteLocal(_ account: String) -> OSStatus {
    let deleted = SecItemDelete(identity(account) as CFDictionary)
    let legacy = SecItemDelete(legacyIdentity(account) as CFDictionary)
    return deleted == errSecItemNotFound || deleted == errSecMissingEntitlement
      ? (legacy == errSecItemNotFound ? errSecSuccess : legacy) : deleted
  }

  /// The data protection keychain (the iOS-style one): access goes by the
  /// app's team and keychain-access-groups entitlement, not by an access list,
  /// so the app never gets a prompt, not even after a rebuild, and no other
  /// program can read the items (security review 2026-12-16). Items are not
  /// synced and stay on this Mac.
  private static func identity(_ account: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: account,
      kSecUseDataProtectionKeychain as String: true,
    ]
  }

  /// The same item in the login (file) keychain, where 1.0.3 and earlier
  /// saved it with an access list. Only read to migrate, or as a fallback if
  /// the data protection keychain is not available to this build.
  private static func legacyIdentity(_ account: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: account,
    ]
  }

  /// Values are stored as base64 of their UTF-8 bytes, the encoding used
  /// since the first version.
  private static func payload(_ value: String) -> Data {
    Data(Data(value.utf8).base64EncodedString().utf8)
  }

  private static func writeLocal(account: String, value: String) -> OSStatus {
    let status = writeModern(account: account, value: value)
    if status != errSecSuccess { log("write \(account): \(status)") }
    return status
  }

  private static func writeModern(account: String, value: String) -> OSStatus {
    let values = [kSecValueData as String: payload(value)]
    let update = SecItemUpdate(identity(account) as CFDictionary, values as CFDictionary)
    if update == errSecMissingEntitlement {
      return writeLegacy(account: account, value: value)
    }
    if update != errSecItemNotFound { return update }
    let added = add(account, value)
    if added == errSecMissingEntitlement {
      return writeLegacy(account: account, value: value)
    }
    return added == errSecDuplicateItem
      ? SecItemUpdate(identity(account) as CFDictionary, values as CFDictionary) : added
  }

  /// Fallback for a build without the entitlement: the login keychain with
  /// the default access list (only this app reads it without a prompt).
  private static func writeLegacy(account: String, value: String) -> OSStatus {
    let values = [kSecValueData as String: payload(value)]
    let update = SecItemUpdate(legacyIdentity(account) as CFDictionary, values as CFDictionary)
    if update != errSecItemNotFound { return update }
    var item = legacyIdentity(account)
    item[kSecValueData as String] = payload(value)
    return SecItemAdd(item as CFDictionary, nil)
  }

  private static func add(_ account: String, _ value: String) -> OSStatus {
    var item = identity(account)
    item[kSecValueData as String] = payload(value)
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(item as CFDictionary, nil)
  }

  private enum ReadResult {
    case found(String)
    case missing
    case unreadable
    case failed(OSStatus)
  }

  /// Data protection keychain first; the login keychain when the item is not
  /// there or that keychain cannot be used by this build, so a key is never
  /// hidden by a failure of the new keychain.
  private static func readLocal(account: String) -> ReadResult {
    let modern = read(identity(account))
    if case .found = modern { return modern }
    let legacy = read(legacyIdentity(account))
    if case .missing = legacy, case .failed(let code) = modern {
      log("read \(account): data protection keychain failed \(code)")
      return modern
    }
    return legacy
  }

  /// Status codes only, never a value: they show in the `flutter run` output.
  private static func log(_ message: String) {
    NSLog("StoreDesk keychain: \(message)")
  }

  private static func read(_ identity: [String: Any]) -> ReadResult {
    var query = identity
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

  /// Moves each key from the login keychain to the data protection keychain,
  /// once. The new copy is written before the old one is deleted, so a
  /// failure loses nothing and is retried at the next launch. macOS may ask
  /// once per key while it reads the old items. Also picks up `.migrating`
  /// copies left by an earlier build of this branch.
  static func migrateCredentialAccess(defaults: UserDefaults = .standard) {
    let flag = "keychainDataProtection"
    if defaults.bool(forKey: flag) { return }
    var done = true
    for account in credentialAccounts where !migrate(account) {
      done = false
    }
    if done { defaults.set(true, forKey: flag) }
  }

  private static func migrate(_ account: String) -> Bool {
    let spare = legacyIdentity("\(account).migrating")
    switch read(identity(account)) {
    case .found:
      break
    case .failed(let code):
      log("migrate \(account): data protection keychain read failed \(code)")
      return false
    case .missing, .unreadable:
      var value: String?
      switch read(legacyIdentity(account)) {
      case .found(let old): value = old
      case .failed(let code):
        log("migrate \(account): login keychain read failed \(code)")
        return false
      case .missing, .unreadable:
        if case .found(let old) = read(spare) { value = old }
      }
      guard let value else { return true }
      let added = add(account, value)
      guard added == errSecSuccess || added == errSecDuplicateItem else {
        log("migrate \(account): data protection keychain add failed \(added)")
        return false
      }
      // The old copy goes only once the new one reads back the same value.
      guard case .found(let copy) = read(identity(account)), copy == value else {
        log("migrate \(account): new copy does not read back, old one kept")
        return false
      }
    }
    for old in [legacyIdentity(account), spare] {
      let deleted = SecItemDelete(old as CFDictionary)
      if deleted != errSecSuccess && deleted != errSecItemNotFound {
        log("migrate \(account): old copy delete failed \(deleted)")
        return false
      }
    }
    log("migrate \(account): done")
    return true
  }
}

// BEGIN synced keychain. Keep identical in macos/Runner/MainFlutterWindow.swift
// and ios/Runner/AppDelegate.swift (a test compares both copies).
/// Keys synced through iCloud Keychain, opt-in per device (Manel,
/// 2026-12-19). A service of their own and plain UTF-8 values, so the Mac and
/// the iPhone read the same items. The MCP key never syncs.
enum SyncedKeychain {
  static let service = "com.mainelstudio.storedesk.sync"
  static let flag = "keychainICloudSync"
  static let localOnly: Set<String> = ["mcp.key"]

  static var enabled: Bool { UserDefaults.standard.bool(forKey: flag) }

  static func applies(to account: String) -> Bool {
    enabled && !localOnly.contains(account)
  }

  static func identity(_ account: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecUseDataProtectionKeychain as String: true,
      kSecAttrSynchronizable as String: true,
    ]
  }

  /// The value (nil if there is none) and errSecSuccess, or the failure.
  static func read(_ account: String) -> (value: String?, status: OSStatus) {
    var query = identity(account)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound { return (nil, errSecSuccess) }
    guard status == errSecSuccess else { return (nil, status) }
    guard let data = item as? Data, let value = String(data: data, encoding: .utf8),
      !value.isEmpty
    else { return (nil, errSecDecode) }
    return (value, errSecSuccess)
  }

  static func write(_ account: String, _ value: String) -> OSStatus {
    let values = [kSecValueData as String: Data(value.utf8)]
    let update = SecItemUpdate(identity(account) as CFDictionary, values as CFDictionary)
    if update != errSecItemNotFound { return update }
    var item = identity(account)
    item[kSecValueData as String] = Data(value.utf8)
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
    let added = SecItemAdd(item as CFDictionary, nil)
    return added == errSecDuplicateItem
      ? SecItemUpdate(identity(account) as CFDictionary, values as CFDictionary) : added
  }

  /// Deleting a synced key removes it from every device that syncs.
  static func delete(_ account: String) -> OSStatus {
    let status = SecItemDelete(identity(account) as CFDictionary)
    return status == errSecItemNotFound ? errSecSuccess : status
  }

  /// Turns sync on or off on this device. The closures are the platform's
  /// own, not synced, keychain.
  /// On: each key gets a synced copy unless one exists already (synced keys
  /// win), checked by reading it back; only then the flag goes on and the
  /// local copies go. Off: the synced keys are copied here and checked; only
  /// then the flag goes off and the synced copies are deleted, which removes
  /// them from every device. A failure leaves the keys as they were.
  static func set(
    _ on: Bool, accounts: [String],
    readLocal: (String) -> String?,
    writeLocal: (String, String) -> OSStatus,
    deleteLocal: (String) -> Void
  ) -> OSStatus {
    let syncable = accounts.filter { !localOnly.contains($0) }
    if on {
      var created: [String] = []
      for account in syncable {
        let synced = read(account)
        guard synced.status == errSecSuccess else { return undo(created, synced.status) }
        if synced.value != nil { continue }
        guard let value = readLocal(account) else { continue }
        let status = write(account, value)
        guard status == errSecSuccess else { return undo(created, status) }
        created.append(account)
        guard read(account).value == value else { return undo(created, errSecDecode) }
      }
      UserDefaults.standard.set(true, forKey: flag)
      for account in syncable { deleteLocal(account) }
    } else {
      for account in syncable {
        let synced = read(account)
        guard synced.status == errSecSuccess else { return synced.status }
        guard let value = synced.value else { continue }
        let status = writeLocal(account, value)
        guard status == errSecSuccess else { return status }
        guard readLocal(account) == value else { return errSecDecode }
      }
      UserDefaults.standard.set(false, forKey: flag)
      for account in syncable { _ = delete(account) }
    }
    return errSecSuccess
  }

  private static func undo(_ created: [String], _ status: OSStatus) -> OSStatus {
    for account in created { _ = delete(account) }
    return status
  }
}
// END synced keychain
