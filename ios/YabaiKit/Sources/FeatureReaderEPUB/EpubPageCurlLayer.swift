let EpubPageChangeTimeoutMillis: Int64 = 2_000
let EpubPageCurlSurfaceTag = "epub-page-curl"

let EpubColumnCountScript = #"""
(function() {
  return getComputedStyle(document.documentElement).columnCount;
})();
"""#
