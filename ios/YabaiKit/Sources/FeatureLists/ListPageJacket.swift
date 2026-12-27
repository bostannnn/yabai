import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The number and check are drawn by Lists. Reserve their space on a generated
/// jacket too. VisibleResolvedLibraryCover has no emptyCoverContent slot.
struct ListPageJacket: View {
  let item: ReadableItem
  let art: ListFolderArt
  @Environment(\.libraryCoverGeneration) private var generation

  private struct Key: Hashable {
    let item: ReadableItem
    let generation: Int64
  }

  var body: some View {
    ResolvedLibraryCover(item: item, coverImageUrlProvider: art.tones, emptyCoverContent: {
      AnyView(LibraryCoverPlaceholder(item: item, reserveTopBadge: true))
    })
    .task(latest: Key(item: item, generation: generation)) {
      art.onCoverVisible?(item, .Grid)
    }
  }
}
