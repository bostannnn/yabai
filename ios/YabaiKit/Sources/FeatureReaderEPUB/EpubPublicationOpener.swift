#if canImport(ReadiumShared)
import CoreModel
import FeatureReaderCore
import Foundation
@preconcurrency import ReadiumShared
@preconcurrency import ReadiumStreamer

nonisolated(nonsending) func openEpubPublication(cachesDirectory: URL, item: ReadableItem, documentUri: URL) async throws -> EpubPublicationState<ReadiumEpubAdapter> {
    let file: URL
    do {
        file = try await prepareImportedEpubFile(cachesDirectory: cachesDirectory, item: item, documentUri: documentUri)
    } catch is CancellationError { throw CancellationError() }
    catch {
        try Task.checkCancellation()
        return .Error(failure: readerOpenFailureOf(error: error, item: item))
    }
    let httpClient = DefaultHTTPClient()
    let retriever = AssetRetriever(httpClient: httpClient)
    guard let url = FileURL(url: file) else { return .Error(failure: .NotReadable) }
    let assetResult = await retriever.retrieve(url: url, mediaType: .epub)
    try Task.checkCancellation()
    guard case .success(let asset) = assetResult else { return .Error(failure: .NotReadable) }
    // Swift 3.11.1's DefaultPublicationParser requires a non-optional PDFDocumentFactory.
    // Use its EPUB component directly to keep the agreed no-PDF contract.
    let result = await PublicationOpener(parser: EPUBParser()).open(asset: asset, allowUserInteraction: true)
    switch result {
    case .failure:
        try Task.checkCancellation()
        return .Error(failure: .NotReadable)
    case .success(let publication):
        do {
            try Task.checkCancellation()
            return .Ready(publication: try await ReadiumEpubAdapter.make(publication: publication))
        }
        catch { publication.close(); throw error }
    }
}
#endif
