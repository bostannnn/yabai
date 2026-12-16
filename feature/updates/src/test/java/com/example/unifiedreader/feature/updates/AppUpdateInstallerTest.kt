package com.example.unifiedreader.feature.updates

import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.PackageInstaller
import android.provider.Settings
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import java.io.File
import java.io.FileNotFoundException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withTimeoutOrNull
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

/** Only Robolectric's in-memory package manager receives these sessions. No APK or device is used. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28, 35])
class AppUpdateInstallerTest {
    @get:Rule val folder = TemporaryFolder()
    private val app = RuntimeEnvironment.getApplication()
    private val installer = PackageInstallerAppUpdateInstaller(app)
    private val sessions = app.packageManager.packageInstaller
    private var process = Job()
    private var downloads = 0

    @After
    fun tearDown() {
        process.cancel()
    }

    @Test
    fun `permission denial creates no session and returning with permission stages once`() = runTest {
        shadowOf(app.packageManager).setCanRequestPackageInstalls(false)
        val controller = startDownload()
        assertEquals(AppUpdateDialog.InstallPermission, controller.state.value.dialog)
        val settings = controller.installPermissionSettingsIntent()
        assertEquals(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, settings.action)
        assertEquals("package:${app.packageName}", settings.dataString)
        controller.onInstallPermissionSettingsOpened()
        controller.onResumed()
        assertEquals(AppUpdateDialog.InstallPermission, controller.state.value.dialog)
        assertTrue(sessions.mySessions.isEmpty())

        controller.onInstallPermissionSettingsOpened()
        shadowOf(app.packageManager).setCanRequestPackageInstalls(true)
        controller.onResumed()
        controller.onResumed()
        testScheduler.runCurrent()

        assertEquals(app.packageName, sessions.mySessions.single().appPackageName)
        assertEquals(1, downloads)
        assertTrue(controller.state.value.status is AppUpdateStatus.Installing)
        val handoff = statusBroadcast()
        assertEquals(app.packageName, handoff.`package`)
        assertEquals(AppUpdateInstallReceiver::class.java.name, handoff.component?.className)
    }

    @Test
    fun `an unreadable download abandons the staging session before handoff`() {
        assertThrows(FileNotFoundException::class.java) {
            installer.install(File(folder.root, "missing.apk"))
        }
        assertTrue(sessions.mySessions.isEmpty())
        assertFalse(shadowOf(app).broadcastIntents.any { it.component?.className == AppUpdateInstallReceiver::class.java.name })
    }

    @Test
    fun `a pending confirmation survives activity recreation and is delivered only once`() = runTest {
        shadowOf(app.packageManager).setCanRequestPackageInstalls(true)
        val controller = startDownload()
        callback(PackageInstaller.STATUS_PENDING_USER_ACTION, Intent("test.confirm"))
        // A recreated activity can subscribe after the broadcast arrived.
        val next = withTimeoutOrNull(1000) { controller.installConfirmations.first() }
        assertEquals("test.confirm", next?.action)
        assertNull(withTimeoutOrNull(1000) { controller.installConfirmations.first() })
    }

    @Test
    fun `a confirmation screen that cannot open returns to a retryable failure`() = runTest {
        shadowOf(app.packageManager).setCanRequestPackageInstalls(true)
        val controller = startDownload()
        callback(PackageInstaller.STATUS_PENDING_USER_ACTION, Intent("test.confirm"))
        val host = object : ContextWrapper(app) {
            override fun startActivity(intent: Intent) = throw ActivityNotFoundException()
        }
        host.openInstallConfirmation(controller, controller.installConfirmations.first())
        assertEquals(AppUpdateFailure.InstallFailed(null), controller.failure())
        assertEquals(AppUpdateDialog.Update, controller.state.value.dialog)
        controller.retry()
        testScheduler.runCurrent()
        assertTrue(controller.state.value.status is AppUpdateStatus.Installing)
        assertEquals(1, downloads)
    }

    @Test
    fun `cancel and failed confirmations clear any pending prompt and reuse the verified file on retry`() = runTest {
        shadowOf(app.packageManager).setCanRequestPackageInstalls(true)
        val controller = startDownload()
        callback(PackageInstaller.STATUS_PENDING_USER_ACTION, Intent("test.confirm"))
        callback(PackageInstaller.STATUS_FAILURE_ABORTED)
        assertEquals(AppUpdateFailure.InstallCancelled, controller.failure())
        controller.retry()
        testScheduler.runCurrent()
        assertNull(withTimeoutOrNull(1000) { controller.installConfirmations.first() })
        callback(PackageInstaller.STATUS_PENDING_USER_ACTION)
        assertEquals(AppUpdateFailure.InstallFailed(null), controller.failure())
        controller.retry()
        testScheduler.runCurrent()
        callback(PackageInstaller.STATUS_FAILURE_STORAGE, message = "Insufficient space")
        assertEquals(AppUpdateFailure.InstallFailed("Insufficient space"), controller.failure())
        assertEquals(1, downloads)
    }

    @Test
    fun `restart while awaiting permission restores the offer without starting an install`() = runTest {
        shadowOf(app.packageManager).setCanRequestPackageInstalls(false)
        val controller = startDownload()
        controller.onInstallPermissionSettingsOpened()
        shadowOf(app.packageManager).setCanRequestPackageInstalls(true)
        val restored = restart("1.0.0")
        restored.onResumed()
        testScheduler.runCurrent()
        assertTrue(restored.state.value.status is AppUpdateStatus.Available)
        assertEquals(AppUpdateDialog.None, restored.state.value.dialog)
        assertNull(restored.state.value.updatedToVersion)
        assertFalse(File(folder.root, "downloads").exists())
        assertTrue(sessions.mySessions.isEmpty())
        assertEquals(1, downloads)
    }

    @Test
    fun `an interrupted handoff restores the cached offer and ignores late confirmation until a new request`() = runTest {
        shadowOf(app.packageManager).setCanRequestPackageInstalls(true)
        startDownload()
        val oldSession = sessions.mySessions.single().sessionId
        callback(PackageInstaller.STATUS_PENDING_USER_ACTION, Intent("test.old"))
        val restored = restart("1.0.0")
        callback(PackageInstaller.STATUS_PENDING_USER_ACTION, Intent("test.late"))
        assertNull(withTimeoutOrNull(1000) { restored.installConfirmations.first() })
        assertTrue(restored.state.value.status is AppUpdateStatus.Available)
        assertFalse(File(folder.root, "downloads").exists())
        assertEquals(1, downloads)

        restored.startDownload()
        testScheduler.runCurrent()
        assertEquals(2, downloads)
        callback(PackageInstaller.STATUS_FAILURE_ABORTED, session = oldSession)
        assertTrue(restored.state.value.status is AppUpdateStatus.Installing)
        callback(PackageInstaller.STATUS_PENDING_USER_ACTION, Intent("test.new"))
        assertEquals("test.new", restored.installConfirmations.first().action)
    }

    @Test
    fun `only the first restart with a newer installed version announces the cached release`() = runTest {
        shadowOf(app.packageManager).setCanRequestPackageInstalls(true)
        val controller = startDownload()
        callback(PackageInstaller.STATUS_SUCCESS)
        assertNull(controller.state.value.updatedToVersion)

        val updated = restart("1.1.0")
        assertEquals("1.1.0", updated.state.value.updatedToVersion)
        assertEquals(listOf("Reading fixes"), updated.state.value.currentRelease?.notes)
        assertEquals(AppUpdateStatus.Idle, updated.state.value.status)
        assertFalse(File(folder.root, "downloads").exists())
        val next = restart("1.1.0")
        assertNull(next.state.value.updatedToVersion)
        assertEquals(updated.state.value.currentRelease, next.state.value.currentRelease)
    }

    private fun AppUpdateController.failure() = (state.value.status as AppUpdateStatus.Failed).failure

    // Robolectric's Session.commit sends the app's PendingIntent without Android's status extras.
    private fun statusBroadcast() = shadowOf(app).broadcastIntents.last {
        it.component?.className == AppUpdateInstallReceiver::class.java.name
    }

    private fun TestScope.callback(
        status: Int,
        confirmation: Intent? = null,
        message: String? = null,
        session: Int = sessions.mySessions.maxOf { it.sessionId },
    ) {
        val token = requireNotNull(PendingIntent.getBroadcast(
            app, session, Intent(app, AppUpdateInstallReceiver::class.java).setPackage(app.packageName),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_MUTABLE,
        ))
        val extras = Intent().putExtra(PackageInstaller.EXTRA_STATUS, status)
            .putExtra(PackageInstaller.EXTRA_SESSION_ID, session)
        if (confirmation != null) extras.putExtra(Intent.EXTRA_INTENT, confirmation)
        if (message != null) extras.putExtra(PackageInstaller.EXTRA_STATUS_MESSAGE, message)
        token.send(app, 0, extras)
        AppUpdateInstallReceiver().onReceive(app, statusBroadcast())
        testScheduler.runCurrent()
    }

    private fun TestScope.startDownload(): AppUpdateController {
        val controller = startController("1.0.0")
        controller.checkNow()
        testScheduler.runCurrent()
        controller.startDownload()
        testScheduler.runCurrent()
        return controller
    }

    private suspend fun TestScope.restart(version: String): AppUpdateController {
        process.cancelAndJoin()
        process = Job()
        return startController(version)
    }

    private fun TestScope.startController(version: String): AppUpdateController {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val scope = CoroutineScope(process + dispatcher)
        val preferences = PreferenceDataStoreFactory.create(scope = scope) {
            File(folder.root, "updates.preferences_pb")
        }
        val release = AppRelease(
            AppVersion.parse("1.1.0")!!, "v1.1.0", listOf("Reading fixes"), "https://example.invalid",
            AppReleaseApk("yabai-v1.1.0.apk", "https://example.invalid/test.apk", 4, "abcd"),
        )
        val controller = AppUpdateController(
            releaseSource = AppReleaseSource { release },
            downloader = AppUpdateDownloader { _, file, report ->
                downloads++
                file.writeText("test")
                report(4, 4)
                "abcd"
            },
            packageInspector = object : AppPackageInspector {
                override fun installedApp() = InstalledAppInfo(app.packageName, version, 1, setOf("test"), false, false)
                override fun inspectApk(file: File) = ApkFileInfo(app.packageName, 2, setOf("test"))
            },
            installer = installer,
            preferencesStore = DataStoreAppUpdatePreferencesStore(preferences),
            downloadDirectory = { File(folder.root, "downloads") },
            scope = scope,
            ioDispatcher = dispatcher,
        )
        controller.start()
        testScheduler.runCurrent()
        return controller
    }
}
