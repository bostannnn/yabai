import CoreModel
import FeatureReaderPreferences
import Testing

@testable import FeatureReaderCore

struct ReaderSessionCodecTest {
  @Test func enumCodec() {
    let good: ComicReadingDirection? = "RTL".enumValueOrNull()
    let bad: ComicReadingDirection? = "rtl".enumValueOrNull()
    #expect(good == .rtl)
    #expect(bad == nil)
    #expect("broken".enumValueOrDefault(defaultValue: ComicReadingDirection.ltr) == .ltr)
  }
  @Test func orderedRoundTripAndAndroidEscapes() {
    let map = #"{"z":"https:\/\/server\/book","a":"line\nquote\"","é":"first","e\u0301":"second"}"#
      .toReaderPreferencesMap()
    #expect(map.keys.map(textKey) == ["z", "a", "é", "e\u{301}"].map(textKey))
    #expect(map["z"] == "https://server/book")
    let restored = map.toReaderPreferencesJson().toReaderPreferencesMap()
    #expect(restored.keys.map(textKey) == map.keys.map(textKey))
    #expect(restored == map)
  }
  @Test func nonStringValuesUseJSONText() {
    let map =
      #"{"n":12,"f":1.25,"whole":1.0,"yes":true,"no":false,"none":null,"arr":[1,"a"],"obj":{"z":2,"a":1}}"#
      .toReaderPreferencesMap()
    #expect(map["n"] == "12")
    #expect(map["f"] == "1.25")
    #expect(map["whole"] == "1.0")
    #expect(map["yes"] == "true")
    #expect(map["no"] == "false")
    #expect(map["none"] == "null")
    #expect(map["arr"] == #"[1,"a"]"#)
    #expect(map["obj"] == #"{"z":2,"a":1}"#)
  }
  @Test func brokenInputIsEntirelyEmpty() {
    for input in ["", "[]", "null", #"{"a":1,"b":}"#, #"{"a":"unterminated}"#, #"{"a":1,}"#] {
      #expect(input.toReaderPreferencesMap().isEmpty)
    }
  }
  @Test func androidTokenerLeniencyAndNumberText() {
    let input =
      "\u{FEFF}{ /* comment */ z:'slash\\/'; a=>010; hex:0x10; yes:TRUE; list:[1,,]; whole:1.0; big:1e7; tiny:1e-4 } trailing"
    let map = input.toReaderPreferencesMap()
    #expect(map.keys == ["z", "a", "hex", "yes", "list", "whole", "big", "tiny"])
    #expect(map["z"] == "slash/")
    #expect(map["a"] == "8")
    #expect(map["hex"] == "16")
    #expect(map["yes"] == "true")
    #expect(map["list"] == "[1,null,null]")
    #expect(map["whole"] == "1.0")
    #expect(map["big"] == "1.0E7")
    #expect(map["tiny"] == "1.0E-4")
    #expect(#"{"a":1}junk"#.toReaderPreferencesMap()["a"] == "1")
    #expect(#"{"a":1,"b":NaN}"#.toReaderPreferencesMap().isEmpty)
  }
  @Test func duplicateKeyKeepsFirstPositionAndLastValue() {
    let map = #"{"z":"old","a":"a","z":"new"}"#.toReaderPreferencesMap()
    #expect(map.keys == ["z", "a"])
    #expect(map["z"] == "new")
  }
}
