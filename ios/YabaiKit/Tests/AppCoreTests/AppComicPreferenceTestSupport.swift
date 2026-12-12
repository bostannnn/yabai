import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderPreferences

final class ComicTestCatalog: ReadableItemRepository {
  let items: CurrentValueFlow<[ReadableItem]>
  init(_ items: [ReadableItem] = []) { self.items = CurrentValueFlow(items) }
  func getItems() -> [ReadableItem] { items.value }
  func observeItems() -> ModelFlow<[ReadableItem]> { items.flow }
  func emitItems(_ value: [ReadableItem]) { items.set(value) }
}

final class TestModePreferences: ComicReaderModePreferencesStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let preferencesFlow = CurrentValueFlow(ComicReaderModePreferences())
  let delayedMode: ComicReaderMode?
  init(delaying mode: ComicReaderMode? = nil) { delayedMode = mode }
  func setLibraryMode(libraryId: String, mode: ComicReaderMode) async throws {
    if mode == delayedMode { try await Task.sleep(for: .milliseconds(30)) }
    preferencesFlow.update { $0.libraryModesById[libraryId] = mode }
  }
  func setSeriesModeOverride(seriesKey: String, mode: ComicReaderMode?) async throws {
    if let mode, mode == delayedMode { try await Task.sleep(for: .milliseconds(30)) }
    preferencesFlow.update { $0.seriesModesByKey[seriesKey] = mode }
  }
}

final class TestDirectionPreferences: ComicReadingDirectionPreferencesStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let preferencesFlow = CurrentValueFlow(ComicReadingDirectionPreferences())
  let delayedDirection: ComicReadingDirection?
  init(delaying direction: ComicReadingDirection? = nil) { delayedDirection = direction }
  func setLibraryDirection(libraryId: String, direction: ComicReadingDirection) async throws {
    if direction == delayedDirection { try await Task.sleep(for: .milliseconds(30)) }
    preferencesFlow.update { $0.libraryDirectionsById[libraryId] = direction }
  }
  func setSeriesDirectionOverride(seriesKey: String, direction: ComicReadingDirection?) async throws {
    if let direction, direction == delayedDirection { try await Task.sleep(for: .milliseconds(30)) }
    preferencesFlow.update { $0.seriesDirectionsByKey[seriesKey] = direction }
  }
}

let towerOfGod = ReadableItem(
  id: "kavita:item:tog-1", sourceType: .KAVITA, libraryId: SourceType.KAVITA.remoteLibraryId("webtoons"),
  remoteId: "tog-1", remoteFileType: "Tower of God", title: "Tower of God 001", format: .CBZ,
  comicMetadata: ComicMetadata(series: "Tower of God"))

let akiraIssue = ReadableItem(
  id: "kavita:item:akira-1", sourceType: .KAVITA, libraryId: SourceType.KAVITA.remoteLibraryId("comics"),
  remoteId: "akira-1", remoteFileType: "Akira", title: "Akira 001", format: .CBZ,
  comicMetadata: ComicMetadata(series: "Akira"))
