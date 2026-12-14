import AppCore
import CoreDatabase
import CoreModel
import FeatureReaderCore
import Foundation
import OSLog

struct SyntheticLibrarySeeder: Sendable {
  let count: Int
  let firstLaunchSuite: String
  var startOnKavita = false

  static func count(in arguments: [String]) -> Int? {
    guard let index = arguments.firstIndex(of: "-YabaiSeedSyntheticLibrary"),
      let value = arguments.dropFirst(index + 1).first,
      let count = Int(value), (1...100_000).contains(count)
    else { return nil }
    return count
  }

  @MainActor func run(stores: AppStores, owner: AppViewModel) async throws {
    try await seedIfEmpty(stores: stores, owner: owner)
    #if targetEnvironment(simulator)
    // The test runner lives in a separate process. Signal both a completed
    // import and a relaunch that passed the nonempty-library guard.
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
      CFNotificationName("com.example.unifiedreader.syntheticLibraryReady" as CFString), nil, nil, true)
    #endif
  }

  @MainActor private func seedIfEmpty(stores: AppStores, owner: AppViewModel) async throws {
    let dao = stores.remoteDao
    // An empty source list runs only the guard. Skip EPUB, CBZ and PDF generation on relaunch,
    // then check both tables again in the actual catalog transaction.
    guard try await dao.insertCatalogIfEmpty(sources: [], updatedAt: Self.epoch, makeCatalog: catalog),
      try await SyntheticReaderBooks().seed(into: stores.documents,
        progress: ReadingProgressDao(database: dao.database), epoch: Self.epoch, insertCatalogIfEmpty: {
          try await dao.insertCatalogIfEmpty(sources: [.KAVITA, .GRIMMORY], updatedAt: Self.epoch, makeCatalog: catalog)
        })
    else {
      Logger(subsystem: "yabai", category: "Seed").notice("Skipping synthetic library: library is not empty.")
      return
    }
    SourceStartRoute(preferences: UserDefaults(suiteName: firstLaunchSuite)).markDone()
    owner.openLibrarySource(startOnKavita ? .KAVITA : .LOCAL)
  }

  private static let epoch: Int64 = 1_790_000_000_000

  private func catalog(_ source: SourceType) throws -> (
    library: Library, items: [ReadableItem], progress: [ReadingProgressEntity]
  ) {
    let kavita = source == .KAVITA
    let size = kavita ? count - count / 2 : count / 2
    let library = Library(
      id: source.remoteLibraryId("synthetic"), sourceType: source,
      title: kavita ? "Harbour Press" : "Night Train Books", remoteId: "synthetic", contentType: .BOOKS)
    var items: [ReadableItem] = []
    var progress: [ReadingProgressEntity] = []
    for index in 0..<size {
      if index.isMultiple(of: 256) { try Task.checkCancellation() }
      let number = String(index + 1)
      let series = index / 4
      let volume = index % 4 + 1
      let name = Self.seriesName(series, kavita: kavita)
      let profile = Self.profile(series)
      let stamp = Self.epoch - Int64(index) * 60_000
      let item = ReadableItem(
        id: source.remoteItemId("synthetic-" + number), sourceType: source, libraryId: library.id,
        remoteId: number, remoteFileId: number, remoteFileType: kavita ? String(series + 1) : "EPUB",
        title: Self.title(index, kavita: kavita) ?? "\(name), Vol. \(volume)",
        format: .EPUB, pageCount: 180 + index % 300, addedAtEpochMillis: stamp - 86_400_000,
        publishedYear: 1985 + series % 40,
        bookMetadata: .init(
          authors: [profile.author], seriesName: kavita ? name : nil,
          genres: [profile.genre], tags: [profile.tag]))
      items.append(item)
      if index < 24 || index.isMultiple(of: 10) {
        let finished = index >= 24
        progress.append(ReaderProgressSnapshot(
          itemId: item.id, locatorType: .PERCENT, percent: finished ? 1 : Double(15 + index * 3) / 100,
          isFinished: finished, updatedAtEpochMillis: stamp).toEntity())
      }
    }
    return (library, items, progress)
  }

  // W9 uses these long titles in the Kavita shelf.
  private static func title(_ index: Int, kavita: Bool) -> String? {
    switch (kavita, index) {
    case (true, 0): "The Lighthouse at the Far End of the Northern Passage"
    case (true, 1): "A Natural History of the Islands Beyond the Northern Passage, Including the Journals of the Last Lighthouse Keeper and the Charts of the Winter Expedition to the Unmapped Shores of the Polar Sea"
    case (true, 2): "Letters from the Forgotten Observatory on the Ice"
    case (false, 0): "The Last Night Train Across the Mountains of the Moon"
    case (false, 1): "The Stationmaster’s Guide to the Lost Cities of the East"
    default: nil
    }
  }

  private static func seriesName(_ series: Int, kavita: Bool) -> String {
    let place = switch series % 5 {
    case 0: kavita ? "Northern Passage" : "Moon Railway"
    case 1: "Salt Marsh"
    case 2: "Glass City"
    case 3: "Hidden Valley"
    default: "Cedar Grove"
    }
    let collection = switch series / 5 % 4 {
    case 0: "Chronicles"
    case 1: "Mysteries"
    case 2: "Diaries"
    default: "Archives"
    }
    return "\(place) \(collection) \(series / 20 + 1)"
  }

  private static func profile(_ series: Int) -> (author: String, genre: String, tag: String) {
    switch series % 4 {
    case 0: ("Clara North", "Adventure", "Expeditions")
    case 1: ("Elias Reed", "Mystery", "Cold cases")
    case 2: ("Mina Park", "Science fiction", "Time travel")
    default: ("Nadia Stone", "Historical fiction", "Family sagas")
    }
  }
}
