import CoreModel
import YabaiUI

/// The sheet counts shown rows. The header always describes the full list.
struct UserListFacts: Equatable {
  var heading = "Books"
  var count = ""
  var details: [String] = []

  init() {}

  init(list: UserList, books: [UserListBook], summary: String) {
    guard !books.isEmpty else { return }
    let titles = list.countsTitles
    let size = appCount(Int32(clamping: books.count))
    heading = list.kind == .ServerCollection ? "Series" : titles ? "Titles" : "Books"
    switch list.kind {
    case .ServerReadingList: count = books.count == 1 ? "1 issue" : "\(size) issues"
    case .ServerCollection: count = "\(size) series"
    default: count = list.countLabel(titles: titles)
    }

    // In Finished a mixed summary breaks the total into books and complete series.
    let parts = summary.components(separatedBy: " · ")
    details = list.kind == .Finished && parts.count > 1 ? parts : Array(parts.dropFirst())
    if let pages = Self.totalPages(books) {
      details.append(pages == 1 ? "1 page" : "\(appCount(pages)) pages")
    }
  }

  private static func totalPages(_ books: [UserListBook]) -> Int32? {
    var total: Int32 = 0
    for book in books {
      guard let pages = book.item?.libraryPageCount(), let amount = Int32(exactly: pages),
            amount <= Int32.max - total else { return nil }
      total += amount
    }
    return total
  }
}
