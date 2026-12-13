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

/// String-keyed model collections use Kotlin's exact UTF-16 identity. Swift's native String keys
/// would merge composed and decomposed spellings even where Android deliberately does not normalize.
public struct ModelStringMap<Value: Hashable & Sendable>: Hashable, Sendable,
  ExpressibleByDictionaryLiteral, Sequence
{
  private var storage = ModelOrderedMap<[UInt16], Value>()
  // Retain original strings, and their shared array storage, rather than decode on every read.
  private var orderedKeys: [String] = []
  public init() {}
  public init(dictionaryLiteral elements: (String, Value)...) { self.init(elements) }
  public init(
    _ elements: some Sequence<(String, Value)>,
    uniquingKeysWith combine: (Value, Value) -> Value = { _, last in last }
  ) {
    for (key, value) in elements { self[key] = self[key].map { combine($0, value) } ?? value }
  }
  public var count: Int { storage.count }
  public var isEmpty: Bool { storage.isEmpty }
  public var keys: [String] { orderedKeys }
  public var values: [Value] { storage.values }
  public subscript(key: String) -> Value? {
    get { storage[textKey(key)] }
    set {
      if let newValue {
        if storage[textKey(key)] == nil { orderedKeys.append(key) }
        storage[textKey(key)] = newValue
      } else {
        storage[textKey(key)] = nil
        orderedKeys.removeAll { textEquals($0, key) }
      }
    }
    _modify {
      let literal = textKey(key)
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
      let literal = textKey(key)
      if storage[literal] == nil { orderedKeys.append(key) }
      yield &storage[literal, default: defaultValue()]
    }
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
