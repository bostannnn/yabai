import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The host can supply the library's resolved cover/cache; the default uses its environment loader.
public typealias ListCover = @MainActor (ReadableItem) -> AnyView
@MainActor public func libraryListCover(_ item: ReadableItem) -> AnyView {
  AnyView(LibraryCover(item: item))
}
private let ListTileGap: CGFloat = 6
private let ListBadgeInset: CGFloat = 8
private let ListBadgeSize: CGFloat = 32
private let UnderWayCoverWidth: CGFloat = 88
private let UnderWayLineGap: CGFloat = 4

struct ListCoverOf: View {
  let items: [ReadableItem]
  let cover: ListCover
  var body: some View {
    AppListCover(count: items.count) { index in
      if items.indices.contains(index) { cover(items[index]) }
    }
  }
}
struct ListTile: View {
  @Environment(\.appTheme) private var theme
  let presentation: ListPresentation
  let caption: String
  let selected: Bool?
  let cover: ListCover
  let onClick: () -> Void
  let menu: [AppContextAction]
  var body: some View {
    AppCoverButton(presentation.list.name, action: onClick) {
      VStack(alignment: .leading, spacing: ListTileGap) {
        ListCoverOf(items: presentation.coverItems, cover: cover)
          .overlay(alignment: .topTrailing) {
            if presentation.list.isBuiltFromRules {
              AppCoverBadge(color: .surfaceContainerHigh, round: true) {
                AppIcon(.Tune, size: AppListRowDefaults.markSize).frame(
                  width: ListBadgeSize, height: ListBadgeSize)
              }.padding(ListBadgeInset).accessibilityLabel("Updates itself")
            }
          }.overlay(alignment: .topLeading) {
            if let selected { AppRoundCheck(checked: selected).padding(ListBadgeInset) }
          }
        Text(presentation.list.name).appTextStyle(AppListCoverDefaults.titleStyle).lineLimit(1)
        Text(caption).appTextStyle(DesignTokens.Typography.bodySmall).foregroundStyle(
          theme.colors.onSurfaceVariant.color
        ).lineLimit(1)
        if let fraction = presentation.fraction { AppProgressBar(fraction: Double(fraction)) }
      }.background(
        selected == true
          ? theme.colors.primaryContainer.color : theme.colors.primaryContainer.color.opacity(.zero)
      )
      .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
    }
    .accessibilityValue(presentation.list.isBuiltFromRules ? "Updates itself, " + caption : caption)
    .accessibilityAddTraits(selected == true ? .isSelected : [])
    .appContextMenu(selected == nil ? menu : [])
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
      cover: { ListCoverOf(items: presentation.coverItems, cover: cover) }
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
          "Finished", supporting: "Every book read: " + namesLine(finished), icon: .Check,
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
public struct ListUnderWayCard: View {
  @Environment(\.appTheme) private var theme
  let underWay: UserListUnderWay
  let cover: ListCover
  let onContinue: () -> Void, onOpen: () -> Void
  public init(
    underWay: UserListUnderWay, cover: @escaping ListCover = libraryListCover,
    onContinue: @escaping () -> Void, onOpen: @escaping () -> Void
  ) {
    self.underWay = underWay
    self.cover = cover
    self.onContinue = onContinue
    self.onOpen = onOpen
  }
  public var body: some View {
    AppPanel(onClick: onOpen) {
      HStack(spacing: AppLayout.inset) {
        cover(underWay.next.item ?? underWay.next.entry.asReadableItem())
          .frame(width: UnderWayCoverWidth, height: UnderWayCoverWidth * 1.5)
        VStack(alignment: .leading, spacing: UnderWayLineGap) {
          Text("Reading order · book \(underWay.position) of \(underWay.count)").appTextStyle(
            DesignTokens.Typography.labelMedium)
          Text(underWay.list.name).appTextStyle(AppListCoverDefaults.underWayTitleStyle).lineLimit(
            2)
          Text("Next: \(underWay.next.item?.libraryBookTitle() ?? underWay.next.entry.title)")
            .appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(
              theme.colors.onSurfaceVariant.color
            ).lineLimit(1)
          AppProgressBar(fraction: Double(underWay.finishedCount) / Double(max(1, underWay.count)))
          AppButton("Continue", action: onContinue).padding(.top, AppLayout.headingGap)
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.padding(AppLayout.inset)
    }
  }
}
