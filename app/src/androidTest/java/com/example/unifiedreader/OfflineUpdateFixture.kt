package com.example.unifiedreader

import android.content.Context
import android.content.Intent
import com.example.unifiedreader.core.model.toLowerHex
import com.example.unifiedreader.feature.updates.ApkFileInfo
import com.example.unifiedreader.feature.updates.AppPackageInspector
import com.example.unifiedreader.feature.updates.AppRelease
import com.example.unifiedreader.feature.updates.AppReleaseApk
import com.example.unifiedreader.feature.updates.AppReleaseSource
import com.example.unifiedreader.feature.updates.AppUpdateController
import com.example.unifiedreader.feature.updates.AppUpdateDownloader
import com.example.unifiedreader.feature.updates.AppUpdateInstallEvent
import com.example.unifiedreader.feature.updates.AppUpdateInstaller
import com.example.unifiedreader.feature.updates.AppUpdatePreferences
import com.example.unifiedreader.feature.updates.AppUpdatePreferencesStore
import com.example.unifiedreader.feature.updates.AppVersion
import com.example.unifiedreader.feature.updates.InstalledAppInfo
import com.example.unifiedreader.feature.updates.PackageInstallerAppUpdateInstaller
import com.example.unifiedreader.feature.updates.PackageManagerAppPackageInspector
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.security.DigestInputStream
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.runBlocking

/** Only an opt-in emulator test may open permission settings. Installs and downloads are always fake. */
internal class OfflineUpdateFixture(context: Context, archive: File? = null) : AutoCloseable {
    private val job = SupervisorJob()
    private val directory = Files.createTempDirectory(context.cacheDir.toPath(), "loop-updater-").toFile()
    private val installed = context.packageManager.getPackageInfo(context.packageName, 0)
    val versionName = requireNotNull(installed.versionName)
    private val version = requireNotNull(AppVersion.parse(versionName))
    private val certificate = setOf("fixture-certificate")
    val valid = ApkFileInfo(context.packageName, installed.longVersionCode + 1, certificate)
    val current = AppRelease(
        version, versionName, listOf("Sharper covers when reopening a book.", "Smoother page turns in the reader."), "",
        AppReleaseApk("offline.fixture", "", SIZE, "fixture-digest"),
    )
    val newer = current.copy(version = AppVersion(listOf(version.parts.first() + 1, 0)), notes = listOf(
        "Resume a book from the library.", "Browse a series by issue.", "Review your reading time by title.",
    ))
    @Volatile var release: AppRelease? = archive?.let {
        newer.copy(apk = newer.apk.copy(sizeBytes = it.length(), sha256 = null))
    } ?: newer
    @Volatile var space = Long.MAX_VALUE
    @Volatile var metadata = valid
    @Volatile var download = Transfer.Valid
    @Volatile var allowed = false
    var permissionSettings: PackageInstallerAppUpdateInstaller? = null
    val handoffs = AtomicInteger()
    val events = MutableSharedFlow<AppUpdateInstallEvent>(extraBufferCapacity = 1)
    val finish = CompletableDeferred<Unit>()
    private val preferences = object : AppUpdatePreferencesStore {
        override suspend fun read() = AppUpdatePreferences(autoCheck = false, lastRunVersion = versionName, latestRelease = current)
        override suspend fun update(transform: (AppUpdatePreferences) -> AppUpdatePreferences) = Unit
    }
    private val inspector = object : AppPackageInspector {
        override fun installedApp() = InstalledAppInfo(
            valid.packageName, versionName, installed.longVersionCode, certificate, isDebuggable = true, isFreshInstall = false,
        )
        override fun inspectApk(file: File): ApkFileInfo {
            check(file.parentFile == directory)
            return metadata
        }
    }
    private val installer = object : AppUpdateInstaller {
        override fun canInstallPackages() = permissionSettings?.canInstallPackages() ?: allowed
        override fun installPermissionSettingsIntent(): Intent =
            checkNotNull(permissionSettings) { "No OS settings in this test" }.installPermissionSettingsIntent()
        override fun install(file: File) {
            check(allowed && file.parentFile == directory && file.readText() == PAYLOAD)
            handoffs.incrementAndGet()
        }
    }
    private val localArchive = archive?.let { source ->
        AppUpdateDownloader { apk, file, progress ->
            check(file.parentFile == directory)
            val digest = MessageDigest.getInstance("SHA-256")
            DigestInputStream(source.inputStream(), digest).use { input ->
                file.outputStream().use { output -> check(input.copyTo(output) == apk.sizeBytes) }
            }
            progress(file.length(), apk.sizeBytes)
            digest.digest().toLowerHex()
        }
    }

    fun verifyRejectedArchive() {
        check(localArchive != null && directory.listFiles()?.isEmpty() == true)
        check(handoffs.get() == 0)
    }

    val controller = AppUpdateController(
        releaseSource = AppReleaseSource { release ?: throw IOException("Offline fixture") },
        downloader = localArchive ?: AppUpdateDownloader { apk, file, progress ->
            check(file.parentFile == directory)
            progress(apk.sizeBytes / 2, apk.sizeBytes)
            when (download) {
                Transfer.Interrupted -> throw IOException("Interrupted offline transfer")
                Transfer.Paused -> finish.await()
                else -> Unit
            }
            file.writeText(PAYLOAD)
            progress(apk.sizeBytes, apk.sizeBytes)
            if (download == Transfer.Damaged) "different-fixture-digest" else requireNotNull(apk.sha256)
        },
        packageInspector = if (archive == null) inspector else PackageManagerAppPackageInspector(context),
        installer = installer, preferencesStore = preferences,
        downloadDirectory = { directory }, scope = CoroutineScope(job + Dispatchers.Main.immediate),
        ioDispatcher = Dispatchers.IO, freeSpaceBytes = { space }, installEvents = events,
    )

    override fun close() {
        runBlocking { job.cancelAndJoin() }
        directory.deleteRecursively()
    }

    enum class Transfer { Valid, Interrupted, Damaged, Paused }

    private companion object {
        const val SIZE = 42_000_000L
        const val PAYLOAD = "Non-executable fixture for the instrumented updater walkthrough"
    }
}
