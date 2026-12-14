No findings in slice 61's uncommitted changes. I found no demonstrable Kotlin/Swift behavior mismatch, newly weakened assertion, or caller behavior regression within the agreed scope. The full offline serial suite completed: 2,279 tests across 24 targets, with only the documented sandbox-only CoreCommon startup-preferences failure.

Reviewed against `git diff 0f474ad9..HEAD -- ../core/model/src ../core/database/src`, the current Kotlin files, the specified sections of `SOURCE_REFACTOR_PLAN.md`, and `reviews/r-catch-up-1-swift.md`. Feature/data restructuring belongs to slice 62 and was not treated as missing work here.

**Test fidelity**

| Kotlin test file | Kotlin tests | Review result |
|---|---:|---|
| `SeriesGroupingTest` | 8 | 7 exact behavioral ports; 1 has the Swift array adaptation described below |
| `SourceOrderTest` | 3 | 3 faithful; includes duplicate inputs, absent sources, duplicate order entries, unchanged inputs and empty input |
| `SourceProfilesTest` | 5 | 5 faithful; all explicit expected properties retained |
| `LibrarySeriesRootsTest` | 4 | 4 faithful; inputs and assertions retained |
| `ReadableItemManualReadStatusActionTest` | 5 | 5 faithful, including the added Kavita-container case |
| `JournalSourceGuardTest` | 2 | 2 faithful; all four sources, complete entity round trips, unknown-source rejection and other enum defaults |
| `RemoteCatalogSourceGuardTest` | 6 | 6 faithful; all mapper, observation, paging, count, facet, badge, cache and backfill assertions retained |
| `RemoteCatalogEntityMappersTest` | 2 | 2 faithful; complete model equality retained |
| `RemoteCatalogGridRootsTest` | 10 | 10 faithful; nullable projections use `#require`, matching `checkNotNull` |

Total: **44 exact behavioral ports plus 1 language-adapted test; 0 weakened tests and 0 missing tests**. In the null-policy grouping test, Kotlin's `assertSame(items, grouping.rootItems)` becomes array-content equality because Swift `Array` has value semantics. That reference-identity assertion cannot be reproduced directly; the input elements, order and empty group map are checked. No in-scope test was skipped.

The module inventories are 126 Kotlin `@Test` methods in CoreModel (including 29 fixture-writer methods) and 94 in CoreDatabase. The table covers the 45 tests requested for this review, not a fresh fidelity audit of every historical port. The 35 Android migration tests are outside this slice.

Existing test edits outside CoreModel/CoreDatabase retain their assertions and inputs. Optional unwraps fail where a known row is required. The changed Swift-only `MapperAndOpenTests` deliberately replace the obsolete source fallback expectation with nil rejection while retaining non-source enum fallback assertions on known sources. The coder added three Swift-specific tests: profile UTF-16 equality/hashing, ordered profile sets, and a single-pass source sequence. The two new fixture suites and renamed handlers cover all their fixture keys/cases.

**Checks and evidence**

- Compared every property of all four profiles, all six internal URL constants, all 11 capability cases in declaration order, and all three panel lists with Kotlin. `SeriesGrouping` uses identity equality/hash, matching Kotlin's ordinary class; profile set equality ignores insertion order while iteration preserves it. A temporary test mutated each of the 23 profile properties, checked unequal copies, verified reordered sets have equal hashes, and verified a separately constructed identical-looking policy is unequal.
- Compared both cover policies and every container field. Temporary tests exercised Kavita's URL rewrite with absent/empty API keys, extra parameters, trailing base slashes, blank/missing series IDs, missing image paths, nil/blank covers, and preserved surrounding spaces. Stump kept its nonblank series cover verbatim and did not fall back to the issue cover. All passed.
- Checked the keyed ID, recognition, grouping-key, membership, preference-key, Kavita catalog-key, manual-status, grid-root, filter-panel, display-name and printed-page-count functions. The null-policy grouping path preserves even mixed-source input and duplicates; supported-source grouping keeps source filtering, direct-root order and issue order. Temporary tests also checked selected-ID-first download tracking, deduplication and same-source membership.
- Missing policy throws `SeriesContainerError.missingSeriesGrouping` before examining issues; an empty supported-source list throws `.emptyIssues`. Temporary tests checked both cases and precedence. Fixture translation preserves `IllegalArgumentException` versus `NoSuchElementException`. Each new production `try?` is behind a successful grouping-key lookup or an explicit Kavita/Stump choice with an immutable non-null policy. No reachable throwing case was found to be swallowed.
- Compared all nine nullable mappers field by field and against their pre-change Swift implementations. Only source parsing and optional return behavior change; other enum defaults and the existing projection omissions remain intact. Catalog and journal list callers use `compactMap`; single lookups remain optional.
- A script extracted/concatenated Kotlin's SQL and expanded the shared constant in both languages: `countGridRoots`, `getMemberItemIds`, and `('KAVITA', 'STUMP', 'GRIMMORY', 'LOCAL')` match character for character. A temporary SQLite test put known and unknown source members under the same root: only the four known names were returned and raw rows remained stored.
- Compared both rebuild paths and their transaction callers. A temporary SQLite test put a known and an unknown item in the same library and exercised library and source rebuilds: the unknown item was omitted from mapped roots and retained in the raw item table. Explicit rebuilding of an unknown source deletes its projections before returning, exactly as Kotlin does. The existing schema remains Android v37's shape, with the original iOS `v1` migration marker; no schema or migration was added.
- Inspected every changed caller site in DataRepository, FeatureLibrary, FeatureLibraryShelves and FeatureJournal. Old source-specific predicates retain the same source qualification, including Grimmory/Local and the other server's containers. Grouping and container-ID calls use the same explicit source; the nonthrowing container factory retains the old prefix-plus-key result. FeatureDownloads has no changed file in this slice.

The five temporary reviewer tests ran in the two owning test targets and were then deleted. They added coverage beyond the supplied fixtures; no failing finding was produced. Kotlin expectations for those supplemental cases were established from the current source, not a newly executed JVM test.

**Commands and results**

1. `git status --short`, `git diff`, and the scoped Kotlin diff above; read current production/test files and the fixture writer's `profileCases`, `sourceOrderCases`, `domainCases`, `domainIdCases`, `seriesRootCases`, `seriesLists` and `downloadInputs`.
2. `scripts/kit-test.sh --disable-automatic-resolution --no-parallel --filter CoreModelTests` — exit 0:

   ```text
   ✔ Test run with 176 tests in 57 suites passed after 6.977 seconds.
   ```

3. With the five temporary tests: `scripts/kit-test.sh --disable-automatic-resolution --no-parallel --filter 'CoreModelTests|CoreDatabaseTests'` — exit 0:

   ```text
   ✔ Test run with 179 tests in 58 suites passed after 6.960 seconds.
   ✔ Test run with 71 tests in 13 suites passed after 0.563 seconds.
   ```

4. After removing the temporary files: `scripts/kit-test.sh --disable-automatic-resolution --no-parallel` — exit 1 solely for the documented sandbox failure at `LibraryPreferencesAdditionsTest.swift:66` (`startup.commit(...)` returns false). All other targets passed, including every touched caller target. Relevant summaries and final lines:

   ```text
   ✔ Test run with 176 tests in 57 suites passed after 6.991 seconds.
   ✔ Test run with 69 tests in 12 suites passed after 0.552 seconds.
   ✘ Test run with 14 tests in 3 suites failed after 0.141 seconds with 1 issue.
   ✔ Test run with 44 tests in 3 suites passed after 0.012 seconds.
   Note: Some test targets reported failures:
     - CoreCommonTests (Swift Testing)
   ```

   The only build warning was ZIPFoundation's existing deprecated watchOS v4 manifest setting. Dependency resolution was disabled on every test invocation; nothing was fetched.

5. SQL comparison script — both queries and allowlist identical. `git diff --check` — exit 0, no output. SHA-256 comparison confirmed all 58 pre-existing changed/untracked files remained byte-for-byte unchanged after testing.

**Limits and handoff**

I did not rerun Android/JVM tests or regenerate fixtures, build for an iOS simulator/device, audit unrelated historical Swift ports, or review the feature/data refactor deferred to slice 62. The full suite was run inside the sandbox; the known preferences commit failure still needs the normal outside-sandbox verification.

The only persistent file created by this review is `ios/reviews/r-catch-up-1.md`. No production code, existing tests, fixtures, package settings, Android files or external Markdown files were changed. No deviations requiring a fix or open behavior questions were found; the exception and array adaptations above follow the brief.

`IOS_PORT_PLAN.md` can record: “Slice 61 reviewed: no findings; all 45 requested Kotlin tests represented, with the Swift value-array identity adaptation documented; five supplemental reviewer checks passed and removed; full offline serial suite completed with only the known sandbox preferences failure. CoreModel/CoreDatabase catch-up reviewed; caller restructuring remains line 62.” Leave the final outside-sandbox/simulator acceptance to the reviewing session. This review did not edit the plan.
