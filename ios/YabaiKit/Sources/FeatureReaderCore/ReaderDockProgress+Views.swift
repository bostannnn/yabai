import FeatureReaderPreferences
import SwiftUI
import YabaiUI

public enum ReaderDockDefaults {
  public static let rowHeight: CGFloat = 60
  public static let trackHeight: CGFloat = 8
  public static let tickWidth: CGFloat = 2
  public static let tickHeight: CGFloat = 14
  public static let knobWidth: CGFloat = 4
  public static let knobHeight: CGFloat = 20
  public static let sliderTouchHeight: CGFloat = 32
  public static let metaStyle = DesignTokens.Typography.labelMedium.adjusted(size: 13, weight: 600)
}
public struct ReaderDockProgress: View {
  let progress: Float
  let percentLabel: String
  let positionLabel: String
  let readingDirection: ComicReadingDirection
  let chapterMarks: [Float]
  let onProgressSelected: ((Float) -> Void)?
  @Environment(\.appTheme) private var theme
  public init(
    progress: Float, percentLabel: String, positionLabel: String,
    readingDirection: ComicReadingDirection = .ltr,
    chapterMarks: [Float] = [], onProgressSelected: ((Float) -> Void)? = nil
  ) {
    self.progress = progress
    self.percentLabel = percentLabel
    self.positionLabel = positionLabel
    self.readingDirection = readingDirection
    self.chapterMarks = chapterMarks
    self.onProgressSelected = onProgressSelected
  }
  public var body: some View {
    let c = readerOverlayTokens(theme: theme).colors
    HStack(spacing: AppLayout.controlInset) {
      Text(percentLabel).foregroundStyle(c.primaryText.color).fixedSize()
      AppReaderProgressTrack(
        progress: progress, reversed: readingDirection == .rtl, marks: chapterMarks,
        trackHeight: ReaderDockDefaults.trackHeight,
        tickSize: .init(width: ReaderDockDefaults.tickWidth, height: ReaderDockDefaults.tickHeight),
        knobSize: .init(width: ReaderDockDefaults.knobWidth, height: ReaderDockDefaults.knobHeight),
        touchHeight: ReaderDockDefaults.sliderTouchHeight, track: c.track.color,
        accent: c.accent.color,
        container: c.container.color, secondary: c.secondaryText.color,
        foreground: c.primaryText.color, onSelected: onProgressSelected)
      Text(positionLabel).foregroundStyle(c.secondaryText.color).fixedSize()
    }.appTextStyle(ReaderDockDefaults.metaStyle).monospacedDigit().lineLimit(1)
      .environment(\.layoutDirection, .leftToRight)
  }
}
