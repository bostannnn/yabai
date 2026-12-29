package com.example.unifiedreader.feature.library.covers

import android.content.Context
import android.graphics.BitmapFactory
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.moveReplacing
import dagger.hilt.android.qualifiers.ApplicationContext
import java.io.File
import javax.inject.Inject
import kotlinx.coroutines.withContext

/** Rebuild only our generated thumbnails, using the original on disk, even when offline. */
class ThumbnailRepair @Inject constructor(
    @param:ApplicationContext private val context: Context,
    private val store: PersistentRemoteCoverStore,
    private val generator: LibraryCoverThumbnailGenerator,
    private val dispatchers: AppDispatchers,
) {
    suspend fun recover(file: File): Boolean = withContext(dispatchers.io) {
        val directory = file.parentFile ?: return@withContext false
        if (!isManagedPath(directory, file)) return@withContext false
        val storage = directory.name.substringBefore("-thumbs-")
        val directories = setOf(KAVITA_COVER_DIRECTORY_NAME, GRIMMORY_COVER_DIRECTORY_NAME, BOOKORBIT_COVER_DIRECTORY_NAME)
        if (storage !in directories) return@withContext false
        val variant = LibraryCoverVariant.entries.firstOrNull {
            directory.name == thumbnailDirectoryName(storage, it) && file.name.endsWith("-${it.fileKey}.jpg")
        } ?: return@withContext false
        val base = file.name.removeSuffix("-${variant.fileKey}.jpg") + ".cover"
        store.withStorageLock(directory.name) {
            // A reset may have removed the file, or another request may already have fixed it.
            if (!file.isFile) return@withStorageLock false
            val modified = file.lastModified()
            val length = file.length()
            val existing = BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = 2 })
            if (existing != null) {
                existing.recycle()
                return@withStorageLock true
            }
            val original = store.cachedCoverFile(storage, base, storage)?.file ?: return@withStorageLock false
            val staging = File.createTempFile("repair-", ".jpg", directory)
            try {
                if (generator.ensureThumbnail(original, staging, variant) == null) return@withStorageLock false
                if (!file.isFile) return@withStorageLock false
                if (modified != file.lastModified() || length != file.length()) return@withStorageLock true
                staging.moveReplacing(file)
                store.recordThumbnailFile(directory.name, file.name, file)
                true
            } finally {
                staging.delete()
            }
        }
    }

    private fun isManagedPath(directory: File, file: File): Boolean =
        directory.parentFile == context.filesDir &&
            file.canonicalFile == File(File(context.filesDir.canonicalFile, directory.name), file.name)
}
