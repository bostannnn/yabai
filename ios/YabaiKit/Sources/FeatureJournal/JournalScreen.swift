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
  let onScrolledChanged: (Bool) -> Void
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, onScrolledChanged: @escaping (Bool) -> Void = { _ in }, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil, onSaveJournalEntry: @escaping (JournalItemRef, Int?, String) -> Void = { _, _, _ in }, onDeleteItemJournal: @escaping (String) -> Void = { _ in }, onOpenInLibrary: ((ReadableItem) -> Void)? = nil) {
    self.finishedLists = finishedLists; self.listCover = listCover
    onSave = onSaveJournalEntry; onDelete = onDeleteItemJournal; self.onOpenInLibrary = onOpenInLibrary
    self.state = state; self.contentTopInset = contentTopInset; self.onScrolledChanged = onScrolledChanged
  }
  public var body: some View {
    ScrollView(.vertical, showsIndicators: true) {
      JournalStatsContent(state: state, contentTopInset: contentTopInset, finishedLists: finishedLists, listCover: listCover)
    }.onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 0 } action: { _, value in onScrolledChanged(value) }
      #if os(iOS)
      .scrollEdgeEffectStyle(.soft, for: .top)
      #endif
      .onAppear { onScrolledChanged(false) }
      .task { do { try await state.time.run() } catch { } }
      .onChange(of: state.time.now) { _, _ in state.clampSelection() }
      .appSheet(isPresented: Binding(get: { !state.pages.isEmpty }, set: { if !$0 { state.closeSheet() } }), title: nil, height: .halfToFull,
        scrollsContent: false, onBack: state.pages.count > 1 ? { state.back() } : nil) {
          JournalSheet(state: state, onSave: onSave, onOpenInLibrary: onOpenInLibrary)
      }
      .appDialog(isPresented: Binding(get: { state.deleteItemId != nil }, set: { if !$0 { state.deleteItemId = nil } })) {
        AppDialogCard("Remove from journal?", content: {
          Text("This removes its rating, review and reading history from this device. Ratings and reviews on your server stay.")
        }, actions: {
          AppDialogDismissButton("Cancel") { state.deleteItemId = nil }
          AppDialogConfirmButton("Remove", destructive: true) {
            if let id = state.deleteItemId { onDelete(id) }
            state.deleteItemId = nil
            toasts?.show(AppToastMessage(text: "Removed from your journal", icon: .removed))
          }
        })
      }
  }
}

/// The production content of JournalScreen, also mountable independently for raster inspection.
public struct JournalStatsContent: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let state: JournalScreenState; let contentTopInset: CGFloat
  let finishedLists: [JournalFinishedList]; let listCover: JournalListCover?
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil) {
    self.state = state; self.contentTopInset = contentTopInset; self.finishedLists = finishedLists; self.listCover = listCover
  }
  private var periodLists: [JournalFinishedList] {
    finishedLists.filter { $0.finishedAtEpochMillis >= state.overview.periodStartEpochMillis && $0.finishedAtEpochMillis < state.overview.periodEndEpochMillis }
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      VStack(spacing: AppLayout.headingGap) {
        HStack {
          Text(state.title).appTextStyle(AppTypography.periodTitle).lineLimit(1).accessibilityAddTraits(.isHeader).frame(maxWidth: .infinity, alignment: .leading)
          HStack(spacing: .zero) {
            AppIconButton(.KeyboardArrowLeft, label: "Previous period", enabled: state.canPrevious) { state.shift(-1) }
            AppIconButton(.KeyboardArrowRight, label: "Next period", enabled: state.canNext) { state.shift(1) }
          }.offset(x: AppLayout.headingGap)
        }
        AppSegmentedRow {
          AppSegment("Month", selected: !state.saved.yearSelected, loop: true) { state.selectYear(false) }
          AppSegment("Year", selected: state.saved.yearSelected, loop: true) { state.selectYear(true) }
        }
      }
      if state.overview.isEmpty { emptyPeriod }
      else {
        ForEach(state.groups(hasLists: listCover != nil && !periodLists.isEmpty), id: \.label) { group in
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            if group.label != "Time" { AppGroupLabel(group.label) }
            VStack(spacing: AppLayout.gridGap) {
              ForEach(group.rows.flatMap { $0.flatMap(\.slots) }, id: \.self) { slot in panel(slot) }
            }
          }.padding(.top, group.label == "Time" ? .zero : AppLayout.sectionGap - AppLayout.gridGap)
        }
      }
    }.padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop).padding(.bottom, AppLayout.contentBottom)
      .animation(reduceMotion ? nil : AppMotion.spatial, value: state.groups(hasLists: listCover != nil && !periodLists.isEmpty))
  }
  private var emptyPeriod: some View {
    AppEmptyState(state.snapshot.lastReadAtEpochMillis() == nil ? "Nothing in your journal yet" : "No reading in \(state.periodName)",
      body: state.snapshot.lastReadAtEpochMillis() == nil ? "Books and comics you read show up here." : "What you read shows up here as you read it.", actions: {
        if let target = state.emptyTarget {
          AppButton("Go to \(journalDateText(target, state.period == .MONTH ? "MMMM" : "yyyy", state.time.timeZone))") { state.select(target) }
        }
      })
  }
  @ViewBuilder private func panel(_ slot: JournalSlot) -> some View {
    switch slot {
    case .Summary: JournalSummaryPanel(overview: state.overview, now: state.time.now, loading: state.snapshot.booksLoading, timeZone: state.time.timeZone)
    case .ReadingDays: JournalReadingDaysPanel(state: state)
    case .WhenYouRead:
      let summary = state.overview.summary(state.time.now, loading: state.snapshot.booksLoading, timeZone: state.time.timeZone)
      JournalAurora(hours: state.hours, pace: summary.paceLine())
    case .TimeByMonth:
      if let chart = JournalChartData.time(state.overview) {
        JournalChartPanel(chart: chart) {
          state.overview.averageReadingTimeBuckets.map { (longMonthName($0.key), exactJournalTime($0.totalMillis)) }
        }
      }
    case .Pages:
      if let chart = JournalChartData.pages(state.overview, timeZone: state.time.timeZone) {
        JournalChartPanel(chart: chart) {
          state.overview.pagesBars(timeZone: state.time.timeZone).map { ($0.name, formatJournalCount($0.pages)) }
        }
      }
    case .WhatYouRead: JournalWhatYouReadPanel(state: state, open: state.openItem)
    case .Finished: JournalCoverShelfPanel(title: "Finished", summary: "\(state.overview.finishedItems.count) in \(state.periodName), newest first", items: state.overview.finishedItems, onOpen: state.openItem, onSeeAll: { state.pages = [.finished(waitingOnly: false)] })
    case .NeedsRating:
      let waiting = finishedItemsNeedingRating(state.overview)
      JournalCoverShelfPanel(title: "Needs rating", summary: "\(waiting.count) to rate", items: waiting, onOpen: state.openItem, onSeeAll: { state.pages = [.finished(waitingOnly: true)] })
    case .Lists:
      if let listCover { JournalFinishedListsPanel(lists: periodLists, periodName: state.periodName, now: state.time.now, cover: listCover) }
    case .Ratings: JournalRatingsPanel(overview: state.overview)
    case .MostRead: JournalMostReadPanel(onOpen: { state.pages = [$0] }, overview: state.overview)
    }
  }
}
