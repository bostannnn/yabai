import CoreModel

extension Sequence {
  public func associateNotNull<R: Hashable & Sendable>(
    transform: (Element) throws -> (String, R)?
  ) rethrows -> ModelStringMap<R> {
    var result = ModelStringMap<R>()
    for element in self {
      guard let (key, value) = try transform(element) else { continue }
      result[key] = value
    }
    return result
  }
}
