package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import kotlinx.serialization.SerializationException

private const val FULL_PERCENT = 100.0

internal fun verifyProgressResults(writes: List<BookOrbitProgressWrite>, results: List<BookOrbitProgressResult>) {
    val byFile = results.associateBy { it.fileId }
    val complete = results.size == writes.size && byFile.size == writes.size
    if (!complete || writes.any { !it.accepts(byFile[it.fileId]) }) {
        throw SerializationException("Invalid BookOrbit progress receipt.")
    }
}

private fun BookOrbitProgressWrite.accepts(result: BookOrbitProgressResult?): Boolean {
    val remote = result?.progress ?: return false
    val stamp = remote.updatedAt.toServerEpochMillisOrNull()
    val valid = remote.fileId == fileId && remote.percentage != null && remote.percentage in 0.0..FULL_PERCENT
    val sent = editedAt.toServerEpochMillisOrNull()
    return valid && stamp != null && when (result.status) {
        "saved" -> true
        "superseded" -> sent != null && stamp > sent
        else -> false
    }
}
