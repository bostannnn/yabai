import CoreModel
import SwiftUI
import YabaiUI

/// The home treatment reuses the reading card's order, pace and actions.
public struct LoopReadingCard: View {
  @Environment(\.appTheme) private var theme
  @Environment(\.loopColors) private var colors
  @Environment(\.libraryCoverPalettes) private var palettes
  @Environment(\.libraryCoverGeneration) private var generation
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.loopReadingPane) private var pane
  @State private var palette = LibraryCoverColorsState()
  let card: LibraryReadingCard
  public init(_ card: LibraryReadingCard) { self.card = card }
  private var cover: AppCoverColors? {
    colors.highContrast ? nil : palette.colors(dark: theme.isDark, primary: theme.colors.primary,
                                               onPrimary: theme.colors.onPrimary)
  }
  private var ink: Color { cover?.content.color ?? colors.onBackground }
  private var width: CGFloat { pane ? LoopReadingLayout.smallWidth : LoopReadingLayout.jacketWidth }
  private var jacket: some View {
    VisibleResolvedLibraryCover(item: card.item, coverImageUrlProvider: card.provider,
      onCoverVisible: card.visible, imageVariant: card.variant)
      .frame(width: width, height: width / CGFloat(LibraryCoverAspectRatio))
  }
  private var summary: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(card.headline).loopText(LoopType.caption)
        .frame(maxWidth: .infinity, minHeight: AppLayout.iconButtonSize, alignment: .leading)
        .padding(.trailing, AppLayout.iconTouchSize)
      Text(card.item.libraryPrimaryText()).loopText(LoopReadingLayout.title, naturalHeight: true)
        .lineLimit(type.isAccessibilitySize ? nil : LoopReadingLayout.titleLines)
        .frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
        ForEach(Array(libraryReadingCardLines(author: card.item.librarySecondaryText(),
            progress: card.progress, footnote: card.footnote, tall: true).enumerated()), id: \.offset) { _, line in
          Text(line).loopText(LoopType.caption).lineLimit(type.isAccessibilitySize ? nil : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      AppSegmentedProgress(fraction: card.progress?.fraction ?? 0,
        segments: libraryReadingCardSegments(card.progress), accent: ink, track: ink.opacity(AppLayout.disabledAlpha))
        .padding(.top, AppLayout.headingGap)
      Text(card.barLabel).loopText(LoopType.caption).monospacedDigit()
    }.foregroundStyle(ink).frame(maxWidth: .infinity, alignment: .leading)
  }
  private struct PaletteKey: Hashable {
    let url: String?
    let generation: Int64
  }
  public var body: some View {
    let url = colors.highContrast ? nil : card.provider(card.item, .Grid)
    let stack = type >= .xxxLarge
    AppCoverButton(card.label + ", " + card.item.libraryPrimaryText() + ", " + card.barLabel, action: card.action) {
      Group {
        if stack {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) { jacket; summary }
        } else {
          HStack(alignment: .top, spacing: AppLayout.gridGap) {
            summary
            jacket.padding(.top, AppLayout.headingGap)
          }
        }
      }.padding(AppLayout.inset).frame(maxWidth: .infinity, alignment: .leading)
        .background { LoopAmbientField(cover: cover) }
        .clipShape(RoundedRectangle(cornerRadius: AppLayout.sectionGap))
    }
    .overlay(alignment: .topTrailing) {
      AppIconButton(.MoreHoriz, label: "Details", iconSize: AppLayout.fieldIcon, contentColor: ink,
                    action: card.openDetails)
        .padding(.top, AppLayout.inset)
        .padding(.trailing, AppLayout.inset + (stack ? .zero : width + AppLayout.gridGap))
    }
    .task(id: PaletteKey(url: url, generation: generation)) {
      try? await palette.load(imageURL: url, palettes: palettes)
    }
  }
}
