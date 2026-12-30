package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.ui.components.AppCardPileAnchor
import com.example.unifiedreader.ui.components.AppCardPilePlace

internal data class JournalPlacePeriod(val period: JournalPeriod, val start: Long)

internal class JournalColumnPlaces {
    val anchors = listOf(AppCardPileAnchor(), AppCardPileAnchor())
    val initialOffsets: List<Int> get() = anchors.map { it.place?.offset ?: 0 }
    var touched = 0
    var pending: AppCardPilePlace? = null

    /** A panel inserted above can move both leading cards across the gap. The active card wins a collision. */
    fun deal(cards: List<JournalSlot>, single: AppCardPilePlace?, loading: Boolean): JournalColumnPlaces {
        val next = JournalColumnPlaces()
        next.touched = touched
        val incoming = single ?: pending
        if (loading) {
            // The interim order may put both keys on one side. Defer the transfer as well as the deal.
            next.pending = incoming
            anchors.forEachIndexed { index, anchor -> next.anchors[index].place = anchor.place }
            return next
        }
        for (index in listOf(1 - touched, touched)) {
            val place = anchors[index].place ?: continue
            val position = cards.indexOf(place.key)
            if (position >= 0) {
                next.anchors[position % 2].place = place
                if (index == touched) next.touched = position % 2
            }
        }
        val leading = cards.indexOf(incoming?.key)
        if (leading >= 0) {
            next.touched = leading % 2
            next.anchors[next.touched].place = incoming
        }
        return next
    }
}

/** Only card keys, offsets and relative positions outlive a wide page. Never retain a list, a page or its data. */
internal class JournalOverviewPlaces {
    private val periods = linkedMapOf<JournalPlacePeriod, JournalColumnPlaces>()
    private var server: String? = null
    private var lastSingle: JournalPlacePeriod? = null

    fun source(key: String) {
        if (key != server) {
            server = key
            periods.clear()
            lastSingle = null
        }
    }

    fun split(
        period: JournalPlacePeriod,
        cards: List<JournalSlot>,
        single: AppCardPilePlace?,
        loading: Boolean = false,
    ): JournalColumnPlaces {
        val previous = periods[period] ?: JournalColumnPlaces()
        return previous.deal(cards, single.takeIf { lastSingle == period }, loading)
    }

    /** Commit only when this layout is on screen. Reopening a period makes it the newest. */
    fun opened(period: JournalPlacePeriod, columns: JournalColumnPlaces) {
        lastSingle = null
        periods.remove(period)
        periods[period] = columns
        if (periods.size > Limit) periods.remove(periods.keys.first())
    }

    /** Only a collapse transfers a place. A phone keeps using its one continuous list across periods. */
    fun narrow(period: JournalPlacePeriod): AppCardPilePlace? {
        val collapse = lastSingle == null
        lastSingle = period
        val columns = periods[period] ?: return null
        return if (collapse) columns.pending ?: columns.anchors[columns.touched].place else null
    }

    fun save(): List<Any?> = buildList {
        add(server)
        add(lastSingle?.period)
        add(lastSingle?.start)
        for ((key, columns) in periods) {
            add(key.period)
            add(key.start)
            add(columns.touched)
            for (anchor in columns.anchors) AppCardPilePlace.saveTo(this, anchor.place)
            AppCardPilePlace.saveTo(this, columns.pending)
        }
    }

    companion object {
        private const val Limit = 12

        fun restore(saved: List<Any?>): JournalOverviewPlaces = JournalOverviewPlaces().apply {
            val values = saved.iterator()
            server = values.next() as String?
            val single = values.next() as JournalPeriod?
            val start = values.next() as Long?
            if (single != null && start != null) lastSingle = JournalPlacePeriod(single, start)
            while (values.hasNext()) {
                val period = JournalPlacePeriod(values.next() as JournalPeriod, values.next() as Long)
                val columns = JournalColumnPlaces()
                columns.touched = values.next() as Int
                for (anchor in columns.anchors) anchor.place = AppCardPilePlace.restoreFrom(values)
                columns.pending = AppCardPilePlace.restoreFrom(values)
                periods[period] = columns
            }
        }
    }
}
