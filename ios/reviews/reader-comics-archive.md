# Slice 25 review — local comic archive engine

Changes requested: four reproduced findings. No implementation or existing test was edited. Paths below are relative to `ios/`; Kotlin paths start with `../`.

## Findings

### 1. P2 — The RAR header probe decompresses the whole solid archive before a direct read or cache hit

- **Swift:** `YabaiKit/Sources/FeatureReaderComics/ComicArchiveCodecs.swift:79`; `ComicRarBridge.swift:10`, `:31–38`.
- **Kotlin:** `../app/src/main/java/com/example/unifiedreader/ComicArchiveCodecs.kt:148–165`, `:227–242`.
- **Native evidence:** `YabaiKit/.build/checkouts/Unrar.swift/Sources/Cunrar/dll.cpp:350–369`, `:399–402`: `RAR_SKIP` only seeks when opened for listing or when the archive is not solid. In extraction mode on a solid archive it calls `ExtractCurrentFile`.

`readEntryBytes` always evaluates the complete `rarHeaders` array before inspecting the requested header. That helper opens in extraction mode and processes every entry with `RAR_SKIP`. Consequently even the non-solid first file and an already-extracted cache hit first decompress the solid archive. On the first solid read this also precedes the intended extraction pass. The cache-hit test in the submission proves the returned bytes came from the cache, but does not detect this preceding decompression.

**Input and results, run:** Copy the supplied 464-byte fixture and flip byte 455 in the final file's compressed payload, leaving every header intact. Ask for `file1.txt`. Junrar 7.5.5, using the Kotlin direct-extraction sequence, returns six bytes, `file1\n`. Swift lists all nine filenames successfully but returns **nil** for `file1.txt`, because the probe encounters the damaged later payload first.

A second scratch test first populated the solid cache, then damaged the same payload while preserving file size and modification time. The extraction key, `.complete` marker and cached `file9.txt` remained valid. Kotlin's marker branch returns the cached `file9\n` without extraction; Swift returned **nil** before reaching that branch. The marker-branch expectation was checked against Kotlin source; the intact-first-file comparison also executed the installed junrar 7.5.5 JAR.

Avoid processing unrelated compressed payloads before the direct-read/cache-hit decision. Preserve the required one-pass C extraction path, but ensure header inspection does not defeat it. This matters for ordinary large solid comics even without corruption: every page-byte miss currently repeats whole-archive decompression. No large-archive timing benchmark was run.

### 2. P2 — Concurrent UnRAR operations share an unprotected process-wide error state

- **Swift:** `YabaiKit/Sources/FeatureReaderComics/ComicArchiveCodecs.swift:65–87`, `:102–113`; `ComicRarBridge.swift:8–18`, `:31–38`.
- **Kotlin:** `../app/src/main/java/com/example/unifiedreader/ComicArchiveCodecs.kt:129–181` uses separate junrar `Archive` instances; `:227–246` protects the extraction cache.
- **Native evidence:** `YabaiKit/.build/checkouts/Unrar.swift/Sources/Cunrar/global.hpp:10` declares global `ErrHandler`; `dll.cpp:37` resets it on open, and `:340`, `:441` use it to return header/process errors. It is not thread-local.

The `@concurrent` listing, header scan and direct extraction can overlap. Only the solid cache body takes the per-root lock; native work before that lock and all listings remain concurrent, including for the same cache root. Separate archive handles therefore do not isolate errors in this bundled library.

**Input and results, run:** Two tasks on one codec/cache root: 300 reads of the fixture copy with byte 455 damaged, alongside 300 listings of the untouched fixture. The healthy listing should always contain the original nine entries. In the final isolated scratch run, Swift returned a different listing **54/300** times. Earlier runs reproduced **57/300** and **58/300**. A Java/junrar 7.5.5 oracle running 300 damaged-archive extractions alongside 300 healthy listings had **0** healthy-listing failures. The same Swift stress also caused the submission's otherwise-passing RAR tests to fail when run with the whole target.

Provide process-wide exclusion for native archive sessions, covering both the wrapper and direct C calls, with a consistent order relative to the extraction-cache lock. A per-directory cache lock alone cannot protect this global library state. The proof covers error contamination; it does not claim a reproduced crash.

### 3. P2 — Duplicate ZIP names return the first version instead of ZipFile's last version

- **Swift:** `YabaiKit/Sources/FeatureReaderComics/ComicArchiveCodecs.swift:45–46`.
- **Kotlin:** `../app/src/main/java/com/example/unifiedreader/ComicArchiveCodecs.kt:103–108`.

**Input and results, run:** A ZIP with two central-directory entries named `page1.png`, containing `old page` and then `new page`. The scratch test created it with the installed Readium library and read the same file with Java `ZipFile.getEntry`/`getInputStream`, the APIs Kotlin uses. Java returned **`new page`**; Swift returned **`old page`** because it uses `first(where:)`.

Duplicate names are legal in ZIP and can occur in an updated/repacked archive. Preserve central-directory listing order, but make exact-name lookup select the same entry as Java. Both the Swift comparison and Java oracle executed; the Android wrapper itself was not run.

### 4. P3 — Invalid UTF-8 ZIP names are silently replaced by empty names

- **Swift:** `YabaiKit/Sources/FeatureReaderComics/ComicArchiveCodecs.swift:34–37`, `:44–45`.
- **Kotlin:** `../app/src/main/java/com/example/unifiedreader/ComicArchiveCodecs.kt:78–90`, `:103–112`.
- **Library evidence:** `YabaiKit/.build/checkouts/ZIPFoundation/Sources/ZIPFoundation/Entry.swift:127–128` returns `""` when decoding fails. Passing `pathEncoding: .utf8` does not validate names.

**Input and results, run:** A ZIP containing `page1.png` and the legacy CP437 filename bytes `caf\x82.png`, with the UTF-8 flag cleared in both local and central headers. This represents an ordinary legacy-encoded name, not a normalization edge case. Java `ZipFile` throws `ZipException` while opening it, so Kotlin returns **`[]` / nil**. Swift lists **`["page1.png", ""]`** and successfully returns `page1.png`'s bytes from the same archive.

Preserve the UTF-8 decoding failure instead of converting it into an empty filename/partially accepted archive. The scratch test executed Java and Swift against the same file. This is separate from the accepted choice to require UTF-8 even when the flag is absent.

## Test fidelity

All four supplied Kotlin test files were compared, including cases, assertions, fake data and disabled-test names.

| Kotlin test file | Kotlin tests | Faithful | Required adaptation | Disabled as instructed | Weakened | Missing |
|---|---:|---:|---:|---:|---:|---:|
| `LocalComicPageLoaderTest.kt` | 8 | 8 | 0 | 0 | 0 | 0 |
| `ComicArchiveSupportTest.kt` | 12 | 4 | 0 | 8 | 0 | 0 |
| `RarComicArchiveCodecSolidTest.kt` | 2 | 1 | 1 | 0 | 0 | 0 |
| `DownloadedRemoteComicEntryCacheCoordinatorTest.kt` | 2 | 2 | 0 | 0 | 0 | 0 |
| **Total** | **24** | **15** | **1** | **8** | **0** | **0** |

The eight named exclusions have the brief's reasons: three content-URI ZIP tests and three signature/TTL refresh tests (mapping 2), archive-title stripping (line 27), and the progress-summary helper (AppCore). The adapted RAR test retains its name and documents the junrar/UnRAR distinction; it checks later solid flags and extraction through the cache. The fixture is byte-identical to the repository original (SHA-256 `b158d4b0e3506f04fcaff18db9b369b573fd54f313062c7b8c622cb33b9c5da4`).

The submission adds 22 test declarations. The target registers 283 tests in 40 suites, including ten disabled declarations: the eight above and two pre-existing exclusions. No new permanent tests were added during review.

Nine temporary scratch tests were run and deleted. Five failed, supporting the four findings (finding 1 has two reproductions); four passed:

- An extraction closure that writes partially and throws leaves no `.complete`, and the next attempt recreates the directory successfully.
- The actual C extraction of the damaged RAR likewise leaves no marker; restoring the payload allows a successful retry.
- `clear(itemId:)` and `clearAll` allow an inline visible read to finish while preventing its bytes/metadata/bitmap from repopulating the caches.
- A valid PNG in the persistent preview store is rejected as a stored preview and regenerated as JPEG from the archive.

## Other reviewed behavior and scope

Compared all of `LocalComicPageLoader.kt`, `ArchiveComicPageSource.kt`, `LocalComicPageSource.kt`, the included codec/cache declarations in `ComicArchiveCodecs.kt`, both downloaded-entry-cache files, and `../source/core/src/main/java/com/example/unifiedreader/DownloadedRemoteComicCacheInvalidationDispatcher.kt`. Compared only the requested record/comparator/image-filter declarations in `LocalDocumentSupport.kt` and the signature constant in `ContentArchiveSignature.kt`. Read `DownloadedRemoteComicPageSource.kt` for the provider integration context. The content-URI copy cache, database/import mappings, title helpers and later downloaded-source implementation remain outside this slice as instructed.

No additional discrepancy was established in these checks:

- Shared-request cancellation versus caller cancellation, live-caller fallback results, visible preemption, inline visible ownership, scope cancellation, same-key/generation sharing and identity-checked removal. The submission's tests exercised these paths. The branch awaiting an existing Visible byte request remains unreachable because visible reads are not registered, as in Kotlin.
- Load ordering, invalid stored-preview rejection, JPEG validation, archive-byte fallback, preview version updates, all key formats and the unsigned Java `previewWindowKey` hash. Byte-cache writes double-check generation under the request lock. Decoded caches and persistent-preview reads retain Kotlin's weaker checks; these were not reported as new bugs.
- Per-item/all clear and both trims, retention prefixes/suffixes, metadata retention on drop trim, preview-job replacement and shared-read lifetime, preview-worker priority ordering and `prefetchAround` target calculation.
- Record fields/defaults, file/unknown cache identity, natural sorting and image-entry filtering on the supplied ordinary names; source failure strings, page identities, known-record-only metadata, default observations, and loader/ZIP/RAR clear order.
- Coordinator retry after invalidation and non-empty cache hits; dispatcher listener order, reentrant registration, no replay and bounded per-observer streams under the accepted mapping.
- Native handle closure and callback retain/release paths by inspection; `RHDF_SOLID`/`RHDF_DIRECTORY` use; the cache marker, keep-two eviction, mtime/key invalidation and root-lock use. The per-root cache lock itself has no recursive acquisition in the reviewed calls. The new Mutex paths cancel tasks/yield/resume after releasing their locks. This is a call-path review, not a proof over all schedules.
- ZIP ordinary directory exclusion/order, UTF-8 round trip, missing/corrupt/non-file fallbacks, and the explicit CRC comparison required by the brief. The accepted CRC policy was not reopened.

`Package.swift` changes only the permitted test dependencies/resources. The tracked remote-source diff only widens visibility of the three reused helpers; their implementations are unchanged. No new target/dependency/signing change was found.

## Validation and limits

Every SwiftPM run used `--disable-automatic-resolution`; nothing was fetched. Java oracles used installed JDK 21, junrar 7.5.5 and SLF4J from the existing dependency cache, with temporary source/data removed by the scratch tests. These are direct library oracles, not an Android/Gradle or Robolectric run.

Baseline command:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test run with 283 tests in 40 suites passed after 2.710 seconds.
```

Full-target scratch run, including the ZIP cases and RAR concurrency stress:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✘ Test run with 289 tests in 41 suites failed after 2.856 seconds with 18 issues.
```

That count includes collateral failures of existing RAR tests from finding 2. The final isolated run serialized the scratch tests except for the explicit two-task stress, and executed both Java oracles:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter ReviewScratchTests
✘ Test run with 9 tests in 1 suite failed after 5.164 seconds with 6 issues.
Note: Some test targets reported failures:
  - FeatureReaderComicsTests (Swift Testing)
```

An intermediate scratch version had a test-only `.first` compile error, corrected before the evidence runs. An initial native-corruption probe failed during `rarHeaders`, revealing the extra decompression; the final extraction-marker test invokes the C extraction path directly and passes.

After deleting the scratch source, the required focused command passed again (exit 0):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test "every file of a solid archive reads, not only the first" passed after 0.431 seconds.
✔ Test "the fixture's later files cannot be read from a fresh archive" passed after 0.432 seconds.
✔ Suite RarComicArchiveCodecSolidTest passed after 0.433 seconds.
✔ Test run with 283 tests in 40 suites passed after 0.433 seconds.
```

`git diff --check` passed with no output. Status inspection shows only this review added to the original uncommitted file set, with no scratch test remaining.

Full offline kit run after scratch removal (exit 1 only for the documented sandbox exception):

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.028 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.029 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The failure is `LibraryPreferencesAdditionsTest.swift:66`, startup batch `commit`, matching the documented `UserDefaults.synchronize()` sandbox limitation. All other test targets passed. No warning from FeatureReaderComics or its tests appeared in the clean validation; the emitted dependency warning is ZIPFoundation's deprecated `.watchOS(.v4)` manifest declaration. The Java-only scratch oracles also emitted SLF4J's missing-logger notice, which does not affect their assertions.

Logs: `/tmp/slice25-review-baseline.log`, `/tmp/slice25-review-scratch4.log`, `/tmp/slice25-review-isolated-final.log`, `/tmp/slice25-review-final-focused.log`, `/tmp/slice25-review-full.log`.

Not checked: iOS/simulator execution, large-archive memory/latency on a phone, encrypted/multipart/RAR5 fixtures, unusual ZIP directory attributes, every possible native error/cancellation interleaving, or full Kotlin module execution. The previously reviewed foundations were read only along relevant call paths. No unsupported conclusion is drawn from those untested areas.

## Review changes and proposed plan status

Only `reviews/reader-comics-archive.md` is retained from this review. Temporary tests and their generated Java/archive files were removed. The submitted implementation, tests, fixture, package declaration and coder report are unchanged; no commit, branch, push, signing, Android, design-system or plan edit was made.

`../IOS_PORT_PLAN.md` should say: **slice 25 reviewed; fixes required for the RAR header probe/native concurrency and ZIP lookup/name-validation findings before acceptance**. Keep the approved library/provider mappings and deferred line 27/36 responsibilities. The implementation and supplied tests exist; it should no longer be described as waiting at the library gate. This review does not mark the slice complete.
