package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppEmptyState
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** A journal with nothing in it yet: what will be here, and the way to a book. */
@Composable
internal fun JournalFirstVisit(onOpenLibrary: (() -> Unit)?) {
    JournalWaitingPanel(
        title = "Your first page awaits",
        body = "Your reading days and finished books light up here.",
        action = onOpenLibrary?.let { "Open library" to it },
    )
}

/** Nothing read in the period: what it would show, and a way to the latest period that has reading. */
@Composable
internal fun JournalEmptyPeriod(
    overview: JournalPeriodOverview,
    lastReadAt: Long?,
    onGoTo: (Long) -> Unit,
    onOpenLibrary: (() -> Unit)?,
) {
    val periodName = overview.periodName()
    val target = lastReadAt?.takeUnless { at -> at in overview.periodStartEpochMillis until overview.periodEndEpochMillis }
    val targetName = target?.let { at ->
        SimpleDateFormat(if (overview.period == JournalPeriod.MONTH) "MMMM" else "yyyy", Locale.US).format(Date(at))
    }
    val latest = target?.let { SimpleDateFormat("MMMM yyyy", Locale.US).format(Date(it)) }
    JournalWaitingPanel(
        title = if (lastReadAt == null) "Nothing in your journal yet" else "No reading in $periodName",
        body = if (latest == null) "Books and comics you read show up here." else "Your latest reading was in $latest.",
        action = if (target != null && targetName != null) {
            "Go to $targetName" to { onGoTo(target) }
        } else {
            onOpenLibrary?.takeIf { lastReadAt == null }?.let { "Open library" to it }
        },
    )
}

/** The reading-time panel before there is any: the kit's empty state in its light, over the hours still to fill. */
@Composable
private fun JournalWaitingPanel(title: String, body: String, action: Pair<String, () -> Unit>?) {
    JournalPanel(light = LoopLight.time, beam = true) {
        AppEmptyState(
            title = title,
            body = body,
            drawing = { WaitingHours() },
            actions = action?.let { (label, onClick) -> { AppButton(onClick = onClick) { Text(text = label) } } },
        )
    }
}

@Composable
internal fun WaitingHours() {
    val bar = LocalLoopColors.current.onBackground.copy(alpha = WaitingAlpha)
    Row(
        modifier = Modifier.widthIn(max = WaitingWidth).fillMaxWidth().height(WaitingHeight),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap / 2),
        verticalAlignment = Alignment.Bottom,
    ) {
        for (share in WaitingShares) {
            Box(
                Modifier.weight(1f).fillMaxHeight(share)
                    .background(bar, RoundedCornerShape(topStart = WaitingCorner, topEnd = WaitingCorner)),
            )
        }
    }
}

/** A reader's usual day: a little in the morning, most of it in the evening. */
private val WaitingShares = listOf(
    .16f, .08f, .04f, .04f, .04f, .04f, .08f, .2f, .28f, .16f, .08f, .08f,
    .2f, .24f, .12f, .08f, .12f, .24f, .36f, .56f, .8f, 1f, .72f, .36f,
)
private val WaitingWidth = 360.dp
private val WaitingHeight = 88.dp
private val WaitingCorner = 3.dp
private const val WaitingAlpha = 0.16f
