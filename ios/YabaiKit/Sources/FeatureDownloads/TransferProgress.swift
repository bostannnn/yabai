import CoreNetwork
import Foundation
import Observation

struct TransferProgress: Sendable {
  let item: String
  let received: Int64
  let total: Int64?
  var fraction: Double? {
    guard let total, total > 0 else { return nil }
    return min(1, max(0, Double(received) / Double(total)))
  }
  var label: String {
    func size(_ bytes: Int64) -> String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .decimal) }
    return total.map { "\(size(received)) of \(size($0))" } ?? size(received)
  }
}

/// Samples belong to the running entry only. No per-chunk writes to the persistent queue.
@MainActor @Observable final class LiveTransfers {
  static let shared = LiveTransfers()
  private(set) var current: [String: TransferProgress] = [:]

  /// A file's last sample stays until the next file reports or the entry's run ends: the queue says a moment
  /// after the transfer that the file is saved, and a ring must not fall back in between.
  static func run<T: Sendable>(entry: String, operation: @Sendable () async throws -> T) async rethrows -> T {
    defer { shared.current[entry] = nil }
    return try await operation()
  }

  static func track<T: Sendable>(
    entry: String, item: String, operation: @Sendable () async throws -> T
  ) async rethrows -> T {
    try await BodyProgress.$report.withValue({ received, total in
      await shared.update(entry, sample: .init(item: item, received: received, total: total))
    }) { try await operation() }
  }

  private func update(_ entry: String, sample: TransferProgress) {
    current[entry] = sample
  }
}
