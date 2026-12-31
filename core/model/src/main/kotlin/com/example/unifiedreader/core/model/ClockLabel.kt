package com.example.unifiedreader.core.model

import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

/** A moment in [zone] as "09:05", or "9:05 AM" for the Journal's date and time. */
fun clockLabel(epochMillis: Long, zone: ZoneId, withAmPm: Boolean = false): String {
    val time = Instant.ofEpochMilli(epochMillis).atZone(zone).toLocalTime()
    return if (withAmPm) time.format(AmPmFormat) else clockLabel(time)
}

/** A time already in local hours and minutes, such as a chart tick. */
fun clockLabel(time: LocalTime): String = time.format(ClockFormat)

private val ClockFormat: DateTimeFormatter = DateTimeFormatter.ofPattern("HH:mm", Locale.US)
private val AmPmFormat: DateTimeFormatter = DateTimeFormatter.ofPattern("h:mm a", Locale.US)
