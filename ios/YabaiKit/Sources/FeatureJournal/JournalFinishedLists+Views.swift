import CoreModel
import SwiftUI
import YabaiUI

public typealias JournalListCover = @MainActor (ReadableItem) -> AnyView
public let FinishedListCoverSlots = 14

public struct JournalFinishedListsPanel: View {
  let lists: [JournalFinishedList]; let periodName: String; let now: Int64; let cover: JournalListCover
  @State private var selectedID: String?
  private var selected: JournalFinishedList? { lists.selectedList(selectedID) }
  public init(lists: [JournalFinishedList], periodName: String, now: Int64, cover: @escaping JournalListCover) {
    self.lists = lists; self.periodName = periodName; self.now = now; self.cover = cover
  }
  public var body: some View {
    if !lists.isEmpty {
      AppJournalPanel(.finished) { colors in
        JournalHeading(title: "Lists finished", line: "\(lists.count) in \(periodName)") { EmptyView() }
        ForEach(lists.map { (key: textKey($0.id), value: $0) }, id: \.key) { _, list in
          AppCoverButton("\(list.name), \(list.figuresLine()), \(list.datesLine(now))", action: { selectedID = list.id }) {
            HStack(spacing: AppLayout.gridGap) {
              mosaic(list).frame(width: JournalFinishedListDefaults.mosaicWidth)
              VStack(alignment: .leading, spacing: .zero) {
                Text(list.name).loopText(AppJournalTypography.label).lineLimit(1)
                Text(list.figuresLine()).loopText(AppMaterialTypography.bodyMedium).foregroundStyle(colors.muted)
                Text(list.datesLine(now)).loopText(AppMaterialTypography.bodySmall).foregroundStyle(colors.muted)
              }.frame(maxWidth: .infinity, alignment: .leading)
            }
          }.padding(.top, AppLayout.gridGap)
        }
      }
      .onChange(of: lists) { _, current in
        if current.selectedList(selectedID) == nil { selectedID = nil }
      }
      .preference(key: JournalBreakdownPresented.self, value: selected != nil)
      .modifier(AppSideSheet(
        isPresented: Binding(get: { selected != nil }, set: { if !$0 { selectedID = nil } }),
        title: "List finished", height: .content, loop: true
      ) {
        if let selected {
          JournalListFinishedDialog(list: selected, cover: cover, now: now) { self.selectedID = nil }
        }
      })
    }
  }
  private func mosaic(_ list: JournalFinishedList) -> some View {
    AppListCover(count: min(4, list.books.count)) { index in if list.books.indices.contains(index) { cover(list.books[index]) } }
  }
}
public struct JournalListFinishedDialog: View {
  @Environment(\.loopColors) private var colors
  let list: JournalFinishedList; let cover: JournalListCover; let now: Int64; let onDeleteList: (() -> Void)?; let onDone: () -> Void
  public init(list: JournalFinishedList, cover: @escaping JournalListCover, now: Int64, onDeleteList: (() -> Void)? = nil, onDone: @escaping () -> Void) {
    self.list = list; self.cover = cover; self.now = now; self.onDeleteList = onDeleteList; self.onDone = onDone
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      if !list.books.isEmpty {
        AppListCover(count: min(4, list.books.count)) { index in
          if list.books.indices.contains(index) { cover(list.books[index]) }
        }.frame(width: 116).frame(maxWidth: .infinity)
      }
      Text(list.name).loopText(LoopType.journalTitle).accessibilityAddTraits(.isHeader)
      Text(list.datesLine(now)).loopText(LoopType.caption).foregroundStyle(colors.muted)
      ForEach(Array(list.figures().enumerated()), id: \.offset) { _, figure in
        HStack {
          Text(figure.1 == "read" ? "Reading time" : figure.1.capitalized).loopText(LoopType.caption)
          Spacer()
          Text(figure.0).loopText(LoopType.action)
        }
        AppDivider()
      }
      Text("Saved in your journal for \(journalDateText(list.finishedAtEpochMillis, "MMMM", .current)).")
        .loopText(LoopType.caption).foregroundStyle(colors.muted)
      if let onDeleteList { AppTextButton("Delete the list", destructive: true, action: onDeleteList) }
      LoopPrimaryAction("Done", icon: .Check, action: onDone).padding(.top, AppLayout.inset)
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.inset)
      .appContentColor(colors.onBackground)
  }
}

private enum JournalFinishedListDefaults { static let mosaicWidth: CGFloat = 56 }
