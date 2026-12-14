# Slice 27 — local files / DataLocal

**Status: implementation prepared, build blocked by an explicit edit-boundary conflict. Not ready to mark done.**

## 1. Files created or changed

New target `YabaiKit/Sources/DataLocal/`:

- `LocalDocumentRepository.swift`
- `LocalDocumentStore.swift`
- `LocalCoverCache.swift`
- `ImportedItemDeletionService.swift`
- `LocalDocumentImportProbe.swift`
- `LocalDocumentArchiveParsing.swift`
- `LocalDocumentSupport.swift`
- `LocalDocumentImportCopy.swift` — the explicitly requested iOS copy/storage adaptation, kept separate from the Kotlin orchestration.

New `YabaiKit/Tests/DataLocalTests/`: `LocalDocumentTestSupport.swift`, `ImportedComicArchiveRepositoryTest.swift`, `LocalDocumentComicWriterTest.swift`, `EpubHrefResolutionTest.swift`, `AddedLocalDocumentTests.swift`, `AddedLocalDocumentConcurrencyTests.swift`, `ImportedItemDeletionServiceTest.swift`.

`YabaiKit/Package.swift`: adds only the DataLocal product, target with the six requested dependencies, and test target with DataLocal and the already-resolved ReadiumZIPFoundation product. No GRDB test dependency is needed: the tests use the exact three-call fake DAO protocol. No existing target declaration changes.

`FeatureReaderComicsTests/ComicArchiveSupportTest.swift`: deletes only the disabled title test, now enabled with its original three inputs in DataLocalTests.

No Android, plan, design-system, signing, branch, commit or dependency-version changes.

## 2. Kotlin coverage and declaration map

Read the seven requested implementation files, all three full test files and the title test, the architecture rules, app split, dated decisions and slice 25 archive report. Paths below are relative to the DataLocal source directory. Private locals remain within the mapped method. Grouped rows list all named fields/members in that group.

### LocalDocumentRepository.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LocalDocumentRepository`, private constructor | Same file/class; checked Sendable through its public protocols |
| `context` | `importsDirectory`, `cacheDirectory`, `filesDirectory` injected URLs; no Context |
| `importedComicArchiveDao`, `appStartupTasks` | Passed to `LocalDocumentStore`; DAO behind `LocalDocumentDao` |
| `scope` | Caller-owned `TaskScope` |
| `comicArchiveCodecs` | Passed to probe and page source; same list used by production cover cache |
| `coverSupport`, `onItemImported`, `previewStore` | Same stored properties; callback is `@Sendable` |
| `readerWorkCoordinator` | Passed unchanged to the page source |
| `coverWarmupSemaphore`, `coverMutationMutex`, `hydrationMutex` | Existing ComicAsyncSemaphore(3) and two existing AsyncMutex instances; semaphore visibility is the outstanding boundary issue below |
| `importProbe`, `store` | Same owners, constructed without I/O |
| `comicPages` | `LocalComicPageSource(findRecord:).makePageSource(...)` |
| public secondary constructor | Public convenience init, same defaults; nil startup argument supplies internal no-op implementation |
| `isHydratedFlow`, `importedItemsFlow` | Forward existing CurrentValueFlow instances from the store |
| `getImportedItems`, `getPageCount`, `getDocumentUri` | Same synchronous lookups; document is URL |
| `hydrate` | Outer hydrated check, hydration lock, inner check, store hydration, cover warmup |
| `import` | Copy/probe adapter, existing timestamp preservation, cover lock, cache clear and preview clear on replacement, forced cover refresh, store upsert, callback, conditional warmup, item conversion |
| `removeById` | Cover lock; remove row; best-effort owned-copy deletion; comic cache clear; cover clear; Boolean result |
| `warmImportedCovers` | Distinct literal IDs, injected scope launch, three permits, cover lock, record/cover checks, attach, URI check, record equality check, upsert |
| companion `createForTesting` | Internal factory accepting codecs and cover support, same defaults |

Additional `importMutex` serializes filename selection through persistence for concurrent imports. This is needed by the new copy rule: two callers must not choose the same free filename and overwrite different documents. It is not taken by hydration or warmup.

### LocalDocumentStore.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LocalDocumentStore`, constructor | Same file/internal final Sendable class |
| `appStartupTasks`, `importedComicArchiveDao`, `persistedCoverUriResolver` | Same stored dependencies; exactly three async DAO calls |
| `ioDispatcher` | Removed; GRDB async calls plus `@concurrent hydrate` for cover filesystem checks |
| `recordsById` | Mutex-protected insertion-ordered, literal-keyed ModelStringMap |
| `importedItemsState`, `hydrationState`, `isHydratedFlow`, `importedItemsFlow` | Two CurrentValueFlow instances |
| `hydrate` | Startup, DAO read, resolve document/cover URLs, entity mapping/filter, merge persisted then current records, publish, hydrated=true, return persisted records |
| `getImportedItems`, `findRecord` | Synchronous reads under Mutex |
| `upsert` | Startup, DAO insert/replace, remove old record then append replacement, publish |
| `remove` | Lookup, startup, DAO delete, filter/publish, return old record |
| `publishRecords` | Stable sorting by root-lowercased nonblank title or display name, UTF-16 comparison, map and flow publication serialized |

Added `LocalDocumentDao` protocol has only `getAll`, `insertOrReplace(entity:)`, `deleteByItemId(itemId:)`; `ImportedComicArchiveDao` conforms in this target, without a CoreDatabase edit. Document read/write resolver closures implement relocation and preserve legacy URI strings on subsequent writes too.

### LocalCoverCache.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LocalDocumentCoverSupport`, `resolvePersistedCoverUri`, `attach`, `clear` | Same file/internal Sendable protocol; default `attach(record:)` overload forwards to required method |
| `LocalCoverCache`, `context`, `comicArchiveCodecs` | Internal struct; filesDirectory replaces context.filesDir, codecs injected |
| `resolvePersistedCoverUri` | Same name/file validation then URL string |
| `attach` | `@concurrent`; existing cover lookup, format branch under reused runSuspendCatching, fallback to existing cover, record copy |
| `clear` | Item-prefix regular files deleted best effort, including orphan temps |
| `cacheComicCover` | Existing-cover shortcut unless forced; first page; first matching-format codec; extension and bytes |
| `cacheEpubCover` | Existing-cover shortcut; record cover entry or extracted metadata; ZIP read |
| `existingCoverFileName` | Recorded valid cover first, then first valid directory entry |
| `cacheCoverBytes` | Root-lowercase extension or jpg; monotonic nanos; .tmp write; nonempty check; moveReplacing; nonempty result check; delete other valid item covers |
| `coverStorageDirectory`, `coverFile`, `coverUriForFileName` | Same methods; lazy mkdirs equivalent and file URL absoluteString |
| `File.isValidCoverFileFor` | Internal URL method: regular file, literal item prefix, not .tmp, positive length |

### ImportedItemDeletionService.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `ImportedItemDeletionOutcome`, `Removed`, `NotImportedItem`, `NotFound` | Public Sendable/Hashable enum and same cases |
| `ImportedItemDeletionService.delete` | Public async throwing protocol requirement |
| `DefaultImportedItemDeletionService`, constructor dependencies | Public final class, injected data source and existing ReaderSessionStore protocol |
| `delete` | Local-import guard; remove; not-found guard; synchronous clearItem; removed result |

### LocalDocumentImportProbe.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LocalDocumentImportProbe`, `comicArchiveCodecs` | Same file/internal Sendable struct |
| `context`, `ioDispatcher` | Injected URLs; `@concurrent probe` |
| `probe`, `probeOnCurrentThread` | Single `@concurrent probe` forwarding to resolver; source metadata gathered by copy adapter before staging |
| `resolveImportedRecord` | Same EPUB-validation/metadata, PDF-signature, then comic fallback order; same titles/fields |
| `resolveComicArchive` | Stable filename-priority sort; per-codec try/catch; image filter/natural order; first ComicInfo; cancellation rethrow; continue on other failures |
| `isValidEpubDocument` | Existing ZipComicArchiveCodec list/read: trimmed mimetype, exact container name, case-insensitive OPF suffix |
| `isValidPdfDocument` | FileHandle reads first five bytes and compares PDF_SIGNATURE |
| `queryDisplayName`, `queryContentType` | `url.lastPathComponent`/Imported Document fallback and URLResourceValues.contentType.preferredMIMEType in LocalDocumentImportCopy.swift |
| `buildItemId` | Same helper name, format prefix and UInt32(bitPattern: kotlinStringHashCode(relativeName)) in radix 16 |
| `ResolvedComicArchive`, `codec`, `pageEntryNames`, `comicMetadata` | Same private struct/fields |
| companion `LOG_TAG` | os Logger category ImportedComicArchive, subsystem com.example.unifiedreader |
| `Cursor.getStringOrNull` | No Cursor on iOS; optional resource values replace it |

### LocalDocumentArchiveParsing.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `ImportedComicMetadata`, `series`, `issueTitle`, `volume`, `issueNumber`, `writer`, `summary` | Same internal Sendable/Hashable struct, nil defaults, literal string equality/hash |
| `ImportedEpubMetadata`, `title`, `author`, `coverEntryName`, `description` | Same internal struct and defaults, literal string equality/hash |
| `extractEpubMetadata` | `@concurrent`; container, first rootfile full-path trimmed, package, title/creator/cover/description |
| `readZipEntryBytes` | Delegates to existing ZipComicArchiveCodec.readEntryBytes |
| `isComicInfoEntryName` | Last slash-separated component, case-insensitive ComicInfo.xml |
| `parseComicInfoMetadata` | Same six first-text local-name lookups |
| `parseXmlDocument` | Foundation XMLParser plus LocalXmlBuilder/LocalXmlElement DOM; nil on parse failure |
| `Document.firstElementByLocalName`, `firstTextByLocalName` | Same-named DOM methods, preorder/local names; first trimmed nonempty text |
| `resolveEpubCoverEntryPath` | Same-named DOM method; EPUB2 ID branch before EPUB3 properties, trimmed href, resolveEpubHref |
| `metaCoverId` | First meta whose name equals cover ignoring case; content trimmed, empty gives nil |
| `manifestItemElements` | Direct element children of first manifest, local name item only |
| `resolveEpubHref` | Fragment removal, percent decoding, absolute/base path selection, dot and parent segment normalization |
| `String.percentDecoded` | `percentDecoded` over UTF-16 input and UTF-8 bytes; stray percent kept, plus unchanged |

### LocalDocumentSupport.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LocalDocumentDataSource`, `isHydratedFlow`, `importedItemsFlow`, `getImportedItems`, `import`, `removeById`, `getPageCount`, `getDocumentUri` | Public Sendable protocol with same surface, URL and async throwing operations |
| `LocalDocumentHydrator.hydrate` | Public Sendable async throwing protocol |
| `LOCAL_LIBRARY_ID`, `IMPORTED_EPUB_MIMETYPE`, `IMPORTED_PDF_MIMETYPE`, `PDF_SIGNATURE` | Same internal constants, exact values |
| `LocalDocumentRecord.toEntity` | Internal extension of reused record; relative owned filename, JSON page array, all original fields; addedAt goes to updatedAt |
| `recordToReadableItem` | Same item mapping; positive page count only, nonblank original summary, book/comic metadata conditions |
| `comicWriters` | Internal record extension; comics only, comma split/trim/nonempty |
| `entityToRecord` | Format parse or CBZ; blank-title fallback; JSON array strings with empty entries removed; cover/document resolvers; all original fields |
| `isSupportedLocalFormat` | Internal record extension, four exhaustive cases |
| `comicArchiveTitle` | Same chained case-insensitive cbz then cbr suffix stripping |
| `LocalImportFormatSpec`, `idPrefix`, `libraryId`, `sourceType` | Internal Hashable/Sendable struct, literal string equality/hash |
| `comicLocalImportFormatSpec`, `epubLocalImportFormatSpec`, `pdfLocalImportFormatSpec` | Three private constants with original values |
| `localImportFormatSpec`, `localImportTitleFallback` | Internal FormatType extensions, same four format branches |
| `isEpubDocument`, `isPdfDocument` | Filename suffix OR MIME type, case-insensitive |
| `removeSuffixIgnoreCase`, `toFormatTypeOrNull` | Internal String extensions; UTF-16 suffix drop and exact raw-value lookup |
| `LocalDocumentRecord`, `NaturalPageOrderComparator`, `NaturalSortToken`, `naturalSortTokens`, `comicPageImageExtensions`, `isImageEntryName` | Reused from slice 25; no duplicate implementation |

`LibraryItemActions.kt` intentionally remains for line 33.

## 3. Tests

The requested Kotlin scope contains **30 tests**: repository 18, comic writers 4, EPUB href resolution 7, moved archive-title test 1. All names are retained as Swift Testing display names. **29 are enabled; 1 is disabled by name**: `clear all trim clears copied zip archive cache`, because the Android content-URI copy cache does not exist on iOS.

Adaptations:

- File URLs and isolated Documents/Caches/Application Support directories replace Uri/Context.
- Real ZIP archives are built through the already-resolved ReadiumZIPFoundation. One-pixel black JPEG and black/white PNG are generated with CoreGraphics/ImageIO, replacing Bitmap.compress.
- Fake DAO implements only the three required calls; startup assertions remain.
- Persisted content URI fixtures become relative filenames.
- The two tests modifying a re-imported document modify the app-owned copy: an externally changed file of the same name is a different item under mapping 1.
- Latches, Unconfined dispatching and timed waits become CurrentValueFlow gates/observation; no sleeps. Warmup persistence gates exercise removal after an in-progress insert.
- All writer, href and title cases retain their original expected values. Repository tests retain metadata, cover bytes, persisted-row, preview-file and deletion assertions.

**19 added tests** explicitly start with `added:`. They cover equal/different-byte copies, numbered collisions, direct owned files, rejected/unreadable files and staging cleanup, relative storage/container relocation/legacy values, owned file and cover deletion, fixed Java-hash ID, all format/title/item branches, unknown format/blank title/empty page strings, ComicInfo namespace/mixed text/CDATA/broken XML, EPUB2/3 cover precedence, stable title sorting, all deletion outcomes and clearItem, codec priority/error fallback/natural order/first ComicInfo, cancellation cleanup, hydrate double checks/current-record precedence, and cover fallback/cancellation.

Kotlin-generated fixture execution is not claimed: these tests belong to the Android app/Robolectric suite; the brief supplies no standalone Kotlin fixture runner and the plan records the absent Android SDK. The requested test ports and runtime archive fixtures are used here.

## 4. Mappings, concurrency, deviations and public API

### Requested mappings

1. Security-scoped source access uses start/stop (stop only when start succeeded). Source filename and MIME type are queried before staging. Copy goes to cache/local-import-staging/UUID, cleaned by defer on every exit. The probe sees staged bytes but final URI/id. Existing equal bytes replace; different bytes choose first free `(2)`, `(3)`, etc. Direct children of Documents are probed in place. Only successful probes create/move into Documents. Copy/read failure gives nil with a Logger line.
2. In-memory records use absolute URL strings. Persistence writes owned filenames, hydration resolves against current Documents. Non-bare legacy values are preserved on read and subsequent write.
3. IDs hash the stored filename with the existing Java hash helper and unsigned hex.
4. Removal deletes only a direct app-owned copy, after row removal and before page/cover cache clears, best effort.
5. Probe uses existing codecs without modifying them. Blocking work runs in @concurrent functions; no dispatch queue. Existing validation/probe log message text and category are retained, and copy failure adds a dedicated message. Cancellation is rethrown, including checking task cancellation before fallback from a non-CancellationError.
6. XML DOM rules: namespace processing enabled; external entity resolution disabled; local names matched exactly; preorder traversal includes root and descendants; manifest lookup considers direct children only. Ordered text and CDATA concatenate to descendant textContent. Adjacent callbacks are semantically normalized by concatenation. Parse failure yields nil. First-text lookup skips trimmed empty elements, while returning the first nonempty value. EPUB2 meta ID blocks EPUB3 fallback when nonblank even if unmatched. Hrefs keep raw spaces/stray percent, decode valid percent bytes as UTF-8, remove fragments, normalize dot segments, and preserve plus signs.
7. Cover cache uses Application Support/imported-cover-cache, lazy mkdirs, monotonic nanoseconds, original extension/default and .tmp protocol, nonempty checks and existing moveReplacing. It removes only other valid covers when refresh succeeds; fallback preserves a valid old cover.
8. Two AsyncMutex instances retain the Kotlin cover mutation/hydration order and double checks. The record map is a Mutex-protected ordered literal-keyed map; reads stay synchronous. Map and item-flow publication serialize together. Hydration startup and DAO sequence is unchanged. Warmup tasks use the injected TaskScope, three permits and cover lock; equality/cover checks remain in their original order. Additional import-only locking protects the new copy filename transaction. No detached tasks. An internal active-warmup counter and `awaitCoverWarmups()` provide a test barrier even when no flow value changes; successful test paths drain it before temporary-folder cleanup.
9. Only the requested composition surface and the necessary three-call DAO protocol are public; details below.
10. All requested string constants, prefixes, folders, default extension and log category/text are retained.

### Boundary issue

`FeatureReaderComics/ComicAsyncSemaphore.swift:5` declares the existing semaphore internal; its initializer at line 12 and `withPermit` at line 43 are also internal. DataLocal cannot import them. No public equivalent exists in the allowed dependencies. The brief requires reusing this implementation and expressly allows only the disabled-test deletion in FeatureReaderComics. Permission was requested for exactly those three access modifiers, without a behavior change. Until that is authorized/applied, repository compilation is blocked; no duplicate semaphore or production `@testable import` workaround is used.

### Every public addition

- `LocalDocumentDataSource`, its two flow requirements and five methods: getImportedItems, import(url:), removeById(itemId:), getPageCount(item:), getDocumentUri(item:).
- `LocalDocumentHydrator` and hydrate().
- `LocalDocumentDao` and its exactly three async throwing methods. The concrete ImportedComicArchiveDao conformance is declared in DataLocal.
- `LocalDocumentRepository`, public convenience initializer, comicPages, both flows, getImportedItems, hydrate, import(url:), removeById, getPageCount, getDocumentUri.
- `ImportedItemDeletionOutcome` and its three cases.
- `ImportedItemDeletionService` and delete(item:).
- `DefaultImportedItemDeletionService`, initializer, delete(item:).

No helper, probe, XML type, format spec, constant, cover implementation, store or test initializer is public.

### Later slices

Line 33 consumes LocalDocumentDataSource and ImportedItemDeletionService/ImportedItemDeletionOutcome; the default service performs local removal then ReaderSessionStore.clearItem. LibraryItemActions remains outside this target and can compose downloads in AppCore.

Line 36 composition constructs LocalDocumentRepository with Documents, Caches and Application Support, its existing DAO, startup tasks, application TaskScope, restore callback, shared preview store and ReaderWorkCoordinator. It uses repository.comicPages as the local ArchiveComicPageSource, the data-source/hydrator protocols and asynchronous hydration. The app must enable the already-decided Files visibility for Documents at composition; no signing/app settings are changed here. Archive cache clear/trim remains the existing async throwing API.

No iOS-only framework/API was added: security-scoped URL access and contentType resource values are available on both deployment platforms. No simulator build is claimed.

### Questions retained from Kotlin

- A nonblank EPUB2 cover ID with no matching manifest entry prevents fallback to EPUB3 cover-image.
- Comic archive titles come from the filename even when ComicInfo has a title; ComicInfo title remains issueTitle.
- PDFs schedule a cover warmup despite the cover cache always returning nil for PDF.
- EPUB validation failure may fall back to a comic codec if the archive has image pages.

## 5. Commands and final output

Focused offline command:

```text
scripts/kit-test.sh --disable-automatic-resolution --jobs 2 --filter DataLocalTests
LocalDocumentRepository.swift:16:38: error: cannot find 'ComicAsyncSemaphore' in scope
  private let coverWarmupSemaphore = ComicAsyncSemaphore(permits: 3)
error: Build failed
error: fatalError
```

Exit **1**. The error occurs during DataLocal module emission. **No DataLocal tests executed; the 29 enabled Kotlin ports and 19 added test declarations are prepared, not verified.** Further type-check errors may surface once the visibility blocker is removed. No claim is made that the target builds without warnings. No full-suite run was started: it requires the same failing module and cannot reach tests until this is resolved. The known CoreCommon sandbox exception was therefore not reached.

The first invocation, `scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests`, was interrupted with exit 130 after heavy dependency compilation slowed the workspace, then restarted with two jobs. Both invocations disabled automatic resolution; no fetch was performed.

Warnings observed in the completed build attempt:

- ZIPFoundation manifest: deprecated `.watchOS(.v4)`.
- Existing DataGrimmoryTests: unnecessary `try` at GrimmoryMagicShelfRulesTest.swift:102 and :129, unnecessary `await` at GrimmoryJournalSyncSupportTest.swift:518.
- No UnRAR C++ warning was emitted. No DataLocal warning was emitted before module emission failed.

`xcrun swiftc -frontend -parse YabaiKit/Sources/DataLocal/*.swift YabaiKit/Tests/DataLocalTests/*.swift` exits 0 with no output (syntax only, not type checking). `git diff --check` passes with no output. Boundary check: only the new DataLocal source/tests, manifest additions, one disabled-test deletion and this report changed. The forbidden semaphore source remains unchanged.

## 6. Proposed IOS_PORT_PLAN.md update

Do not mark line 27 done until the semaphore access boundary is resolved and both required test runs finish. DataLocal implementation and test ports are prepared; archive engine behavior and all other target dependencies are unchanged. Plan/design-system files were not edited.

## Fix round 1

Findings **1, 2 and 4** are fixed. This section supersedes the earlier build-blocked status: the existing orchestrator edits were already present when this round began. The focused suite passes serially; the completed full serial run reports only the documented CoreCommon sandbox failure. Both default parallel runs stopped making progress and were interrupted before using the requested serial fallback.

### Finding 1 — removal racing a re-import

Added `FixRound1Tests.copyRemoveRace`, display name **`fix round 1: removal racing a reimport never leaves a row without its copy`**, before changing production code. It imports `Book.pdf`, drains warm-up, gates removal inside its DAO delete, starts an identical-byte re-import, and observes the owned inode with a bounded `Task.yield` loop before opening the deletion gate. There are no sleeps. On the original implementation the inode changed while deletion was gated, removal returned true, and re-import returned the original ID, but the row survived without its copy:

```text
FixRound1Tests.swift:102:5: Expectation failed: rowExists == fileExists
  rowExists → true
  fileExists → false
FixRound1Tests.swift:103:5: Expectation failed: !replacedWhileDeleting
```

The original run also threw when the test attempted to read the missing copy. After the fix the same test passes, checks row/file presence together, and checks the surviving bytes against the source.

`LocalDocumentRepository.removeById` now takes `importMutex` before `coverMutationMutex`, retaining both through row deletion, owned-copy deletion and cache clearing. Import already holds `importMutex` from filename selection through `store.upsert`; its order remains import lock then cover lock. Warm-up still takes only the semaphore and cover lock. The Kotlin removal step order and the rest of the import sequence are unchanged.

### Finding 2 — cancelled hydration and the DAO return boundary

Added both requested scenarios before changing production code:

- **`fix round 1: hydration cancelled during DAO read publishes nothing and schedules no warmup`** (`cancelledHydrate`): a continuation-gated DAO returns normally after its caller is cancelled. First failure: `FixRound1Tests.swift:122:29: Issue recorded`, followed by **`Expected CancellationError before publication`**.
- **`fix round 1: hydration cancelled during row mapping publishes nothing and schedules no warmup`** (`cancelledMapping`): the synchronous persisted-cover resolver cancels its current task after the DAO has returned. First failure: `FixRound1Tests.swift:138:29: Issue recorded`, followed by **`Expected CancellationError before publication`**.

Both originally also failed the checks at lines 195–198: hydration became true, the record and item flow were populated, and one warm-up attachment ran. Both now throw `CancellationError`, retain false hydration and empty records/flow, and schedule no warm-up; each then verifies that a fresh hydration succeeds and runs exactly one warm-up.

`LocalDocumentStore.hydrate` now calls `try Task.checkCancellation()` after the DAO read, mapping and filtering, immediately before publication. This matches the return boundary of Kotlin `LocalDocumentStore.kt:28–38`, before its record publication and hydration flag.

Applied the same check after the DAO insert and delete in `upsert` and `remove`: their Kotlin publication also follows `withContext(ioDispatcher)` (`LocalDocumentStore.kt:56–69`). Added two gated regression tests before the fix:

- **`fix round 1: upsert cancelled during DAO insert throws before publication`**: first failure at `FixRound1Tests.swift:159:29`, **`Expected CancellationError before publication`**; the original code also published the new record and item flow.
- **`fix round 1: remove cancelled during DAO delete throws before publication`**: first failure at `FixRound1Tests.swift:178:29`, **`Expected CancellationError before publication`**; the original code also removed the in-memory record and item flow.

Both now pass. The tests deliberately let the DAO mutation complete before returning: the check prevents publication, not the already-completed database mutation, matching Kotlin. All gates use continuations and return normally despite cancellation.

### Finding 4 — singleton assertions

Restored `single()` equivalents using `#require(count == 1)` on the captured list in `persisted pdf rows are hydrated as local items` and `persisted cover metadata survives repository restart`. The shared regeneration helper for `hydration regenerates zero byte persisted cover files` and `hydration ignores persisted temp cover files` now requires `items.count == 1` in its warm-up predicate (`singleOrNull()` equivalent), then explicitly requires singleton cardinality before the content assertions (`single()` equivalent). All existing ID, cover and DAO assertions remain. All four tests pass; no separate failure-first production regression is claimed for this assertion-strength finding.

### Finding 3 — accepted deviation

Text of an entity declared in a document's own internal DTD remains an accepted deviation on exotic input; the XML DOM was not changed.

### Files, Kotlin coverage and test accounting

Only these five files changed in this round:

- `YabaiKit/Sources/DataLocal/LocalDocumentRepository.swift`
- `YabaiKit/Sources/DataLocal/LocalDocumentStore.swift`
- `YabaiKit/Tests/DataLocalTests/ImportedComicArchiveRepositoryTest.swift`
- `YabaiKit/Tests/DataLocalTests/FixRound1Tests.swift` (new)
- `reviews/data-local-swift.md` (this appended section)

Compared the affected behavior with `LocalDocumentRepository.kt`, `LocalDocumentStore.kt` and `ImportedComicArchiveRepositoryTest.kt`; read the seven Kotlin implementation files and the existing test scope. No Kotlin files were changed. The other implementation files and test cases require no changes for the three authorized findings; `LibraryItemActions.kt` remains deferred to slice 33.

The Kotlin scope still contains **30 tests**: repository 18, writer 4, href 7 and archive title 1. **29 enabled ports**, **0 weakened**, **0 missing**, and **1 explicitly disabled** (`clear all trim clears copied zip archive cache`, because the Android content-URI copy cache does not exist on iOS). The existing 19 additions remain; this round adds **5** regression tests, for **54** test declarations reported by the runner, including the explicit skip. No additional tests were skipped. Android/Robolectric tests and Kotlin fixture generation were not run in this fix round. No iOS-only API was added and no simulator build was attempted.

### Commands and final output

Logs were captured under `/tmp/yabai-slice27-fix-round-1/`. Production files were unchanged for the first regression run:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests.FixRound1Tests --no-parallel
✘ Suite FixRound1Tests failed after 0.600 seconds with 19 issues.
✘ Test run with 5 tests in 1 suite failed after 0.600 seconds with 19 issues.
Note: Some test targets reported failures:
  - DataLocalTests (Swift Testing)
```

Exit **1**, `red.log`. After the fixes, the same command exited **0**, `green.log`:

```text
✔ Test "fix round 1: remove cancelled during DAO delete throws before publication" passed after 0.001 seconds.
✔ Suite FixRound1Tests passed after 4.745 seconds.
✔ Test run with 5 tests in 1 suite passed after 4.746 seconds.
```

Required focused command, with unbuffered output:

```text
NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests
```

Built, started the tests, then produced no completions or further output for over a minute. Interrupted with Ctrl-C (tool-reported exit **1**), `focused-parallel.log`. Its last lines were:

```text
◇ Test case passing 1 argument format → .PDF to "added: every local format maps its fallback title and readable item" started.
◇ Test case passing 1 argument format → .EPUB to "added: every local format maps its fallback title and readable item" started.
◇ Test "comic without author or issue details has no comic metadata" started.
```

Authorized serial fallback, exit **0**, `focused-serial.log`:

```text
NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests --no-parallel
✔ Test "comic archive title strips cbz and cbr suffixes case insensitively" passed after 0.001 seconds.
✔ Suite LocalDocumentComicWriterTest passed after 0.001 seconds.
✔ Test run with 54 tests in 7 suites passed after 3.111 seconds.
```

Required full command:

```text
NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution
```

Several targets passed, then progress stopped within DataLocal for over a minute. Interrupted with Ctrl-C (tool-reported exit **1**), `full-parallel.log`. Its last lines were:

```text
✔ Test "comic info writer is parsed" passed after 0.031 seconds.
✔ Test "added: EPUB and PDF detection accepts names or MIME types independently" passed after 0.031 seconds.
✔ Test "added: stable sorting uses root lowercase and Kotlin UTF16 order" passed after 0.031 seconds.
```

Authorized full serial fallback completed with exit **1**, `full-serial.log`, with **only the documented CoreCommon sandbox failure** at `LibraryPreferencesAdditionsTest.swift:66:5` (`startup.commit(...)` in `Added: startup batch applies changes in order and preserves unrelated values`). DataLocal passed in this run too: **54 tests in 7 suites**, 10.641 seconds. Final full-run lines:

```text
NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --no-parallel
✔ Test addedProgressUsesKotlinFloatAndStringEquality() passed after 0.001 seconds.
✔ Suite SourceContractsAddedTest passed after 0.144 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.170 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

`git diff --check`: exit **0**, no output. A before/after snapshot comparison verified that the other DataLocal files, reviewer's report, manifest and pre-existing FeatureReaderComics changes were untouched. The only build warning observed was the existing ZIPFoundation watchOS `.v4` deprecation. A read-only `ps` diagnostic was denied by the sandbox; no workaround was attempted. Default parallel execution remains unverified, not a passing result.

### Proposed IOS_PORT_PLAN.md update

Slice 27 fix round 1 is complete: findings 1, 2 and 4 fixed and regression-tested; finding 3 accepted as the internal-DTD deviation. All 29 enabled Kotlin ports are now faithful, with the existing one platform skip and five new regressions. Focused serial validation passes; full serial validation completes with only the known CoreCommon sandbox failure. Both default parallel attempts stalled, so their successful completion remains for the reviewing environment. Ready for the reviewer's acceptance decision; do not describe the default parallel suite as passing. The plan and design system were not edited.
