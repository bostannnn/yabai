import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPageImageDecodersTest {
  @Test("sample size caps long edge") func test0() throws {

    let options = try ComicPageImageDecodeOptions(maxLongEdge: 4096, maxPixelCount: 16_000_000)

    assertEquals(4, comicPageBitmapSampleSize(width: 9000, height: 1000, options: options))

  }
  @Test("sample size caps pixel count") func test1() throws {

    let options = try ComicPageImageDecodeOptions(maxLongEdge: 10_000, maxPixelCount: 4_000_000)

    assertEquals(4, comicPageBitmapSampleSize(width: 6000, height: 6000, options: options))

  }
  @Test("decode downsamples large bitmap") func test2() throws {

    let bytes = try encodedBitmap(width: 9000, height: 1000)

    let decoded = decodeComicPageImage(
      bytes: bytes,
      options: try ComicPageImageDecodeOptions(maxLongEdge: 4096, maxPixelCount: 16_000_000))

    assertNotNull(decoded)
    let image = try #require(decoded?.image)
    assertTrue(image.width <= 4096)
    assertTrue(image.height <= 4096)

  }
  @Test("decode preview uses smaller target bounds") func test3() throws {

    let bytes = try encodedBitmap(width: 2400, height: 3600)

    let decoded = try decodeComicPagePreview(
      bytes: bytes, options: try ComicPagePreviewOptions(targetLongEdge: 220, maxPixelCount: 90_000)
    )

    assertNotNull(decoded)
    let image = try #require(decoded?.image)
    assertTrue(image.width <= 300)
    assertTrue(image.height <= 300)

  }
  @Test("bitmap cache sizing is byte based and bounded") func test4() throws {

    assertEquals(
      16 * 1024 * 1024, ComicPageLoaderCacheSizing.bitmapCacheBytes(maxMemoryBytes: 8 * 1024 * 1024)
    )
    assertEquals(
      96 * 1024 * 1024,
      ComicPageLoaderCacheSizing.bitmapCacheBytes(maxMemoryBytes: 2 * 1024 * 1024 * 1024))

  }
  @Test("preview cache sizing is byte based and bounded") func test5() throws {

    assertEquals(
      4 * 1024 * 1024, ComicPageLoaderCacheSizing.previewCacheBytes(maxMemoryBytes: 8 * 1024 * 1024)
    )
    assertEquals(
      24 * 1024 * 1024,
      ComicPageLoaderCacheSizing.previewCacheBytes(maxMemoryBytes: 2 * 1024 * 1024 * 1024))

  }
  @Test("page byte cache sizing is byte based and bounded") func test6() throws {

    assertEquals(
      8 * 1024 * 1024,
      ComicPageLoaderCacheSizing.pageByteCacheBytes(maxMemoryBytes: 8 * 1024 * 1024))
    assertEquals(
      32 * 1024 * 1024,
      ComicPageLoaderCacheSizing.pageByteCacheBytes(maxMemoryBytes: 2 * 1024 * 1024 * 1024))

  }
}
