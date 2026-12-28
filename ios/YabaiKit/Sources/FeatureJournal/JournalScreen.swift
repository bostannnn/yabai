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
  @State private var space = UUID()
  @State private var viewport: CGFloat = 0
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, onScrolledChanged: @escaping (Bool) -> Void = { _ in }, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil, onSaveJournalEntry: @escaping (JournalItemRef, Int?, String) -> Void = { _, _, _ in }, onDeleteItemJournal: @escaping (String) -> Void = { _ in }, onOpenInLibrary: ((ReadableItem) -> Void)? = nil, onOpenLibrary: (() -> Void)? = nil) {
    self.onOpenLibrary = onOpenLibrary
    self.finishedLists = finishedLists; self.listCover = listCover
    onSave = onSaveJournalEntry; onDelete = onDeleteItemJournal; self.onOpenInLibrary = onOpenInLibrary
    self.state = state; self.contentTopInset = contentTopInset; self.onScrolledChanged = onScrolledChanged
  }
  public var body: some View {
    ScrollView(.vertical, showsIndicators: true) {
      JournalStatsContent(state: state, contentTopInset: contentTopInset, finishedLists: finishedLists, listCover: listCover, onOpenLibrary: onOpenLibrary, pileSpace: space, viewport: viewport)
    }.coordinateSpace(name: space)
      .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
      .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 0 } action: { _, value in onScrolledChanged(value) }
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
  private let pileSpace: UUID?; private let viewport: CGFloat
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil, onOpenLibrary: (() -> Void)? = nil, pileSpace: UUID? = nil, viewport: CGFloat = 0) {
    self.pileSpace = pileSpace; self.viewport = viewport
    self.onOpenLibrary = onOpenLibrary
    self.state = state; self.contentTopInset = contentTopInset; self.finishedLists = finishedLists; self.listCover = listCover
  }
  private var periodLists: [JournalFinishedList] {
    finishedLists.filter { $0.finishedAtEpochMillis >= state.overview.periodStartEpochMillis && $0.finishedAtEpochMillis < state.overview.periodEndEpochMillis }
  }
  public var body: some View {
    let rows = state.rows(hasLists: listCover != nil && !periodLists.isEmpty, wide: wide)
    return VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      if state.overview.isEmpty && !state.snapshot.booksLoading && state.snapshot.firstJournalAtEpochMillis() == nil {
        firstVisit
      } else {
        JournalHeader(state: state, wide: wide)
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
          AppCardPile(rows.flatMap { $0.flatMap(\.slots) }, space: pileSpace, viewport: viewport) { slot in panel(slot) }
        }
      }
    // Measure the proposed viewport even if the previous landscape row is wider.
    // Otherwise fixed-width chart cells can keep the grid wide after rotation.
    }.frame(minWidth: 0, maxWidth: 1140)
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columnWidth = $0 }
      .padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop).padding(.bottom, AppLayout.contentBottom)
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
