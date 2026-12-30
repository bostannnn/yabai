package com.example.unifiedreader.feature.library.covers

import android.content.Context
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.runSuspendCatching
import dagger.hilt.android.qualifiers.ApplicationContext
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

data class CachedRemoteCoverFile(
    val file: File,
    val isPersistent: Boolean,
)

@Singleton
class PersistentRemoteCoverStore @Inject constructor(
    @ApplicationContext private val context: Context,
    private val appDispatchers: AppDispatchers = AppDispatchers(),
) {
    private val storageMutexes = ConcurrentHashMap<String, DirectoryLocks>()
    private val indexedPersistentFilesByDirectory =
        ConcurrentHashMap<String, ConcurrentHashMap<String, File>>()
    private val indexedLegacyFilesByDirectory =
        ConcurrentHashMap<String, ConcurrentHashMap<String, File>>()
    private val warmedStorageDirectories = ConcurrentHashMap.newKeySet<String>()
    private val warmedLegacyDirectories = ConcurrentHashMap.newKeySet<String>()

    private val indexChanges = MutableStateFlow(0L)

    /** Same indexes as display and removal. Only Settings observes sizes, never a scan per file written. */
    internal fun cachedFileCount(storage: RemoteCoverStorageDirectory): Flow<Int> {
        val directory = storage.storageDirectoryName
        val folders = LibraryCoverVariant.entries.map { thumbnailDirectoryName(directory, it) } + directory
        return indexChanges.map {
            val legacy = storage.legacyDirectoryName?.let { indexedLegacyFilesByDirectory[it]?.size } ?: 0
            legacy + folders.sumOf { indexedPersistentFilesByDirectory[it]?.size ?: 0 }
        }.distinctUntilChanged()
    }

    // Display reads only entries validated by the scan or a writer. Disk-backed requests
    // still use cachedCoverFile/cachedThumbnailFile, including while a scan is in flight.
    internal fun indexedThumbnailFile(directory: String, fileName: String): File? =
        indexedPersistentFilesByDirectory[directory]?.get(fileName)

    internal fun indexedCoverFile(storage: RemoteCoverStorageDirectory, fileName: String): CachedRemoteCoverFile? =
        indexedPersistentFilesByDirectory[storage.storageDirectoryName]?.get(fileName)
            ?.let { CachedRemoteCoverFile(it, isPersistent = true) }
            ?: storage.legacyDirectoryName?.let { indexedLegacyFilesByDirectory[it]?.get(fileName) }
                ?.let { CachedRemoteCoverFile(it, isPersistent = false) }

    fun cachedCoverFile(
        storageDirectoryName: String,
        fileName: String,
        legacyDirectoryName: String? = null,
    ): CachedRemoteCoverFile? {
        indexedPersistentFilesByDirectory[storageDirectoryName]
            ?.get(fileName)
            ?.takeIf { file -> file.isFile && file.length() > 0L }
            ?.let { persistentFile ->
                return CachedRemoteCoverFile(
                    file = persistentFile,
                    isPersistent = true,
                )
            }
        if (storageDirectoryName !in warmedStorageDirectories) {
            val persistentFile = File(existingStorageDirectory(storageDirectoryName), fileName)
            if (persistentFile.isFile && persistentFile.length() > 0L) {
                return CachedRemoteCoverFile(
                    file = persistentFile,
                    isPersistent = true,
                )
            }
        }
        val legacyFile = legacyDirectoryName
            ?.let { directoryName ->
                indexedLegacyFilesByDirectory[directoryName]
                    ?.get(fileName)
                    ?.takeIf { file -> file.isFile && file.length() > 0L }
                    ?: if (directoryName !in warmedLegacyDirectories) {
                        File(legacyStorageDirectory(directoryName), fileName)
                            .takeIf { file -> file.isFile && file.length() > 0L }
                    } else {
                        null
                    }
            }
        return legacyFile?.let { file ->
            CachedRemoteCoverFile(
                file = file,
                isPersistent = false,
            )
        }
    }

    fun cachedThumbnailFile(
        thumbnailDirectoryName: String,
        fileName: String,
    ): File? {
        // A list snapshot can find the thumbnail on IO before the grid's scan finishes.
        // Capture the map before probing so a racing reset replaces it, including any late hit.
        val warm = thumbnailDirectoryName in warmedStorageDirectories
        val index = indexedPersistentFilesByDirectory.getOrPut(thumbnailDirectoryName) { ConcurrentHashMap() }
        val file = index[fileName] ?: if (warm) null else File(existingStorageDirectory(thumbnailDirectoryName), fileName)
        return file?.takeIf { it.isFile && it.length() > 0L }
            ?.also { if (!warm) index.putIfAbsent(fileName, it) }
    }

    fun persistentCoverFile(
        storageDirectoryName: String,
        fileName: String,
    ): File = File(storageDirectory(storageDirectoryName), fileName)

    fun thumbnailCoverFile(
        thumbnailDirectoryName: String,
        fileName: String,
    ): File = File(storageDirectory(thumbnailDirectoryName), fileName)

    suspend fun <T> withStorageLock(
        storageDirectoryName: String,
        block: suspend () -> T,
    ): T = storageMutex(storageDirectoryName).exclusive(block)

    internal suspend fun <T> withFileLock(
        storageDirectoryName: String,
        fileName: String,
        block: suspend () -> T,
    ): T = storageMutex(storageDirectoryName).withFile(fileName, block)

    suspend fun warmStorageDirectoryIndex(
        storageDirectoryName: String,
        legacyDirectoryName: String? = null,
    ) {
        withStorageLock(storageDirectoryName) {
            withContext(appDispatchers.io) {
                indexedPersistentFilesByDirectory[storageDirectoryName] =
                    indexFiles(existingStorageDirectory(storageDirectoryName))
                warmedStorageDirectories += storageDirectoryName
                legacyDirectoryName?.let { directoryName ->
                    indexedLegacyFilesByDirectory[directoryName] =
                        indexFiles(legacyStorageDirectory(directoryName))
                    warmedLegacyDirectories += directoryName
                }
                indexChanges.update { it + 1 }
            }
        }
    }

    /**
     * Deletes the storage directories that start with [prefix] and are not in [keep]: the thumbnail folders of a
     * file key that is no longer written, whose copies would otherwise stay on disk unused.
     */
    suspend fun deleteStorageDirectoriesWithPrefix(
        prefix: String,
        keep: Collection<String>,
    ) {
        withContext(appDispatchers.io) {
            context.applicationContext.filesDir.listFiles()
                .orEmpty()
                .filter { file -> file.isDirectory && file.name.startsWith(prefix) && file.name !in keep }
                .forEach { directory ->
                    withStorageLock(directory.name) {
                        directory.deleteRecursively()
                        indexedPersistentFilesByDirectory.remove(directory.name)
                        warmedStorageDirectories.remove(directory.name)
                    }
                }
        }
    }

    suspend fun moveLegacyCoverIfPresent(
        storageDirectoryName: String,
        fileName: String,
        legacyDirectoryName: String,
    ): File? = withContext(appDispatchers.io) {
        val destination = persistentCoverFile(storageDirectoryName, fileName)
        if (destination.isFile && destination.length() > 0L) {
            recordPersistentCoverFile(
                storageDirectoryName = storageDirectoryName,
                fileName = fileName,
                file = destination,
            )
            return@withContext destination
        }
        val legacyFile = File(legacyStorageDirectory(legacyDirectoryName), fileName)
        if (!legacyFile.isFile || legacyFile.length() <= 0L) {
            return@withContext null
        }
        destination.parentFile?.mkdirs()
        val moved = legacyFile.renameTo(destination) || runSuspendCatching {
            legacyFile.copyTo(destination, overwrite = true)
            legacyFile.delete()
            true
        }.getOrDefault(false)
        if (moved && destination.isFile && destination.length() > 0L) {
            recordPersistentCoverFile(
                storageDirectoryName = storageDirectoryName,
                fileName = fileName,
                file = destination,
            )
            indexedLegacyFilesByDirectory[legacyDirectoryName]?.remove(fileName)
            indexChanges.update { it + 1 }
            destination
        } else {
            legacyFile.takeIf { file -> file.isFile && file.length() > 0L }?.also { existingLegacyFile ->
                indexedLegacyFilesByDirectory
                    .getOrPut(legacyDirectoryName) { ConcurrentHashMap() }[fileName] = existingLegacyFile
            }
        }
    }

    fun recordPersistentCoverFile(
        storageDirectoryName: String,
        fileName: String,
        file: File,
    ) {
        if (!file.isFile || file.length() <= 0L) return
        indexedPersistentFilesByDirectory
            .getOrPut(storageDirectoryName) { ConcurrentHashMap() }[fileName] = file
        indexChanges.update { it + 1 }
    }

    fun recordThumbnailFile(
        thumbnailDirectoryName: String,
        fileName: String,
        file: File,
    ) = recordPersistentCoverFile(
        storageDirectoryName = thumbnailDirectoryName,
        fileName = fileName,
        file = file,
    )

    suspend fun clearStorageDirectory(
        storageDirectoryName: String,
        legacyDirectoryName: String? = null,
        additionalStorageDirectories: List<String> = emptyList(),
    ) {
        withStorageLock(storageDirectoryName) {
            withContext(appDispatchers.io) {
                storageDirectory(storageDirectoryName).deleteRecursively()
                legacyDirectoryName?.let(::legacyStorageDirectory)?.deleteRecursively()
                additionalStorageDirectories.filterNot { it == storageDirectoryName }.forEach { directoryName ->
                    withStorageLock(directoryName) {
                        storageDirectory(directoryName).deleteRecursively()
                        indexedPersistentFilesByDirectory[directoryName] = ConcurrentHashMap()
                        warmedStorageDirectories += directoryName
                    }
                }
                indexedPersistentFilesByDirectory[storageDirectoryName] = ConcurrentHashMap()
                warmedStorageDirectories += storageDirectoryName
                legacyDirectoryName?.let { directoryName ->
                    indexedLegacyFilesByDirectory[directoryName] = ConcurrentHashMap()
                    warmedLegacyDirectories += directoryName
                }
                indexChanges.update { it + 1 }
            }
        }
    }

    private fun storageMutex(
        storageDirectoryName: String,
    ): DirectoryLocks = storageMutexes.computeIfAbsent(storageDirectoryName) { DirectoryLocks() }

    private fun indexFiles(
        directory: File,
    ): ConcurrentHashMap<String, File> = directory.listFiles()
        .orEmpty()
        .asSequence()
        .filter { file -> file.isFile && file.length() > 0L }
        .associateByTo(ConcurrentHashMap(), File::getName)

    private fun storageDirectory(
        storageDirectoryName: String,
    ): File = File(
        context.applicationContext.filesDir,
        storageDirectoryName,
    ).apply {
        mkdirs()
    }

    private fun existingStorageDirectory(
        storageDirectoryName: String,
    ): File = File(
        context.applicationContext.filesDir,
        storageDirectoryName,
    )

    private fun legacyStorageDirectory(
        storageDirectoryName: String,
    ): File = File(
        context.applicationContext.cacheDir,
        storageDirectoryName,
    )
}

private class DirectoryLocks {
    private class FileLock {
        val mutex = Mutex()
        var users = 0
    }

    private val gate = Mutex()
    private val files = mutableMapOf<String, FileLock>()
    private var drained = CompletableDeferred(Unit)

    // Stop new registrations while an index scan, repair or reset waits for all file work to finish.
    suspend fun <T> exclusive(block: suspend () -> T): T = gate.withLock {
        drained.await()
        block()
    }

    suspend fun <T> withFile(name: String, block: suspend () -> T): T {
        val file = gate.withLock {
            synchronized(files) {
                if (files.isEmpty()) drained = CompletableDeferred()
                files.getOrPut(name) { FileLock() }.also { it.users++ }
            }
        }
        try {
            return file.mutex.withLock { block() }
        } finally {
            // Count waiters too, including a waiter cancelled before it acquired the mutex.
            val finished = synchronized(files) {
                file.users--
                if (file.users == 0) files.remove(name)
                drained.takeIf { files.isEmpty() }
            }
            finished?.complete(Unit)
        }
    }
}
