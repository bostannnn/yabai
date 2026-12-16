import CoreModel
import SwiftUI
import YabaiUI

/// The home treatment reuses the reading card's order, pace and actions.
public struct LoopReadingCard: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.libraryCoverPalettes) private var palettes
  @Environment(\.libraryCoverGeneration) private var generation
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.loopReadingPane) private var pane
  @State private var palette = LibraryCoverColorsState()
  @State private var paneVisible = false
  @Environment(\.bookOrigin) private var origin
  @Namespace private var jacketID
  private var source: LoopSheetOrigin { .init(namespace: jacketID, key: textKey(card.item.id)) }
  let card: LibraryReadingCard
  public init(_ card: LibraryReadingCard) { self.card = card }
  private var cover: AppCoverSwatches? { colors.highContrast ? nil : palette.swatches }
  private var ink: Color { colors.highContrast ? colors.onBackground : LoopLight.ink }
  private var width: CGFloat { pane ? LoopReadingLayout.smallWidth : LoopReadingLayout.jacketWidth }
  private var jacket: some View {
    VisibleResolvedLibraryCover(item: card.item, coverImageUrlProvider: card.provider,
      onCoverVisible: card.visible, imageVariant: card.variant)
      .frame(width: width, height: width / CGFloat(LibraryCoverAspectRatio))
      .modifier(LoopReadingJacket())
      .modifier(LoopSheetSource(origin: source))
  }
  private var summary: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      if !pane {
        Text(card.headline).loopText(LoopType.caption)
          .frame(maxWidth: .infinity, minHeight: AppLayout.iconButtonSize, alignment: .leading)
          .padding(.trailing, AppLayout.iconTouchSize)
      }
      Group {
        if pane && type <= .large {
          let title = LoopReadingLayout.title
          AppAutoSizedText(card.item.libraryPrimaryText(),
            styles: [title, LoopType.scaled(title, by: 0.85), LoopType.scaled(title, by: 0.7)],
            maxLines: LoopReadingLayout.titleLines)
        } else {
          // A narrow pane needs a smaller base than the edge-to-edge header.
          // Keep Dynamic Type and let the scrolling pane show the whole title.
          let title = LoopReadingLayout.title
          Text(card.item.libraryPrimaryText())
            .loopText(pane ? LoopType.scaled(title, by: 0.8) : title, naturalHeight: true)
            .lineLimit(pane || type.isAccessibilitySize ? nil : LoopReadingLayout.titleLines)
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
        ForEach(Array(libraryReadingCardLines(author: card.item.librarySecondaryText(),
            progress: card.progress, footnote: card.footnote, tall: true).enumerated()), id: \.offset) { _, line in
          Text(line).loopText(LoopType.caption).lineLimit(type.isAccessibilitySize ? nil : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      LoopProgress(fraction: Double(card.progress?.fraction ?? 0), ink: ink)
        .padding(.top, AppLayout.headingGap)
      HStack {
        Text((try? libraryReadingCardBarLabel(progress: card.progress, timeLeftMillis: nil)) ?? "")
        Spacer()
        if let remaining = card.timeLeft, card.progress != nil { Text(libraryReadingTimeLeftLabel(remaining)) }
      }.loopText(LoopType.caption).monospacedDigit()
    }.foregroundStyle(ink).frame(maxWidth: .infinity, alignment: .leading)
  }
  private struct PaletteKey: Hashable {
    let url: String?
    let generation: Int64
  }
  private var details: some View {
    AppIconButton(.MoreHoriz, label: "Details", iconSize: AppLayout.fieldIcon,
                  contentColor: pane ? colors.muted : ink) {
      origin?.wrappedValue = source
      card.openDetails()
    }
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      if pane {
        HStack(spacing: AppLayout.headingGap) {
          AppSectionHeading(card.headline)
          Spacer(minLength: .zero)
          details
        }.padding(.vertical, AppLayout.gridGap)
      }
      readingAction
    }
  }

  private var readingAction: some View {
    let url = colors.highContrast ? nil : card.provider(card.item, card.variant) ?? card.provider(card.item, .Grid)
    let stack = type >= .xxxLarge
    return AppCoverButton(card.label + ", " + card.item.libraryPrimaryText() + ", " + card.barLabel, feedback: .reading, action: card.action) {
      Group {
        if stack {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) { jacket; summary }
        } else {
          HStack(alignment: .top, spacing: AppLayout.gridGap) {
            summary
            jacket.padding(.top, AppLayout.headingGap)
          }
        }
      }.padding(.horizontal, pane ? AppLayout.inset : .zero)
        .padding(.top, pane ? AppLayout.gridGap : .zero)
        .padding(.bottom, pane ? AppLayout.gridGap : AppLayout.sectionGap)
        .frame(maxWidth: .infinity, alignment: .leading)

    }
    // The pane already exposes its own heading. On phones the resume button
    // is the section heading and must be reachable separately from Details.
    .accessibilityAddTraits(pane ? [] : .isHeader)
    .overlay(alignment: .topTrailing) {
      if !pane {
        details.padding(.trailing, stack ? .zero : width + AppLayout.gridGap)
      }
    }
    .background {
      if pane {
        LoopAmbientField(cover: cover, visible: paneVisible)
          .clipShape(RoundedRectangle(cornerRadius: AppLayout.sectionGap))
          .onScrollVisibilityChange(threshold: 0.1) { paneVisible = $0 }
      }
    }
    .anchorPreference(key: ReadingHeaderKey.self, value: .bounds) {
      pane ? nil : ReadingHeader(bounds: $0, cover: cover)
    }
    .task(id: PaletteKey(url: url, generation: generation)) {
      try? await palette.load(imageURL: url, palettes: palettes)
    }
  }
}
