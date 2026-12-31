# Android reuse audit — 31 December 2026

**The next optimisation should be to make the good implementation easier to find and harder to bypass.** The cover has the right ingredients already. It has one public entry point, an implementation that owns the difficult behaviour, tests for that behaviour and a rule that catches somebody writing another implementation.

I would apply that pattern to another dozen parts of the app, starting with formatting, reader preferences, library calculations and common controls.

## 1. Findings

### The numbers

| What I counted | Result |
|---|---:|
| Android project modules, including JVM modules | 32 |
| Production Kotlin files | 1,202 |
| Production Kotlin lines | 151,437 |
| Files over 300 lines | 85 |
| Files over 500 lines | 24 |
| Production Kotlin in `app` | 24,069 lines in 168 files |
| App controllers and coordinators over the 250-line limit | 7 |
| Direct `BookCover` calls | 25 in 23 files |
| Direct jacket rendering outside `feature:library-covers` | **0 found** |
| Kit functions with no production caller | 10 |
| Production Kotlin files outside the cancellation rule's coverage | 149 |

I checked the production and test sources across every module, compared repeated blocks with and without renamed identifiers, followed callers, and checked the kit and the November plan against the current checkout.

The numbers describe this checkout. This was a static, read-only audit. I changed no files and ran no builds, tests, emulator or network requests. The tests below are existing evidence and proposed verification, not claims that they passed today.

### Where I would start

| Rank | Opportunity | Repetition | Size | Risk |
|---:|---|---|---|---|
| 1 | Counts, clocks and small collection helpers | 11 book-count branches, 6 clocks, 2 helpers repeated 3 times each | Small | Low |
| 2 | Comic reading preferences | Two parallel implementations across at least 5 pairs of files | Medium | Medium |
| 3 | Test setup and server fakes | 11 copies of one app setup, 2 copied catalog fakes, repeated API stubs | Medium | Low |
| 4 | Library calculations and journal pace | 2 pace implementations, 2 presentation calculations, 3 SQL orderings | Medium | Medium |
| 5 | Settings rows, sheet actions and editor controls | 9 switch compositions, 3 Done buttons, 2 delete flows | Medium | Low–medium |
| 6 | Server connection and sync plumbing | 2 nearly parallel coordinators and 2 identical background-work bridges | Medium | Medium |
| 7 | Reader gestures and overlays | 2 end-swipe calculations, 2 zoom-pill hosts | Small–medium | Medium |
| 8 | Room catalog mapping | 3 item projections, 3 comic and 3 book metadata decoders | Medium | Medium |
| 9 | Pending uploads and progress mapping | Several definitions of pending, 2 snapshot conversions | Medium | High |
| 10 | Comic preview loading | 2 preview schedulers, repeated priority and cancellation machinery | Large | High |

Size means the likely scope of the extraction. Risk means the chance of accidentally changing behaviour. The rankings favour useful reuse with an inexpensive proof.

**The November review is largely implemented.** Steps 1–5, including the shared server timestamp parser, atomic writes, application scope, ordinary comic prefetch, connection controller, dirty-progress push loop, cover repositories, credential stores and reader lifecycle, should stay closed. Step 6 still has substantial work. Step 7 is a separate release-hardening job.

The current third server is **BookOrbit**. Stump is gone. Several architecture and build instructions still describe an earlier project.

---

## 1.1 The cover is a working example

`feature/library-covers/BookCover.kt:21–90` owns selection of the jacket, cached URL, visibility, variant and rendering path.

The two raw Coil drawing calls are inside its module:

- `LibraryCover.kt:175–209` retains the last painter while another image arrives.
- `LibrarySeriesStack.kt:50–59` loads the issues behind a series cover through the same request builder.

`BookCoverRuleTest.kt:8–29` prevents features from calling the internal renderers or drawing book jackets directly. `BookCoverTest`, `LibraryCoverImageRequestsTest` and `LibraryVisibleCoverPrefetcherTest` check important parts of the contract.

**One adjacent exception deserves attention.** `feature/library/LibraryCoverPalette.kt:62–70,85–126` builds another Coil request to obtain colours. It already obtains its URL through `LocalBookCoverPolicy`. Its small software bitmap, exact sizing and disabled memory cache serve a different purpose from displaying a jacket.

Move the sampling request and palette cache into `library-covers`, expose the swatches through its contract and preserve the existing cache filenames. `LibraryCoverPalette.kt:125` can also use the existing `Hashing.kt:17` hex encoder without changing its SHA-1 digest.

**Medium, medium risk.** No visual change. Check for extra decodes, cache misses and a flash of the wrong colour. There is no evidence here of a screen bypassing the shared jacket loader.

---

## 1.2 Repeated UI

The kit is already widely used. I counted **72** `AppSettingsRow`, **39** `AppPanelHeader`, **15** `AppBookRow`, **24** `LoopDetailSheet` and **9** `AppAdaptiveSheet` calls in app and feature code.

Most remaining duplication sits one level above these components. Agents assemble the same combination of primitives again.

File references below omit the common package directories and `.kt`. **†** marks a visible or interaction change requiring the owner's decision and a design page before implementation. Unmarked extractions should leave the app looking and working as it does today.

| Finding and evidence | What to share and what to preserve | Size / risk |
|---|---|---|
| **9 switch compositions.** `WhatListsShowsSheet:143`, `ListBooksHeading:192`, `UserListPage:171`, `LibraryPagesFilterSection:162`, `TranslationSettingsContent:76`, `AppUpdateSettingsRows:91`, `LibraryCoverLook:42`, `ReaderSettingsPanel:194`, `ThemeSettingsPage:66`. | Six are settings rows with a switch. Three are custom rows. Add `AppSwitchRow` to the kit with an explicit enabled state, label, supporting text and icon. Preserve which element owns the click. Some switches have their own handler, others are decorative. Unifying their accessibility behaviour is a separate † decision. | M / medium |
| **3 Done buttons.** `LibraryTagSortSheet:198–206` and `ListsOverviewControls:93–102` are effectively identical. `ListBooksHeading:198–204` differs slightly. | One kit sheet footer action. `LoopPrimaryAction` already exists at `LoopBookControls:124`, but has different depth, width and check glyph. Preserve the current variant or approve a single appearance †. | S / low |
| **2 list deletion flows.** `SmartListEditor:204–208,268–284`, `UserListEditor:179–185,209–225`. | One `ListDeleteConfirmation` and trigger in `feature:lists`. The noun and server consequences are genuine differences. Keep the existing `ListDeleteActions`. | S / low |
| **2 hand-managed sheet exits.** `LibrarySourcePicker:43–48,71–78`, `TranslationLanguageMenu:41–61`. | Use the kit's `dismissThen` contract, `AppSideSheet:71–103` and `AppSheet:168`. The source picker calls dismiss and then the action. Translation substitutes the choice for dismiss. Preserve that distinction. A canceled close must never deliver a stale choice. | S / medium |
| **3 journal book-row assemblies.** `JournalDaysList:175–195,210–227,237–245`. Also 2 sync-row assemblies at `SyncStatusSettingsPage:189,287`. | Keep `AppBookRow`. Add a journal-local day row with time, mark and trailing slots, and a settings-local sync row. Keep TalkBack text, row actions, ratings and missing-cover handling. | S / low |
| **2 alphabet drag controls.** `LibraryNavigationControls:49–148` versus kit `AppLetterStrip:45–135`. The former also serves `LibraryFilterFacetPage:175` and `LibraryGridOverlays:123`. | Share hit testing and gesture tracking in the kit. The library fills the available height with actual string sections. Lists has fixed letters, missing-letter lookup and a bubble. Those differences are real. Replacing the library control wholesale needs †. | M / medium |
| **2 Lists pile render loops.** `ListsScreen:155–189`, `ListsTabletDrawer:115–155`. | Extract `PlacedListsCellContent` in Lists. Both animate, pad and dispatch the same cell types. Keep grid and lazy-list measurement, per-column scroll, clearance and traversal order separate. | S / medium |
| **3 skeleton-line drawings.** `LibraryBookDescription:74–91`, `LibraryGridPlaceholderCard:32–49`, `TranslationPanelContent:472–480`. | Add a kit skeleton line using the existing `AppSkeleton:21` pulse. Allow the caller to own the shared animation and reserve its exact dimensions. | S / low |
| **2 headers around the same header.** `UnifiedReaderTopBars:156–169` → `LibraryBrowseTopBar:13–27` → `AppTopBar:49`. | Remove the two pass-through containers and call the kit directly, preserving the scrim and surface defaults. | S / low |
| **2 cover-mark implementations.** `ReadingCoverMark:15–34`, `library-covers/LibraryReadStatusBadge:16–35`. | Share the priority of series count, downloaded sign and spoken description in `library-covers`. Grid status glyphs, ratings and fallback semantics differ. Keep them as presentation choices. | M / medium |

### Places where the kit is bypassed or hard to discover

These are the places most likely to produce another twin.

| Existing piece | Current alternative | Recommendation |
|---|---|---|
| `AppBookRowNumber`, `AppBookRow:80` | `UserListEditor:257–266` draws a padded, coloured number | The page describes the kit number. The editor uses leading zeroes and accent colour. Decide which treatment is intended †. |
| `AppStatusPill`, `AppStatusPill:35–62` | `SyncStatusSettingsPage:291–296` writes Waiting or Failed directly | The component page calls for a dot and whole-word fallback. The sync page specifies text at the end. Resolve the discrepancy before changing it †. |
| `AppSliderRow`, `AppFormRows:155` | `EpubTypeSection:133–177` recreates the label, value, slider and step buttons | Extend the kit with a reader variant. Retain the reader slider, typography, value semantics and step limits. M / medium. |
| `LoopJackets`, `LoopJackets:44` | `LibrarySourcePicker:63–69`, `EmptyDownloads:54–59` hand-position overlapping jackets | Allow explicit overlap and empty artwork in the kit. Preserve order and size. S / low. |
| `AppEmptyState`, `LoopEmptyMessage` | `EmptyDownloads:36–81`, `ListBooksHeading:235–255`, `SmartListEditorParts:312–315`, `TranslationLanguageMenu:84–86` | Extract the two plain panel messages together. Keep the expandable Downloads invitation and the list-specific explanations. A common visual replacement needs †. |
| Shared sheet headings | `LibraryTagSortSheet:155–163` and local `DeviceLanguagesSheet:89` headings | Check whether they are a page heading, sheet label or a heading with a count. Add the missing variant to the kit before replacing them †. |

The controls for reading status are a particularly good precedent. `ReadingStatusPicker.kt:39–81` already handles three placements. `LibraryStatusPicker.kt:22–44` provides the glyph mapping used by the filter, byline and cover. Protect this work with a rule now.

### Similar UI that should remain different

- **Piles.** Library's `AppCoverPile`, Journal's `AppCardPile` and Lists' folder drawer represent different physical arrangements. Share the animation and placement utilities where appropriate. A universal pile would complicate all three.
- **Progress.** `AppProgress.kt:71–100` is the ordinary meter. `LibraryPileWords.kt:143–163` draws chapter or issue segments, handles narrow widths and mirrors RTL. `CoverCachePage.kt:157–170` represents individual cache outcomes. These require distinct rendering.
- **Reader recovery.** `ReaderFailureActions.kt:16–81` already delegates to `ReaderRecovery`. Keep the separate actions for missing files, reconnecting and downloading again.
- **Reordering.** The three editors already use `AppReorderHandleIcon`, `rememberAppReorderState` and `movedItem`. The November fix holds. The different menus for moving an item to the top, changing source order and moving a filter are legitimate.

---

## 1.3 Repeated logic

### The cheapest extractions

| Copies | Evidence | Shared owner and preserved behaviour | Size / risk |
|---:|---|---|---|
| 3 | `AppLibraryStateRecomputeCoordinator:372`, `LibraryDerivedStateComputer:572`, `LibraryShelvesStateComputer:171` | One `IdentityBox` in `core:common`. Preserve reference equality and identity hashing. Structural equality could make the library recompute expensive or stale. | S / low |
| 3 | `AppComicReaderModeController:124`, `AppComicReadingDirectionController:124`, `ComicsReaderSessionAdapter:361` | One `Map.mapNotNullValues` in `core:common`. Identical implementation. | S / low |
| 11 | Book-count labels listed in Appendix A | One pure count formatter in `core:model`. Preserve grouped and plain numbers, plus the Lists-specific zero label. | S / low |
| 6 | `SettingsFormatting:16,37`, `JournalDaysModel:82`, `JournalOverviewModel:141`, `JournalRead:84`, `DownloadsSheetModel:90` | One `clockLabel` in `core:model`, with a zone parameter. Keep today/yesterday and heading decisions with callers. | S / low |
| 2 | `AppReaderModule:60–74,78–92` | One document URI resolver and one factory for the wrapped reader session store. Preserve local → downloaded → server-cache lookup and the lifetime of each wrapper. | S / low |
| 2 | `KavitaDtos:461–519` | One Kavita page-number conversion. Both clamp unfinished progress below the terminal page. Preserve the extra rejection of a finished catalog update with no known length. | S / low |
| 2 | `KavitaCatalogSyncService:114–125`, `GrimmoryCatalogSyncService:119–130` | One `runCatalogWorkWithProgress` in `source:core`. Preserve dispatcher, channel order, completion and cancellation. | S / medium |

The clock work should leave `shortDayLabel` alone. November already solved that problem. The remaining difference is that `JournalFinishedLists:183,200` uses the device locale while `JournalFormatting:40` and `EpubHighlightsSheets:210` use US month names. Changing the language the owner sees needs †.

### Progress and time left

**The best example of a tested helper being bypassed is reading pace.**

`core/model/JournalReadingPace.kt:12–33` and `feature/library/LibraryPileComputer.kt:88–113` implement the same forward-reading calculation, five-minute minimum and 2% minimum. The library sensibly accumulates sessions by book once. Calling the existing helper for every book would reintroduce repeated scans.

Extract a `ReadingPaceAccumulator` into `core:model`. Have both implementations use it. Keep the library's index and invalidation.

`JournalReadingLogModel.kt:88–109` has a genuinely different rule. It computes a rate from visits and requires half an hour. Reuse the arithmetic if useful, keep its eligibility rule.

**Small–medium, low risk.** No visible change. `LibraryPileModelTest:37,73` already checks both the work avoided and agreement with the model.

There are also **four ways to turn progress into a percentage**:

- Library rounds, `LibrarySupport:38` and `AppProgressSummaries:133`.
- EPUB rounds a clamped double, `EpubProgressLabels:6–8`.
- The reader dock reserves 100% for the known final page, `ReaderSlider:107–124`.
- Journal uses truncation for some historical labels, `core/model/JournalModels:481–485`, and a finished-aware 99% ceiling in `JournalDaysModel:189–196`.

Share the formatting operations in `core:model`, with named rules for rounding and completion. Keep `readerDockProgress` as the reader's owner. `JournalFormatting:16–27` appears to have no production caller and should be checked for removal first.

**Medium, medium risk.** Making every percentage identical would change reported progress †. No such change belongs in the extraction.

### Reading preferences and ViewModel plumbing

The most substantial straightforward duplication is the pair of comic settings.

| Direction | Reader mode |
|---|---|
| `ComicReadingDirectionPreferencesStore:17–93` | `ComicReaderModePreferencesStore:22–98` |
| `ComicReadingDirectionNormalization:7–61` | `ComicReaderModeNormalization:7–61` |
| `ComicReadingDirectionResolver:11–42` | `ComicReaderModeResolver:6–37` |
| `AppComicReadingDirectionController:25–131` | `AppComicReaderModeController:25–131` |
| `ComicReadingDirectionLibraryRows:13–29` | `ComicReaderModeLibraryRows:9–25` |

Both inherit a library value, optionally override a series and an item, remove redundant overrides and wait for preferences to hydrate before reconciliation.

Put the inheritance and reconciliation algorithm in `feature:reader-preferences`. Keep the two typed settings, keys and defaults (`LTR` and `Paged`). Share the observer and write sequence through a small collaborator. Reuse the settings-side library sorting function.

There are another **seven DataStore retry blocks**. The four reader stores form two pairs. The other three are in `LibraryBrowsePreferencesStore:97`, `SourceNavigationPreferencesStore:67` and `SettingsPreferencesStore:68`. Share the retry-on-IO operation only. An unread preference, an empty fallback, a last-known value and a hydrated value have different meanings.

**Medium, medium risk.** A bad consolidation can erase an override at startup or write fallback settings over saved ones.

The app also forwards the same five connection form events through `SourceStartRoute:125–129`, `AppViewModel:769–803`, `AppRemoteSourcesCoordinator:22–48` and `RemoteSourceConnectionForm:9–35`. Bind the source and callbacks once in a form-actions object. Keep the actual edit rules in the existing form.

### Library, sorting and database

| Repetition | Extraction | Size / risk |
|---|---|---|
| `LibraryDerivedStateComputer:68–125,161–213` repeats the quick and complete presentation calculation | One projection builder in `feature:library`. Retain the quick path's missing badges, the paged path's skipped sort and the existing commit boundary. | M / medium |
| `LibraryDerivedStateComputer:283` and `RemoteDownloadActionAvailability:66` expand downloading IDs twice | One expansion function taking an item lookup and membership lookup. Preserve the indexed path. | S / low |
| `LibraryFilterSheetModel:100,118,135` and `LibraryFilterFacetCounts:37` repeat the panel-to-field map | One typed facet description in `core:model` for the ten text dimensions. Keep ID matching, name matching and non-text panels distinct. | M / medium |
| `LibraryAlphabetRail:43–58`, `LibraryNavigationControls:202–217`, `LibrarySupport:209–218`, `LibraryFilterSheetModel:283–289` | One section key and ordering helper in `core:model`. Keep the different treatment of empty values and multi-character uppercase results explicit. | S / medium |
| `RemoteCatalogDao:161–181,208–229`, `LibraryFilteredGridRootsQuery:28–35,54–59` | Shared SQL ordering and last-read join fragments in `core:database`. Preserve the filtered query's source restriction, explicit-reset exclusion and stable order. | M / medium |
| `RemoteCatalogEntityMappers:102,130,210` and metadata decoders at `285,316,347,372,397,426` | One shared item assembler and metadata decoder. Preserve projection-specific absent fields and the intentionally light badge projection at `244`. | M / medium |
| `JournalStateComputer:361–379` and `JournalOverviewModel:206–218` | One journal facet aggregation helper for distinct sorted IDs and descending counts. | S / low |
| `JournalStateComputer:425–445,456–474` | Reuse the existing catalog match-key builder for all candidate titles. | S / low |

Two natural sort implementations deserve a warning. `LocalDocumentSupport:163–201` orders archive names using integer runs. `LibraryBrowseItems:92–138` orders issues using decimals and handles missing labels. A shared token comparison engine is possible, but adopting one ordering for both could change the order of pages or issues †. Leave this until the distinction has tests.

---

## 1.4 The three servers

The source split has worked. The remaining duplication is mostly inside the adapters around the shared code.

| Concern | What remains | Recommended boundary |
|---|---|---|
| Sign-in and refresh | `AppKavitaCoordinator:16–149`, `AppGrimmoryCoordinator:15–132` repeat form extraction, invalid states, refresh preparation and active connection construction. `AppBookOrbitCoordinator:48–96` has a separate API-key and sign-in revision contract. | Extend `source:core/RemoteCoordinatorSupport` with a typed preparation helper. Keep API-key validation, account matching and request creation per source. M / medium. |
| Saving a successful session | `AppGrimmoryCoordinator:146,217` and `KavitaSessionSaving:42–70` repeat the adapter to `persistRemoteSession`. | First remove the two Grimmory copies locally. Share conversion plumbing only where fallback and renewal rules agree. S / medium. |
| HTTP rejection | `KavitaApi:707–727`, `GrimmoryApi:732–750` have the same Ktor exception/status check around different error builders. | One `core:network` status check taking source-provided exception and message functions. Keep the existing error text and typed exceptions. S / medium. |
| Paging | BookOrbit catalog and series both validate page, stable total, overflow and premature emptiness at `BookOrbitCatalogApi:75–92`, `BookOrbitLibrarySeries:62–75`. History and sessions repeat related checks at `BookOrbitHistoryPages:12–41`. | One BookOrbit page validator in `data:bookorbit`, with separate cursor rules. Preserve one-based pages, offsets, duplicate checks and partial-result behaviour. M / medium. |
| Progress sync | `KavitaProgressSyncService:27–96`, `GrimmoryProgressSyncService:28–101` repeat session lookup, failover and failure wrapping. | Share the execution envelope and failure classification in `source:core`. Keep remote-clear decisions and renewal persistence per server. M / high. |
| BookOrbit error mapping | `BookOrbitAccess:53`, `BookOrbitFailures:17`, `BookOrbitQueue:52`, `BookOrbitReconciliation:56`, `OrbitHighlightChecks:44` interpret the same read-only error. | Name the error-code predicate once and the HTTP-403-plus-code predicate separately. Keep the five recovery actions local. S / medium. |
| Status mapping | Grimmory uses `PAUSED` and BookOrbit uses `ON_HOLD` in their respective `ReadingStatusWriter:16–22,21–27`. Grimmory progress and historical journal completion also differ at `GrimmoryProgressParsing:35` and `GrimmoryJournalSyncSupport:584`. | One source-owned bidirectional mapping per server, with separate historical aliases. Tests must pin the distinct meanings. M / high. |

**Do not build a universal server client.** Kavita's page-header negotiation (`KavitaPagination:30–58`), Grimmory's session-page fingerprints (`GrimmoryApi:477–495`) and BookOrbit's early-stopping incremental fetch (`OrbitLightPages:70–89`) protect against different faults.

Likewise, Kavita proactively renews tokens, Grimmory refreshes them differently, and BookOrbit can hold its queue or refuse replay (`BookOrbitQueue:37–66`). The November timestamp and retry helpers are already in active use. Keep those owners.

### Pending uploads and downloads

This is where duplication is most likely to become a data-loss bug.

- **Pending** currently means DIRTY or FAILED in `AppPendingRemoteSync:189–195`, `KeepUploadsOnDeviceUseCase:47`, `BookOrbitGoneUploads:48`, `ProgressUploadLock:28` and `DiscardUnsentReadingUseCase:69`. `JournalStore:138` repeats it on stored strings. Add one model predicate and one stored-state equivalent. Preserve DIRTY-only sending rules.
- **Pending keys and rows** traverse progress, journal events, entries and sessions separately in `AppPendingRemoteSyncKeys:14–64` and `AppPendingRemoteSync:95–150,197–241`. Share the artifact description. UI grouping, missing-book eligibility, revision checks and automatic retry fingerprints must remain separate.
- **Progress snapshots** are converted twice in `source/core/ReaderSessionProgressStoreAdapter:112–123` and `PendingProgressPush:31–41`. The latter omits `setAsideAtSave`. This is a concrete divergence. I found no proof of a current failure from it. Pin its effect with a test before choosing whether to carry that field.
- **Download scheduling** repeats the queued, paused-connectivity and running set in `RemoteDownloadQueueController:371–375` and `RemoteDownloadWorkerRunner:40–44`. Share this set in `feature:downloads`. Keep the separate cancellation set at `RemoteDownloadWorkerRunner:164–169` and the display grouping at `DownloadsSheetModel:23–37`.

The download set is **small / low risk**. Pending-upload consolidation is **medium / high risk**. Users should see no change in count, retry frequency, discarded edits or the books marked as read.

---

## 1.5 Readers and comic loading

| Copies | Evidence and proposal | Size / risk |
|---:|---|---|
| 2 | `ComicEndSwipe:16–17,81–87`, `EpubEndSwipe:56–75`. Move the shared direction, 48 dp threshold and 1.2 dominance calculation into `reader-core`. Keep EPUB text-selection detection and comic multipointer handling local. | S / low |
| 2 | `ComicZoomPill:27–60`, `PdfReaderEntry:162–187`. Extract a reader-core overlay host for dock clearance, fade and bottom placement. Preserve the comic dark treatment and the two reset implementations. | S / medium |
| 2 | `EpubReaderPreferencesSheet:22–81`, `EpubReaderPreferencesPane:37–68`, forwarded again in `EpubReaderEntry:194,636`. Use one immutable EPUB settings model and typed actions. | M / low |
| 2 | `LocalComicPageLoader:866–887`, `RemoteComicPageSource:906–936`. Share preview version increment, distance ordering and trace labels in reader-comics. | S / low |
| 2 | `LocalComicPageLoader:267–354`, `RemoteComicPageSource:345–430`. Extract preview-job retargeting and cancellation after testing priority changes and visible work. | M / high |
| 3 | `LocalComicPageLoader:530`, `RemoteComicPageSource:502,559`. Similar cancellation of background requests under a lock. | Share only the operation of collecting cancelable requests. Generation checks, cache identity, visible work and lock ownership stay separate. L / high. |

The existing `ReaderZoomViewportState` already owns zoom mathematics. `ComicPageViewportState:35–66` delegates to it. Its format-specific layout and whole-page spring are valid specialisations.

I would leave the last two comic jobs until the earlier extractions have landed. Their acceptance criterion includes request counts and cancellation behaviour. A shorter file alone would prove little.

---

## 1.6 Tests repeat too

There is a particularly good return here because the production behaviour cannot change.

- `AppCatalogStateCoordinatorTest` constructs `AppLibraryStateAssembler` **11 times** at `94,196,315,440,563,693,823,938,1017,1122,1206`. Extract a test harness with explicit overrides for the source, hydration and local state.
- `AppViewModelTestSupport:715` and `source/kavita/KavitaTestSupport:11` carry the same `FakeKavitaCatalogSyncer`. `AppViewModelTestSupport:765` and `source/grimmory/GrimmoryTestSupport:7` do the same for Grimmory. Give each source a test fixture shared with app tests. Preserve the token-renewal callback and delayed-sync gate.
- `KavitaPageSourceTest:745`, `KavitaProgressSyncSupportTest:657` and `KavitaCoverRepositoryTest:209` repeat the default API methods. Provide a source-local test API that fails on unexpected calls. Each test overrides what it exercises.
- `JournalOverviewModelTest:185–234` and `JournalReadingModelTest:302–351` have almost identical event, session and time factories. Move them to `JournalTestData.kt`.
- `AppViewModelTest` is 3,470 lines. Start with the issue fixtures at `2339,2385,2435`. Keep `createViewModel()` as the one entry point and preserve `clearViewModel()` teardown.

**Small–medium, low risk.** Keep fakes in test source sets. Avoid a single project-wide fake with permissive defaults that lets an unexpected network call pass unnoticed.

---

# 2. Make reuse the only way

An agent can obey every current rule and still write a new `Row`, `Box`, `Text` and `clickable` combination that reproduces a kit control. That is the gap to close.

I would use four layers, in this order.

## 2.1 Build-breaking rules

First, make implementations private or internal wherever possible. An inaccessible constructor or renderer is stronger than a source-text check. Expose one public component or helper, then guard the few ways around it.

| Proposed rule | Exact condition that fails the build | Upkeep |
|---|---|---|
| **`ProductionSourceRootsRuleTest`** | Every included production module must be discovered by the rule scanner. Add `source/*` to `SuspendRunCatchingRuleTest:21` and cover future production source sets. Check the discovered modules against `settings.gradle.kts`. | Very low |
| **Extend `BookCoverRuleTest`** | Outside `library-covers`, reject the jacket renderer names, jacket Coil painters, cover-data request builders and direct cover image-loader execution. Include aliases and qualified references. Allow the current palette sampler by exact declaration until moved. | Low |
| **`KitControlRuleTest`** | Reject new `AppSettingsRow` calls containing a trailing `AppSwitch` once `AppSwitchRow` exists. Reject hand-built sheet Done buttons matching the action colours, check icon and footer placement. Reject new reader slider/stepper assemblies outside the owning controls. | Medium |
| **`KitSheetRuleTest`** | A new adaptive/detail sheet must use a kit header, an approved header-hosting wrapper or a recorded headerless variant. Reject new remembered pending callbacks that are assigned immediately before dismiss. | Medium |
| **`ReadingStatusRuleTest`** | Reject new mappings from `LibraryReadingStatus` to icons outside the glyph owner, new menus iterating reading statuses outside the picker, and direct cover-status drawing outside the approved mark owners. | Low |
| **`SharedFormattingRuleTest`** | Reject new `HH:mm` constructors, direct book singular/plural branches, duplicated reading-pace constants and new percent-to-string arithmetic outside the named formatter owners. Allow wire formats, diagnostics and charts by specific declaration. | Low–medium |
| **`SharedLogicRuleTest`** | Reject another declaration of `IdentityBox`, `mapNotNullValues`, natural-sort tokens for the same policy, comic preference reconciliation and shared page-order helpers outside their owners. Reject new copies of the DIRTY-or-FAILED predicate after migration. | Low |
| **`AppOwnershipRuleTest`** | Reject new source-specific policy branches in app presentation and session code, new behavioural DI provider bodies, and growth of the seven oversized coordinators without an approved extraction record. | Medium |
| **`ReuseIndexRuleTest`** | Fail if a registered symbol disappears, moves without updating the index, has no valid owner, names a missing design page or introduces a public kit composable without an index entry or explicit internal-use classification. | Low |
| **`DuplicateBlockRuleTest`** | Flag new production clones of at least 12 substantive statements or 100 Kotlin tokens across declarations, after normalising whitespace, comments and local variable names. Start as a review report. Promote high-confidence matches to failures after one release. | Medium–high |

For the structural checks, use a small Kotlin syntax-tree scanner in test tooling. The existing regular expressions are suitable for simple imports and literals. Nested lambdas, aliases, strings and comments make them unreliable for deciding that a switch belongs to a row.

**Introduce a ratchet for existing violations.** Record the offending declaration and the pattern it uses. New violations fail. A removed violation must disappear from the baseline. Renaming a file should not silently authorise another copy.

A new exception needs an owner, an explanation of the behavioural difference and a focused test. Agents may lower baselines. They may not expand them to get green CI.

### Two gaps to fix immediately

1. `SuspendRunCatchingRuleTest` searches `app`, `core`, `data` and `feature`. It misses the **149 files in `source/*`**. The two ordinary `runCatching` calls I found there are synchronous decoding operations, so extending coverage appears inexpensive.
2. `.github/workflows/ci.yml:44` includes `:data:bookorbit:test`. `release-apk.yml:73` and the test instructions in `CLAUDE.md` omit it. `core:common` is also now a JVM module. Add its test task when the first common helpers and tests land.

## 2.2 One index every agent can read

Create **`docs/REUSE.md`**, linked at the top of `CLAUDE.md` and `ARCHITECTURE_RULES.md`. Aim for **60–90 lines**, about one thousand tokens.

The agent should be able to start with what it needs.

| I need… | Use | Owner |
|---|---|---|
| A book jacket | `BookCover` | `library-covers` |
| A row with a cover | `AppBookRow` + `BookCover` + `AppBookRowLine` | kit + `library-covers` |
| A setting or switch | `AppSettingsRow`, proposed `AppSwitchRow` | kit |
| A sheet | `AppAdaptiveSheet` or `LoopDetailSheet` + `AppPanelHeader` | kit |
| To open something after a sheet closes | `dismissThen` | kit |
| An empty result / illustrated empty state | `LoopEmptyMessage` / `AppEmptyState` | kit |
| A menu anchored to a command | `LoopCommandMenu`, `LoopMenuChoice` | kit |
| A reading status | `LibraryStatusPicker`, `ReadingStatusPicker`, `LibraryReadingStatus.glyph` | library + kit |
| A reading-progress bar | `LoopReadingProgressBar`, `AppProgressBar` | kit |
| Drag to reorder | `rememberAppReorderState`, `AppReorderHandleIcon`, `movedItem` | kit |
| A day, clock or count | `shortDayLabel`, proposed `clockLabel`, count formatter | model |
| Reader progress / time remaining | `readerDockProgress`, proposed pace accumulator | reader-core + model |
| A server request | active-session lookup, address failover, the source's request runner | repository + source |
| A test book, server or ViewModel | module fixture, `createViewModel()` | owning test fixture |

Generate the table from short, reviewed metadata beside the declarations, such as a `@reuse` KDoc tag with the need, canonical symbol and optional design-page name. Group overloads into one row. Give each row a link to the source file and the nearest live example.

Generate only approved entries. An exhaustive list of every public function would bury the useful ones.

The system pages should describe appearance. The index should identify the current Kotlin entry point. This matters already because the written design rules frequently say `AppSideSheet`, while the callable API is `AppAdaptiveSheet` or `LoopDetailSheet`.

**Upkeep:** one short metadata line when publishing a reusable API, plus a generated-file check. No recurring manual inventory.

## 2.3 Text to put in the instructions

### `CLAUDE.md`

> Before writing a composable, formatter, mapper, gesture or test fake, read `docs/REUSE.md` and find an existing caller. Use the owning implementation. If it lacks one capability, extend it there with a test. A feature may supply content, state and callbacks. It may not copy the shared behaviour into a private helper. Report any exception and the behaviour that requires it.

### `ARCHITECTURE_RULES.md`

> The second implementation of an existing behaviour triggers extraction into its owning module. Keep one public entry point and restrict direct access to the underlying implementation. A shared primitive must preserve the existing callers' behaviour, including loading, accessibility, cancellation, ordering and cache identity. A new interpretation of a user-facing pattern requires an owner decision and an updated design page.

Also add `source:core`, the three `source:*` implementations, `data:bookorbit`, annotations and translation to the ownership map. Correct the stale locations of the moved comic loader and the list of large files.

### Every Codex brief

> Read `docs/REUSE.md` first. Before editing, name the existing implementation and one live caller for every repeated need in this job. Name the files you may and may not change. If a capability is missing, extend its owner. Do not introduce a parallel implementation or increase a baseline. Report the reused symbols, any new public API, exceptions and the tests proving unchanged behaviour.

**Upkeep:** negligible. These instructions reinforce the build checks. By themselves they will occasionally be forgotten.

## 2.4 Before a version

Keep the existing independent Codex review once per version. Give it a specific reuse checklist over the entire change since the preceding version.

- Inspect every new private composable, formatter, mapper and fake against the index.
- Review newly added public kit functions with zero production callers.
- Compare new duplicate blocks and baseline changes with the previous version.
- Check every change to cover requests, progress, startup, queue handling and cached library presentation for a behavioural test.
- Check for new source policies hiding in `app` and side effects hiding in DI.
- Confirm the rule tests, Android tests, all JVM unit tests, detekt and lint ran on the final revision. Follow the existing targeted screen and offline-server walks.
- Reserve a separate decision for visual standardisation. The owner sees the design and the actual phone and tablet result.

**Upkeep:** roughly 15–30 minutes of focused review for an ordinary release, depending on the diff. The automated checks should make the review shorter over time.

---

# 3. Plan in independently mergeable slices

Each numbered job below is for one agent. Each has a bounded write set. New files named below are proposals. Existing test names are from the checkout. **First** means the agent should add the missing characterisation test before extracting anything.

For every slice, preserve existing outputs, public behaviour and stored data. Run the affected module tests while working and the repository's full pre-merge checks at the end. Lower design baselines only where the extraction removes a counted literal.

## Wave 1 — inexpensive gains and protection

| Job | Write set | Proof |
|---|---|---|
| **1. Close the scanning gap** | `SuspendRunCatchingRuleTest`, new `ProductionSourceRootsRuleTest`, `.github/workflows/ci.yml`, `release-apk.yml` | Existing cancellation scanner tests. **First** add a scanner fixture containing a `source/*` suspend violation and a synchronous counterexample. |
| **2. Common collection helpers** | New `core/common/IdentityBox.kt`, `MapValues.kt`, `AppLibraryStateRecomputeCoordinator`, `LibraryPileRoute`, `LibraryDerivedStateComputer`, `LibraryShelvesStateComputer`, both `AppComic*Controller` files, `ComicsReaderSessionAdapter`, necessary module dependencies | **First** identity and map tests, including equal distinct lists and null results. `LibraryDerivedStateComputerTest`, `LibraryShelvesStateComputerTest`, `AppLibraryStateRecomputeCoordinatorTest`, both comic controller tests, `ComicsReaderSessionAdapterTest`. Add the declaration rule. |
| **3. Book-count labels** | New `core/model/BookCountLabels.kt`, the eleven sites in Appendix A, new `SharedFormattingRuleTest` count check | **First** pin 0, 1, 2 and 1,200 for each current variant. `ComicVolumeNamesTest`, `LibraryTagsPageModelTest`, `LibraryFilterSheetModelTest`, `UserListBooksTest`, `ListsBrowseTest`, `JournalFinishedListsTest`. |
| **4. Clock labels** | New `core/model/ClockLabel.kt`, `SettingsFormatting`, `JournalDaysModel`, `JournalOverviewModel`, `JournalRead`, `DownloadsSheetModel`, new clock rule | `SettingsFormattingTest`, `DownloadsSheetModelTest`, `JournalDaysModelTest`, `JournalOverviewModelTest`. **First** test explicit zones and midnight. |
| **5. Kavita page conversion** | `KavitaDtos`, `KavitaDtosTest` | Existing tests at `494,630,659,682,705`. **First** compare both paths when the page count is missing. |
| **6. Journal test fixtures** | `JournalOverviewModelTest`, `JournalReadingModelTest`, new `JournalTestData.kt` | Run both unchanged assertion sets. Keep explicit test dates and IDs. |
| **7. App catalog test harness** | `AppCatalogStateCoordinatorTest`, new `AppCatalogTestHarness.kt` | Existing coordinator tests, `AppCatalogSnapshotWorkTest`, `AppCatalogDownloadRaceTest`, `AppCatalogImportOrderTest`. Retain each test's dispatcher and hydration timing. |
| **8. The reuse index** | `docs/REUSE.md`, generator and metadata registry, `ReuseIndexRuleTest`, `CLAUDE.md`, `ARCHITECTURE_RULES.md` | **First** fixtures for missing symbols, duplicate owners and missing pages. Generate from current code, without editing every production declaration in this slice. |

Jobs 1–8 have disjoint production write sets and can run side by side. Keep the new rule tests in separate files. Job 8 can start against the existing API and regenerate after the other merges.

Job 2 is the justified exception to the usual three-module limit. The identical helpers already cross those modules. Common is their appropriate owner.

## Wave 2 — make controls and calculations reusable

| Job | Write set | Proof |
|---|---|---|
| **9. Pace accumulator** | `JournalReadingPace`, `LibraryPileComputer`, their tests | `JournalReadingPaceTest`, `LibraryPileModelTest`, especially the no-rescan and threshold cases. Add a rule against second copies of the threshold pair. |
| **10. Switch rows** | New kit `AppSwitchRow`, `WhatListsShowsSheet`, `UserListPage`, `ListBooksHeading`, `LibraryPagesFilterSection`, `TranslationSettingsContent`, `AppUpdateSettingsRows`, `KitControlRuleTest` | **First** Compose tests for row and switch clicks, disabled state, semantics and exactly one callback. `AppUpdateControllerTest`, `AppUpdateCopyTest`, `LibraryPageRangeModelTest` cover underlying state. |
| **11. Sheet footer** | New kit footer component, `LibraryTagSortSheet`, `ListsOverviewControls`, `ListBooksHeading`, footer rule | **First** Compose tests for label, click, enabled state and size. `AppAdaptiveSheetTest`, `SheetMotionTest`. Preserve the existing visual variants. |
| **12. Editor deletion** | `SmartListEditor`, `UserListEditor`, new `ListDeleteConfirmation.kt` | `ListEditorSaveTest`, `ListBookChangeTest`. **First** test cancel, delete once, local versus server explanation and draft preservation. |
| **13. Reader end swipe** | New `reader-core/ReaderEndSwipe.kt`, `ComicEndSwipe`, `EpubEndSwipe` | `ComicsReaderInteractionTest:222–262`, `EpubEndSwipeTest`. **First** threshold equality and diagonal tests for the shared function. |
| **14. Catalog worker bridge** | New `source/core/CatalogWork.kt`, `KavitaCatalogSyncService`, `GrimmoryCatalogSyncService` | Both `CatalogSyncServiceTest` classes. **First** test progress ordering, exception propagation, cancellation and completion after the final progress event. |
| **15. Download scheduling states** | `RemoteDownloadQueueController`, `RemoteDownloadWorkerRunner`, new `DownloadStatusPolicy.kt` | `RemoteDownloadQueueControllerTest`, `DownloadSchedulingTest`, `DownloadRecoveryTest`, `DownloadsSheetModelTest`. **First** test every status including Canceling. |
| **16. Library projection** | `LibraryDerivedStateComputer`, `RemoteDownloadActionAvailability`, new `LibraryVisibleProjection.kt` | `LibraryDerivedStateComputerTest`, `LibraryCountsAgreeTest`, `LibraryWindowBadgesTest`, `AppLibraryStateRecomputeCoordinatorTest`. **First** a quick/full equivalence matrix for membership and order. |

Run **9, 10, 12–16** in parallel after Wave 1. Run **11 after 10** because both edit `ListBooksHeading`.

## Wave 3 — remove the larger twins

| Job | Write set | Proof |
|---|---|---|
| **17. Comic preference inheritance** | Both `Comic*Normalization`, both `Comic*Resolver`, new `InheritedComicPreference.kt` in reader-preferences | `ComicReadingDirectionNormalizationTest`, both resolver tests. **First** equivalent reader-mode normalisation tests and a table covering library, series and item overrides. |
| **18. Comic preference storage** | `ComicReaderModePreferencesStore`, `ComicReadingDirectionPreferencesStore`, new `ComicPreferenceStoreSupport.kt` | Both preference-store tests. Preserve every key and the distinction between ready and hydrated. |
| **19. Preference observation** | `AppComicReaderModeController`, `AppComicReadingDirectionController`, new reader-preferences reconciliation observer | Both controller tests, `ComicsReaderPreferenceFailureTest`. **First** cancellation and hidden-item reconciliation cases for both settings. |
| **20. Database ordering** | `RemoteCatalogDao`, `LibraryFilteredGridRootsQuery`, new `LibraryGridSql.kt` | `RemoteCatalogGridPagingTest`, `RemoteCatalogGridRootsTest`, `BookOrbitPagingTest`. **First** compare filtered, unfiltered and ID-only order for ties and unread resets. No schema change. |
| **21. Database mapping** | `RemoteCatalogEntityMappers`, new `CatalogMetadataDecoder.kt` | `RemoteCatalogEntityMappersTest`, `RemoteSeriesStorageTest`, `RemoteCatalogSourceGuardTest`. **First** projection parity, missing fields, unknown enums and stored-status cases. |
| **22. Connection preparation** | `RemoteCoordinatorSupport`, `AppKavitaCoordinator`, `AppGrimmoryCoordinator`, new `PasswordConnectionPreparation.kt` | `RemoteCoordinatorSupportTest`, `AppKavitaCoordinatorTest`, `AppGrimmoryCoordinatorTest`, `RemoteSourceConnectionLifecycleTest`. Leave BookOrbit preparation alone. |
| **23. BookOrbit page checks** | `BookOrbitCatalogApi`, `BookOrbitLibrarySeries`, new `BookOrbitPageValidation.kt` in `data:bookorbit` | `BookOrbitCatalogTest`, `BookOrbitSeriesTest`, `BookOrbitPartialTest`. **First** identical rejection conditions with source-specific error messages. Leave partial history and light refresh alone. |
| **24. Shared source test fakes** | `AppViewModelTestSupport`, `KavitaTestSupport`, `GrimmoryTestSupport`, source test-fixture files and relevant `build.gradle.kts` | `AppViewModelTest`, both source coordinator tests, `RemoteSourceConnectionControllerTest`. Verify app's shared test and instrumented test sources can still compile. |

Jobs **17, 18, 20–24** can proceed together. Job **19** follows 17 and 18 so its observer consumes the final typed interfaces.

## Wave 4 — higher-risk boundaries

| Job | Write set | Proof |
|---|---|---|
| **25. Pending semantics** | `DomainModels`, `AppPendingRemoteSync`, `AppPendingRemoteSyncKeys`, `KeepUploadsOnDeviceUseCase`, `BookOrbitGoneUploads`, `ProgressUploadLock`, `DiscardUnsentReadingUseCase` | **First** a complete `SyncState` truth table. `AppPendingRemoteSyncTest`, `KeepUploadsOnDeviceUseCaseTest`, `DiscardUnsentReadingUseCaseTest`, `BookOrbitGoneTest`, `AppRemoteArtifactAutoFlushPolicyTest`. |
| **26. Progress snapshot conversion** | `ReaderSessionProgressStoreAdapter`, `PendingProgressPush`, new `ProgressSnapshotConversionTest` | **First** preserve or explicitly resolve `setAsideAtSave`. `RemoteProgressSyncPolicyTest`, `KavitaProgressRaceTest`, `GrimmoryProgressRaceTest`, `GrimmoryReadingStatusTest`. |
| **27. Reader zoom-pill host** | `ComicZoomPill`, `PdfReaderEntry`, new `ReaderZoomOverlay.kt` | `ReaderZoomWindowTest`, `PdfZoomLayoutTest`, `ComicPageViewportStateTest`. **First** dock clearance and visibility-transition tests. |
| **28. Comic preview jobs** | `LocalComicPageLoader`, `RemoteComicPageSource`, new `ComicPreviewJobs.kt` | `LocalComicPageLoaderTest`, `KavitaPageSourceTest`, `DownloadedRemoteComicPageSourceTest`, `BookOrbitStreamTest`, `ComicPagePrefetchJobsTest`. **First** stale-generation, visible-priority, cancellation, memory-trim and request-count tests. |
| **29. Cover sampling** | `LibraryCoverPalette`, `LibraryCoverImageRequests`, new `CoverPaletteSampler.kt`, `BookCoverRuleTest` | `LibraryCoverPaletteTest`, `LibraryCoverImageRequestsTest`, `BookCoverTest`, `HashingTest`. **First** palette filename compatibility and repeated-request tests. |
| **30. Lists ownership** | `AppListsModule`, new `feature/lists/ListMembershipActions.kt`, existing `WantToReadMirror` | `AppWantToReadSelectionTest`, `WantToReadMirrorTest`, `ListBookChangeTest`, `AppListsCatalogDataTest`. Preserve server failure reporting and local changes. |

These six jobs have disjoint primary files. I would merge **25 and 26 separately**, with the upload-race tests between them. The same applies to 28 and 29 because they both affect the reader's runtime cost.

**My suggested first batch is 1–9, 12, 13 and 15.** That gives the project a discoverable index, stronger protection, fewer copies and several real production improvements before touching the risky sync or rendering machinery.

---

# Appendix A — small duplication inventory

### The eleven book-count branches

| File and line | Current behaviour |
|---|---|
| `core/model/ComicVolumeNames:38` | Plain number |
| `app/ListsTopBar:211` | Plain selection count |
| `feature/navigation/SourceBookPreview:9` | Plain number |
| `feature/lists/ListsRouteState:297` | Plain number |
| `feature/lists/SmartListRuleSheets:285` | Plain number |
| `feature/settings/SyncSettingsScope:32` | Plain number |
| `feature/journal/JournalFinishedLists:165` | Plain number |
| `feature/library/LibraryTagsPageModel:92` | Grouped number |
| `feature/library/LibraryFilterSheetModel:281` | Grouped number with Show |
| `feature/lists/SmartListEditorParts:221,301` | Grouped number inside a sentence |

`UserListBooks:144–148` adds “No books yet” at zero. Keep that wrapper. `JournalOverviewModel:267` already has a generic singular/plural formatter.

The display layer also contains two grouping conventions, `AppTabPill:152` using `Locale.US` and `LibraryGridHeading:154` using the device locale. A single grouping convention is a visible decision †.

### Further small jobs

| Evidence | Slice and proof | Size / risk |
|---|---|---|
| `LibraryFilterSheet:52,109,141` | Bundle repeated filter inputs and callbacks in the library module. `LibraryFilterBackTest`, `LibraryFilterSheetModelTest`. | M / low |
| `LibraryPileOrder:12`, `library-shelves/LibraryPileEntries:30` | Share the final ordered-distinct operation. Preserve the separate journal-recency correction. `LibraryPileEntriesTest`, `LibraryPileModelTest`. | S / low |
| `JournalOverviewState:87–143`, `ListsTabletDrawer:102–155` | Both restore independently scrolling tablet columns. Extract only a proven common offset/visibility calculation. Keep their distinct anchor models. `JournalOverviewPlacesTest`, `ListsColumnPlacesTest`, `ListsMeasuredClearanceTest`. | M / medium |
| `JournalFinishedLists:46`, `lists/FinishedLists:12`, `AppListFinished:99–109` | Put the shared finished-list facts in a model and keep presentation-specific resolved books separate. `FinishedListsTest`, `JournalFinishedListsTest`. | S / low |
| `ComicReaderModeLibraryRows:9–25`, `ComicReadingDirectionLibraryRows:13–29` | One available-comic-library filter and sort. `ComicReadingDirectionLibraryRowsTest`, `ReadingDefaultsRowsTest`. | S / low |
| `SourceNavigationPreferencesStore:67–83`, `LibraryBrowsePreferencesStore:97–113` | Share the retry-and-recover flow operation after adding tests for cache writes on failure. Both preference-store test suites exist. | S / medium |
| `LibrarySearchResults:179–187`, `RecentSearchCovers:74–76` | One search jacket adapter with the same status lookup, download flag and variant. `LibrarySearchReadStateTest`, `LibrarySearchRowsTest`. | S / low |
| `LibraryScreen:439–460`, `UnifiedReaderScaffold:241–291` | Move selection operations into the existing library selection owner. Preserve selected-item identity across paging. `LibraryDownloadSelectionTest`, `LibraryListSelectionTest`. | M / medium |

---

# Appendix B — unused kit inventory

These declarations have **no direct production caller** in the checked Kotlin sources.

| Declaration | Location |
|---|---|
| `AppBookRowNumber` | `AppBookRow:80` |
| `AppCheckbox` | `AppControls:46` |
| `AppListDialog` | `AppDialog:209` |
| `AppChoiceRow` | `AppFormRows:111` |
| `AppSliderRow` | `AppFormRows:155` |
| `AppStepperRow` | `AppFormRows:220` |
| `AppMenuSwitchItem` | `AppMenu:171` |
| `AppScreenTitle` | `AppScreenTitle:19` |
| `AppTabTrack` | `AppTabPill:106` |
| `LoopJacketRow` | `LoopJackets:113` |

Two additional defaults objects have no production reference, `AppDividerDefaults` at `AppDivider:24` and `AppFloatingPanelDefaults` at `AppFloatingPanel:75`.

Some are documented or exercised by tests. `AppTabTrack`, for example, has `AppTabTrackTest` and an instrumented example in `LoopPrimitivesTest:142`. `AppFormRow` is reached only through currently unused form controls. `AppCheckbox` is also very easy to confuse with the live `AppCheckBox` at `AppCheckRow:115`.

Outside the kit, the same search found `LibraryReadingCard:53`, `LibraryRatingBadge:10`, `JournalGridLayouts:49` (`JournalStack`) and `ServerConnectionForm:222` (`SettingsButtonProgressIndicator`) without production calls. The old reading card survives in `LoopBookRenderTest:45`.

**Recommendation:** give each one of three explicit statuses in the index — active, reserved by design, or retiring. Remove retiring components with their obsolete examples and system-page references. Do not delete all ten automatically. This is a small, low-risk inventory job. Replacing a live control with a visually different reserved one requires †.

---

# Appendix C — largest files and architecture hotspots

These are extraction boundaries in the current files. Each row is a separate possible job. Leave navigation and DI wiring in `app`. Move behaviour to the indicated owner. The named tests are starting points, with characterisation tests required for untested boundaries.

### App shell

| File · lines | Separable piece | Proof | Size / risk |
|---|---|---|---|
| `AppViewModel` · 1,060 | Pending retry `573–615`, server form forwarding `769–803`, observation `918–1016`. Extract each independently. | `AppViewModelTest`, `AppPendingProgressFlushCoordinatorTest` | M / medium each |
| `UnifiedReaderScaffold` · 894 | Library selection `239–291`, Settings route `767–831`, sync presentation mapping `832–893`. | `AppPendingRemoteSyncTest`, `AppListLibraryModesTest`, `AppScreenHostTest` | M / medium |
| `app/ui/theme/UnifiedReaderTheme` · 625 | Palette definitions `56–442` and semantic colour mapping `528–620` belong in `core:ui-theme`. Keep activity/window setup in app. | `ThemeCharacterTest`, `LoopColorsTest`, `AppLaunchSplashThemeTest` | M / medium |
| `RemoteCatalogRepositories` · 600 | Paging and alphabet `317–393`, lookup `413–466`, writes `480–539` into repository collaborators. | `RemoteCatalogRepositoriesTest`, `RemoteCatalogGridPagingTest` | L / high |
| `AppReaderCoordinator` · 515 | Remote open `176–283`, completion/next `347–443`, scroll memory `284–301`. | `AppReaderCoordinatorTest`, `AppReaderCompletionOrderTest`, `AppReaderNextItemResolverTest` | M / high |
| `AppModule` · 481 | Split construction-only providers into database `111–141`, download `210–266`, catalog `271–361` and reader `405–480` modules. | `RemoteSourceContributionsContractTest`, app compilation | S / low |
| `RemoteCoverController` · 430 | Request identity `222–239`, source reset and cancellation `266–373`, URL fallback `374–426`. Move cache policy behind the cover owner. | `RemoteCoverControllerTest`, `RemoteCoverLookupTest` | M / high |
| `AppLibraryStateRecomputeCoordinator` · 381 | Retained and quick presentation `172–215`, signatures `320–381`. Keep the atomic commit together. | `AppLibraryStateRecomputeCoordinatorTest`, `AppLibraryPresentationWarmupTest` | M / high |
| `AppListsModule` · 380 | DI ends at `79`. The ViewModel and list rules at `80–380` belong with Lists. Start with membership and mirroring. | `AppWantToReadSelectionTest`, `AppListsCatalogDataTest` | M / medium |
| `AppCatalogStateCoordinator` · 368 | Local state refresh `216–347`, including stale-result checks. | `AppCatalogStateCoordinatorTest`, `AppCatalogDownloadRaceTest` | M / high |
| `AppCoverPreloadController` · 356 | Summary, grouping and failure presentation `264–356` into cover/settings presentation helpers. | `AppCoverPreloadControllerTest`, `CoverPreloadUiStateTest` | S / low |
| `RemoteSourceConnectionController` · 260 | Completion paths `83–109,205–255`. Keep its generic controller and separate results from lifecycle. | `RemoteSourceConnectionControllerTest`, `RemoteSourceConnectionLifecycleTest` | S / medium |
| `AppPendingProgressFlushCoordinator` · 257 | Failure processing and attempt recording `169–219`, pending observation `46–125`. | `AppPendingProgressFlushCoordinatorTest`, `AppRemoteArtifactAutoFlushPolicyTest` | M / high |
| `AppRemoteSourcesCoordinator` · 98 | Now a thin dispatcher. Remove redundant form forwarding when the bound actions exist. | `RemoteSourceConnectionLifecycleTest` | S / low |

The remaining route files from November still warrant extraction. `LibraryRoute:137–306` owns action construction, `LibraryTopBar:173–325` owns browse chrome, and `ListsRoute:129–244,267–310` builds catalog and source choices. Move the reusable content to the respective features while keeping the route bindings in app.

**Three source rules still live in app.** `AppSeriesDownloadSize:15–17` singles out Kavita, `AppProgressSummaries:48–60,184–202` interprets BookOrbit and Kavita progress, and `RoomReaderSessionStore:132` singles out Grimmory's held status. Prefer a source contribution for estimates and explicit `SourceProfile` facts for progress interpretation. `AppSeriesDownloadSizeTest`, `AppProgressSummariesTest`, `RoomReaderSessionStoreTest` and `SourceProfilesTest` are the relevant gates. Medium / high risk.

### Reader, library, data and database

| File · lines | Separable piece | Proof | Size / risk |
|---|---|---|---|
| `UnifiedReaderDatabase` · 1,030 | Migration definitions `93–976` into version-range files. Keep the registered sequence and historical SQL unchanged. | `UnifiedReaderDatabaseMigrationTest`, `UnifiedReaderDatabaseSchemaTest` | M / high |
| `RemoteComicPageSource` · 954 | Remote preview fetch `601–768`, byte requests `769–852`. Already in reader-comics. | `KavitaPageSourceTest`, `BookOrbitStreamTest` | L / high |
| `LocalComicPageLoader` · 887 | Archive byte access `584–789`, path identity and generation `790–864`. Move behind reader-comics contracts. | `LocalComicPageLoaderTest`, `ComicArchiveEntryTest` | L / high |
| `LibraryScreen` · 817 | Filter state `200–238`, selection `333–460`, grid card `517–634`, scroll actions `774–817`. | `LibraryScrollRestoreGridTest`, `LibraryWindowBadgesTest`, `LibraryDownloadSelectionTest` | M / high each |
| `KavitaApi` · 760 | Progress/reviews `480–589`, media `590–706`, response handling `707–760`. | `KavitaApiTest`, `KavitaChapterSizeTest`, `KavitaCatalogPagingTest` | M / medium |
| `EpubReaderEntry` · 758 | Restore `99–186,353–423`, progress persistence `213–290`, navigator actions and preferences. | `EpubReaderProgressFlushTest`, `EpubRestoredLocatorTest`, `EpubNavigatorResumePointTest` | L / high |
| `GrimmoryApi` · 750 | Session paging `472–498,662–721`, notes `511–600`, media `601–661`. | `GrimmoryJournalSyncSupportTest`, `GrimmoryReadingStatusTest`, new API response tests | M / medium |
| `ComicsReaderState` · 718 | Interfaces and source contracts `20–308`, restoration `509–589`, saver `602–672`. | `ComicsReaderStateTest`, `ComicsReaderSessionCodecTest` | M / medium |
| `ComicsReaderSpreadLayout` · 714 | Spread builder `445–603`, source-window mathematics and models `633–712`. | `ComicsReaderInteractionTest`, `ComicSpreadPreparationTest`, `ComicSpreadRasterizerTest` | M / medium |
| `KavitaDtos` · 684 | Wire declarations `20–268`, catalog mapping `285–433`, progress `434–532`, format/metadata `533–684`. | `KavitaDtosTest`, `KavitaSeriesMetadataTest` | M / low |
| `JournalFinishedScreen` · 652 | Cover, heading, note, next strip and actions at `382,410,463,518,565`. | `JournalReviewStateTest`, `JournalFinishedListsTest`, add layout cases | M / medium |
| `LibraryBrowsePreferencesCodec` · 620 | Startup copy `150–287`, value codecs `349–457`, storage keys `458–620`. | `LibraryBrowsePreferencesStoreTest`, `LibrarySeriesOrderCodecTest` | M / medium |
| `KavitaCatalogSyncService` · 611 | Fast progress `352–434`, journal `435–469`, recent series `470–515`. | `KavitaCatalogSyncServiceTest`, `KavitaCatalogUploadTest` | M / high |
| `GrimmoryJournalSyncSupport` · 603 | Session conversion `483–583`, completion aliases `584–590`, review matching `592–603`. | `GrimmoryJournalSyncSupportTest`, `GrimmoryRemovedJournalTest` | M / medium |
| `ReadiumEpubNavigatorHost` · 591 | Link handling `260–326`, page callbacks `327–435`, taps `436–465`. | `EpubSameFileLinksTest`, `EpubNavigatorFragmentRestoreTest` | M / high |
| `LibraryDerivedStateComputer` · 583 | Projection, progress rollups and cache keys at `39,157,265,372,493`. | `LibraryDerivedStateComputerTest` | M / medium |
| `JournalStateComputer` · 546 | Stats `120–317`, facets `318–380`, catalog lookup `381–489`. | `JournalStateComputerTest`, `JournalOverviewModelTest` | M / medium |
| `JournalRatingEditor` · 536 | Selection maths and accessibility actions `423–536`. | `JournalRatingEditorTest` | S / low |
| `RemoteCatalogDao` · 510 | Paging SQL and catalog rebuild operations `161–229,350–428`. | `RemoteCatalogGridPagingTest`, `RemoteCatalogGridRootsTest` | M / high |

Three named hotspots have already shrunk enough to leave alone: `PdfReaderEntry` (187 lines, apart from the zoom host), `ComicPagePreviewStrip` (79) and `LibraryFilterComponents` (33). Update the architecture watch list accordingly.

---

## Swift

The same principle applies to SwiftUI — one public component, one behavioural owner, a short index and build-breaking reuse checks.  
Share the design vocabulary and expected outcomes across platforms, while retaining native implementations.  
Use the existing Kotlin-generated parity fixtures for shared logic.  
I left `ios/` entirely outside this audit, so these are recommendations rather than findings about its current code.