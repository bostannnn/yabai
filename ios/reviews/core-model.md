# CoreModel: open review findings

The port in `ios/YabaiKit/Sources/CoreModel` is the GPT-6-Astra run of the 2026-12-06 model comparison. It
passes its own suite (103 tests, 2 of them disabled stubs for the Kotlin source-scan rule) but is **not accepted
yet**: the findings below are open. They come from a blind review against the Kotlin and from 16 probes run on
all four candidate ports. Kotlin results were derived by reading the Kotlin and, for JDK calls, partly by running
JDK 21; the Kotlin module itself was not run. Swift results were run.

Kotlin paths are under `core/model/src/main/kotlin/com/example/unifiedreader/`.

## To fix

1. **Decomposed "ё" shifts search highlights.** `LibrarySearchMatches.swift:44-46` and `CoreModel.swift:54-57`
   use `replacingOccurrences(of: "ё", with: "е")` without `.literal`, so "е" + U+0308 is also replaced and the
   key gets shorter. Description "Е\u{308}жик в тумане", query "тумане": Kotlin range 8..<14, Swift 7..<13.
   Kotlin replaces the single UTF-16 unit only (`core/model/LibrarySearchMatches.kt:108`).
2. **NFKC is incomplete.** `precomposedStringWithCompatibilityMapping` leaves some pairs uncomposed, for example
   halfwidth katakana with voicing marks: title "ｶﾞﾝﾀﾞﾑ", query "ガンダム" is found in Kotlin and not in Swift.
   One reviewer measured 659 differing pairs of 100,035 and found that a canonical composition after the
   compatibility mapping fixes 638. All four candidate ports had this.
3. **Traps where Kotlin throws or has no failing path.** `DomainModels.swift:245` (`precondition` on empty
   issues; Kotlin throws `NoSuchElementException`), `LibrarySearchMatches.swift:83` (`precondition(limit >= 0)`;
   Kotlin throws `IllegalArgumentException`), `JournalModels.swift:608` (`preconditionFailure` in `periodBounds`;
   Kotlin cannot fail there). Throw an error or return a fallback.
4. **Enum-keyed maps and enum sets lost their order.** `tallyEnumFacet` results, the `JournalStats` count maps,
   `AppReadableFormats` and the enum sets in `LibraryFilterState` are plain `Dictionary`/`Set`; Kotlin keeps
   ordinal or insertion order, and the journal and library screens will iterate them.
5. **`trackedRemoteDownloadItemIds` order.** Kotlin adds the selected id first, then the resolved issues
   (`RemoteDownloadRequestScope.kt:6-16`); Swift adds it last.
6. **Whole-string regex matches.** `regexGroups` (`CoreModel.swift:39-47`) uses `^…$` with `firstMatch`, which
   accepts a trailing U+0085: `comicVolumeNumber("v1\u{85}")`, `toServerEpochMillisOrNull("…Z\u{85}")` and
   `libraryEraSlot("1930s\u{85}")` return values where Kotlin returns null. Require the match to cover the whole
   input.
7. **`periodBounds` at a midnight daylight-saving gap.** America/Asuncion, now 2017-10-15T12:00Z, month: Kotlin
   end 1509508800000, Swift 1509505200000 (`Calendar.dateInterval`). Compute the bounds field by field as
   `java.util.Calendar` does.
8. **Canonical equivalence leaks in `ListRules`.** `ListRuleField.Source.valueLabel("\u{212A}AVITA")` returns
   "Kavita" (Kotlin returns the input); `decodeListRules("rules=\u{301}2\nmatch=any")` returns nil (Kotlin
   parses it). Use UTF-16 comparisons and prefix checks there too.
9. **`entryByItemId` is rebuilt on every access** (`JournalModels.swift:586-590`); Kotlin builds it once
   (`by lazy`).
10. **`shortDayLabel` before 1582 and after year 9999, and `roundToLong` at 2^52.** Cosmetic; fix if cheap.

## To decide

- **Case-insensitive order for characters above U+FFFF.** The port compares code points, as JDK 16+ does. Android
  may compare UTF-16 units. Check on Android before changing.
- **A Swift stand-in for `SuspendRunCatchingRuleTest`.** The two Kotlin tests scan Kotlin sources. A Swift source
  scan for `catch` blocks that swallow `CancellationError` would keep the rule alive on iOS.

## Checked and fine

Final sigma and İ lowercasing, the Kotlin whitespace set, `toIntOrNull`, 32-bit wraparound, the timestamp parser
(including "2026-11-05T10:42Z" and the rejection of 30 February), form encoding, UTF-16 text identity on every
model struct, insertion-ordered string maps and sets, the description sentence splitter, Stump containers without
locations, defaulted protocol methods reaching the implementation, and all 78 portable Kotlin tests ported with
their cases.
