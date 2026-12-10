import CoreModel
import Observation
import SwiftUI
import YabaiUI

@MainActor @Observable public final class LibraryCardMarqueeState {
  public private(set) var elapsed: Int64 = 0
  public private(set) var running = false
  public init() {}
  public func offset(title: String, textWidth: CGFloat, availableWidth: CGFloat) -> CGFloat {
    guard title.utf16.count >= 32, textWidth > availableWidth else { return 0 }
    let distance = textWidth + availableWidth / 3
    let travel = CGFloat(max(0, elapsed - 1_200)) / 1_000 * 30
    return travel >= distance ? 0 : -travel
  }
  public func run(
    title: String, textWidth: CGFloat, availableWidth: CGFloat,
    sleep: LibraryScreenSleep = libraryScreenSleep
  ) async throws {
    elapsed = 0
    guard title.utf16.count >= 32, textWidth > availableWidth else { return }
    running = true
    defer { running = false }
    let end = Int64(ceil((textWidth + availableWidth / 3) / 30 * 1_000)) + 1_200
    while elapsed < end {
      try await sleep(16)
      try Task.checkCancellation()
      elapsed += 16
    }
  }
}
public struct LibraryCoverActionCard: View {
  @Environment(\.appTheme) private var theme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let item: ReadableItem
  let title: String
  let provider: LibraryCoverURLProvider
  let variant: LibraryCoverImageVariant
  let downloaded: Bool
  let read: Bool
  let fadeRead: Bool
  let showReadBadge: Bool
  let showTitle: Bool
  let supporting: String?
  let trailing: String?
  let reserveTrailing: Bool
  let pile: Bool
  let progress: Float?
  let rating: LibraryRatingBadgeState?
  let selection: Bool?
  let action: () -> Void
  let menu: [AppContextAction]
  @State private var marquee = LibraryCardMarqueeState()
  public init(
    item: ReadableItem, title: String, coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    imageVariant: LibraryCoverImageVariant = .Grid, isDownloaded: Bool = false,
    isRead: Bool = false,
    fadeRead: Bool = false, showReadBadge: Bool = true, showTitle: Bool = true,
    supportingText: String? = nil, trailingText: String? = nil, reserveTrailingLine: Bool = false,
    coverPile: Bool = false, progress: Float? = nil, rating: LibraryRatingBadgeState? = nil,
    selection: Bool? = nil, contextActions: [AppContextAction] = [], onClick: @escaping () -> Void
  ) {
    self.item = item
    self.title = title
    provider = coverImageUrlProvider
    variant = imageVariant
    downloaded = isDownloaded
    read = isRead
    self.fadeRead = fadeRead
    self.showReadBadge = showReadBadge
    self.showTitle = showTitle
    supporting = supportingText
    trailing = trailingText
    reserveTrailing = reserveTrailingLine
    pile = coverPile
    self.progress = progress
    self.rating = rating
    self.selection = selection
    action = onClick
    menu = contextActions
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: LibraryCardLayout.metadataGap) {
      AppCoverButton(title, action: action) {
        cover.aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
          .scaleEffect(selection == true ? 0.94 : 1)
          .animation(reduceMotion ? nil : AppMotion.spatial, value: selection)

      }
      if showTitle {
        AppCoverButton(title, action: action) {
          GeometryReader { geometry in
            let style = AppBookType.title(DesignTokens.Typography.labelMedium, comic: item.isComic)
            let width =
              appMeasuredTextLines(
                title, style: style, width: .greatestFiniteMagnitude, wrap: false
              ).first?.width ?? 0
            Group {
              if marquee.running {
                let offset = marquee.offset(
                  title: title, textWidth: width, availableWidth: geometry.size.width)
                HStack(spacing: geometry.size.width / 3) {
                  Text(title).fixedSize()
                  Text(title).fixedSize()
                }.font(style.font).offset(x: offset)
              } else {
                Text(title).font(style.font).lineLimit(1).frame(
                  maxWidth: .infinity, alignment: .leading)
              }
            }.foregroundStyle(theme.colors[.onSurface].color)
              .task(id: MarqueeKey(title: title, width: geometry.size.width)) {
                try? await marquee.run(
                  title: title, textWidth: width, availableWidth: geometry.size.width)
              }
          }.frame(height: DesignTokens.Typography.labelMedium.lineHeight).clipped()
        }
      }
      if let supporting {
        Text(supporting).appTextStyle(DesignTokens.Typography.bodySmall).foregroundStyle(
          theme.colors[.onSurfaceVariant].color
        ).lineLimit(1)
      }
      if let trailing {
        Text(trailing).appTextStyle(DesignTokens.Typography.labelSmall).foregroundStyle(
          theme.colors[.onSurfaceVariant].color
        ).lineLimit(1)
      } else if reserveTrailing {
        Text("\u{00a0}").appTextStyle(DesignTokens.Typography.labelSmall).accessibilityHidden(true)
      }
    }.appContextMenu(menu).accessibilityAddTraits(selection == true ? .isSelected : [])
  }
  @ViewBuilder private var cover: some View {
    let face = LibraryCover(
      item: item, coverURL: provider(item, variant), isDownloaded: downloaded, isRead: read,
      fadeRead: fadeRead,
      showReadBadge: showReadBadge, pile: pile, imageVariant: variant, progress: progress,
      rating: rating, selection: selection)
    if (item.issueCount ?? 0) > 1 && !item.isComic { face.librarySeriesStack() } else { face }
  }
  private struct MarqueeKey: Hashable {
    let title: String
    let width: CGFloat
  }
}
private enum LibraryCardLayout {
  static let metadataGap = AppLayout.countGap
  static let selectedRing: CGFloat = 3
}
