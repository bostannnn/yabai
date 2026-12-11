# Slice 21 — FeatureLists fix round 1

All three review findings fixed. All 60 Kotlin cases retain their inputs and assertions;
72 Swift tests pass (the existing 11 additions plus one new CBL regression).

Paths: `S/` = `YabaiKit/Sources/FeatureLists/`, `T/` = `YabaiKit/Tests/FeatureListsTests/`.
Kotlin comparisons use `../feature/lists/src/{main,test}/java/com/example/unifiedreader/feature/lists/`.

## Finding 1 — empty CBL Volume

- Changed `S/CblImport.swift`: agreement requires a non-null candidate volume, then accepts an
  empty search volume or a literal substring match. A null candidate volume still scores zero.
- Added `T/CblImportTest.swift` / `emptyCblVolumeUsesKotlinAgreement`: parses Saga #1 with
  `Volume=""`, then supplies `stump:1` (null volume) before `kavita:1` (volume `2020`), with
  neither published year set. The expected imported ID is `kavita:1`.
- Ran the regression before the production fix: it failed; after the fix it passes.
- Audited the target's other contains/startsWith/indexOf equivalents: `containsIgnoringCase`
  and the reused `literalPrefix` already accept empty strings; remaining string searches have
  fixed nonempty arguments. Collection membership/index searches are not substring searches.
  No other production change was needed.

## Finding 2 — single-result guarantees

- Added checked `single` in `T/ListsTestSupport.swift`: `#require(count == 1)` precedes element
  extraction and reports at the caller. Zero or multiple elements fail the test.
- Applied it in `T/SmartListsTest.swift`: `oldFilter`, `allSources`.
- Applied it in `T/ServerShelfStoreTest.swift`: both `membership` checks, `renameDelete`, both
  `countChange` checks, and `reorder`. Existing assertions and already-present count checks remain.

## Finding 3 — Kotlin fixture values

Compared all 14 Kotlin test files with their Swift counterparts, including their helpers and
fake clients/DAO. Restored differences with suite-local helpers or explicit original values:

| Changed test file | Restored inputs |
|---|---|
| `T/CollectionSeriesTest.swift` | `ids`: finished timestamp 0 |
| `T/FinishedListsTest.swift` | Local books use library `l`; finished timestamp 0 |
| `T/HomeReadingOrderTest.swift` | Books and entries use library `lib`, explicit BOOK kind |
| `T/ListDownloadsTest.swift` | Catalog library `g`; entries GRIMMORY/EPUB/BOOK, library `g`, title=id, null primary text; finished timestamp 0 |
| `T/ListsBrowseTest.swift` | `finishedLists` and `row`: empty finished label, timestamp 0 |
| `T/RuledServerListStoreTest.swift` | `kinds`: book library `lib`, title=id |
| `T/SmartListEditorPartsTest.swift` | `counts`, `culprit`, `none`: book library `lib` |
| `T/SmartListsTest.swift` | `oldFilter`, `allSources`: library `lib`; oldFilter finished timestamp 0 |
| `T/ServerShelfStoreTest.swift` | `membership`: local book library `local`, title `Local x` |
| `T/WantToReadMirrorTest.swift` | Issue/local libraries `k`/`l`, titles=id |

Shared defaults remain only where they produce Kotlin's values. Restored inputs passed without
changing any expected result. `UserListBooksTest`, `ListsSourceOrderTest`, and
`ServerShelfSourceGuardTest` needed no changes; CBL's original fixtures were already faithful.

## Per-suite accounting after fixes

The categories are exclusive: Adapted means the 12 coroutine cases use Swift async/flow fakes;
these retain Kotlin's inputs and assertions too. Collection/Pair representation changes are
mechanical. Changed-fixture cases: 0. Missing, skipped, disabled or weakened Kotlin cases: 0.

| Kotlin suite | Kotlin tests | Faithful | Adapted | Weakened |
|---|---:|---:|---:|---:|
| CblImportTest | 3 | 3 | 0 | 0 |
| CollectionSeriesTest | 3 | 3 | 0 | 0 |
| FinishedListsTest | 2 | 2 | 0 | 0 |
| HomeReadingOrderTest | 2 | 2 | 0 | 0 |
| ListDownloadsTest | 3 | 3 | 0 | 0 |
| ListsBrowseTest | 9 | 9 | 0 | 0 |
| ListsSourceOrderTest | 1 | 1 | 0 | 0 |
| RuledServerListStoreTest | 2 | 0 | 2 | 0 |
| ServerShelfSourceGuardTest | 3 | 2 | 1 | 0 |
| ServerShelfStoreTest | 13 | 4 | 9 | 0 |
| SmartListEditorPartsTest | 4 | 4 | 0 | 0 |
| SmartListsTest | 5 | 5 | 0 | 0 |
| UserListBooksTest | 8 | 8 | 0 | 0 |
| WantToReadMirrorTest | 2 | 2 | 0 | 0 |
| **Total** | **60** | **48** | **12** | **0** |

## Commands and final output

- `xcrun swift-format format --in-place <the 13 changed Swift files>`: exit 0, no output.
- `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests`: exit 0:

```text
✔ Suite FeatureListsAddedTests passed after 0.052 seconds.
✔ Test run with 72 tests in 15 suites passed after 0.053 seconds.
```

- `scripts/kit-test.sh --disable-automatic-resolution --no-parallel`: exit 1; 24/25 targets
  passed, including FeatureLists (72 tests). Only `LibraryPreferencesAdditionsTest.swift:66`
  in CoreCommon failed on startup `commit`, the documented sandbox UserDefaults failure.

```text
✔ Test run with 48 tests in 4 suites passed after 0.015 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

- `git diff --check`: exit 0, no output. Original-name inventory: all 60 names present.
- Before-fix regression run: exit 1, `72 tests in 15 suites failed ... with 1 issue` (CBL).

## Scope, questions and plan handoff

Changed only the 13 Swift files listed above and this report. Both prior reports, Package.swift,
CoreModel, Android, signing and the plan remain untouched by this round. No new behavior deviation
or unresolved question. No Kotlin/JVM fixture generation or simulator build; no iOS-only API added.
All 14 Kotlin test files were checked; other production logic and unported UI were outside this fix.

Reviewer update for `../IOS_PORT_PLAN.md`: line 21's three findings fixed; all 60 original tests
preserve inputs/assertions, plus 12 additions pass (72 total). Full serial run has only the known
CoreCommon sandbox failure; ready for follow-up review and outside-sandbox verification.
Lines 37 (integration) and 59 (screens) remain open with the existing handoff.
