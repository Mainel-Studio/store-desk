import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Store Desk › Settings… (⌘,) opens Ajustes in the Flutter shell.
  @IBAction func openSettings(_ sender: Any?) {
    mainFlutterWindow?.makeKeyAndOrderFront(nil)
    (mainFlutterWindow as? MainFlutterWindow)?.menuChannel?
      .invokeMethod("openSettings", arguments: nil)
  }

  /// Help › Store Desk Help (⌘?) opens the in-app guide (Ayuda).
  @IBAction func openHelp(_ sender: Any?) {
    mainFlutterWindow?.makeKeyAndOrderFront(nil)
    (mainFlutterWindow as? MainFlutterWindow)?.menuChannel?
      .invokeMethod("openHelp", arguments: nil)
  }

  /// Store Desk › About Store Desk opens the app's own About screen, with the
  /// version and build from the bundle (pubspec.yaml `version:`).
  @IBAction func openAbout(_ sender: Any?) {
    mainFlutterWindow?.makeKeyAndOrderFront(nil)
    let info = Bundle.main.infoDictionary ?? [:]
    (mainFlutterWindow as? MainFlutterWindow)?.menuChannel?
      .invokeMethod(
        "openAbout",
        arguments: [
          "version": info["CFBundleShortVersionString"] as? String ?? "",
          "build": info["CFBundleVersion"] as? String ?? "",
        ])
  }
}
