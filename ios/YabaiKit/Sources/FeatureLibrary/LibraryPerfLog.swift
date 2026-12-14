import Foundation
import os

internal enum LibraryPerfLog {
  static let ENABLED = true
  private static let logger = Logger(
    subsystem: "com.example.unifiedreader", category: "LibraryPerf")
  static func startNanos() -> UInt64 { DispatchTime.now().uptimeNanoseconds }
  static func section<T>(_ label: String, block: () throws -> T) rethrows -> T {
    if !ENABLED { return try block() }
    let start = startNanos()
    let result = try block()
    logSince(label, start)
    return result
  }
  static func logSince(_ label: String, _ start: UInt64) {
    if !ENABLED { return }
    let ms = Double(startNanos() &- start) / 1_000_000
    logger.debug("\(label, privacy: .public): \(String(format: "%.2f ms", ms), privacy: .public)")
  }
}
