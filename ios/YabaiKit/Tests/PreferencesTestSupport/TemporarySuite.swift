import Foundation

/// The name of a preferences suite for one test: a path in the temporary folder, so its values live in a file there.
///
/// A suite with a plain name lives in `~/Library/Preferences`. Emptying one leaves its file behind and makes macOS's
/// preferences service hold a file handle for a while. A few hundred in a row use up its handles, and from then on it
/// refuses the writes of every app on the Mac until it is restarted. Deleting the file instead does not help: the service
/// writes it again. The price of a file here is that each write takes about four times as long, 1.5 ms in place of 0.35.
///
/// Suites that share a test can add a suffix to the name. `removeTemporarySuite` removes them together.
public func temporarySuiteName() -> String {
  let folder = FileManager.default.temporaryDirectory
    .appendingPathComponent("yabai-test-preferences").appendingPathComponent(UUID().uuidString)
  try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  return folder.appendingPathComponent("suite").path
}

public func removeTemporarySuite(_ name: String) {
  try? FileManager.default.removeItem(at: URL(fileURLWithPath: name).deletingLastPathComponent())
}
