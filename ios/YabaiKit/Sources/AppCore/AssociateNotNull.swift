import CoreModel

extension Sequence {
  public func associateNotNull<R: Hashable & Sendable>(
    transform: (Element) -> (String, R)?
  ) -> ModelStringMap<R> {
    var result = ModelStringMap<R>()
    for element in self {
      guard let (key, value) = transform(element) else { continue }
      result[key] = value
    }
    return result
  }
}
