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
  public static let sliderTouchHeight: CGFloat = 48
  public static let metaStyle = DesignTokens.Typography.labelMedium.adjusted(size: 13, weight: 600)
}
public struct ReaderDockProgress: View {
  let pageValue: String
  let onPageTurn: (PageCurlTarget) -> Void
  let progress: Float
  let percentLabel: String
  let positionLabel: String
  let readingDirection: ComicReadingDirection
  let chapterMarks: [Float]
  let onProgressSelected: ((Float) -> Void)?
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  public init(
    progress: Float, percentLabel: String, positionLabel: String,
    page: Int, pageCount: Int, pageValue: String? = nil, onPageTurn: @escaping (PageCurlTarget) -> Void,
    readingDirection: ComicReadingDirection = .ltr,
    chapterMarks: [Float] = [], onProgressSelected: ((Float) -> Void)? = nil
  ) {
    if let pageValue { self.pageValue = pageValue }
    else if page <= 0 { self.pageValue = positionLabel }
    else { self.pageValue = pageCount > 0 ? "Page \(page) of \(pageCount)" : "Page \(page)" }
    self.onPageTurn = onPageTurn
    self.progress = progress
    self.percentLabel = percentLabel
    self.positionLabel = positionLabel
    self.readingDirection = readingDirection
    self.chapterMarks = chapterMarks
    self.onProgressSelected = onProgressSelected
  }

  package func adjust(_ direction: AccessibilityAdjustmentDirection) {
    switch direction {
    case .increment: onPageTurn(.Next)
    case .decrement: onPageTurn(.Previous)
    @unknown default: break
    }
  }

  public var body: some View {
    let c = readerOverlayTokens(theme: theme).colors
    HStack(spacing: AppLayout.controlInset) {
      Text(percentLabel).foregroundStyle(colors.action).fixedSize().accessibilityHidden(true)
      AppReaderProgressTrack(
        progress: progress, reversed: readingDirection == .rtl, marks: chapterMarks,
        trackHeight: ReaderDockDefaults.trackHeight,
        tickSize: .init(width: ReaderDockDefaults.tickWidth, height: ReaderDockDefaults.tickHeight),
        knobSize: .init(width: ReaderDockDefaults.knobWidth, height: ReaderDockDefaults.knobHeight),
        touchHeight: ReaderDockDefaults.sliderTouchHeight, track: c.track.color,
        accent: colors.action,
        container: c.container.color, secondary: c.secondaryText.color,
        foreground: c.primaryText.color, onSelected: onProgressSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading position")
        .accessibilityIdentifier("reader-page-slider")
        .accessibilityValue(pageValue)
        .accessibilityCustomContent("Progress", Text(percentLabel), importance: .high)
        .accessibilityAdjustableAction(adjust)
      Text(positionLabel).foregroundStyle(c.secondaryText.color).fixedSize().accessibilityHidden(true)
    }.appTextStyle(ReaderDockDefaults.metaStyle).monospacedDigit().lineLimit(1)
      .environment(\.layoutDirection, .leftToRight)
  }
}
