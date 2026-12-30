package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.shelfChangeFailedMessage
import java.net.ConnectException
import java.util.UUID
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitCreationTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val file = UUID.randomUUID().toString()
    private val shelf = "bookorbit:shelf:1"
    private val item = orbitItem()
    private val created = """{"id":1,"name":"Mixed","isOwner":true,"userId":7,"bookCount":0}"""
    private val cipher = object : GrimmoryCredentialCipher {
        override fun encrypt(value: String) = value.reversed()
        override fun decrypt(value: String) = value.reversed()
    }

    private fun saved() = SharedPreferencesBookOrbitCredentialStore(context.credentialPreferences(file), cipher)

    @Test
    fun explicitRetryCanAdoptTheUniqueShelfAfterBooksWereAddedOnline() = runTest {
        val populated = created.replace("\"bookCount\":0", "\"bookCount\":1")
        var posted = false
        var online = true
        OrbitReadingDevice { call ->
            when {
                !online -> throw ConnectException()
                call.route == "GET collections" -> if (posted) "[$populated]" else "[]"
                call.route == "POST collections" -> {
                    posted = true
                    online = false
                    throw ConnectException()
                }
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device)
            assertTrue(runSuspendCatching { lists.store.createShelf("Mixed") }.isFailure)
            online = true
            assertEquals(shelf, lists.store.createShelf("Mixed"))
            assertEquals(1, device.calls.count { it.route == "POST collections" })
        }
    }

    @Test
    fun lostCreateWithBackupAdoptsOnlyNewEmptyShelfAndRestoresQueuesAfterRestart() = runTest {
        val server = mutableListOf<String>()
        var online = false
        fun answer(call: OrbitCall): String? = when (call.route) {
            "GET collections" -> server.joinToString(prefix = "[", postfix = "]")
            "POST collections" -> {
                server += created
                throw ConnectException()
            }
            "GET collections/1/books" -> page(0, 0, "")
            "POST collections/1/books" -> if (online) null else throw ConnectException()
            "GET books/2351" -> if (online) """{"id":2351,"readStatus":{"status":"want_to_read"}}""" else throw ConnectException()
            else -> error(call.route)
        }
        OrbitReadingDevice(file, ::answer).use { device ->
            device.credentials.save(device.session.copy(userId = 7, backupBaseUrl = SourceType.KAVITA.profile.serverUrlExample))
            val lists = OrbitLists(device, item)
            assertEquals(shelf, lists.store.createShelf("Mixed", listOf(item)))
            assertEquals(listOf(created), server)
            assertEquals(1, device.calls.count { it.route == "POST collections" })
            lists.local.lists.first()
            lists.local.addItems(UserListIds.WantToRead, listOf(item))
            device.delivered()
            saved().save(device.session)
        }
        OrbitReadingDevice(file, ::answer).use { device ->
            device.credentials.save(checkNotNull(saved().sessionFlow.value))
            val lists = OrbitLists(device)
            assertEquals(listOf(item.id), lists.store.shelves.first().single().itemIds)
            assertEquals(item.id, lists.edits.pending(device.session, shelf).single().itemId)
            assertEquals(item.id, lists.edits.pending(device.session, UserListIds.WantToRead).single().itemId)
            online = true
            lists.refresh()
            lists.wanted.flush()
            assertTrue(lists.edits.pending(device.session, shelf).isEmpty())
            assertTrue(lists.edits.pending(device.session, UserListIds.WantToRead).isEmpty())
            assertEquals(1, device.calls.count { it.route == "POST collections/1/books" })
            assertEquals(listOf(created), server)
        }
    }

    @Test
    fun failedRecheckThenExplicitRetryAfterRestartDoesNotCreateTwice() = runTest {
        var posts = 0
        var online = true
        fun answer(call: OrbitCall): String = when {
            !online -> throw ConnectException()
            call.route == "GET collections" -> if (posts == 0) "[]" else "[$created]"
            call.route == "POST collections" -> {
                posts++
                online = false
                throw ConnectException()
            }
            else -> error(call.route)
        }
        OrbitReadingDevice(file, ::answer).use { device ->
            device.credentials.save(device.session.copy(userId = 7, backupBaseUrl = SourceType.KAVITA.profile.serverUrlExample))
            saved().save(device.session)
            val lists = OrbitLists(device)
            val failure = runSuspendCatching { lists.store.createShelf("Mixed") }.exceptionOrNull()
            assertEquals("Couldn't create the shelf. Refresh Lists to see if it was created.",
                shelfChangeFailedMessage("BookOrbit", checkNotNull(failure)))
            val stillOffline = runSuspendCatching { lists.store.createShelf("Mixed") }.exceptionOrNull()
            assertEquals(failure.message, shelfChangeFailedMessage("BookOrbit", checkNotNull(stillOffline)))
        }
        online = true
        OrbitReadingDevice(file, ::answer).use { device ->
            device.credentials.save(checkNotNull(saved().sessionFlow.value))
            assertEquals(shelf, OrbitLists(device).store.createShelf("Mixed"))
            assertEquals(1, posts)
        }
    }

    @Test
    fun emptyRecheckAllowsOneNewPostOnExplicitRetry() = runTest {
        var posts = 0
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> "[]"
                "POST collections" -> if (++posts == 1) throw ConnectException() else created
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device)
            val failure = runSuspendCatching { lists.store.createShelf("Mixed") }.exceptionOrNull()
            assertEquals("Couldn't create the shelf. Try again.", checkNotNull(failure).message)
            assertEquals(1, posts)
            assertEquals(shelf, lists.store.createShelf("Mixed"))
            assertEquals(2, posts)
            assertEquals(3, device.calls.count { it.route == "GET collections" })
        }
    }

    @Test
    fun retryIgnoresForeignShelfButNeverGuessesBetweenOwnedCandidates() = runTest {
        val foreign = """{"id":8,"name":"Mixed","isOwner":false}"""
        val second = created.replace(""""id":1""", """"id":2""")
        for (candidates in listOf(foreign, "$foreign,$created", "$created,$second")) {
            var posts = 0
            var retrying = false
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET collections" -> when {
                        posts == 0 -> "[]"
                        !retrying -> throw ConnectException()
                        else -> "[$candidates]"
                    }
                    "POST collections" -> if (++posts == 1) throw ConnectException() else created
                    else -> error(call.route)
                }
            }.use { device ->
                val lists = OrbitLists(device)
                val first = runSuspendCatching { lists.store.createShelf("Mixed") }
                assertTrue(first.isFailure)
                retrying = true
                val retry = runSuspendCatching { lists.store.createShelf("Mixed") }
                if (candidates == "$created,$second") assertTrue(retry.isFailure) else assertEquals(shelf, retry.getOrThrow())
                assertEquals(if (candidates == foreign) 2 else 1, posts)
            }
        }
    }

    @Test
    fun existingForeignPopulatedAndAmbiguousNamesAreNotAdopted() = runTest {
        val old = created.replace("\"id\":1", "\"id\":9")
        val populated = created.replace("\"bookCount\":0", "\"bookCount\":1")
        val other = created.replace("\"id\":1", "\"id\":2")
        for (extra in listOf("", ",$populated", ",$created,$other", """,{"id":1,"name":"Mixed","isOwner":false}""",
            "," + created.replace("Mixed", "mixed"))) {
            var sent = false
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET collections" -> if (sent) "[$old$extra]" else "[$old]"
                    "POST collections" -> null.also { sent = true }
                    else -> error(call.route)
                }
            }.use { device ->
                val lists = OrbitLists(device, item)
                val result = runSuspendCatching { lists.store.createShelf("Mixed", listOf(item)) }
                assertTrue(result.isFailure)
                assertEquals(listOf("GET collections", "POST collections", "GET collections"), device.calls.map { it.route })
            }
        }
    }

    @Test
    fun ownerMismatchAfterRestartHidesCacheAndRejectsEdits() = runTest {
        OrbitReadingDevice(file) { if (it.route == "GET collections") "[$created]" else page(0, 0, "") }.use { device ->
            device.credentials.save(device.session.copy(userId = 7))
            val lists = OrbitLists(device, item)
            lists.refresh()
            lists.wanted.observe(device.session, item, BookOrbitReadStatus("want_to_read"))
            assertEquals(item.id, lists.local.lists.first().single().entries.single().itemId)
            // Simulate process death after saving credentials and before clearing Room.
            saved().save(device.session.copy(userId = 8))
        }
        OrbitReadingDevice(file) { error(it.route) }.use { device ->
            device.credentials.save(checkNotNull(saved().sessionFlow.value))
            val lists = OrbitLists(device)
            assertTrue(lists.store.shelves.first().isEmpty())
            assertTrue(lists.local.lists.first().single().entries.isEmpty())
            assertEquals(item.id, device.db.userListDao().getEntries(UserListIds.WantToRead).single().itemId)
            lists.store.setInShelf(shelf, listOf(item), true)
            lists.store.refreshList(shelf, force = true)
            assertTrue(lists.edits.pending(device.session, shelf).isEmpty())
            assertTrue(device.db.serverListDao().getItems(shelf).isEmpty())
            assertTrue(device.calls.isEmpty())
        }
    }

    @Test
    fun refusedCreationCanBeRetriedByTheUserAfterKeyUpgrade() = runTest {
        var writable = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> "[]"
                "POST collections" -> if (writable) created else throw OrbitHttpFailure(
                    io.ktor.http.HttpStatusCode.Forbidden, """{"errorCode":"API_KEY_READ_ONLY"}""",
                )
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device)
            assertTrue(runSuspendCatching { lists.store.createShelf("Mixed", emptyList()) }.isFailure)
            assertTrue(device.session.readOnlyKey)
            writable = true
            assertEquals(shelf, lists.store.createShelf("Mixed", emptyList()))
            assertFalse(device.session.readOnlyKey)
            assertEquals(2, device.calls.count { it.route == "POST collections" })
        }
    }
}
