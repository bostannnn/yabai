import CoreModel

public struct RemoteCoverStorageDirectory: Hashable, Sendable {
  public let storageDirectoryName: String
  public let legacyDirectoryName: String?
  public init(storageDirectoryName: String, legacyDirectoryName: String? = nil) {
    self.storageDirectoryName = storageDirectoryName
    self.legacyDirectoryName = legacyDirectoryName
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.storageDirectoryName, b.storageDirectoryName)
      && a.legacyDirectoryName.map(textKey) == b.legacyDirectoryName.map(textKey)
  }
  public func hash(into h: inout Hasher) {
    h.combine(textKey(storageDirectoryName))
    h.combine(legacyDirectoryName.map(textKey))
  }
}
public let KAVITA_COVER_DIRECTORY_NAME = "kavita-covers"
public let KAVITA_LEGACY_COVER_DIRECTORY_NAME = "kavita-covers"
public let STUMP_COVER_DIRECTORY_NAME = "stump-covers"
public let STUMP_LEGACY_COVER_DIRECTORY_NAME = "stump-covers"
public let GRIMMORY_COVER_DIRECTORY_NAME = "grimmory-covers"
public let GRIMMORY_LEGACY_COVER_DIRECTORY_NAME = "grimmory-covers"
