import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The next book follows the list's own order, independently of local grid filters.
struct UserListHeader: View {
  let state: UserListPageState
  let cover: ListCover
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      if type.isAccessibilitySize {
        mosaic
        title
      } else {
        HStack(spacing: AppLayout.gridGap) {
          mosaic
          title
        }
      }
      if let add = state.firstBooksAction {
        LoopPrimaryAction("Add books", icon: .Add, action: add)
          .accessibilityIdentifier("empty-list-add-books")
          .padding(.top, AppLayout.headingGap)
      } else {
        listActions
      }
    }
  }

  @ViewBuilder private var listActions: some View {
      if !state.pills.isEmpty {
        AppFlowRow {
          ForEach(Array(state.pills.enumerated()), id: \.offset) { _, pill in
            AppChip(pill, selected: false, enabled: state.list.isEditable, onClick: state.onEdit)
          }
        }
      }
      if let next = state.next, let item = next.item, state.list.kind != .ServerCollection {
        nextBook(next, item)
      }
      if state.list.kind == .Stalled {
        Text("Started, then left for \(StalledAfterMillis / 86_400_000) days.")
          .loopText(LoopType.body).foregroundStyle(colors.muted)
      } else if state.list.kind == .ServerMagicShelf && state.list.smart == nil,
        let source = state.list.server?.sourceType {
        Text("Change these rules in \(source.displayName())'s web app.")
          .loopText(LoopType.body).foregroundStyle(colors.muted)
      }
      if state.list.isEditable {
        if state.list.smart != nil {
          command("Change filters", .Tune, state.onEdit)
        } else if state.list.kind != .ServerMagicShelf {
          if let add = state.onAddBooks {
            ViewThatFits(in: .horizontal) {
              HStack {
                command("Add books", .Add, add).fixedSize()
                Spacer(minLength: AppLayout.headingGap)
                command("Edit", .Edit, state.onEdit).fixedSize()
              }
              VStack(alignment: .leading, spacing: .zero) {
                command("Add books", .Add, add)
                command("Edit", .Edit, state.onEdit)
              }
            }
          } else {
            command("Edit", .Edit, state.onEdit)
          }
        }
      }
  }

  private var mosaic: some View {
    ListJackets(items: state.coverItems, cover: cover)
      .frame(width: UserListPageDefaults.mosaicWidthCompact).accessibilityHidden(true)
  }

  private var title: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(state.caption).loopText(LoopType.caption).foregroundStyle(colors.action)
      Text(state.list.name).loopText(LoopType.section.adjusted(size: LoopType.compactTitle.size, lineHeight: LoopType.compactTitle.lineHeight), naturalHeight: true)
        .accessibilityAddTraits(.isHeader)
      if state.list.kind != .Stalled, let description = state.list.description {
        Text(description).loopText(LoopType.body).foregroundStyle(colors.muted)
      }
      if let summary = state.headerSummary { Text(summary).loopText(LoopType.caption) }
    }.foregroundStyle(colors.onBackground).frame(maxWidth: .infinity, alignment: .leading)
  }

  private func nextBook(_ book: UserListBook, _ item: ReadableItem) -> some View {
    let title = item.libraryBookTitle()
    let page = try? book.progress?.pageLine()
    let action = (book.progress?.fraction ?? 0) > 0
      ? ["Continue", page].compactMap { $0 }.joined(separator: " · ") : "Read next"
    return AppCoverButton("\(action), \(title)", action: { state.onOpenBook(book) }) {
      AppPanel {
        HStack(spacing: AppBookRowDefaults.coverGap) {
          cover(item)
            .frame(width: AppBookRowDefaults.coverWidth,
                   height: AppBookRowDefaults.coverWidth / CGFloat(LibraryCoverAspectRatio))
            .clipped()
          VStack(alignment: .leading, spacing: .zero) {
            Text(action).loopText(LoopType.caption).foregroundStyle(colors.action)
            Text(title).loopText(AppBookType.title(title, style: LoopType.synopsis), naturalHeight: true)
              .lineLimit(type.isAccessibilitySize ? nil : 3).foregroundStyle(colors.onBackground)
          }.frame(maxWidth: .infinity, alignment: .leading)
          AppIcon(.ArrowForward, size: AppLayout.fieldIcon).foregroundStyle(colors.onAction)
            .frame(width: AppLayout.buttonHeight, height: AppLayout.buttonHeight)
            .background(colors.action, in: Circle())
        }.padding(.horizontal, AppLayout.gridGap).padding(.vertical, AppLayout.headingGap)
      }.accessibilityHidden(true)
    }
  }

  private func command(_ label: String, _ icon: AppIcons, _ action: @escaping () -> Void) -> some View {
    AppTextButton(contentColor: colors.action, action: action) {
      HStack(spacing: AppLayout.headingGap) {
        AppIcon(icon, size: AppLayout.smallIcon)
        Text(label)
      }
    }
  }
}
