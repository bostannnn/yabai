package com.example.unifiedreader.feature.settings

import androidx.compose.runtime.Composable
import androidx.compose.runtime.saveable.Saver
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName

/** One page reachable from the settings hub. `null` in the shell means the hub itself. */
sealed interface SettingsPage {
    val key: String
    val title: String

    data object Theme : SettingsPage {
        override val key: String = "theme"
        override val title: String = "Theme"
    }

    data class Source(val sourceType: SourceType) : SettingsPage {
        override val key: String get() = "$SourceKeyPrefix${sourceType.name}"
        override val title: String get() = sourceType.displayName()
    }

    /** What a server's page opens: each is a page of its own, with Back to the server. */
    data class SourceDetail(val sourceType: SourceType, val topic: SourceTopic) : SettingsPage {
        override val key: String get() = "${topic.key}:${sourceType.name}"
        override val title: String get() = topic.title
    }

    data object FilterChips : SettingsPage {
        override val key: String = "filter_chips"
        override val title: String = "Filter chips"
    }

    /** Where each source's tags go in Filters; its content comes from the library (see [SettingsTagsPage]). */
    data object Tags : SettingsPage {
        override val key: String = "tags"
        override val title: String = "Tags"
    }

    data object DrawerOrder : SettingsPage {
        override val key: String = "drawer_order"
        override val title: String = "Source order"
    }

    data object SyncStatus : SettingsPage {
        override val key: String = "sync_status"
        override val title: String = "Reading progress sync"
    }

    data object Translation : SettingsPage {
        override val key: String = "translation"
        override val title: String = "Translation"
    }

    data object Version : SettingsPage {
        override val key: String = "version"
        override val title: String = "Version"
    }

    data object Licenses : SettingsPage {
        override val key: String = "licenses"
        override val title: String = "Open-source licenses"
    }

    /** One component's notice, opened from [Licenses]. */
    data class License(val name: String) : SettingsPage {
        override val key: String get() = "$LicenseKeyPrefix$name"
        override val title: String get() = name
    }

    companion object {
        private const val SourceKeyPrefix = "source:"
        private const val LicenseKeyPrefix = "license:"

        fun fromKey(key: String?): SettingsPage? = when {
            key.isNullOrEmpty() -> null
            key.startsWith(LicenseKeyPrefix) -> License(key.removePrefix(LicenseKeyPrefix))
            key.startsWith(SourceKeyPrefix) -> sourceNamed(key.removePrefix(SourceKeyPrefix))?.let(::Source)
            else -> plainPages().firstOrNull { it.key == key } ?: sourceDetail(key)
        }

        /** The pages whose key names nothing but the page. */
        private fun plainPages(): List<SettingsPage> =
            listOf(Theme, FilterChips, Tags, DrawerOrder, SyncStatus, Translation, Version, Licenses)

        private fun sourceDetail(key: String): SettingsPage? {
            val topic = SourceTopic.entries.firstOrNull { key.startsWith("${it.key}:") } ?: return null
            return sourceNamed(key.removePrefix("${topic.key}:"))?.let { SourceDetail(it, topic) }
        }

        private fun sourceNamed(name: String): SourceType? = SourceType.entries.firstOrNull { it.name == name }
    }
}

enum class SourceTopic(internal val key: String, internal val title: String) {
    Account("source_account", "Edit account"),
    SyncStatus("source_sync", SettingsPage.SyncStatus.title),
    Covers("source_covers", "Cached covers"),
    ReadingDefaults("source_defaults", "Reading defaults"),
}

/** The page Back returns to before the hub: a license's notice goes back to the list, a server's details to the server. */
val SettingsPage.parent: SettingsPage?
    get() = when (this) {
        is SettingsPage.License -> SettingsPage.Licenses
        is SettingsPage.SourceDetail -> SettingsPage.Source(sourceType)
        else -> null
    }

/** Saves the open page across configuration changes and process death. */
val SettingsPageSaver: Saver<SettingsPage?, String> = Saver(
    save = { page -> page?.key.orEmpty() },
    restore = { key -> SettingsPage.fromKey(key) },
)

/**
 * Settings › Tags as the library draws it: [summary] is the hub row's line, [content] the page,
 * drawn inside the settings page's column.
 */
class SettingsTagsPage(
    val summary: String,
    val content: @Composable () -> Unit,
)
