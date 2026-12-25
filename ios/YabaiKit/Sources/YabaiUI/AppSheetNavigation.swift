import SwiftUI

/// A sheet keeps its own native page stack while AppPanelHeader owns Back and Close.
public struct AppSheetNavigation<Page: Hashable, PageContent: View>: View {
  @Binding var pages: [Page]
  let content: (Page) -> PageContent
  public init(pages: Binding<[Page]>, @ViewBuilder content: @escaping (Page) -> PageContent) {
    _pages = pages; self.content = content
  }
  public var body: some View {
    if let root = pages.first {
      NavigationStack(path: Binding(get: { Array(pages.dropFirst()) }, set: { pages = [root] + $0 })) {
        page(root).navigationDestination(for: Page.self) { page($0) }
      }
      // NavigationStack owns its interactive edge pop. Installing the modal-only
      // AppInternalBackAction as well could pop a three-page stack twice.
    }
  }
  private func page(_ value: Page) -> some View {
    ScrollViewReader { reader in
      ScrollView {
        VStack(spacing: 0) {
          Color.clear.frame(height: 0).id("sheet-page-top")
          content(value).frame(maxWidth: .infinity, alignment: .leading)
        }
      }.appSheetScrollContent().onAppear { reader.scrollTo("sheet-page-top", anchor: .top) }
        #if os(iOS)
        // The enclosing LoopPanelFill spans the header, navigation and footer.
        // Restarting its gradient inside each destination would leave seams.
        .containerBackground(.clear, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        #endif
    }
  }
}
