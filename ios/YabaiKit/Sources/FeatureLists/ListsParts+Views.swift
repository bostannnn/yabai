import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The host can supply the library's resolved cover/cache; the default uses its environment loader.
public typealias ListCover = @MainActor (ReadableItem) -> AnyView
@MainActor public func libraryListCover(_ item: ReadableItem) -> AnyView {
  AnyView(LibraryCover(item: item))
}

/// Short lists overlap two or three jackets. Four books fill the standard mosaic.
package struct ListJackets: View {
  @Environment(\.loopColors) private var colors
  let items: [ReadableItem]
  let cover: ListCover
  private let jacketFraction: CGFloat = 0.76
  package init(items: [ReadableItem], cover: @escaping ListCover) {
    self.items = items
    self.cover = cover
  }

  package var body: some View {
    if items.isEmpty {
      GeometryReader { bounds in
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
        ForEach(0..<3, id: \.self) { index in
          shape.fill(colors.background)
            .overlay(shape.strokeBorder(colors.edge, lineWidth: AppListCoverDefaults.gap))
            .frame(width: bounds.size.width * jacketFraction, height: bounds.size.height * jacketFraction)
            .frame(width: bounds.size.width, height: bounds.size.height, alignment: anchor(index))
        }
      }.aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit).accessibilityHidden(true)
    } else if (2..<AppListCoverDefaults.mosaicCount).contains(items.count) {
      GeometryReader { bounds in
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
        ForEach(items.indices, id: \.self) { index in
          cover(items[index])
            .frame(width: bounds.size.width * jacketFraction, height: bounds.size.height * jacketFraction)
            .clipShape(shape)
            .overlay(shape.strokeBorder(colors.background, lineWidth: AppListCoverDefaults.gap))
            .frame(width: bounds.size.width, height: bounds.size.height, alignment: anchor(index))
        }
      }.aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
    } else {
      AppListCover(count: items.count) { index in
        if items.indices.contains(index) { cover(items[index]) }
      }
    }
  }

  private func anchor(_ index: Int) -> Alignment {
    if index == 0 { return .topLeading }
    return index == (items.isEmpty ? 3 : items.count) - 1 ? .bottomTrailing : .center
  }
}
struct ListRow: View {
  let presentation: ListPresentation
  let line: String
  let pinned: Bool
  let selected: Bool?
  let highlight: String?
  let cover: ListCover
  let onClick: () -> Void
  let menu: [AppContextAction]
  var body: some View {
    AppListRow(
      presentation.list.name, line: line, onClick: onClick,
      progress: presentation.fraction.map(Double.init), pinned: pinned,
      updatesItself: presentation.list.isBuiltFromRules,
      selected: selected, highlight: highlight,
      cover: { ListJackets(items: presentation.coverItems, cover: cover) }
    )
    .appContextMenu(selected == nil ? menu : [])
  }
}
struct ListsFolds: View {
  let finished: [UserList], hidden: [UserList]
  let openFold: ListsFold?
  let toggle: (ListsFold) -> Void
  var body: some View {
    AppPanel {
      if !finished.isEmpty {
        AppSettingsRow(
          "Read through", supporting: "Every book read: " + namesLine(finished), icon: .Check,
          value: String(finished.count), onClick: { toggle(.Finished) },
          selected: openFold == .Finished)
      }
      if !finished.isEmpty && !hidden.isEmpty { AppSettingsRowDivider() }
      if !hidden.isEmpty {
        AppSettingsRow(
          "Hidden", supporting: namesLine(hidden), icon: .VisibilityOff,
          value: String(hidden.count), onClick: { toggle(.Hidden) }, selected: openFold == .Hidden)
      }
    }
  }
}

struct ListUnderWayRow: View {
  @Environment(\.loopColors) private var colors
  let underWay: UserListUnderWay
  let cover: ListCover
  let onContinue: () -> Void

  var body: some View {
    let item = underWay.next.item ?? underWay.next.entry.asReadableItem()
    let width = LoopListPageStyle.coverWidth
    AppPanel(color: .surfaceRaised, onClick: onContinue) {
      HStack(spacing: AppLayout.gridGap) {
        cover(item).frame(width: width, height: width / CGFloat(LibraryCoverAspectRatio))
        VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
          Text("Continue · \(underWay.list.name)").loopText(LoopListPageStyle.resumeAction)
            .foregroundStyle(colors.muted).lineLimit(1)
          Text(item.libraryBookTitle()).loopText(LoopListPageStyle.resumeTitle).lineLimit(2)
          Text("Book \(underWay.position) of \(underWay.count)").loopText(LoopListPageStyle.fact)
            .foregroundStyle(colors.muted).lineLimit(1)
        }.frame(maxWidth: .infinity, alignment: .leading)
        AppIcon(.ArrowForward)
      }.foregroundStyle(colors.onBackground)
        .padding(.horizontal, AppLayout.gridGap).padding(.vertical, AppLayout.headingGap)
    }
  }
}
