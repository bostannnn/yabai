# CoreModel fixtures — Swift-side implementation

Implemented 27 per-file fixture tests mapping all 144 function keys emitted by
`../core/model/src/test/kotlin/com/example/unifiedreader/core/model/IosFixtureWriterTest.kt`.
No fixture JSON was created. No production Swift, Kotlin, signing, or outside-ios repository file was changed.

## Files created or changed

- Changed `YabaiKit/Package.swift`: `.copy("Fixtures")` on `CoreModelTests`.
- Added `YabaiKit/Tests/CoreModelTests/Fixtures/README.md`: exact repository-root Gradle command, generated-only rule, and skip semantics.
- Added `FixtureSupport.swift`: ordered JSON parser, literal string comparison, numeric comparison without converting integers to Double, tagged enum/collection adapters, resource loading, complete function inventory validation, whole-output comparisons and exception-name translation. Diagnostics include file/function/case and both complete outputs.
- Added `FixtureModelAdapters.swift`: explicit test-only decoding/encoding for 33 record types. Fields were checked against the Kotlin constructors. Null fields are retained; record fields are encoded alphabetically after `type`, matching the writer. Maps retain entry sequence, including nested maps; sets retain iteration sequence.
- Added the 27 `<Name>FixtureTest.swift` files listed below. Each has `.enabled(if: fixtureExists("<Name>"))`. Missing files disable their test; malformed present files, empty case lists, missing/unknown function keys and mismatches fail.
- Added `FixtureSupportTest.swift`: four infrastructure tests for ordered/literal JSON and Int64 precision, tagged/null/map/range adapters, unknown function rejection (including a canonically equivalent spelling), and isolated timezone execution. These are infrastructure inputs, not invented Kotlin oracle cases; no JSON resource files are used or written by them.
- Changed `ReviewFindingsTest.swift`: strengthened the three finding-4 tests. Typed map/set assertions reject the former Dictionary/Set API at compile time. Full enum permutations, nested rating sequences and a non-sorted 64-key permutation exercise insertion, duplicates, replacement, deletion and reinsertion; values are checked alongside keys.
- Added this report. Temporary calendar probe test was deleted.

## Kotlin coverage and mappings

Every file below corresponds to its Kotlin source basename. All keys map to the same-named Swift
function/property except the explicit signature adaptations described after the table. **Unmapped keys: none.**

| Fixture file | Function keys mapped |
|---|---|
| `ComicVolumeNames.json` | `comicVolumeNumber`, `comicVolumeLabel`, `isGeneratedComicVolumeTitle`, `ComicMetadata.volumeNumber`, `ComicMetadata.ownIssueTitle` |
| `Hashing.json` | `String.sha256Hex`, `ByteArray.sha256`, `ByteArray.toLowerHex` |
| `ItemMetadata.json` | `BookMetadata.primaryAuthor`, `BookMetadata.normalizedAuthors`, `ReadableItem.facetMetadata`, `Iterable.aggregateFacetMetadata` |
| `DomainModels.json` | `ReadableItem.libraryPrimaryText`, `ReadableItem.librarySecondaryText`, `ReadableItem.libraryDisplayLabel`, `ReadableItem.isKavitaSeriesContainer`, `ReadableItem.isStumpSeriesContainer`, `ReadableItem.supportsManualReadStatusAction`, `ReadableItem.kavitaSeriesGroupKey`, `ReadableItem.stumpSeriesGroupKey`, `ReadableItem.comicSeriesPreferenceKey`, `ReadableItem.kavitaCatalogSeriesKey`, `ReadableItem.belongsToKavitaSeries`, `ReadableItem.belongsToStumpSeries`, `SourceType.remoteLibraryId`, `SourceType.remoteItemId`, `remoteItemSourceType`, `kavitaSeriesContainerId`, `stumpSeriesContainerId`, `buildKavitaSeriesContainer`, `buildStumpSeriesContainer` |
| `LibraryAlphabetRail.json` | `assembleLibraryAlphabetSections` |
| `LibraryBrowse.json` | `ReadableItem.libraryBrowseValues`, `LibraryReadingStatus.libraryBrowseLabel` |
| `LibraryFilterPanels.json` | `LibraryFilterPanel.group`, `availableLibraryFilterPanels`, `defaultVisibleLibraryFilterPanels`, `resolveLibraryFilterPanels` |
| `LibraryPlaceCountries.json` | `libraryPlaceCountry` |
| `LibraryTagKinds.json` | `libraryTagGuess`, `libraryPlaceRegionGuess`, `libraryEraSlot`, `libraryEraPile` |
| `LibraryRootFacets.json` | `ReadableItem.libraryRootFacetEntries` |
| `PublishedYear.json` | `publishedYearOf`, `isPlausiblePublishedYear` |
| `ReadableFormatSupport.json` | `FormatType.isBookReaderFormat`, `FormatType.isComicReaderFormat`, `BookReaderFormats`, `ComicReaderFormats`, `AppReadableFormats`, `String?.toReadableFormatTypeOrNull`, `readableFormatFromTypeOrExtension` |
| `ServerTimestamps.json` | `String?.toServerEpochMillisOrNull` |
| `ShortDayLabel.json` | `shortDayLabel(LocalDate,LocalDate)`, `shortDayLabel(Long,Long,ZoneId)` |
| `SourceTypeSupport.json` | `SourceType.displayName`, `ReadableItem.printedPageCount` |
| `LibrarySeriesRoots.json` | `deriveKavitaSeriesGrouping`, `deriveStumpSeriesGrouping`, `deriveGridRootsWithMembers` |
| `RemoteDownloadActionItems.json` | `resolveRemoteDownloadActionItems` |
| `RemoteDownloadRequestScope.json` | `trackedRemoteDownloadItemIds` |
| `LibraryPageFilter.json` | `libraryPageBarIndex`, `LibraryPageRange.contains`, `LibraryPageRange.matches`, `ReadableItem.libraryPageCount`, `buildLibraryPageHistogram`, `LibraryPageHistogram.hasKnownLengths`, `LibraryPageStops` |
| `LibrarySearchMatches.json` | `librarySearchSnippet`, `librarySearchTagSuggestions` |
| `LibraryTagSorting.json` | `libraryTagKey`, `LibraryTagSorting.kindOf`, `LibraryTagSorting.regionOfTag`, `LibraryTagSorting.regionOfLocation`, `LibraryTagSorting.choiceOf`, `LibraryTagSorting.with`, `LibraryTagSorting.hasPlacesOrTimes`, `LibraryTagEntry.isNew`, `LibraryTagEntry.shownAs`, `LibraryTagEntry.proposed`, `LibraryTagEntry.acceptChange`, `libraryTagEntries` |
| `LibraryFilters.json` | `LibraryFilterState.isEmpty`, `applyLibraryFilters`, `buildContextualLibraryFilterFacets`, `buildLibraryTagFilterFacets`, `buildLibraryFilterFacets`, `LibraryFilterFacets.withTagFacets`, `LibraryFilterFacets.isEmpty`, `LibraryFilterState.visibleInPanels`, `LibraryBrowseChip.filterPanel`, `LibraryFilterState.filteringBy`, `ReadableItemFacetMetadata.libraryFilterPlaces`, `ReadableItemFacetMetadata.libraryFilterTimes`, `String.authorFacetKey`, `applyLibrarySearch`, `applyLibrarySort`, `ReadableItem.libraryAlphabetKey`, `ReadableItem.librarySortIndexKey` |
| `LibraryFilterFacetCounts.json` | `LibraryFilterFacetCounts.isEmpty`, `LibraryFilterFacetCounts.countOf` |
| `ListRules.json` | `ListRule.isComplete`, `ListRule.summary`, `ListRule.pill`, `ListRule.matches`, `ListRules.matches`, `ListRuleField.namesOf`, `ListRuleField.operators`, `ListRuleField.valueLabel`, `ListRuleOperator.label`, `ListRules.isEmpty`, `ListRules.allRules`, `ListRules.fitsMagicShelf`, `ListRules.encode`, `decodeListRules`, `LibraryFilterState.toListRules`, `libraryPlaceTags`, `libraryTimeTags` |
| `FinishedProgressJournalEvent.json` | `ReadableItem.finishedProgressJournalEvent` |
| `JournalModels.json` | `classifyJournalMedia`, `ReadableItem.journalMediaType`, `ReadableItem.toJournalEntry`, `JournalItemRef.toJournalEntry`, `JournalReadingEvent.toItemRef`, `JournalReadingSession.toItemRef`, `ItemJournalEntry.toItemRef`, `JournalItemRef.displayTitle`, `JournalItemRef.displaySubtitle`, `JournalFacetRow.count`, `JournalItemSummary.startedAtEpochMillis`, `JournalItemSummary.finishedAtEpochMillis`, `JournalItemSummary.lastActivityAtEpochMillis`, `JournalItemSummary.continuedDatesEpochMillis`, `JournalItemSummary.isFinished`, `JournalItemSummary.totalReadingTimeMillis`, `JournalItemSummary.sessionCount`, `JournalItemSummary.latestSession`, `JournalItemSummary.latestProgressLabel`, `JournalItemSummary.finishedAtWithin`, `JournalSnapshot.entryByItemId`, `periodBounds` |
| `JournalReadingPace.json` | `JournalSnapshot.readingTimeLeftMillis` |


Signature and wire adaptations (all compile against the existing API):

- `String?.toReadableFormatTypeOrNull` and `String?.toServerEpochMillisOrNull` call the corresponding Swift global functions with `String?`.
- Kotlin `ByteArray` is decoded through checked signed Int8 values into `[UInt8]`; SHA-256 results convert back to signed integers. Hex remains a string.
- `shortDayLabel(LocalDate,LocalDate)` parses the supplied ISO date strings with an explicit ISO calendar, POSIX locale and UTC, then calls the Date overload. All current writer dates are post-cutover. Epoch-millisecond overloads use the supplied zone.
- Kotlin inclusive UTF-16 ranges encode from Swift half-open ranges as `first = lowerBound`, `last = upperBound - 1`. `periodBounds` tuples encode as `first`/`second`.
- `periodBounds` uses the existing internal explicit-timezone overload through `@testable import`. No visibility change was necessary.
- `JournalItemSummary.continuedDatesEpochMillis` reads the device timezone. `JournalModels` runs the cases carrying `zone` in isolated test subprocesses with `TZ` set; cases without a zone run in the parent. Subprocesses validate their zone, signal completion, and propagate errors and full mismatch output. The parallel parent process's timezone is never changed. The subprocess mechanism was exercised for UTC and Europe/Moscow without oracle data.
- Materialized callback maps use `ModelStringMap`, including nullable values. `idDescending`, `preserveInputOrder`, `field.valueLabel`, and `mapOrIdentity` follow the exact policies in the writer; unknown named policies throw.
- Exception outputs translate only known production errors: `SeriesContainerError.emptyIssues` → `NoSuchElementException`; `LibrarySearchError.negativeLimit`, `ListRulesDecodingError.malformedPercentEscape`, and `JournalPaceError.notANumber` → `IllegalArgumentException`. Other errors fail the case instead of becoming successful exception fixtures.

The writer emits no fixture files for `AtomicFiles.kt`, `SourceConnectivityState.kt`,
`SuspendCatching.kt`, or `progress/ProgressSyncStore.kt`; no new fixture coverage was invented for them.
This slice maps the writer's keys, not every possible API in these modules.

## Review note: calendar failure fallback

**No permanent fallback test added: no reachable date-construction failure was found through the existing API.**
The production function creates its own Gregorian Calendar and accepts only an Int64 timestamp, a two-case period,
and (internally) a valid TimeZone. There is no injectable Calendar/date-construction operation to force `nil`.
On this Mac, Foundation normalizes/clamps even extreme timestamps instead of returning nil.
A temporary test ran both MONTH and YEAR at `Int64.min`, `Int64.max`, and ±9,000,000,000,000,000 in UTC.
All returned constructed bounds, not `(now, now)`. For example:

```text
BOUNDS MONTH -9223372036854775808 (-210866803200000, -210864081600000)
BOUNDS YEAR -9223372036854775808 (-210866803200000, -210835137600000)
BOUNDS MONTH 9223372036854775807 (15928153286400000, 15928155705600000)
BOUNDS YEAR 9223372036854775807 (15928150608000000, 15928182144000000)
```

This is evidence about the tested Foundation implementation, not a proof over all dates/platform versions.
A deterministic forced-failure test would require a source seam; that is outside this slice's authorization.
The fallback remains source-inspected rather than regression-tested.

## Tests

- Current Kotlin module: **80 existing tests**, plus **27 opt-in fixture-writer tests** (107 total test annotations across `src/test/java` and `src/test/kotlin`).
- The previously reviewed **78 portable Swift ports** remain unchanged. The two existing Kotlin source-scanner tests remain disabled because they test Kotlin syntax/scanning rather than Swift behavior. No existing tests were removed or weakened.
- Added **27 fixture tests**, all disabled today because their JSON resources are absent; all 144 handler bodies and record adapters compile.
- Added **4 executed infrastructure tests**; expanded **3 existing order regression tests**. No new portable Kotlin behavior test was necessary for this wiring slice.
- Final suite: **149 registered tests in 48 suites; 120 executed, 29 skipped** (27 missing-fixture tests plus 2 scanner stubs). Pass.
- Kotlin generation/execution was not attempted; no JDK is available per the brief. No cross-language result is claimed validated yet.

## Deviations, shape assumptions and questions

No production behavior was changed. No function key is unmapped.

**Guessed/ambiguous JSON shapes: none.** The writer specifies all special encodings, named policies, record-field
sorting, null inclusion, and exclusion of static/synthetic/`$` fields. The adapter field audit matched all 33
record constructors. In particular, computed properties and JournalSnapshot's lazy index are not serialized;
the Swift cache is not part of its wire adapter either. Java reflection's actual runtime output has not yet been
observed, so the first generated fixtures remain the required validation of these source-derived shapes.

One pre-existing potential order mismatch is visible in source: Kotlin `LibraryFilterFacetCounts.kt`
`tallyTextFacet` builds its `counts` with `HashMap`, whereas Swift uses insertion-ordered `ModelStringMap`.
The writer emits map iteration order, so `LibraryFilters.json` outputs containing those counts may report
order differences even when values agree. This was not verified on the JVM. The fixture comparator deliberately
preserves entry order; it does not sort maps or change production behavior to hide such a difference.

## Commands and evidence

- Read-only source/field/function inventory audit: `python3 /tmp/yabai-fixture-audit.py`.
  Every one of the 27 file inventories printed `OK`; final inventory lines:

```text
JournalModels 22 OK
JournalReadingPace 1 OK
TOTAL 27 144
Record field audit complete
```

- `scripts/kit-test.sh --filter FixtureScratchTest` — exit 0; temporary calendar probe deleted afterward:

```text
✔ Test probe() passed after 0.001 seconds.
✔ Suite FixtureScratchTest passed after 0.002 seconds.
✔ Test run with 1 test in 1 suite passed after 0.002 seconds.
```

- `scripts/kit-test.sh --filter FixtureSupportTest` — targeted infrastructure run passed; final full run below also covers the later fourth test and subprocess completion check.
- `scripts/kit-test.sh` — exit 0, final output:

```text
✔ Test finding4JournalMapsKeepInsertionOrder() passed after 0.033 seconds.
✔ Suite ReviewFindingsTest passed after 0.034 seconds.
✔ Test isolatedTimeZoneWorker() passed after 0.247 seconds.
✔ Suite FixtureSupportTest passed after 0.248 seconds.
✔ Test run with 149 tests in 48 suites passed after 0.248 seconds.
```

- `git diff --check` — exit 0, no output. `git diff -- YabaiKit/Sources/CoreModel` — no changes.
- Resource inspection: **0 `.json` files** in `Fixtures/`; only README.md.
- Logs: `/tmp/yabai-fixtures-final.log`, `/tmp/yabai-fixtures-support.log`, `/tmp/yabai-fixtures-probe.log`.
  The initial compile caught a Swift Testing macro restriction on a mutating `insert` inside `#expect`;
  it was fixed by assigning the result before the assertion. Final build has no diagnostics from this slice.

## Suggested IOS_PORT_PLAN.md update (not applied)

“CoreModel Swift fixture wiring complete: 27 resource-gated tests map all 144 keys from IosFixtureWriterTest;
no JSON generated yet. Full Swift kit passes with 149 registered tests (120 executed, 29 skipped).
Finding-4 ordering checks strengthened. Calendar-construction failure fallback remains untested because no
reachable failing input was found and forcing it needs a source seam. Next: run the existing Kotlin writer
with a JDK, then rerun the kit tests and inspect real mismatches, including text-count map iteration order.
Do not mark fixture parity proven until those runs pass.”

The plan and design system were not edited.
