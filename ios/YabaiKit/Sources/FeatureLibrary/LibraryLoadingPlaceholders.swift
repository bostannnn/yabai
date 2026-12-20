import SwiftUI
import YabaiUI

public let LibraryGridLoadingTag = "library-grid-loading"
public struct LoadingLibraryState: View {
  @Environment(\.loopColors) private var colors
  let columns: Int
  public init(columns: Int) { self.columns = max(1, columns) }
  public var body: some View {
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap), count: columns),
      spacing: LoopReadingLayout.gridRowGap
    ) {
      ForEach(0..<max(12, columns * 3), id: \.self) { _ in
        Rectangle().fill(colors.soft).aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
          .accessibilityHidden(true)
      }
    }
    .appSkeletonPulse()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Loading books")
    .accessibilityIdentifier(LibraryGridLoadingTag)
  }
}
