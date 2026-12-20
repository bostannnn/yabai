package com.example.unifiedreader.feature.reader.epub

/**
 * WebView retains the horizontal scroll offset as the text reflows. Hold the first visible line
 * instead, as long as that line remains visible. A DOM Range follows its text through line wraps
 * without inserting an element, changing the reader's selection or exposing book text to Kotlin.
 * The first page, non-text pages and older engines keep the navigator's default behavior.
 */
internal val EpubCapturePreviewLine = """
    (function() {
      // Toggling settings after an increase can put an earlier paragraph at the top. Keep the
      // original anchor if still visible, so restoring the size returns to exactly the same page.
      var previous = window.yabaiReadingLine;
      delete window.yabaiReadingLine;
      delete window.yabaiPreviewLine;
      if (previous && previous.startContainer.isConnected) {
        var x = previous.getBoundingClientRect().left;
        if (x >= 0 && x < window.innerWidth) {
          window.yabaiPreviewLine = previous;
          return;
        }
      }
      if (!document.caretRangeFromPoint || Math.abs(window.scrollX) < 1) return;
      var line = document.caretRangeFromPoint(window.innerWidth / 2, 4);
      if (!line || line.startContainer.nodeType !== Node.TEXT_NODE) return;
      var rect = line.getBoundingClientRect();
      if (rect.left >= 0 && rect.left < window.innerWidth) window.yabaiPreviewLine = line;
    })();
""".trimIndent()

// The CSS submission and WebView text zoom run independently. Measure after layout and once more
// when a newly selected face loads, if the same preview is still open in this document.
internal val EpubRestorePreviewLine = """
    (function() {
      var line = window.yabaiPreviewLine;
      if (!line) return;
      function restore() {
        if (window.yabaiPreviewLine !== line || !line.startContainer.isConnected) return;
        var page = Math.floor(line.getBoundingClientRect().left / window.innerWidth);
        if (page) document.scrollingElement.scrollLeft += page * window.innerWidth;
      }
      requestAnimationFrame(function() {
        requestAnimationFrame(function() {
          restore();
          document.fonts.ready.then(restore);
        });
      });
    })();
""".trimIndent()

internal const val EpubReleasePreviewLine =
    "window.yabaiReadingLine = window.yabaiPreviewLine; delete window.yabaiPreviewLine;"
