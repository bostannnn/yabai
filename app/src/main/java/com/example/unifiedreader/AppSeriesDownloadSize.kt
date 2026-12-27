package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import java.util.Locale
import javax.inject.Inject
import kotlin.math.roundToLong
import kotlinx.coroutines.withContext

class AppSeriesDownloadSize @Inject constructor(
    private val kavita: KavitaSeriesDownloadSize,
    private val dispatchers: AppDispatchers,
) {
    suspend fun of(items: List<ReadableItem>): Long? = withContext(dispatchers.default) {
        // Local and Grimmory metadata carry no byte count to include in a total.
        if (items.isEmpty() || items.any { it.sourceType != SourceType.KAVITA }) null else kavita.of(items)
    }
}

internal fun downloadSizeLabel(bytes: Long): String {
    if (bytes < MEGABYTE) return "Under 1 MB"
    val megabytes = bytes.toDouble() / MEGABYTE
    val step = if (megabytes < SMALL_DOWNLOAD_MB) SMALL_STEP_MB else LARGE_STEP_MB
    val rounded = (megabytes / step).roundToLong().coerceAtLeast(1) * step
    return if (rounded < MEGABYTES_PER_GB) {
        "About $rounded MB"
    } else {
        String.format(Locale.ROOT, "About %.1f GB", megabytes / MEGABYTES_PER_GB)
    }
}

private const val MEGABYTE = 1_000_000L
private const val SMALL_DOWNLOAD_MB = 100
private const val SMALL_STEP_MB = 5
private const val LARGE_STEP_MB = 10
private const val MEGABYTES_PER_GB = 1_000
