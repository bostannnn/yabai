import CoreModel
import SwiftUI
import YabaiUI

public typealias JournalListCover = @MainActor (ReadableItem) -> AnyView
public let FinishedListCoverSlots = 14

public struct JournalFinishedListsPanel: View {
  let lists: [JournalFinishedList]; let periodName: String; let now: Int64; let cover: JournalListCover
  public init(lists: [JournalFinishedList], periodName: String, now: Int64, cover: @escaping JournalListCover) {
    self.lists = lists; self.periodName = periodName; self.now = now; self.cover = cover
  }
  public var body: some View {
    if !lists.isEmpty {
      JournalPanel("Lists finished", summary: "\(lists.count) in \(periodName)") {
        ForEach(lists.map { (key: textKey($0.id), value: $0) }, id: \.key) { _, list in
          HStack(spacing: AppLayout.gridGap) {
            mosaic(list).frame(width: JournalFinishedListDefaults.mosaicWidth)
            VStack(alignment: .leading, spacing: .zero) {
              Text(list.name).appTextStyle(AppJournalTypography.panelHeading).lineLimit(1)
              AppBookRowLine(list.figuresLine(), maxLines: 2)
              AppBookRowLine(list.datesLine(now), maxLines: 2)
            }.frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
    }
  }
  private func mosaic(_ list: JournalFinishedList) -> some View {
    AppListCover(count: min(4, list.books.count)) { index in if list.books.indices.contains(index) { cover(list.books[index]) } }
  }
}
public struct JournalListFinishedDialog: View {
  let list: JournalFinishedList; let cover: JournalListCover; let now: Int64; let onDeleteList: (() -> Void)?; let onDone: () -> Void
  public init(list: JournalFinishedList, cover: @escaping JournalListCover, now: Int64, onDeleteList: (() -> Void)? = nil, onDone: @escaping () -> Void) {
    self.list = list; self.cover = cover; self.now = now; self.onDeleteList = onDeleteList; self.onDone = onDone
  }
  public var body: some View {
    AppDialogCard(list.name, subtitle: "List finished · \(list.datesLine(now))", content: {
      VStack(spacing: AppLayout.gridGap) {
        HStack(spacing: AppLayout.headingGap) {
          ForEach(Array(list.figures().enumerated()), id: \.offset) { _, figure in
            AppPanel {
              VStack(alignment: .leading, spacing: .zero) {
                Text(figure.0).appTextStyle(AppJournalTypography.panelHeading).lineLimit(1)
                AppBookRowLine(figure.1)
              }.padding(AppLayout.headingGap).frame(maxWidth: .infinity, alignment: .leading)
            }.frame(maxWidth: .infinity)
          }
        }
        if !list.books.isEmpty {
          HStack(spacing: JournalFinishedListDefaults.coverGap) {
            ForEach(0..<FinishedListCoverSlots, id: \.self) { index in
              Group { if list.books.indices.contains(index) { cover(list.books[index]) } else { Rectangle().hidden() } }.frame(maxWidth: .infinity).aspectRatio(2 / 3, contentMode: .fit)
            }
          }
        }
        Text("It goes in your journal for \(journalDateText(list.finishedAtEpochMillis, "MMMM", .current)).")
      }
    }, leading: { AppListCover(count: min(4, list.books.count)) { index in if list.books.indices.contains(index) { cover(list.books[index]) } }.frame(width: AppLayout.dialogLeadingSize) }, actions: {
      if let onDeleteList { AppTextButton("Delete the list", destructive: true, action: onDeleteList) }
      AppDialogConfirmButton("Done", onClick: onDone)
    })
  }
}

private enum JournalFinishedListDefaults { static let mosaicWidth: CGFloat = 56; static let coverGap: CGFloat = 3 }
