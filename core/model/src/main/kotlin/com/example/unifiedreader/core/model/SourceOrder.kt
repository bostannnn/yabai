package com.example.unifiedreader.core.model

/** Present sources in the saved rail order; sources absent from that order follow in declaration order. */
fun Iterable<SourceType>.inRailOrder(sourceOrder: List<SourceType>): List<SourceType> =
    distinct().sortedWith(
        compareBy<SourceType> { source -> sourceOrder.indexOf(source).takeIf { it >= 0 } ?: Int.MAX_VALUE }
            .thenBy(SourceType::ordinal),
    )
