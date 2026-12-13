import CoreModel
import Darwin
import Testing
import FeatureLibrary

// Keep the same workload in FeatureLibraryTests and AppCoreTests.
struct LaunchCatalog {
  var libraries: [Library] = []
  var items: [ReadableItem] = []
  var progress: ModelStringMap<ItemProgressSummary> = [:]

  init() throws {
    for number in 1...4 {
      let library = Library(
        id: SourceType.KAVITA.remoteLibraryId(String(number)), sourceType: .KAVITA,
        title: "Comics \(number)", remoteId: String(number), contentType: .COMICS)
      libraries.append(library)
      for series in (number - 1) * 250..<number * 250 {
        let title = "Chronicles of Meridian, volume \(series + 1)"
        let issues = (1...16).map { issue in
          let chapter = String(series * 16 + issue)
          return ReadableItem(
            id: "kavita:chapter:\(chapter)", sourceType: .KAVITA, libraryId: library.id,
            remoteId: chapter, remoteFileType: String(series + 1), title: "\(title) #\(issue)",
            format: .CBZ, pageCount: 32, addedAtEpochMillis: 1_750_000_000_000 + Int64(series),
            comicMetadata: .init(series: title, issueNumber: String(issue), genres: ["Adventure"]))
        }
        let container = try buildSeriesContainer(
          sourceType: .KAVITA, seriesKey: "\(library.id)::\(series + 1)", issues: issues)
        items.append(container)
        items.append(contentsOf: issues)
      }
    }
    let books = Library(
      id: SourceType.GRIMMORY.remoteLibraryId("1"), sourceType: .GRIMMORY, title: "Novels",
      remoteId: "1", contentType: .BOOKS)
    libraries.append(books)
    for book in 1...3_000 {
      items.append(ReadableItem(
        id: "grimmory:book:\(book)", sourceType: .GRIMMORY, libraryId: books.id,
        remoteId: String(book), title: "The Winter Archive \(book)", format: .EPUB,
        pageCount: 200 + book % 300, addedAtEpochMillis: 1_760_000_000_000 + Int64(book),
        bookMetadata: .init(author: "A. Harper \(book % 100)", genres: ["Fiction"])))
    }
    for (offset, item) in items.enumerated() where offset % 43 == 0 && !item.isSeriesContainer() {
      progress[item.id] = ItemProgressSummary(
        label: "25%", fraction: 0.25, lastReadAtEpochMillis: 1_780_000_000_000 + Int64(offset))
    }
  }
}

// Only for synchronous sections. A busy test host can deschedule the thread for much
// of the wall interval. Bound both elapsed time and work on the measured thread.
struct LaunchTimer {
  private let cpu = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
  private let start = ContinuousClock.now

  func stop() -> LaunchSample {
    let elapsed = start.duration(to: .now)
    let end = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
    return LaunchSample(elapsed: elapsed, cpu: .nanoseconds(end - cpu))
  }
}

struct LaunchSample {
  let elapsed: Duration
  let cpu: Duration

  static func check(_ name: String, _ samples: [Self], cpuLimit: Duration) {
    let elapsed = samples.map(\.elapsed).sorted()[1]
    let cpu = samples.map(\.cpu).sorted()[1]
    print("\(name) benchmark median (3 runs): \(elapsed), thread CPU \(cpu)")
    #expect(elapsed < .seconds(90))
    #expect(cpu > .zero && cpu < cpuLimit)
  }
}
