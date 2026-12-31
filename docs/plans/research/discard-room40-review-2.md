# Second review — safe Discard

**Release recommendation: BLOCK.** The redesign fixes several important problems, including the original migration heuristic, independent Journal field edits and ordinary account separation after a successful sync. I still found paths that can upload reading to the wrong account, delete a server review, authorize an unsafe Discard, or prevent subsequent syncs.

**For the owner's BookOrbit-only tablet, I found no release blocker.** The Room migration looks sound. I would expect the existing BookOrbit library, reading positions and pending uploads to survive the upgrade without intervention.

I reviewed `git diff bea50406..573a3d19`, the first review, the original brief and background documents, and both redesign reports. I independently exercised the migration and account-switch SQL in memory. I made no edits and ran no Gradle commands.

## 1. Verdict on all 14 earlier findings

**8 fixed, 5 partly fixed, 1 not fixed.** These verdicts concern the original scenarios. The redesign also introduces separate problems described below.

| # | Earlier finding | Verdict | What remains |
|---|---|---|---|
| 1 | Ordinary uploads become Keep-only on upgrade | **Fixed** | Credential timestamps and cached-login guesses are gone. Ordinary pending rows on an unchanged saved login remain eligible. |
| 2 | Migration assigns reading to the wrong account | **Not fixed** | The migration leaves ownership null, but the uploader authorizes those records against whichever login survived the upgrade. The original user harm remains. |
| 3 | Rating-only edits delete a server review | **Partly fixed** | New edits have independent field intent. Migrated pending combined edits can still delete or overwrite a review. |
| 4 | Incomplete catalogue authorizes Discard | **Partly fixed** | An independent lookup is required. Generic 404 responses and stale evidence can still authorize Discard. |
| 5 | A kept private review subsequently uploads | **Fixed** | Editing the rating alone no longer re-enables upload of a kept review. |
| 6 | Account collisions mix reading and edits | **Partly fixed** | Normal post-sync reader and Journal lookups are separated. The interval between connecting and syncing remains unsafe. Cold reader restoration also loses ownership. |
| 7 | Keep resolves another account's records | **Fixed** | Settings separates modern owners, and the transaction rejects mixed-owner selections. |
| 8 | Address changes strand reading | **Partly fixed** | Normalization and known aliases help considerably. New addresses, provisional identities and replacement servers remain problematic. |
| 9 | Duplicate Kavita chapters invalidate coverage | **Fixed** | `KavitaChapterCoverage.kt:3–5` compares distinct chapter IDs. |
| 10 | Retry leaves missing books waiting indefinitely | **Fixed** | Missing unconfirmed books receive Keep and guidance to run a full sync. Retry itself still does not perform that sync. |
| 11 | Kavita acknowledges an unsent review deletion | **Fixed** | Explicit clears issue a delete, and the returned review ID is retained. There is a separate receipt-content issue below. |
| 12 | Foreign positions prevent the active account's pull | **Fixed** | Successful owner activation moves foreign records aside before the active catalogue is applied. |
| 13 | Resolution repeatedly reads session history | **Fixed** | `ReadingResolution.kt:25–29` loads and indexes sessions once. |
| 14 | Removed books are difficult to identify | **Partly fixed** | Modern records retain display metadata. Orphaned legacy positions and ambiguous account labels remain difficult to distinguish. |

## 2. BLOCKER

### B1. Pre-upgrade account changes still allow uploads to the wrong account

**Earlier finding 2.**

`UnifiedReaderDatabaseMigration39To40.kt:36–48`  
`EncryptedCredentialStore.kt:45–56,81–94,118–124`  
`ReadingOwner.kt:60–75`  
`CatalogCoverage.kt:25–42`  
`GrimmoryJournalSyncSupport.kt:249–269,282–295`  
`KavitaJournalSyncSupport.kt:179–197`

**Scenario.** Account A has an unsent review, position and reading session for book 42. On 0.65.2 the owner connects account B, which also has book 42. A's unsent records remain on the device. The owner installs the update.

The old credentials have no `reading_version`, so B receives legacy eligibility. The migrated records have no owner and are marked `legacy`. The upload checks accept them under B.

Startup retry or B's next successful sync can send A's private review and reading history to B. Settings can present them as ordinary pending uploads, without warning.

The redesign moved the unsafe inference from migration into upload eligibility. **Nothing in the new code proves who wrote a v39 record.**

There is a fundamental limitation here. Two v39 installations can have identical stored data while one contains B's own reading and the other contains A's retained reading. An automatic migration cannot distinguish those histories.

**Fix.** Persist originating account information before the transition where possible. For existing ambiguous installations, require explicit association with an identified account before uploading uncertain records. If the owner accepts automatic legacy inheritance as a compatibility exception, document that it cannot meet the absolute cross-account safety requirement.

### B2. Legacy rating-only changes can still delete server reviews

**Earlier finding 3.**

`JournalReceipt.kt:15–18`  
`PendingJournalEdit.kt:15–28,51–56`  
`GrimmoryJournalSyncSupport.kt:263–269,429–441,467–477`

**Scenario.** On 0.65.2, a Grimmory book has a review on the server. Its review is absent from the local cache following an unsuccessful notebook pull. The owner changes only the rating offline and upgrades.

The migrated dirty entry has null field-intent flags. `sendsRating` and `sendsReview` both resolve to true. The uploader searches the server for the reserved review note, finds it and deletes it because the local text is blank.

An additional rating edit after upgrade can inherit the same pending review intent.

The modern rating-only path correctly avoids this problem. The legacy path retains the destructive behavior.

**Fix.** Never infer a review deletion from an empty legacy combined row. Retrieve the existing server review and establish field intent before sending a destructive change. Require an explicit decision if the two values cannot be reconciled safely.

### B3. Connecting another account can make subsequent syncs fail on a database constraint

**New regression.**

`RemoteSourceConnectionController.kt:88–99`  
`ReaderFinishedHost.kt:44,77–82,138–142`  
`JournalStore.kt:118–124`  
`JournalWriteContext.kt:14–16`  
`ReadingPartition.kt:8–11`  
`ReadingStorage.kt:27–38`

**Scenario.**

1. A has a Journal entry at `kavita:item:42`.
2. The owner connects B. A's cached catalogue is still visible.
3. Before B's catalogue sync, the owner finishes that cached book and rates it.
4. The Journal writer consults B's current credentials and stores the edit under A's held key. A's original entry remains at the ordinary key.
5. B's next sync activates its reading partition and tries to move the original entry to that already occupied held key.

I reproduced this using the schema and the actual rekeying SQL. SQLite rejects the update with:

```text
UNIQUE constraint failed: item_journal_entries.itemId
```

The transaction rolls back. Retrying sync encounters the same collision. Returning to A can also encounter the reverse collision.

**Fix.** Use a stable owner-and-item storage key, or perform account activation and Journal edits under the same partition boundary. Reconcile existing ordinary and held copies transactionally before either can be overwritten. Preserve both revisions until reconciliation succeeds.

### B4. The reader can fetch B's book while recording progress for A

**Earlier finding 6, remaining exposure.**

`RemoteServerLibraries.kt:136–154`  
`SourceSessionContracts.kt:71–75`  
`KavitaPageSource.kt:43–45,58–74`  
`ServerDocumentReadCache.kt:28–37`  
`RoomReaderSessionStore.kt:136–159`

**Scenario.** A and B have different books numbered 42. The owner connects B and opens A's still-visible cached catalogue entry before running a full sync.

The page loader selects credentials by source type. It can fetch chapter 42 from B while the reader continues holding A's catalogue item. Progress is saved under A's owner. Reconnecting A can subsequently upload progress produced while reading B's content.

The owner-aware progress getter helps after a successful partition switch. It cannot correct content fetched with the wrong credentials.

**Fix.** Immediately invalidate or isolate the previous account's catalogue when changing connections. Validate the item's owner against the active content session before opening, downloading or resuming a remote book. Bind an open reader to its original account throughout its lifetime.

### B5. An ambiguous 404 can still authorize destructive Discard

**Earlier finding 4.**

`GrimmoryRemoval.kt:7–14`  
`KavitaRemoval.kt:7–17`  
`MissingItemResponse.kt:9–15`  
`ReadingChoiceDao.kt:27–51`  
`ReadingCatalog.kt:58–69`

**Scenario.** A book moves from a visible library into one the user cannot access. Its original library remains visible. Alternatively, a temporarily shortened catalogue omits the book and its detail endpoint is unavailable behind a proxy.

The single-book endpoint returns HTTP 404 with an empty body or a generic response such as:

```json
{"error":"Not Found"}
```

Both responses satisfy `confirmsMissingItem()`. The app persists confirmed removal and offers Discard, potentially deleting the only unsent copy of the user's reading.

The response matcher recognizes certain English denial messages. It cannot distinguish an ordinary generic 404, a concealed permission failure and a resource-specific deletion response.

I verified what the client accepts. I could not independently verify the deployed Grimmory and Kavita server implementations for restricted-library responses. The read-only upstream source lookup was unavailable. I would therefore treat these response contracts as unverified release dependencies.

**Fix.** Require a verified server-specific deletion response that distinguishes an absent resource from insufficient access and an unavailable endpoint. Withhold Discard for ambiguous responses, including an empty generic 404, until that distinction is established.

### B6. Removal evidence can outlive the circumstances that established it

**New regression.**

`ReadingCatalog.kt:33–54,58–69`  
`ReadingChoiceDao.kt:45–51`  
`PendingReadingChoice.kt:23–30`  
`ReadingResolution.kt:20–28,47–53`

**Scenario.** A full sync confirms that A's book 42 is missing. The owner switches to B without syncing, then returns to A. Meanwhile the book has returned on A's server.

The stored evidence still matches A and book 42. The cached catalogue still lacks the book. Settings can offer Discard immediately after reconnection.

There is a second exposure. Evidence is associated with the owner and item ID, without recording the originating library or revisions that were probed. A later pending record for that ID can inherit earlier proof even when its own library would fail the coverage query.

I checked the latter behavior in SQLite. Changing the pending record's library can make the current coverage query return false while the previously stored evidence remains complete.

The transaction correctly validates the revisions displayed in Settings. It does not establish that the removal proof applies to those revisions and their current library.

**Fix.** Invalidate evidence on connection changes. Bind proof to the relevant library scope and the pending revisions it covered. Revalidate those conditions inside the resolution transaction, and require renewed evidence when they change.

## 3. SHOULD-FIX

### S1. A temporary profile failure can split one account into two identities

`ReadingOwner.kt:10–20,39–58`  
`ReadingCatalog.kt:105–118`  
`GrimmoryReadingOwner.kt:12–29`  
`KavitaReadingOwner.kt:16–34`

**Scenario.** The first profile request after upgrade fails temporarily, while the catalogue itself loads successfully. The account has no previously recorded numeric ID. The app stamps books using the username-derived owner.

The owner reads offline. On the next sync the profile endpoint succeeds. The numeric-account owner has a different hash, so reading from the previous sync becomes foreign and can appear as Keep-only.

Reconnecting the same account normally produces the numeric identity again. The advice to reconnect cannot recover the provisional records.

Conversely, after an account ID is established, a temporary profile failure can abort an otherwise usable catalogue refresh with an instruction to reconnect.

**Fix.** Avoid creating a second durable identity while account verification is unavailable. Establish a controlled transition from the provisional identity once continuity is verified. Distinguish temporary profile failures from actual account changes.

### S2. Cold reader restoration drops the book's owner

`AppActiveRouteStore.kt:110–133,139–168`  
`AppActiveRouteStateBridge.kt:23–32,53–58`  
`AppUiState.kt:177–180`  
`RoomReaderSessionStore.kt:136–139`  
`SavedReadingPosition.kt:12–19`

**Scenario.** The owner is reading a modern, owner-stamped book at page 180. Android kills the process. The app restores the active reader before the catalogue finishes loading.

The serialized fallback book contains no `readingOwner`. The reader can reject the real owner-stamped progress and open at the wrong place. An early save can manufacture a new `legacy` position, replacing clean progress or displacing pending progress.

This can happen on an unchanged account, especially with a large catalogue.

**Fix.** Persist and validate the reader's owner in the active-route snapshot, or wait for the corresponding owner-aware catalogue item before restoring or saving progress.

### S3. Ordinary page saves can erase migrated reader preferences

`RoomReaderSessionStore.kt:172,240–243,262–281`  
`ComicsReaderSessionAdapter.kt:89–109`

**Scenario.** A v39 comic has saved per-book reading preferences. After upgrade, the first catalogue sync stamps the book with an owner. The session getter still accepts its legacy reader state.

The next page-count update requires an exact owner match. It constructs a new empty session and replaces the old row, losing preferences the user did not change.

Separately, `ReadingResolution.kt:87–90` deletes the entire reader session when discarding a position, including unrelated per-book settings.

**Fix.** Adopt an eligible legacy reader session while preserving its preferences. When discarding progress, remove only the location-related state and preserve unrelated settings.

### S4. A partial Journal pull can erase a previously cached review

`GrimmoryJournalSyncSupport.kt:60–82,94–99,121–129`  
`JournalAcknowledgement.kt:6–7`  
`JournalDao.kt:245–278,318–328`

**Scenario.** The owner upgrades with a clean cached Grimmory review and rating. The first catalogue pull obtains the rating, but notebook export fails.

The incoming rating row has the new owner. The existing review has a null legacy owner. `canMergeReview()` rejects the cache because the owners differ. The incoming rating also prevents the existing entry from being preserved as a review-only row.

The review disappears locally despite the explicit instruction to preserve cached reviews after a partial pull.

**Fix.** Preserve eligible legacy review data during this transition without treating the cached text as a fresh server acknowledgement. Apply equivalent protection to partial Kavita pulls.

### S5. Grimmory can upload an already accepted legacy reading session twice

`JournalDao.kt:230–243,375–393`  
`GrimmoryCatalogSyncUploads.kt:68–85`  
`GrimmoryJournalSyncSupport.kt:282–296`

**Scenario.** Before upgrading, Grimmory accepts a reading session but the app loses the response. The local session remains dirty. After upgrading, a full sync pulls the corresponding server session.

The incoming session has a verified owner. The migrated local session has a null owner, so the overlap reconciliation rejects it. The dirty session survives and is submitted again.

This regresses the earlier reconciliation behavior and can duplicate reading history if the server accepts the second creation.

**Fix.** Reconcile eligible legacy sessions against a sufficiently precise server identity or idempotency key before retrying. Avoid deleting unrelated sessions merely because their times overlap.

### S6. Keep can silently stop uploading a different field from the one displayed

`JournalAcknowledgement.kt:14–19,34–39`  
`JournalReceipt.kt:15–18`  
`JournalUploadLabel.kt:14–24`  
`JournalResolution.kt:14–18`

**Scenario.** A legacy combined Journal upload sends its rating successfully, then fails to send its review. Settlement records `pendingRating = false` and leaves `pendingReview = null`.

The uploader interprets the null review flag as pending. The Settings label interprets it as false and can display **Rating**.

The book disappears and the owner presses Keep. The actual unsent review is now made local-only, although the owner was shown a rating.

**Fix.** Use the same effective field-intent calculation in upload, Settings and resolution. Explicitly display every field affected by Keep.

### S7. Keep has no protection against a replayed reader save

`RoomReaderSessionStore.kt:150–160,189–197,390–406`  
`PdfReaderSession.kt:132–136`  
`EpubReaderProgressFlush.kt:65–74`

**Scenario.** A surviving reader has a pending position for a missing book. The owner chooses Keep. A delayed reader stop or disposal callback saves the same location again with a fresh timestamp.

Discard establishes a tombstone that rejects this replay. Keep only changes the current position to `LOCAL_ONLY`. The subsequent save can replace it with a new dirty revision. Once the book returns, that position can upload.

**Fix.** Protect kept positions from identical replayed saves. Resume uploading only after a genuine new reading action changes the location or reading flags.

### S8. Kavita can restore review text that was never acknowledged by the server

`KavitaJournalSyncSupport.kt:215–217,231–240,440–468`  
`JournalAcknowledgement.kt:34–40`

**Scenario.** A review contains the application's legacy `YABAI_JOURNAL` metadata line. Kavita's uploader strips that line before sending the review. The receipt stores the original local text, including the stripped content.

The owner later edits the review, the chapter disappears, and the owner presses Discard. The app restores the local input as its acknowledged baseline even though it sent different text.

The same mismatch is possible if Kavita returns normalized review content.

**Fix.** Record the actual accepted review body, preferably from the returned DTO, with the exact submitted body as the fallback when the server confirms acceptance without returning content.

### S9. Large numbers of missing books can hold up sync and resolution

`ReadingCatalog.kt:40–69,79–86`  
`NetworkModule.kt:19–31`

**Scenario.** A library reorganization leaves 100 covered pending books absent from the catalogue. The catalogue request succeeds, then the server becomes slow or unreachable.

The app issues 100 sequential detail requests under the source refresh lock. At five seconds of socket delay each, that can approach eight minutes. Failures are caught individually and the loop continues. Resolution can return unsuccessfully while the lock is held.

**Fix.** Bound the overall verification time and request concurrency. Stop the batch on connectivity, authentication or widespread server failure. Leave unverified books Keep-only and explain that verification is incomplete.

## 4. LATER

### L1. Removed and foreign books can still be indistinguishable

`UnifiedReaderDatabaseMigration39To40.kt:44–48`  
`PendingPosition.kt:39–46`  
`PendingReadingChoice.kt:46–55`  
`SyncQueueRow.kt:65–75`  
`SyncStatusSettingsPage.kt:195–218`

**Scenario.** A legacy position has no surviving catalogue or Journal metadata. Settings displays “Book 42.” Alternatively, two accounts have the same username on different installations under the same hostname but different URL paths. The shortened account labels can look identical.

The migration can also borrow a catalogue title from a different historical account sharing the numeric ID. Long subtitles can truncate the actual list of pending changes.

**Fix.** Prefer metadata saved with the original reading. Show the saved connection name or a distinguishing safe address component, the date and the position. Give pending fields their own visible line.

### L2. Kept legacy reading can become inaccessible

`JournalVisibility.kt:8–16`  
`AppPendingRemoteSync.kt:163–175`  
`ReadingStorage.kt:27–38`

**Scenario.** The owner upgrades while signed out, chooses Keep for an old review and later reconnects. The record is local-only, excluded from the pending queue, and excluded from the active account's Journal.

The data remains in SQLite, but the user has no convenient way to find the review they chose to keep.

**Fix.** Provide a read-only collection of retained reading, including its original title and connection information, accessible independently of the active account.

## 5. Upgrade and migration verification

### Room 39 → 40

**I found no structural migration defect or unintended deletion of existing data.**

I replayed the migration against in-memory SQLite databases constructed from `39.json`, then independently compared the migrated structures with `40.json`.

| Check | Result |
|---|---|
| Existing columns, affinities and defaults | Preserved |
| 26 additional nullable columns | Match |
| New `reading_evidence` table | Matches |
| Five NOT NULL evidence columns | Match |
| Composite primary key `(owner, itemId)` | Matches |
| Existing indices and foreign keys | Preserved |
| Original populated column values | Preserved |
| Destructive fallback | None found |

The populated runs included 15,821 catalogue items and grid roots, 3,000 positions, 3,000 reader states, 2,000 Journal entries, 4,000 sessions and 2,000 events.

| Synthetic dataset | In-memory migration time |
|---|---:|
| BookOrbit | ~4 ms |
| Grimmory | ~13 ms |
| Kavita | ~13 ms |

These are host SQLite measurements. Actual tablet storage and transaction logging will affect the result. The metadata backfills use indexed catalogue lookups. I found no quadratic migration query.

### Which migration is registered?

**The connection lambda and the `emptyList()` migration no longer exist in this revision.**

`ReadingCatalogModule.kt:28–29` calls the ordinary database factory. `UnifiedReaderDatabase.kt:978–988,1026` registers the migration defined at `UnifiedReaderDatabaseMigration39To40.kt:6–33`.

There is one migration. It assigns no inferred owner.

### What the owner should expect

| Existing state | Expected behavior after installation |
|---|---|
| BookOrbit, including ordinary pending reading | Continues normally. No new ownership decision required. |
| Grimmory/Kavita clean positions, unchanged saved login | Remain available in the ordinary hydrated path. See S2 and S3. |
| Grimmory/Kavita pending positions, ratings and reviews, unchanged saved login | Eligible for automatic upload. Legacy Journal field ambiguity remains. |
| Grimmory pending sessions | Eligible for upload. Previously accepted sessions can be duplicated as described in S5. |
| Kavita reading sessions | Remain local/clean by design. |
| Legacy book missing from the catalogue | Keep-only. No Discard, even after confirmed removal. |
| Signed out at upgrade | Legacy rows remain unowned. A fresh sign-in does not automatically reclaim them. |
| Missing saved primary-address field | Credential loading returns no session. Legacy recovery has the same limitation. |
| Both addresses unusable | No reliable owner can be established. |
| Account changed before upgrade | Old records can upload to the wrong account. See B1. |

### Is the legacy connection recorded exactly once before any upload?

**No.** The normal startup ordering is sensible, but the implementation does not provide that stronger guarantee.

`AppStartupInitializer.kt:34–45` calls the pinning operation before storage bootstrap. `ReadingCatalogModule.kt:57–63` supplies both credential stores. The normal startup retry waits for reader and catalogue hydration at `AppProgressSyncStartupRetryCoordinator.kt:36–66`.

However:

- The initialization guard is process-local.
- Legacy eligibility originates from the credential format.
- Pinning a missing session records no durable signed-out decision.
- `EncryptedSourceSessionStore.kt:47–52,85–94` can treat a temporarily unreadable session as absent and retry loading it later.
- The eligibility marker is separate from the migrated database.

A clean reinstall normally has no previous records. Android backup is disabled at `AndroidManifest.xml:9`. A manually restored database without matching credentials cannot recover ownership automatically. Restoring inconsistent older credentials and database snapshots recreates the ambiguity in B1.

**Fix.** Record the completed legacy transition per database and source, including the absence of a connection. Require every upload entry point to observe that completed transition.

## 6. Identity behavior

The redesign substantially changes the fingerprint described in the original review. See `ReadingOwner.kt:10–58`.

| Change | Result |
|---|---|
| Password or token renewal | Stable |
| Kavita API-key renewal using the same account | Stable |
| Password/API-key login with the same verified account and continuing connection | Stable |
| Hostname case | Stable |
| Username case | Stable |
| Trailing slash | Stable |
| HTTP ↔ HTTPS with their respective default ports | Stable |
| Explicit default port | Stable |
| Adding or removing a backup | Normally stable |
| Switching to an already configured backup | Stable with the retained anchor |
| Completely new primary address | Can change owner |
| Different non-default port or URL path | Changes owner |
| Username fallback subsequently acquiring a numeric ID | Changes owner |
| Different account with a different verified numeric ID | Detected |
| Replacement server reusing address, username and numeric ID | Undetected |

A changed modern owner can normally be recovered by re-establishing the original identity and successfully syncing. The SQL collision in B3 is an exception. Legacy eligibility can be lost permanently after a connection change.

Neither client establishes a durable installation identity. Two unrelated servers placed behind the same address, or configured as interchangeable addresses, can share account numbers and usernames. Pending reading can then be delivered to the wrong installation.

Use verified installation identifiers where supported. Otherwise require explicit confirmation before linking an unfamiliar endpoint carrying an existing account's pending reading.

## 7. Single-book proof and Discard races

### Actual network checks

| Server | Request |
|---|---|
| Grimmory | `GET /api/v1/books/{number}?withDescription=false` |
| Kavita | `GET /api/Reader/chapter-info?chapterId={number}&includeDimensions=false` |

Both use bearer authentication and the same response matcher.

| Response or condition | Authorizes removal? |
|---|---|
| 200 or 204 | No |
| 400, 401 or 403 | No |
| 404 with an empty body | **Yes** |
| 404 containing generic `not found` or `not_found` | **Yes**, subject to exclusions |
| 404 with recognized English access-denial wording | No |
| HTML error page or recognized route/page error | No |
| 5xx, timeout or network failure | No |
| Changed endpoint path | No |
| Changed query parameters alone | Not checked |

A server that reports genuinely deleted chapters using 400, 204 or an unrecognized response leaves those chapters Keep-only. That is conservative, although it can make Discard unavailable indefinitely.

### Cases where I found no additional defect

- A selected revision changes before execution, including a same-timestamp edit.
- The book returns to the local catalogue before the final transaction.
- An ordinary failed or cancelled refresh after evidence invalidation.
- A fast Kavita refresh withholding full-sync evidence.
- A moved book remains accessible under the same ID.
- The original library disappears from the returned library list.
- A shared progress or Journal upload already owns the corresponding lock.
- A modern rating-only change is discarded with an accurately populated acknowledged review.
- A modern kept review remains private when only the rating subsequently changes.

`ResolveReadingUseCase.kt:23–55` and `ReadingResolution.kt:15–54` provide considerably better serialization and snapshot validation.

I found no independent Grimmory/Kavita library-deselection route equivalent to BookOrbit's **Libraries to sync** that establishes removal evidence.

The remaining problems are the authority and lifetime of proof, covered in B5 and B6.

## 8. Everyday performance, BookOrbit and Settings

### Hot paths

| Path | Review result |
|---|---|
| Hydrated page-turn save | No new per-save database read found. |
| Save before hydration | One targeted position lookup for Grimmory/Kavita at `RoomReaderSessionStore.kt:176–185`. |
| Catalogue refresh | No new database query for every catalogue item found. Evidence processing is batched. |
| First Grimmory refresh | Owner stamping can make existing catalogue records require rewriting. |
| First Kavita fast refresh | A single owner mismatch disables reuse of existing sync groups, potentially refetching every series. `KavitaCatalogSyncService.kt:238–249`. |
| Journal settlement | Transactional snapshot read and write at `JournalDao.kt:155–167`. No additional per-catalogue-item query found. |
| Missing-book confirmation | One sequential network request per distinct eligible missing book. See S9. |
| Keep/Discard with many sessions | One session-history read, followed by individual writes. |

The initial Kavita refresh cost matters on a large library. It is separate from the relatively cheap Room migration.

### BookOrbit

**I found no functional regression in BookOrbit's existing sync, Keep or Discard paths.**

The ownership requirement remains confined to Grimmory and Kavita. BookOrbit retains its independent Journal handling and additional-upload resolver.

Relevant checks include `JournalLocalEdits.kt:18–21`, `BookOrbitGoneUploads.kt:106–156`, `AdditionalUploads.kt:78–85` and `SyncStatusSettingsPage.kt:148–158`.

I would still require an upgrade test using a populated BookOrbit v39 database and the production provider before installing this branch over the owner's daily-use release.

### Settings

The principal states now have sensible actions.

| State | Available behavior |
|---|---|
| Present book, eligible upload | Ordinary pending queue |
| Foreign owner | Keep and reconnect guidance |
| Legacy reading without eligibility | Keep with explanation |
| Missing book without evidence | Keep and full-sync guidance |
| Failed removal confirmation | Keep and access-check guidance |
| Missing acknowledgement | Keep with explanation |
| Confirmed removal with required receipts | Keep and confirmed Discard |

I found **no ordinary constructed “1 book needs your choice” state with no Keep button**.

One unacknowledged field prevents Discard for the entire grouped book. That is conservative. The misleading labels and inaccessible retained records remain issues, as described above.

## 9. Tests and missing coverage

The passing suite is useful, particularly the new upload settlement and independent-field tests. It does not establish release safety for the scenarios above.

| Test | Remaining gap |
|---|---|
| `UnifiedReaderDatabaseSchemaTest.kt:119–194,209–243` | Checks migration structures and legacy values. Does not establish correct first-start upload authorization. |
| `ReadingCatalogModuleTest.kt:86–114` | Creates rows directly, manually clears intent flags and explicitly supplies `ReadingLogin(legacy = true)`. The decisive eligibility condition is supplied by the test. |
| `ReadingCatalogTest.kt:49–73` | Uses a null active session and no removal probe. Successful renewal of evidence is impossible in that fixture. |
| `DiscardCatalogTest.kt:72–90,118–150,189–205` | Mocked missing responses establish the client's expected result. They cannot establish real server permission semantics. |
| `JournalDaoTest.kt:463–499,563–599` | Changed unknown-owner overlap behavior. Verified-owner tests restore some coverage, but eligible legacy duplicate reconciliation remains untested. |
| `RemoteCatalogRepositoriesTest.kt:43` | The previous empty-source regression case was removed. Restore meaningful coverage using the production reading catalogue dependency. |

### Tests I would require before merging

1. **Production upgrade and startup retry.** Populated v39 databases for all three servers, actual credential storage, unchanged login, signed-out launch, failed credential read and pre-upgrade A→B switch.
2. **Real partition switching.** A cached book is edited after connecting B and before syncing. Both accounts must subsequently sync and retain their original records.
3. **Reader process death.** Restore an owner-stamped book before catalogue hydration and verify page, preferences and ownership after the first save.
4. **Legacy Journal matrix.** Rating-only, review-only, explicit clear, missing cached review, partial upload success, server acceptance followed by lost acknowledgement.
5. **Removal contracts.** Verified responses for deleted, inaccessible, moved and existing books on both supported servers, including proxy responses and interrupted verification.
6. **Evidence lifetime.** Connection switching, changed library scope, a new revision after proof and a returning book.
7. **Keep durability.** Delayed reader disposal, restart, reconnection, subsequent independent edits and accurate Settings labels.
8. **BookOrbit compatibility.** Populated v39 upgrade through the release provider, followed by ordinary reading, journal upload, Keep and Discard.

## Release recommendation

**Do not merge `573a3d19` into the daily-use release.**

The database migration can be retained. The immediate release gates are:

1. Prevent cross-account uploads, including ambiguous pre-upgrade records.
2. Eliminate destructive legacy review inference.
3. Make connection changes safe before the next catalogue sync and fix the reproduced SQL collision.
4. Establish authoritative, correctly scoped removal evidence.
5. Fix owner loss during reader restoration and preserve migrated reader preferences.

The redesign is a substantial improvement over the first implementation. The remaining risks include irreversible deletion and disclosure of private reading data. Those outweigh the benefit of shipping Discard now.