import CoreModel
import SwiftUI
import YabaiUI

extension SourceType {
  /// A source's own colour, for its mark and its name where the page is about it.
  public func markColor(_ colors: LoopColors) -> Color {
    switch navigationIcon() {
    case .Folder: colors.positive
    case .Shelf: colors.highlight
    default: colors.action
    }
  }
}

/// A source's icon on a tile of its own colour: the start of its row where the source is the subject.
public struct SourceMark: View {
  @Environment(\.loopColors) private var colors
  private static let tint = 0.13
  let source: SourceType
  public init(_ source: SourceType) { self.source = source }

  public var body: some View {
    let color = source.markColor(colors)
    AppIcon(source.navigationIcon()).foregroundStyle(color)
      .frame(width: LoopSettingsLayout.sourceMark, height: LoopSettingsLayout.sourceMark)
      .background(color.opacity(colors.highContrast ? 0 : Self.tint),
                  in: RoundedRectangle(cornerRadius: AppLayout.gridGap))
      .accessibilityHidden(true)
  }
}
