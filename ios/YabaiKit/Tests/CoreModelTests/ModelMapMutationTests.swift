import CoreModel
import Testing

struct ModelMapMutationTests {
  private func write<T>(_ slot: inout T?, _ value: T?) { slot = value }

  @Test func orderedMapModifiesInPlaceAndTracksMembership() {
    var map = ModelOrderedMap<Int, [Int]>()
    map[2, default: []].append(20)
    map[1, default: []].append(10)
    let original = map
    map[2, default: [0]].append(21)
    map[2]?.append(22)
    map[3]?.append(30)
    #expect(map.keys == [2, 1])
    #expect(map.values == [[20, 21, 22], [10]])
    #expect(original[2] == [20])
    write(&map[2], nil)
    #expect(map.keys == [1])
    write(&map[2], [23])
    #expect(map.keys == [1, 2])
    let reversed: ModelOrderedMap<Int, [Int]> = [2: [23], 1: [10]]
    #expect(map == reversed)
    #expect(map.hashValue == reversed.hashValue)
  }

  @Test func stringMapModifiesLiteralKeysIndependently() {
    let a = "\u{e9}"
    let b = "e\u{301}"
    var map = ModelStringMap<[Int]>()
    map[a, default: []].append(1)
    map[b, default: []].append(2)
    let original = map
    map[a, default: [0]].append(3)
    map[b]?.append(4)
    map["missing"]?.append(5)
    #expect(map.keys.map(textKey) == [textKey(a), textKey(b)])
    #expect(map.values == [[1, 3], [2, 4]])
    #expect(original.values == [[1], [2]])
    write(&map[a], nil)
    #expect(map.keys.map(textKey) == [textKey(b)])
    #expect(map[a] == nil)
    #expect(map[b] == [2, 4])
    write(&map[a], [6])
    #expect(map.keys.map(textKey) == [textKey(b), textKey(a)])
    let reversed: ModelStringMap<[Int]> = [a: [6], b: [2, 4]]
    #expect(map == reversed)
    #expect(map.hashValue == reversed.hashValue)
  }
}

// A get/set writeback would leave the original slot retaining a second reference.
// Check uniqueness inside the mutating call, without measuring allocator behavior.
private struct Bucket: Hashable, Sendable {
  private final class Storage: Sendable {}
  private var storage = Storage()
  mutating func isUnique() -> Bool { isKnownUniquelyReferenced(&storage) }
  static func == (lhs: Self, rhs: Self) -> Bool { lhs.storage === rhs.storage }
  func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(storage)) }
}

extension ModelMapMutationTests {
  @Test func existingBucketsAreBorrowedWithoutCopying() {
    var ordered = ModelOrderedMap<Int, Bucket>()
    ordered[1] = Bucket()
    var literal = ModelStringMap<Bucket>()
    literal["series"] = Bucket()
    let orderedDefault = ordered[1, default: Bucket()].isUnique()
    let literalDefault = literal["series", default: Bucket()].isUnique()
    let orderedOptional = ordered[1]?.isUnique()
    let literalOptional = literal["series"]?.isUnique()
    #expect(orderedDefault)
    #expect(literalDefault)
    #expect(orderedOptional == true)
    #expect(literalOptional == true)
  }
}
