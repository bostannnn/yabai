package com.example.unifiedreader

import java.io.File
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/** One lock per destination file, kept only while someone holds it or waits for it. */
internal class FileDownloadLocks {
    private class FileLock {
        val mutex = Mutex()
        var users = 0
    }

    private val locks = mutableMapOf<File, FileLock>()

    suspend fun withLock(file: File, block: suspend () -> Unit) {
        // Count waiters too, so another caller cannot create a second mutex during handoff.
        val lock = synchronized(locks) {
            locks.getOrPut(file, ::FileLock).also { it.users++ }
        }
        try {
            lock.mutex.withLock { block() }
        } finally {
            synchronized(locks) {
                lock.users--
                if (lock.users == 0) locks.remove(file)
            }
        }
    }
}
