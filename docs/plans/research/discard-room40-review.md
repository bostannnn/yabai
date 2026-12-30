# S3 review

**I would block this release for Grimmory and Kavita.** The database upgrade itself looks sound. The remaining risks are assigning reading to the wrong account, losing ordinary pending uploads during upgrade, and allowing Discard or Keep to affect reading the user did not intend to resolve.

**For the owner's BookOrbit-only tablet, I found no release blocker.** I would expect the existing library, positions, Journal and uploads to survive the upgrade without intervention.

I reviewed all 98 changed files, including the 24 additions, against HEAD and the S3 background documents. I made no edits and ran no Gradle commands.

## BLOCKER

### 1. Ordinary Grimmory uploads can become permanently Keep-only on upgrade

`ReadingCatalogModule.kt:60–74`  
`UnifiedReaderDatabaseMigration39To40.kt:61–84`  
`RemoteCoordinatorSupport.kt:267–270`

**Scenario.** The owner reads offline on Monday, leaving a position, rating, review and reading session unsent. On Tuesday, the same Grimmory account renews its credentials or completes another sync without successfully uploading those records. On Wednesday, the owner upgrades.

The migration treats the credentials XML modification time as the beginning of the current sign-in. Every position and Journal entry older than that time, and every session starting before it, retains a null owner.

Those records now require a choice despite belonging to the unchanged account. Reconnecting and successfully syncing cannot repair them. The uploaders explicitly reject null owners.

This can also happen to Kavita when it has no cached library login. Multiple historical Kavita cache identities prevent inheritance altogether.

**Fix.** Stop treating credential file modification time as account provenance. Use a durable account identity independent of credential renewal. Where v39 cannot establish ownership, provide an explicit, informed way to associate pending reading with the original account.

### 2. Migration can assign somebody else's reading to the current account

`UnifiedReaderDatabaseMigration39To40.kt:43–69,74–99`  
`RemoteSourceConnectionController.kt:83–99`  
`RemoteServerLibraries.kt:136–153`

**Scenario.** Account A has unsent reading for book 42. The owner connects account B on the same Kavita server before upgrading. The only surviving library cache entry identifies B, while the old catalogue and reading still belong to A.

A matching cached login makes `savedSince()` return zero. The cover URL proves the server address but contains no verified account identity. The migration assigns A's reading to B. Startup retry or the next sync can then upload A's review and position to B.

There is a related Grimmory problem. Connecting B leaves A's cached catalogue in place until the next sync. Reading that cached book after connecting B satisfies the timestamp check.

**Fix.** Require evidence tying each inherited record to the authenticated account that wrote it. A matching route, current library cache and file timestamp are insufficient. Quarantine ambiguous records until explicitly resolved.

### 3. Rating-only edits can delete an existing server review

`PendingJournalEdit.kt:12–23`  
`ReaderFinishedHost.kt:38–54,77–82`  
`GrimmoryJournalSyncSupport.kt:269–279`

**Scenario.** A Grimmory book has a clean, previously synced review. Its Journal row misses ownership inheritance during upgrade, while its catalogue item receives the current owner. The owner finishes the book and changes only its rating before another successful Journal pull.

`pendingEdit()` rejects the previous row because its owner differs. Since `editReview` is false, the new review becomes empty. The Grimmory uploader finds the existing reserved review note and deletes it.

A routine rating change has now deleted a real server review.

**Fix.** Persist independent pending-field intent. A rating-only edit must never execute review deletion or replacement. Preserve an unknown review until its server value is established.

### 4. A successful but incomplete catalogue can authorize Discard

`CatalogCoverage.kt:8–22`  
`GrimmoryApi.kt:321–337`  
`KavitaPagination.kt:37–41`  
`ReadingChoiceDao.kt:27–48`  
`ReadingCatalog.kt:35–43`

**Scenario.** Grimmory temporarily returns 1,900 of 2,000 books with HTTP success. All returned rows decode correctly. Book 42 is missing, but its library remains available.

Coverage starts as complete and remains complete. The catalogue replacement removes book 42 locally. The evidence query sees the library and missing book and records confirmed removal. Settings offers Discard, which can permanently delete the unsent reading.

Kavita has the same exposure when a truncated response lacks pagination metadata and contains fewer than 10,000 rows. A book moved into a newly inaccessible library also satisfies this condition if its original library remains visible.

I independently exercised the evidence SQL. The omitted book with its original library present produced `covered = 1`.

**Fix.** Require authoritative completeness for the relevant scope. Validate totals and page coverage where available. Otherwise independently confirm the missing book, or leave it Keep-only.

### 5. A kept private review can subsequently be uploaded

`ReadingResolution.kt:80–87`  
`JournalLocalEdits.kt:12–21`  
`PendingJournalEdit.kt:12–24`  
`GrimmoryJournalSyncSupport.kt:276–301`  
`KavitaJournalSyncSupport.kt:193–210`

**Scenario.** A book disappears while its review is unsent. The owner chooses Keep on this device. The book returns. The owner later changes only its rating.

The kept review is copied into the new dirty combined Journal row. Both uploaders send its text along with the rating.

The owner explicitly chose to keep that review on the device. It nevertheless reaches the server.

**Fix.** Keep must apply independently to the rating and review. A subsequent edit should enable uploads only for the field actually edited.

### 6. Account collisions still expose the wrong reading and can misdirect new edits

`RoomReaderSessionStore.kt:112–113`  
`EpubReaderEntry.kt:98–124`  
`PdfReaderSession.kt:76–80`  
`JournalStateComputer.kt:55–83,106–115`  
`JournalSheet.kt:329–347`

**Scenario.** A has an unsent position and private review for book 42. B has a different book with the same numeric ID. The owner switches to B and opens its book.

The EPUB and PDF readers consume the shared progress map directly, bypassing the owner-aware `getProgress()` check. They can open B's book at A's location.

Journal combines A's retained entry with B's catalogue title and cover. An edit through that Journal page inherits A's owner. Reconnecting A can subsequently upload an edit the owner made while looking at B's book.

**Fix.** Scope reader state, Journal lookups and presentation by owner and item ID. Keep foreign records separately accessible in Settings. Do not merge them into the active book's reader or Journal.

### 7. Keep can silently resolve another account's records

`SyncStatusSettingsPage.kt:146–150`  
`SyncQueueRow.kt:67–76`  
`ReadingChoiceRows.kt:27–35`  
`ReadingResolution.kt:40–46`

**Scenario.** A and B have pending Grimmory sessions for different books sharing ID 42. The owner is signed out or connected to C.

Settings groups the sessions by item ID alone, displays one title and the combined session count, and offers one Keep button. Pressing it marks both accounts' sessions local-only.

The user never saw the second book's identity or independently chose to stop uploading its reading.

**Fix.** Group by originating owner and book identity. Display separate rows and actions for collisions, including a safe account or server label.

## SHOULD-FIX

### 8. Normal address changes strand pending reading

`ReadingOwner.kt:8–15`  
`ServerBaseUrlValidation.kt:10–33`  
`DisplacedPositions.kt:16–23`  
`JournalDao.kt:135–140`

The fingerprint behaves as follows.

| Change | Fingerprint changes? |
|---|---|
| Token renewal, password renewal | No |
| Kavita renewal through its saved API key | No |
| Switching between configured primary and backup | No |
| Trailing slash | No |
| Adding, removing or changing backup URL | Yes |
| Changing primary address or swapping addresses | Yes |
| HTTP to HTTPS | Yes |
| Hostname case or explicit default port | Yes |
| Username case | Yes |
| Different server behind the same URL and username | No |
| Recreated account with the same username | No |

**Scenario.** The owner adds a backup URL while reading is pending. The app considers this a different owner. The records become Keep-only. Restoring the exact original configuration can recover ordinary records, but a subsequent edit at the same ID moves the old record to a synthetic `:held:` ID. That copy can never upload automatically, even after reconnecting the original account.

Conversely, replacing the server behind an unchanged URL can send old reading to the replacement.

**Fix.** Use verified server and account identifiers with recognized address aliases. Kavita already exposes an account ID through `KavitaApi.kt:336–343`. Preserve a recoverable original item ID for displaced records.

### 9. Kavita can permanently report an incomplete catalogue for valid data

`KavitaApi.kt:399–401`  
`KavitaDtos.kt:351–375`  
`KavitaCatalogTitleEnrichment.kt:35–53`

**Scenario.** A normal Kavita series contains the same chapter in its chapter list and volume list. The mapper deliberately deduplicates these representations. Coverage compares the deduplicated output count against the undeduplicated input count.

One such series invalidates removal evidence for the entire server. An unrelated genuinely removed book can never obtain Discard through full sync.

The repository already has examples of legitimate duplicates in `KavitaDtosTest.kt:232,364`.

**Fix.** Compare sets of distinct valid chapter IDs while separately tracking malformed or unprocessable records.

### 10. Retry can leave a genuinely removed book waiting indefinitely

`PendingReadingChoice.kt:34–39`  
`AppKavitaRemoteSource.kt:15`  
`KavitaCatalogSyncService.kt:106–113`  
`AppViewModel.kt:579–615`  
`PendingUploadCatalog.kt:32–37`

**Scenario.** The owner removes a Kavita book on the server and performs the usual library refresh, which uses fast sync. The book disappears locally without a removal evidence row.

Settings shows its ordinary waiting upload. Retry probes connectivity and tries flushing existing catalogue items. The missing book cannot be included. There is no Keep action or explanation that a full catalogue sync is required.

The same happens when reading is saved after a removal checkpoint that had no pending record for that book.

**Fix.** Give missing, unconfirmed records an actionable state with Keep and a clear instruction or button to perform full sync. Continue withholding Discard.

I found no literal case where a properly constructed S3 **“1 book needs your choice”** row lacks its Keep button. The dead end occurs in the waiting state.

### 11. Kavita can acknowledge a review deletion it never sent

`KavitaJournalSyncSupport.kt:193–214`  
`JournalAcknowledgement.kt:19–27`  
`KavitaApi.kt:525–543`

**Scenario.** The owner creates and successfully uploads a Kavita review, then clears it before the next Journal pull.

The uploader ignores the review DTO returned by `updateChapterReview()`. The local `remoteEntryId` can remain null. Clearing the review therefore skips `deleteChapterReview()`, yet settlement records an acknowledged empty review.

A later edit followed by removal and Discard restores that false empty baseline while the server still has the original text.

The missing review ID predates S3. Using the resulting state as authoritative Discard evidence makes it consequential here.

**Fix.** Persist the returned review ID and acknowledged fields. Establish that a review actually disappeared before issuing an empty receipt.

### 12. A kept or foreign position can prevent ordinary reading progress from syncing down

`RemoteProgressSyncPolicy.kt:84–87,102–103`  
`DisplacedPositions.kt:16–23`  
`RoomReaderSessionStore.kt:112–113`

**Scenario.** A has an unsent position. The owner switches to B, whose book has the same ID and an existing server position. B's successful full sync cannot apply its position because A occupies the shared key. Choosing Keep for A still leaves it blocking B's pull.

B's position remains unavailable until a new local edit displaces A, potentially overwriting B's actual progress.

**Fix.** Store retained foreign positions separately from the active account's current position. Allow B's acknowledged position to coexist with A's retained copy.

## LATER

### 13. Resolution becomes expensive for books with many sessions

`ReadingResolution.kt:22–24,31–35`  
`JournalDao.kt:37–38`  
`RoomReaderSessionStore.kt:361–372`

**Scenario.** A heavily read book has 300 pending sessions. The owner presses Keep. Validation reads the entire session history separately for each selected session, potentially materializing 90,000 session rows before writing.

The reader state monitor and both persistence mutexes are held during resolution. Saving another position can stall behind this work.

**Fix.** Read the book's sessions once inside the transaction, index by session ID, and compare the selected revisions against that map.

### 14. Removed books can be difficult to identify

`AppPendingRemoteSync.kt:161–177`  
`RoomReaderSessionStore.kt:124–129`  
`SyncQueueRow.kt:67–76`

**Scenario.** An old position has no surviving catalogue or Journal entry. Settings can only display “Book 42.” For new Kavita records, the saved raw title can be something like “Volume 1,” with no series name. Two removed books can consequently look identical.

**Fix.** Persist the catalogue's display title and subtitle when recording progress. Preserve available metadata during migration even when ownership cannot be established.

## Upgrade and everyday checks

### Room 39 → 40

I found **no schema mismatch, destructive fallback or unintended deletion in the migration SQL**.

I replayed the migration SQL using in-memory SQLite databases constructed from `39.json`, then compared the resulting columns, affinities, defaults, nullability, primary keys, indices and foreign keys against `40.json`.

| Check | Result |
|---|---|
| Existing columns and defaults | Preserved |
| 14 additional nullable columns | Match |
| `reading_evidence` and composite primary key | Match |
| Existing indices and foreign keys | Match |
| 15,821 catalogue items and grid roots | Preserved |
| 3,000 positions, 2,000 Journal entries, 4,000 sessions | Preserved |

The synthetic in-memory migration took approximately 2 ms without ownership backfill and 45–46 ms with backfill. These are desktop SQLite measurements. Tablet storage, transaction logging and the real catalogue's metadata sizes will affect actual duration. I found no quadratic migration query.

**The empty-list migration is not the one the release provider registers.** `ReadingCatalogModule.kt:26–32` passes the saved connection supplier to `UnifiedReaderDatabaseFactory.create()`. `UnifiedReaderDatabase.kt:979–991,1027` registers the parameterized migration. The empty-list instance is used for `allMigrations`.

If the supplier genuinely returns nothing, all existing data survives, but Grammarly/Kavita ownership remains null. Old pending records become Keep-only. Future sign-in does not bind them. Cached books can also produce new ownerless edits until a catalogue refresh stamps them.

### Hot paths

- **Page turns.** No new per-save database read after hydration. Before hydration, `RoomReaderSessionStore.kt:163–174` adds one targeted lookup for Grimmory/Kavita.
- **Catalogue refresh.** No new database query per catalogue book. Evidence invalidation and completion are batch operations. Kavita can refetch every series when even one cached item has a mismatched owner, at `KavitaCatalogSyncService.kt:238–246`.
- **Journal upload.** Each acknowledged rating adds a transactional read and write before final settlement. Early Kavita review deletion adds another. These are per uploaded edit, rather than per catalogue item.
- **Kavita reading sessions.** They remain clean locally by design, as specified in `SourceProfiles.kt:88–89`. Grimmory sessions remain uploadable.

### Discard races and BookOrbit

I found no additional defect in the following paths.

- A selected revision changed before execution, including a same-timestamp edit.
- A book returned to the catalogue before the final transaction.
- An ordinary failed or cancelled catalogue request.
- An upload already using the shared progress or Journal lock.
- A book moved between two accessible libraries while retaining its ID.
- Loss of access to the original library when that library disappears from the returned library list.
- Restoring an accurately populated acknowledged rating and review after a rating-only edit.

The local library-selection feature is currently implemented by BookOrbit. I found no Grimmory/Kavita deselection path that independently creates S3 removal evidence.

**BookOrbit:** I found no functional regression in its existing upload, Keep or Discard paths. It bypasses S3 ownership requirements and retains the separate additional-upload resolver. There is a minor wording change from “Unknown book” to a numeric book identifier.

## Test gaps

The passing suite does not establish release safety for the scenarios above.

| Test | Gap |
|---|---|
| `UnifiedReaderDatabaseSchemaTest.kt:119–190` | Supplies hand-built connection timestamps and cache entries. Misses real credential renewal, historical logins and account changes before migration. |
| `RemoteCatalogRepositoriesTest.kt:44–55` | Constructs the repository without `readingCatalog` and asserts that its reading state is null. This passes by construction. |
| `ReadingCatalogTest.kt:49–73` | An empty `full = true` callback establishes removal proof. No actual network response or completeness validation is exercised. |
| `PendingReadingChoiceTest.kt:20–58` | Injects already constructed evidence and owners. Does not test how real catalogue responses produce them. |
| `ReadingResolutionTest.kt:30–36,92–96,129–136` | Prepopulates correct acknowledged fields. Misses Kavita review creation, clearing, failed partial writes and later Discard. |
| `JournalReadingOwnerTest.kt:16–26` | Starts with matching owners and a known receipt. Misses migration-created null owners and editing a previously kept field. |
| `JournalDaoTest.kt:444–485,544–585` | Changed overlapping-session expectations to preserve unknown owners. Add corresponding verified-owner cases to retain the former everyday reconciliation coverage. |

I would also add end-to-end tests for legitimate duplicate Kavita chapters, malformed and silently shortened catalogues, account collisions through actual reader restoration, Keep followed by editing the other Journal field, and a populated BookOrbit v39 upgrade through the production database provider.

**Release recommendation:** retain the Room migration structure, fix the ownership and Journal problems before shipping, and withhold destructive Discard wherever catalogue completeness cannot be established.