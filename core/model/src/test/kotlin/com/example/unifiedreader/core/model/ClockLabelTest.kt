package com.example.unifiedreader.core.model

import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZoneOffset
import org.junit.Assert.assertEquals
import org.junit.Test

class ClockLabelTest {
    @Test
    fun rollsOverAtMidnightInTheGivenZone() {
        val midnight = Instant.parse("2026-12-31T21:00:00Z").toEpochMilli()
        val moscow = ZoneId.of("Europe/Moscow")
        assertEquals("23:59", clockLabel(midnight - 1, moscow))
        assertEquals("00:00", clockLabel(midnight, moscow))
        assertEquals("21:00", clockLabel(midnight, ZoneOffset.UTC))
    }

    @Test
    fun padsBothFieldsAndDropsSeconds() {
        val instant = Instant.parse("2026-11-03T03:35:59Z").toEpochMilli()
        assertEquals("09:05", clockLabel(instant, ZoneId.of("Asia/Kolkata")))
        assertEquals("03:35", clockLabel(instant, ZoneOffset.UTC))
    }

    @Test
    fun formatsLocalChartHoursWithoutAZoneConversion() {
        assertEquals("00:00", clockLabel(LocalTime.MIDNIGHT))
        assertEquals("06:00", clockLabel(LocalTime.of(6, 0)))
    }

    @Test
    fun preservesTheJournalDateTimeSuffix() {
        val evening = Instant.parse("2026-11-03T21:05:00Z").toEpochMilli()
        assertEquals("9:05 PM", clockLabel(evening, ZoneOffset.UTC, withAmPm = true))
        assertEquals("12:05 AM", clockLabel(evening, ZoneId.of("Europe/Moscow"), withAmPm = true))
    }
}
