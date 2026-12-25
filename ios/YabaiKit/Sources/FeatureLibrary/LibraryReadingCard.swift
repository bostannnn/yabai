import CoreModel
import SwiftUI
import YabaiUI

public enum LibraryReadingCardDefaults {
  public static let height: CGFloat = 160
  public static let coverWidth: CGFloat = 80
  public static let cornerRadius = DesignTokens.Radius.radiusContainer
  public static let padding = AppLayout.inset
  public static let coverGap = AppLayout.gridGap
  static let menuClearance: CGFloat = 28
  static let trackAlpha = 0.14
}
public let LibraryReadingCardSideBySideColumns = 6
public let LibraryReadingCardBesideColumns = 2
extension LibraryGridColumns {
  public func readingCardBesideWidth(spacing: Float) -> Float? {
    count >= LibraryReadingCardSideBySideColumns ? cellWidth * 2 + spacing : nil
  }
  public func readingCardWidth(spacing: Float) -> Float? {
    count >= LibraryReadingCardSideBySideColumns ? cellWidth * 3 + spacing * 2 : nil
  }
}
public struct LibraryReadingCard: View {
  @Environment(\.appTheme) private var theme
  @Environment(\.dynamicTypeSize) private var typeSize
  let item: ReadableItem
  let progress: ItemProgressSummary?
  let overline: String
  let provider: LibraryCoverURLProvider
  let visible: LibraryCoverVisibleAction
  let variant: LibraryCoverImageVariant
  let action: () -> Void
  let label: String
  let context: LibraryItemActionContext
  let timeLeft: Int64?
  let footnote: String?
  let now: Int64
  let zone: TimeZone
  public init(
    item: ReadableItem, progress: ItemProgressSummary?, overline: String,
    coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    onCoverVisible: @escaping LibraryCoverVisibleAction,
    imageVariant: LibraryCoverImageVariant = .Grid, onContinue: @escaping () -> Void,
    continueLabel: String = "Continue", actionContext: LibraryItemActionContext = .init(),
    timeLeftMillis: Int64? = nil, footnote: String? = nil,
    nowMillis: Int64 = Int64(Date().timeIntervalSince1970 * 1000), zone: TimeZone = .current
  ) {
    self.item = item
    self.progress = progress
    self.overline = overline
    provider = coverImageUrlProvider
    visible = onCoverVisible
    variant = imageVariant
    action = onContinue
    label = continueLabel
    context = actionContext
    timeLeft = timeLeftMillis
    self.footnote = footnote
    now = nowMillis
    self.zone = zone
  }
  public var headline: String {
    [
      overline,
      libraryLastReadDay(
        lastReadAtEpochMillis: progress?.lastReadAtEpochMillis ?? 0, nowMillis: now, zone: zone)?
        .text,
    ].compactMap { $0 }.joined(separator: " · ")
  }
  public var lines: [String] {
    libraryReadingCardLines(
      author: item.librarySecondaryText(), progress: progress, footnote: footnote, tall: false)
  }
  public var barLabel: String {
    (try? libraryReadingCardBarLabel(progress: progress, timeLeftMillis: timeLeft)) ?? ""
  }
  var spokenDetails: String {
    ([item.libraryPrimaryText(), headline] + lines + [barLabel]).filter { !$0.isEmpty }.joined(separator: ", ")
  }
  public func openDetails() { context.onOpenItemPage(item) }
  public var body: some View {
    AppPanel(color: .surfaceCard, radius: LibraryReadingCardDefaults.cornerRadius) {
      AppCoverButton(label, action: action) {
        let layout = typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: LibraryReadingCardDefaults.coverGap))
          : AnyLayout(HStackLayout(spacing: LibraryReadingCardDefaults.coverGap))
        layout {
          VisibleResolvedLibraryCover(
            item: item, coverImageUrlProvider: provider, onCoverVisible: visible,
            imageVariant: variant
          )
          .frame(width: LibraryReadingCardDefaults.coverWidth,
                 height: typeSize > .large
                    ? LibraryReadingCardDefaults.coverWidth / CGFloat(LibraryCoverAspectRatio) : nil)
          LibraryReadingCardText(
            title: item.libraryPrimaryText(), overline: headline, lines: lines,
            progress: progress, timeLeftMillis: timeLeft, comic: item.isComic)
            .appDynamicType()
        }.padding(LibraryReadingCardDefaults.padding).frame(
          height: typeSize > .large ? nil : LibraryReadingCardDefaults.height)
      }.accessibilityValue(spokenDetails)
    }.overlayPreferenceValue(ReadingOverlineCenter.self) { center in
      GeometryReader { proxy in
        if let center {
          AppIconButton(
            .MoreHoriz, label: "Details", iconSize: AppLayout.fieldIcon, action: openDetails
          ).foregroundStyle(theme.colors[.onSurfaceVariant].color)
            .accessibilityValue(item.libraryPrimaryText())
            .frame(maxWidth: .infinity, alignment: .trailing)
            .offset(y: proxy[center].y - AppLayout.iconButtonSize / 2)
        }
      }
    }
  }
}
public struct LibrarySeriesReadingCard: View {
  let next: LibrarySeriesNext
  let progress: ItemProgressSummary?
  let metrics: LibraryGridMetrics
  let provider: LibraryCoverURLProvider
  let visible: LibraryCoverVisibleAction
  let selected: (ReadableItem) -> Void
  let context: LibraryItemActionContext
  let overline: String?
  let timeLeft: Int64?
  public init(
    next: LibrarySeriesNext, progress: ItemProgressSummary?,
    gridMetrics: LibraryGridMetrics = .init(),
    coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    onCoverVisible: @escaping LibraryCoverVisibleAction,
    onItemSelected: @escaping (ReadableItem) -> Void,
    actionContext: LibraryItemActionContext = .init(), overline: String? = nil,
    timeLeftMillis: Int64? = nil
  ) {
    self.next = next
    self.progress = progress
    metrics = gridMetrics
    provider = coverImageUrlProvider
    visible = onCoverVisible
    selected = onItemSelected
    context = actionContext
    self.overline = overline
    timeLeft = timeLeftMillis
  }
  public var body: some View {
    LibraryReadingCard(
      item: next.item, progress: progress,
      overline: overline ?? (next.inProgress ? "Continue reading" : "Up next in this series"),
      coverImageUrlProvider: provider, onCoverVisible: visible,
      imageVariant: metrics.coverImageVariant,
      onContinue: { selected(next.item) }, continueLabel: next.inProgress ? "Continue" : "Start",
      actionContext: context, timeLeftMillis: timeLeft)
  }
}
