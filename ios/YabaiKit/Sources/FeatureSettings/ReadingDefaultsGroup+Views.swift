import FeatureReaderPreferences
import SwiftUI
import YabaiUI

struct ReadingDefaultsGroup: View {
  let rows: [ReadingDefaultsRow]
  let onDirection: (String, ComicReadingDirection) -> Void
  let onMode: (String, ComicReaderMode) -> Void

  @State private var presented = false

  var body: some View {
    AppSettingsGroup() {
      AppSettingsRow(
        "Reading defaults", supporting: "Layout and direction by library", icon: .CollectionsBookmark,
        onClick: { presented = true })
    }
    .modifier(AppSideSheet(isPresented: $presented, title: "Reading defaults", height: .content, loop: true) {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        SettingsPageLine(ReadingDefaultsNote)
        libraries
      }.padding(AppLayout.inset)
    })
  }

  private var libraries: some View {
    AppSettingsGroup() {
      ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
        if index > 0 { AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon) }
        AppSettingsRow(
          row.title,
          supportingContent: {
            VStack(spacing: AppLayout.actionGap) {
              if let direction = row.direction {
                AppGroupLabel("Direction").frame(maxWidth: .infinity, alignment: .leading)
                AppSegmentedRow {
                  ForEach(ComicReadingDirection.allCases, id: \.self) { option in
                    AppSegment(option.wordsLabel, selected: option == direction) {
                      onDirection(row.libraryId, option)
                    }.accessibilityLabel("\(option.wordsLabel), \(row.title)")
                  }
                }
              }
              if let mode = row.mode {
                AppGroupLabel("Open as").frame(maxWidth: .infinity, alignment: .leading)
                AppSegmentedRow {
                  ForEach(ComicReaderMode.allCases, id: \.self) { option in
                    AppSegment(option.label, selected: option == mode) {
                      onMode(row.libraryId, option)
                    }.accessibilityLabel("\(option.label), \(row.title)")
                  }
                }
              }
            }.padding(.top, AppLayout.headingGap)
          })
      }
    }
  }
}
