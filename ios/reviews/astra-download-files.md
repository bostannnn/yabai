# Remote download files

## Findings and changes

- Both clients accepted an unsolicited HTTP 206 as a complete book. `CoreNetwork/StreamingDownloadSupport.swift` now requires a full 200 response for documents, rejects range headers, HTML and empty bodies, and checks unencoded Content-Length against the file size. URLSession decodes compressed transfers, so their wire lengths are not comparable. Kavita and Grimmory still check authentication before reading the body.
- A writer that returned after cancellation could publish a file and then report failure. `CoreModel/AtomicFiles.swift` checks cancellation before rename, propagates directory creation errors, and never recursively removes a directory occupying the temporary path.
- `FeatureDownloads/RemoteDocumentDownloadRepository.swift` and new `RemoteDocumentStorage.swift` own publication. Persistent downloads and the separate Grimmory reader cache stage nonempty regular files before rename. A per-destination lock coordinates writes and deletion across instances. Existing cache names and offline lookup before session checks are preserved.
- `AppGrimmory/RemoteDocumentReadCache.swift` keeps reachability unchanged on storage exhaustion and local file errors, permitting retry after storage is freed. The shared address failover policy is unchanged.
- Both sources required changes in their API clients (`DataKavita/KavitaApi.swift`, `DataGrimmory/GrimmoryApi.swift`) to pass response metadata, and their application adapters (`AppKavita/KavitaContentRepository.swift`, `AppGrimmory/GrimmoryContentRepository.swift`) to write to the single staging location.

## Android comparison

Compared `RemoteDocumentDownloadRepository.kt:46–97`, both source content repositories, `RemoteDocumentReadCache.kt:29–77`, `AtomicFiles.kt:15–35`, `StreamingDownloadSupport.kt:8–23`, `KavitaApi.kt:667–695`, and `GrimmoryApi.kt:594–609`. Kotlin accepts successful status codes and streams to EOF, locks downloads per instance, deletes independently, and passes read-cache I/O failures to connectivity handling. The stricter checks and locking above are deliberate iOS reliability differences. The port plan should record that FeatureDownloads now owns staging and the two server closures fill the temporary file.

## Verification and limits

Both Kotlin repository tests and all five Kotlin reader-cache tests already have Swift counterparts. None skipped or weakened. Added 12 Swift test functions across `RemoteDocumentReliabilityTests.swift`, `RemoteDocumentReadCacheTest.swift`, `StreamingDownloadSupportTest.swift`, `KavitaTransportRegressionTests.swift` and `GrimmoryTransportRegressionTests.swift`. They cover interruption, retry, offline reopen, cancellation, delete during transfer, directory conflicts, simulated full disk, partial responses, lengths and compressed or chunked transfers.

Scoped `git diff --check` passed. The coordinating session runs `ios/scripts/kit-test.sh` for the shared worktree.

No device or live-server tests. A nonempty pre-existing file, or an invalid payload without a trustworthy length or recognizable error type, can still be unreadable. There is no format parser or checksum at this boundary. A hard exit may leave a temporary sibling until that book is retried. Grimmory's existing name includes cover identity, so a changed cover URL can still cause a cache miss. No migration was attempted because the prior document version cannot be established from its name.
