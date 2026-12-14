import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let InitialPreviewLoadingDelayMillis: Int64 = 2_500
public let ComicOpeningTimeoutMillis: Int64 = 6_000
extension ReaderLeave {
  public func comicsTraceName() -> String {
    switch self {
    case .Close: "ComicsReader.close"
    case .Stop: "ComicsReader.lifecycleStop"
    case .Dispose: "ComicsReader.dispose"
    }
  }
}
