import BackgroundTasks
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
    // Refresco en segundo plano para los widgets (spec widgets-metricas). Se
    // registra antes de terminar el arranque, como pide BGTaskScheduler.
    BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.refreshTask, using: nil) {
      [weak self] task in
      guard let task = task as? BGAppRefreshTask else { return }
      self?.handleRefresh(task)
    }
    NotificationCenter.default.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
    ) { _ in Self.scheduleRefresh() }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    uiWidgets = Self.registerChannels(
      engineBridge.applicationRegistrar.messenger(), onBackgroundDone: nil)
  }

  /// Los canales que usa el lado Dart; también en el motor sin pantalla del
  /// refresco en segundo plano. Devuelve el de los widgets.
  static func registerChannels(
    _ messenger: FlutterBinaryMessenger, onBackgroundDone: ((Bool) -> Void)?
  ) -> FlutterMethodChannel {
    let keychain = FlutterMethodChannel(name: "store_desk/keychain", binaryMessenger: messenger)
    keychain.setMethodCallHandler { call, result in
      Self.handleCredential(call, result: result)
    }
    let backup = FlutterMethodChannel(name: "store_desk/backup", binaryMessenger: messenger)
    backup.setMethodCallHandler { call, result in
      Self.handleBackup(call, result: result)
    }
    let widgets = FlutterMethodChannel(name: "store_desk/widgets", binaryMessenger: messenger)
    widgets.setMethodCallHandler { call, result in
      if call.method == "backgroundDone", let done = onBackgroundDone {
        let ok = (call.arguments as? [String: Any])?["ok"] as? Bool ?? false
        result(nil)
        done(ok)
        return
      }
      Self.handleWidgets(call, result: result)
    }
    return widgets
  }

  // MARK: - Refresco en segundo plano

  static let refreshTask = "com.mainelstudio.store-desk.refresh"

  /// El canal de los widgets del motor de la app, si está vivo.
  private var uiWidgets: FlutterMethodChannel?
  /// El motor sin pantalla de un refresco con la app cerrada.
  private var backgroundEngine: FlutterEngine?

  /// Pide a iOS un refresco dentro de unas 3 horas. iOS decide cuándo, según
  /// el uso y la batería: puede tardar más.
  static func scheduleRefresh() {
    let request = BGAppRefreshTaskRequest(identifier: refreshTask)
    request.earliestBeginDate = Date(timeIntervalSinceNow: 3 * 60 * 60)
    try? BGTaskScheduler.shared.submit(request)
  }

  private func handleRefresh(_ task: BGAppRefreshTask) {
    Self.scheduleRefresh()
    var finished = false
    let finish: (Bool) -> Void = { [weak self] ok in
      DispatchQueue.main.async {
        guard !finished else { return }
        finished = true
        self?.backgroundEngine?.destroyContext()
        self?.backgroundEngine = nil
        task.setTaskCompleted(success: ok)
      }
    }
    task.expirationHandler = { finish(false) }
    DispatchQueue.main.async { [weak self] in
      guard let self else { return finish(false) }
      if let ui = self.uiWidgets {
        // La app sigue viva en segundo plano: refresca su propio motor, para
        // no tener dos descargas a la vez sobre los mismos ficheros.
        ui.invokeMethod("refresh", arguments: nil) { reply in
          finish(reply as? Bool ?? false)
        }
        return
      }
      let engine = FlutterEngine(name: "background-refresh", project: nil)
      self.backgroundEngine = engine
      guard
        engine.run(
          withEntrypoint: "backgroundRefreshMain",
          libraryURI: "package:store_desk/src/background_refresh.dart")
      else { return finish(false) }
      GeneratedPluginRegistrant.register(with: engine)
      _ = Self.registerChannels(engine.binaryMessenger, onBackgroundDone: finish)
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

  static let credentialAccounts = ["apple.issuer", "apple.keyId", "apple.p8", "google.serviceAccount", "admob.credentials", "microsoft.credentials", "mcp.key"]

  /// `write`, `read` and `delete` on the device keychain, plus `syncEnabled`
  /// and `setSync` for iCloud Keychain (see [SyncedKeychain]). Errors carry
  /// the OSStatus, never a value.
  static func handleCredential(_ call: FlutterMethodCall, result: FlutterResult,
                               service: String = "com.mainelstudio.storedesk") {
      let identity: (String) -> [String: Any] = { account in
        [
          kSecClass as String: kSecClassGenericPassword,
          kSecAttrService as String: service,
          kSecAttrAccount as String: account,
        ]
      }
      let readLocal: (String) -> (value: String?, status: OSStatus) = { account in
        var query = identity(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return (nil, errSecSuccess) }
        guard status == errSecSuccess else { return (nil, status) }
        guard let data = item as? Data, let value = String(data: data, encoding: .utf8) else {
          return (nil, errSecDecode)
        }
        return (value, errSecSuccess)
      }
      let writeLocal: (String, String) -> OSStatus = { account, value in
        let data = Data(value.utf8)
        var status = SecItemUpdate(identity(account) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
          var item = identity(account)
          item[kSecValueData as String] = data
          item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
          status = SecItemAdd(item as CFDictionary, nil)
          if status == errSecDuplicateItem {
            status = SecItemUpdate(identity(account) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
          }
        }
        return status
      }
      let deleteLocal: (String) -> OSStatus = { account in
        let status = SecItemDelete(identity(account) as CFDictionary)
        return status == errSecItemNotFound ? errSecSuccess : status
      }

      switch call.method {
      case "syncEnabled":
        result(SyncedKeychain.enabled)
        return
      case "setSync":
        let on = (call.arguments as? [String: String])?["enabled"] == "true"
        let status = SyncedKeychain.set(
          on, accounts: credentialAccounts,
          readLocal: { readLocal($0).value },
          writeLocal: writeLocal,
          deleteLocal: { _ = deleteLocal($0) })
        if status == errSecSuccess {
          result(nil)
        } else {
          result(FlutterError(code: "keychain_sync_failed", message: nil, details: Int(status)))
        }
        return
      default:
        break
      }

      guard let args = call.arguments as? [String: String],
        let account = args["account"], credentialAccounts.contains(account)
      else {
        result(FlutterError(code: "invalid_credential", message: nil, details: nil))
        return
      }
      let synced = SyncedKeychain.applies(to: account)
      var status: OSStatus
      switch call.method {
      case "write":
        guard let value = args["value"], !value.isEmpty else {
          result(FlutterError(code: "invalid_credential", message: nil, details: nil))
          return
        }
        if synced {
          status = SyncedKeychain.write(account, value)
          if status == errSecSuccess { _ = deleteLocal(account) }
        } else {
          status = writeLocal(account, value)
        }
      case "read":
        if synced, let value = SyncedKeychain.read(account).value {
          result(value)
          return
        }
        let local = readLocal(account)
        if local.status == errSecDecode {
          result(FlutterError(code: "keychain_invalid_data", message: nil, details: nil))
          return
        }
        if local.status == errSecSuccess {
          result(local.value)
          return
        }
        status = local.status
      case "delete":
        status = synced ? SyncedKeychain.delete(account) : errSecSuccess
        if status == errSecSuccess { status = deleteLocal(account) }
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
