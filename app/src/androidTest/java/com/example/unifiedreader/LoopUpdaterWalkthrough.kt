package com.example.unifiedreader

import android.accessibilityservice.AccessibilityService
import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import android.os.Build
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.runner.lifecycle.ActivityLifecycleCallback
import androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
import androidx.test.runner.lifecycle.Stage
import com.example.unifiedreader.OfflineUpdateFixture.Transfer
import com.example.unifiedreader.feature.updates.AppUpdateDialog
import com.example.unifiedreader.feature.updates.AppUpdateInstallEvent
import com.example.unifiedreader.feature.updates.PackageInstallerAppUpdateInstaller
import java.io.File
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/** Only an onboarded offline debug emulator. No installation or changes to system settings. */
class LoopUpdaterWalkthrough {
    @get:Rule val compose = createEmptyComposeRule()
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val arguments = InstrumentationRegistry.getArguments()

    @Test
    fun releaseAndTransferRecovery() = withSettings { fixture ->
        fixture.release = fixture.current
        tap("Check for updates")
        capture("latest", "Up to date")
        tap("Done", sheet = true)
        find(hasText("${fixture.versionName} is the latest version")).assertIsDisplayed()
        fixture.release = null
        tap("Check for updates")
        capture("checkfailed", "Couldn't check for updates")
        fixture.release = fixture.newer
        tap("Try again", sheet = true)
        fixture.space = 1L
        offer(fixture)
        capture("space", "Not enough space")
        fixture.space = Long.MAX_VALUE
        fixture.download = Transfer.Interrupted
        tap("Try again", sheet = true)
        capture("downloadfailed", "Download stopped")
        fixture.download = Transfer.Damaged
        tap("Retry", sheet = true)
        capture("checksum", "Download damaged")
        check(fixture.handoffs.get() == 0)
        fixture.download = Transfer.Paused
        tap("Download again", sheet = true)
        capture("install", "50%")
        tap("Hide", sheet = true)
        compose.waitUntil(TIMEOUT) { fixture.controller.state.value.dialog == AppUpdateDialog.None }
        fixture.finish.complete(Unit)
        capture("ready", "Ready to install")
        installerRecovery(fixture)
    }

    private fun installerRecovery(fixture: OfflineUpdateFixture) {
        tap("Install", sheet = true)
        capture("permission", "Installer permission")
        check(fixture.handoffs.get() == 0)
        tap("Not now", sheet = true)
        fixture.allowed = true
        tap("Install")
        compose.waitUntil(TIMEOUT) { fixture.handoffs.get() == 1 }
        capture("installing", "Installing")
        check(fixture.events.tryEmit(AppUpdateInstallEvent.Cancelled))
        capture("interrupted", "Installation cancelled")
        tap("Resume", sheet = true)
        compose.waitUntil(TIMEOUT) { fixture.handoffs.get() == 2 }
        check(fixture.events.tryEmit(AppUpdateInstallEvent.Failed(null)))
        capture("installfailed", "Installation failed")
    }

    @Test
    fun returnFromInstallerSettings() {
        assumeTrue(arguments.getString("loopSettingsHandoff") == "true")
        withSettings { fixture ->
            val context = instrumentation.targetContext
            val installer = PackageInstallerAppUpdateInstaller(context)
            check(!installer.canInstallPackages())
            fixture.permissionSettings = installer
            tap("Check for updates")
            offer(fixture)
            // A visible update dialog continues straight to the permission check.
            capture("permission-before", "Installer permission")
            tap("Open settings", sheet = true)
            val automation = instrumentation.uiAutomation
            val label = context.applicationInfo.loadLabel(context.packageManager).toString()
            compose.waitUntil(TIMEOUT) {
                val root = automation.rootInActiveWindow
                root?.packageName == "com.android.settings" &&
                    root.findAccessibilityNodeInfosByText(label).isNotEmpty()
            }
            automation.waitForIdle(400, 8_000)
            check(automation.rootInActiveWindow?.packageName == "com.android.settings")
            if (arguments.getString("capture") == "true") saveFrame("permission-system")
            check(automation.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK))
            capture("permission-return", "Installer permission")
            tap("Not now", sheet = true)
            find(hasText("Install")).assertIsDisplayed()
            check(!installer.canInstallPackages() && fixture.handoffs.get() == 0)
        }
    }

    @Test
    fun differentKey() = refuse("wrongkey", "Different signing key") {
        metadata = valid.copy(signingCertificates = setOf("other-fixture-certificate"))
    }

    @Test
    fun wrongPackage() = refuse("notapp", "Package mismatch") {
        metadata = valid.copy(packageName = "offline.different")
    }

    @Test
    fun oldVersion() = refuse("older", "Version mismatch") {
        metadata = valid.copy(versionCode = valid.versionCode - 1)
    }

    private fun refuse(scene: String, title: String, change: OfflineUpdateFixture.() -> Unit) = withSettings { fixture ->
        fixture.change()
        tap("Check for updates")
        offer(fixture)
        capture(scene, title)
        check(fixture.handoffs.get() == 0)
    }

    private fun offer(fixture: OfflineUpdateFixture) {
        capture("update", "Update available")
        find(target("Yabai ${fixture.newer.version}", sheet = true)).assertIsDisplayed()
        tap("Later", sheet = true)
        tap("Update")
        tap("Download", sheet = true)
    }

    @Test
    fun rejectsInstalledApks() {
        assumeTrue(arguments.getString("loopLocalApks") == "true")
        val own = File(instrumentation.targetContext.applicationInfo.sourceDir)
        val tests = File(instrumentation.context.applicationInfo.sourceDir)
        check(own != tests)
        checkArchive(own, "older", "Version mismatch")
        checkArchive(tests, "notapp", "Package mismatch")
    }

    private fun checkArchive(archive: File, scene: String, title: String) = withSettings(archive) { fixture ->
        tap("Check for updates")
        offer(fixture)
        // The failure row updates before the bottom sheet finishes sliding up.
        find(target(title, sheet = true)).assertIsDisplayed()
        android.os.SystemClock.sleep(900)
        capture("archive-$scene", title)
        fixture.verifyRejectedArchive()
    }

    private fun withSettings(archive: File? = null, test: (OfflineUpdateFixture) -> Unit) {
        assumeTrue(arguments.getString("loopOffline") == "true")
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        val context = instrumentation.targetContext
        assumeTrue(context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0)
        OfflineUpdateFixture(context, archive).use { fixture ->
            // Supply only the updater before MainActivity creates its original Compose content.
            val factory = object : ViewModelProvider.Factory {
                override fun <T : ViewModel> create(modelClass: Class<T>): T {
                    check(modelClass == AppUpdatesViewModel::class.java)
                    return modelClass.cast(AppUpdatesViewModel(fixture.controller))!!
                }
            }
            val monitor = ActivityLifecycleMonitorRegistry.getInstance()
            val callback = ActivityLifecycleCallback { activity, stage ->
                if (activity is MainActivity && stage == Stage.PRE_ON_CREATE) {
                    ViewModelProvider(activity, factory)[AppUpdatesViewModel::class.java]
                }
            }
            instrumentation.runOnMainSync { monitor.addLifecycleCallback(callback) }
            try {
                ActivityScenario.launch(MainActivity::class.java).use { activity ->
                    activity.onActivity {
                        check(ViewModelProvider(it)[AppUpdatesViewModel::class.java].controller === fixture.controller)
                    }
                    openVersion(fixture)
                    test(fixture)
                }
            } finally {
                instrumentation.runOnMainSync { monitor.removeLifecycleCallback(callback) }
            }
        }
    }

    private fun openVersion(fixture: OfflineUpdateFixture) {
        find(hasContentDescription("Settings") or hasText("Settings")).performClick()
        find(hasText("Open-source licenses")).performScrollTo()
        tap("Version")
        compose.waitUntil(TIMEOUT) { fixture.controller.state.value.currentRelease == fixture.current }
        capture("version", "Check for updates", sheet = false)
        tap("What's new")
        // Verify the visible route is using our isolated controller before any manual check.
        capture("updated", fixture.current.notes.first())
        check(fixture.controller.state.value.dialog == AppUpdateDialog.WhatsNew)
        tap("Done", sheet = true)
    }

    private fun tap(text: String, sheet: Boolean = false) {
        find(target(text, sheet)).assertIsDisplayed().performClick()
    }

    private fun capture(scene: String, text: String, sheet: Boolean = true) {
        find(target(text, sheet)).assertIsDisplayed()
        if (arguments.getString("capture") != "true") return
        compose.waitForIdle()
        instrumentation.waitForIdleSync()
        val automation = instrumentation.uiAutomation
        automation.waitForIdle(400, 8_000)
        // Compose semantics can still respond while an emulator system dialog covers the activity.
        check(automation.rootInActiveWindow?.packageName?.toString() == instrumentation.targetContext.packageName) {
            "The app is not the active window for $scene"
        }
        saveFrame(scene)
    }

    private fun saveFrame(scene: String) {
        val frame = requireNotNull(instrumentation.uiAutomation.takeScreenshot())
        try {
            File(instrumentation.targetContext.cacheDir, "loop-update-$scene.png").outputStream().use {
                check(frame.compress(Bitmap.CompressFormat.PNG, 100, it))
            }
        } finally {
            frame.recycle()
        }
    }

    private fun target(text: String, sheet: Boolean): SemanticsMatcher =
        if (sheet) hasText(text) and hasAnyAncestor(isDialog()) else hasText(text)

    private fun find(matcher: SemanticsMatcher) = compose.onAllNodes(matcher).also { nodes ->
        compose.waitUntil(TIMEOUT) { nodes.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty() }
    }.onFirst()

    private companion object {
        const val TIMEOUT = 30_000L
    }
}
