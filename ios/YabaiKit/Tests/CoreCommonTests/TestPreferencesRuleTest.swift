import Foundation
import PreferencesTestSupport
import Testing

struct TestPreferencesRuleTest {
  @Test func testsKeepPreferencesInTheTemporaryFolder() throws {
    let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let files = try #require(FileManager.default.enumerator(at: tests, includingPropertiesForKeys: nil))
      .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" && $0.path != #filePath }
    #expect(files.count > 100)
    let offenders = try files.filter {
      try String(contentsOf: $0, encoding: .utf8).contains("removePersistentDomain(")
    }
    #expect(offenders.isEmpty, "Use temporarySuiteName and removeTemporarySuite: \(offenders.map(\.lastPathComponent))")
  }

  @Test func aTemporarySuiteIsSavedAndRemovedWithItsSuffixes() throws {
    let name = temporarySuiteName()
    let folder = URL(fileURLWithPath: name).deletingLastPathComponent().path
    for suite in [name, name + ".startup"] {
      let defaults = try #require(UserDefaults(suiteName: suite))
      defaults.set("saved", forKey: "key")
      #expect(defaults.synchronize())
      #expect(FileManager.default.fileExists(atPath: suite + ".plist"))
    }
    removeTemporarySuite(name)
    #expect(!FileManager.default.fileExists(atPath: folder))
  }
}
