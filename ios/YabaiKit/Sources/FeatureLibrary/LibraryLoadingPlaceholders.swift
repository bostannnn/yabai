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
      spacing: AppLayout.gridGap
    ) {
      ForEach(0..<(columns * 3), id: \.self) { _ in
        Rectangle().fill(colors.raised).aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
          .appSkeletonPulse().accessibilityHidden(true)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Loading books")
    .accessibilityIdentifier(LibraryGridLoadingTag)
  }
}
