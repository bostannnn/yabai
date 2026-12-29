package com.example.unifiedreader

import android.content.Context
import android.content.SharedPreferences
import androidx.test.core.app.ApplicationProvider
import java.security.GeneralSecurityException
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.LooperMode

@RunWith(RobolectricTestRunner::class)
@LooperMode(LooperMode.Mode.INSTRUMENTATION_TEST) // Keep the main looper free while the test waits for IO.
class EncryptedSourceSessionStoreTest {
    @Test
    fun `store saves reloads and clears encrypted session`() = runBlocking {
        val preferences = ApplicationProvider.getApplicationContext<Context>()
            .getSharedPreferences("encrypted_store_test_${System.nanoTime()}", Context.MODE_PRIVATE)
        preferences.edit().clear().commit()
        val session = TestEncryptedSession(
            displayName = "Server",
            accessToken = "access-token",
            optionalSecret = null,
        )
        val store = createStore(
            preferences = preferences,
            cipher = PrefixTestCredentialCipher(),
        )

        store.save(session)

        assertEquals(session, store.sessionFlow.value)
        assertTrue(preferences.all.values.all { value -> value.toString().startsWith("encrypted:") })
        assertFalse(preferences.all.values.contains("access-token"))
        assertFalse(preferences.contains(TEST_OPTIONAL_SECRET_KEY))

        val reloadedStore = createStore(
            preferences = preferences,
            cipher = PrefixTestCredentialCipher(),
        )
        assertEquals(session, reloadedStore.sessionFlow.value)

        reloadedStore.clear()

        assertNull(reloadedStore.sessionFlow.value)
        assertTrue(preferences.all.isEmpty())
    }

    @Test
    fun `store removes persisted optional value when saving null`() = runBlocking {
        val preferences = ApplicationProvider.getApplicationContext<Context>()
            .getSharedPreferences("encrypted_store_test_${System.nanoTime()}", Context.MODE_PRIVATE)
        preferences.edit().clear().commit()
        val store = createStore(
            preferences = preferences,
            cipher = PrefixTestCredentialCipher(),
        )

        store.save(
            TestEncryptedSession(
                displayName = "Server",
                accessToken = "access-token",
                optionalSecret = "secret",
            ),
        )
        assertTrue(preferences.contains(TEST_OPTIONAL_SECRET_KEY))

        store.save(
            TestEncryptedSession(
                displayName = "Server",
                accessToken = "access-token",
                optionalSecret = null,
            ),
        )

        assertFalse(preferences.contains(TEST_OPTIONAL_SECRET_KEY))
        assertEquals(
            TestEncryptedSession(
                displayName = "Server",
                accessToken = "access-token",
                optionalSecret = null,
            ),
            store.sessionFlow.value,
        )
        val reloadedStore = createStore(
            preferences = preferences,
            cipher = PrefixTestCredentialCipher(),
        )
        assertEquals(
            TestEncryptedSession(
                displayName = "Server",
                accessToken = "access-token",
                optionalSecret = null,
            ),
            reloadedStore.sessionFlow.value,
        )
    }

    @Test
    fun `already cancelled caller cannot start a save`() = runBlocking {
        val disk = ApplicationProvider.getApplicationContext<Context>()
            .getSharedPreferences("encrypted_store_test_${System.nanoTime()}", Context.MODE_PRIVATE)
        val store = createStore(disk, PrefixTestCredentialCipher())
        launch(Dispatchers.IO) {
            cancel()
            store.save(TestEncryptedSession("Server", "access", null))
        }.join()
        assertTrue(disk.all.isEmpty())
        assertNull(store.sessionFlow.value)
    }

    @Test
    fun `cancellation at commit leaves save and clear consistent with disk`() = runBlocking {
        val disk = ApplicationProvider.getApplicationContext<Context>()
            .getSharedPreferences("encrypted_store_test_${System.nanoTime()}", Context.MODE_PRIVATE)
        lateinit var writer: Job
        val preferences = disk.afterCommit { writer.cancel() }
        val store = createStore(preferences, PrefixTestCredentialCipher())
        val session = TestEncryptedSession("Server", "access", null)
        writer = launch(Dispatchers.IO, start = CoroutineStart.LAZY) {
            store.save(session)
            error("Cancelled save returned normally to its IO caller")
        }
        writer.join()
        assertTrue(writer.isCancelled)
        assertEquals(session, createStore(disk, PrefixTestCredentialCipher()).sessionFlow.value)
        assertEquals(session, store.sessionFlow.value)

        writer = launch(start = CoroutineStart.LAZY) { store.clear() }
        writer.join()
        assertTrue(writer.isCancelled)
        assertTrue(disk.all.isEmpty())
        assertNull(store.sessionFlow.value)
    }

    @Test
    fun `update queued during a save sees the published session`() = runBlocking {
        val disk = ApplicationProvider.getApplicationContext<Context>()
            .getSharedPreferences("encrypted_store_test_${System.nanoTime()}", Context.MODE_PRIVATE)
        val session = TestEncryptedSession("Server", "access", null)
        lateinit var store: EncryptedSourceSessionStore<TestEncryptedSession>
        var update: Job? = null
        val preferences = disk.afterCommit {
            if (update == null) {
                // Start before save publishes, without waiting on the writer from inside commit.
                update = launch(start = CoroutineStart.UNDISPATCHED) {
                    store.updateSession { it?.copy(displayName = "Renamed") }
                }
            }
        }
        store = createStore(preferences, PrefixTestCredentialCipher())
        store.save(session)
        checkNotNull(update).join()

        assertEquals(session.copy(displayName = "Renamed"), store.sessionFlow.value)
        assertEquals(store.sessionFlow.value, createStore(disk, PrefixTestCredentialCipher()).sessionFlow.value)
    }

    @Test
    fun `store keeps persisted session when decrypt fails`() {
        val preferences = ApplicationProvider.getApplicationContext<Context>()
            .getSharedPreferences("encrypted_store_test_${System.nanoTime()}", Context.MODE_PRIVATE)
        val seededStore = createStore(
            preferences = preferences,
            cipher = PrefixTestCredentialCipher(),
        )

        runBlocking {
            seededStore.save(
                TestEncryptedSession(
                    displayName = "Server",
                    accessToken = "access-token",
                    optionalSecret = "secret",
                ),
            )
        }

        val savedValues = preferences.all.toMap()
        val store = createStore(
            preferences = preferences,
            cipher = FailingTestCredentialCipher(),
        )

        assertNull(store.sessionFlow.value)
        assertEquals(savedValues, preferences.all)
        val nextStartStore = createStore(
            preferences = preferences,
            cipher = PrefixTestCredentialCipher(),
        )
        assertEquals(
            TestEncryptedSession(
                displayName = "Server",
                accessToken = "access-token",
                optionalSecret = "secret",
            ),
            nextStartStore.sessionFlow.value,
        )
    }
}

private fun SharedPreferences.afterCommit(action: () -> Unit): SharedPreferences =
    object : SharedPreferences by this {
        override fun edit(): SharedPreferences.Editor {
            val editor = this@afterCommit.edit()
            return object : SharedPreferences.Editor by editor {
                override fun clear(): SharedPreferences.Editor = apply { editor.clear() }

                override fun commit(): Boolean = editor.commit().also { action() }
            }
        }
    }

private fun createStore(
    preferences: SharedPreferences,
    cipher: GrimmoryCredentialCipher,
): EncryptedSourceSessionStore<TestEncryptedSession> = EncryptedSourceSessionStore(
    preferences = preferences,
    cipher = cipher,
    errors = SessionWriteErrors(
        save = "Unable to save test credentials.",
        clear = "Unable to clear test credentials.",
    ),
    readSession = readSession@{ decrypt ->
        TestEncryptedSession(
            displayName = decrypt(TEST_DISPLAY_NAME_KEY) ?: return@readSession null,
            accessToken = decrypt(TEST_ACCESS_TOKEN_KEY) ?: return@readSession null,
            optionalSecret = decrypt(TEST_OPTIONAL_SECRET_KEY),
        )
    },
    writeSession = { session ->
        mapOf(
            TEST_DISPLAY_NAME_KEY to session.displayName,
            TEST_ACCESS_TOKEN_KEY to session.accessToken,
            TEST_OPTIONAL_SECRET_KEY to session.optionalSecret,
        )
    },
)

private data class TestEncryptedSession(
    val displayName: String,
    val accessToken: String,
    val optionalSecret: String?,
)

internal class PrefixTestCredentialCipher : GrimmoryCredentialCipher {
    override fun encrypt(
        value: String,
    ): String = "encrypted:$value"

    override fun decrypt(
        value: String,
    ): String = value.removePrefix("encrypted:")
}

private class FailingTestCredentialCipher : GrimmoryCredentialCipher {
    override fun encrypt(
        value: String,
    ): String = value

    override fun decrypt(
        value: String,
    ): String {
        throw GeneralSecurityException("Invalid keystore entry.")
    }
}

private const val TEST_DISPLAY_NAME_KEY = "display_name"
private const val TEST_ACCESS_TOKEN_KEY = "access_token"
private const val TEST_OPTIONAL_SECRET_KEY = "optional_secret"
