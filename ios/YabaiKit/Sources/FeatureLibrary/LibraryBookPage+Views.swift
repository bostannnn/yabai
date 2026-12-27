import CoreModel
import SwiftUI
import YabaiUI

/// Mount once beside the library content. The owner's openingContext wires all details actions.
public struct LibraryBookPage: View {
  @Environment(\.bookOrigin) private var origin
  @State private var dismissing = false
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
        // SwiftUI writes false before it snapshots the reverse transition.
        // Keep the displayed book until onDismiss so the sheet never collapses empty.
        isPresented: Binding(get: { state.isPresented && !state.openingDownloads && !dismissing }, set: { dismissing = !$0 }),
        title: nil, height: .full, scrollsContent: false,
        headerContent: AnyView(LibraryBookPageHeader(state: state)),
        onDismiss: {
          origin?.wrappedValue = nil
          state.finishDismissal()
          dismissing = false
        }, loop: true, trailingOnTablet: true) {
          LibraryBookPageContent(state: state)
            .background { nestedSheet }
            .appInternalBackAction(enabled: state.canGoBack, action: state.back)
        } primaryAction: {
          LibraryBookPagePrimaryAction(state: state)
        })
      .environment(\.appBookSheet, true)
      .environment(\.loopSheetOrigin, origin?.wrappedValue)
      .task { await state.observeOpenRequests() }
  }
}

public struct LibraryBookPagePrimaryAction: View {
  @Environment(\.appToastState) private var toasts
  let state: LibraryBookPageState
  public init(state: LibraryBookPageState) { self.state = state }
  public var body: some View {
    if let label = state.primaryDisplayLabel {
      LoopPrimaryAction(label, icon: state.item?.isSeriesContainer == true ? .GridView : .MenuBook,
                        bookAction: true, action: state.openPrimary)
        .accessibilityLabel(state.primaryLabel ?? label)
        .accessibilityIdentifier("book-page-primary")
        .padding(.bottom, toasts?.bottomObstruction ?? .zero)
    }
  }
}

private struct BookScrollRestoration: ViewModifier {
  private struct Viewport: Equatable {
    let maximum: CGFloat
    let offset: CGFloat
  }
  let state: LibraryBookPageState
  let id: [UInt16]?
  @State private var position = ScrollPosition(edge: .top)
  @State private var target: CGFloat?

  init(state: LibraryBookPageState) {
    self.state = state
    id = state.item.map { textKey($0.id) }
    _target = State(initialValue: state.scrollOffset > 0 ? state.scrollOffset : nil)
  }

  func body(content: Content) -> some View {
    content.scrollPosition($position)
      .onScrollPhaseChange { _, phase in
        if phase == .tracking || phase == .interacting { target = nil }
      }
      .onScrollGeometryChange(for: Viewport.self) { geometry in
        let insets = geometry.contentInsets
        return Viewport(maximum: geometry.contentSize.height - geometry.containerSize.height + insets.top + insets.bottom,
                        offset: geometry.contentOffset.y + insets.top)
      } action: { _, metrics in
        guard id == state.item.map({ textKey($0.id) }) else { return }
        // Related rows arrive asynchronously. Retry as the scrollable range grows.
        if let target {
          if metrics.maximum >= target { self.target = nil }
          position.scrollTo(y: min(target, max(0, metrics.maximum)))
        } else {
          state.scrollOffset = max(0, metrics.offset)
        }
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
    }.appSheetScrollContent()
      .modifier(BookScrollRestoration(state: state))
      .id(state.item.map { textKey($0.id) })
      .task(latest: state.revision) { try? await state.resolveRelated() }
      .task(latest: state.item.map { textKey($0.id) }) {
        guard let item = state.item, let description = state.description else { return }
        do { try await description.load(item: item, loader: loader) }
        catch { /* The loader owns ordinary server fallback; cancellation cannot publish a stale result. */ }
      }
      .overlay {
        if let sheet = state.tagSheet {
          LibraryTagSortSheet(state: sheet, items: sorting.items, coverImageUrlProvider: state.coverURL)
            .onLatest(of: sorting.sortingFor(source: sheet.target.source)) { _, value in sheet.updateSorting(value ?? .init()) }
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
      // Series controls apply to all issues and belong above the synopsis.
      if item.isSeriesContainer { LibraryBookPageReading(state: state) }
      LibraryBookPageAbout(state: state)
      if !item.isSeriesContainer { LibraryBookPageReading(state: state) }
      LibraryBookPageLists(memberships: state.actionContext.listsContaining(item), onOpenList: state.openList)
      if let series = state.related.seriesName, !state.related.moreInSeries.isEmpty {
        LibraryBookPageRow(title: "More in \(series)", books: state.related.moreInSeries, state: state,
                          onSeeAll: seeAll)
      }
      if let author = state.related.authorName {
        LibraryBookPageRow(title: "More by \(author)", books: state.related.moreByAuthor, state: state)
      }
      if !state.related.similar.isEmpty {
        LibraryBookPageRow(title: "Similar titles", books: state.related.similar, state: state)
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

private enum LibraryBookPageMetrics {
  static let titleStyle = LoopBookLayout.title
}

public struct LibraryBookPageTop: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type
  let state: LibraryBookPageState
  public init(state: LibraryBookPageState) { self.state = state }

  private func metadata(_ item: ReadableItem, partial: String?) -> String {
    var parts = [item.isSeriesContainer ? "Series" : item.format.rawValue]
    if !item.isSeriesContainer, let count = libraryItemPageCount(item: item, progress: state.progress) {
      parts.append(count == 1 ? "1 page" : "\(count) pages")
    }
    if partial == nil && !item.isLocalImport && state.onDownloads == nil && state.actionContext.isDownloaded(item: item) { parts.append("On device") }
    return parts.joined(separator: " · ")
  }

  private var onSeries: (() -> Void)? {
    guard state.onSeeAllInSeries != nil, state.item?.isSeriesContainer == false else { return nil }
    return { state.seeAllInSeries() }
  }

  public var body: some View {
    if let item = state.item, let text = try? state.pageText() {
      VStack(alignment: .leading, spacing: LoopBookLayout.sectionGap) {
        let partial = state.related.partialDownloadLabel(state.actionContext.locallyAvailableItemIds)
        LoopBookHeading(title: text.title, titleStyle: LibraryBookPageMetrics.titleStyle,
                        metadata: item.isSeriesContainer ? text.seriesLine ?? "Series" : metadata(item, partial: partial),
                        byline: text.creators ?? state.related.seriesByline, series: item.isSeriesContainer ? nil : text.seriesLine,
                        onSeries: onSeries,
                        onTitleVisibilityChange: { above in
                          guard state.item.map({ textKey($0.id) }) == textKey(item.id) else { return }
                          state.heroTitleAboveViewport = above
                        }) {
          LibraryCover(item: item, coverURL: state.coverURL(item, .GridLarge),
                       pile: item.isSeriesContainer, imageVariant: .GridLarge,
                       pileToStart: item.isComicSeries && state.actionContext.seriesReadingDirectionFor(item) == .rtl)
        }
        if let partial { Text(partial).loopText(LoopControlType.hint).foregroundStyle(colors.muted) }
        if !item.isSeriesContainer, let line = text.progressLine, let progress = state.progress,
           let percent = try? progress.percentLabel {
          let day = libraryLastReadLabel(lastReadAtEpochMillis: progress.lastReadAtEpochMillis,
                                         nowMillis: state.nowMillis(), zone: .current)
          let status = progress.isComplete ? "Finished" : day.map { $0.prefix(1).uppercased() + $0.dropFirst() }
          VStack(spacing: .zero) {
            let layout = type >= .xxxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
              : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
            layout {
              HStack(alignment: .firstTextBaseline, spacing: AppLayout.headingGap) {
                Text(percent).loopText(LoopBookLayout.percentage).monospacedDigit()
                if let status { Text(status).loopText(LoopBookLayout.label).foregroundStyle(colors.muted) }
              }.frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([line, text.progressPages].compactMap { $0 }.joined(separator: ", "))
              if state.showsMarkUnread {
                AppCoverButton("Mark unread", action: { state.perform(.markUnread) }) {
                  Text("Mark unread").loopText(LoopBookLayout.link).foregroundStyle(colors.muted)
                    .frame(minHeight: AppLayout.iconTouchSize)
                }
              }
            }
            LoopProgress(fraction: Double(progress.fraction))
          }
        }
        if !state.actions.isEmpty {
          let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: AppLayout.headingGap))
          layout {
            ForEach(state.actions, id: \.self) { action in
              LoopActionKey(action.label, icon: action.icon, enabled: action.enabled) { state.perform(action) }
            }
          }
        }
      }.padding(.horizontal, LoopBookLayout.inset)
        .padding(.top, item.isSeriesContainer ? AppLayout.gridGap : AppLayout.tinyGap)
        .padding(.bottom, AppLayout.inset).foregroundStyle(colors.onBackground)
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
        Text(title).loopText(LoopBookLayout.heading).accessibilityAddTraits(.isHeader)
        Spacer(minLength: .zero)
        if let onSeeAll { AppTextButton("See all", action: onSeeAll) }
      }.padding(.horizontal, LoopBookLayout.inset)
      ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: AppLayout.gridGap) {
          ForEach(books, id: \.id) { book in
            AppCoverButton(book.libraryDisplayLabel(), action: { state.showRelated(book) }) {
              VStack(alignment: .leading, spacing: AppLayout.smallGap) {
                LibraryCover(item: book, coverURL: state.coverURL(book, .Grid),
                             isDownloaded: state.actionContext.isDownloaded(item: book),
                             imageVariant: .Grid)
                  .aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
                Text(book.libraryPrimaryText()).loopText(AppBookType.title(book.libraryPrimaryText(), style: LoopBookLayout.fact)).lineLimit(2)
                if let supporting = book.librarySecondaryText() {
                  Text(supporting).loopText(LoopControlType.caption).lineLimit(2)
                }
              }.frame(width: CGFloat(LibraryCoverSize.Small.cellSizeDp), alignment: .leading)
                .multilineTextAlignment(.leading)
            }
          }
        }.padding(.horizontal, LoopBookLayout.inset)
      }
      AppSheetSectionEnd()
    }
  }
}

struct LibraryBookPageHeader: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.appSheetPresentation) private var presentation
  @Environment(\.loopColors) private var colors
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let state: LibraryBookPageState
  private var context: String? {
    guard let item = state.item else { return nil }
    if item.isSeriesContainer { return "Series" }
    return item.isLocalImport ? "Local file" : item.sourceType.displayName()
  }
  private var onBack: (() -> Void)? { state.canGoBack ? { state.back() } : nil }
  var body: some View {
    // Retain the source until the book title scrolls out of view, then pin the title.
    AppPanelHeader(state.headerTitle ?? context,
      onBack: onBack, onClose: { if let presentation { presentation.wrappedValue = false } else { dismiss() } },
      backContentDescription: "Previous book", closeContentDescription: "Close book page",
      contentColor: colors.onBackground, bookTitle: state.headerTitle != nil)
      .animation(reduceMotion ? nil : AppMotion.effects, value: state.heroTitleAboveViewport)
  }
}
