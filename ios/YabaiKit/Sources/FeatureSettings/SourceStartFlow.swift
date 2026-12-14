import CoreModel
import SwiftUI
import YabaiUI

public enum SourceStartMode: Hashable, Sendable {
  case firstLaunch, addSource
}

extension SourceType {
  internal func startChoiceLine() -> String {
    profile.startChoiceLine
  }
}

/// First launch is a content-title owner (titles.md).
struct SourceStartHeading: View {
  let title: String
  let lead: String?
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.actionGap) {
      AppScreenTitle(title)
      if let lead { SettingsPageLine(lead, style: DesignTokens.Typography.bodyLarge) }
    }
  }
}
