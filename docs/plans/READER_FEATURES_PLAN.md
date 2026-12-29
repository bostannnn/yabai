# Reader features: highlights, notes, bookmarks, search, read aloud

Live handoff for the reader features that Readium supports and the app does not use yet. Asked for on 2026-12-12:
"add TTS to a plan; I also want to implement other things that Readium supports, highlighting etc." Nothing here is
built yet. Design system first for every step (`docs/design/system/`), as for every screen; mockups start from
`docs/design/README.md` (the current look and `loop.css`). Loop 1.0's `Yabai.html` is still the drawing for the readers.

## What the EPUB reader has today (`feature:reader-epub`, Readium 3.1.2)

- Table of contents (`EpubTableOfContentsSheet`), footnotes in a sheet (`EpubFootnoteSheet`), the return mark after
  a note (`EpubNoteReturn`, the only `applyDecorations` call), page numbers and pages left in the chapter.
- Reading settings through `EpubPreferences` (`EpubReaderPreferences*`).
- Text selection with a custom fill (`EpubSelectionHighlight`) and a menu with Translate and Copy
  (`EpubSelectionMenu`, `EpubSelectionActionModeCallback`, `feature:translation`).
- No saved highlights, notes, bookmarks, in-book search or read aloud, in any of the three readers.

## What Readium gives us (checked in the Gradle cache, `readium-shared` 3.1.2)

- **Decorations** (`DecorableNavigator.applyDecorations`, `Decoration.Style.Highlight` / `Underline`,
  `addDecorationListener` for taps): draws saved highlights, search hits and the sentence being read.
- **Selection** (`SelectableNavigator.currentSelection()`): a `Locator` with the text and its surroundings, which is
  what a saved highlight stores.
- **Search** (`publication.search(query)` → `SearchIterator`, `services/search`): returns `LocatorCollection`s with
  the hit and the text around it.
- **Content** (`publication.content(start)`, `services/content`, `TextContentTokenizer`): the book as text, in
  order, by sentence. Read aloud is built on it.
- **Read aloud**: `readium-navigator-media-tts` (`TtsNavigator`, `AndroidTtsEngine`, Media3 player adapter). A
  separate artifact, not in the build yet; Readium marks it experimental. Check its 3.1.2 API before step 4.

## Steps, in order

### 1. Highlights and notes (EPUB)

- Selection menu gets **Highlight** (a small row of colours) and **Note** next to Translate and Copy.
- Saved highlights are decorations; a tap on one opens a small sheet: colour, note, Copy, Delete.
- **Highlights and notes sheet** in the reader chrome (next to Contents): by chapter, tap to jump.
- Storage: Room v38 (migration, schema file, `MigrationTestHelper` case, as `CLAUDE.md` says). One `annotations`
  table so bookmarks (step 2) share it: id, item key (source + item id), kind (highlight / note / bookmark),
  locator JSON, text, note, colour, created and updated. Keyed like reading progress so a downloaded copy and the
  server copy of a book share their highlights.
- Colours come from the design system (a new token set that works on all five page colours, like
  `EpubSelectionHighlight`); test the contrast the same way.

### 2. Bookmarks (EPUB, PDF, comics)

- A bookmark button in each reader's chrome; the page shows a mark when it is bookmarked.
- The list sits in the same sheet as highlights (EPUB) or in Contents (PDF, comics).
- PDF and comics store a page number; EPUB stores a locator. Same `annotations` table.

### 3. Search in the book (EPUB)

- Search field in the reader chrome → results sheet (hit with the text around it, grouped by chapter), tap to jump,
  hits on the page drawn as decorations, next / previous.
- Uses `publication.search`. PDF search waits for the PDF question below.

### 4. Read aloud (EPUB)

- `TtsNavigator` over the open publication, starting from the current page; the sentence being read is a
  decoration and the page turns with it.
- Controls in the chrome: play / pause, previous / next sentence, speed, voice. Background playback and lock-screen
  controls through a Media3 `MediaSessionService`.
- Voices: the Android system engine. A user who installs a neural engine (Piper or Kokoro through SherpaTTS) gets
  it here without app changes. Building `sherpa-onnx` in as our own engine is a later, separate step (voice
  downloads of 20-300 MB; Kokoro has no Russian or Ukrainian, Piper has both).
- Stop reading when the reader closes unless playback is in the background; save progress at the sentence read.

### 5. Export (later)

- Share a book's highlights and notes as Markdown.

## Ownership (decide before building, per `ARCHITECTURE_RULES.md`)

- Annotation model and store: a new `feature:annotations` (Room-backed store, like `feature:lists`) or
  `feature:reader-core`. Leaning to its own module: three readers use it.
- EPUB pieces (decorations, selection menu, search, sheets) in `feature:reader-epub`, outside `EpubReaderEntry.kt`
  (a hotspot file that must not grow).
- Read aloud in a new `feature:reader-tts` (the Media3 service and player have nothing to do with the page).
- Kit pieces (colour swatches, the player bar) go into `core:ui-components` and the design system first.

## Open questions

- **Sync with the servers?** Kavita and Grimmory may have annotation or bookmark APIs; check before step 1 fixes the
  table. Version 1 can stay local; the key and the locator JSON must allow a sync later.
- **PDF:** `PdfRenderer` draws pages only. Text (for search, highlights, read aloud) needs Android 15's
  `getTextContents` or Readium's PDFium adapter (replaces the PDF reader). Decide before any PDF text feature.
- **Journal:** should a highlight show up in the journal?
- **Read aloud language:** take it from the book's metadata and fall back to the system voice.

## Status

2026-12-12: plan written. Nothing built. Next: the design-system mocks for step 1, then the ownership decision.
