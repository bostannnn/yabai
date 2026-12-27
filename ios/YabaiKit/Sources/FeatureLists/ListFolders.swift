import CoreModel
import FeatureLibrary
import YabaiUI

extension UserList {
  var countsTitles: Bool { entries.contains { $0.asReadableItem().isSeriesContainer() } }

  func folderMarks(pinned: Bool) -> [AppListFolderMark] {
    var marks: [AppListFolderMark] = []
    if pinned { marks.append(.pinned) }
    if isBuiltFromRules { marks.append(.updatesItself) }
    return marks
  }

  func countLabel(titles: Bool) -> String {
    let noun = titles ? "title" : "book"
    return "\(appCount(Int32(clamping: entries.count))) \(noun)" + (entries.count == 1 ? "" : "s")
  }

  func folderLine(_ progress: ModelStringMap<ItemProgressSummary>, withPlace: Bool) -> String {
    folderLine(read: finishedForTile(progress), titles: countsTitles, withPlace: withPlace)
  }

  func folderLine(read: Int, titles: Bool, withPlace: Bool) -> String {
    let count = appCount(Int32(clamping: entries.count))
    let holds: String
    if entries.isEmpty { holds = "Empty" }
    else if isReadingOrder && !kind.worksItselfOut && read > 0 {
      holds = "\(appCount(Int32(clamping: read))) of \(count) read"
    } else if kind == .ServerCollection { holds = "\(count) series" }
    else if kind == .ServerReadingList { holds = entries.count == 1 ? "1 issue" : "\(count) issues" }
    else { holds = countLabel(titles: titles) }

    let about: String?
    if kind.worksItselfOut { about = "Fills itself" }
    else if withPlace { about = server?.sourceType.displayName() ?? ListsFilter.Yours.label() }
    else {
      about = switch kind {
      case .Smart: "Smart list"
      case .ServerReadingList: "Reading list"
      case .ServerCollection: "Collection"
      case .ServerMagicShelf: "Magic shelf"
      case .ServerShelf: "Shelf"
      default: nil
      }
    }
    return [holds, about].compactMap { $0 }.joined(separator: " · ")
  }
}

public struct ListPresentation: Hashable, Sendable {
  public let list: UserList
  public let coverItems: [ReadableItem]
  public let fraction: Float?
  public let tileCaption: String
  public let folderBooks: [ReadableItem]
  public let marks: [AppListFolderMark]
  public let countsTitles: Bool
  public let folderLine, folderPlaceLine: String

  init(list: UserList, covers: [ReadableItem], read: Int, pinned: Bool, caption: String) {
    self.list = list
    coverItems = covers
    fraction = list.readFraction(read: read)
    tileCaption = caption
    folderBooks = Array(covers.prefix(AppListFolderDefaults.covers))
    marks = list.folderMarks(pinned: pinned)
    countsTitles = list.countsTitles
    folderLine = list.folderLine(read: read, titles: countsTitles, withPlace: false)
    folderPlaceLine = list.folderLine(read: read, titles: countsTitles, withPlace: true)
  }
}
