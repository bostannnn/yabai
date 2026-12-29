package com.example.unifiedreader

import android.content.SharedPreferences
import android.util.Log
import java.io.IOException
import java.util.concurrent.atomic.AtomicLong
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

internal class EncryptedSourceSessionStore<T>(
    private val preferences: SharedPreferences,
    private val cipher: GrimmoryCredentialCipher,
    private val errors: SessionWriteErrors,
    private val readSession: (decrypt: (String) -> String?) -> T?,
    private val writeSession: (T) -> Map<String, String?>,
    private val activeAddress: (T) -> String? = { null },
) {
    private val writer = Mutex()
    private val sessionState = MutableStateFlow(loadStoredSession())

    @Volatile
    var addressRevision = 0L
        private set

    val sessionFlow: StateFlow<T?>
        get() = sessionState

    // A clear invalidates even a first sign-in (null -> null). Address resets and metadata updates do not.
    private val signInGeneration = AtomicLong()

    fun beginSignIn(): () -> Boolean {
        val generation = signInGeneration.incrementAndGet()
        return { signInGeneration.get() == generation }
    }

    suspend fun save(session: T) = writer.withLock { commit(session, replaceSignIn = true) }

    suspend fun updateSession(resetAddress: Boolean = false, transform: (T?) -> T?) {
        writer.withLock {
            val current = sessionState.value
            val next = transform(current)
            if (next != null && next != current) {
                commit(next, resetAddress)
            } else if (resetAddress) {
                currentCoroutineContext().ensureActive()
                addressRevision++
            }
        }
    }

    suspend fun clear() = writer.withLock { commit(null, replaceSignIn = true) }

    // Once a write starts, publish its result before releasing the writer, even if the caller goes away.
    private suspend fun commit(session: T?, resetAddress: Boolean = false, replaceSignIn: Boolean = false) {
        currentCoroutineContext().ensureActive()
        withContext(NonCancellable + Dispatchers.IO) {
            val addressChanged = sessionState.value?.let(activeAddress) != session?.let(activeAddress)
            val editor = preferences.edit()
            if (session == null) {
                editor.clear()
            } else {
                writeSession(session).forEach { (key, value) ->
                    editor.putString(key, value?.let(cipher::encrypt))
                }
            }
            if (!editor.commit()) {
                throw IOException(if (session == null) errors.clear else errors.save)
            }
            if (resetAddress || addressChanged) addressRevision++
            sessionState.value = session
            if (replaceSignIn) signInGeneration.incrementAndGet()
        }
        currentCoroutineContext().ensureActive()
    }

    // A read that fails keeps what is saved. The keystore can fail for a moment, after a reboot or on
    // some phones, and deleting then signed the server out for good; the next start reads it again,
    // and signing in again overwrites it.
    private fun loadStoredSession(): T? {
        return try {
            readSession(::decrypt)
        } catch (throwable: Exception) {
            Log.w(LOG_TAG, "Unable to read the saved sign-in; keeping it for the next start.", throwable)
            null
        }
    }

    private fun decrypt(
        key: String,
    ): String? = preferences.getString(key, null)?.let(cipher::decrypt)
}

private const val LOG_TAG = "UnifiedReaderCredentials"

internal class SessionWriteErrors(val save: String, val clear: String)
