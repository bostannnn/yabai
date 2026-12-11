import Testing
@testable import CoreModel

struct SourceProfilesSwiftParityTest {
  @Test("profile equality and hashing retain Kotlin UTF-16 string identity")
  func literalProfileValues() {
    let profile = SourceType.KAVITA.profile
    let composed = profile.copy { $0.displayName = "Café" }
    let decomposed = profile.copy { $0.displayName = "Cafe\u{301}" }
    #expect(composed != decomposed)
    #expect(Set([composed, decomposed]).count == 2)
    #expect(profile.copy { $0.serverAssetPathFragments = ["/Café"] }
      != profile.copy { $0.serverAssetPathFragments = ["/Cafe\u{301}"] })
    #expect(profile.copy { $0.serverAssetPathPattern = "Café" }
      != profile.copy { $0.serverAssetPathPattern = "Cafe\u{301}" })
  }
  @Test("profile sets retain Kotlin insertion order even though equality ignores it")
  func orderedProfileSets() {
    #expect(Array(SourceType.KAVITA.profile.downloadFormats) == [.EPUB, .PDF, .CBZ, .CBR])
    #expect(Array(SourceType.KAVITA.profile.remoteStreamFormats) == [.CBZ, .CBR])
    #expect(Array(SourceType.LOCAL.profile.remoteStreamFormats) == [.CBZ, .CBR, .PDF, .EPUB])
    let profile = SourceType.KAVITA.profile
    #expect(profile.copy { $0.capabilities = ModelOrderedSet(Array(profile.capabilities).reversed()) } == profile)
  }
}
