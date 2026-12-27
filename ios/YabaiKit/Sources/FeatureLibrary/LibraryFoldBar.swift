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
    .padding(.leading, page.metrics.leadingRoom)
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

package struct LibraryPileCommand: View {
  @Environment(\.loopColors) private var colors
  let icon: AppIcons
  let label: String
  let count: Int?
  let description: String
  let selected: Bool?
  let press: (() -> Void)?

  package init(icon: AppIcons, label: String, count: Int? = nil, description: String? = nil,
               selected: Bool? = nil, press: (() -> Void)? = nil) {
    self.icon = icon
    self.label = label
    self.count = count
    self.description = description ?? label
    self.selected = selected
    self.press = press
  }

  private var value: String { count.map { libraryIntegerLabel($0, locale: .current) } ?? "" }
  private var face: some View {
    HStack(spacing: LoopPileType.gap) {
      AppIcon(icon, size: AppLayout.fieldIcon)
      if count != nil { Text(verbatim: value).loopText(LoopPileType.number).lineLimit(1) }
    }
    .foregroundStyle(selected == true ? colors.onCoverInk : colors.coverInk)
    .padding(.leading, LoopPileType.numberStart).padding(.trailing, AppLayout.sheetLabelTop)
    .frame(height: AppLayout.iconButtonSize)
    .background { LoopPileGlass(selected: selected == true) }
    .frame(height: AppLayout.iconTouchSize)
  }

  package var body: some View {
    Group {
      if let press {
        AppCoverButton(description, action: press) { face }
      } else {
        face.accessibilityElement(children: .ignore).accessibilityLabel(description)
      }
    }
    .accessibilityValue(Text(verbatim: selected == nil ? "" : value))
    .accessibilityAddTraits(selected == true ? .isSelected : [])
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
  }
}

/// Only the source can shrink. LibraryHeadingLayout collapses its status to a dot first.
package struct LibraryFoldTools<Source: View>: View {
  @Environment(\.loopColors) private var colors
  let state: LibraryScreenState
  let pane: Bool
  let downloads: AnyView
  let leading: AnyView?
  let command: AnyView?
  let firstOption: LibraryMenuAction?
  let source: Source

  package init(state: LibraryScreenState, pane: Bool, downloads: AnyView,
               leading: AnyView? = nil, command: AnyView? = nil, firstOption: LibraryMenuAction? = nil,
               @ViewBuilder source: () -> Source) {
    self.state = state
    self.pane = pane
    self.downloads = downloads
    self.leading = leading
    self.command = command
    self.firstOption = firstOption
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
    HStack(spacing: .zero) {
      leading?.modifier(ReadingAction())
      if state.holdsFold || page.books.isEmpty {
        source
      } else {
        source.libraryFoldName(page.fold)
      }
      Spacer(minLength: AppLayout.smallGap)
      if !state.holdsFold, let command {
        command.libraryFoldName(page.fold)
          .fixedSize().layoutPriority(1).padding(.trailing, AppLayout.smallGap)
      }
      if pane {
        AppIconButton(state.shelvesHidden ? .ShowShelves : .HideShelves,
          label: state.shelvesHidden ? "Show shelves" : "Hide shelves", action: { state.shelvesHidden.toggle() })
          .modifier(ReadingAction(shelf: true, active: state.shelvesHidden))
      }
      if state.input.seriesGrid == nil || pane || page.metrics.width >= wideWindow {
        downloads.modifier(ReadingAction())
      }
      LibraryTopBarMoreMenu(onImportFile: { state.callbacks.onImportFile?() },
        refresh: state.input.source == .LOCAL ? nil : state.refresh.action,
        browse: state.browseControls, firstOption: firstOption
      ) { state.startSelection() }.modifier(ReadingAction())
    }
    .padding(.leading, leading == nil ? AppLayout.gutter : AppLayout.inset)
    .padding(.trailing, AppLayout.inset)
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
