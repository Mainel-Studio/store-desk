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

  static func handleCredential(_ call: FlutterMethodCall, result: FlutterResult,
                               service: String = "com.mainelstudio.storedesk") {
      let credentialAccounts = ["apple.issuer", "apple.keyId", "apple.p8", "google.serviceAccount", "admob.credentials", "microsoft.credentials", "mcp.key"]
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
