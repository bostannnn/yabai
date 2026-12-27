import CoreModel
import DataKavita
import DataRepository
import FeatureReaderComics

/// One cache and one request limit across successive dialogs, including address failover.
public actor KavitaSeriesDownloadSize {
  private struct SizeKey: Hashable, Sendable {
    let server, username, itemID: [UInt16]

    init(_ session: KavitaStoredSession, _ item: ReadableItem) {
      server = textKey(session.baseUrl)
      username = textKey(session.username)
      itemID = textKey(item.id)
    }
  }

  private let requests: KavitaSessionRequests
  private let permits = ComicAsyncSemaphore(permits: 4)
  private var sizes: [SizeKey: Int64] = [:]
  private let timeout: Duration

  public init(factory: any KavitaApiFactory, store: any KavitaCredentialStore, timeout: Duration = .seconds(6)) {
    requests = KavitaSessionRequests(factory, store)
    self.timeout = timeout
  }

  public func of(_ items: [ReadableItem]) async throws -> Int64? {
    try Task.checkCancellation()
    guard let first = items.first, items.allSatisfy({ $0.sourceType == .KAVITA }),
      let session = requests.store.activeSessionFor(item: first) else { return nil }
    let sample = sampleIssues(items)
    let pending = distinctBy(sample.filter { sizes[SizeKey(session, $0)] == nil }) { textKey($0.id) }
    if !pending.isEmpty {
      let deadline = ContinuousClock.now.advanced(by: timeout)
      try await withThrowingTaskGroup(of: Bool.self) { group in
        defer { group.cancelAll() }
        group.addTask {
          try await Task.sleep(until: deadline, clock: .continuous)
          return false
        }
        for item in pending {
          let key = SizeKey(session, item)
          group.addTask { [permits] in
            try await permits.withPermit {
              try await self.rememberSize(item, key: key, deadline: deadline)
            }
            return true
          }
        }
        // On timeout keep only positive replies already recorded. On dismissal propagate cancellation.
        for _ in pending {
          if try await group.next() != true { break }
        }
      }
    }
    try Task.checkCancellation()
    let known = sample.compactMap { sizes[SizeKey(session, $0)] }
    guard !known.isEmpty, known.count * 2 >= sample.count else { return nil }
    // A sample has at most 60 signed 64-bit counts. Avoid rounding the average or overflowing the product.
    let sum = known.reduce(Int128.zero) { $0 + Int128($1) }
    let (total, overflow) = sum.multipliedReportingOverflow(by: Int128(items.count))
    return overflow ? nil : Int64(exactly: total / Int128(known.count))
  }

  private func rememberSize(_ item: ReadableItem, key: SizeKey, deadline: ContinuousClock.Instant) async throws {
    try Task.checkCancellation()
    guard ContinuousClock.now < deadline, let chapter = nonblank(item.remoteId),
      let session = requests.store.activeSessionFor(item: item), SizeKey(session, item) == key else { return }
    do {
      let bytes = try await requests.run(session) { api, token, apiKey in
        try await api.chapterSize(accessToken: token, chapterId: chapter, apiKey: apiKey)
      }
      try Task.checkCancellation()
      if ContinuousClock.now < deadline, let bytes, bytes > 0 { sizes[key] = bytes }
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      // An unavailable estimate is not a download failure. Retry on the next question.
    }
  }
}

private func sampleIssues(_ items: [ReadableItem]) -> [ReadableItem] {
  guard items.count > 60 else { return items }
  let step = Double(items.count - 1) / 23
  return (0..<24).compactMap { index in
    let offset = Int((Double(index) * step).rounded())
    return items.indices.contains(offset) ? items[offset] : nil
  }
}
