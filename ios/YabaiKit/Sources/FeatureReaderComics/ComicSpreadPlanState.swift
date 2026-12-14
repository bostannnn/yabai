import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ComicSpreadPlanState: Hashable, Sendable, ModelCopying {
  public var metadataByPageId: ModelStringMap<ComicPageMetadata>
  public init(metadataByPageId: ModelStringMap<ComicPageMetadata>) {
    self.metadataByPageId = metadataByPageId
  }
}
public let SpreadPlanningMaxMetadataRetries = 3
public let SpreadPlanningRetryDelayMillis: Int64 = 750
