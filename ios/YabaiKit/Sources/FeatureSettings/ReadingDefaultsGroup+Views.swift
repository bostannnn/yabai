import FeatureReaderPreferences
import SwiftUI
import YabaiUI

struct ReadingDefaultsGroup: View {
  let rows: [ReadingDefaultsRow]
  let onDirection: (String, ComicReadingDirection) -> Void
  let onMode: (String, ComicReaderMode) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      AppSettingsGroup(label: "Reading defaults") {
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
          if index > 0 { AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon) }
          AppSettingsRow(
            row.title,
            supportingContent: {
              VStack(spacing: AppLayout.actionGap) {
                if let direction = row.direction {
                  AppSegmentedRow {
                    ForEach(ComicReadingDirection.allCases, id: \.self) { option in
                      AppSegment(option.wordsLabel, selected: option == direction) {
                        onDirection(row.libraryId, option)
                      }.accessibilityLabel("\(option.wordsLabel), \(row.title)")
                    }
                  }
                }
                if let mode = row.mode {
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
      SettingsPageLine(ReadingDefaultsNote)
    }
  }
}
