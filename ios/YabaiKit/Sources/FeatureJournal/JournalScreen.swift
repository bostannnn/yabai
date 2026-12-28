import CoreModel
import SwiftUI
import YabaiUI

public struct JournalScreen: View {
  @Environment(\.appToastState) private var toasts
  public let state: JournalScreenState
  let finishedLists: [JournalFinishedList]
  let listCover: JournalListCover?
  let contentTopInset: CGFloat
  let onSave: (JournalItemRef, Int?, String) -> Void
  let onDelete: (String) -> Void
  let onOpenInLibrary: ((ReadableItem) -> Void)?
  let onOpenLibrary: (() -> Void)?
  let onScrolledChanged: (Bool) -> Void
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.loopColors) private var colors
  @State private var space = UUID()
  @State private var viewport: CGFloat = 0
  // At the accessibility sizes the row would take half the screen, and no cards pile up under it.
  private var periodStays: Bool { !type.isAccessibilitySize && !state.isFirstVisit }
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, onScrolledChanged: @escaping (Bool) -> Void = { _ in }, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil, onSaveJournalEntry: @escaping (JournalItemRef, Int?, String) -> Void = { _, _, _ in }, onDeleteItemJournal: @escaping (String) -> Void = { _ in }, onOpenInLibrary: ((ReadableItem) -> Void)? = nil, onOpenLibrary: (() -> Void)? = nil) {
    self.onOpenLibrary = onOpenLibrary
    self.finishedLists = finishedLists; self.listCover = listCover
    onSave = onSaveJournalEntry; onDelete = onDeleteItemJournal; self.onOpenInLibrary = onOpenInLibrary
    self.state = state; self.contentTopInset = contentTopInset; self.onScrolledChanged = onScrolledChanged
  }
  public var body: some View {
    VStack(spacing: .zero) {
      // The period and Month / Year stay; the panels pile up under them.
      if periodStays {
        JournalPeriodRow(state: state, contentTopInset: contentTopInset)
          // The gap under the row stays clear for the shadow of the panel at the top.
          .background { colors.background.padding(.bottom, AppLayout.gridGap).ignoresSafeArea(edges: [.top, .horizontal]) }
          .zIndex(1)
      }
      ScrollView(.vertical, showsIndicators: true) {
        JournalStatsContent(state: state, contentTopInset: contentTopInset, finishedLists: finishedLists, listCover: listCover, onOpenLibrary: onOpenLibrary, pileSpace: space, viewport: viewport, periodStays: periodStays)
      }.scrollClipDisabled(periodStays).coordinateSpace(name: space)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 0 } action: { _, value in onScrolledChanged(value) }
    }
      #if os(iOS)
      .appTopBar(surfaceVisible: true)
      #endif
      .onAppear { onScrolledChanged(false) }
      .task { do { try await state.time.run() } catch { } }
      .onLatest(of: state.time.now) { _, _ in state.clampSelection() }
      .appSheet(isPresented: Binding(get: { !state.pages.isEmpty }, set: { if !$0 { state.closeSheet() } }), title: nil, height: sheetHeight,
        scrollsContent: false, onBack: state.pages.count > 1 ? { state.back() } : nil,
        onDismiss: state.sheetDismissed) {
          JournalSheet(state: state, onSave: onSave, onOpenInLibrary: onOpenInLibrary)
      }
      .appDialog(isPresented: Binding(get: { state.deleteItemId != nil }, set: { if !$0 { state.deleteItemId = nil } })) {
        JournalHistoryConfirmation(cancel: { state.deleteItemId = nil }) {
          confirmDeletion(toasts: toasts)
        }
      }
  }
  func confirmDeletion(toasts: AppToastState?) {
    guard let id = state.deleteItemId else { return }
    JournalDeletion.$completion.withValue({ [weak toasts] itemId, removed in
      guard textEquals(itemId, id) else { return }
      toasts?.show(removed
        ? AppToastMessage(text: "Removed from your journal", icon: .removed)
        : AppToastMessage(text: "Couldn’t finish removing the book", icon: .error,
                          supportingText: "Check your library and try again."))
    }) { onDelete(id) }
    state.deleteItemId = nil
  }
  private var sheetHeight: AppSheetHeight {
    switch state.pages.last {
    case .item, .ratings, .stacks, .finished(waitingOnly: false): .full
    default: .halfToFull
    }
  }
}

/// The period, its arrows and Month / Year above the scrolling panels.
private struct JournalPeriodRow: View {
  // From here on the period and Month / Year fit on one line, which leaves more room for the panels.
  private static let oneLine: CGFloat = 600
  @State private var width: CGFloat = 0
  let state: JournalScreenState; let contentTopInset: CGFloat
  var body: some View {
    JournalHeader(state: state, wide: width >= Self.oneLine)
      .frame(minWidth: 0, maxWidth: JournalStatsContent.widest)
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
      .frame(maxWidth: .infinity)
      .padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop).padding(.bottom, AppLayout.gridGap)
  }
}

private extension JournalScreenState {
  var isFirstVisit: Bool { overview.isEmpty && !snapshot.booksLoading && snapshot.firstJournalAtEpochMillis() == nil }
}

/// The production content of JournalScreen, also mountable independently for raster inspection.
public struct JournalStatsContent: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.loopAmbientActive) private var ambientActive
  @State private var showingBreakdown = false
  @State private var columnWidth: CGFloat = 0
  // Match the native Journal grid after gutters. Keep a single column for larger type.
  private var wide: Bool { columnWidth >= 880 && type < .xxxLarge }
  let state: JournalScreenState; let contentTopInset: CGFloat
  let finishedLists: [JournalFinishedList]; let listCover: JournalListCover?
  let onOpenLibrary: (() -> Void)?
  private let pileSpace: UUID?; private let viewport: CGFloat; private let periodStays: Bool
  fileprivate static let widest: CGFloat = 1140
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil, onOpenLibrary: (() -> Void)? = nil, pileSpace: UUID? = nil, viewport: CGFloat = 0, periodStays: Bool = false) {
    self.pileSpace = pileSpace; self.viewport = viewport; self.periodStays = periodStays
    self.onOpenLibrary = onOpenLibrary
    self.state = state; self.contentTopInset = contentTopInset; self.finishedLists = finishedLists; self.listCover = listCover
  }
  private var periodLists: [JournalFinishedList] {
    finishedLists.filter { $0.finishedAtEpochMillis >= state.overview.periodStartEpochMillis && $0.finishedAtEpochMillis < state.overview.periodEndEpochMillis }
  }
  public var body: some View {
    let rows = state.rows(hasLists: listCover != nil && !periodLists.isEmpty, wide: wide)
    return VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      if state.isFirstVisit {
        firstVisit
      } else {
        if !periodStays { JournalHeader(state: state, wide: wide) }
        if state.overview.isEmpty {
          if state.snapshot.booksLoading { JournalWhatYouReadPanel(state: state) }
          else { emptyPeriod }
        }
        else if wide {
          ForEach(rows, id: \.self) { row in
            HStack(alignment: .top, spacing: AppLayout.gridGap) {
              ForEach(row, id: \.self) { cell in
                VStack(spacing: AppLayout.gridGap) {
                  ForEach(cell.slots, id: \.self) { slot in panel(slot) }
                }.frame(width: (columnWidth + AppLayout.gridGap) * CGFloat(cell.span) / 12 - AppLayout.gridGap)
              }
            }
          }
        } else {
          AppCardPile(rows.flatMap { $0.flatMap(\.slots) }, space: pileSpace, viewport: viewport,
                      below: AppLayout.contentBottom) { slot in panel(slot) }
        }
      }
    // Measure the proposed viewport even if the previous landscape row is wider.
    // Otherwise fixed-width chart cells can keep the grid wide after rotation.
    }.frame(minWidth: 0, maxWidth: Self.widest)
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columnWidth = $0 }
      .padding(.horizontal, appGutter()).padding(.top, periodStays ? .zero : contentTopInset + AppLayout.contentTop).padding(.bottom, AppLayout.contentBottom)
      .environment(\.loopAmbientActive, ambientActive && !showingBreakdown && state.pages.isEmpty && state.deleteItemId == nil)
      .onPreferenceChange(JournalBreakdownPresented.self) { showingBreakdown = $0 }
      .animation(reduceMotion ? nil : AppMotion.spatial, value: rows)
  }
  private var libraryAction: (String, () -> Void)? {
    onOpenLibrary.map { ("Open library", $0) }
  }
  private var firstVisit: some View {
    JournalWaitingPanel(title: "Your first page awaits",
      message: "Your reading days and finished books light up here.", action: libraryAction)
  }
  private var emptyPeriod: some View {
    let noReading = state.snapshot.lastReadAtEpochMillis() == nil
    let target = state.emptyTarget
    let action: (String, () -> Void)? = target.map { date in
      let name = journalDateText(date, state.period == .MONTH ? "MMMM" : "yyyy", state.time.timeZone)
      return ("Go to \(name)", { state.select(date) })
    } ?? (noReading ? libraryAction : nil)
    return JournalWaitingPanel(
      title: noReading ? "Nothing in your journal yet" : "No reading in \(state.periodName)",
      message: target.map { "Your latest reading was in \(journalDateText($0, "MMMM yyyy", state.time.timeZone))." }
        ?? "Books and comics you read show up here.", action: action)
  }
  @ViewBuilder private func panel(_ slot: JournalSlot) -> some View {
    switch slot {
    case .ReadingDays: JournalReadingDaysPanel(state: state)
    case .WhenYouRead: JournalAurora(hours: state.hours, pace: state.summary.paceLine())
    case .TimeByMonth: JournalCurvePanel(state: state, pages: false)
    case .Pages: JournalCurvePanel(state: state, pages: true)
    case .WhatYouRead: JournalWhatYouReadPanel(state: state)
    case .Finished: JournalFinishedPanel(state: state)
    case .Lists:
      if let listCover { JournalFinishedListsPanel(lists: periodLists, periodName: state.periodName, now: state.time.now, cover: listCover) }
    case .Ratings:
      if let model = state.ratings { JournalRatingsPanel(state: state, model: model) }
    case .MostRead: JournalMostReadPanel(state: state)
    }
  }
}
