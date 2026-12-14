import Foundation
import Observation

@MainActor @Observable public final class JournalCurrentTimeState {
  public private(set) var now: Int64
  private let clock: @MainActor () -> Int64
  private let sleep: JournalSleep
  public var timeZone: TimeZone
  public init(timeZone: TimeZone = .current, clock: @escaping @MainActor () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1_000) },
              sleep: @escaping JournalSleep = { try await Task.sleep(for: .milliseconds($0)) }) {
    self.clock = clock; self.sleep = sleep; self.timeZone = timeZone; now = clock()
  }
  public func run() async throws {
    let current = clock()
    if localDateKey(current, timeZone: timeZone) != localDateKey(now, timeZone: timeZone) {
      now = current
    }
    while true {
      try await sleep(max(MinClockRefreshDelayMillis, millisUntilNextLocalDay(clock(), timeZone: timeZone)))
      try Task.checkCancellation()
      now = clock()
    }
  }
}
