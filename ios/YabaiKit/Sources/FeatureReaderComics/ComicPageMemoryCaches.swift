import CoreGraphics
import Foundation

// Preserve the ARGB budget floor for compact images. ImageIO can also produce
// padded rows and 16-bit components whose allocation is larger than width × 4.
private func residentImageBytes(_ image: CGImage) -> Int {
  let (bytes, overflow) = image.bytesPerRow.multipliedReportingOverflow(by: image.height)
  return overflow ? Int(Int32.max) : max(comicPageBitmapCacheEntryBytes(image: image), min(bytes, Int(Int32.max)))
}

final class ComicPageMemoryCaches: Sendable {
  let pageBitmapCache = ComicSizedLRU<ComicPageLoadResult>(maximum: ComicPageLoaderCacheSizing.bitmapCacheBytes()) {
    $0.image.map(residentImageBytes) ?? 0
  }
  let pageMetadataCache = ComicSizedLRU<ComicPageMetadata>(maximum: ComicPageLoaderCacheSizing.METADATA_CACHE_ENTRIES)
  let pagePreviewCache = ComicSizedLRU<ComicPagePreviewResult>(maximum: ComicPageLoaderCacheSizing.previewCacheBytes()) {
    $0.image.map(residentImageBytes) ?? 0
  }
  let pageBytesCache = ComicSizedLRU<Data>(maximum: ComicPageLoaderCacheSizing.pageByteCacheBytes()) { $0.count }
  let previewBytesCache = ComicSizedLRU<Data>(maximum: ComicPageLoaderCacheSizing.previewByteCacheBytes()) { $0.count }
  let metadataLoadSemaphore = ComicAsyncSemaphore(permits: ComicPageLoaderCacheSizing.METADATA_LOAD_CONCURRENCY)
  let previewLoadSemaphore = ComicAsyncSemaphore(permits: ComicPageLoaderCacheSizing.PREVIEW_LOAD_CONCURRENCY)
  let previewPrefetchSemaphore = ComicAsyncSemaphore(permits: ComicPageLoaderCacheSizing.PREVIEW_PREFETCH_CONCURRENCY)
  private let visibleLoadSemaphore = ComicAsyncSemaphore(permits: ComicPageLoaderCacheSizing.VISIBLE_LOAD_CONCURRENCY)
  private let prefetchLoadSemaphore = ComicAsyncSemaphore(permits: ComicPageLoaderCacheSizing.PREFETCH_LOAD_CONCURRENCY)
  func semaphoreFor(_ priority: ComicPageLoadPriority) -> ComicAsyncSemaphore {
    priority == .Visible ? visibleLoadSemaphore : prefetchLoadSemaphore
  }
  func evictAll() {
    pageBitmapCache.evictAll(); pageMetadataCache.evictAll(); pagePreviewCache.evictAll()
    pageBytesCache.evictAll(); previewBytesCache.evictAll()
  }
  func evictKeys(_ predicate: (String) -> Bool) {
    pageBitmapCache.removeKeys(predicate); pageMetadataCache.removeKeys(predicate)
    pagePreviewCache.removeKeys(predicate); pageBytesCache.removeKeys(predicate); previewBytesCache.removeKeys(predicate)
  }
  func trimForMemory(retainPage: ((String) -> Bool)?) {
    pagePreviewCache.evictAll(); previewBytesCache.evictAll(); pageBytesCache.evictAll()
    if let retainPage { pageBitmapCache.removeKeys { !retainPage($0) } }
    else { pageBitmapCache.evictAll() }
  }
}
