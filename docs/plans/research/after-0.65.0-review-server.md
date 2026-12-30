**Do not ship yet. I found four blockers, five smaller fixes and one issue for later.** The most serious risks are exposing private highlights to another account, silently losing a rating and uploading incorrect reading progress.

I reviewed `0.65.0..HEAD` through `84dc4750`, including the joined code and the late fixes. This was a static, read-only review. I excluded the limitations explicitly accepted in both plans.

## BLOCKER

### 1. An upgrade can upload one account’s private highlights to another account

`BookOrbitHighlightStartup.kt:31–37` · `AnnotationDao.kt:38–44` · `OrbitHighlightSync.kt:50–63`

**Reproduce.** In 0.65.0, sign in as A, highlight a passage and add a private note. Sign in as B on the same server before upgrading. Upgrade and open the same book as B.

The migration assigns every ownerless BookOrbit highlight to the current account. The application has no evidence that B created those highlights. B can see A’s note, and opening the book can upload it to B’s account. Reused book identifiers on different servers present the same risk.

**Smallest fix.** Keep legacy highlights unassigned and local until the user confirms their destination account. Remove unconditional claiming from startup, opening a book and full Sync.

### 2. A lost rating response silently destroys a subsequent rating

`BookOrbitSourceJournalPusher.kt:89–104` · `BookOrbitEntryReceipts.kt:14–22` · `JournalLocalEdits.kt:62–66`

**Reproduce.** Start with three stars. Change to four. Let BookOrbit apply the PATCH but lose its response. Change to five stars before the next successful upload, then Sync.

The saved receipt still says three stars. The retry sees four on the server, interprets that as an independent edit, replaces five with four and marks the rating clean. The user's latest edit disappears.

The late fix handles a concurrent edit when the first response arrives successfully. It misses an acknowledged-on-server write whose response never arrives.

**Smallest fix.** Persist the attempted rating before sending the PATCH. On retry, recognize that value as a possible successful previous write and preserve the subsequent local edit.

### 3. Replacing a PDF can turn halfway through into finished

`BookOrbitReconciliation.kt:119–127` · `BookOrbitProgressUploads.kt:56` · `BookOrbitMovedFinish.kt:38–41` · `BookOrbitPositions.kt:21–29`

**Reproduce.** Read offline to page 50 of a 100-page PDF. Replace its primary file on BookOrbit with a 200-page PDF under the same book ID. Run Sync.

Reconciliation correctly converts 50% to page 100 of the replacement. The uploader subsequently uses the old reader session’s 100-page count to recalculate the percentage. It sends `page=100, percentage=100`.

BookOrbit can mark the book finished, and other devices receive the wrong place. The late fix protecting explicit Mark as read does not protect ordinary reading.

**Smallest fix.** Invalidate the old session length when changing files. Preserve the portable fraction until the replacement file’s length is established.

### 4. Light refresh can change the file underneath a closing reader

`OrbitLightRefresh.kt:69–77` · `OrbitLightCatalog.kt:28–45,61–74` · `AppPendingProgressFlushCoordinator.kt:232–240`

**Reproduce.** Open file A. Replace the primary file with B on the server. Let light refresh inspect the empty pending queue. Close the reader and save a new position while refresh is fetching series information or preparing its catalogue write.

The refresh can publish B using its earlier queue snapshot. The later pending check protects the reading pull, but the catalogue already identifies the book as B. The upload coordinator prefers that catalogue entry over the reader’s retained item.

A page or CFI belonging to A can consequently be uploaded against B. Subsequent full Sync may also have lost the old file identity needed for conversion.

**Smallest fix.** Defer primary-file replacements to full Sync during light refresh. Retain the originating file ID alongside pending reader positions so a later uploader can reject a mismatched file.

## SHOULD FIX

### 5. Automatic refresh can enter a write-enabled full Sync

`OrbitLightRefresh.kt:40–47` · `BookOrbitCatalogSyncService.kt:132–149` · `BookOrbitProgressSyncService.kt:126–142,165–171`

**Reproduce.** Upgrade an installation without the new change marks, or lose the catalogue index. Start an automatic refresh with an empty queue. Edit a rating while the full catalogue is downloading, before the upload plan is assembled.

The fallback invokes full Sync under `OrbitSyncRun`. It can pick up and upload the new edit, reconcile highlights and remove missing catalogue entries. The initial empty-queue check provides no continuing protection.

**Smallest fix.** Require Settings → Sync to establish a missing baseline. Keep automatic and library refresh strictly pull-only.

### 6. A server highlight can land on the wrong occurrence of identical words

`EpubCfiRange.kt:18–37` · `EpubCfiChapter.kt:23–54`

**Input.** A server highlight containing `echo` with this CFI:

```text
epubcfi(/6/2!/4/2[target],/1:0,/1:4)
```

The chapter now contains:

```html
<html><head/><body>
<p id="other">echo here</p>
<p id="target">echo there</p>
</body></html>
```

The resolver ignores the intermediate `[target]` assertion and follows the numerical path into the first paragraph. The word check passes. The uniqueness check also passes because its surrounding context was built from the wrong paragraph.

**Smallest fix.** Validate asserted IDs at every element step. Resolve the asserted element correctly or leave the highlight unplaced when the path disagrees.

### 7. A highlight without a CFI permanently obstructs synchronization

`AnnotationStore.kt:94–109` · `AnnotationDao.kt:32–44` · `OrbitHighlightSync.kt:87–92` · `OrbitLightReading.kt:21–26`

**Reproduce.** Upgrade with a legacy highlight that has a Readium locator but no CFI, or create one whose CFI exceeds the storage limit.

The row becomes `DIRTY`. The uploader excludes it permanently, while Settings and light refresh continue counting it as pending. Reading changes from another device can indefinitely stop arriving for that book. It can also prevent automatic baseline establishment.

The accepted limitation is that this highlight stays on the device. Blocking other synchronization is a separate fault.

**Smallest fix.** Classify unlinked highlights without a usable CFI as `LOCAL_ONLY`, including during legacy migration. Explain their local status in the highlights sheet.

### 8. Opening a comic can generate a finish without reading

`ComicsReaderEntry.kt:299–308` · `BookOrbitReaderPolicy.kt:60–66` · `ComicsReaderSessionAdapter.kt:87–109` · `JournalRecordingAdapters.kt:102–124`

**Reproduce.** Have an unfinished comic at page 98 of 100. Lower the library finish threshold from 100% to 98%. Refresh the library, open the comic and leave it untouched.

Restoring the reader immediately saves the page. The BookOrbit wrapper predicts a finish, bypassing the adapter’s same-page protection. A dirty position and a finish event can be generated without any navigation.

**Smallest fix.** Suppress threshold-based promotion when restoring an unchanged page. Apply the prediction after actual reading movement or an explicit finish action.

### 9. Library completion can contradict BookOrbit’s status

`AppProgressSummaries.kt:26–46,92–99,120–137` · `LibraryProgress.kt:5–6` · `LibraryReadAgain.kt:9–14`

**Reproduce.** Start rereading a finished PDF while retaining its last-page position. Pull the resulting BookOrbit status and position.

The progress record correctly says unfinished, but its fraction is `1.0`. Library treats any fraction of at least `0.999` as complete. The book can still appear in Finished and offer Read again.

The joined implementation protects unfinished BookOrbit comics from this inference. PDFs and EPUBs remain exposed.

**Smallest fix.** Make the authoritative completion flag determine BookOrbit completion across all formats. Keep the displayed progress independent of that decision.

## LATER

### 10. A queued Read again request is invisible to Settings

`BookOrbitRereads.kt:22–34,48–62` · `BookOrbitUploadStatus.kt:27–43,53–70` · `BookOrbitGoneUploads.kt:108–114,131–152`

**Reproduce.** Tap Read again on a downloaded book while offline. Close it immediately without changing the page or recording a sitting. Inspect Settings.

The durable `orbit-reread:` request survives, but the upload summary does not include that receipt. Settings can say **Everything is uploaded**. If the book disappears, Keep and Discard also leave this request untouched. A later Sync can still start the reread when the book returns.

**Smallest fix.** Include owner-scoped reread receipts in the upload summary, retry and unavailable-book resolution. Delete only the exact receipt the user chose to resolve.

## What I could not judge by reading

- A real Room 38 → 39 upgrade with existing annotations. The four nullable columns, migration SQL and exported schema agree on inspection.
- Actual BookOrbit administrator-key responses and permission changes. The superuser download mapping looks correct in the code.
- Whether Readium draws every resolved range at the intended location on a device.
- Real network cancellation, lost responses and process death at each persistence boundary.
- The timing of automatic refresh, reader closure, Delete and Undo against a live server. I found no additional definite Delete/Undo defect in the inspected paths.
- Build, migration-test and runtime results. I ran no Gradle commands, emulator or network requests and changed no files.