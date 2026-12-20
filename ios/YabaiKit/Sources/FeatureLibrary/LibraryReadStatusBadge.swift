import SwiftUI
import YabaiUI

public struct LibraryReadStatusBadge: View {
  public init() {}
  public var body: some View {
    AppFinishedCheck(size: AppLayout.roundCheckSize, iconSize: AppLayout.sheetLabelTop)
      .accessibilityLabel("Read")
  }
}
