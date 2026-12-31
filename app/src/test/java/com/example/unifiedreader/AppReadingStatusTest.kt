package com.example.unifiedreader

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AppReadingStatusTest {
    @Test
    fun aLaterFailureReportsAlreadyAcceptedBooks() {
        val error = requireNotNull(ReadingStatusResult.SERVER_UNAVAILABLE.statusFailure(applied = 2))
        assertTrue(error.isError)
        assertEquals("Changed 2 titles. Server unavailable.", error.text)
    }

    @Test
    fun unavailableServerReportsFailureInsteadOfSuccessOrPending() {
        val error = requireNotNull(ReadingStatusResult.SERVER_UNAVAILABLE.statusFailure())
        assertTrue(error.isError)
        assertEquals("Couldn't change reading status. Server unavailable.", error.text)
        assertNull(ReadingStatusResult.APPLIED.statusFailure())
        assertNull(ReadingStatusResult.NOTHING_TO_CHANGE.statusFailure())
    }
}
