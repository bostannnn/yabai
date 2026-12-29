# Reader features: highlights, notes, bookmarks, search, read aloud

Live handoff for the reader features that Readium supports and the app does not use yet. Asked for on 2026-12-12:
"add TTS to a plan; I also want to implement other things that Readium supports, highlighting etc." Step 1 is built on
a branch since 29 December 2026 (see Status); the rest is not. Design system first for every step (`docs/design/system/`), as for every screen; mockups start from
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

**Built on 29 December 2026** (branch `screens/4-highlights`, not merged; the run is described in
`SCREENS_FROM_BOOKORBIT_PLAN.md`). What was decided while building, where it differs from the lines above:

- **The table** (Room 38, `annotations`, on its own branch `screens/4a-annotations-db` so the server work can merge it
  first): `id` (a UUID made on the device), the book as the Journal keys it (`itemId`, `sourceType`, `libraryId`),
  `kind` (`highlight`; a note is a highlight with a note, not a kind), `cfi` (an EPUB CFI range, empty when it cannot
  be worked out for sure), `locatorJson` (what the device draws and jumps with), `text`, `note`, `color` (a name:
  yellow, blue, green, pink), `style`, `chapterTitle`, `progression`, created and updated, and four empty columns for
  a later sync (`remoteId`, `remoteUpdatedAtEpochMillis`, `syncState`, `deletedAtEpochMillis`). The shape follows what
  BookOrbit and Grimmory take for an annotation. The DAO reads by `itemId`.
- **The toolbar** has Highlight and Note as words, no row of colours: Android's selection toolbar cannot hold dots.
  Highlight saves in the colour last picked; the colours are in the highlight's sheet, one tap further.
- **Colours are kit constants** (`AppHighlightColors` with a system page), not tokens: four colours and their tint on
  each of the five page colours, with a contrast test.
- **A highlight with a note** is underlined in its colour. **The list** is the dock's new button beside Contents.
- **Owner:** `feature:annotations` (model and Room-backed store); the reader's part is `EpubHighlights*.kt` and
  `EpubSpineOrdinals.kt` in `feature:reader-epub`.
- **Left open:** two highlights over the same words darken each other below the contrast the test asks for; a jump to
  a highlight far away in the same chapter in continuous scroll may snap back (the review's reading of the code, not
  seen); the dock with its extra button at 200% text on a narrow phone; a book with thousands of highlights parses all
  locators on every change; fixed-layout EPUBs were not tried.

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

- **Sync with the servers?** Version 1 is local. The table holds a CFI range and the columns a sync needs
  (29 December 2026); the sync itself belongs to the server work (`BOOKORBIT_PLAN.md`).
- **PDF:** `PdfRenderer` draws pages only. Text (for search, highlights, read aloud) needs Android 15's
  `getTextContents` or Readium's PDFium adapter (replaces the PDF reader). Decide before any PDF text feature.
- **Journal:** should a highlight show up in the journal?
- **Read aloud language:** take it from the book's metadata and fall back to the system voice.

## Status

2026-12-12: plan written.

2026-12-29: step 1 built for EPUB on `screens/4-highlights` (table on `screens/4a-annotations-db`), reviewed once,
seen on the PC emulator on a tablet and a phone. Not merged, not on a device, not accepted by the owner. Next: the
owner's look at it on the tablet; then step 2 (bookmarks) can share the table.
