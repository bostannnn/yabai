package com.example.unifiedreader

/** The library list and page cache used by sources with [SourceCapability.LIBRARY_LIST]. */
class RemoteSourceLibraryLists(
    val libraryCacheStore: RemoteLibraryCacheStore,
    val pageCacheController: ComicPageSourceCacheController,
)
