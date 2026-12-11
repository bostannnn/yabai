import CoreModel
import FeatureLibrary
import SwiftUI

public struct JournalCoverArt: View {
  @Environment(\.journalCoverImageUrlProvider) private var environmentProvider
  @Environment(\.journalOnCoverVisible) private var environmentVisible
  let imageVariant: LibraryCoverImageVariant
  let item: JournalItemRef
  let catalogItem: ReadableItem?
  let provider: LibraryCoverURLProvider?
  let visible: LibraryCoverVisibleAction?
  public init(item: JournalItemRef, catalogItem: ReadableItem? = nil, imageVariant: LibraryCoverImageVariant = .ShelfRow,
              coverImageUrlProvider: LibraryCoverURLProvider? = nil,
              onCoverVisible: LibraryCoverVisibleAction? = nil) {
    self.imageVariant = imageVariant
    self.item = item; self.catalogItem = catalogItem; provider = coverImageUrlProvider; visible = onCoverVisible
  }
  public var body: some View {
    VisibleResolvedLibraryCover(item: catalogItem ?? item.toReadableItem(), coverImageUrlProvider: provider ?? environmentProvider, onCoverVisible: visible ?? environmentVisible, imageVariant: imageVariant)
  }
}

private struct JournalCoverProviderKey: EnvironmentKey {
  static let defaultValue: LibraryCoverURLProvider = { item, _ in item.coverUrl }
}
private struct JournalCoverVisibleKey: EnvironmentKey {
  static let defaultValue: LibraryCoverVisibleAction = { _, _ in }
}
public extension EnvironmentValues {
  var journalCoverImageUrlProvider: LibraryCoverURLProvider {
    get { self[JournalCoverProviderKey.self] }
    set { self[JournalCoverProviderKey.self] = newValue }
  }
  var journalOnCoverVisible: LibraryCoverVisibleAction {
    get { self[JournalCoverVisibleKey.self] }
    set { self[JournalCoverVisibleKey.self] = newValue }
  }
}
