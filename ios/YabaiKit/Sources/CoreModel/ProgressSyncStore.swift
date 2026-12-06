// Port of ProgressSyncStore.kt. Keep behavior aligned with Android.
import Foundation

public struct ProgressSyncSnapshot: Hashable, Sendable, ModelCopying {
  public var itemId: String
  public var locatorType: LocatorType
  public var page: Int?
  public var cfi: String?
  public var percent: Double?
  public var isFinished: Bool
  public var isExplicitUnreadReset: Bool
  public var syncState: SyncState
  public var updatedAtEpochMillis: Int64

  public init(
    itemId: String,
    locatorType: LocatorType,
    page: Int? = nil,
    cfi: String? = nil,
    percent: Double? = nil,
    isFinished: Bool = false,
    isExplicitUnreadReset: Bool = false,
    syncState: SyncState = SyncState.CLEAN,
    updatedAtEpochMillis: Int64 = currentEpochMillis()
  ) {
    self.itemId = itemId
    self.locatorType = locatorType
    self.page = page
    self.cfi = cfi
    self.percent = percent
    self.isFinished = isFinished
    self.isExplicitUnreadReset = isExplicitUnreadReset
    self.syncState = syncState
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }
}

public struct ProgressSyncLocator: Hashable, Sendable, ModelCopying {
  public var locatorType: LocatorType
  public var page: Int?
  public var cfi: String?
  public var percent: Double?

  public init(
    locatorType: LocatorType,
    page: Int? = nil,
    cfi: String? = nil,
    percent: Double? = nil
  ) {
    self.locatorType = locatorType
    self.page = page
    self.cfi = cfi
    self.percent = percent
  }
}

public protocol ProgressSyncStore: Sendable {
  var isHydratedFlow: ModelFlow<Bool> { get }
  var progressByItemIdFlow: ModelFlow<ModelStringMap<ProgressSyncSnapshot>> { get }
  func currentProgressByItemId() -> ModelStringMap<ProgressSyncSnapshot>
  func getProgress(item: ReadableItem) -> ProgressSyncSnapshot?
  func saveProgress(
    item: ReadableItem, locator: ProgressSyncLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64)
  func replaceProgressIfCurrent(expected: ProgressSyncSnapshot, replacement: ProgressSyncSnapshot?)
    async throws -> Bool
  func clearProgress(itemId: String)
  func clearLocalReaderPosition(item: ReadableItem)
  func clearItem(itemId: String)
}
extension ProgressSyncStore {
  public func clearLocalReaderPosition(item: ReadableItem) {}
}

extension ProgressSyncSnapshot {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.locatorType == rhs.locatorType
      && lhs.page == rhs.page
      && lhs.cfi.map(textKey) == rhs.cfi.map(textKey)
      && lhs.percent.map(doubleValueKey) == rhs.percent.map(doubleValueKey)
      && lhs.isFinished == rhs.isFinished
      && lhs.isExplicitUnreadReset == rhs.isExplicitUnreadReset
      && lhs.syncState == rhs.syncState
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.itemId))
    hasher.combine(self.locatorType)
    hasher.combine(self.page)
    hasher.combine(self.cfi.map(textKey))
    hasher.combine(self.percent.map(doubleValueKey))
    hasher.combine(self.isFinished)
    hasher.combine(self.isExplicitUnreadReset)
    hasher.combine(self.syncState)
    hasher.combine(self.updatedAtEpochMillis)
  }
}
extension ProgressSyncLocator {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.locatorType == rhs.locatorType
      && lhs.page == rhs.page
      && lhs.cfi.map(textKey) == rhs.cfi.map(textKey)
      && lhs.percent.map(doubleValueKey) == rhs.percent.map(doubleValueKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.locatorType)
    hasher.combine(self.page)
    hasher.combine(self.cfi.map(textKey))
    hasher.combine(self.percent.map(doubleValueKey))
  }
}

extension ProgressSyncStore {
  /// Default arguments forward through the protocol requirement, retaining dynamic dispatch.
  public func saveProgress(
    item: ReadableItem, locator: ProgressSyncLocator,
    isFinished: Bool = false, isExplicitUnreadReset: Bool = false, syncState: SyncState = .CLEAN,
    pageCount: Int? = nil, updatedAtEpochMillis: Int64 = currentEpochMillis(), _defaults: Void = ()
  ) {
    saveProgress(
      item: item, locator: locator, isFinished: isFinished,
      isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState, pageCount: pageCount, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
