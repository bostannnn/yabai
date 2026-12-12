import FeatureLibrary
import FeatureLibraryCovers

extension LibraryCoverImageVariant {
  public func toCoverAssetVariant() -> LibraryCoverVariant {
    switch self {
    case .Grid: .Grid
    case .GridLarge: .GridLarge
    case .GridExtraLarge: .GridExtraLarge
    case .Detailed: .Detail
    case .ShelfPreview, .ShelfRow: .Shelf
    }
  }
}
