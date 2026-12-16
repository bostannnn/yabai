import CoreModel

public struct QueuedDownloadItem: Hashable, Sendable, ModelCopying {
  public var id: String
  public var sourceType: SourceType
  public var libraryId: String
  public var remoteId: String?
  public var remoteFileId: String?
  public var remoteFileType: String?
  public var title: String
  public var formatName: String
  public var pageCount: Int?
  public var coverUrl: String?
  public var comicSeries: String?
  public var comicIssueTitle: String?
  public var comicVolume: String?
  public var comicIssueNumber: String?
  public init(
    id: String,
    sourceType: SourceType,
    libraryId: String,
    remoteId: String?,
    remoteFileId: String?,
    remoteFileType: String?,
    title: String,
    formatName: String,
    pageCount: Int?,
    coverUrl: String? = nil,
    comicSeries: String? = nil,
    comicIssueTitle: String? = nil,
    comicVolume: String? = nil,
    comicIssueNumber: String? = nil
  ) {
    self.id = id
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.remoteId = remoteId
    self.remoteFileId = remoteFileId
    self.remoteFileType = remoteFileType
    self.title = title
    self.formatName = formatName
    self.pageCount = pageCount
    self.coverUrl = coverUrl
    self.comicSeries = comicSeries
    self.comicIssueTitle = comicIssueTitle
    self.comicVolume = comicVolume
    self.comicIssueNumber = comicIssueNumber
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && lhs.sourceType == rhs.sourceType
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && lhs.remoteFileId.map(textKey) == rhs.remoteFileId.map(textKey)
      && lhs.remoteFileType.map(textKey) == rhs.remoteFileType.map(textKey)
      && textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.formatName) == textKey(rhs.formatName)
      && lhs.pageCount == rhs.pageCount
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.comicSeries.map(textKey) == rhs.comicSeries.map(textKey)
      && lhs.comicIssueTitle.map(textKey) == rhs.comicIssueTitle.map(textKey)
      && lhs.comicVolume.map(textKey) == rhs.comicVolume.map(textKey)
      && lhs.comicIssueNumber.map(textKey) == rhs.comicIssueNumber.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.libraryId))
    hasher.combine(self.remoteId.map(textKey))
    hasher.combine(self.remoteFileId.map(textKey))
    hasher.combine(self.remoteFileType.map(textKey))
    hasher.combine(textKey(self.title))
    hasher.combine(textKey(self.formatName))
    hasher.combine(self.pageCount)
    hasher.combine(self.coverUrl.map(textKey))
    hasher.combine(self.comicSeries.map(textKey))
    hasher.combine(self.comicIssueTitle.map(textKey))
    hasher.combine(self.comicVolume.map(textKey))
    hasher.combine(self.comicIssueNumber.map(textKey))
  }
}

public struct DownloadEntry: Hashable, Sendable, ModelCopying {
  public var id: String
  public var selectedItemId: String
  public var selectedItemTitle: String
  public var sourceType: SourceType
  public var actionItems: [QueuedDownloadItem]
  public var trackedItemIds: ModelStringSet
  public var completedItemIds: ModelStringSet
  public var status: DownloadEntryStatus
  public var currentItemId: String?
  public var currentItemTitle: String?
  public var errorMessage: String?
  public var createdAtEpochMillis: Int64
  public var updatedAtEpochMillis: Int64
  public var completedAtEpochMillis: Int64?
  public init(
    id: String,
    selectedItemId: String,
    selectedItemTitle: String,
    sourceType: SourceType,
    actionItems: [QueuedDownloadItem],
    trackedItemIds: ModelStringSet,
    completedItemIds: ModelStringSet,
    status: DownloadEntryStatus,
    currentItemId: String? = nil,
    currentItemTitle: String? = nil,
    errorMessage: String? = nil,
    createdAtEpochMillis: Int64,
    updatedAtEpochMillis: Int64,
    completedAtEpochMillis: Int64? = nil
  ) {
    self.id = id
    self.selectedItemId = selectedItemId
    self.selectedItemTitle = selectedItemTitle
    self.sourceType = sourceType
    self.actionItems = actionItems
    self.trackedItemIds = trackedItemIds
    self.completedItemIds = completedItemIds
    self.status = status
    self.currentItemId = currentItemId
    self.currentItemTitle = currentItemTitle
    self.errorMessage = errorMessage
    self.createdAtEpochMillis = createdAtEpochMillis
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.completedAtEpochMillis = completedAtEpochMillis
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.selectedItemId) == textKey(rhs.selectedItemId)
      && textKey(lhs.selectedItemTitle) == textKey(rhs.selectedItemTitle)
      && lhs.sourceType == rhs.sourceType
      && lhs.actionItems == rhs.actionItems
      && lhs.trackedItemIds == rhs.trackedItemIds
      && lhs.completedItemIds == rhs.completedItemIds
      && lhs.status == rhs.status
      && lhs.currentItemId.map(textKey) == rhs.currentItemId.map(textKey)
      && lhs.currentItemTitle.map(textKey) == rhs.currentItemTitle.map(textKey)
      && lhs.errorMessage.map(textKey) == rhs.errorMessage.map(textKey)
      && lhs.createdAtEpochMillis == rhs.createdAtEpochMillis
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
      && lhs.completedAtEpochMillis == rhs.completedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(textKey(self.selectedItemId))
    hasher.combine(textKey(self.selectedItemTitle))
    hasher.combine(self.sourceType)
    hasher.combine(self.actionItems)
    hasher.combine(self.trackedItemIds)
    hasher.combine(self.completedItemIds)
    hasher.combine(self.status)
    hasher.combine(self.currentItemId.map(textKey))
    hasher.combine(self.currentItemTitle.map(textKey))
    hasher.combine(self.errorMessage.map(textKey))
    hasher.combine(self.createdAtEpochMillis)
    hasher.combine(self.updatedAtEpochMillis)
    hasher.combine(self.completedAtEpochMillis)
  }
}

public struct DownloadEntriesSnapshot: Hashable, Sendable, ModelCopying {
  public var entries: [DownloadEntry]
  public init(
    entries: [DownloadEntry]
  ) {
    self.entries = entries
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.entries == rhs.entries
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.entries)
  }
}

public struct DownloadsButtonState: Hashable, Sendable, ModelCopying {
  public var activeCount: Int
  public var progress: Float?
  public var hasFailed: Bool
  public init(
    activeCount: Int = 0,
    progress: Float? = 0,
    hasFailed: Bool = false
  ) {
    self.activeCount = activeCount
    self.progress = progress
    self.hasFailed = hasFailed
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.activeCount == rhs.activeCount
      && lhs.progress == rhs.progress
      && lhs.hasFailed == rhs.hasFailed
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.activeCount)
    hasher.combine(self.progress)
    hasher.combine(self.hasFailed)
  }
}

public enum DownloadEntryStatus: String, Hashable, Sendable, CaseIterable {
  case Queued, PausedConnectivity, Running, Canceling, Completed, Failed, Canceled
  internal var isActive: Bool {
    [.Queued, .PausedConnectivity, .Running, .Canceling].contains(self)
  }
}

extension DownloadEntry {
  public var actionItemIds: [String] { actionItems.map(\.id) }
  public var totalItemCount: Int { actionItems.count }
  public var completedItemCount: Int { completedItemIds.count }
  public var progressLabel: String {
    if totalItemCount <= 1 {
      switch status {
      case .Completed: return "Ready"
      case .Running: return "Downloading"
      case .PausedConnectivity: return "Waiting for server"
      case .Canceling: return "Canceling"
      default: break
      }
    }
    return "\(min(completedItemCount, totalItemCount))/\(totalItemCount) files"
  }
  public var canRetry: Bool { status == .Failed || status == .Canceled }
  public var canCancel: Bool { [.Queued, .PausedConnectivity, .Running].contains(status) }
  public var canRemove: Bool { status == .Failed || status == .Canceled }
  public var canOpen: Bool { status == .Completed }
}

extension DownloadEntriesSnapshot {
  public var activeEntries: [DownloadEntry] { entries.filter { $0.status.isActive } }
  public var failedEntries: [DownloadEntry] { entries.filter { $0.status == .Failed } }
  public var completedEntries: [DownloadEntry] {
    entries.filter { $0.status == .Completed || $0.status == .Canceled }
  }
  public var completionSignature: ModelStringSet {
    ModelStringSet(entries.flatMap { entry in entry.completedItemIds.map { "\(entry.id):\($0)" } })
  }
  public var activeTrackedItemIds: ModelStringSet {
    ModelStringSet(activeEntries.flatMap { Array($0.trackedItemIds) })
  }
  public var buttonState: DownloadsButtonState { buttonState(samples: [:]) }

  @MainActor public var liveButtonState: DownloadsButtonState {
    entries.contains { $0.status == .Running } ? buttonState(samples: LiveTransfers.shared.current) : buttonState
  }

  func buttonState(samples: [String: TransferProgress]) -> DownloadsButtonState {
    let active = activeEntries
    guard let runStartedAt = active.map(\.createdAtEpochMillis).min() else {
      return DownloadsButtonState(hasFailed: !failedEntries.isEmpty)
    }
    let run =
      active
      + entries.filter {
        $0.status == .Completed
          && ($0.completedAtEpochMillis ?? $0.updatedAtEpochMillis) >= runStartedAt
      }
    let total = run.reduce(0) { $0 + $1.totalItemCount }
    let completed = run.reduce(0) { $0 + min($1.completedItemCount, $1.totalItemCount) }
    // Each file contributes one unit. Count bytes only for the current uncommitted file.
    let partial = active.compactMap { entry -> Double? in
      guard entry.status == .Running, let sample = samples[entry.id], sample.item == entry.currentItemId,
        !entry.completedItemIds.contains(sample.item)
      else { return nil }
      return sample.fraction
    }
    let unknown = completed == 0 && partial.isEmpty && active.contains { $0.status == .Running }
    let fraction = total == 0 ? 0 : min(1, (Double(completed) + partial.reduce(0, +)) / Double(total))
    return DownloadsButtonState(
      activeCount: active.count,
      progress: unknown && total > 0 ? nil : Float(fraction),
      hasFailed: !failedEntries.isEmpty)
  }
}
