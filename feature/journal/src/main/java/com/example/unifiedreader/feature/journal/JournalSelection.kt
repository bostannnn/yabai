package com.example.unifiedreader.feature.journal

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.MutableLongState
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

internal enum class JournalView(val label: String) {
    OVERVIEW("Overview"),
    DAYS("Days"),
}

/** The month and the year the journal stands on, each kept while the other shows. */
@Stable
internal class JournalSelection(
    private val month: MutableLongState,
    private val year: MutableLongState,
    scope: MutableState<JournalStatsScope>,
    view: MutableState<JournalView>,
) {
    var scope by scope
    var view by view
    val period: JournalPeriod get() = scope.period
    val start: Long get() = shown.longValue

    // Read at tap time, so a callback kept across Month / Year cannot move the hidden one.
    private val shown: MutableLongState get() = if (period == JournalPeriod.MONTH) month else year

    fun select(epochMillis: Long) {
        shown.longValue = periodBounds(period, epochMillis).first
    }

    fun shift(amount: Int) = select(shiftPeriod(start, period, amount))

    /** Opens a month of the year on screen. */
    fun openMonth(index: Int) {
        month.longValue = monthStartInYear(year.longValue, index)
        scope = JournalStatsScope.MONTH
    }

    fun startNoEarlierThan(epochMillis: Long) {
        month.longValue = month.longValue.coerceAtLeast(periodBounds(JournalPeriod.MONTH, epochMillis).first)
        year.longValue = year.longValue.coerceAtLeast(periodBounds(JournalPeriod.YEAR, epochMillis).first)
    }
}

/** Starts on the current month; never stands before [firstJournalAt], where the journal begins. */
@Composable
internal fun rememberJournalSelection(firstJournalAt: Long?, now: Long): JournalSelection {
    val month = rememberSaveable { mutableLongStateOf(periodBounds(JournalPeriod.MONTH, now).first) }
    val year = rememberSaveable { mutableLongStateOf(periodBounds(JournalPeriod.YEAR, now).first) }
    val scope = rememberSaveable { mutableStateOf(JournalStatsScope.MONTH) }
    val view = rememberSaveable { mutableStateOf(JournalView.OVERVIEW) }
    val selection = remember(month, year, scope, view) { JournalSelection(month, year, scope, view) }
    LaunchedEffect(firstJournalAt) {
        if (firstJournalAt != null) selection.startNoEarlierThan(firstJournalAt)
    }
    return selection
}

private fun shiftPeriod(
    epochMillis: Long,
    period: JournalPeriod,
    amount: Int,
): Long {
    val calendar = Calendar.getInstance(Locale.US).apply {
        timeInMillis = epochMillis
    }
    calendar.add(
        if (period == JournalPeriod.MONTH) Calendar.MONTH else Calendar.YEAR,
        amount,
    )
    return periodBounds(period, calendar.timeInMillis).first
}

internal fun JournalPeriod.title(start: Long): String =
    SimpleDateFormat(if (this == JournalPeriod.MONTH) "MMMM yyyy" else "yyyy", Locale.US).format(Date(start))

internal fun JournalPeriodOverview.monthLabel(): String = JournalPeriod.MONTH.title(periodStartEpochMillis)

internal fun JournalPeriodOverview.yearLabel(): String = JournalPeriod.YEAR.title(periodStartEpochMillis)

internal enum class JournalStatsScope(
    val label: String,
    val period: JournalPeriod,
) {
    MONTH("Month", JournalPeriod.MONTH),
    YEAR("Year", JournalPeriod.YEAR),
}

/** "October", "2026": how the panels name the period. */
internal fun JournalPeriodOverview.periodName(): String = when (period) {
    JournalPeriod.MONTH -> monthLabel().substringBefore(" ")
    JournalPeriod.YEAR -> yearLabel()
}
