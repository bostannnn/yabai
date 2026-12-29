/// Insertion-ordered model collections. Equality and hashing ignore iteration order, as in Kotlin.
/// Use ModelStringMap/ModelStringSet for string keys to preserve UTF-16 identity.
public struct ModelOrderedMap<Key: Hashable & Sendable, Value: Hashable & Sendable>: Hashable,
  Sendable, ExpressibleByDictionaryLiteral, Sequence
{
  private var storage: [Key: Value] = [:]
  private var orderedKeys: [Key] = []

  public init() {}
  public init(dictionaryLiteral elements: (Key, Value)...) { self.init(elements) }
  public init(
    _ elements: some Sequence<(Key, Value)>,
    uniquingKeysWith combine: (Value, Value) -> Value = { _, last in last }
  ) {
    for (key, value) in elements { self[key] = self[key].map { combine($0, value) } ?? value }
  }
  public var count: Int { storage.count }
  public var isEmpty: Bool { storage.isEmpty }
  public var keys: [Key] { orderedKeys }
  public var values: [Value] { orderedKeys.compactMap { storage[$0] } }
  public subscript(key: Key) -> Value? {
    get { storage[key] }
    set {
      if let newValue {
        if storage[key] == nil { orderedKeys.append(key) }
        storage[key] = newValue
      } else {
        storage.removeValue(forKey: key)
        orderedKeys.removeAll { $0 == key }
      }
    }
    _modify {
      // The caller can insert or erase the slot, including on a throwing path.
      let oldCount = storage.count
      defer {
        if storage.count < oldCount { orderedKeys.removeAll { $0 == key } }
        if storage.count > oldCount { orderedKeys.append(key) }
      }
      yield &storage[key]
    }
  }
  public subscript(key: Key, default defaultValue: @autoclosure () -> Value) -> Value {
    get { self[key] ?? defaultValue() }
    set { self[key] = newValue }
    _modify {
      // Forward Dictionary's in-place access so appending doesn't copy the entire bucket.
      if storage[key] == nil { orderedKeys.append(key) }
      yield &storage[key, default: defaultValue()]
    }
  }
  public func makeIterator() -> AnyIterator<(key: Key, value: Value)> {
    var iterator = orderedKeys.makeIterator()
    let values = storage
    return AnyIterator {
      guard let key = iterator.next(), let value = values[key] else { return nil }
      return (key, value)
    }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.storage == rhs.storage }
  public func hash(into hasher: inout Hasher) { hasher.combine(storage) }
}

public struct ModelOrderedSet<Element: Hashable & Sendable>: Hashable, Sendable,
  ExpressibleByArrayLiteral, Sequence
{
  private var storage = ModelOrderedMap<Element, Bool>()
  public init() {}
  public init(_ elements: some Sequence<Element>) { for element in elements { insert(element) } }
  public init(arrayLiteral elements: Element...) { self.init(elements) }
  public var count: Int { storage.count }
  public var isEmpty: Bool { storage.isEmpty }
  public var first: Element? { storage.keys.first }
  public func contains(_ value: Element) -> Bool { storage[value] != nil }
  @discardableResult public mutating func insert(_ value: Element) -> Bool {
    let inserted = storage[value] == nil
    storage[value] = true
    return inserted
  }
  public mutating func remove(_ value: Element) { storage[value] = nil }
  public func union(_ other: Self) -> Self {
    var result = self
    for element in other { result.insert(element) }
    return result
  }
  public func makeIterator() -> IndexingIterator<[Element]> { storage.keys.makeIterator() }
}

// Match Array<UInt16>.hash(into:) without materializing the array on each access.
private struct LiteralKey: Hashable, Sendable {
  let text: String
  init(_ text: String) { self.text = text }
  static func == (lhs: Self, rhs: Self) -> Bool { textEquals(lhs.text, rhs.text) }
  func hash(into hasher: inout Hasher) {
    hasher.combine(text.utf16.count)
    for unit in text.utf16 { hasher.combine(unit) }
  }
}

/// String-keyed model collections use Kotlin's exact UTF-16 identity. Swift's native String keys
/// would merge composed and decomposed spellings even where Android deliberately does not normalize.
public struct ModelStringMap<Value: Hashable & Sendable>: Hashable, Sendable,
  ExpressibleByDictionaryLiteral, Sequence
{
  private var storage = [LiteralKey: Value]()
  // Retain original strings, and their shared array storage, rather than decode on every read.
  private var orderedKeys: [String] = []
  public init() {}
  public init(dictionaryLiteral elements: (String, Value)...) { self.init(elements) }
  public init(
    _ elements: some Sequence<(String, Value)>,
    uniquingKeysWith combine: (Value, Value) -> Value = { _, last in last }
  ) {
    let capacity = elements.underestimatedCount
    storage.reserveCapacity(capacity)
    orderedKeys.reserveCapacity(capacity)
    for (key, value) in elements {
      let literal = LiteralKey(key)
      if let old = storage.updateValue(value, forKey: literal) {
        storage[literal] = combine(old, value)
      } else {
        orderedKeys.append(key)
      }
    }
  }
  public var count: Int { storage.count }
  public var isEmpty: Bool { storage.isEmpty }
  public var keys: [String] { orderedKeys }
  public var values: [Value] { orderedKeys.compactMap { storage[LiteralKey($0)] } }
  // Equality is order-independent. A cached result that exposes the input's
  // iteration order must additionally verify the sequence of literal keys.
  package func hasSameKeyOrder(as other: Self) -> Bool {
    guard count == other.count else { return false }
    let shared = orderedKeys.withUnsafeBufferPointer { left in
      other.orderedKeys.withUnsafeBufferPointer { right in left.baseAddress == right.baseAddress }
    }
    return shared || orderedKeys.elementsEqual(other.orderedKeys, by: textEquals)
  }
  public subscript(key: String) -> Value? {
    get { storage[LiteralKey(key)] }
    set {
      if let newValue {
        if storage.updateValue(newValue, forKey: LiteralKey(key)) == nil { orderedKeys.append(key) }
      } else {
        guard storage.removeValue(forKey: LiteralKey(key)) != nil else { return }
        orderedKeys.removeAll { textEquals($0, key) }
      }
    }
    _modify {
      let literal = LiteralKey(key)
      let oldCount = storage.count
      defer {
        if storage.count < oldCount { orderedKeys.removeAll { textEquals($0, key) } }
        if storage.count > oldCount { orderedKeys.append(key) }
      }
      yield &storage[literal]
    }
  }
  public subscript(key: String, default defaultValue: @autoclosure () -> Value) -> Value {
    get { self[key] ?? defaultValue() }
    set { self[key] = newValue }
    _modify {
      let literal = LiteralKey(key)
      let oldCount = storage.count
      defer { if storage.count > oldCount { orderedKeys.append(key) } }
      yield &storage[literal, default: defaultValue()]
    }
  }
  public func makeIterator() -> AnyIterator<(key: String, value: Value)> {
    var iterator = orderedKeys.makeIterator()
    let values = storage
    return AnyIterator {
      guard let key = iterator.next(), let value = values[LiteralKey(key)] else { return nil }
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
  package func hasSameOrder(as other: Self) -> Bool { storage.hasSameKeyOrder(as: other.storage) }
  package func union(_ other: Self) -> Self {
    var all = self
    for value in other { all.insert(value) }
    return all
  }
  @discardableResult public mutating func insert(_ value: String) -> Bool {
    let inserted = storage[value] == nil
    storage[value] = true
    return inserted
  }
  public mutating func remove(_ value: String) { storage[value] = nil }
  public func makeIterator() -> IndexingIterator<[String]> { storage.keys.makeIterator() }
}
