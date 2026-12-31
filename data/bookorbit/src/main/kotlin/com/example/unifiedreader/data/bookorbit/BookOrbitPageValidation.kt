package com.example.unifiedreader.data.bookorbit

/** Full, zero-based lists can return short pages. Callers supply their own failure messages. */
enum class BookOrbitPageValidation {
    VALID,
    INCONSISTENT,
    INCOMPLETE;

    companion object {
        fun check(
            result: BookOrbitPage<*>,
            requestedPage: Int,
            expectedTotal: Int,
            received: Int,
        ): BookOrbitPageValidation = when {
            result.page != requestedPage || result.total != expectedTotal -> INCONSISTENT
            result.items.size > result.total - received -> INCONSISTENT
            result.items.isEmpty() && received < result.total -> INCOMPLETE
            else -> VALID
        }
    }
}
