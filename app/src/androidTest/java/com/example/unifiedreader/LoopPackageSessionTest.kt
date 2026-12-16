package com.example.unifiedreader

import android.content.pm.PackageInstaller
import android.os.Build
import android.os.SystemClock
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.feature.updates.PackageInstallerAppUpdateInstaller
import com.example.unifiedreader.feature.updates.PackageManagerAppPackageInspector
import java.io.File
import java.io.InputStream
import java.security.MessageDigest
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Only stages and abandons an uncommitted session. Never requests permission or confirms installation. */
class LoopPackageSessionTest {
    @Test
    fun stageAndAbandonLocalApk() {
        val args = InstrumentationRegistry.getArguments()
        assumeTrue(args.getString("loopOffline") == "true" && args.getString("loopLocalApks") == "true")
        assumeTrue(Build.HARDWARE.startsWith("ranchu"))
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val inspector = PackageManagerAppPackageInspector(context)
        val before = inspector.installedApp()
        assumeTrue(before.isDebuggable)
        val permissions = PackageInstallerAppUpdateInstaller(context)
        check(!permissions.canInstallPackages())
        val source = File(context.applicationInfo.sourceDir)
        val metadata = checkNotNull(inspector.inspectApk(source))
        check(metadata.packageName == before.packageName && metadata.versionCode == before.versionCode)
        check(metadata.signingCertificates.isNotEmpty() && metadata.signingCertificates == before.signingCertificates)
        val installer = context.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(before.packageName)
            setSize(source.length())
        }
        val id = installer.createSession(params)
        try {
            installer.openSession(id).use { session ->
                stageAndVerify(source, session)
                check(installer.mySessions.any { it.sessionId == id && !it.isSealed })
            }
        } finally {
            installer.abandonSession(id)
        }
        val deadline = SystemClock.elapsedRealtime() + TIMEOUT
        while (installer.mySessions.any { it.sessionId == id } && SystemClock.elapsedRealtime() < deadline) {
            SystemClock.sleep(100)
        }
        check(installer.mySessions.none { it.sessionId == id })
        check(before == inspector.installedApp())
        check(!permissions.canInstallPackages())
    }

    private fun stageAndVerify(source: File, session: PackageInstaller.Session) {
        source.inputStream().use { input ->
            session.openWrite("yabai.apk", 0, source.length()).use { output ->
                check(input.copyTo(output, BUFFER_SIZE) == source.length())
                session.fsync(output)
            }
        }
        check(session.names.single() == "yabai.apk")
        val staged = session.openRead("yabai.apk").use { digest(it) }
        val original = source.inputStream().use { digest(it) }
        check(staged.contentEquals(original))
    }

    private fun digest(input: InputStream): ByteArray {
        val hash = MessageDigest.getInstance("SHA-256")
        val bytes = ByteArray(BUFFER_SIZE)
        while (true) {
            val read = input.read(bytes)
            if (read == -1) return hash.digest()
            hash.update(bytes, 0, read)
        }
    }

    private companion object {
        const val BUFFER_SIZE = 64 * 1024
        const val TIMEOUT = 10_000L
    }
}
