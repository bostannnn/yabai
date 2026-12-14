# Local import recovery

`LocalDocumentRepository.swift` and `LocalDocumentStore.swift` now resolve the identity of an imported file under the repository's existing import lock. The GRDB DAO checks the primary key even when the library has yet to load. Reimporting the same relative file retains its ID and original import time. A different file with the same 32-bit hash receives a SHA-256 suffix derived from its relative name. That ID survives removal of the first file. If both keys belong to different files, the import fails before either row can be replaced.

Hydration skips records whose page metadata cannot be decoded and logs a warning without book details. The damaged row still reserves its ID. Reimporting the file can replace its bad metadata. Database read errors and cancellation still propagate. This change cannot reconstruct records overwritten in a previous version.

These are intentional iOS changes to the identity and hydration behavior in `LocalDocumentImportProbe.kt`, `LocalDocumentRepository.kt` and `LocalDocumentStore.kt`. The existing Kotlin test ports are unchanged. `LocalImportRecoveryTests.swift` adds two regressions covering the review's colliding names and damaged page list, including cold reimport, restart, deletion and repair.

Whitespace checks passed. The coordinating session owns the shared kit test run. No device or simulator runs were made in this session.
