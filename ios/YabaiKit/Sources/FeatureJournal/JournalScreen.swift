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
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, onScrolledChanged: @escaping (Bool) -> Void = { _ in }, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil, onSaveJournalEntry: @escaping (JournalItemRef, Int?, String) -> Void = { _, _, _ in }, onDeleteItemJournal: @escaping (String) -> Void = { _ in }, onOpenInLibrary: ((ReadableItem) -> Void)? = nil, onOpenLibrary: (() -> Void)? = nil) {
    self.onOpenLibrary = onOpenLibrary
    self.finishedLists = finishedLists; self.listCover = listCover
    onSave = onSaveJournalEntry; onDelete = onDeleteItemJournal; self.onOpenInLibrary = onOpenInLibrary
    self.state = state; self.contentTopInset = contentTopInset; self.onScrolledChanged = onScrolledChanged
  }
  public var body: some View {
    ScrollView(.vertical, showsIndicators: true) {
      JournalStatsContent(state: state, contentTopInset: contentTopInset, finishedLists: finishedLists, listCover: listCover, onOpenLibrary: onOpenLibrary)
    }.onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 0 } action: { _, value in onScrolledChanged(value) }
      #if os(iOS)
      .scrollEdgeEffectStyle(.soft, for: .top)
      #endif
      .onAppear { onScrolledChanged(false) }
      .task { do { try await state.time.run() } catch { } }
      .onChange(of: state.time.now) { _, _ in state.clampSelection() }
      .appSheet(isPresented: Binding(get: { !state.pages.isEmpty }, set: { if !$0 { state.closeSheet() } }), title: nil, height: sheetHeight,
        scrollsContent: false, onBack: state.pages.count > 1 ? { state.back() } : nil,
        onDismiss: state.sheetDismissed) {
          JournalSheet(state: state, onSave: onSave, onOpenInLibrary: onOpenInLibrary)
      }
      .appDialog(isPresented: Binding(get: { state.deleteItemId != nil }, set: { if !$0 { state.deleteItemId = nil } })) {
        JournalHistoryConfirmation(cancel: { state.deleteItemId = nil }) {
          if let id = state.deleteItemId { onDelete(id) }
          state.deleteItemId = nil
          toasts?.show(AppToastMessage(text: "Removed from your journal", icon: .removed))
        }
      }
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
  @State private var showingBreakdown = false
  @State private var columnWidth: CGFloat = 0
  // Match the native Journal grid after gutters. Keep a single column for larger type.
  private var wide: Bool { columnWidth >= 880 && type < .xxxLarge }
  let state: JournalScreenState; let contentTopInset: CGFloat
  let finishedLists: [JournalFinishedList]; let listCover: JournalListCover?
  let onOpenLibrary: (() -> Void)?
  @Environment(\.loopColors) private var colors
  public init(state: JournalScreenState, contentTopInset: CGFloat = 0, finishedLists: [JournalFinishedList] = [], listCover: JournalListCover? = nil, onOpenLibrary: (() -> Void)? = nil) {
    self.onOpenLibrary = onOpenLibrary
    self.state = state; self.contentTopInset = contentTopInset; self.finishedLists = finishedLists; self.listCover = listCover
  }
  private var periodLists: [JournalFinishedList] {
    finishedLists.filter { $0.finishedAtEpochMillis >= state.overview.periodStartEpochMillis && $0.finishedAtEpochMillis < state.overview.periodEndEpochMillis }
  }
  public var body: some View {
    let groups = state.groups(hasLists: listCover != nil && !periodLists.isEmpty, wide: wide)
    let heading = wide ? AnyLayout(HStackLayout(spacing: AppLayout.gridGap)) : AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
    return VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      if state.overview.isEmpty && !state.snapshot.booksLoading && state.snapshot.firstJournalAtEpochMillis() == nil {
        firstVisit
      } else {
        heading {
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
          }.frame(width: wide ? 240 : nil)
        }
        if state.overview.isEmpty { emptyPeriod }
        else {
          ForEach(groups, id: \.label) { group in
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
              if group.label != "Time" { AppGroupLabel(group.label) }
              VStack(spacing: AppLayout.gridGap) {
                if wide {
                  ForEach(group.rows, id: \.self) { row in
                    HStack(alignment: .top, spacing: AppLayout.gridGap) {
                      ForEach(row, id: \.self) { cell in
                        VStack(spacing: AppLayout.gridGap) {
                          ForEach(cell.slots, id: \.self) { slot in panel(slot) }
                        }.frame(width: (columnWidth + AppLayout.gridGap) * CGFloat(cell.span) / 12 - AppLayout.gridGap)
                      }
                    }
                  }
                } else {
                  ForEach(group.rows.flatMap { $0.flatMap(\.slots) }, id: \.self) { slot in panel(slot) }
                }
              }
            }.padding(.top, group.label == "Time" ? .zero : AppLayout.sectionGap - AppLayout.gridGap)
          }
        }
      }
    // Measure the proposed viewport even if the previous landscape row is wider.
    // Otherwise fixed-width chart cells can keep the grid wide after rotation.
    }.frame(minWidth: 0, maxWidth: 1140)
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columnWidth = $0 }
      .padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop).padding(.bottom, AppLayout.contentBottom)
      .environment(\.loopAmbientActive, !showingBreakdown && state.pages.isEmpty && state.deleteItemId == nil)
      .onPreferenceChange(JournalBreakdownPresented.self) { showingBreakdown = $0 }
      .animation(reduceMotion ? nil : AppMotion.spatial, value: groups)
  }
  private var firstVisit: some View {
    VStack(spacing: AppLayout.gridGap) {
      Text("Journal").appTextStyle(AppTypography.periodTitle)
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
      Text("Your first page awaits").loopText(LoopType.compactTitle)
        .padding(.top, AppLayout.sectionGap)
      Text("Reading days, finished books and reviews will appear here.")
        .loopText(LoopType.action).foregroundStyle(colors.muted)
      if let onOpenLibrary {
        LoopPrimaryAction("Open library", icon: .MenuBook, action: onOpenLibrary)
      }
    }.multilineTextAlignment(.center)
  }
  private var emptyPeriod: some View {
    VStack(spacing: AppLayout.gridGap) {
      Text(state.snapshot.lastReadAtEpochMillis() == nil
        ? "Nothing in your journal yet" : "No reading in \(state.periodName)")
        .loopText(LoopType.compactTitle).accessibilityAddTraits(.isHeader)
      if let target = state.emptyTarget {
        Text("Your latest reading was in \(journalDateText(target, "MMMM yyyy", state.time.timeZone)).")
          .loopText(LoopType.body).foregroundStyle(colors.muted)
        LoopPrimaryAction(
          "Go to \(journalDateText(target, state.period == .MONTH ? "MMMM" : "yyyy", state.time.timeZone))",
          icon: .ArrowForward
        ) { state.select(target) }
      } else {
        Text("Books and comics you read show up here.").loopText(LoopType.body).foregroundStyle(colors.muted)
      }
    }.frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.top, AppLayout.sectionGap)
  }
  @ViewBuilder private func panel(_ slot: JournalSlot) -> some View {
    switch slot {
    case .Summary:
      JournalSummaryPanel(overview: state.overview, now: state.time.now, loading: state.snapshot.booksLoading, timeZone: state.time.timeZone)
      JournalExploreActions(state: state)
    case .ReadingDays: JournalReadingDaysPanel(state: state)
    case .WhenYouRead:
      let summary = state.overview.summary(state.time.now, loading: state.snapshot.booksLoading, timeZone: state.time.timeZone)
      JournalAurora(hours: state.hours, pace: summary.millisPerReadingDay.map {
        journalOverviewDuration($0) + " per reading day"
      })
    case .TimeByMonth:
      if let chart = JournalChartData.time(state.overview) {
        JournalChartPanel(chart: chart, rows: state.timeBreakdown)
      }
    case .Pages:
      if let chart = JournalChartData.pages(state.overview, timeZone: state.time.timeZone) {
        JournalChartPanel(chart: chart, rows: state.pagesBreakdown)
      }
    case .WhatYouRead: JournalWhatYouReadPanel(state: state, open: state.openItem)
    case .Finished: JournalCoverShelfPanel(title: "Finished", summary: "\(state.overview.finishedItems.count) in \(state.periodName), newest first", items: state.overview.finishedItems, onOpen: state.openItem, onSeeAll: { state.pages = [.finished(waitingOnly: false)] })
    case .NeedsRating:
      let waiting = finishedItemsNeedingRating(state.overview)
      JournalCoverShelfPanel(title: "Needs rating", summary: "\(waiting.count) to rate", items: waiting, onOpen: state.openItem, onSeeAll: { state.pages = [.finished(waitingOnly: true)] })
    case .Lists:
      if let listCover { JournalFinishedListsPanel(lists: periodLists, periodName: state.periodName, now: state.time.now, cover: listCover) }
    case .Ratings:
      if state.period == .YEAR {
        JournalRatingStacks(state: state)
      } else {
        JournalRatingsPanel(overview: state.overview) { state.pages = [.ratings] }
      }
    case .MostRead: JournalMostReadPanel(onOpen: { state.pages = [$0] }, overview: state.overview)
    }
  }
}
