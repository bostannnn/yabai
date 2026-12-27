import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

private typealias Style = LoopListPageStyle

struct UserListHeader: View {
  let state: UserListPageState
  let cover: ListCover
  let onNameHidden: (Bool) -> Void
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type

  private var ink: Color { state.books.isEmpty ? colors.onBackground : colors.coverInk }
  private var secondary: Color { state.books.isEmpty ? colors.muted : colors.coverSecondInk }

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      VStack(alignment: .leading, spacing: AppLayout.smallGap) {
        Text(state.list.name).loopText(Style.name)
          .lineLimit(type.isAccessibilitySize ? nil : 3)
          .accessibilityAddTraits(.isHeader)
          .modifier(FlightName())
          .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .scrollView(axis: .vertical)).maxY <= 0
          } action: { onNameHidden($0) }
        Text(state.caption).loopText(Style.caption).foregroundStyle(secondary).modifier(FlightPart(.words))
      }
      Group {
        ListDescription(state: state, secondary: secondary)
        if let add = state.firstBooksAction {
          if let message = state.headerSummary { Text(message).loopText(LoopType.body) }
          LoopPrimaryAction("Add books", icon: .Add, action: add)
            .frame(maxWidth: AppLayout.actionMaxWidth)
            .accessibilityIdentifier("empty-list-add-books").padding(.top, AppLayout.headingGap)
        } else {
          if !state.facts.count.isEmpty {
            AppFlowRow(horizontal: AppLayout.controlInset, vertical: AppLayout.smallGap) {
              Text(state.facts.count).loopText(Style.count)
              ForEach(Array(state.facts.details.enumerated()), id: \.offset) { _, fact in
                Text(fact).loopText(Style.fact).foregroundStyle(secondary)
              }
            }.accessibilityElement(children: .combine)
          }
          ListRulePills(state: state, ink: ink, secondary: secondary)
          if let next = state.next, let item = next.item, state.list.kind != .ServerCollection {
            resume(next, item).padding(.top, Style.resumeGap - AppLayout.headingGap)
          }
        }
      }.modifier(FlightPart(.words))
    }
    .foregroundStyle(ink)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, Style.nameInset)
    .padding(.bottom, AppLayout.sectionGap)
  }

  private func resume(_ book: UserListBook, _ item: ReadableItem) -> some View {
    let title = item.libraryBookTitle()
    let action = book.resumeLabel
    return AppCoverButton("\(action), \(title)", action: { state.onOpenBook(book) }) {
      HStack(spacing: AppLayout.controlInset) {
        cover(item)
          .frame(width: Style.coverWidth, height: Style.coverWidth / CGFloat(LibraryCoverAspectRatio))
          .clipShape(RoundedRectangle(cornerRadius: Style.coverRadius))
        VStack(alignment: .leading, spacing: .zero) {
          Text(action).loopText(Style.resumeAction).foregroundStyle(secondary)
          Text(title).loopText(Style.resumeTitle).lineLimit(type.isAccessibilitySize ? nil : 2)
        }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
        AppIcon(.ArrowForward, size: AppLayout.fieldIcon)
          .frame(width: Style.coverWidth, height: Style.coverWidth)
          .background(ink.opacity(0.14), in: Circle())
      }
      .foregroundStyle(ink)
      .padding(.leading, AppLayout.headingGap).padding(.trailing, AppLayout.gridGap)
      .padding(.vertical, AppLayout.headingGap)
      .background(ink.opacity(0.10), in: RoundedRectangle(cornerRadius: Style.resumeRadius))
      .overlay {
        RoundedRectangle(cornerRadius: Style.resumeRadius)
          .strokeBorder(ink.opacity(colors.highContrast ? 1 : 0.19), lineWidth: AppLayout.hairline)
      }.accessibilityHidden(true)
    }
  }
}

struct UserListBar: View {
  let name: String?
  let overArt: Bool
  let back: () -> Void
  let add: (() -> Void)?
  let actions: [AppContextAction]
  @Environment(\.loopColors) private var colors
  @Environment(\.accessibilityReduceTransparency) private var opaque
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    let ink = overArt ? colors.coverInk : colors.onBackground
    let glyph = overArt && (opaque || contrast == .increased) ? LoopLight.ink : ink
    HStack(spacing: .zero) {
      AppIconButton(.ArrowBack, label: "Back", contentColor: glyph, action: back).modifier(ReadingAction())
      if let name {
        Text(name).loopText(LoopType.action).lineLimit(1).foregroundStyle(ink)
          .padding(.horizontal, AppLayout.headingGap).accessibilityHidden(true)
      }
      Spacer(minLength: .zero)
      if let add {
        AppIconButton(.Add, label: "Add books", contentColor: glyph, action: add).modifier(ReadingAction())
      }
      if !actions.isEmpty {
        UserListPageToolbarItems(actions: actions).foregroundStyle(glyph).tint(glyph)
          .modifier(ReadingAction())
      }
    }
    .environment(\.loopOverReadingArt, overArt)
    .padding(.horizontal, AppLayout.controlInset)
    .frame(height: Style.barHeight)
  }
}

struct ListDescription: View {
  let state: UserListPageState
  let secondary: Color
  @State private var expanded = false

  @ViewBuilder var body: some View {
    if state.list.kind != .Stalled, let description = nonblank(state.list.description) {
      AppCoverButton(description, action: { expanded.toggle() }) {
        Text(description).loopText(LoopControlType.hint).foregroundStyle(secondary)
          .multilineTextAlignment(.leading).lineLimit(expanded ? nil : 3)
      }.accessibilityHint(expanded ? "Collapse description" : "Show full description")
    }
  }
}

struct ListRulePills: View {
  let state: UserListPageState
  let ink, secondary: Color

  @ViewBuilder var body: some View {
    if !state.pills.isEmpty {
      ScrollView(.horizontal) {
        HStack(spacing: AppLayout.headingGap) {
          ForEach(Array(state.pills.enumerated()), id: \.offset) { _, pill in
            AppCoverButton(pill, action: state.onEdit) {
              Text(pill).loopText(Style.fact).foregroundStyle(secondary)
                .padding(.horizontal, AppLayout.controlInset).padding(.vertical, AppLayout.headingGap)
                .background(ink.opacity(0.08), in: Capsule())
                .frame(minHeight: AppLayout.minimumTouch)
            }.disabled(!state.list.isEditable)
          }
        }
      }.scrollIndicators(.hidden)
    }
    if state.list.kind == .Stalled {
      Text("Started, then left for \(StalledAfterMillis / 86_400_000) days.")
        .loopText(Style.caption).foregroundStyle(secondary)
    } else if state.list.kind == .ServerMagicShelf && state.list.smart == nil,
              let source = state.list.server?.sourceType {
      Text("Change these rules in \(source.displayName())'s web app.")
        .loopText(Style.caption).foregroundStyle(secondary)
    }
  }
}
