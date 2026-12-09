import CoreModel
import Testing

struct KotlinStringHashCodeAddedTest {
  @Test("Added: String hashCode uses Java UTF-16 and wrapping Int32 arithmetic") func javaHashes() {
    #expect(kotlinStringHashCode("hello") == 99_162_322)
    #expect(kotlinStringHashCode("Привет") == 1_177_014_952)
    #expect(kotlinStringHashCode("世界") == 649718)
    #expect(kotlinStringHashCode("") == 0)
  }
}
