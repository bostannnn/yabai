package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.inRailOrder

/** Only presentation order changes; counts and all other statistics stay intact. */
internal fun JournalStats.withSourceOrder(sourceOrder: List<SourceType>): JournalStats = copy(
    sourceCounts = sourceCounts.keys.inRailOrder(sourceOrder).associateWith(sourceCounts::getValue),
)
