import CoreModel
import Foundation

struct LibraryBookDescriptionState: Hashable, Sendable, ModelCopying {
  var text: String?
  var loading: Bool
  init(text: String?, loading: Bool) {
    self.text = text
    self.loading = loading
  }
}
public protocol LibraryBookDescriptionLoader: Sendable {
  func description(_ item: ReadableItem) async throws -> String?
}
internal let BookDescriptionPlaceholderDelayMillis: Int64 = 150

extension LibraryBookDescriptionState {
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.text.map(textKey) == rhs.text.map(textKey)
      && lhs.loading == rhs.loading
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(self.text.map(textKey))
    hasher.combine(self.loading)
  }
}
