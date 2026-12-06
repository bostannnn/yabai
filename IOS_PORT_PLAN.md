# iOS port plan

The live handoff for the native iOS port of yabai, started 2026-12-06. It holds the decisions, how the work is
run, the order of work, the parity checklist against the Android app, the open questions, and a log of what was
discussed. A new agent reads this file first and can continue from "Status" without the chat history.

## Rule: this file is kept current

Before a session ends it updates this file. That covers:

- **Status:** what was done, what is in progress, what is next.
- **Decisions:** every decision made or changed, with the date and the reason.
- **Discussion log:** what was talked through with the user and where it landed, in a few lines per topic, so
  the next agent does not reopen it. Include options that were rejected and why.
- **Open questions:** added when they come up, removed when answered.
- **Parity checklist** (`ios/parity/`): the lines that moved, and corrections found while porting.

The reviewing session (Claude) edits this file and `ios/parity/`. Codex does not; its report says what should
change, and the reviewer applies it.

## Status

**2026-12-06, session 2 (branch `claude/ios-coremodel-findings-6134db`, cut from `claude/funny-jang-2e7e67`)**

- Done: `CoreModel` fix round 2. All ten "To fix" findings in `ios/reviews/core-model.md` are fixed, with 15
  regression tests (`ReviewFindingsTest.swift`); 118 tests pass (2 disabled stubs). A second Codex session
  verified each fix and found no new problem (`ios/reviews/core-model-round-2.md`). `CoreModel` is accepted for
  now, with two items still in "To decide" and no Kotlin-generated fixtures yet (no Java runtime outside Android
  Studio on this Mac; see Open questions).
- This round was also the trial of Claude Opus as orchestrator; measurements in the discussion log.
- Next, in this order:
  1. Design the phone layout with the user (phase 1).
  2. The rest of the foundation (phase 2), starting with `CoreNetwork`; settle how the Kotlin side of fixtures
     runs in that slice.
- The comparison's working copies are in `/tmp/yabai-bakeoff/` and `/tmp/yabai-review/` and can be deleted.

**2026-12-06, session 1 (branch `claude/funny-jang-2e7e67`)**

- The approach and scope were decided, the docs, package skeleton, `kit-test.sh` and parity checklist written,
  Codex set up from the command line, and four models compared on `core:model`; GPT-6-Astra's port went in with
  the findings in `ios/reviews/core-model.md`.

## Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-12-06 | Native SwiftUI rewrite in `ios/` of this repository. | The readers are platform-specific either way and are the heart of the app; the Android app is not put at risk. Rejected: Compose Multiplatform (needs a deep refactor of the working Android app: replace Hilt, move Room to its multiplatform version, remove `java.*` from about 100 files; large comic pages are a memory risk) and sharing only the server clients through Kotlin Multiplatform (saves about 10k of 110k lines and adds a Gradle-plus-Xcode toolchain). |
| 2026-12-06 | iPhone only. No iPad layout. | The user's choice. The Android app was built for a tablet and never tested on a phone, so the phone layout has to be designed first (phase 1). |
| 2026-12-06 | The user's own device only, for now: a free Apple ID (Personal Team), re-signed every 7 days. No App Store, no TestFlight. | The user's choice. The user's phone is an iPhone 16 on iOS 27. |
| 2026-12-06 | Full feature parity with the Android app, except `feature:updates` (the APK updater). | The user's choice. The updater has no meaning on iOS. |
| 2026-12-06 | Minimum iOS 26. | The only device runs iOS 27; one version of slack costs nothing. Proposed by the session, not yet confirmed by the user. |
| 2026-12-06 | Codex writes the Swift; the Claude session writes briefs, builds, tests, reviews against the Kotlin and keeps the docs; the user judges feel on the phone. | The user's choice. Small fixes may be made by the reviewer directly when a round trip costs more than the fix. |
| 2026-12-06 | Codex runs from the command line with `-c model_provider=openai` (the user's ChatGPT sign-in), never through the Mac's default provider, and `~/.codex/config.toml` is not edited. | The default provider on this Mac is a work proxy (`stefania-models-subscription`); it also failed with a 502 on 2026-12-06. `ChatGPT.app` here is the Codex desktop app and shares the sign-in, so the command line reaches the same account without driving a window. No cap on usage (the user's word). |
| 2026-12-06 | Codex model: `gpt-6-astra` at high reasoning effort. Compare again (against `gpt-6.2-astra`) at the first SwiftUI slice, because the comparison only covered pure logic. | It was the most faithful to the Kotlin on one module, one run each; see "Model comparison". The margin over GPT-6.2-Astra is small. |
| 2026-12-06 | Cost rules: no Claude subagents without a stated cost and the user's yes; review by a second Codex session; fixtures for logic parity; one slice per session; one fix round per slice; a cheaper Claude model for routine review turns. The binding text is in `CLAUDE.md` ("iOS port"). | The first session used up the user's 5-hour limit, mostly on 12 Claude subagents. The user chose Codex to save Claude limits. Adopted by the user. |
| 2026-12-06 | Tolerance: parity is required on realistic library data. A difference that needs exotic input (decomposed accents, halfwidth forms, characters above U+FFFF, dates before 1582) is fixed when the fix is cheap and is not hunted for. | Most findings in the first review were of this kind and cost the most to find. Taken from the user's "adopt it"; the user can tighten it. |
| 2026-12-06 | One Swift package (`ios/YabaiKit`), one target per Android module, a thin app target (`ios/Yabai`). Tests use Swift Testing and every Kotlin test is ported. | Mirrors the Android module ownership, so `ARCHITECTURE_RULES.md` applies unchanged and a reviewer can put Kotlin and Swift side by side. |
| 2026-12-06 | The logic in the Android `app` module (sync services, auth helpers, coordinators, stores; about 30k lines with as many lines of tests) goes into a kit target `AppCore`, or into the per-server `Data…` target when it is server-specific. The Xcode app target only wires things. | The survey found most sync and orchestration code in `app`. In a package target it is tested on the Mac with `kit-test.sh`; in the app target it would need a simulator. Proposed by the session. |
| 2026-12-06 | The database starts at the shape of Room schema v37 with its own version counter from 1. The 37 Android migrations are not ported. | There is no older iOS install to migrate. |
| 2026-12-06 | Docs: this file, `ios/AGENTS.md` (rules Codex reads), `ios/parity/` (the checklist), `ios/reviews/` (open findings per target), and the iOS section of `CLAUDE.md`. Every session records decisions and discussions here. | The user's rule, so new agents do not forget or reopen anything. |

Library choices are proposals until the slice that first needs each one checks the current version and licence:
Readium Swift toolkit (EPUB), PDFKit (PDF), GRDB (SQLite), a zip library and a RAR library (comics), URLSession
(network), Apple's Translation framework plus DeepL (translation). Pure-logic targets take no third-party code.

## Model comparison (2026-12-06)

Each model ported `core:model` (31 Kotlin files, 3,468 lines, 80 tests) from an identical copy with the same
prompt and `ios/AGENTS.md`, at high reasoning effort, one run each. All four finished with their own tests
passing, so passing tests did not separate them. Each port then got a blind review against the Kotlin, and all
four got the same 16 probes built from the reviews' findings (14 with an expected value).

| Model | Time | Tokens | Source lines | Tests | Kotlin tests ported faithfully | Review grade | Value probes passed |
|---|---|---|---|---|---|---|---|
| GPT-6-Astra | 25 min | 176k | 4,895 | 103 | 78 of 78 portable | A− | 11 of 14 |
| GPT-6.2-Astra | 21 min | 184k | 3,603 | 91 | 77, 1 weakened | A− | 10 of 14 |
| GPT-6.2-Sol | 19 min | 237k | 4,202 | 94 | 78 of 78 portable | A− | 9 of 14 |
| GPT-6-Sol | 20 min | 187k | 2,382 | 87 | 76, 2 weakened | B | 4 of 14 |

What decided it:

- **GPT-6-Astra** missed only on exotic input: decomposed "ё", halfwidth katakana (all four missed that one) and
  the order of one set. Nothing on ordinary data. It mirrored every test file and was the slowest.
- **GPT-6.2-Astra** had the best error handling (throws instead of traps) and ordered enum maps, but two slips on
  plain data: it merged the Kavita and Stump container builders, so Stump containers gained locations, and it
  trimmed both ends where Kotlin trims one, which changes a description snippet.
- **GPT-6.2-Sol** was fastest but missed a plain-data case ("5th century BCE" is not seen as an era), the Greek
  final sigma, and string keys that differ only in Unicode form.
- **GPT-6-Sol** compared text by character cluster instead of UTF-16 unit throughout, parsed timestamps
  differently, squeezed the tests into five files and left a protocol default that silently does nothing.

Limits of this comparison: one module of pure logic and one run per model, so the gap between the top three
could be noise. Reviewers derived most Kotlin results by reading, not by running the Kotlin.

## How a slice runs

1. **Brief (Claude).** Names the owning Kotlin module, the Swift target, the files to create, what must not be
   touched, the tests to port, and what done means. The shape follows `CODEX_PROMPT_TEMPLATE.md`. Rules that
   apply to every slice live in `ios/AGENTS.md`, not in the brief.
2. **Code (Codex).** Run from `ios/`, so its sandbox can write nowhere else in the repository:

   ```bash
   STEFANIA_MEMORY=off codex exec -C ios -s workspace-write -c model_provider=openai -m <model> \
     -c model_reasoning_effort=high -o <report file> "<brief>" < /dev/null > <log file> 2>&1
   ```

   `STEFANIA_MEMORY=off` keeps the user's work memory tooling from writing digests of these sessions.
   Follow-up findings go to the same session with `codex exec resume <session id>`; the id is in the log.
3. **Review (a second Codex session).** Passing tests are not evidence of parity: in the model comparison all
   four ports passed their own tests and still differed from the Kotlin. So a fresh Codex session, which did not
   write the code, reviews the slice against the Kotlin by the "Reviewing" rules in `ios/AGENTS.md` and writes
   `ios/reviews/<target>.md` (a fix round writes `ios/reviews/<target>-round-N.md`, scoped to `git diff HEAD`
   and the coder's report, so the open findings are not overwritten). Same command as step 2 with a review brief. For logic modules the main check is
   fixtures (see `ios/AGENTS.md`), and the review covers what fixtures cannot.
4. **Check (Claude).** Run `ios/scripts/kit-test.sh` outside the sandbox, and later `xcodebuild` and the
   simulator, which Codex's sandbox most likely cannot run. Read the coder's report and the review, spot-check a
   few findings, and send all findings back in one fix round. No Claude subagents for this (see the cost rule in
   `CLAUDE.md`).
5. **Record (Claude).** Update Status, the parity lines and anything decided. Commit when the user has asked for
   commits.
6. **Phone (user).** Anything about feel, speed or layout is judged on the iPhone. The simulator is for
   correctness only.

A long Codex run goes in the background; never guess its result before it reports.

## Order of work

| Phase | What | State |
|---|---|---|
| 0 | Setup: docs, package skeleton, Codex route, model choice. | Done 2026-12-06 |
| 1 | Phone layout: settle each screen's Compact layout in `docs/design/system/` with the user, before any screen is coded. | Next |
| 2 | Foundation: `CoreModel`, `CoreNetwork`, `DataKavita` with its tests, `CoreDatabase`, `AppCore`, design tokens generated into Swift, the `YabaiUI` kit. | `CoreModel` ported and its findings fixed (round 2) |
| 3 | First slice on the phone: connect Kavita, library grid, open a CBZ, sync progress. Needs the Xcode project and signing. | |
| 4 | Readers: comics in full, EPUB (Readium), PDF, CBR, page curl. | |
| 5 | Library depth: home shelves, filters, sort, search, series and book pages, covers, paging. | |
| 6 | Downloads and offline reading, Grimmory, Stump, local files. | |
| 7 | Journal, lists, translation, settings, first launch. | |
| 8 | Polish and speed on the phone; whatever the checklist still shows open. | |

Repository plumbing, to do before iOS commits reach `main`:

- `.github/scripts/release-notes.sh` skips only Markdown and `docs/` commits, so iOS commits would show up in the
  Android app's "What's new". Make it skip commits that touch only `ios/`.
- `.github/workflows/ci.yml` runs the Android tests on every push. Skip them for iOS-only pushes and add a macOS
  job that runs `ios/scripts/kit-test.sh`.

## Android to iOS

| Android | iOS |
|---|---|
| Readium Kotlin toolkit (EPUB) | Readium Swift toolkit; the same concepts (publication, locator, preferences, decorations) |
| `PdfRenderer` | PDFKit, keeping the one-page-with-tap-zones reader, not PDFKit's continuous scroll |
| zip and junrar (CBZ, CBR), `BitmapFactory` | a zip library, a RAR library, ImageIO downsampling |
| Page curl, AGSL `RuntimeShader` | a Metal shader with the same geometry and commit rules |
| Room | SQLite through GRDB |
| Ktor, kotlinx.serialization | URLSession, Codable with the same JSON field names |
| WorkManager downloads | background URLSession, keeping the resume-after-completed-files rule |
| DataStore and SharedPreferences | UserDefaults |
| Android Keystore (DeepL key), stored sessions | Keychain |
| ML Kit translation, DeepL | Apple's Translation framework, DeepL |
| File picker with a kept permission | the Files picker; copy or bookmark is an open question |
| Haze blur | SwiftUI materials |
| System Dynamic theme (Android dynamic colour) | no equivalent; an open question |
| Per-theme launch splash | a static launch screen plus a first view in the theme's colours |
| Predictive back, process-death restore | the system back swipe, state restoration |
| APK updater | not ported |

## Parity checklist

The checklist lives in `ios/parity/`, one file per area, written from a read-only survey of the Android code on
2026-12-06. It is a first pass: the slice that ports an area re-reads the owning Kotlin module and corrects the
file. A line is ticked only when it is verified on the phone.

- `ios/parity/library.md`: home shelves, library grid, series and book pages, filters, sort, search, covers,
  navigation frame.
- `ios/parity/readers.md`: the shared reader frame, comics, PDF, EPUB, reader preferences, translation.
- `ios/parity/journal-lists-downloads-settings.md`: journal, lists, downloads, settings, first launch, local
  file import, the component kit, themes, and the updater parts that are dropped.
- `ios/parity/data-sync.md`: the three servers, the database, the domain model, startup and background work.

Each file ends with three lists worth reading before a slice: Android mechanisms that need another approach,
rules found only in tests or comments, and what the survey could not determine.

## Device and signing

From notes of an earlier iPhone project on this Mac (November 2026); re-check when phase 3 starts:

- Xcode 27.2 is installed and was set up; an iPhone was paired over USB with Developer Mode on, and a Personal
  Team build was signed, installed and run.
- The target's team is chosen in Xcode under Signing & Capabilities. The first signing may show a macOS dialog
  asking for access to the signing key, which the user answers.
- After the first install the phone may refuse to launch the app until the developer is trusted in
  Settings › General › VPN & Device Management. The phone must be unlocked and connected.
- A free account cannot use capabilities that need the paid programme. Check each capability the app wants
  (background downloads are fine; anything iCloud or push is not needed).

## Open questions

- **Bundle identifier and display name.** A free account needs an identifier nobody else uses.
- **Rotation.** Portrait only, or landscape too? The comics reader's Auto setting turns to two-page spreads in
  landscape; this belongs to the phone layout discussion.
- **System Dynamic theme.** iOS has no dynamic colour. Proposal: keep the entry and map it to Paper or Graphite
  by the system's light or dark appearance.
- **Imported files.** Copy them into the app (visible in the Files app, survives the original being moved) or
  keep a bookmark to the original, as Android does. Proposal: copy.
- **What stays of the updater.** Proposal: only the Version row in Settings › About.
- **Moving data from the tablet.** The servers hold the library and progress, but the journal history, own
  lists and reader settings are local to the Android app. Does the iPhone start empty, or is an export and
  import wanted?
- **Minimum iOS 26** needs the user's confirmation (see Decisions).
- **Commits and branches** for `ios/` work: per slice on a working branch, or another rhythm.
- **How the Kotlin side of fixtures runs.** `java_home` finds no runtime; Android Studio's JDK 21 (see `CLAUDE.md`)
  can run a Gradle test that writes JSON. Codex's sandbox likely cannot run Gradle, so Claude runs it and Codex
  writes the Swift side. To settle in the next logic slice.
- **Disk space.** 12.2 GB was free on 2026-12-06, which is tight for Xcode builds and simulators beside the
  Android build.

## Discussion log

**2026-12-06, session 1**

- The user asked whether the app can be ported to iOS and whether Codex can do the coding with Claude only
  reviewing. Survey: about 110k lines of Kotlin in 24 modules and 68k lines of tests; only the models and the
  three server clients (about 10k lines) are free of Android.
- Three approaches were laid out; the user chose the native SwiftUI rewrite, iPhone only, own device, full
  parity, in an `ios/` folder.
- Codex: the terminal command failed twice through the Mac's default work proxy and worked at once through its
  own provider. The user asked to use the ChatGPT app; it turned out to be the same Codex with the same sign-in,
  so the command line is used and the window is not driven.
- The user set no usage cap and asked which model is best: GPT-6-Astra, GPT-6.2-Astra, GPT-6-Sol or GPT-6.2-Sol.
  A comparison on one module (`core:model`) was started to decide by result, not by description.
- The user asked for a working doc so new agents forget nothing, and for a rule that docs are updated with the
  current plan and what is discussed. That rule is the first section of this file and is in `CLAUDE.md`.
- Agreed order: write the docs, settle Codex, then design the phone layout.
- The user gave the phone: iPhone 16 on iOS 27.
- Four survey agents read the Android code and produced the parity checklist in `ios/parity/`. Things the
  surveys turned up that change the plan: most sync and orchestration logic sits in the Android `app` module
  (hence `AppCore`); the EPUB reader has no user highlights or bookmarks to port; `HOME_SHELVES_PLAN.md` is out
  of date (shelves are computed on the device); the design system already defines a Compact layout for most
  screens, including reader panels as bottom sheets and a drawer for navigation.
- Phone layout topics queued for the discussion: drawer or tab bar for navigation; portrait only or rotation;
  the default cover size on a 393-point-wide screen; how the reader's edge tap zones and page swipes live with
  the system back swipe and the home indicator; which iOS habits to adopt (sheet detents, context menus,
  pull to refresh, haptics, Dynamic Type) where the design system is silent; the System Dynamic theme.
- **Cost.** This session used up the user's whole 5-hour limit. The Claude side cost far more than Codex: 12
  subagents (4 surveys, 4 blind reviews, 4 probe runs, about 2.9M tokens) against about 0.8M tokens for the four
  Codex runs. The user chose Codex to save Claude limits, so this was the opposite of what they wanted. The
  survey and the model comparison are one-time costs, but the review loop as written in "How a slice runs" would
  repeat the problem. Proposed and adopted by the user the same day (now in Decisions, "How a slice runs",
  `CLAUDE.md` and `ios/AGENTS.md`); how the Kotlin side of the fixtures is run is still to be settled in the
  first slice that uses them:
  - no Claude subagents unless the cost is stated and the user agrees;
  - the independent review is a second Codex session, not Claude agents; Claude reads the two reports, runs the
    tests and spot-checks;
  - for logic modules, parity is checked by fixtures: run the Kotlin once to dump inputs and outputs to JSON,
    and have the Swift tests read the same files;
  - a tolerance for exotic Unicode input, set by the user, so reviews do not hunt for it;
  - one slice per session, started fresh from this file; routine review turns on a cheaper Claude model.

**2026-12-06, session 2: CoreModel fix round, and the trial of Opus as orchestrator**

- The user wanted to know whether Claude Opus is enough to orchestrate a slice under the cost rules. One slice was
  run exactly by "How a slice runs": fix `ios/reviews/core-model.md` items 1 to 10.
- Coder (Codex `gpt-6-astra`, high effort, fresh session from `ios/`): 10 of 10 fixed, 15 tests added, 118 pass;
  9 minutes, 164k tokens. It left logs in `ios/test-results/`, which were deleted.
- Reviewer (fresh Codex session, same model, brief scoped to the fix round): 0 problems, 2 test-coverage notes
  (the `periodBounds` fallback has no test; the finding 4 order tests can pass by chance against the old code),
  neither a bug; 5 minutes, 103k tokens. It ran 9 scratch tests and deleted them.
- Claude checked: `kit-test.sh` outside the sandbox (118 pass) and read findings 6, 7 and 9 against the Kotlin
  (whole-input regex; `java.util.Calendar` field-set-then-add for the daylight-saving gap; the lazy index keeps
  the last entry like `associateBy` and stays out of equality). All agree. Fix rounds needed: 0.
- Claude cost: about 20 tool calls over 4 turns, no subagents; context ended near 120k tokens, of which about
  45k is fixed overhead (system prompt, skills, MCP tools). Total billed tokens are not visible to the session.
- Process notes: the briefs were short because `ios/AGENTS.md` carries the rules; the reviewer brief pointed at
  `git diff HEAD` and the coder's report, which kept it scoped. Unclear: "How a slice runs" step 3 said the
  reviewer writes `ios/reviews/<target>.md`, which would overwrite the open findings in a fix round; a round
  file (`<target>-round-N.md`) was used and step 3 now says so. `CODEX_PROMPT_TEMPLATE.md` is named in step 1 but a fix-round
  brief does not need its shape. Fixtures could not be used: no Java runtime is found by `java_home`.
- Judgment: comfortable for Opus. A fix round on a pure-logic target with a precise finding list is mostly
  waiting for Codex and reading two reports. Harder slices for the orchestrator: SwiftUI screens (judging
  against the design system and the phone needs screenshots and the simulator), readers with Readium or Metal,
  and anything where the reviewer and coder disagree and Claude has to settle it by reading a lot of Kotlin.

