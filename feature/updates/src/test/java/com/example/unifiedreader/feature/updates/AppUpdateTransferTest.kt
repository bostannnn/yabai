package com.example.unifiedreader.feature.updates

import android.content.Intent
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.utils.io.ByteChannel
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.writeFully
import java.io.File
import java.security.MessageDigest
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.job
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

/** Exercise the release parser, streaming downloader, file cleanup and controller together. */
class AppUpdateTransferTest {
    @get:Rule val folder = TemporaryFolder()
    private val directory get() = File(folder.root, "updates")
    private val payload = ByteArray(128 * 1024) { it.toByte() }
    private val inspector = TestInspector()

    @Test
    fun `early EOF without a content length reports the partial transfer and retry starts clean`() = runTest {
        val half = payload.copyOf(payload.size / 2)
        client(ByteReadChannel(half)).use { client ->
            val controller = startTransfer(client)
            assertFailure(controller, AppUpdateFailure.DownloadFailed(half.size.toLong(), payload.size.toLong()))
            assertEquals(0, inspector.calls)

            val previous = controller.state.value
            controller.retry()
            val state = controller.state.first { it !== previous && it.transferFinished() }
            assertTrue(state.status.toString(), state.status is AppUpdateStatus.Downloaded)
            assertEquals(AppUpdateDialog.InstallPermission, state.dialog)
            assertEquals(1, inspector.calls)
            assertArrayEquals(payload, directory.listFiles()!!.single().readBytes())
        }
    }

    @Test
    fun `cancelling while waiting for more bytes clears the partial file and stays cancelled`() = runTest {
        val stream = ByteChannel(autoFlush = true)
        val firstChunk = payload.copyOf(4096)
        stream.writeFully(firstChunk)
        client(stream).use { client ->
            val controller = startTransfer(client)
            controller.state.first {
                (it.status as? AppUpdateStatus.Downloading)?.downloadedBytes == firstChunk.size.toLong()
            }
            assertArrayEquals(firstChunk, directory.listFiles()!!.single().readBytes())
            controller.cancelDownload()
            coroutineContext.job.children.toList().joinAll()
            stream.flushAndClose()
            assertTrue(directory.listFiles()!!.isEmpty())
            assertTrue(controller.state.value.status is AppUpdateStatus.Available)
            assertEquals(AppUpdateDialog.None, controller.state.value.dialog)
            assertEquals(0, inspector.calls)
        }
    }

    @Test
    fun `a full sized file with one changed byte fails the published digest even with matching package metadata`() = runTest {
        val changed = payload.copyOf().apply { this[lastIndex] = 0 }
        client(ByteReadChannel(changed)).use { client ->
            assertFailure(startTransfer(client), AppUpdateFailure.Damaged)
        }
    }

    @Test
    fun `an error response from the redirected download host never reaches package inspection`() = runTest {
        client(ByteReadChannel(payload), HttpStatusCode.ServiceUnavailable).use { client ->
            assertFailure(startTransfer(client), AppUpdateFailure.DownloadFailed(0, payload.size.toLong()))
            assertEquals(0, inspector.calls)
        }
    }

    private fun AppUpdateState.transferFinished() =
        status is AppUpdateStatus.Failed || dialog == AppUpdateDialog.InstallPermission

    private suspend fun assertFailure(controller: AppUpdateController, expected: AppUpdateFailure) {
        val state = controller.state.first { it.transferFinished() }
        assertEquals(expected, (state.status as? AppUpdateStatus.Failed)?.failure)
        assertEquals(AppUpdateDialog.Update, state.dialog)
        assertTrue(directory.listFiles()!!.isEmpty())
    }

    private suspend fun TestScope.startTransfer(client: HttpClient): AppUpdateController {
        val controller = AppUpdateController(
            releaseSource = GitHubReleaseSource(client, apiBaseUrl = "https://api.invalid"),
            downloader = KtorAppUpdateDownloader(client),
            packageInspector = inspector,
            installer = PermissionDenied,
            preferencesStore = TestPreferences(),
            downloadDirectory = { directory },
            scope = this,
            ioDispatcher = StandardTestDispatcher(testScheduler),
            freeSpaceBytes = { Long.MAX_VALUE },
            installEvents = emptyFlow(),
        )
        controller.start()
        controller.checkNow()
        val state = controller.state.first { it.dialog == AppUpdateDialog.Update }
        assertTrue(state.status is AppUpdateStatus.Available)
        controller.startDownload()
        return controller
    }

    private fun client(firstBody: ByteReadChannel, firstStatus: HttpStatusCode = HttpStatusCode.OK): HttpClient {
        val digest = MessageDigest.getInstance("SHA-256").digest(payload).joinToString("") { "%02X".format(it) }
        val release = """
            {"tag_name":"v1.1.0","assets":[{
                "name":"yabai-1.1.0.apk","browser_download_url":"https://release.invalid/download",
                "size":${payload.size},"digest":"sha256:$digest"
            }]}
        """.trimIndent()
        var requests = 0
        return HttpClient(MockEngine { request ->
            when (request.url.host) {
                "api.invalid" -> respond(release)
                "release.invalid" -> respond(
                    "",
                    HttpStatusCode.Found,
                    headersOf(HttpHeaders.Location, "https://assets.invalid/asset"),
                )
                "assets.invalid" -> if (requests++ == 0) respond(firstBody, firstStatus) else respond(payload)
                else -> error("Unexpected request to ${request.url}")
            }
        })
    }

    private class TestInspector : AppPackageInspector {
        var calls = 0

        override fun installedApp() = InstalledAppInfo("example.app", "1.0.0", 1, setOf("fixture"), false, false)

        override fun inspectApk(file: File): ApkFileInfo {
            calls++
            return ApkFileInfo("example.app", 2, setOf("fixture"))
        }
    }

    private object PermissionDenied : AppUpdateInstaller {
        override fun canInstallPackages() = false
        override fun installPermissionSettingsIntent(): Intent = error("Unexpected settings request")
        override fun install(file: File): Unit = error("Unexpected install")
    }

    private class TestPreferences : AppUpdatePreferencesStore {
        private var value = AppUpdatePreferences()
        override suspend fun read() = value
        override suspend fun update(transform: (AppUpdatePreferences) -> AppUpdatePreferences) {
            value = transform(value)
        }
    }
}
