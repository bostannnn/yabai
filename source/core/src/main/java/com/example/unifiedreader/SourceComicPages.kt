package com.example.unifiedreader

/** Non-generic Hilt contribution; retains the actual page source and its cache identity. */
class SourceComicPages(val pageSource: RemoteComicPageSource<*>)
