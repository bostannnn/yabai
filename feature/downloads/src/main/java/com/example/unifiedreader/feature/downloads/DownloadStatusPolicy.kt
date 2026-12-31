package com.example.unifiedreader.feature.downloads

internal val WaitingDownloadStatuses = setOf(
    DownloadEntryStatus.Queued,
    DownloadEntryStatus.PausedConnectivity,
)

// A running transfer can need rescheduling after interruption. Canceling only needs to be finalized.
internal val SchedulableDownloadStatuses = WaitingDownloadStatuses + DownloadEntryStatus.Running
