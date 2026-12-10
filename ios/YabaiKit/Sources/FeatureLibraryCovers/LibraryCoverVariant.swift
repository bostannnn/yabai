import CoreModel
import Foundation

public enum LibraryCoverVariant: String, CaseIterable, Hashable, Sendable {
  case Grid, GridLarge, GridExtraLarge, Shelf, Detail
  public var fileKey: String {
    switch self {
    case .Grid: "grid-v3"
    case .GridLarge: "grid-large-v3"
    case .GridExtraLarge: "grid-extra-large-v3"
    case .Shelf: "shelf-v3"
    case .Detail: "detail-v3"
    }
  }
  public var width: Int {
    switch self {
    case .Grid: 480
    case .GridLarge: 720
    case .Shelf: 432
    default: 960
    }
  }
  public var height: Int { width * 3 / 2 }
}
public func thumbnailDirectoryName(storageDirectoryName: String, variant: LibraryCoverVariant)
  -> String
{
  thumbnailDirectoryPrefix(storageDirectoryName: storageDirectoryName) + variant.fileKey
}
public func thumbnailDirectoryPrefix(storageDirectoryName: String) -> String {
  storageDirectoryName + "-thumbs-"
}
public func thumbnailFileName(baseFileName: String, variant: LibraryCoverVariant) -> String {
  let units = textKey(baseFileName)
  let base =
    units.lastIndex(of: 46).map { String(decoding: units[..<$0], as: UTF16.self) } ?? baseFileName
  return base + "-\(variant.fileKey).jpg"
}
