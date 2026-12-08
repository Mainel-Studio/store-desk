import Flutter
import Security
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  func testCredentialLifecycleAndValidation() {
    let service = "com.mainelstudio.storedesk.tests.\(UUID().uuidString)"
    let account = "apple.p8"
    func invoke(_ method: String, _ arguments: [String: String]) -> Any? {
      var output: Any?
      AppDelegate.handleCredential(FlutterMethodCall(methodName: method, arguments: arguments), result: {
        output = $0
      }, service: service)
      return output
    }
    let identity = ["account": account]
    defer { _ = invoke("delete", identity) }
    XCTAssertNil(invoke("read", identity))
    XCTAssertNil(invoke("write", ["account": account, "value": "first\nsecret"]))
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecReturnAttributes as String: true,
    ]
    var attributes: CFTypeRef?
    XCTAssertEqual(SecItemCopyMatching(query as CFDictionary, &attributes), errSecSuccess)
    let item = attributes as? [String: Any]
    XCTAssertEqual(item?[kSecAttrAccessible as String] as? String,
                   kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
    XCTAssertEqual(invoke("read", identity) as? String, "first\nsecret")
    XCTAssertNil(invoke("write", ["account": account, "value": "updated"]))
    XCTAssertEqual(invoke("read", identity) as? String, "updated")
    XCTAssertNil(invoke("delete", identity))
    XCTAssertNil(invoke("read", identity))
    XCTAssertNil(invoke("delete", identity))
    XCTAssertTrue(invoke("write", ["account": "unknown", "value": "secret"]) is FlutterError)
    XCTAssertTrue(invoke("write", ["account": account, "value": ""]) is FlutterError)
  }

  func testReportCopyFolderIsExcludedFromBackup() throws {
    let support = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    let folder = support.appendingPathComponent("report_cache_test_\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    func invoke(_ arguments: Any?) -> Any? {
      var output: Any?
      AppDelegate.handleBackup(FlutterMethodCall(methodName: "exclude", arguments: arguments)) {
        output = $0
      }
      return output
    }
    XCTAssertNil(invoke(["path": folder.path]))
    let values = try folder.resourceValues(forKeys: [.isExcludedFromBackupKey])
    XCTAssertEqual(values.isExcludedFromBackup, true)
    XCTAssertTrue(invoke(["path": "/tmp/elsewhere"]) is FlutterError)
    XCTAssertTrue(invoke(nil) is FlutterError)
  }
}
