# Slice 27 review — DataLocal

Not ready for acceptance: three reproduced implementation defects and four weakened Kotlin test ports. The existing suite builds after the orchestrator's two edits and passes when run serially. No production code or existing tests were changed in this review.

Paths below are relative to `ios/`, except Kotlin paths, which start at `../app/src/`.

## Findings

### 1. P1 — Concurrent removal can delete the copy just installed by a successful re-import

**Swift:** `YabaiKit/Sources/DataLocal/LocalDocumentImportCopy.swift:55–65`, `LocalDocumentRepository.swift:72–85,93–99`.

**Kotlin:** `../app/src/main/java/com/example/unifiedreader/LocalDocumentRepository.kt:83–116`. The relevant approved adaptations are mappings 1 and 4: installation of an app-owned copy, and deletion of that copy after row removal.

`probeLocalDocumentCopy` installs the destination before `import` takes `coverMutationMutex`. Removal takes that mutex but never takes `importMutex`. Therefore the file installation and the row persistence can be separated by removal of that same file.

**Reproduced input/interleaving:**

1. Import an ordinary `Book.pdf`, then drain its cover warm-up.
2. Start removal and gate its DAO deletion, after it has taken `coverMutationMutex`.
3. Re-import the same external file with identical bytes. Observe the owned file's inode change, proving that the staged replacement has been installed. The importer is now unable to enter the cover/persistence critical section.
4. Release deletion. Removal deletes the row and the newly installed copy, then releases the mutex. Import proceeds to insert the row and returns a non-nil item with the original ID.

**Swift result:** removal returns `true`; re-import returns an item; its database row exists; `Documents/Book.pdf` does **not** exist. The library displays an unreadable document.

**Kotlin / required mapped result:** Kotlin's removal of a file-URI import releases permission but does not unlink the source file; the corresponding row re-insertion does not lose its bytes. Under the approved iOS copy/deletion rules, a completed re-import must still have its owned copy. File installation and deletion need common exclusion with the persistence transaction; serializing imports alone does not provide it.

**Evidence:** ran `ReviewScratchTests.copyRemoveRace` twice against the unchanged implementation. Both runs failed only the final file-existence assertion; both DAO/result assertions and the inode replacement observation passed. The test used continuation gates and a bounded inode-observation loop with `Task.yield`, without sleeps. Kotlin's file-retention result was established by reading the cited code, not by running Android.

### 2. P2 — Cancelled hydration publishes records and permanently marks the repository hydrated

**Swift:** `YabaiKit/Sources/DataLocal/LocalDocumentStore.swift:36–48`; caller `LocalDocumentRepository.swift:61–66`.

**Kotlin:** `../app/src/main/java/com/example/unifiedreader/LocalDocumentStore.kt:26–46`; caller `LocalDocumentRepository.kt:74–79`.

The Swift store has no cancellation check between the read/mapping phase and publication. `@concurrent` does not provide Kotlin's `withContext(ioDispatcher)` cancellation boundary. GRDB cancellation also cannot cover the mapping that runs after its read returns.

**Reproduced inputs:** a single normal persisted PDF row, in two scenarios:

- Cancel repository hydration while a gated DAO read is in progress, then let that read return normally.
- Let the DAO return first, and cancel the current hydration task from the synchronous cover-URI resolver during row mapping. This isolates the failure from DAO cancellation behavior.

**Swift result in both cases:** hydration returns successfully, the row is published, and `isHydratedFlow.value` becomes `true`. A subsequent repository hydration takes the early return. The first scenario also proceeds to schedule cover warm-up.

**Kotlin result:** with a normal Main/default caller and the IO dispatcher, cancellation during the `withContext` read/mapping phase throws on return to the caller, before `publishRecords` and `hydrationState.value = true`. The second reproduction shows why relying only on an async DAO is insufficient here.

**Evidence:** ran `ReviewScratchTests.cancelledHydrate` and `cancelledMapping`; each failed all three expectations: cancellation thrown, hydrated state still false, and no records published. Kotlin's cancellation boundary was inspected in source; the Android coroutine test suite was not run.

### 3. P2 — The XML DOM silently drops declared internal entity text

**Swift:** `YabaiKit/Sources/DataLocal/LocalDocumentArchiveParsing.swift:90–112`, especially the text/CDATA-only delegate at lines 102–105.

**Kotlin:** `../app/src/main/java/com/example/unifiedreader/LocalDocumentArchiveParsing.kt:99–107,120–128`.

The parser handles predefined escapes and CDATA, but does not preserve the text of an entity declared in the document's internal DTD subset. This is distinct from fetching external entities: the example is self-contained and requires no external access.

**Input:** a namespace-qualified OPF with this declaration and description:

```xml
<!DOCTYPE package [<!ENTITY publisher "Small Press">]>
<!-- inside the package's dc metadata -->
<dc:description>&lt;p&gt;&publisher;<![CDATA[ & more]]>&lt;/p&gt;</dc:description>
```

**Kotlin / javax DOM result:** `<p>Small Press & more</p>`.

**Swift result:** `<p> & more</p>`. Parsing reports success, so the shortened description is imported and persisted. The same DOM is used for ComicInfo text fields and EPUB titles/authors.

**Evidence:** ran `ReviewScratchTests.xml`; only the internal-entity text assertion failed. Namespace prefixes, `A &amp; B`, an escaped ampersand in a cover href, CDATA, undefined-entity rejection, multiple-root rejection and mismatched-tag rejection passed. Also ran a Java 21 scratch program with exactly the Kotlin `DocumentBuilderFactory` setup, namespace awareness, `normalize()` and `getTextContent().trim()`; it printed:

```text
title=A & B
description=<p>Small Press & more</p>
```

### 4. P3 — Four test ports drop the assertion that hydration publishes exactly one item

**Kotlin:** `../app/src/test/java/com/example/unifiedreader/ImportedComicArchiveRepositoryTest.kt:302,539,683,694,736,743` uses `single()` or `singleOrNull()`.

**Swift:** `YabaiKit/Tests/DataLocalTests/ImportedComicArchiveRepositoryTest.swift:76,149,193` uses `.first`; line 193 is shared by the zero-byte and temporary-cover tests.

Affected tests:

- `persisted pdf rows are hydrated as local items`
- `persisted cover metadata survives repository restart`
- `hydration regenerates zero byte persisted cover files`
- `hydration ignores persisted temp cover files`

**Input:** a published list containing the expected item followed by another item (the scratch probe used two copies of the expected item, with a real nonempty cover file).

**Kotlin result:** the singleton check rejects the list; the warm-up predicate does not accept it.

**Swift result:** the first-item ID/cover checks and the shared warm-up predicate accept it. These tests no longer detect an extra published item. Restore the cardinality assertions alongside the existing content checks.

**Evidence:** source comparison plus the passing `ReviewScratchTests.singletonAssertions` probe, which demonstrated that all the replacement first-item predicates accept a two-item list. This was an assertion-strength probe, not a claim that the current store actually duplicates records.

## Kotlin tests accounted for

“Faithful” here includes the explicitly approved URL/copy/storage adaptations and platform equivalents for ZIP/image fixtures.

| Kotlin tests in scope | Total | Faithful enabled | Weakened enabled | Explicitly disabled | Missing |
|---|---:|---:|---:|---:|---:|
| `ImportedComicArchiveRepositoryTest.kt` | 18 | 13 | 4 | 1 | 0 |
| `LocalDocumentComicWriterTest.kt` | 4 | 4 | 0 | 0 | 0 |
| `EpubHrefResolutionTest.kt` | 7 | 7 | 0 | 0 | 0 |
| `ComicArchiveSupportTest.kt`: archive-title test only | 1 | 1 | 0 | 0 | 0 |
| **Total** | **30** | **25** | **4** | **1** | **0** |

All 30 display names are retained. The archive-title test has its original three inputs/assertions and is enabled in DataLocal; the only deletion in `FeatureReaderComicsTests` is its previous disabled placeholder.

`clear all trim clears copied zip archive cache` is disabled by name with the requested explanation: the Android content-URI copy cache does not exist on iOS (slice 25 mapping 2). That exclusion is correct.

There are 19 added test declarations, for 49 total declarations; one added test has four format arguments. The runner reports 49 tests, including the explicit skip, so this is not 49 enabled Kotlin parity tests. Re-import tests correctly edit the app-owned file under the accepted mapping. Existing tests use fake DAO persistence, real ZIP fixtures, generated JPEG/PNG bytes and flow gates. No Kotlin-generated fixture execution is claimed.

## Other checks and scope

Read all seven requested Kotlin implementation files, their Swift counterparts, all DataLocal test files, the three full Kotlin test files and the requested archive-title case, the manifest diff, the removed test, the coder's report, the slice 25 deferral list, the app split and the relevant dated decisions. `LibraryItemActions.kt` remains correctly outside this slice. Previously reviewed support types were read only to follow calls.

Apart from the findings above:

- Import preserves the existing timestamp, clears comic page state and the persistent preview store on re-import, attaches with `forceRefresh: true`, persists before the callback, then schedules a warm-up only for a nil cover. A scratch ordering test observed `attach:true:empty`, `persist`, `callback`, and verified the old preview bytes were gone.
- Hydration has both repository-level hydrated checks; persisted/current merging favors current records. Warm-up takes the semaphore before the cover mutex and retains the record, existing-cover, unchanged-cover and unchanged-record checks. Removal uses that same cover mutex; the existing gated warm-up/removal test passes. No new nested acquisition of the same AsyncMutex or direct task cancellation/continuation resumption under a DataLocal Mutex was found. The parallel-run limitation below prevents a blanket deadlock-free claim.
- The ordinary copy paths, ID hashing over the relative filename, relative persistence and resolution after relocation, invalid legacy URI preservation, and owned-file deletion follow the agreed mappings. The staging defer covers failure/cancellation/early returns. Start/stop security-scoped access is syntactically balanced, with stop conditional on a successful start. An extra scratch test confirmed that a rejected same-name import preserves the existing copy and leaves staging empty.
- Probe ordering is EPUB, PDF, then codecs with stable filename priority; comic page filtering/natural sorting and first ComicInfo selection are retained. Non-cancellation codec errors fall through and explicit cancellation errors are rethrown. The EPUB/PDF validation and no-pages nil paths are present.
- XML local-name traversal, mixed descendant text, blank trimming, EPUB2-before-EPUB3 cover selection and href normalization otherwise agree on the inspected inputs. All seven href test cases, including their multiple assertions, are retained.
- Cover names, `.tmp` handling, nonempty checks, old-valid-cover cleanup and fallback scanning match the Kotlin paths inspected. The existing tests exercise refresh, unreadable refreshed cover fallback, restart, empty/temp covers and cancellation.
- Entity/item mapping, format fallback and writer splitting retain the specified fields and branches. Published sorting is stable, uses the shared root lowercase and UTF-16 helpers, and publishes the sorted list.
- `Package.swift` adds only the requested product/target/test target and allowed existing ZIP product. The semaphore diff is exactly the three public access changes described by the orchestrator. The qualified `CoreModel.caseInsensitiveCompare` call resolves the stated name clash. No dependency, signing or architecture deviation was found in these changes.

## Commands and outcomes

All SwiftPM invocations used `scripts/kit-test.sh` and `--disable-automatic-resolution`. No dependency fetch was requested. No bare `swift test` was used.

1. `scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests`: built and started tests, then stopped making observable progress; interrupted with exit 130. Retried with `NSUnbufferedIO=YES` and a PTY; it again remained at started tests without completions and was interrupted. The parallel repository-suite subset behaved similarly. These are unresolved execution observations, not an attributed implementation finding. Parallel subsets containing the writer/href tests (12), PDF/startup tests (4) and EPUB import tests (2) completed successfully.
2. `NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests.ReviewScratchTests --no-parallel`: final scratch run exited 1, with four failing tests proving findings 1–3 and three passing probes (singleton assertion strength, rejected collision, re-import ordering):

   ```text
   ✔ Test "review: reimport clears previews before force refresh and persistence before callback" passed after 0.009 seconds.
   ✘ Suite ReviewScratchTests failed after 0.315 seconds with 8 issues.
   ✘ Test run with 7 tests in 1 suite failed after 0.315 seconds with 8 issues.
   Note: Some test targets reported failures:
     - DataLocalTests (Swift Testing)
   ```

   An intermediate scratch-only compile error from storing a noncopyable `Mutex` in a struct was corrected before this run. It is not a defect in the reviewed code.
3. `/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home/bin/java YabaiKit/Tests/DataLocalTests/ReviewXmlOracle.java`: exit 0; exact output appears in finding 3. The Java file was then deleted.
4. After deleting `ReviewScratchTests.swift`, `NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests --no-parallel`: **exit 0**. Final lines:

   ```text
   ✔ Test "comic without author or issue details has no comic metadata" passed after 0.001 seconds.
   ◇ Test "comic archive title strips cbz and cbr suffixes case insensitively" started.
   ✔ Test "comic archive title strips cbz and cbr suffixes case insensitively" passed after 0.001 seconds.
   ✔ Suite LocalDocumentComicWriterTest passed after 0.001 seconds.
   ✔ Test run with 49 tests in 6 suites passed after 0.894 seconds.
   ```

5. `git diff --check`: exit 0, no output. Scratch-file search: no retained `Review*` files in `DataLocalTests`.

Observed warning: ZIPFoundation's manifest uses deprecated watchOS `.v4`. No DataLocal warning was emitted. No UnRAR warning was emitted in these incremental builds.

## Not checked / limits

- Did not run the Android/Robolectric suite or regenerate Kotlin fixtures. Java DOM was executed directly for the XML finding; the Kotlin cancellation and file-lifecycle comparisons were source-based.
- Did not run the complete package test suite or build for the iOS simulator. The original focused suite passed serially; the required default parallel invocation did not complete here. The reported outside-sandbox pass was supplied by the user, not independently reproduced in that mode.
- Did not exercise a real document picker, successful security-scoped grant, iCloud file provider, device relocation or Files-app visibility. Local file URLs and temporary-folder relocation were tested.
- Did not inject real disk-full failures, test permission-revocation failures on-device, re-audit the archive codecs/GRDB/shared primitives, or hunt for exotic Unicode inputs. The copy/removal race used a gated DAO; the XML oracle used desktop Java's namespace-aware DOM.

## Files changed and plan handoff

The only retained review change is **`ios/reviews/data-local.md`**. Both temporary scratch files were deleted. The implementation, existing tests, coder report, Android tree, plan, design system, signing settings and Git history were left unchanged.

`../IOS_PORT_PLAN.md` should say: **slice 27 reviewed; keep pending fixes for copy/removal coordination, hydration cancellation and internal XML entity text, plus restoration of four singleton assertions. The build boundary is resolved and focused serial validation passes; default parallel validation remains to be reproduced after fixes.** Do not mark the slice done from the existing 49-test result alone. The plan was not edited.
