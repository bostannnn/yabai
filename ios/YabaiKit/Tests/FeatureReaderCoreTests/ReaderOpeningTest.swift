import CoreModel
import Foundation
import Testing

@testable import FeatureReaderCore

struct ReaderOpeningTest {
  @Test func damagedDownloadsUseTheReplacementMessageOnlyForStoredFiles() {
    let failure = ReaderOpenFailure.NotReadable
    #expect(failure.title(downloaded: true) == "Download damaged")
    #expect(failure.reason(downloaded: true) == "This copy can’t be read. Download it again to open this book.")
    #expect(failure.title() == "Unreadable file")
    #expect(ReaderOpenFailure.DownloadGone.title(downloaded: true) == "Download missing")
  }

  @Test func onlyLocalDocumentFailuresOfferFileSelection() {
    let failures: [ReaderOpenFailure] = [
      .LocalFileGone, .PdfUnreadable, .NotReadable, .NoComicPages, .NoPdfPages, .Unsupported(.CBR),
    ]
    for failure in failures {
      #expect(failure.canChooseFile(.LOCAL))
      #expect(!failure.canChooseFile(.KAVITA))
    }
    #expect(!ReaderOpenFailure.Unknown.canChooseFile(.LOCAL))
  }

  @Test("a slow open says what it is doing in plain words") func words() {
    #expect(readerOpeningWords(step: .Fetching, source: .GRIMMORY) == "Getting it from Grimmory…")
    #expect(readerOpeningWords(step: .Opening, source: .LOCAL) == "Opening…")
    #expect(readerOpeningWords(step: .FindingPage, source: .KAVITA) == "Finding your page…")
  }
  @Test("a server book's file is fetched while it comes, a local one is opened") func openingStep()
  {
    #expect(ReaderDocumentState.Loading.openingStep(item: testBook()) == .Fetching)
    #expect(ReaderDocumentState.Loading.openingStep(item: testBook(.LOCAL)) == .Opening)
  }
  @Test("reasons name the server and say what to do, without developer words") func reasons() {
    #expect(
      ReaderOpenFailure.ServerUnreachable(.KAVITA).reason()
        == "Kavita didn’t answer. Check that you’re on the same network as your server, then try again."
    )
    #expect(ReaderOpenFailure.ServerNotConnected(.GRIMMORY).reason()
      == "You’re signed out of Grimmory. Reconnect to open this book.")
    #expect(ReaderOpenFailure.Unsupported(.CBR).title() == "Unsupported format")
    #expect(ReaderOpenFailure.LocalFileGone.title() == "File moved or deleted")
    #expect(ReaderOpenFailure.PdfUnreadable.title() == "Can’t open this PDF")
    #expect(ReaderOpenFailure.NoComicPages.title() == "No readable pages")
    let everyFailure: [ReaderOpenFailure] = [
      .ServerUnreachable(.GRIMMORY), .ServerNotConnected(.KAVITA), .LocalFileGone,
      .DownloadGone, .NotReadable, .NoComicPages, .NoPdfPages, .PdfUnreadable, .Unsupported(.PDF),
      .Unknown,
    ]
    for failure in everyFailure {
      #expect(!failure.reason().contains("Readium") && !failure.reason().contains("EPUB with"))
    }
  }
  @Test(
    "a broken download is fetched again, a server that didn't answer is tried again, a gone file is left"
  ) func actions() {
    #expect(
      readerErrorActions(failure: .DownloadGone, canRetry: true, canDownloadAgain: true) == [
        .DownloadAgain
      ])
    #expect(
      readerErrorActions(
        failure: .ServerUnreachable(.KAVITA), canRetry: true, canDownloadAgain: false) == [
          .TryAgain
        ])
    #expect(
      readerErrorActions(failure: .LocalFileGone, canRetry: true, canDownloadAgain: false) == [])
    #expect(
      readerErrorActions(failure: .Unsupported(.CBR), canRetry: true, canDownloadAgain: true) == [])
    #expect(readerErrorActions(failure: .Unknown, canRetry: false, canDownloadAgain: false) == [])
  }
  @Test("a signed-out server is signed in to, when the reader can open its sign-in")
  func signedOutActions() {
    let signedOut = ReaderOpenFailure.ServerNotConnected(.KAVITA)
    #expect(readerErrorActions(failure: signedOut, canRetry: true, canDownloadAgain: false,
                               canReconnect: true) == [.Reconnect])
    #expect(readerErrorActions(failure: signedOut, canRetry: true, canDownloadAgain: false) == [.TryAgain])
    #expect(readerErrorActions(failure: .ServerUnreachable(.KAVITA), canRetry: true,
                               canDownloadAgain: false, canReconnect: true) == [.TryAgain])
    #expect(readerErrorActions(failure: signedOut, canRetry: false, canDownloadAgain: false,
                               canReconnect: true) == [.Reconnect])
  }
  @Test("failures getting the file mean what they say") func fileFailures() {
    #expect(
      readerOpenFailureOf(error: CocoaError(.fileNoSuchFile), item: testBook(.LOCAL))
        == .LocalFileGone)
    #expect(
      readerOpenFailureOf(error: CocoaError(.fileNoSuchFile), item: testBook()) == .DownloadGone)
    #expect(
      readerOpenFailureOf(error: URLError(.cannotFindHost), item: testBook())
        == .ServerUnreachable(.KAVITA))
    #expect(readerOpenFailureOf(error: TestWaitTimeout(), item: testBook()) == .Unknown)
    #expect(readerFileMissingFailure(item: testBook(.LOCAL)) == .LocalFileGone)
    #expect(readerFileMissingFailure(item: testBook()) == .ServerUnreachable(.KAVITA))
  }
  @Test func allFileAndPermissionMappings() {
    let errors: [any Error] = [
      CocoaError(.fileNoSuchFile), CocoaError(.fileReadNoSuchFile), POSIXError(.ENOENT),
      CocoaError(.fileReadNoPermission), CocoaError(.fileWriteNoPermission), POSIXError(.EACCES),
      POSIXError(.EPERM),
    ]
    for error in errors {
      #expect(readerOpenFailureOf(error: error, item: testBook(.LOCAL)) == .LocalFileGone)
      #expect(readerOpenFailureOf(error: error, item: testBook()) == .DownloadGone)
    }
  }
  @Test func ioAndUnknownMappings() {
    let errors: [any Error] = [
      URLError(.timedOut), POSIXError(.EIO), CocoaError(.fileReadCorruptFile),
      CocoaError(.fileWriteOutOfSpace),
    ]
    for error in errors {
      #expect(readerOpenFailureOf(error: error, item: testBook()) == .ServerUnreachable(.KAVITA))
      #expect(readerOpenFailureOf(error: error, item: testBook(.LOCAL)) == .Unknown)
    }
    #expect(readerOpenFailureOf(error: CocoaError(.userCancelled), item: testBook()) == .Unknown)
  }
  @Test func documentProviderAndCacheKeys() async throws {
    let url = URL(fileURLWithPath: "/tmp/book.epub")
    let direct = try await readerDocument(item: testBook(), documentUri: url) { _ in
      Issue.record("provider must not run")
      return nil
    }
    #expect(direct == .Ready(url))
    #expect(direct.cacheKey == url.absoluteString)
    #expect(
      try await readerDocument(item: testBook(), documentUri: nil) { _ in url } == .Ready(url))
    #expect(
      try await readerDocument(item: testBook(), documentUri: nil, documentUriProvider: nil)
        == .Failed(.ServerUnreachable(.KAVITA)))
    #expect(
      try await readerDocument(item: testBook(.LOCAL), documentUri: nil, documentUriProvider: nil)
        == .Failed(.LocalFileGone))
    #expect(
      try await readerDocument(item: testBook(), documentUri: nil) { _ in
        throw CocoaError(.fileReadNoSuchFile)
      } == .Failed(.DownloadGone))
    #expect(
      ReaderDocumentState.Failed(.ServerUnreachable(.KAVITA)).cacheKey
        == "failed:ServerUnreachable(source=KAVITA)")
    #expect(
      ReaderDocumentState.Failed(.Unsupported(.CBR)).cacheKey == "failed:Unsupported(format=CBR)")
    #expect(ReaderDocumentState.Loading.cacheKey == "loading")
  }
  @Test func documentCancellationRethrowsIncludingURLCancellation() async throws {
    await #expect(throws: CancellationError.self) {
      try await readerDocument(item: testBook(), documentUri: nil) { _ in throw CancellationError()
      }
    }
    let signal = ReaderWorkSignal()
    let task = Task {
      try await readerDocument(item: testBook(), documentUri: nil) { _ in
        do { try await signal.wait() } catch { throw URLError(.cancelled) }
        return nil
      }
    }
    try await eventually { signal.waiterCount == 1 }
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(signal.waiterCount == 0)
  }
}
