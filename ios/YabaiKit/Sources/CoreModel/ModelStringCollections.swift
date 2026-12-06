/// String-keyed model collections use Kotlin's exact UTF-16 identity. Swift's native String keys
/// would merge composed and decomposed spellings even where Android deliberately does not normalize.
public struct ModelStringMap<Value: Hashable & Sendable>: Hashable, Sendable,
  ExpressibleByDictionaryLiteral, Sequence
{
  private var storage: [[UInt16]: Value] = [:]
  private var orderedKeys: [String] = []

  public init() {}
  public init(dictionaryLiteral elements: (String, Value)...) {
    for (key, value) in elements { self[key] = value }
  }
  public init(
    _ elements: some Sequence<(String, Value)>,
    uniquingKeysWith combine: (Value, Value) -> Value = { _, last in last }
  ) {
    for (key, value) in elements { self[key] = self[key].map { combine($0, value) } ?? value }
  }
  public var count: Int { storage.count }
  public var isEmpty: Bool { storage.isEmpty }
  public var keys: [String] { orderedKeys }
  public var values: [Value] { orderedKeys.compactMap { storage[textKey($0)] } }
  public subscript(key: String) -> Value? {
    get { storage[textKey(key)] }
    set {
      let raw = textKey(key)
      if let newValue {
        if storage[raw] == nil { orderedKeys.append(key) }
        storage[raw] = newValue
      } else {
        storage.removeValue(forKey: raw)
        orderedKeys.removeAll { textEquals($0, key) }
      }
    }
  }
  public subscript(key: String, default defaultValue: @autoclosure () -> Value) -> Value {
    get { self[key] ?? defaultValue() }
    set { self[key] = newValue }
  }
  public func makeIterator() -> AnyIterator<(key: String, value: Value)> {
    var iterator = orderedKeys.makeIterator()
    let values = storage
    return AnyIterator {
      guard let key = iterator.next(), let value = values[textKey(key)] else { return nil }
      return (key, value)
    }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.storage == rhs.storage }
  public func hash(into hasher: inout Hasher) { hasher.combine(storage) }
}

public struct ModelStringSet: Hashable, Sendable, ExpressibleByArrayLiteral, Sequence {
  private var storage = ModelStringMap<Bool>()
  public init() {}
  public init(_ elements: some Sequence<String>) { for element in elements { insert(element) } }
  public init(arrayLiteral elements: String...) { self.init(elements) }
  public var count: Int { storage.count }
  public var isEmpty: Bool { storage.isEmpty }
  public func contains(_ value: String) -> Bool { storage[value] != nil }
  @discardableResult public mutating func insert(_ value: String) -> Bool {
    let inserted = storage[value] == nil
    storage[value] = true
    return inserted
  }
  public mutating func remove(_ value: String) { storage[value] = nil }
  public func makeIterator() -> IndexingIterator<[String]> { storage.keys.makeIterator() }
}
