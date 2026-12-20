import CoreModel
import SwiftUI
import YabaiUI

/// Use the same ink as the generated jacket until an artwork palette is available.
func libraryReadingSwatches(_ item: ReadableItem, artwork: AppCoverSwatches?) -> AppCoverSwatches {
  if let artwork { return artwork }
  let color = libraryCoverPlaceholderSpec(item).palette.container.toArgb()
  return AppCoverSwatches(ambient: color, ambientSecond: color, accent: nil)
}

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
  private var cover: AppCoverSwatches? {
    colors.highContrast ? nil : libraryReadingSwatches(card.item, artwork: palette.swatches)
  }
  private var ink: Color { colors.highContrast ? colors.onBackground : LoopLight.ink }
  private var width: CGFloat { pane ? LoopReadingLayout.smallWidth : LoopReadingLayout.jacketWidth }
  private var jacket: some View {
    VisibleResolvedLibraryCover(item: card.item, coverImageUrlProvider: card.provider,
      onCoverVisible: card.visible, imageVariant: card.variant)
      .frame(width: width, height: width / CGFloat(LibraryCoverAspectRatio))
      .modifier(LoopReadingJacket())
      .modifier(LoopSheetSource(origin: source))
  }
  private var stack: Bool { type >= .xxxLarge }
  @ViewBuilder private var readingTitle: some View {
    if pane && type <= .large {
      let title = LoopReadingLayout.title
      AppAutoSizedText(card.item.libraryPrimaryText(),
        styles: [title, LoopType.scaled(title, by: 0.85), LoopType.scaled(title, by: 0.7)],
        maxLines: LoopReadingLayout.titleLines)
    } else if !pane && type <= .large {
      LoopPhoneReadingTitle(card.item.libraryPrimaryText())
    } else if pane {
      Text(card.item.libraryPrimaryText())
        .loopText(LoopType.scaled(LoopReadingLayout.title, by: 0.8), naturalHeight: true)
    } else {
      Text(card.item.libraryPrimaryText())
        .modifier(LoopReadingTitle())
        .lineLimit(type.isAccessibilitySize ? nil : LoopReadingLayout.titleLines)
    }
  }
  private var summary: some View {
    VStack(alignment: .leading, spacing: AppLayout.smallGap) {
      if !pane {
        Text(card.headline).loopText(LoopReadingLayout.resumeOverline)
          .padding(.trailing, stack ? .zero : AppLayout.statusHeight)
      }
      VStack(alignment: .leading, spacing: .zero) {
        let author = card.item.librarySecondaryText()
        readingTitle.frame(maxWidth: .infinity, alignment: .leading)
        if let author {
          Text(author).loopText(LoopReadingLayout.resumeAuthor).lineLimit(type.isAccessibilitySize ? nil : 3)
            .padding(.top, LoopReadingLayout.titleAuthorGap)
        }
        if !pane && !stack { Spacer(minLength: .zero) }
        if let place = libraryReadingCardLines(author: nil, progress: card.progress,
          footnote: card.footnote, tall: true).first {
          Text(place).loopText(LoopReadingLayout.resumePlace).lineLimit(type.isAccessibilitySize ? nil : 2)
            .padding(.top, author == nil ? AppLayout.smallGap : LoopReadingLayout.authorPlaceGap)
        }
      }
      LoopProgress(fraction: Double(card.progress?.fraction ?? 0), ink: ink)
        .padding(.top, AppLayout.smallGap)
      HStack(alignment: .firstTextBaseline, spacing: AppLayout.smallGap) {
        Text((try? libraryReadingCardBarLabel(progress: card.progress, timeLeftMillis: nil)) ?? "")
          .loopText(LoopReadingLayout.resumePercent).layoutPriority(1)
        if let remaining = card.timeLeft, card.progress != nil {
          Spacer(minLength: .zero)
          Text(libraryReadingTimeLeftLabel(remaining)).loopText(LoopReadingLayout.resumeTime)
            .multilineTextAlignment(.trailing)
        }
      }.monospacedDigit()
    }.foregroundStyle(ink)
      .frame(maxWidth: .infinity, minHeight: pane || stack ? nil : width / CGFloat(LibraryCoverAspectRatio),
             alignment: .topLeading)
  }
  private struct PaletteKey: Hashable {
    let url: String?
    let generation: Int64
  }
  private var details: some View {
    AppIconButton(.MoreHoriz, label: "Details", size: AppLayout.iconTouchSize, iconSize: AppLayout.fieldIcon,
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
    return AppCoverButton(card.label + ", " + card.item.libraryPrimaryText() + ", " + card.barLabel, feedback: .reading, action: card.action) {
      Group {
        if stack {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) { jacket; summary }
        } else {
          HStack(alignment: .top, spacing: pane ? AppLayout.gridGap : LoopReadingLayout.jacketGap) {
            summary
            jacket.padding(.top, pane ? AppLayout.headingGap : .zero)
          }
        }
      }.padding(.leading, pane ? AppLayout.inset : AppLayout.smallGap)
        .padding(.trailing, pane ? AppLayout.inset : AppLayout.gridGap)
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
          .offset(y: stack ? .zero : -AppLayout.contentTop)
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
