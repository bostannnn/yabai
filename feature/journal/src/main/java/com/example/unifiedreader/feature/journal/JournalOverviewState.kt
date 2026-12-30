package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.isTraversalGroup
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.traversalIndex
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.components.AppCardPileAnchor
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LocalAppDockInset
import com.example.unifiedreader.ui.components.rememberAppCardPileAnchor

/** Lives alongside the Days state, including while a new period is loading. */
internal class JournalOverviewState(
    val single: LazyListState,
    val anchor: AppCardPileAnchor,
    val places: JournalOverviewPlaces,
) {
    var visible by mutableStateOf(emptyList<LazyListState>())
    // Each pile has one lazy item. Its initial offset is available before canScrollBackward is measured.
    val scrolled: Boolean get() = visible.any { it.firstVisibleItemScrollOffset > 0 }
}

private val PlacesSaver = listSaver<JournalOverviewPlaces, Any?>(
    save = { it.save() },
    restore = { JournalOverviewPlaces.restore(it) },
)

@Composable
internal fun rememberJournalOverviewState(source: String?): JournalOverviewState {
    val single = rememberLazyListState()
    val anchor = rememberAppCardPileAnchor()
    val places = rememberSaveable(saver = PlacesSaver) { JournalOverviewPlaces() }
    // A null display while restoring the screen says nothing about the selected server.
    if (source != null) SideEffect { places.source(source) }
    return remember(single, anchor, places) { JournalOverviewState(single, anchor, places) }
}

@Composable
internal fun rememberJournalPanelList(
    state: JournalOverviewState,
    period: JournalPlacePeriod,
    wide: Boolean,
    loading: Boolean,
): LazyListState {
    val list = if (wide) remember(period) { LazyListState() } else state.single
    SideEffect {
        state.visible = listOf(list)
        if (wide) {
            // A lists-only period can be temporarily empty while the database is answering.
            val empty = state.places.split(period, emptyList(), state.anchor.transfer, loading)
            state.places.opened(period, empty)
        } else {
            state.places.narrow(period)?.let { place ->
                state.anchor.place = place
                list.requestScrollToItem(0, place.offset)
            }
        }
    }
    return list
}

@Composable
internal fun JournalOverviewColumns(
    page: JournalPage,
    period: JournalPlacePeriod,
    cards: List<JournalSlot>,
    now: Long,
    width: Dp,
    viewport: Dp,
    state: JournalOverviewState,
    modifier: Modifier = Modifier,
) {
    // Width changes only remeasure the live piles. A new deal starts at the last measured offsets.
    val places = remember(state, period, cards, page.panelsLoading) {
        state.places.split(period, cards, state.anchor.transfer, page.panelsLoading)
    }
    val lists = remember(places) { places.createLists() }
    SideEffect {
        state.places.opened(period, places)
        state.visible = lists
    }
    val summary = rememberJournalSummary(page, now)
    val columnWidth = (width - AppLayout.gridGap) / 2
    val bottom = AppLayout.contentBottom + LocalAppDockInset.current
    Row(modifier.fillMaxSize().clipToBounds(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        lists.forEachIndexed { index, list ->
            key(list) {
                val slots = remember(cards, index) { cards.filterIndexed { position, _ -> position % 2 == index } }
                LazyColumn(
                    state = list,
                    modifier = Modifier.weight(1f).fillMaxHeight().clipToBounds()
                        .testTag("journal-overview-$index")
                        .semantics {
                            isTraversalGroup = true
                            traversalIndex = (index + 1).toFloat()
                        }
                        .pointerInput(places, index) {
                            awaitEachGesture {
                                awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                                if (slots.isNotEmpty()) places.touched = index
                            }
                        },
                    overscrollEffect = null,
                    contentPadding = PaddingValues(bottom = bottom),
                ) {
                    if (slots.isNotEmpty()) {
                        item(key = JournalPanelsKey) {
                            JournalPagePanels(
                                page, now, columnWidth, viewport, list, places.anchors[index], slots, summary, independent = true,
                            )
                        }
                    }
                }
            }
        }
    }
}

internal fun JournalColumnPlaces.createLists(): List<LazyListState> = initialOffsets.map { offset -> LazyListState(0, offset) }
