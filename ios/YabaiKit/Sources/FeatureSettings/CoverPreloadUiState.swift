import CoreModel

/// One job can request several cover sizes for each title.
public struct CoverPreloadSummary: Hashable, Sendable {
  public let loaded: Int
  public let total: Int
  public let failedTitles: Int
  public init(loaded: Int, total: Int, failedTitles: Int) {
    self.loaded = loaded
    self.total = total
    self.failedTitles = failedTitles
  }
  public var fraction: Double { total > 0 ? min(1, max(0, Double(loaded) / Double(total))) : 0 }
}

public struct CoverPreloadUiState: Hashable, Sendable {
  public var isRunning: Bool
  public var isClearingCache: Bool
  public var progressFraction: Float?
  public var progressLabel: String?
  public var message: String?
  public var isError: Bool
  public var failedItems: [CoverPreloadFailureUiItem]
  public var result: CoverPreloadSummary?
  public var failedTitleCount: Int { result?.failedTitles ?? failedItems.count }
  public var runningLabel: String? {
    isRunning ? (progressLabel ?? message ?? "Preloading covers") : nil
  }
  public init(
    isRunning: Bool = false,
    isClearingCache: Bool = false,
    progressFraction: Float? = nil,
    progressLabel: String? = nil,
    message: String? = nil,
    isError: Bool = false,
    failedItems: [CoverPreloadFailureUiItem] = [],
    result: CoverPreloadSummary? = nil
  ) {
    self.isRunning = isRunning
    self.isClearingCache = isClearingCache
    self.progressFraction = progressFraction
    self.progressLabel = progressLabel
    self.message = message
    self.isError = isError
    self.failedItems = failedItems
    self.result = result
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.isRunning == rhs.isRunning
      && lhs.isClearingCache == rhs.isClearingCache
      && lhs.progressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
        == rhs.progressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
      && lhs.progressLabel.map(textKey) == rhs.progressLabel.map(textKey)
      && lhs.message.map(textKey) == rhs.message.map(textKey)
      && lhs.isError == rhs.isError
      && lhs.failedItems == rhs.failedItems
      && lhs.result == rhs.result
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.isRunning)
    hasher.combine(self.isClearingCache)
    hasher.combine(self.progressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern })
    hasher.combine(self.progressLabel.map(textKey))
    hasher.combine(self.message.map(textKey))
    hasher.combine(self.isError)
    hasher.combine(self.failedItems)
    hasher.combine(self.result)
  }
  public var canStart: Bool { !isRunning && !isClearingCache }
  public var canRetryFailed: Bool { !isRunning && !isClearingCache && !failedItems.isEmpty }
  public var canClearCache: Bool { !isRunning && !isClearingCache }
}

public struct CoverPreloadFailureUiItem: Hashable, Sendable {
  public var title: String
  public var variant: String
  public var reason: String
  public init(
    title: String,
    variant: String,
    reason: String
  ) {
    self.title = title
    self.variant = variant
    self.reason = reason
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.variant) == textKey(rhs.variant)
      && textKey(lhs.reason) == textKey(rhs.reason)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(textKey(self.variant))
    hasher.combine(textKey(self.reason))
  }
}
