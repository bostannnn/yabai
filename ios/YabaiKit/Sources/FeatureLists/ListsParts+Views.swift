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

/// Short lists overlap two or three jackets. Four books fill the standard mosaic.
struct ListJackets: View {
  @Environment(\.loopColors) private var colors
  let items: [ReadableItem]
  let cover: ListCover
  private let jacketFraction: CGFloat = 0.76

  var body: some View {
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
struct ListTile: View {
  @Environment(\.dynamicTypeSize) private var type
  static func nameLines(_ size: DynamicTypeSize) -> Int { size.isAccessibilitySize ? 2 : 1 }
  @State private var showsActions = false
  @Environment(\.loopColors) private var colors
  let presentation: ListPresentation
  let caption: String
  let selected: Bool?
  let cover: ListCover
  let onClick: () -> Void
  let menu: [AppContextAction]
  var body: some View {
    AppCoverButton(presentation.list.name, action: onClick) {
      VStack(alignment: .leading, spacing: ListTileGap) {
        ListJackets(items: presentation.coverItems, cover: cover)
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
        Text(presentation.list.name).loopText(AppListCoverDefaults.titleStyle).lineLimit(Self.nameLines(type))
          .foregroundStyle(selected == true ? colors.action : colors.onBackground)
        Text(caption).loopText(DesignTokens.Typography.bodySmall).foregroundStyle(
          colors.muted
        ).lineLimit(Self.nameLines(type))
        if let fraction = presentation.fraction { AppProgressBar(fraction: Double(fraction)) }
      }.background(
        selected == true
          ? colors.wash : .clear
      )
      .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
    }
    .accessibilityValue(presentation.list.isBuiltFromRules ? "Updates itself, " + caption : caption)
    .accessibilityAddTraits(selected == true ? .isSelected : [])
    .appContextMenu(selected == nil ? menu : [])
    .overlay(alignment: .topLeading) {
      if selected == nil && !menu.isEmpty {
        AppIconButton(.MoreHoriz, label: "List actions for \(presentation.list.name)", tonal: true,
                      size: ListBadgeSize) { showsActions = true }.padding(ListBadgeInset)
      }
    }
    .modifier(AppSideSheet(isPresented: $showsActions, title: "List actions", height: .content, loop: true) {
      ListActionChoices(presentation: presentation, cover: cover, menu: menu) { showsActions = false }
    })
  }
}

struct ListActionChoices: View {
  let presentation: ListPresentation
  let cover: ListCover
  let menu: [AppContextAction]
  let dismiss: () -> Void
  var body: some View {
    VStack(spacing: .zero) {
      HStack(spacing: AppLayout.headingGap) {
        ListJackets(items: presentation.coverItems, cover: cover).frame(width: UnderWayCoverWidth)
        VStack(alignment: .leading, spacing: UnderWayLineGap) {
          Text(presentation.list.name).loopText(DesignTokens.Typography.bodyLarge)
          Text(presentation.tileCaption).loopText(DesignTokens.Typography.bodySmall)
        }
        Spacer()
      }.padding(AppLayout.inset)
      ForEach(menu) { item in
        AppSettingsRow(item.title, supporting: item.supporting, icon: item.icon,
                       onClick: { dismiss(); item.action() }, enabled: item.enabled)
      }
    }.padding(.bottom, AppLayout.contentBottom)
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
          Text("Reading order · book \(underWay.position) of \(underWay.count)").loopText(
            DesignTokens.Typography.labelMedium)
          Text(underWay.list.name).loopText(AppListCoverDefaults.underWayTitleStyle).lineLimit(
            2)
          let nextTitle = underWay.next.item?.libraryBookTitle() ?? underWay.next.entry.title
          HStack(spacing: AppLayout.smallGap) {
            Text("Next:").loopText(DesignTokens.Typography.bodyMedium)
            Text(nextTitle).loopText(AppBookType.title(nextTitle, style: DesignTokens.Typography.bodyMedium))
          }.foregroundStyle(
              theme.colors.onSurfaceVariant.color
            ).lineLimit(1)
          AppProgressBar(fraction: Double(underWay.finishedCount) / Double(max(1, underWay.count)))
          AppButton("Continue", action: onContinue).padding(.top, AppLayout.headingGap)
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.padding(AppLayout.inset)
    }
  }
}
