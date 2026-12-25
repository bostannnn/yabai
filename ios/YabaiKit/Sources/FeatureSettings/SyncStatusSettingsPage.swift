import CoreModel

public struct SyncSettingsUiState: Hashable, Sendable {
  public var pendingCount: Int
  public var queuedCount: Int
  public var failedCount: Int
  public var sourceGroups: [SyncSettingsSourceGroup]
  public var waitingSinceLabel: String?
  public var lastAttemptLabel: String?
  public var goneItems: [SyncSettingsGoneItem]
  public init(
    pendingCount: Int = 0,
    queuedCount: Int = 0,
    failedCount: Int = 0,
    sourceGroups: [SyncSettingsSourceGroup] = [],
    waitingSinceLabel: String? = nil,
    lastAttemptLabel: String? = nil,
    goneItems: [SyncSettingsGoneItem] = []
  ) {
    self.pendingCount = pendingCount
    self.queuedCount = queuedCount
    self.failedCount = failedCount
    self.sourceGroups = sourceGroups
    self.waitingSinceLabel = waitingSinceLabel
    self.lastAttemptLabel = lastAttemptLabel
    self.goneItems = goneItems
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.pendingCount == rhs.pendingCount
      && lhs.queuedCount == rhs.queuedCount
      && lhs.failedCount == rhs.failedCount
      && lhs.sourceGroups == rhs.sourceGroups
      && lhs.waitingSinceLabel.map(textKey) == rhs.waitingSinceLabel.map(textKey)
      && lhs.lastAttemptLabel.map(textKey) == rhs.lastAttemptLabel.map(textKey)
      && lhs.goneItems == rhs.goneItems
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.pendingCount)
    hasher.combine(self.queuedCount)
    hasher.combine(self.failedCount)
    hasher.combine(self.sourceGroups)
    hasher.combine(self.waitingSinceLabel.map(textKey))
    hasher.combine(self.lastAttemptLabel.map(textKey))
    hasher.combine(self.goneItems)
  }
  public var hasPending: Bool { pendingCount > 0 }
  public var goneBookCount: Int { ModelStringSet(goneItems.map(\.bookKey)).count }
}

public struct SyncSettingsSourceGroup: Hashable, Sendable {
  public var sourceLabel: String
  public var stateLabel: String
  public var queuedCount: Int
  public var failedCount: Int
  public var lastAttemptLabel: String?
  public var lastError: String?
  public var items: [SyncSettingsItemRow]
  public var sourceType: SourceType?
  public init(
    sourceLabel: String,
    stateLabel: String,
    queuedCount: Int,
    failedCount: Int,
    lastAttemptLabel: String? = nil,
    lastError: String? = nil,
    items: [SyncSettingsItemRow] = [],
    sourceType: SourceType? = nil
  ) {
    self.sourceLabel = sourceLabel
    self.stateLabel = stateLabel
    self.queuedCount = queuedCount
    self.failedCount = failedCount
    self.lastAttemptLabel = lastAttemptLabel
    self.lastError = lastError
    self.items = items
    self.sourceType = sourceType
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.sourceLabel) == textKey(rhs.sourceLabel)
      && textKey(lhs.stateLabel) == textKey(rhs.stateLabel)
      && lhs.queuedCount == rhs.queuedCount
      && lhs.failedCount == rhs.failedCount
      && lhs.lastAttemptLabel.map(textKey) == rhs.lastAttemptLabel.map(textKey)
      && lhs.lastError.map(textKey) == rhs.lastError.map(textKey)
      && lhs.items == rhs.items
      && lhs.sourceType == rhs.sourceType
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.sourceLabel))
    hasher.combine(textKey(self.stateLabel))
    hasher.combine(self.queuedCount)
    hasher.combine(self.failedCount)
    hasher.combine(self.lastAttemptLabel.map(textKey))
    hasher.combine(self.lastError.map(textKey))
    hasher.combine(self.items)
    hasher.combine(self.sourceType)
  }
}

public struct SyncSettingsGoneItem: Hashable, Sendable {
  public var bookKey: String
  public var title: String
  public var sourceLabel: String
  public var artifactLabel: String
  public init(
    bookKey: String,
    title: String,
    sourceLabel: String,
    artifactLabel: String
  ) {
    self.bookKey = bookKey
    self.title = title
    self.sourceLabel = sourceLabel
    self.artifactLabel = artifactLabel
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.bookKey) == textKey(rhs.bookKey)
      && textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.sourceLabel) == textKey(rhs.sourceLabel)
      && textKey(lhs.artifactLabel) == textKey(rhs.artifactLabel)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.bookKey))
    hasher.combine(textKey(self.title))
    hasher.combine(textKey(self.sourceLabel))
    hasher.combine(textKey(self.artifactLabel))
  }
}

public struct SyncSettingsItemRow: Hashable, Sendable {
  public var title: String
  public var subtitle: String?
  public var artifactLabel: String
  public var stateLabel: String
  public var updatedAtLabel: String?
  /// The book in the catalog, for its cover.
  public var itemId: String?
  public init(
    title: String,
    subtitle: String? = nil,
    artifactLabel: String,
    stateLabel: String,
    updatedAtLabel: String? = nil,
    itemId: String? = nil
  ) {
    self.title = title
    self.subtitle = subtitle
    self.artifactLabel = artifactLabel
    self.stateLabel = stateLabel
    self.updatedAtLabel = updatedAtLabel
    self.itemId = itemId
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title)
      && lhs.subtitle.map(textKey) == rhs.subtitle.map(textKey)
      && textKey(lhs.artifactLabel) == textKey(rhs.artifactLabel)
      && textKey(lhs.stateLabel) == textKey(rhs.stateLabel)
      && lhs.updatedAtLabel.map(textKey) == rhs.updatedAtLabel.map(textKey)
      && lhs.itemId.map(textKey) == rhs.itemId.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(self.subtitle.map(textKey))
    hasher.combine(textKey(self.artifactLabel))
    hasher.combine(textKey(self.stateLabel))
    hasher.combine(self.updatedAtLabel.map(textKey))
    hasher.combine(self.itemId.map(textKey))
  }
}

internal struct SyncQueueRow: Hashable, Sendable {
  internal var title: String
  internal var line: String
  internal var failed: Bool
  internal var itemId: String?
  internal init(
    title: String,
    line: String,
    failed: Bool,
    itemId: String? = nil
  ) {
    self.title = title
    self.line = line
    self.failed = failed
    self.itemId = itemId
  }
  internal static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.line) == textKey(rhs.line)
      && lhs.failed == rhs.failed
      && lhs.itemId.map(textKey) == rhs.itemId.map(textKey)
  }
  internal func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(textKey(self.line))
    hasher.combine(self.failed)
    hasher.combine(self.itemId.map(textKey))
  }
}

// Rendering applies this limit; projection deliberately keeps every row.
internal let MaxVisibleSyncRowsPerSource = 6

extension SyncSettingsSourceGroup {
  internal func queueRows() -> [SyncQueueRow] {
    var groups = ModelOrderedMap<[[UInt16]], [SyncSettingsItemRow]>()
    for item in items {
      groups[
        [textKey(item.title), textKey(item.artifactLabel), textKey(item.stateLabel)], default: []
      ].append(item)
    }
    return groups.values.compactMap { group in
      guard let first = group.first, let last = group.last else { return nil }
      let kind =
        group.count == 1
        ? first.artifactLabel : "\(group.count) \(pluralArtifact(first.artifactLabel))"
      return SyncQueueRow(
        title: first.title,
        line: [kind, last.updatedAtLabel].compactMap { $0 }.joined(separator: " · "),
        failed: textEquals(first.stateLabel, "Failed"),
        itemId: group.lazy.compactMap(\.itemId).first)
    }
  }
}
extension SyncSettingsUiState {
  internal func goneRows() -> [SyncQueueRow] {
    var books = ModelStringMap<[SyncSettingsGoneItem]>()
    for item in goneItems { books[item.bookKey, default: []].append(item) }
    return books.values.compactMap { book in
      guard let first = book.first else { return nil }
      var artifacts = ModelStringMap<Int>()
      for item in book { artifacts[item.artifactLabel, default: 0] += 1 }
      let kinds = artifacts.map { artifact, count in
        count == 1 ? artifact : "\(count) \(pluralArtifact(artifact))"
      }
      return SyncQueueRow(
        title: first.title,
        line: "\(first.sourceLabel) · \(kinds.joined(separator: ", "))", failed: false)
    }
  }
  internal func pillLabel() -> String {
    if failedCount > 0 && queuedCount > 0 { return "\(failedCount) failed, \(queuedCount) waiting" }
    if failedCount > 0 { return "\(failedCount) failed" }
    return ["\(pendingCount) waiting", waitingSinceLabel.map { "since \($0)" }].compactMap { $0 }
      .joined(separator: " ")
  }
  internal func summaryLabel() -> String {
    if pendingCount == 1 { return "1 item waiting to upload" }
    if pendingCount > 1 { return "\(pendingCount) items waiting to upload" }
    if goneBookCount == 1 { return "1 book no longer in your library" }
    if goneBookCount > 1 { return "\(goneBookCount) books no longer in your library" }
    return "Up to date"
  }
  internal func detailLabel() -> String {
    if failedCount > 0 && queuedCount > 0 { return "\(failedCount) failed, \(queuedCount) queued" }
    if failedCount > 0 { return "\(failedCount) failed" }
    if queuedCount > 0 { return "\(queuedCount) queued" }
    return "Nothing waiting"
  }
}

private func pluralArtifact(_ artifact: String) -> String {
  if textEquals(artifact, "Reading session") { return "reading sessions" }
  if textEquals(artifact, "Journal entry") { return "journal entries" }
  return "\(rootLower(artifact)) updates"
}
