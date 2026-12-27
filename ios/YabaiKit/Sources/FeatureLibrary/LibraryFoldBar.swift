import CoreModel
import SwiftUI
import YabaiUI

package struct LibraryFoldBar: View {
  let page: LibraryFoldPage
  package init(page: LibraryFoldPage) { self.page = page }

  package var body: some View {
    let tools = AppLayout.iconTouchSize * 2 + AppLayout.inset
    let words = page.words
    let index = page.pile.settled
    ZStack(alignment: .leading) {
      ZStack(alignment: .leading) {
        ForEach(page.near(), id: \.self) { book in
          if words.indices.contains(book) {
            BarWords(words: words[book]).equatable()
              .modifier(SweptWith(pile: page.pile, index: book, travel: 40))
          }
        }
      }
      .frame(maxWidth: AppLayout.actionMaxWidth, alignment: .leading)
      .padding(.leading, LoopPileType.barStart)
      .modifier(BarArrival(fold: page.fold))
      .modifier(PilePresence(fold: page.fold))
      .allowsHitTesting(false).accessibilityHidden(true)

      if page.fold.isUp && !page.fold.held && words.indices.contains(index) {
        let front = words[index]
        AppCoverButton("\(front.action): \(front.spoken)", action: page.readFront) {
          Rectangle().opacity(0)
        }.accessibilityIdentifier("library-continue")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: libraryFoldBar)
    .padding(.trailing, tools)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
  }
}

private struct BarWords: View, Equatable {
  let words: LibraryPileWords

  var body: some View {
    VStack(alignment: .leading, spacing: LoopPileType.gap) {
      BarTitle(title: words.title)
      PileProgress(words: words)
        .frame(maxWidth: LoopPileType.barLine)
        .frame(height: LoopPileType.barHeight)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct BarTitle: View {
  @Environment(\.loopColors) private var colors
  #if DEBUG
  @Environment(\.pileBody) private var bodyRan
  #endif
  let title: String

  var body: some View {
    #if DEBUG
    let _ = bodyRan?.record("bar " + title)
    #endif
    Text(verbatim: title).loopText(LoopPileType.smallTitle)
      .lineLimit(1).foregroundStyle(colors.coverInk)
  }
}

private struct BarArrival: ViewModifier {
  let fold: LibraryFoldState
  func body(content: Content) -> some View {
    let pose = fold.pose
    content.opacity(Double(pileRamp(pose, 0.62, 0.96)))
      .animation(AppMotion.effects, value: fold.reduceMotion && fold.isUp)
      .offset(y: fold.reduceMotion ? 0 : AppLayout.gridGap * CGFloat(1 - pileRamp(pose, 0.55, 1)))
  }
}

package extension View {
  func libraryFoldName(_ fold: LibraryFoldState) -> some View {
    modifier(FoldName(fold: fold))
  }
}

private struct FoldName: ViewModifier {
  let fold: LibraryFoldState
  func body(content: Content) -> some View {
    content.opacity(Double(1 - pileRamp(fold.pose, 0.2, 0.5)))
      .animation(AppMotion.effects, value: fold.reduceMotion && fold.isUp)
      .allowsHitTesting(!fold.isUp).accessibilityHidden(fold.isUp)
  }
}

package struct LibraryInProgressButton: View {
  @Environment(\.loopColors) private var colors
  let fold: LibraryFoldState
  let count: Int
  let shown: Bool
  let toggle: () -> Void

  package init(fold: LibraryFoldState, count: Int, shown: Bool, toggle: @escaping () -> Void) {
    self.fold = fold
    self.count = count
    self.shown = shown
    self.toggle = toggle
  }

  package var body: some View {
    AppCoverButton("In progress", action: toggle) {
      HStack(spacing: LoopPileType.gap) {
        AppIcon(.PileN, size: AppLayout.fieldIcon)
        Text(verbatim: String(count)).loopText(LoopPileType.number).lineLimit(1)
      }
      .foregroundStyle(shown ? colors.onCoverInk : colors.coverInk)
      .padding(.leading, LoopPileType.numberStart).padding(.trailing, AppLayout.sheetLabelTop)
      .frame(height: AppLayout.iconButtonSize)
      .background { LoopPileGlass(selected: shown) }
      .frame(height: AppLayout.iconTouchSize)
    }
    .accessibilityIdentifier("library-in-progress")
    .accessibilityValue(Text(verbatim: String(count)))
    .accessibilityAddTraits(shown ? .isSelected : [])
    .libraryFoldName(fold)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
  }
}

/// Only the source can shrink. LibraryHeadingLayout collapses its status to a dot first.
package struct LibraryFoldTools<Source: View>: View {
  @Environment(\.loopColors) private var colors
  let state: LibraryScreenState
  let pane: Bool
  let downloads: AnyView
  let source: Source

  package init(state: LibraryScreenState, pane: Bool, downloads: AnyView, @ViewBuilder source: () -> Source) {
    self.state = state
    self.pane = pane
    self.downloads = downloads
    self.source = source()
  }

  package var body: some View {
    Group {
      if state.selectionMode || state.input.addingToList != nil {
        LibrarySelectionTopBar(state: state)
          .padding(.horizontal, LoopSelectionLayout.inset)
          .frame(maxWidth: .infinity, minHeight: libraryFoldBar, alignment: .leading)
      } else if let page = state.input.foldPage {
        tools(page)
      }
    }
    .environment(\.loopOverReadingArt, true)
    .appContentColor(colors.coverInk)
    .animation(AppMotion.effects, value: state.selectionMode)
  }

  private func tools(_ page: LibraryFoldPage) -> some View {
    let hidden = Binding(get: { state.shelvesHidden }, set: { state.shelvesHidden = $0 })
    return HStack(spacing: .zero) {
      if state.holdsFold || page.books.isEmpty {
        source
      } else {
        source.libraryFoldName(page.fold)
      }
      Spacer(minLength: AppLayout.smallGap)
      if !state.holdsFold, let reading = libraryInProgress(source: state.input.source,
        filters: state.input.filters, viewCounts: state.input.filterFacets.counts.views, onPile: page.books.count) {
        LibraryInProgressButton(fold: page.fold, count: reading.count, shown: reading.shown) {
          state.callbacks.onFilterStateChanged(reading.filters)
        }
        .fixedSize().layoutPriority(1).padding(.trailing, AppLayout.smallGap)
      }
      if pane {
        AppIconButton(state.shelvesHidden ? .ShowShelves : .HideShelves,
          label: state.shelvesHidden ? "Show shelves" : "Hide shelves", action: { state.shelvesHidden.toggle() })
          .modifier(ReadingAction(shelf: true, active: state.shelvesHidden))
      }
      downloads.modifier(ReadingAction())
      LibraryTopBarMoreMenu(onImportFile: { state.callbacks.onImportFile?() },
        refresh: state.input.source == .LOCAL ? nil : state.refresh.action,
        shelvesHidden: pane ? hidden : nil, browse: state.browseControls
      ) { state.startSelection() }.modifier(ReadingAction())
    }
    .padding(.horizontal, AppLayout.inset)
    .frame(height: libraryFoldBar)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
  }
}

extension LibrarySelectionTopBar {
  @ViewBuilder var cancel: some View {
    if state.input.foldPage != nil {
      AppIconButton(.ArrowBack, label: "Cancel selection", action: state.closeSelection).modifier(ReadingAction())
    } else {
      LoopRoundButton("left", label: "Cancel selection", action: state.closeSelection)
    }
  }
}
