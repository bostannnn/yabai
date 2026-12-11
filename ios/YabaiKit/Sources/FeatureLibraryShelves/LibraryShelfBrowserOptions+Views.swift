import FeatureLibrary
import SwiftUI
import YabaiUI

public struct LibraryShelfBrowserOptionsButton: View {
  let state: LibraryShelfItemsBrowserState
  public init(state: LibraryShelfItemsBrowserState) { self.state = state }
  public var body: some View {
    if state.usesOptionsSheet {
      LibraryBrowseOptionsMenu(state: state.options, iconOnly: true, icon: .MoreHoriz)
    } else {
      AppNativeMenu("Sort and view: \(state.options.label)", sections: state.options.optionSections.map { section in
        .init(id: section.id, title: section.title, actions: section.options.map { option in
          .init(id: option.id, title: option.label, icon: option.selected ? .Check : nil, enabled: option.enabled) {
            state.options.select(sectionID: section.id, optionID: option.id)
          }
        })
      })
    }
  }
}
