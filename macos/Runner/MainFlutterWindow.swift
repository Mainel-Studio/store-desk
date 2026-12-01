import Cocoa
import FlutterMacOS
import Security

class MainFlutterWindow: NSWindow {
  /// Native menu commands sent to Dart (see lib/src/app.dart).
  private(set) var menuChannel: FlutterMethodChannel?

  private static let keychainService = "com.mainelstudio.storedesk"
  private static let credentialAccounts = [
    "apple.issuer", "apple.keyId", "apple.p8", "google.serviceAccount",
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
    keychainChannel.setMethodCallHandler { call, result in
      guard call.method == "write" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: String],
        let account = arguments["account"],
        Self.credentialAccounts.contains(account),
        let value = arguments["value"],
        !value.isEmpty
      else {
        result(FlutterError(code: "invalid_credential", message: "Credencial inválida.", details: nil))
        return
      }

      let status = Self.writeCredential(account: account, value: value)
      if status == errSecSuccess {
        result(nil)
      } else {
        result(
          FlutterError(
            code: "keychain_write_failed",
            message: "No se pudo guardar la credencial en el Llavero.",
            details: status
          )
        )
      }
    }

    super.awakeFromNib()
  }

  private static func writeCredential(account: String, value: String) -> OSStatus {
    let identity: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: account,
    ]
    // Retain the existing encoding so older entries and the tools keep working.
    let payload = Data(Data(value.utf8).base64EncodedString().utf8)
    let values = [kSecValueData as String: payload]
    let update = SecItemUpdate(identity as CFDictionary, values as CFDictionary)
    if update != errSecItemNotFound { return update }

    // CLI and MCP use the same /usr/bin/security reader as the original app.
    // Trust that signed executable and this app, preserving the login keychain ACL.
    var reader: SecTrustedApplication?
    let readerStatus = SecTrustedApplicationCreateFromPath("/usr/bin/security", &reader)
    guard readerStatus == errSecSuccess, let reader else { return readerStatus }
    var app: SecTrustedApplication?
    let appStatus = SecTrustedApplicationCreateFromPath(nil, &app)
    guard appStatus == errSecSuccess, let app else { return appStatus }
    var access: SecAccess?
    let accessStatus = SecAccessCreate(
      keychainService as CFString, [reader, app] as CFArray, &access
    )
    guard accessStatus == errSecSuccess, let access else { return accessStatus }

    var item = identity
    item[kSecValueData as String] = payload
    item[kSecAttrAccess as String] = access
    let add = SecItemAdd(item as CFDictionary, nil)
    return add == errSecDuplicateItem
      ? SecItemUpdate(identity as CFDictionary, values as CFDictionary) : add
  }
}
