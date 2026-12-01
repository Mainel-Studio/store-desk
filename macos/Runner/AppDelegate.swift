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
}
