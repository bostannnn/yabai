import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation

/// Imported comics already have their ordered entries recorded by the importer.
public struct LocalComicPageSource: ArchiveComicRecordProvider {
  private let findRecord: @Sendable (String) -> LocalDocumentRecord?
  public init(findRecord: @escaping @Sendable (String) -> LocalDocumentRecord?) { self.findRecord = findRecord }
  public func getPages(item: ReadableItem) -> [ComicPageSpec] {
    guard let record = findRecord(item.id) else { return [] }
    return record.pageEntryNames.enumerated().map { index, name in
      ComicPageSpec(id: name, pageIndex: index, contentDescription: "\(item.libraryDisplayLabel()) page \(index + 1)")
    }
  }
  public func recordFor(item: ReadableItem) async throws -> LocalDocumentRecord? { findRecord(item.id) }
  public func knownRecordFor(item: ReadableItem) -> LocalDocumentRecord? { findRecord(item.id) }
  public func entryNameFor(record: LocalDocumentRecord, page: ComicPageSpec) -> String? { page.id }
  public func makePageSource(cacheDirectory: URL, comicArchiveCodecs: [any ComicArchiveCodec], scope: TaskScope,
    previewStore: PersistentComicPagePreviewStore? = nil, readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator()) -> ArchiveComicPageSource<Self> {
    ArchiveComicPageSource(cacheDirectory: cacheDirectory, comicArchiveCodecs: comicArchiveCodecs, scope: scope,
      previewStore: previewStore, readerWorkCoordinator: readerWorkCoordinator, archiveLabel: "imported", provider: self)
  }
}
