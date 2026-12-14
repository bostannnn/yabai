import CoreModel
import Observation
import YabaiUI

public enum ReaderOpeningStep: String, Hashable, Sendable { case Fetching, Opening, FindingPage }
public enum ReaderOpenFailure: Hashable, Sendable, CustomStringConvertible {
  case ServerUnreachable(SourceType)
  case ServerNotConnected(SourceType)
  case LocalFileGone, DownloadGone, NotReadable, NoComicPages, NoPdfPages, PdfUnreadable
  case Unsupported(FormatType)
  case Unknown
  public func title() -> String {
    if case .Unsupported(let format) = self { return "yabai can’t open \(format.rawValue) files" }
    return "Couldn’t open this book"
  }
  public func reason() -> String {
    switch self {
    case .ServerUnreachable(let source):
      return
        "\(source.displayName()) didn’t answer. Check that you’re on the same network as your server, then try again."
    case .ServerNotConnected:
      return "This book’s server isn’t connected. Connect it in Settings, then try again."
    case .LocalFileGone:
      return "The file was moved or deleted. Import it again from where it is now."
    case .DownloadGone: return "The downloaded file is gone. Download it again."
    case .NotReadable: return "This file isn’t a book yabai can read. It may be damaged."
    case .NoComicPages: return "This archive has no pages yabai can show."
    case .NoPdfPages: return "This PDF has no pages."
    case .PdfUnreadable: return "This PDF is damaged or locked with a password."
    case .Unsupported: return "It reads EPUB, PDF, CBZ and CBR."
    case .Unknown: return "Something went wrong while opening it."
    }
  }
  public var description: String {
    switch self {
    case .ServerUnreachable(let source): return "ServerUnreachable(source=\(source.rawValue))"
    case .ServerNotConnected(let source): return "ServerNotConnected(source=\(source.rawValue))"
    case .Unsupported(let format): return "Unsupported(format=\(format.rawValue))"
    case .LocalFileGone: return "LocalFileGone"
    case .DownloadGone: return "DownloadGone"
    case .NotReadable: return "NotReadable"
    case .NoComicPages: return "NoComicPages"
    case .NoPdfPages: return "NoPdfPages"
    case .PdfUnreadable: return "PdfUnreadable"
    case .Unknown: return "Unknown"
    }
  }
}
public enum ReaderOpenStatus: Hashable, Sendable {
  case Opening(ReaderOpeningStep)
  case Open
  case Failed(ReaderOpenFailure)
}
@MainActor @Observable public final class ReaderOpeningState {
  public var colors: ReaderPageColors?
  public var status: ReaderOpenStatus
  public var retry: (@MainActor @Sendable () -> Void)?
  public init(initialStatus: ReaderOpenStatus = .Opening(.Opening)) { status = initialStatus }
}
public func readerOpeningWords(step: ReaderOpeningStep, source: SourceType) -> String {
  switch step {
  case .Fetching: return "Getting it from \(source.displayName())…"
  case .Opening: return "Opening…"
  case .FindingPage: return "Finding your page…"
  }
}
public enum ReaderErrorAction: String, Hashable, Sendable { case TryAgain, DownloadAgain }
public func readerErrorActions(failure: ReaderOpenFailure, canRetry: Bool, canDownloadAgain: Bool)
  -> [ReaderErrorAction]
{
  let downloadFixes: Bool
  switch failure {
  case .DownloadGone, .NotReadable, .NoComicPages, .NoPdfPages, .PdfUnreadable: downloadFixes = true
  default: downloadFixes = false
  }
  if canDownloadAgain && downloadFixes { return [.DownloadAgain] }
  switch failure {
  case .ServerUnreachable, .ServerNotConnected, .Unknown: return canRetry ? [.TryAgain] : []
  default: return []
  }
}
public final class ReaderDownloadAgain: Sendable {
  public let isDownloaded: @MainActor @Sendable (ReadableItem) -> Bool
  public let start: @MainActor @Sendable (ReadableItem) async -> Bool
  public init(
    isDownloaded: @escaping @MainActor @Sendable (ReadableItem) -> Bool,
    start: @escaping @MainActor @Sendable (ReadableItem) async -> Bool
  ) {
    self.isDownloaded = isDownloaded
    self.start = start
  }
}
