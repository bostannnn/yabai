import Testing
@testable import DataLocal

struct EpubHrefResolutionTest {
  @Test("href resolves against the package directory") func relative() {
    #expect(resolveEpubHref("OPS/content.opf", "images/cover.jpg") == "OPS/images/cover.jpg")
  }
  @Test("raw space in href is kept") func space() {
    #expect(resolveEpubHref("OPS/content.opf", "images/my cover.png") == "OPS/images/my cover.png")
  }
  @Test("percent escapes are decoded") func percent() {
    #expect(resolveEpubHref("OPS/content.opf", "images/my%20cover.png") == "OPS/images/my cover.png")
    #expect(resolveEpubHref("OPS/content.opf", "images/%D0%BE%D0%B1%D0%BB%D0%BE%D0%B6%D0%BA%D0%B0.jpg") == "OPS/images/обложка.jpg")
  }
  @Test("percent sign that is not an escape is kept") func rawPercent() {
    #expect(resolveEpubHref("OPS/content.opf", "images/100%.jpg") == "OPS/images/100%.jpg")
    #expect(resolveEpubHref("OPS/content.opf", "images/50%off.jpg") == "OPS/images/50%off.jpg")
  }
  @Test("parent and current segments are normalized") func normalize() {
    #expect(resolveEpubHref("OPS/content.opf", "../images/cover.jpg") == "images/cover.jpg")
    #expect(resolveEpubHref("OPS/content.opf", "./images/./cover.jpg") == "OPS/images/cover.jpg")
  }
  @Test("package at the archive root and absolute hrefs") func absolute() {
    #expect(resolveEpubHref("content.opf", "images/cover.jpg") == "images/cover.jpg")
    #expect(resolveEpubHref("OPS/content.opf", "/OEBPS/cover.jpg") == "OEBPS/cover.jpg")
  }
  @Test("fragment is dropped and empty href gives nothing") func fragment() {
    #expect(resolveEpubHref("OPS/content.opf", "cover.xhtml#top") == "OPS/cover.xhtml")
    #expect(resolveEpubHref("OPS/content.opf", "#top") == nil)
  }
}
