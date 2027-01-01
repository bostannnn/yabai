# Android reuse index

Open the linked declaration and find a live caller before writing code. Supply the content, state and callbacks.
Keep internal helpers in their module and fixtures in their test source set.

## Screens and controls

| I need | Use | Module |
|---|---|---|
| A book cover | [`BookCover`](../feature/library-covers/src/main/java/com/example/unifiedreader/feature/library/BookCover.kt) | `feature:library-covers` |
| A cover’s sampled colours and loading state | [`rememberCoverPalette`, `LibraryCoverSwatches`](../feature/library-covers/src/main/java/com/example/unifiedreader/feature/library/CoverPaletteSampler.kt) | `feature:library-covers` |
| Cover prefetch for a grid | [`rememberBookCoverViewport`](../feature/library-covers/src/main/java/com/example/unifiedreader/feature/library/LibraryVisibleCoverPrefetcher.kt) | `feature:library-covers` |
| A row with a cover (put BookCover in the cover slot) | [`AppBookRow`, `AppBookRowLine`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppBookRow.kt) | `core:ui-components` |
| A settings row (icon, title, supporting line, one trailing thing) | [`AppSettingsRow`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSettingsList.kt) | `core:ui-components` |
| A setting with a switch (pass onCheckedChange only when the switch has its own action) | [`AppSwitchRow`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSwitchRow.kt) | `core:ui-components` |
| The switch (pass null for onCheckedChange when the row handles taps) | [`AppSwitch`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppControls.kt) | `core:ui-components` |
| A sheet | [`AppAdaptiveSheet`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSideSheet.kt) | `core:ui-components` |
| A detail sheet that opens from a cover | [`LoopDetailSheet`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/LoopBookControls.kt) | `core:ui-components` |
| A sheet or panel header | [`AppPanelHeader`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppPanelHeader.kt) | `core:ui-components` |
| Sections inside a sheet | [`AppSheetLabel`, `AppSheetDivider`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSheetSections.kt) | `core:ui-components` |
| Done at the foot of a sheet (pass `fontWeight = null` for List order) | [`AppSheetDoneButton`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSheetDoneButton.kt) | `core:ui-components` |
| To run an action after a sheet closes | [`dismissThen`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSideSheet.kt) | `core:ui-components` |
| A plain empty result | [`LoopEmptyMessage`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/LoopEmptyMessage.kt) | `core:ui-components` |
| An illustrated empty state | [`AppEmptyState`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppEmptyState.kt) | `core:ui-components` |
| A menu anchored to a command in a Box | [`LoopCommandMenu`, `LoopMenuChoice`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/LoopMenu.kt) | `core:ui-components` |
| A menu of actions | [`AppMenu`, `AppMenuItem`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppMenu.kt) | `core:ui-components` |
| A reading status picker | [`ReadingStatusPicker`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/ReadingStatusPicker.kt) | `core:ui-components` |
| Library status choices and icons (internal) | [`LibraryStatusPicker`, `LibraryReadingStatus.glyph`](../feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryStatusPicker.kt) | `feature:library` |
| A reading progress bar on the grid | [`LoopReadingProgressBar`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppProgress.kt) | `core:ui-components` |
| A transfer progress bar (null while unknown) | [`AppProgressBar`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppProgress.kt) | `core:ui-components` |
| Drag to reorder a short Column with stable keys | [`rememberAppReorderState`, `appReorderableItem`, `AppReorderHandleIcon`, `movedItem`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppReorder.kt) | `core:ui-components` |
| Reader zoom and pan | [`ReaderZoomViewportState`](../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderZoomViewportState.kt) | `feature:reader-core` |
| Zoom pill placement above the reader dock and fade transitions | [`ReaderZoomOverlay`](../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderZoomOverlay.kt) | `feature:reader-core` |
| An onward swipe past the last page | [`ReaderEndSwipe`](../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderEndSwipe.kt) | `feature:reader-core` |
| Page margins and insets | [`appGutter`, `AppLayout`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppLayout.kt) | `core:ui-components` |
| A page section label | [`AppGroupLabel`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSettingsList.kt) | `core:ui-components` |
| A top bar | [`AppTopBar`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppTopBar.kt) | `core:ui-components` |
| A search field | [`AppSearchField`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSearchField.kt) | `core:ui-components` |
| A panel | [`AppPanel`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppPanel.kt) | `core:ui-components` |
| An announced notice with Undo | [`LocalAppToastState`, `AppToastMessage`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppToast.kt) | `core:ui-components` |
| Return to the Library pile from either grip (internal) | [`LibraryReturnHandle`, `BindLibraryReturn`](../feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryReturnHandle.kt) | `feature:library` |
| Hand off Show all’s parked filters to the grip and Undo | [`BindLibrarySearchReturn`](../feature/library/src/main/java/com/example/unifiedreader/feature/library/ReadingHeader.kt) | `feature:library` |
| A confirmation dialog | [`AppDialog`, `AppDialogConfirmButton`, `AppDialogDismissButton`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppDialog.kt) | `core:ui-components` |
| Delete confirmation and trigger for a list editor (internal) | [`ListDeleteConfirmation`, `ListDeletePrompt`](../feature/lists/src/main/java/com/example/unifiedreader/feature/lists/ListDeleteConfirmation.kt) | `feature:lists` |
| A button, icon button or busy indicator | [`AppButton`, `AppIconButton`, `AppButtonSpinner`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppButtons.kt) | `core:ui-components` |
| An icon | [`AppIcons`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppIcons.kt) | `core:ui-components` |
| A loading placeholder pulse | [`appSkeletonPulse`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSkeleton.kt) | `core:ui-components` |

## Labels and formatting

| I need | Use | Module |
|---|---|---|
| A short day with the year when needed | [`shortDayLabel`](../core/model/src/main/kotlin/com/example/unifiedreader/core/model/ShortDayLabel.kt) | `core:model` |
| A book count (plain, grouped via `::appCount`, or noun only) | [`bookCountLabel`](../core/model/src/main/kotlin/com/example/unifiedreader/core/model/BookCountLabels.kt) | `core:model` |
| A time of day in an explicit zone | [`clockLabel`](../core/model/src/main/kotlin/com/example/unifiedreader/core/model/ClockLabel.kt) | `core:model` |
| A Journal clock or duration (internal) | [`formatJournalTime`, `formatJournalMinutes`](../feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalOverviewModel.kt) | `feature:journal` |
| A Settings date and time or short clock label | [`formatSettingsMoment`, `formatSettingsShortMoment`](../feature/settings/src/main/java/com/example/unifiedreader/feature/settings/SettingsFormatting.kt) | `feature:settings` |
| A grouped count without a noun | [`appCount`](../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppTabPill.kt) | `core:ui-components` |
| A Lists book count with “No books yet” at zero | [`bookCountLabel`](../feature/lists/src/main/java/com/example/unifiedreader/feature/lists/UserListBooks.kt) | `feature:lists` |
| A series, issue or volume count | [`seriesCountLabel`, `comicCountLabel`](../core/model/src/main/kotlin/com/example/unifiedreader/core/model/ComicVolumeNames.kt) | `core:model` |
| Reader dock progress (one-based position) or a page label (zero-based index) | [`readerDockProgress`, `readerPagePercentLabel`](../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderSlider.kt) | `feature:reader-core` |
| Time left for one book from its journal sessions | [`readingTimeLeftMillis`](../core/model/src/main/kotlin/com/example/unifiedreader/journal/JournalReadingPace.kt) | `core:model` |
| Time left for multiple books in one pass over journal sessions | [`ReadingPaceAccumulator`](../core/model/src/main/kotlin/com/example/unifiedreader/journal/ReadingPaceAccumulator.kt) | `core:model` |

## Data and servers

| I need | Use | Module |
|---|---|---|
| Reader start, background and exit callbacks | [`rememberReaderSessionLifecycle`](../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderSessionLifecycle.kt) | `feature:reader-core` |
| Schedule comic preview windows and observe preview versions | [`ComicPreviewJobs`](../feature/reader-comics/src/main/java/com/example/unifiedreader/ComicPreviewJobs.kt) | `feature:reader-comics` |
| Reader progress between Room and a snapshot | [`ReadingProgressEntity.toSnapshot`, `ReaderProgressSnapshot.toEntity`](../source/core/src/main/java/com/example/unifiedreader/ReaderProgressEntityCodec.kt) | `source:core` |
| Reader progress to a sync snapshot (internal, pass `setAsideAtSave = null` for pending comparisons) | [`ReaderProgressSnapshot.toProgressSyncSnapshot`](../source/core/src/main/java/com/example/unifiedreader/ReaderSessionProgressStoreAdapter.kt) | `source:core` |
| Unsent uploads (DIRTY or FAILED) and their stored state names | [`SyncState.isPendingUpload`, `String.isPendingUploadState`](../core/model/src/main/kotlin/com/example/unifiedreader/core/model/DomainModels.kt) | `core:model` |
| Catalog items between Room and domain models | [`ReadableItemEntity.toDomainOrNull`, `ReadableItem.toEntity`](../core/database/src/main/java/com/example/unifiedreader/core/database/entity/RemoteCatalogEntityMappers.kt) | `core:database` |
| A Kavita chapter mapper (internal) | [`KavitaChapterDto.toCatalogEntry`](../data/kavita/src/main/kotlin/com/example/unifiedreader/data/kavita/KavitaDtos.kt) | `data:kavita` |
| A Grimmory book mapper (internal) | [`GrimmoryBookDto.toCatalogEntry`](../data/grimmory/src/main/kotlin/com/example/unifiedreader/data/grimmory/GrimmoryDtos.kt) | `data:grimmory` |
| A BookOrbit book mapper | [`BookOrbitBook.toCatalogEntry`](../data/bookorbit/src/main/kotlin/com/example/unifiedreader/data/bookorbit/BookOrbitMapping.kt) | `data:bookorbit` |
| To parse a server timestamp | [`toServerEpochMillisOrNull`](../core/model/src/main/kotlin/com/example/unifiedreader/core/model/ServerTimestamps.kt) | `core:model` |
| To catch failures while preserving coroutine cancellation | [`runSuspendCatching`](../core/model/src/main/kotlin/com/example/unifiedreader/core/model/SuspendCatching.kt) | `core:model` |
| List membership, manual drafts, Undo and server shelf failure reporting | [`ListMembershipActions`, `launchShelfChange`](../feature/lists/src/main/java/com/example/unifiedreader/feature/lists/ListMembershipActions.kt) | `feature:lists` |
| Run catalog work off the caller's thread and deliver ordered progress before returning | [`CatalogWork`](../source/core/src/main/java/com/example/unifiedreader/CatalogWork.kt) | `source:core` |
| Password sign-in and saved-session refresh preparation | [`PasswordConnectionPreparation`](../source/core/src/main/java/com/example/unifiedreader/PasswordConnectionPreparation.kt) | `source:core` |
| Validate a complete zero-based BookOrbit page sequence | [`BookOrbitPageValidation`](../data/bookorbit/src/main/kotlin/com/example/unifiedreader/data/bookorbit/BookOrbitPageValidation.kt) | `data:bookorbit` |
| Observe comic preferences and reconcile series and item overrides after hydration | [`ComicPreferenceObserver`](../feature/reader-preferences/src/main/java/com/example/unifiedreader/feature/reader/preferences/ComicPreferenceObserver.kt) | `feature:reader-preferences` |
| Comic preference inheritance and override reconciliation (internal) | [`InheritedComicPreference`](../feature/reader-preferences/src/main/java/com/example/unifiedreader/feature/reader/preferences/InheritedComicPreference.kt) | `feature:reader-preferences` |
| Comic library and series preference storage, reader readiness and hydration (internal) | [`ComicPreferenceStoreSupport`](../feature/reader-preferences/src/main/java/com/example/unifiedreader/feature/reader/preferences/ComicPreferenceStoreSupport.kt) | `feature:reader-preferences` |
| Library grid SQL ordering and last-read aggregation (internal) | [`LibraryGridSql`](../core/database/src/main/java/com/example/unifiedreader/core/database/dao/LibraryGridSql.kt) | `core:database` |
| Decode stored book and comic metadata across catalog projections (internal) | [`CatalogMetadataDecoder`](../core/database/src/main/java/com/example/unifiedreader/core/database/entity/CatalogMetadataDecoder.kt) | `core:database` |
| Quick and full library grid membership and ordering (internal) | [`LibraryVisibleProjection`](../feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryVisibleProjection.kt) | `feature:library` |
| A cache key using reference equality and identity hashing | [`IdentityBox`](../core/common/src/main/kotlin/com/example/unifiedreader/IdentityBox.kt) | `core:common` |
| Transform map values, dropping null results while preserving key order | [`mapNotNullValues`](../core/common/src/main/kotlin/com/example/unifiedreader/core/common/MapValues.kt) | `core:common` |
| Download waiting and scheduling states (internal) | [`WaitingDownloadStatuses`, `SchedulableDownloadStatuses`](../feature/downloads/src/main/java/com/example/unifiedreader/feature/downloads/DownloadStatusPolicy.kt) | `feature:downloads` |
| The active session for an item's source | [`activeSessionFor`](../data/repository/src/main/kotlin/com/example/unifiedreader/SourceSessionContracts.kt) | `data:repository` |
| Address failover for a stored session | [`runWithStoredSessionAddressFailover`](../data/repository/src/main/kotlin/com/example/unifiedreader/RemoteServerAddressFailover.kt) | `data:repository` |
| A Kavita server request (internal) | [`KavitaStoredSessionRequestRunner`](../source/kavita/src/main/java/com/example/unifiedreader/KavitaAuthHelpers.kt) | `source:kavita` |
| A Grimmory server request (internal) | [`GrimmoryStoredSessionRequestRunner`](../source/grimmory/src/main/java/com/example/unifiedreader/GrimmoryAuthHelpers.kt) | `source:grimmory` |
| A BookOrbit server request with failover (internal method) | [`BookOrbitServer`, `withSession`](../source/bookorbit/src/main/java/com/example/unifiedreader/BookOrbitServer.kt) | `source:bookorbit` |

## Tests

| I need | Use | Module |
|---|---|---|
| A test book in Kavita and shared app tests (supply format) | [`sampleItem`](../source/kavita/src/sharedTest/java/com/example/unifiedreader/KavitaTestSupport.kt) | `source:kavita` |
| Kavita catalog sync and credentials in source and app tests | [`FakeKavitaCatalogSyncer`, `FakeKavitaCredentialStore`](../source/kavita/src/sharedTest/java/com/example/unifiedreader/KavitaTestSupport.kt) | `source:kavita` |
| Grimmory catalog sync and credentials in source and app tests | [`FakeGrimmoryCatalogSyncer`, `FakeGrimmoryCredentialStore`](../source/grimmory/src/sharedTest/java/com/example/unifiedreader/GrimmoryTestSupport.kt) | `source:grimmory` |
| A catalog coordinator in app unit tests with configurable downloads, hydration and snapshot dispatchers | [`AppCatalogTestHarness`](../app/src/test/java/com/example/unifiedreader/AppCatalogTestHarness.kt) | `app` |
| A ViewModel in shared app tests (clear before resetting Main) | [`createViewModel`, `clearViewModel`](../app/src/sharedTest/java/com/example/unifiedreader/AppViewModelTestSupport.kt) | `app` |
| Kavita and Grimmory servers in app unit tests | [`RemoteSourceTestFixture`](../app/src/test/java/com/example/unifiedreader/RemoteSourceTestFixture.kt) | `app` |
| Journal model test data | [`JournalTestData`](../feature/journal/src/test/java/com/example/unifiedreader/feature/journal/JournalTestData.kt) | `feature:journal` |
| A BookOrbit source fixture | [`orbitTest`, `OrbitFixture`](../source/bookorbit/src/test/java/com/example/unifiedreader/BookOrbitTestSupport.kt) | `source:bookorbit` |
| A BookOrbit mock server with expected HTTP exchanges | [`withApi`, `Exchange`](../data/bookorbit/src/test/kotlin/com/example/unifiedreader/data/bookorbit/BookOrbitMock.kt) | `data:bookorbit` |

## If a piece is missing
1. Search the owning module and check the closest caller.
2. Extend the owner with a test that protects existing behaviour.
3. Keep one public entry point and update this index. Never make a private copy.
4. Report any exception, the behaviour that requires it and the test that covers it.
