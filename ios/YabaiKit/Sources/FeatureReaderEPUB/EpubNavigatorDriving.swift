import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureTranslation
import Foundation
import YabaiUI

/// The screen never reaches into a WebView or a Readium object.
@MainActor protocol EpubNavigatorDriving: AnyObject {
    var currentLocation: EpubLocator? { get }
    /// Synchronously sample the actual viewport when leaving during deceleration.
    var visibleScrollLocation: EpubNavigatorLocation? { get }
    var scrollJumpPending: Bool { get }
    var effectiveReadingProgression: EpubReadingProgression { get }
    var pagination: EpubPagination { get }
    var paginated: Bool { get }
    func measuredLocation() -> EpubNavigatorLocation?
    var insets: ReaderFrameInsets { get set }
    func jump(to locator: EpubLocator, animated: Bool) async throws -> Bool
    func turn(_ direction: PageCurlTarget, animated: Bool) async throws -> Bool
    func submitPreferences(_ preferences: EpubReaderPreferences)
    func evaluateScript(_ script: String) async throws -> String?
    func currentSelection() async throws -> ReaderTextSelection?
    func clearSelection()
    func markNote(_ locator: EpubLocator, tint: AppRGBA)
    func unmarkNote()
    func snapshot() async throws -> CGImage?
    /// A fixed page zoomed in by the reader: a drag looks around it and turns nothing.
    var showsEnlargedPage: Bool { get }
}
extension EpubNavigatorDriving {
    var visibleScrollLocation: EpubNavigatorLocation? { nil }
    var scrollJumpPending: Bool { false }
    var showsEnlargedPage: Bool { false }
    func go(to locator: EpubLocator, animated: Bool) async throws -> Bool {
        guard paginated else { return try await jump(to: locator, animated: animated) }
        return try await pagination.navigate(to: locator) { try await jump(to: locator, animated: animated) }
    }
    func goForward(animated: Bool) async throws -> Bool {
        guard paginated else { return try await turn(.Next, animated: animated) }
        return try await pagination.navigate(to: nil) { try await turn(.Next, animated: animated) }
    }
    func goBackward(animated: Bool) async throws -> Bool {
        guard paginated else { return try await turn(.Previous, animated: animated) }
        return try await pagination.navigate(to: nil) { try await turn(.Previous, animated: animated) }
    }
}
struct EpubNavigatorLocation: Hashable, Sendable {
    let locator: EpubLocator
    let page: EpubResourcePage
    let isAtBookEnd: Bool
}
/// Live services are separate from navigator operations. Loading a progression updates the model.
@MainActor protocol EpubPublicationServing: AnyObject {
    var model: EpubPublicationModel { get }
    var deferredProgress: (@MainActor () async throws -> EpubBookProgress)? { get }
    func loadProgression(_ progression: Double) async throws
    func locate(_ link: EpubLink) async throws -> EpubLocator?
    func footnote(_ link: EpubLink) async throws -> EpubFootnoteContent?
    func close()
}
extension EpubPublicationServing {
    var deferredProgress: (@MainActor () async throws -> EpubBookProgress)? { nil }
}
#if canImport(ReadiumNavigator)
extension EpubReadiumPublication {
    var deferredProgress: (@MainActor () async throws -> EpubBookProgress)? {
        { try await self.adapter.prepareProgress() }
    }
}
#endif
typealias EpubReaderSleep = @Sendable (Int64) async throws -> Void
func epubReaderSleep(_ milliseconds: Int64) async throws { try await Task.sleep(for: .milliseconds(milliseconds)) }
typealias EpubScreenOpener = @MainActor (URL, ReadableItem, URL) async throws -> EpubPublicationState<any EpubPublicationServing>

/// The Mac exercises the real import/copy failure path; successful rendering requires Readium on iOS.
@MainActor func openEpubScreenPublication(caches: URL, item: ReadableItem, document: URL) async throws -> EpubPublicationState<any EpubPublicationServing> {
    #if canImport(ReadiumNavigator)
    switch try await openEpubPublication(cachesDirectory: caches, item: item, documentUri: document) {
    case .Loading: return .Loading
    case .Error(let failure): return .Error(failure: failure)
    case .Ready(let adapter): return .Ready(publication: EpubReadiumPublication(adapter))
    }
    #else
    do { _ = try await prepareImportedEpubFile(cachesDirectory: caches, item: item, documentUri: document) }
    catch is CancellationError { throw CancellationError() }
    catch { try Task.checkCancellation(); return .Error(failure: readerOpenFailureOf(error: error, item: item)) }
    return .Error(failure: .NotReadable)
    #endif
}
