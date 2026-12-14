import CoreModel
import SwiftUI
import YabaiUI

/// Mount once beside the library content. The owner's openingContext wires all details actions.
public struct LibraryBookPage: View {
  let state: LibraryBookPageState
  private var nestedSheet: AnyView?
  public init(state: LibraryBookPageState) { self.state = state }
  package init(state: LibraryBookPageState, nestedSheet: AnyView) {
    self.state = state
    self.nestedSheet = nestedSheet
  }
  public var body: some View {
    Rectangle().opacity(0).frame(width: .zero, height: .zero)
      .modifier(AppSideSheet(
        isPresented: Binding(get: { state.isPresented }, set: { if !$0 { state.close() } }),
        title: nil, height: .full, scrollsContent: false,
        headerContent: AnyView(LibraryBookPageHeader(state: state)),
        onDismiss: state.close) {
          LibraryBookPageContent(state: state)
            .background { nestedSheet }
            .appInternalBackAction(enabled: state.canGoBack, action: state.back)
        } primaryAction: {
          LibraryBookPagePrimaryAction(state: state)
        })
      .task { await state.observeOpenRequests() }
  }
}

public struct LibraryBookPagePrimaryAction: View {
  let state: LibraryBookPageState
  public init(state: LibraryBookPageState) { self.state = state }
  public var body: some View {
    if let label = state.primaryLabel {
      AppButton(action: state.openPrimary) {
        HStack(spacing: AppLayout.headingGap) { AppIcon(.MenuBook, size: AppLayout.smallIcon); Text(label) }
          .frame(maxWidth: .infinity)
      }.accessibilityIdentifier("book-page-primary")
    }
  }
}

public struct LibraryBookPageContent: View {
  @Environment(\.libraryBookDescriptionLoader) private var loader
  @Environment(\.libraryTagSorting) private var sorting
  let state: LibraryBookPageState
  public init(state: LibraryBookPageState) { self.state = state }
  public var body: some View {
    ScrollView(.vertical, showsIndicators: true) {
      if let item = state.item { bookBody(item) }
    }.id(state.item.map { textKey($0.id) })
      .task(id: state.revision) { try? await state.resolveRelated() }
      .task(id: state.item.map { textKey($0.id) }) {
        guard let item = state.item, let description = state.description else { return }
        do { try await description.load(item: item, loader: loader) }
        catch { /* The loader owns ordinary server fallback; cancellation cannot publish a stale result. */ }
      }
      .overlay {
        if let sheet = state.tagSheet {
          LibraryTagSortSheet(state: sheet, items: sorting.items, coverImageUrlProvider: state.coverURL)
            .onChange(of: sorting.sortingFor(source: sheet.target.source)) { _, value in sheet.updateSorting(value ?? .init()) }
        }
      }
      .appDialog(isPresented: Binding(get: { state.confirmRemove }, set: { state.confirmRemove = $0 })) {
        if let item = state.item {
          LibraryDeleteImportedItemDialog(item: item, onDismiss: { state.confirmRemove = false },
                                          coverImageUrlProvider: state.coverURL) { _ in state.removeImported() }
        }
      }
  }
  private var seeAll: (() -> Void)? { state.onSeeAllInSeries == nil ? nil : { state.seeAllInSeries() } }
  private func bookBody(_ item: ReadableItem) -> some View {
    VStack(alignment: .leading, spacing: .zero) {
      LibraryBookPageTop(state: state)
      // The agreed phone order: About before Reading and In your lists.
      LibraryBookPageAbout(state: state)
      LibraryBookPageReading(state: state)
      LibraryBookPageLists(memberships: state.actionContext.listsContaining(item), onOpenList: state.openList)
      if let series = state.related.seriesName, !state.related.moreInSeries.isEmpty {
        LibraryBookPageRow(title: "More in \(series)", books: state.related.moreInSeries, state: state,
                          onSeeAll: seeAll)
      }
      if let author = state.related.authorName {
        LibraryBookPageRow(title: "More by \(author)", books: state.related.moreByAuthor, state: state)
      }
      if !state.related.similar.isEmpty {
        LibraryBookPageRow(title: "Similar", books: state.related.similar, state: state)
      }
      if !state.removals.isEmpty {
        AppSheetDivider().padding(.top, AppLayout.controlInset)
        ForEach(state.removals, id: \.self) { action in
          LibraryBookPageRemoveRow(action: action) { state.remove(action) }
        }
      }
    }.padding(.bottom, AppLayout.contentBottom)
  }
}

enum LibraryBookPageMetrics {
  // LibraryBookPage.kt's book-title style; pending a dedicated design-system token.
  static let titleStyle = DesignTokens.Typography.displayTitle.adjusted(size: 30, lineHeight: 34, weight: 500)
}

public struct LibraryBookPageTop: View {
  @Environment(\.appTheme) private var theme
  @Environment(\.libraryCoverPalettes) private var palettes
  let state: LibraryBookPageState
  public init(state: LibraryBookPageState) { self.state = state }
  private var tint: AppCoverColors { bookPageTint(state: state, theme: theme) }
  public var body: some View {
    if let item = state.item, let text = try? state.pageText() {
      LibraryAnimatedCoverColors(target: tint) { tint in
        VStack(alignment: .leading, spacing: AppLayout.gridGap) {
          HStack(alignment: .bottom, spacing: AppLayout.gridGap) {
            LibraryCover(item: item, coverURL: state.coverURL(item, .GridLarge), imageVariant: .GridLarge)
              .frame(width: CGFloat(LibraryCoverSize.Small.cellSizeDp),
                     height: CGFloat(LibraryCoverSize.Small.cellSizeDp) / CGFloat(LibraryCoverAspectRatio))
            VStack(alignment: .leading, spacing: AppLayout.smallGap) {
              Text(text.title).appTextStyle(AppBookType.title(
                LibraryBookPageMetrics.titleStyle, comic: item.isComic))
                .lineLimit(4).accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).maxY <= 0 } action: { above in
                  guard state.item.map({ textKey($0.id) }) == textKey(item.id) else { return }
                  state.heroTitleAboveViewport = above
                }
              if let line = text.seriesLine { Text(line).appTextStyle(DesignTokens.Typography.bodyMedium).lineLimit(2) }
              if let creators = text.creators { Text(creators).appTextStyle(DesignTokens.Typography.bodyMedium).lineLimit(2) }
              if let line = text.progressLine {
                Text(line).appTextStyle(DesignTokens.Typography.labelMedium)
                if let pages = text.progressPages { Text(pages).appTextStyle(DesignTokens.Typography.labelMedium).monospacedDigit() }
                AppProgressBar(fraction: Double(state.progress?.fraction ?? 0))
                if state.showsMarkUnread { AppTextButton("Mark unread") { state.perform(.markUnread) } }
              }
            }.frame(maxWidth: .infinity, alignment: .leading)
          }
          if !state.actions.isEmpty {
            HStack(spacing: AppLayout.actionGap) {
              ForEach(state.actions, id: \.self) { action in
                LibraryBookPageTonalAction(action: action, tint: tint) { state.perform(action) }
              }
              ForEach(0..<max(0, 3 - state.actions.count), id: \.self) { _ in Spacer().frame(maxWidth: .infinity) }
            }
          }
        }.padding(AppLayout.inset).foregroundStyle(tint.content.color).libraryCoverTint(colors: tint)
      }.task(id: state.coverURL(item, .GridLarge)) {
        try? await state.coverColors.load(imageURL: state.coverURL(item, .GridLarge), palettes: palettes)
      }
    }
  }
}

private struct LibraryBookPageTonalAction: View {
  let action: LibraryBookPageAction
  let tint: AppCoverColors
  let onClick: () -> Void
  var body: some View {
    AppButton(enabled: action.enabled, kind: .tonal, height: AppLayout.rowHeight,
              horizontalPadding: AppLayout.headingGap, containerColor: tint.track.color,
              contentColor: tint.content.color, action: onClick) {
      VStack(spacing: AppLayout.smallGap) {
        AppIcon(action.icon, size: AppLayout.fieldIcon)
        Text(action.label).appTextStyle(DesignTokens.Typography.labelMedium).lineLimit(1)
      }.frame(maxWidth: .infinity)
    }
  }
}
private struct LibraryBookPageRemoveRow: View {
  let action: LibraryBookFileAction
  let onClick: () -> Void
  var body: some View {
    AppTextButton(destructive: action == .RemoveImported, action: onClick) {
      HStack(spacing: AppLayout.headingGap) {
        AppIcon(.Delete, size: AppLayout.fieldIcon)
        Text(action == .RemoveImported ? "Remove from library" : "Remove download")
        Spacer(minLength: .zero)
      }
    }.padding(.horizontal, AppLayout.headingGap).accessibilityIdentifier("book-page-remove")
  }
}
private struct LibraryBookPageRow: View {
  let title: String
  let books: [ReadableItem]
  let state: LibraryBookPageState
  var onSeeAll: (() -> Void)?
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      AppSheetDivider()
      HStack {
        AppSheetLabel(title)
        Spacer(minLength: .zero)
        if let onSeeAll { AppTextButton("See all", action: onSeeAll) }
      }
      ScrollView(.horizontal) {
        LazyHStack(spacing: AppLayout.gridGap) {
          ForEach(books, id: \.id) { book in
            AppCoverButton(book.libraryDisplayLabel(), action: { state.showRelated(book) }) {
              LibraryCover(item: book, coverURL: state.coverURL(book, .Grid), imageVariant: .Grid)
                .frame(width: CGFloat(LibraryCoverSize.Small.cellSizeDp),
                       height: CGFloat(LibraryCoverSize.Small.cellSizeDp) / CGFloat(LibraryCoverAspectRatio))
            }
          }
        }.padding(.horizontal, AppLayout.inset)
      }
      AppSheetSectionEnd()
    }
  }
}

struct LibraryBookPageHeader: View {
  @Environment(\.appTheme) private var theme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let state: LibraryBookPageState
  private var onBack: (() -> Void)? { state.canGoBack ? { state.back() } : nil }
  var body: some View {
    // iPhone decision: keep Close pinned and show the book title only after the hero title leaves.
    AppPanelHeader(state.headerTitle, onBack: onBack, onClose: { state.close() },
      backContentDescription: "Previous book", closeContentDescription: "Close book page",
      contentColor: bookPageTint(state: state, theme: theme).content.color)
      .animation(reduceMotion ? nil : AppMotion.effects, value: state.heroTitleAboveViewport)
      .libraryCoverTint(colors: bookPageTint(state: state, theme: theme))
  }
}

@MainActor private func bookPageTint(state: LibraryBookPageState, theme: AppTheme) -> AppCoverColors {
  state.coverColors.colors(dark: isAppThemeDark(theme), primary: theme.colors.primary, onPrimary: theme.colors.onPrimary)
    ?? .init(tintStart: theme.colors.surfaceContainerHigh, tintEnd: theme.colors.surfaceContainerHigh,
      content: theme.colors.onSurface,
      track: .init(red: theme.colors.onSurface.red, green: theme.colors.onSurface.green, blue: theme.colors.onSurface.blue, alpha: 0.12),
      accent: theme.colors.primary, onAccent: theme.colors.onPrimary,
      accentContainer: theme.colors.primaryContainer, onAccentContainer: theme.colors.onPrimaryContainer)
}
