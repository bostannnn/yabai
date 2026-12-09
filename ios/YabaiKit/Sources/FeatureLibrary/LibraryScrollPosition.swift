import CoreModel
import Foundation

public struct LibraryScrollPosition: Hashable, Sendable, ModelCopying {
  public var index: Int
  public var offset: Int
  public init(index: Int = 0, offset: Int = 0) {
    self.index = index
    self.offset = offset
  }
}
