# Slice 52 review — EPUB logic

Reviewed 2026-12-09. **Two P2 findings**, both reproduced in the footnote HTML fallback. No P1 finding established. The existing Mac EPUB suite passes; that does not cover the failing inputs below or execute the iOS adapter.

Only this review is retained from the review session. Production code, existing tests, package files and the coder's report were not changed. Temporary `ReviewScratchTests.swift` was created in `YabaiKit/Tests/FeatureReaderEPUBTests/`, executed, and deleted.

## Findings

### P2 — Decode ordinary HTML entities in fallback notes

- Kotlin: `feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/EpubFootnotes.kt:81` and `:135–140` — fallback passes the extracted markup to Android `Html.fromHtml(FROM_HTML_MODE_COMPACT)`.
- Swift: `YabaiKit/Sources/FeatureReaderEPUB/EpubFootnotes.swift:165–173`, `:184–185` — the small entity dictionary omits common letters and symbols and leaves their entity spellings in the displayed text.
- Input, with `targetId = "fn1"`:

```html
<html><body><p id='fn1'>1. Fran&ccedil;ois, Espa&ntilde;a, &alpha;.</p></body></html>
```

Both XML paths reject the undeclared named entities and the numbered-note regex selects the paragraph. Kotlin/Android's expected text is `1. François, España, α.`; Swift actually returns `1. Fran&ccedil;ois, Espa&ntilde;a, &alpha;.`. This affects ordinary names, foreign-language references and mathematical notes, without unusual Unicode input.

**Verification:** ran `ReviewScratchTests.fallbackNamedEntities`; the DOM rejection assertion passed and the expected-text assertion failed with the actual string above. The Android result was checked by reading the [AOSP HTML conversion entry point](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/text/Html.java) and the [TagSoup entity table](https://android.googlesource.com/platform/prebuilts/fullsdk/sources/+/refs/heads/androidx-constraintlayout-release/android-35/org/ccil/cowan/tagsoup/HTMLSchema.java), which contains all three entities; Android was not executed. Extend entity decoding and retain this case as a regression test.

### P2 — Respect quoted attributes when removing HTML tags

- Kotlin: `feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/EpubFootnotes.kt:135–140` — Android's HTML parser recognizes quoted attribute values.
- Swift: `YabaiKit/Sources/FeatureReaderEPUB/EpubFootnotes.swift:135`, `:151–159` — `<[^>]*>` ends a tag at the first `>`, including one inside an attribute; the remaining attribute text is appended as note content.
- Input, with `targetId = "fn1"`:

```html
<p id="fn1">1. See <a title="x > 0" href="ref.xhtml">the proof</a><br>below.</p>
```

The HTML-style `<br>` makes XML parsing fail and exercises the normal fallback. Kotlin/Android's expected result is `1. See the proof\nbelow.`. Swift returns `1. See 0" href="ref.xhtml">the proof\nbelow.` (`\n` denotes a newline). An ordinary link tooltip containing a comparison therefore exposes raw markup in the note.

**Verification:** ran `ReviewScratchTests.fallbackQuotedGreaterThan`; DOM rejection passed, text equality failed with the output above. Android was read, not run: [TagSoup's scanner](https://android.googlesource.com/platform/prebuilts/fullsdk/sources/+/refs/heads/androidx-constraintlayout-release/android-35/org/ccil/cowan/tagsoup/HTMLScanner.java) has separate quoted-attribute states; the [HTML converter](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/text/Html.java) consumes its element/text events. Use quote-aware tag scanning and add the regression case.

## Test coverage

The checkout contains **110 Kotlin tests in 21 files**, not 111. All 110 names are represented in Swift. Counting a permitted replacement of Readium values by plain models as faithful at the logic boundary:

| Treatment | Count | Details |
|---|---:|---|
| Faithful cases and assertions | 104 | 102 Mac cases and the two iOS-only opener cases. Readium model tests prove the reader's decisions, not the live toolkit seam. |
| Adapted, with reduced mechanism coverage | 2 | Parser hardening and missing-file lifecycle, detailed below. |
| Disabled by name / deferred mechanisms | 4 | Fragment restore, external-app launch, navigator root font-size configuration, spread gutter configuration. All belong to line 53. |
| Unaccounted-for test names | 0 | No additional original test was found. |

The two adaptations are explicit in the code and report:

- `EpubNoteParserTest`: retains the document and text assertion, but cannot exercise a `DocumentBuilderFactory` that throws on unsupported switches. Its ordinary XHTML input also does not itself prove namespace processing. Added qualified-attribute tests cover that separately.
- `EpubReaderMissingFileTest`: calls shared document/lifecycle helpers and a hard-coded `navigatorShowedBook: false` flush predicate. The original mounts `EpubReaderScreen`, closes its activity and observes the real session-store writes. The replacement does **not** prove screen wiring; retain that integration obligation for line 53.

There are **17 added permanent tests**: 15 Mac and two iOS-only. Overall: 127 named tests; 122 register on the Mac (four disabled, 118 execute), and five are iOS-only. The latter comprise three original cases plus locator-round-trip and preference-mapping additions. I read all 21 Kotlin test files and their Swift counterparts; no other dropped case/assertion was identified.

The reviewer added eight temporary tests: six passed and the two findings failed. Passing cases covered saved locator precision/extensions, all 13 preference keys and restore defaults/snapping, nested TOC and a missing resource, namespace-aware DOM text and rejected HTML, restored URL/anchor handling and service-answer lookup, and lists with nested inline tags. These are review probes, not retained regression coverage.

## Session, arithmetic and model seams

No additional mismatch was established in the following checks. Framework equivalence is limited to the evidence stated here: Readium Kotlin 3.1.2 source is absent and was not fetched.

| Boundary | Review result / limitation |
|---|---|
| Preference storage | All 13 `epub.*` key strings, enum spellings, defaults, booleans, font-size clamp, spacing steps and line-height snap match Kotlin. Scratch round-trip used every setting; ties retained the first step, and invalid enum/boolean strings used the Kotlin defaults. |
| Stored locator | Checked `toReadiumLocator`, both `buildReaderLocator` forms, `withReadingOrderIndex`, and `epubReadingOrderIndexOf`. Scratch round-trips retained `0`, `0.5`, `0.50000001`, `1/3`, `0.99999999`, `1`, fragments, text and nested extension data. Positions/indexes were written as integers; empty locations/text were omitted. PAGE snapshots were rejected by `toReadiumLocator`; explicit page override was retained. |
| Locator JSON bridge | Read against Swift `Shared/Publication/Locator.swift` and `Shared/Toolkit/JSONValue.swift`. The bridge uses numeric JSON, not Float conversion. Swift toolkit JSON sorts keys and leaves slashes unescaped; saved-session `jsonString()` deliberately has its own order/slash spelling to match the supplied Kotlin strings. Unknown non-null location keys are retained in the inspected bridge. Exact arbitrary-key ordering and every legacy/malformed JSON form are not established. |
| URLs / Href | The plain helpers remove the fragment without changing the remaining spelling, decode path/fragment where restoration needs them, and retain exact reading-order comparison. Original tests plus scratch cover relative package paths, encoded spaces/non-ASCII anchors, a duplicated fragment, absent resources and ambiguous suffixes. The adapter obtains `Link.url().string`; Swift's `Link.url()` normalizes dot segments/path encoding (`Link.swift:156–168`, `URLProtocol.swift:35–39`). Kotlin's complete normalization rules cannot be inferred from these tests, so universal URL equivalence is not claimed. |
| `positionsByReadingOrder()` | Adapter awaits the actual Swift service and converts every locator, preserving nested order. Swift `EPUBPositionsService` uses archive entry length / 1024 for reflowable positions, one position for fixed resources, and assigns total progression from global position count. Original tests supply their own positions; Kotlin's generated positions for a real archive were not measured. |
| `locatorFromLink` | Mapped to Swift `Publication.locate(link)`, preloaded for all reading-order and recursively flattened TOC links. Swift's default service removes the href fragment, keeps it in `locations.fragments`, uses resource media type/title, and sets resource progression to zero only without a fragment. Reader TOC code still falls back to first-position metadata when these answers have no global progression/position. Equivalence to Kotlin's default locator construction is assumed outside tested inputs. |
| `locateProgression` | Mapped to `Publication.locate(progression:)`. The plain model only returns cached answers. Line 53 must await `loadProgression` for the clamped requested value before using the model snapshot; opening with default arguments loads none. Scratch exercised the injected-answer contract, not the toolkit algorithm. |
| Layout / progression / spreads | Kotlin's `metadata.presentation.layout` maps to Swift `metadata.layout`; fixed layout reaches the two fixed-layout exclusions. Reading progression is copied from metadata, including `auto`; no extra language-derived direction is introduced into logic which only checks explicit RTL. Navigator effective direction can additionally use language, as Swift `EPUBSettings` shows; navigator integration remains line 53. ColumnCount and Spread are separate preference mappings, as in Kotlin. |
| TOC and page arithmetic | Reviewed first-position metadata, flattening order, duplicate href last-entry selection, progression tie handling, `0.0005` epsilon, chapter wrappers/subtrees, Float chapter marks/starts, fraction clamps, `ceil` for second spread pages, chapter-page estimates and label rounding. Nested TOC/missing-resource scratch passed. The three `CoreModel.clamped` qualifications change name resolution only. |
| Resource text / footnotes | Adapter reads the linked resource, checks cancellation, decodes UTF-8 and calls the plain parser. Swift `Publication.get(link)` supports fallback without query/fragment. DOM keeps qualified names, `epub:type`, `xml:id`, descendant text/CDATA order, and the ancestor stop at unprefixed `html`. XML rejection reaches regex fallback. Note-id whole matching, marker lookbehind, case options and UTF-16 offsets match the Kotlin expressions for the reviewed cases. HTML fallback differs as reported above. |

Additional known JSON boundary differences: the Swift toolkit recognizes legacy singular `locations.fragment`, accepts position zero and does not apply the model decoder's `[0,1]` progression checks. Its object serialization filters null-valued extension entries. These forms are not produced by the ordinary saved-session cases tested here; the absent Kotlin toolkit and existing tests do not establish all their legacy semantics. They are limitations on the bridge's claimed generality, not demonstrated user-facing regressions in this review.

## Adapter and opening

Read `ReadiumEpubAdapter.swift`, `EpubPublicationOpener.swift` and `ReadiumAdapterTests.swift` against the checked-out Swift toolkit. All three are wholly guarded by `#if canImport(ReadiumShared)`. No simulator build/test was attempted.

- Copying opens the input before truncating an existing output and writes to `<caches>/epub-imports/<id>.epub` on the concurrent executor. The permanent Mac tests exercise missing input, exact output path/bytes, replacement without a stale tail and cancellation. The reader-core mapping used by the opener turns a missing local file into `LocalFileGone`; asset retrieval/parser failures return `NotReadable`.
- Direct `EPUBParser()` is the same parser constructed first by Swift `DefaultPublicationParser`. `CompositePublicationParser` continues to the other parsers only on `formatNotSupported`; an EPUB parsing error returns immediately. Thus the direct parser preserves this Swift parser's handling of recognized EPUB containers. It intentionally omits non-EPUB fallbacks. I found no concrete valid EPUB accepted by the default Swift parser and rejected by the direct one. Cross-toolkit acceptance of damaged archives is unverified.
- Opening hydrates positions/link answers before returning Ready; Kotlin returns the publication before screen-side queries. A hydration error closes the publication and throws. This is the coder's documented boundary change, not a reproduced failing-book case. Line 53 must handle the throwing boundary.
- Preference mapping matches the inspected `EPUBPreferences` parameters and raw enum values. Font size is a multiplier (Swift settings default 1), RGB omits Android's opaque alpha byte, all 13 font family spellings are retained, and Default/Start/Justify map to nil/start/justify. Actual font assets and rendered typography belong to line 53.
- Cancellation is checked after awaited results and before error fallback. No cancellation-swallowing branch was established in this target; the added import cancellation case passes. No detached tasks, `try!`, force unwraps, `fatalError`, preconditions or `@unchecked Sendable` were found in its production source. Toolkit internals are outside that source-rule scan.

## Declaration coverage and scope

The coder's declaration table contains a location for **all 254 top-level declarations in the 33 Kotlin production files**. Its deferred declarations are Compose functions or the explicitly deferred Android navigator/view/fragment/ActionMode/touch/font-installation machinery. No additional standalone non-UI declaration was found missing from the requested slice.

Two report rows need correction (the underlying scope is already correct): `reviews/reader-epub-logic-swift.md:133` labels `EpubPageCurlHost` as ported to the constants-only Swift file, whereas the brief and the same report's member table defer it to line 53; row `:169` should point `EpubPublicationState` to `EpubPublicationState.swift`, not the opener file. The report was left unchanged.

Compared `Package.swift` dependencies with `feature/reader-epub/build.gradle.kts`: CoreModel, reader-core, reader-preferences, translation and the UI kit all have Android counterparts. Readium products remain conditional on iOS and pinned to 3.11.1. `git diff HEAD` contains the package changes; production/test files are untracked, so they were read directly. No dependency or lower-target change was made during review.

## Commands and results

`scripts/kit-test.sh --disable-automatic-resolution --filter ReviewScratchTests` — final scratch run exited 1, with six passing tests and the two reproduced findings:

```text
✔ Test sessionPrecisionAndExtensions() passed after 0.006 seconds.
✘ Suite ReviewScratchTests failed after 0.006 seconds with 2 issues.
✘ Test run with 8 tests in 1 suite failed after 0.006 seconds with 2 issues.
Note: Some test targets reported failures:
  - FeatureReaderEPUBTests (Swift Testing)
```

After deleting the scratch file, `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests` — **exit 0**. Final lines:

```text
✔ Test "Added: footnote converter compact block boundaries" passed after 0.009 seconds.
✔ Suite EpubAddedParityTests passed after 0.010 seconds.
✔ Test "Added: import copies bytes and replaces the previous EPUB without a stale tail" passed after 0.014 seconds.
✔ Suite ImportedEpubFileAddedTest passed after 0.015 seconds.
✔ Test run with 122 tests in 21 suites passed after 0.015 seconds.
```

Only the existing ZIPFoundation manifest warning about deprecated watchOS `.v4` appeared; no EPUB source/test warning. Logs: `YabaiKit/.build/epub-review-scratch.log` and `epub-review-final.log` (ignored build artifacts). No package fetch/resolution was permitted.

Also ran `git status --short`, `git diff HEAD`, `git diff --check` (exit 0), source/declaration/test-name inventories and targeted source reads. `rg` was unavailable, so searches used Python/grep. No Android execution, simulator execution, full package suite or device/UI test was run in this review. Readium Kotlin behavior outside the supplied tests, real-book position generation, arbitrary legacy locators, timing/performance and screen integration remain unverified. The user's report of Claude's simulator build is not an independently observed result here.

## What IOS_PORT_PLAN.md should say

Slice 52 reviewed: existing Mac EPUB suite passes, 110 source tests accounted for (104 faithful at the permitted logic boundary, two adapted, four deferred); **two P2 HTML fallback defects remain**. Fix them and retain the failing cases before marking slice 52 complete. Record the direct EPUB parser and eager service-cache boundary; retain real-book, navigator, font and missing-file screen-integration checks for line 53. No plan, parity or design-system file was edited, and no phone parity checkbox should be marked from this review.
