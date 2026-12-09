package com.example.unifiedreader

fun progressPushWarningMessage(
    sourceLabel: String,
    failures: List<Throwable>,
): String? {
    if (failures.isEmpty()) return null
    // The sync itself worked; what didn't upload stays queued for the next one.
    return "Some changes didn't upload to $sourceLabel and will go with the next sync " +
        "(${failures.first().userFacingMessage()})."
}
