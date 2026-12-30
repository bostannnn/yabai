package com.example.unifiedreader.feature.annotations

import com.example.unifiedreader.core.database.entity.AnnotationEntity

/** Only file numbers, digests and flags go in Room 39's remoteFingerprint.
 * The catalogue move prefixes the receipt in the same SQL statement that moves the mark.
 * A claim can seed just "file|" from the pre-upgrade catalogue. */
data class HighlightReceipt(
    val file: String? = null,
    val acknowledged: String? = null,
    val attempted: String? = null,
    val moved: Boolean = false,
    val unavailable: Boolean = false,
    val unsafe: Boolean = false,
) {
    fun encode(): String = buildString {
        if (moved) append("moved:")
        append(file.orEmpty()).append('|')
        append(acknowledged.orEmpty()).append('|')
        append(attempted.orEmpty()).append('|')
        if (unavailable) append('U')
        if (unsafe) append('X')
    }
}

val AnnotationEntity.highlightReceipt: HighlightReceipt
    get() {
        val raw = remoteFingerprint.orEmpty()
        val parts = raw.removePrefix("moved:").split('|')
        val flags = parts.getOrNull(FLAGS).orEmpty()
        return HighlightReceipt(
            file = parts.first().takeIf { it.toLongOrNull() != null },
            acknowledged = parts.getOrNull(1)?.ifEmpty { null },
            attempted = parts.getOrNull(2)?.ifEmpty { null },
            moved = raw.startsWith("moved:"),
            unavailable = 'U' in flags,
            unsafe = 'X' in flags,
        )
    }

private const val FLAGS = 3

/** A server projection belongs to the open reader only. It never replaces the upload receipt. */
data class HighlightProjection(val file: String, val cfi: String, val originalFile: String?, val originalCfi: String?)

/** Preserve both versions, server first. An empty local draft cannot clear a newer note. */
fun combinedNote(server: String?, local: String?): String? = when {
    local.isNullOrBlank() || local == server -> server
    server.isNullOrBlank() -> local
    else -> "$server\n\n$local"
}
