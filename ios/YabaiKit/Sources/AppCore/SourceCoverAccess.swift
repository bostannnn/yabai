import CoreModel
import FeatureLibraryCovers

public protocol SourceCoverAccess: Sendable {
  func remoteCoverUrl(item: ReadableItem) -> String?
  func backfillTarget(item: ReadableItem) -> DownloadedRemoteCoverBackfillTarget
}

public struct DownloadedRemoteCoverBackfillTarget: Hashable, Sendable {
  public let storage: RemoteCoverStorageDirectory
  public let baseFileName: String
  public let legacyBaseFileNames: [String]

  public init(storage: RemoteCoverStorageDirectory, baseFileName: String, legacyBaseFileNames: [String]) {
    self.storage = storage
    self.baseFileName = baseFileName
    self.legacyBaseFileNames = legacyBaseFileNames
  }

  public static func == (a: Self, b: Self) -> Bool {
    a.storage == b.storage && textEquals(a.baseFileName, b.baseFileName)
      && a.legacyBaseFileNames.elementsEqual(b.legacyBaseFileNames, by: textEquals)
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(storage)
    hasher.combine(textKey(baseFileName))
    hasher.combine(legacyBaseFileNames.map(textKey))
  }
}
