import Testing

@testable import FeatureReaderPreferences

struct ComicPreferenceKeyCodecTest {
  @Test("non-ASCII ids round trip using URL-safe unpadded UTF-8 Base64")
  func roundTrip() {
    for id in ["", "kavita:library:манга::東京", "Berserk", "books/+/=", "é", "e\u{301}"] {
      let encoded = encodeComicPreferenceId(id)
      #expect(!encoded.contains("="))
      #expect(!encoded.contains("+"))
      #expect(!encoded.contains("/"))
      #expect(decodeComicPreferenceId(encoded)?.utf16.elementsEqual(id.utf16) == true)
    }
    #expect(encodeComicPreferenceId("f") == "Zg")
  }
  @Test("Java decoder accepts complete padding or no padding and rejects partial or excess padding")
  func padding() {
    for (input, output) in [
      ("", ""), ("Zg", "f"), ("Zg==", "f"), ("Zm8", "fo"), ("Zm8=", "fo"), ("Zm9v", "foo"),
      ("Zh==", "f"),
    ] {
      #expect(decodeComicPreferenceId(input) == output)
    }
    for input in ["Z", "Zg=", "Zg===", "Zm8==", "Zm9v=", "=", "====", "Z=g=", "Zg==x"] {
      #expect(decodeComicPreferenceId(input) == nil)
    }
  }
  @Test("Java URL decoder rejects whitespace, standard alphabet symbols and illegal characters")
  func illegalCharacters() {
    for input in [" Zg", "Zg\n", "Zg\r\n", "Zg ", "Zg$", "Zg+", "Zg/", "é", "Zg==\n"] {
      #expect(decodeComicPreferenceId(input) == nil)
    }
    #expect(decodeComicPreferenceId("_w") == "\u{FFFD}")
  }
  @Test("malformed UTF-8 uses Java replacement grouping rather than rejecting valid Base64")
  func malformedUTF8() {
    #expect(decodeComicPreferenceId("7aCA") == "\u{FFFD}")
    #expect(decodeComicPreferenceId("7aA") == "\u{FFFD}")
    #expect(decodeComicPreferenceId("7aBB") == "\u{FFFD}A")
    #expect(decodeComicPreferenceId("7Z-_") == "\u{D7FF}")
  }
}
