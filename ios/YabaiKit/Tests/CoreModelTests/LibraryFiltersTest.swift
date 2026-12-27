import Foundation
import Testing

@testable import CoreModel

struct LibraryFiltersTest {

  private func item(_ id: String, _ title: String) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "local", isLocalImport: true, title: title,
      format: .EPUB)
  }

  @Test func aPickedGenreTakesTheBooksThatSpellItWithOtherCapitals() {
    let upper = item("upper", "Upper").copy { $0.bookMetadata = .init(genres: ["Фэнтези", "Fantasy"]) }
    let lower = item("lower", "Lower").copy { $0.bookMetadata = .init(genres: ["фэнтези", "fantasy"]) }
    let other = item("other", "Other").copy { $0.bookMetadata = .init(genres: ["Humour"]) }
    for genre in ["Fantasy", "фэнтези"] {
      #expect(applyLibraryFilters(items: [upper, lower, other], filters: .init(genres: [genre])) == [upper, lower])
    }
  }

  @Test(arguments: LibrarySortMode.allCases)
  func primaryDirection(_ mode: LibrarySortMode) {
    let a = item("a", "Alpha").copy {
      $0.addedAtEpochMillis = 1
      $0.issueCount = 1
      $0.pageCount = 1
      $0.bookMetadata = .init(authors: ["Zed"], seriesName: "Zed")
    }
    let b = item("b", "Beta").copy {
      $0.addedAtEpochMillis = 2
      $0.issueCount = 2
      $0.pageCount = 2
      $0.bookMetadata = .init(authors: ["Ada"], seriesName: "Ada")
    }
    let missing = item("missing", "")
    let twin = a.copy { $0.id = "twin" }
    func order(_ reversed: Bool) -> [String] {
      applyLibrarySort(items: [missing, a, b, twin], sortMode: mode, reversed: reversed,
        lastReadAtEpochMillisByItemId: ["a": 1, "twin": 1, "b": 2], pageCountOf: { $0.pageCount }).map(\.id)
    }
    let alphabetical = [LibrarySortMode.TITLE, .SERIES, .AUTHOR].contains(mode)
    let lowFirst = mode == .PAGES || mode == .TITLE
    let low = ["a", "twin", "b"]
    let high = ["b", "a", "twin"]
    #expect(order(false) == (alphabetical ? ["missing"] : []) + (lowFirst ? low : high) + (alphabetical ? [] : ["missing"]))
    #expect(order(true) == (lowFirst ? high : low) + ["missing"])
  }

  @Test func reversedTiesStayAlphabetical() {
    let z = item("z", "Zulu").copy { $0.issueCount = 2 }
    let a = item("a", "Alpha").copy { $0.issueCount = 2 }
    #expect(applyLibrarySort(items: [z, a], sortMode: .ISSUE_COUNT, reversed: true) == [a, z])
  }

  @Test("date added sort orders newest first and puts missing dates last")
  func case1() throws {
    let older = item("older", "Older").copy { $0.addedAtEpochMillis = 1000 }
    let missing = item("missing", "Missing")
    let newer = item("newer", "Newer").copy { $0.addedAtEpochMillis = 3000 }
    #expect(
      applyLibrarySort(items: [older, missing, newer], sortMode: .DATE_ADDED) == [
        newer, older, missing,
      ])
  }
  @Test("last read sort falls back to title for items without progress")
  func case2() throws {
    let recentlyRead = item("recently-read", "Zenith")
    let unreadBeta = item("unread-beta", "Beta")
    let unreadAlpha = item("unread-alpha", "alpha")
    let olderRead = item("older-read", "Atlas")
    #expect(
      applyLibrarySort(
        items: [unreadBeta, recentlyRead, unreadAlpha, olderRead], sortMode: .LAST_READ,
        lastReadAtEpochMillisByItemId: [recentlyRead.id: 2000, olderRead.id: 1000]) == [
          recentlyRead, olderRead, unreadAlpha, unreadBeta,
        ])
  }
  @Test("last read sort uses title as tie breaker for matching progress timestamps")
  func case3() throws {
    let beta = item("beta", "Beta")
    let alpha = item("alpha", "alpha")
    #expect(
      applyLibrarySort(
        items: [beta, alpha], sortMode: .LAST_READ,
        lastReadAtEpochMillisByItemId: [beta.id: 1000, alpha.id: 1000]) == [alpha, beta])
  }
  @Test("issue count sort orders largest series first and puts missing counts last")
  func case4() throws {
    let single = item("single", "Zulu Single").copy { $0.issueCount = 1 }
    let missing = item("missing", "Missing")
    let long = item("long", "Long Series").copy { $0.issueCount = 12 }
    let tie = item("tie", "Alpha Tie").copy { $0.issueCount = 1 }
    #expect(
      applyLibrarySort(items: [single, missing, long, tie], sortMode: .ISSUE_COUNT) == [
        long, tie, single, missing,
      ])
  }
  @Test("comic secondary text keeps issue title when raw title is the issue title")
  func case5() throws {
    let issue = item("issue", "Chapter 3").copy {
      $0.format = .CBZ
      $0.kind = .COMIC
      $0.comicMetadata = ComicMetadata(series: "GIGANT", issueTitle: "Chapter 3")
    }
    #expect(issue.libraryPrimaryText() == "GIGANT")
    #expect(issue.librarySecondaryText() == "Chapter 3")
  }
  @Test("comic secondary text names a Kavita volume rather than its Chapter v3")
  func case6() throws {
    let volume = item("volume", "Chapter v3").copy {
      $0.format = .CBZ
      $0.kind = .COMIC
      $0.comicMetadata = ComicMetadata(series: "GIGANT", issueTitle: "Chapter v3")
    }
    #expect(volume.librarySecondaryText() == "Volume 3")
  }
  @Test("comic secondary text hides issue title when it duplicates series title")
  func case7() throws {
    let issue = item("issue", "GIGANT").copy {
      $0.format = .CBZ
      $0.kind = .COMIC
      $0.comicMetadata = ComicMetadata(series: "GIGANT", issueTitle: "GIGANT")
    }
    #expect(issue.librarySecondaryText() == nil)
  }
}
