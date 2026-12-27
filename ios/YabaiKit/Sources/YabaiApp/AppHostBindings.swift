import CoreModel
import FeatureLibrary
import FeatureTranslation
import SwiftUI

extension View {
  /// Apply once on the visible root. The shell selects startupTheme or the live theme.
  @MainActor public func yabaiAppServices(_ graph: YabaiAppGraph) -> some View {
    environment(\.libraryCoverImageLoader, graph.coverLoader)
      .environment(\.libraryCoverPalettes, graph.palettes)
      .translationModelPreparer(graph.preparer)
  }
}

extension YabaiAppGraph {
  /// Bind on creation of the library screen for this source and window.
  public func bindLibraryProviders(to screen: LibraryScreenState) {
    screen.coverURL = { [owner] in owner.coverImageUrlFor($0, variant: $1) }
    screen.prefetchKey = { [owner] in owner.coverPrefetchKeyFor($0, variant: $1) }
    screen.onCoverVisible = { [owner] in owner.ensureCoverCached($0, variant: $1) }
    screen.seriesStackResolver = { [resolver = services.seriesStacks] in try await resolver.resolve(roots: $0) }
    screen.badgeResolver = { [owner] in try await owner.resolvePagedWindowBadges(rootItems: $0) }
    screen.alphabetProvider = { [catalog = stores.remoteCatalog, source = screen.input.source] in
      catalog.alphabetSections(source: source, sortMode: $0)
    }
  }
}
