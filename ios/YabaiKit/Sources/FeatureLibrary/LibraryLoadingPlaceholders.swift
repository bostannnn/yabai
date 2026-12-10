import SwiftUI
import YabaiUI

public let LibraryGridLoadingTag = "library-grid-loading"
public struct LoadingLibraryState: View {
  let columns: Int
  public init(columns: Int) { self.columns = max(1, columns) }
  public var body: some View {
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap), count: columns),
      spacing: AppLayout.gridGap
    ) {
      ForEach(0..<(columns * 2), id: \.self) { _ in LibraryGridPlaceholderCard() }
    }.accessibilityIdentifier(LibraryGridLoadingTag)
  }
}
