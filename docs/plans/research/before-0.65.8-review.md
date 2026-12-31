**No BLOCKER found.** I reviewed all 17 jobs across five commits, from `58dbc155` through `a207dbd3`. I found no regression that should sign someone out, lose stored preferences, change catalogue contents or visibly alter a screen.

The issues are extra allocations and weaknesses in the new rule tests.

## Findings, most serious first

1. **SHOULD FIX — Extra object allocated for every full catalogue row and grid root.**  
   [RemoteCatalogEntityMappers.kt:102](core/database/src/main/java/com/example/unifiedreader/core/database/entity/RemoteCatalogEntityMappers.kt#L102) and [line 223](core/database/src/main/java/com/example/unifiedreader/core/database/entity/RemoteCatalogEntityMappers.kt#L223)

   Both paths now construct a temporary `ReadableItemLibraryEntity` before constructing `ReadableItem`. Previously they decoded directly. This also happens before rejecting an unknown source. The existing library projection avoids this cost.

   **User impact** — More allocation pressure when paging through the library and during some BookOrbit refreshes. In particular, [OrbitLightCatalog.kt:53](source/bookorbit/src/main/java/com/example/unifiedreader/OrbitLightCatalog.kt#L53) decodes stored candidates before filtering for siblings. I cannot establish a visible slowdown from static review.

   **Reproduce** — Refresh a large BookOrbit catalogue after changing a book's series position and compare allocations for `ReadableItemLibraryEntity` against 0.65.7.

   **Smallest fix** — Keep the shared metadata decoder, pass its stored columns directly and construct the domain item from each original projection. Avoid copying the entire row.

2. **SHOULD FIX — Incremental builds can silently skip the new rule checks.**  
   [core/model/build.gradle.kts:5–9](core/model/build.gradle.kts#L5), [core/ui-components/build.gradle.kts:32–37](core/ui-components/build.gradle.kts#L32)

   The ten new model rule tests read files outside their module. Neither the module nor its JVM convention plugin declares those files as test inputs. Gradle can therefore reuse a successful result after the very sources being checked have changed.

   The existing UI rule setup declares feature and app production sources, but omits `docs/REUSE.md` and the newly referenced shared test directories. The reuse-index check has the same blind spot.

   **User impact** — A developer gets a green incremental build even after reintroducing duplicated behaviour or breaking an index link. A clean build can catch it later.

   **Reproduce** — Run the model tests once, restore the old private progress bridge in a source module, then run the same model test task again without cleaning.

   **Smallest fix** — Declare the scanned Kotlin source trees and `settings.gradle.kts` as model test inputs. Extend the UI test inputs to include the index and its referenced source sets. The UI module already demonstrates the appropriate Gradle pattern.

3. **SHOULD FIX — The pace rule rejects unrelated Journal calculations.**  
   [ReadingPaceRuleTest.kt:75–82](core/model/src/test/kotlin/com/example/unifiedreader/core/model/ReadingPaceRuleTest.kt#L75)

   The scanner treats any declaration of five minutes and any declaration of 2% anywhere in one file as a second pace implementation. Neither declaration needs to participate in a pace calculation.

   There is a concrete counterexample in this repository. `JournalReadingModel.kt:231` already defines `JournalOpenedOnlyMillis = 5 * 60_000L`, and `JournalStore.kt:424` independently defines `MIN_CONTINUED_PERCENT_DELTA = 0.02`.

   **User impact** — An ordinary Journal refactor can break CI without changing reading-time estimates.

   **Reproduce** — Put those two existing declarations in the same Journal source file. Both scanner expressions match.

   **Smallest fix** — Require evidence of the pace calculation alongside the threshold pair. Add those two existing Journal declarations as a negative fixture.

4. **LATER — The end-swipe rule also rejects unrelated gestures.**  
   [ReaderEndSwipeRuleTest.kt:48–66](core/model/src/test/kotlin/com/example/unifiedreader/core/model/ReaderEndSwipeRuleTest.kt#L48)

   The rule scans every reader module and treats a common directional-drag calculation as an end-of-book gesture. Its own fixture at line 32 explicitly classifies the generic calculation as a violation.

   **User impact** — A future pan, dismissal or navigation gesture can fail CI even when it has no relationship to finishing a book.

   **Reproduce** — Add `dx > slop && dx >= abs(dy) * 1.2f` to an independent reader gesture.

   **Smallest fix** — Restrict the check to end-swipe implementations or require an end-swipe-specific identifier. Keep an unrelated directional gesture as a passing fixture.

5. **LATER — The catalogue and comic inheritance rules match unrelated code.**  
   [CatalogWorkRuleTest.kt:66–68](core/model/src/test/kotlin/com/example/unifiedreader/core/model/CatalogWorkRuleTest.kt#L66), [InheritedComicPreferenceRuleTest.kt:50–52](core/model/src/test/kotlin/com/example/unifiedreader/core/model/InheritedComicPreferenceRuleTest.kt#L50)

   The catalogue rule accepts any channel element type as evidence of duplicated catalogue work. The inheritance rule accepts any map lookup using a comic series key as evidence of duplicated inheritance.

   **User impact** — Independent download progress reporting or a series-label lookup can break the build.

   **Reproduce** — Relay `Channel<Long>(Channel.UNLIMITED)` to `onProgress` in a source download implementation, or use `item.comicSeriesPreferenceKey()?.let(labels::get) ?: "Unknown"` in reader preferences.

   **Smallest fix** — Narrow the first rule to catalogue progress types and the second to preference maps or an actual inheritance fallback. Add both counterexamples to the existing fixtures.

6. **LATER — The two planned UI reuse rules are absent.**  
   [reuse-audit.md:383–384](docs/plans/research/reuse-audit.md#L383), [AppSwitchRowTest.kt:30](core/ui-components/src/androidTest/java/com/example/unifiedreader/ui/components/AppSwitchRowTest.kt#L30), [AppSheetDoneButtonTest.kt:38](core/ui-components/src/androidTest/java/com/example/unifiedreader/ui/components/AppSheetDoneButtonTest.kt#L38)

   Jobs 10 and 11 added instrumented component tests. The planned `KitControlRuleTest` and footer rule were not added under `core/ui-components/src/test`.

   **User impact** — Future agents can restore the old hand-built controls without the reuse checks noticing. The current controls themselves look correct in the code.

   **Reproduce** — Restore the old `AppSettingsRow` with its trailing `AppSwitch` in a feature while leaving the shared component intact. The new component tests still exercise the shared component.

   **Smallest fix** — Record these two checks as deferred in the plan, or add narrowly scoped checks for the exact old compositions. I would avoid a general-purpose Compose scanner.

## Comparison of all 17 jobs

| Job | Result | What I checked |
|---|---|---|
| 7. App catalogue test harness | Equal | Dispatchers, background scope, held snapshot worker, hydration timing, download fakes and existing assertions. |
| 9. Reading pace | Equal results | Both thresholds, rounding, fraction clamping, finished books, backward sessions, historical NaN behaviour and retained pile history. |
| 10. Switch rows | Equal | All six locations, including the three switches in What Lists Shows. Click ownership, text, disabled state and switch hit areas are preserved. |
| 11. Sheet Done button | Equal | All three locations retain their dimensions, colours, check icon and respective font weights. |
| 12. Editor deletion | Equal in normal use | Both editors preserve draft state, prompt wording, server-specific explanations, placement and dismissal. The new guard additionally prevents duplicate confirmation. |
| 13. Reader end swipe | Equal | Both readers preserve directions, minimum distance, diagonal equality, touch slop and gesture cancellation. |
| 14. Catalogue work | Equal | Same dispatcher, unlimited channel, ordered callback delivery, structured cancellation, exception propagation and successful completion after draining progress. |
| 15. Download status policy | Equal | All seven statuses across waiting, scheduling, connectivity pausing, cancellation, recovery and worker conditional writes. |
| 16. Library projection | Equal | Quick and full computation order, membership, series ordering, ordered scopes, ratings, badges, facets, paging shortcut and cache identity. |
| 17. Comic inheritance | Equal | Item → series → library → default, malformed keys, redundant overrides, hidden items and reconciliation order. |
| 18. Comic storage | Equal | Both DataStore names, all four prefixes, encoded IDs, enum names, unknown values, removal, retry and readiness flags. |
| 19. Comic observation | Equal | Immediate publication, hydration before reconciliation, series writes before item writes and cancellation of both collectors. |
| 20. Grid SQL | Semantically equal | All nine changed DAO queries and the filtered query. Same ordering, joins, reset exclusion, limits and argument order. |
| 21. Catalogue mapping | Equal values, extra work | All three projections, missing fields, list decoding, unknown enums, status prefixes, series descriptors and grid-only issue counts. Finding 1 applies. |
| 22. Password connection preparation | Equal | Both coordinators, credential precedence, validation, messages, saved addresses, failover, renewal, persistence and cancellation. |
| 23. BookOrbit page validation | Equal | Page number, stable total, overrun, prematurely empty pages, valid short pages, empty catalogue and caller-specific failures. |
| 24. Shared server fakes | Equal | All four fakes and `sampleItem` retain their implementations. App unit and instrumented source sets each include the shared directories once. |

I also checked all **110 symbol references** in `docs/REUSE.md` against their files and owning modules. I found no broken reference.

## Suspicions that did not hold

- **Kavita might reject a newly entered password when the saved API key is missing.** The shared input preparation discards the saved session whenever a nonblank password is supplied. The API-key validator consequently runs only for saved credentials.
- **Refresh might forget the working backup address or overwrite renewed credentials.** `asConnectionInput()` preserves the saved addresses verbatim. The renewal callbacks and persistence logic remain unchanged.
- **On hold and Dropped might disappear after updating.** The decoder still reads the status before stripping its prefix and extracting the series descriptor. Unknown sources are rejected, while unknown format and kind retain their previous independent fallbacks.
- **The filtered last-read query might bind the wrong source.** Its additional source argument still precedes the root source and facet values. The unfiltered queries retain their original aggregation. The SQL text differs in aliases and whitespace.
- **Removing `heightIn(52.dp)` might shrink Done.** `AppButton` already applies that minimum. Its default filled colours also match the removed explicit colours. Passing `fontWeight = null` preserves List order's ExtraBold label.
- **The library extraction might introduce a second catalogue pass or invalidate the cache.** The full cache lookup still precedes projection construction. Paging still returns the source list itself, and the quick pass still skips download availability.
- **The shared fixtures might be compiled twice.** The source modules register them only for their own unit tests. Their production artifacts do not contain the fixtures, and the app explicitly includes each directory once.

This was a read-only comparison. I ran no Gradle tasks, network requests or device tests and changed no files. The reported passing unit tests, detekt and lint are taken as given. Visual equivalence and performance remain static-review conclusions.

**Release 0.65.8 — yes. No release-blocking regression found.**
