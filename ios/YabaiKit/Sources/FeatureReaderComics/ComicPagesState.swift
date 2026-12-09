import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

extension ComicPagesUnavailableDiagnostic {
  public func openStatus(item: ReadableItem) -> ReaderOpenStatus {
    switch kind {
    case .Loading: .Opening(.Opening)
    case .FileGone: .Failed(item.sourceType == .LOCAL ? .LocalFileGone : .DownloadGone)
    case .NoPages: .Failed(.NoComicPages)
    case .Unsupported: .Failed(.Unsupported(item.format))
    case .NotConnected: .Failed(.ServerNotConnected(item.sourceType))
    case .Unavailable: .Failed(.Unknown)
    }
  }
}
