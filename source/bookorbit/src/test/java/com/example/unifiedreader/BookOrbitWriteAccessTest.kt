package com.example.unifiedreader

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressWrite
import io.ktor.http.HttpStatusCode
import java.util.UUID
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitWriteAccessTest {
    @Test
    fun onlyValidatedWritesAndBodylessSuccessClearTheMark() = runTest {
        var response: String? = "{"
        OrbitReadingDevice { response }.use { device ->
            val session = device.session.copy(readOnlyKey = true)
            device.credentials.save(session)
            val api = device.server.api(session.baseUrl, session)
            val write = BookOrbitProgressWrite(1, 25.0, "2026-01-01T00:00:00Z")
            suspend fun rejected() {
                assertTrue(runSuspendCatching { api.reading.writeProgress(listOf(write)) }.isFailure)
                assertTrue(device.session.readOnlyKey)
            }
            device.failure = HttpStatusCode.PartialContent
            rejected()
            device.failure = null
            rejected()
            response = """{"results":[{"fileId":1,"status":"superseded","progress":{"percentage":150}}]}"""
            rejected()
            response = """{"results":[{"fileId":1,"status":"saved"}]}"""
            rejected()
            response = null
            api.reading.deleteProgress(1)
            assertFalse(device.session.readOnlyKey)
        }
    }

    @Test
    fun lateVerificationAndWriteCannotChangeReplacementKey() = runTest {
        for (writing in listOf(false, true)) OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0"}"""
                "GET auth/me" -> fixture("auth-me-superuser")
                "DELETE reading-progress/1" -> null
                else -> error(call.route)
            }
        }.use { device ->
            val original = device.session.copy(userId = 1L, readOnlyKey = true, canDownload = false)
            device.credentials.save(original)
            val entered = CompletableDeferred<Unit>()
            val resume = CompletableDeferred<Unit>()
            device.beforeResponse = {
                if (it.route != "GET app-info") {
                    entered.complete(Unit)
                    resume.await()
                }
            }
            val request = async(Dispatchers.IO) {
                runSuspendCatching {
                    if (writing) device.server.api(original.baseUrl, original).reading.deleteProgress(1)
                    else device.server.check()
                }
            }
            entered.await()
            val replacement = original.copy(accessToken = UUID.randomUUID().toString())
            device.credentials.save(replacement)
            resume.complete(Unit)
            request.await().getOrThrow()
            assertEquals(replacement, device.session)
        }
    }
}
