package com.example.unifiedreader.feature.library

import java.util.concurrent.atomic.AtomicLong
import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext
import kotlin.coroutines.EmptyCoroutineContext

/** Pass the tap through the existing synchronous callback, then in the launched coroutine's context.
 * No books or source information travel with it. Room can combine several writes into one emission.
 */
class LibraryStatusPerf private constructor(val number: Long) : AbstractCoroutineContextElement(Key) {
    val tapped = LibraryPerfLog.startNanos()

    fun overlay(rows: Int) = LibraryPerfLog.status(number) { "overlayMs=${LibraryPerfLog.elapsed(tapped)} rows=$rows" }

    class Write internal constructor(val operation: Long, val start: Long, val tapped: Long) {
        @Volatile var committed: Long? = null
            internal set
    }

    inline fun <T> request(field: String, rows: Int, block: () -> T): T {
        val start = LibraryPerfLog.startNanos()
        var success = false
        try {
            return block().also { success = true }
        } finally {
            LibraryPerfLog.status(number) { "$field=${LibraryPerfLog.elapsed(start)} rows=$rows success=$success" }
        }
    }

    inline fun database(rows: Int, block: () -> Unit) {
        val write = beginWrite()
        var success = false
        try {
            block()
            success = true
        } finally {
            endWrite(write, rows, success)
        }
    }

    @PublishedApi
    internal fun beginWrite(): Write {
        val write = Write(number, LibraryPerfLog.startNanos(), tapped)
        synchronized(pending) {
            if (pending.size == MaxWrites) pending.removeFirst()
            pending.addLast(write)
        }
        return write
    }

    @PublishedApi
    internal fun endWrite(write: Write, rows: Int, success: Boolean) {
        val end = LibraryPerfLog.startNanos()
        if (success) write.committed = end else synchronized(pending) { pending.remove(write) }
        LibraryPerfLog.status(number) {
            "statusDbMs=${LibraryPerfLog.elapsed(write.start, end)} rows=$rows success=$success " +
                "daoReturnedAtMs=${LibraryPerfLog.nowMillis(end)}"
        }
    }

    companion object Key : CoroutineContext.Key<LibraryStatusPerf> {
        private const val MaxWrites = 32
        private const val WindowNanos = 30_000_000_000L
        private val counter = AtomicLong()
        private val dispatching = ThreadLocal<LibraryStatusPerf>()
        private val pending = ArrayDeque<Write>()

        val context: CoroutineContext
            get() = if (LibraryPerfLog.active) dispatching.get() ?: EmptyCoroutineContext else EmptyCoroutineContext

        fun tap(rows: Int, dispatch: () -> Unit) {
            if (!LibraryPerfLog.active) return dispatch()
            val tap = LibraryStatusPerf(counter.incrementAndGet())
            dispatchWith(tap) {
                LibraryPerfLog.status(tap.number) { "tap rows=$rows atMs=${LibraryPerfLog.nowMillis(tap.tapped)}" }
                dispatch()
            }
        }

        /** A coroutine can hand the same tap back through another synchronous callback. */
        fun dispatchWith(tap: LibraryStatusPerf, dispatch: () -> Unit) {
            val previous = dispatching.get()
            dispatching.set(tap)
            try {
                dispatch()
            } finally {
                if (previous == null) dispatching.remove() else dispatching.set(previous)
            }
        }

        /** Invalidation can beat the return to Main. In that case the commit interval is unknown. */
        fun writesAt(start: Long): List<Write> = synchronized(pending) {
            pending.removeAll { start - it.start > WindowNanos }
            pending.filter { it.start <= start }.also {
                pending.removeAll { write -> write.committed?.let { time -> time <= start } == true }
            }
        }
    }
}
