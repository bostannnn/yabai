# Yabai · Native implementation roadmap

[Design system](../index.html) · [Theme contract](../foundations/THEMES.md) · [Scene ledger](coverage.csv) · [Delivery log](STATUS.md) · [Native review](native/acceptance/index.html)

This is the recommended sequence for the native apps. The inventory describes review states, including error fixtures. It does not imply 192 distinct native screens. A design check never marks a native task complete.

## First delivery

Take 0.1 and 0.2 only as far as the first book flow needs, then implement 1.1 through 1.3. Keep the existing app running between steps. Build a thin, opt-in set of Loop roles within the shared UI layers. Use a single entry boundary for each migrated feature so rollback restores its previous view without changing preferences or data. Extend the shared pieces as later screens need them.

1. Capture the existing detail route and tests on each available platform. Record the current commits, local edits and exact emulator or simulator sizes in the log. Inspect the host, state and navigation contracts before editing.
2. Connect semantic roles and the bundled typefaces, with platform fallback for unsupported scripts. Implement an upright cover, aligned title/byline and a pill action in the shared kits. Add a preview for absent art, disabled action and expanded text.
3. Replace the presentation inside the existing book host. On phone start with a 40-unit title, 40% jacket and 21-unit gap. On tablet use a trailing sheet up to 540 units and a 50-unit title. Preserve the 52-unit minimum action outside scrolling metadata, expand for larger text and safe areas. Let the title wrap and reflow before truncating actions.
4. Bind real progress, permission and availability from the existing feature. Preserve native direct-open gestures until the cover-tap decision. Inspect [phone](../screens/Yabai.html?view=book), [portrait](../screens/Yabai.html?view=book&size=1&mode=paper), [landscape](../screens/Yabai.html?view=book&size=2), [long](../screens/Yabai.html?view=long), [missing](../screens/Yabai.html?view=missing) and [finished](../screens/Yabai.html?view=complete). Never copy the fixture titles, credentials, completion thresholds or timings into native logic.
5. Check back, close, related-title history, list membership, queued and offline books, a local PDF and a partial series. Add focused behavioral tests before moving to Library. Record what worked, what was blocked and the next step for each platform separately.

## Delivery rules

- Both apps now live in this checkout. The ledger records Android paths relative to the repository and Swift paths relative to `ios/YabaiKit/Sources`. Each entry identifies where to start reading the code.
- Respect the architecture and separate iOS checkout rules. Keep data, navigation and credentials in their owners. Use the existing shared kits. Do not copy Android Material widgets into feature code, increase design baselines or hand-edit generated Swift tokens.
- The accepted Loop direction supersedes Shelf visuals. Preserve product behavior unless a change is agreed. Keep today's native cover gesture, current default rating display, startup preference and download semantics as fallbacks. Signal and Stacks remain alternatives. Validate proposed additions such as transfer history Undo before exposing them.
- Use one coherent, reviewable group at a time. At each step exercise normal, empty, long text, offline and recovery states where relevant. Check the original route back, cancellation, retained selection, keyboard focus, large text, screen reader labels, touch size, reduced motion and both orientations. Capture equivalent before/after screenshots with test data. Evaluate Graphite, Paper and High Contrast, then check every palette at each shared-control milestone.
- On Android run the owning module’s unit tests, `./gradlew :core:ui-theme:testDebugUnitTest :core:ui-components:testDebugUnitTest :feature:library:testDebugUnitTest :app:assembleDebug` for the first group, and repository lint and architecture gates as applicable. Run Swift kit tests with `ios/scripts/kit-test.sh` from its checkout, plus the relevant app scheme on available simulators. Record precise limitations if no device runtime is available. Update the log only with actual evidence.
- After each group, compare navigation, page location, sync, account and accessibility behavior against the previous native build. Roll back the view binding if a regression cannot be isolated. Preserve user data throughout. Shipping, signing and publication are separate decisions.

## Steps and owners

The dependencies indicate the earliest safe start. Follow phase order for review. Each link opens an offline design fixture. Edit `plan.js` or `intro.md` and rebuild to change this document.

## 0 · Shared foundations

### 0.1　Resolve appearance

Depends on the design baseline.

[Android · core/ui-theme](../../../../core/ui-theme)　[iOS · YabaiUI](../../../../ios/YabaiKit/Sources/YabaiUI)

Read all saved keys, aliases and System. Compare launch, window bars, surfaces and type before and after a live switch. Preserve reader paper and scroll.

[Appearance](../screens/Yabai.html?view=themes&size=0)

### 0.2　Build shared controls

Depends on 0.1.

[Android · core/ui-components](../../../../core/ui-components)　[iOS · YabaiUI](../../../../ios/YabaiKit/Sources/YabaiUI)

Add scoped roles, type, sheets, action rows, checks, switches, fields and cover placeholders. Exercise disabled, pressed, busy, focused, error and reduced motion. Keep existing callers stable.

## 1 · Book & series

### 1.1　Book details

Depends on 0.2.

[Android · LibraryBookPageHost](../../../../app/src/main/java/com/example/unifiedreader/LibraryBookPageHost.kt)　[iOS · LibraryBookPageHost](../../../../ios/YabaiKit/Sources/YabaiApp/LibraryBookPageHost.swift)

Start in Library. Open the title, keep the jacket upright and the primary action reachable. Exercise start, continue and read again. Verify long text and missing cover with larger type. Close to the same shelf position.

[Book details](../screens/Yabai.html?view=book&size=0) · [Long title](../screens/Yabai.html?view=long&size=0) · [Missing art](../screens/Yabai.html?view=missing&size=0) · [Start reading](../screens/Yabai.html?view=unread&size=0) · [Read again](../screens/Yabai.html?view=complete&size=0)

### 1.2　Details and item actions

Depends on 1.1.

[Android · LibraryItemActions](../../../../app/src/main/java/com/example/unifiedreader/LibraryItemActions.kt)　[iOS · LibraryRoute](../../../../ios/YabaiKit/Sources/YabaiApp/LibraryRoute.swift)

Push a related title and step back once. Test platform item menus, metadata links, offline state and cancel versus confirm for a local import. Preserve the original file.

[Description & related titles](../screens/Yabai.html?view=about&size=0) · [Related book stack](../screens/Yabai.html?view=related&size=0) · [Item menu](../screens/Yabai.html?view=quick&size=0) · [Imported PDF](../screens/Yabai.html?view=local&size=0) · [Confirm removal](../screens/Yabai.html?view=remove&size=0)

### 1.3　Membership and issues

Depends on 1.2.

[Android · AddToListHost](../../../../app/src/main/java/com/example/unifiedreader/AddToListHost.kt)　[iOS · AddToListHost](../../../../ios/YabaiKit/Sources/YabaiApp/AddToListHost.swift)

Toggle membership, reopen and check persistence. Open a series with a partial download. Keep per-issue actions and progress distinct from totals.

[Add to list](../screens/Yabai.html?view=membership&size=0) · [Issue details](../screens/Yabai.html?view=comic&size=0) · [Series · partial download](../screens/Yabai.html?view=series&size=0) · [Issue browser](../screens/Yabai.html?view=issues&size=0)

## 2 · Library & navigation

### 2.1　Shell and navigation

Depends on 1.1.

[Android · UnifiedReaderScaffold](../../../../app/src/main/java/com/example/unifiedreader/UnifiedReaderScaffold.kt)　[iOS · UnifiedReaderScaffold](../../../../ios/YabaiKit/Sources/YabaiApp/UnifiedReaderScaffold.swift)

Check the phone dock, tablet source rail, Android back and iOS dismissal. Rotate with an open sheet. Keep Library scroll and destination.

[Library](../screens/Yabai.html?view=library&size=0) · [Library menu](../screens/Yabai.html?view=options&size=0)

### 2.2　Parallel shelves

Depends on 2.1.

[Android · feature/library-shelves](../../../../feature/library-shelves)　[iOS · FeatureLibraryShelves](../../../../ios/YabaiKit/Sources/FeatureLibraryShelves)

Resize the grid independently. Hide and restore the reading pane. Verify one and zero active titles, See all and per-shelf order. Stop the ambient field offscreen.

[Small covers](../screens/Yabai.html?view=small&size=0) · [Browse only](../screens/Yabai.html?view=focus&size=0) · [One active book](../screens/Yabai.html?view=single&size=0) · [No active book](../screens/Yabai.html?view=inactive&size=0) · [See all](../screens/Yabai.html?view=shelf&size=0) · [Up next](../screens/Yabai.html?view=next&size=0) · [Shelf rows](../screens/Yabai.html?view=rows&size=0) · [Shelf display](../screens/Yabai.html?view=shelfSort&size=0)

### 2.3　Ordering and selection

Depends on 2.2.

[Android · feature/library](../../../../feature/library)　[iOS · FeatureLibrary](../../../../ios/YabaiKit/Sources/FeatureLibrary)

Keep the scale sheet open while adjusting size. Jump by letter. Select with touch and keyboard. Cancel or commit a bulk change without opening a title.

[Sort & display](../screens/Yabai.html?view=sort&size=0) · [A–Z navigation](../screens/Yabai.html?view=alpha&size=0) · [Bulk selection](../screens/Yabai.html?view=select&size=0) · [Status actions](../screens/Yabai.html?view=bulk&size=0)

### 2.4　Filter logic

Depends on 2.3.

[Android · LibraryRoute](../../../../app/src/main/java/com/example/unifiedreader/LibraryRoute.kt)　[iOS · LibraryScreenBinding](../../../../ios/YabaiKit/Sources/YabaiApp/LibraryScreenBinding.swift)

Match any value within a facet and every selected facet. Check range crossings, exact input, counts, removal, reset and zero results. Verify dock and grid alignment.

[Filters](../screens/Yabai.html?view=filters&size=0) · [Filters · Fantasy](../screens/Yabai.html?view=refined&size=0) · [Facet values](../screens/Yabai.html?view=facet&size=0) · [Places](../screens/Yabai.html?view=place&size=0) · [Periods](../screens/Yabai.html?view=era&size=0) · [Page range](../screens/Yabai.html?view=pages&size=0) · [Applied filters](../screens/Yabai.html?view=applied&size=0) · [No filter matches](../screens/Yabai.html?view=none&size=0)

### 2.5　Search and empty states

Depends on 2.4.

[Android · LibrarySearchPanelHost](../../../../app/src/main/java/com/example/unifiedreader/LibrarySearchPanelHost.kt)　[iOS · LibrarySearchPanelHost](../../../../ios/YabaiKit/Sources/YabaiApp/LibrarySearchPanelHost.swift)

Restore recent titles, apply a suggestion, show all matches and clear. Distinguish loading, empty local, empty server and a zero-result query.

[Search](../screens/Yabai.html?view=search&size=0) · [Books & suggestions](../screens/Yabai.html?view=hits&size=0) · [Results grid](../screens/Yabai.html?view=results&size=0) · [No search results](../screens/Yabai.html?view=miss&size=0) · [Loading](../screens/Yabai.html?view=loading&size=0) · [Empty local library](../screens/Yabai.html?view=empty&size=0) · [Empty server](../screens/Yabai.html?view=vacant&size=0)

## 3 · Journal

### 3.1　Aurora overview

Depends on 2.1.

[Android · feature/journal](../../../../feature/journal)　[iOS · FeatureJournal](../../../../ios/YabaiKit/Sources/FeatureJournal)

Check one day, a sparse month and an empty year. Keep Signal and Stacks reviewable until the ratings decision. Pause hidden charts.

[Year · Signal](../screens/Yabai.html?view=journal&size=0) · [Year · Stacks](../screens/Yabai.html?view=stacks&size=0) · [Month · one rating](../screens/Yabai.html?view=month&size=0) · [Sparse month](../screens/Yabai.html?view=sparse&size=0) · [Empty period](../screens/Yabai.html?view=quiet&size=0) · [First visit](../screens/Yabai.html?view=newlog&size=0)

### 3.2　Drill into time

Depends on 3.1.

[Android · feature/journal](../../../../feature/journal)　[iOS · FeatureJournal](../../../../ios/YabaiKit/Sources/FeatureJournal)

Reconcile totals to real sessions. Use the same time zone for bar and list. Exercise hour, date, title and category links with zero values and mixed formats.

[Reading day](../screens/Yabai.html?view=day&size=0) · [Hourly values](../screens/Yabai.html?view=hours&size=0) · [Pages by day](../screens/Yabai.html?view=daily&size=0) · [Time by month](../screens/Yabai.html?view=monthly&size=0) · [Books & comics](../screens/Yabai.html?view=readtime&size=0) · [Most read](../screens/Yabai.html?view=taste&size=0)

### 3.3　Ratings and history

Depends on 3.2.

[Android · feature/journal](../../../../feature/journal)　[iOS · FeatureJournal](../../../../ios/YabaiKit/Sources/FeatureJournal)

Set a half star, clear and reopen. Preserve private text. Confirm history removal against its real data scope. Return to the same period. Exercise list completion.

[Finished titles](../screens/Yabai.html?view=finished&size=0) · [Waiting for a rating](../screens/Yabai.html?view=unrated&size=0) · [Ratings](../screens/Yabai.html?view=ratings&size=0) · [Rating & review](../screens/Yabai.html?view=review&size=0) · [Book history](../screens/Yabai.html?view=history&size=0) · [Remove journal entry](../screens/Yabai.html?view=resetlog&size=0) · [Completed list](../screens/Yabai.html?view=listwin&size=0)

## 4 · Lists

### 4.1　List navigation

Depends on 1.3, 2.1.

[Android · ListsRoute](../../../../app/src/main/java/com/example/unifiedreader/ListsRoute.kt)　[iOS · ListsRoute](../../../../ios/YabaiKit/Sources/YabaiApp/ListsRoute.swift)

Verify promoted, hidden, saved, built-in and server lists. Restore search, place and order after opening a book and changing visibility.

[Lists overview](../screens/Yabai.html?view=lists&size=0) · [Server lists](../screens/Yabai.html?view=placeLists&size=0) · [Place sort](../screens/Yabai.html?view=placeSort&size=0) · [Find list or book](../screens/Yabai.html?view=listsearch&size=0) · [List menu](../screens/Yabai.html?view=manage&size=0) · [Select lists](../screens/Yabai.html?view=several&size=0) · [What Lists shows](../screens/Yabai.html?view=visible&size=0) · [Want to read](../screens/Yabai.html?view=want&size=0) · [Stalled](../screens/Yabai.html?view=stalled&size=0)

### 4.2　Reading order

Depends on 4.1.

[Android · AppListLibraryModes](../../../../app/src/main/java/com/example/unifiedreader/AppListLibraryModes.kt)　[iOS · ListsScene](../../../../ios/YabaiKit/Sources/YabaiApp/ListsScene.swift)

Use the next unfinished title, keep the full-width action aligned and scope list filters locally. Disable edits for read-only ownership. Verify queue preference.

[Ordered list](../screens/Yabai.html?view=manual&size=0) · [Magic shelf](../screens/Yabai.html?view=magic&size=0) · [Shared collection](../screens/Yabai.html?view=shared&size=0) · [Kavita reading list](../screens/Yabai.html?view=serverlist&size=0) · [Empty list](../screens/Yabai.html?view=blanklist&size=0) · [List order](../screens/Yabai.html?view=listSort&size=0) · [Select books](../screens/Yabai.html?view=listpick&size=0)

### 4.3　Manual edits

Depends on 4.2.

[Android · feature/lists](../../../../feature/lists)　[iOS · FeatureLists](../../../../ios/YabaiKit/Sources/FeatureLists)

Create a named list, add and reorder by drag and accessible actions. Cancel a draft. Confirm deletion and verify no book is deleted.

[New menu](../screens/Yabai.html?view=newmenu&size=0) · [Create list](../screens/Yabai.html?view=create&size=0) · [Add books](../screens/Yabai.html?view=add&size=0) · [Edit & reorder](../screens/Yabai.html?view=edit&size=0) · [Move a book](../screens/Yabai.html?view=move&size=0) · [Confirm deletion](../screens/Yabai.html?view=deleteList&size=0)

### 4.4　Smart lists

Depends on 4.3, 2.4.

[Android · AppSmartListSave](../../../../app/src/main/java/com/example/unifiedreader/AppSmartListSave.kt)　[iOS · AppSmartListSave](../../../../ios/YabaiKit/Sources/YabaiApp/AppSmartListSave.swift)

Compare nested All and Any, include and exclude, zero matches, limits and result order against the rule evaluator. Save a filtered library, reopen and edit.

[Smart editor](../screens/Yabai.html?view=smart&size=0) · [Smart list limit](../screens/Yabai.html?view=smartLimit&size=0) · [Smart list order](../screens/Yabai.html?view=smartOrder&size=0) · [Choose rule field](../screens/Yabai.html?view=changeRule&size=0) · [Rule builder](../screens/Yabai.html?view=rule&size=0) · [Nested conditions](../screens/Yabai.html?view=group&size=0) · [No matching books](../screens/Yabai.html?view=zero&size=0) · [Saved filters](../screens/Yabai.html?view=saved&size=0)

### 4.5　Import and write failure

Depends on 4.3.

[Android · AppCblImport](../../../../app/src/main/java/com/example/unifiedreader/AppCblImport.kt)　[iOS · FeatureLists](../../../../ios/YabaiKit/Sources/FeatureLists)

Import a sample CBL. Keep the missing issue in order, retry a failed write and preserve the draft. Confirm platform availability before exposing import.

[CBL import](../screens/Yabai.html?view=importcbl&size=0) · [Unmatched issue](../screens/Yabai.html?view=partial&size=0) · [Server write failure](../screens/Yabai.html?view=shelferror&size=0)

## 5 · Sources & offline

### 5.1　Source chooser

Depends on 2.1.

[Android · SourceStartRoute](../../../../app/src/main/java/com/example/unifiedreader/SourceStartRoute.kt)　[iOS · SourceStartRoute](../../../../ios/YabaiKit/Sources/YabaiApp/SourceStartRoute.swift)

Distinguish first launch from adding another source. Check cancel, local-only, reordering and restoration of the active source.

[First launch](../screens/Yabai.html?view=start&size=0) · [Switch source](../screens/Yabai.html?view=switcher&size=0) · [Add source](../screens/Yabai.html?view=addsource&size=0) · [Source order](../screens/Yabai.html?view=order&size=0)

### 5.2　Connect and sync

Depends on 5.1.

[Android · SourceStartRoute](../../../../app/src/main/java/com/example/unifiedreader/SourceStartRoute.kt)　[iOS · SourceStartRoute](../../../../ios/YabaiKit/Sources/YabaiApp/SourceStartRoute.swift)

Validate each provider, backup URL and error path. Do not retain passwords in logs. Cancel while connecting. Retry sync without duplicating an account. Remove prototype example credentials.

[Connect Kavita](../screens/Yabai.html?view=connect&size=0) · [Connecting](../screens/Yabai.html?view=connecting&size=0) · [Connection failed](../screens/Yabai.html?view=failed&size=0) · [First sync failed](../screens/Yabai.html?view=syncfailed&size=0) · [First sync pending](../screens/Yabai.html?view=pending&size=0) · [Library ready](../screens/Yabai.html?view=connected&size=0)

### 5.3　Local import and reachability

Depends on 5.1.

[Android · UnifiedReaderRoute](../../../../app/src/main/java/com/example/unifiedreader/UnifiedReaderRoute.kt)　[iOS · FeatureSettings](../../../../ios/YabaiKit/Sources/FeatureSettings)

Exercise picker cancellation, permissions, duplicates, unsupported file, loss of reachability and reconnect. Keep local titles usable offline.

[Files on device](../screens/Yabai.html?view=files&size=0) · [Import progress](../screens/Yabai.html?view=importing&size=0) · [Unreadable file](../screens/Yabai.html?view=invalid&size=0) · [Disconnected](../screens/Yabai.html?view=disconnected&size=0) · [Checking server](../screens/Yabai.html?view=checking&size=0) · [Offline library](../screens/Yabai.html?view=offline&size=0) · [Unreachable server](../screens/Yabai.html?view=unreachable&size=0)

### 5.4　Transfers

Depends on 5.3, 1.3.

[Android · feature/downloads](../../../../feature/downloads)　[iOS · DownloadsHost](../../../../ios/YabaiKit/Sources/YabaiApp/DownloadsHost.swift)

Observe actual bytes. Stop after a file, resume waiting, retry failed items, read offline. Clear history separately from deleting files. Verify retained queue and Undo feasibility.

[Queue](../screens/Yabai.html?view=downloads&size=0) · [Waiting for connection](../screens/Yabai.html?view=waiting&size=0) · [Stopping after file](../screens/Yabai.html?view=stopping&size=0) · [Cancelled](../screens/Yabai.html?view=canceled&size=0) · [On device](../screens/Yabai.html?view=downloaded&size=0) · [Empty queue](../screens/Yabai.html?view=clear&size=0)

### 5.5　Progress and accounts

Depends on 5.2.

[Android · feature/settings](../../../../feature/settings)　[iOS · FeatureSettings](../../../../ios/YabaiKit/Sources/FeatureSettings)

Separate library refresh, reading progress and cover preload. Check partial failure, sign-in retry and per-series precedence. Only show Keep if the storage contract supports it.

[Pending sync](../screens/Yabai.html?view=sync&size=0) · [Up to date](../screens/Yabai.html?view=synced&size=0) · [Server account](../screens/Yabai.html?view=account&size=0) · [Not connected](../screens/Yabai.html?view=signIn&size=0) · [Edit account](../screens/Yabai.html?view=credentials&size=0) · [Syncing library](../screens/Yabai.html?view=refresh&size=0) · [Cached covers](../screens/Yabai.html?view=cache&size=0) · [Preload errors](../screens/Yabai.html?view=coverfail&size=0) · [Reading defaults](../screens/Yabai.html?view=defaults&size=0)

## 6 · Readers

### 6.1　Reader shell

Depends on 1.1, 5.4.

[Android · feature/reader-core](../../../../feature/reader-core)　[iOS · FeatureReaderCore](../../../../ios/YabaiKit/Sources/FeatureReaderCore)

Resume the correct locator. Toggle bars, scrub, rotate, restore progress and return to the originating list or shelf. Keep the reader free of ambient effects.

[Opening](../screens/Yabai.html?view=opening&size=0) · [Reading controls](../screens/Yabai.html?view=chrome&size=0)

### 6.2　EPUB layout

Depends on 6.1.

[Android · feature/reader-epub](../../../../feature/reader-epub)　[iOS · FeatureReaderEPUB](../../../../ios/YabaiKit/Sources/FeatureReaderEPUB)

Test publisher styles, both directions, chapters, margins, continuous and spread layout. Retain the text anchor after reflow. Verify page paper survives an app theme switch.

[EPUB · immersion](../screens/Yabai.html?view=epub&size=0) · [Contents](../screens/Yabai.html?view=chapters&size=0) · [Typography](../screens/Yabai.html?view=text&size=0) · [Font chooser](../screens/Yabai.html?view=fonts&size=0) · [Spacing](../screens/Yabai.html?view=spacing&size=0) · [Page & colour](../screens/Yabai.html?view=paper&size=0) · [Layout](../screens/Yabai.html?view=layout&size=0) · [Continuous text](../screens/Yabai.html?view=scroll&size=0)

### 6.3　Notes and translation

Depends on 6.2.

[Android · feature/translation](../../../../feature/translation)　[iOS · FeatureTranslation](../../../../ios/YabaiKit/Sources/FeatureTranslation)

Select text, follow and return from a note. Verify language download, offline result, provider fallback, cancellation and OS share with test content.

[Text selection](../screens/Yabai.html?view=selection&size=0) · [Footnote](../screens/Yabai.html?view=note&size=0) · [Go to note](../screens/Yabai.html?view=endnote&size=0) · [Translation](../screens/Yabai.html?view=translate&size=0) · [Full translation](../screens/Yabai.html?view=full&size=0) · [System handoff](../screens/Yabai.html?view=share&size=0) · [Languages](../screens/Yabai.html?view=language&size=0) · [Language download](../screens/Yabai.html?view=model&size=0) · [Device fallback](../screens/Yabai.html?view=fallback&size=0) · [Translation failure](../screens/Yabai.html?view=transfail&size=0)

### 6.4　Fixed pages

Depends on 6.1.

[Android · feature/reader-pdf](../../../../feature/reader-pdf)　[iOS · FeatureReaderPDF](../../../../ios/YabaiKit/Sources/FeatureReaderPDF)

Exercise platform edge taps or swipes, zoom, pan, page indicator and restoration. Leave document colours intact.

[PDF](../screens/Yabai.html?view=pdf&size=0) · [Zoom & pan](../screens/Yabai.html?view=zoomed&size=0)

### 6.5　Comics

Depends on 6.1.

[Android · feature/reader-comics](../../../../feature/reader-comics)　[iOS · FeatureReaderComics](../../../../ios/YabaiKit/Sources/FeatureReaderComics)

Test both archives, RTL seek and spreads, vertical mode, page picker, fit and page numbering. Respect book, series and library preferences.

[CBZ · paged](../screens/Yabai.html?view=cbz&size=0) · [CBR · continuous](../screens/Yabai.html?view=cbr&size=0) · [Right to left](../screens/Yabai.html?view=rtl&size=0) · [Page picker](../screens/Yabai.html?view=picker&size=0) · [Comic preferences](../screens/Yabai.html?view=comicprefs&size=0)

### 6.6　Completion and recovery

Depends on 6.2, 6.4, 6.5, 3.3, 4.2.

[Android · ReaderFinishedHost](../../../../app/src/main/java/com/example/unifiedreader/ReaderFinishedHost.kt)　[iOS · ReaderFinishedHost](../../../../ios/YabaiKit/Sources/YabaiApp/ReaderFinishedHost.swift)

Use real completion thresholds. Distinguish list next and series next. Cover redownload, reselect, locked and empty files, authentication and timeout without losing position.

[Finished & next](../screens/Yabai.html?view=end&size=0) · [Next in list](../screens/Yabai.html?view=orderend&size=0) · [List finished](../screens/Yabai.html?view=listend&size=0) · [Damaged download](../screens/Yabai.html?view=broken&size=0) · [Moved file](../screens/Yabai.html?view=lost&size=0) · [Locked PDF](../screens/Yabai.html?view=locked&size=0) · [Unsupported format](../screens/Yabai.html?view=unsupported&size=0) · [Expired session](../screens/Yabai.html?view=signedout&size=0) · [No readable pages](../screens/Yabai.html?view=nopages&size=0) · [Server timeout](../screens/Yabai.html?view=timeout&size=0)

## 7 · Settings & recovery

### 7.1　Settings and metadata

Depends on 2.4, 5.5.

[Android · feature/settings](../../../../feature/settings)　[iOS · SettingsRoute](../../../../ios/YabaiKit/Sources/YabaiApp/SettingsRoute.swift)

Preserve phone back stack and tablet selection. Reorder and hide filters. Review tag classification, then check saved and temporary filters.

[Settings](../screens/Yabai.html?view=settings&size=0) · [Filter order](../screens/Yabai.html?view=chips&size=0) · [Tag suggestions](../screens/Yabai.html?view=tags&size=0) · [Classify tag](../screens/Yabai.html?view=tag&size=0)

### 7.2　Languages and notices

Depends on 6.3, 7.1.

[Android · feature/settings](../../../../feature/settings)　[iOS · FeatureSettings](../../../../ios/YabaiKit/Sources/FeatureSettings)

Keep provider keys in secure storage. Verify invalid, saved and removed states. Respect system language management and ship each platform’s real notices.

[Translation settings](../screens/Yabai.html?view=translation&size=0) · [Device languages](../screens/Yabai.html?view=languages&size=0) · [DeepL key](../screens/Yabai.html?view=key&size=0) · [Key rejected](../screens/Yabai.html?view=badkey&size=0) · [Licenses](../screens/Yabai.html?view=licenses&size=0) · [Component notice](../screens/Yabai.html?view=notice&size=0)

### 7.3　Android updater

Depends on 7.1.

[Android · feature/updates](../../../../feature/updates)　Android only

Preserve all package and signing checks. Test release notes, permission denial, interruption, storage and validation errors with fixtures. Never install a build during UI checks.

[Android · version](../screens/Yabai.html?view=version&size=0) · [Release notes](../screens/Yabai.html?view=update&size=0) · [Downloading update](../screens/Yabai.html?view=install&size=0) · [Installer permission](../screens/Yabai.html?view=permission&size=0) · [Verification failed](../screens/Yabai.html?view=checksum&size=0) · [What’s new](../screens/Yabai.html?view=updated&size=0) · [Verified download](../screens/Yabai.html?view=ready&size=0) · [Installing](../screens/Yabai.html?view=installing&size=0) · [Storage full](../screens/Yabai.html?view=space&size=0) · [Installer cancelled](../screens/Yabai.html?view=interrupted&size=0) · [Different signing key](../screens/Yabai.html?view=wrongkey&size=0) · [Wrong package](../screens/Yabai.html?view=notapp&size=0) · [Older version](../screens/Yabai.html?view=older&size=0) · [Check failed](../screens/Yabai.html?view=checkfailed&size=0) · [Interrupted download](../screens/Yabai.html?view=downloadfailed&size=0) · [Install failed](../screens/Yabai.html?view=installfailed&size=0) · [Up to date](../screens/Yabai.html?view=latest&size=0)

## 8 · Release review

### 8.1　Acceptance and rollout

Depends on 7.2, 7.3, 6.6, 4.4, 4.5, 2.5.

[Android · app](../../../../app)　[iOS · YabaiApp](../../../../ios/YabaiKit/Sources/YabaiApp)

Compare native screenshots and interactions with the system. Check large type, accessibility, restoration, slow network, motion and launch. Document exceptions, regression coverage and rollback before removing old surfaces.
