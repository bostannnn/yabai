import CoreModel
import SwiftUI
import YabaiUI

public struct AlphabetNavigationRail: View {
  let sections: [String]
  let active: String?
  let select: (String) -> Void
  public init(
    sections: [String], activeSection: String?, onSectionSelected: @escaping (String) -> Void
  ) {
    self.sections = sections
    active = activeSection
    select = onSectionSelected
  }
  public var body: some View {
    AppLetterStrip(
      letters: sections, present: ModelStringSet(sections), current: active, onLetter: select)
  }
}
public struct LibraryBackToTopButton: View {
  let action: () -> Void
  public init(onClick: @escaping () -> Void) { action = onClick }
  public var body: some View {
    AppTonalIconButton(.VerticalAlignTop, label: "Back to top", action: action).appToastAvoiding()
      .accessibilityIdentifier("library-back-to-top")
  }
}
