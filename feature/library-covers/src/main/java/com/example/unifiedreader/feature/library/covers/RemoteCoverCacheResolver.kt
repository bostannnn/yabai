package com.example.unifiedreader.feature.library.covers

import java.io.File
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit

data class CachedCoverAsset(
    val file: File,
    val isPersistent: Boolean,
    val matchesRequestedVariant: Boolean,
)

@Singleton
class RemoteCoverCacheResolver @Inject constructor(
    private val coverStore: PersistentRemoteCoverStore,
    private val thumbnailGenerator: LibraryCoverThumbnailGenerator,
) {
    // Downstream of the per-file lock: waiting for another size of one original costs no transfer slot.
    private val transfers = Semaphore(MaxOriginalTransfers)

    fun cachedFileCount(storage: RemoteCoverStorageDirectory): Flow<Int> = coverStore.cachedFileCount(storage)

    fun cachedCover(
        storage: RemoteCoverStorageDirectory,
        baseFileName: String,
        variant: LibraryCoverVariant,
        legacyBaseFileNames: List<String> = emptyList(),
        indexOnly: Boolean = false,
    ): CachedCoverAsset? {
        val directory = thumbnailDirectoryName(storage.storageDirectoryName, variant)
        val name = thumbnailFileName(baseFileName, variant)
        val thumbnail = if (indexOnly) {
            coverStore.indexedThumbnailFile(directory, name)
        } else {
            coverStore.cachedThumbnailFile(directory, name)
        }
        if (thumbnail != null) {
            return CachedCoverAsset(thumbnail, isPersistent = true, matchesRequestedVariant = true)
        }

        fun original(fileName: String) = if (indexOnly) {
            coverStore.indexedCoverFile(storage, fileName)
        } else {
            coverStore.cachedCoverFile(storage.storageDirectoryName, fileName, storage.legacyDirectoryName)
        }
        val cover = original(baseFileName) ?: legacyBaseFileNames.asSequence()
            .filterNot { it == baseFileName }
            .mapNotNull(::original)
            .firstOrNull()
        return cover?.let { CachedCoverAsset(it.file, it.isPersistent, matchesRequestedVariant = false) }
    }

    suspend fun resolveCoverFile(
        storage: RemoteCoverStorageDirectory,
        baseFileName: String,
        variant: LibraryCoverVariant,
        legacyBaseFileNames: List<String> = emptyList(),
        downloadOriginal: suspend (File) -> Unit,
    ): File {
        val cachedFile = coverStore.persistentCoverFile(
            storageDirectoryName = storage.storageDirectoryName,
            fileName = baseFileName,
        )
        val thumbnailDirectory = thumbnailDirectoryName(
            storageDirectoryName = storage.storageDirectoryName,
            variant = variant,
        )
        val thumbnailName = thumbnailFileName(
            baseFileName = baseFileName,
            variant = variant,
        )
        val thumbnailFile = coverStore.thumbnailCoverFile(
            thumbnailDirectoryName = thumbnailDirectory,
            fileName = thumbnailName,
        )
        coverStore.cachedThumbnailFile(thumbnailDirectory, thumbnailName)?.let { existingThumbnail ->
            return existingThumbnail
        }
        if (cachedFile.isFile && cachedFile.length() > 0L) {
            return ensureThumbnailOrOriginal(
                sourceFile = cachedFile,
                thumbnailDirectory = thumbnailDirectory,
                thumbnailName = thumbnailName,
                destinationThumbnailFile = thumbnailFile,
                variant = variant,
            )
        }
        findLegacyCachedCover(
            storage = storage,
            baseFileName = baseFileName,
            legacyBaseFileNames = legacyBaseFileNames,
        )?.let { legacyCachedCover ->
            return ensureThumbnailOrOriginal(
                sourceFile = legacyCachedCover.file,
                thumbnailDirectory = thumbnailDirectory,
                thumbnailName = thumbnailName,
                destinationThumbnailFile = thumbnailFile,
                variant = variant,
            )
        }
        return coverStore.withFileLock(storage.storageDirectoryName, baseFileName) {
            val migratedFile = storage.legacyDirectoryName?.let { legacyDirectoryName ->
                coverStore.moveLegacyCoverIfPresent(
                    storageDirectoryName = storage.storageDirectoryName,
                    fileName = baseFileName,
                    legacyDirectoryName = legacyDirectoryName,
                )
            }
            val sourceFile = migratedFile?.takeIf { it.isFile && it.length() > 0L }
                ?: cachedFile.takeIf { it.isFile && it.length() > 0L }
                ?: findLegacyCachedCover(storage, baseFileName, legacyBaseFileNames)?.file
                ?: cachedFile.also {
                    transfers.withPermit { downloadOriginal(it) }
                    coverStore.recordPersistentCoverFile(storage.storageDirectoryName, baseFileName, it)
                }
            ensureThumbnailOrOriginal(
                sourceFile = sourceFile,
                thumbnailDirectory = thumbnailDirectory,
                thumbnailName = thumbnailName,
                destinationThumbnailFile = thumbnailFile,
                variant = variant,
            )
        }
    }

    suspend fun warmCacheIndexes(
        storage: RemoteCoverStorageDirectory,
        variants: Iterable<LibraryCoverVariant> = LibraryCoverVariant.entries,
        onIndexed: () -> Unit = {},
    ) {
        coverStore.warmStorageDirectoryIndex(
            storageDirectoryName = storage.storageDirectoryName,
            legacyDirectoryName = storage.legacyDirectoryName,
        )
        val thumbnailDirectories = variants
            .map { variant ->
                thumbnailDirectoryName(
                    storageDirectoryName = storage.storageDirectoryName,
                    variant = variant,
                )
            }
            .distinct()
        thumbnailDirectories.forEach { directoryName ->
            coverStore.warmStorageDirectoryIndex(directoryName)
        }
        onIndexed()
        // Thumbnails of an earlier file key (cropped to 2:3 before v3) are never read again: drop them.
        coverStore.deleteStorageDirectoriesWithPrefix(
            prefix = thumbnailDirectoryPrefix(storage.storageDirectoryName),
            keep = thumbnailDirectories,
        )
    }

    suspend fun clearCachedCovers(
        storage: RemoteCoverStorageDirectory,
        variants: Iterable<LibraryCoverVariant> = LibraryCoverVariant.entries,
    ) {
        coverStore.clearStorageDirectory(
            storageDirectoryName = storage.storageDirectoryName,
            legacyDirectoryName = storage.legacyDirectoryName,
            additionalStorageDirectories = variants
                .map { variant ->
                    thumbnailDirectoryName(
                        storageDirectoryName = storage.storageDirectoryName,
                        variant = variant,
                    )
                }
                .distinct(),
        )
    }

    private suspend fun ensureThumbnailOrOriginal(
        sourceFile: File,
        thumbnailDirectory: String,
        thumbnailName: String,
        destinationThumbnailFile: File,
        variant: LibraryCoverVariant,
    ): File = coverStore.withFileLock(thumbnailDirectory, thumbnailName) {
        // Shelf rows and previews share a destination and its .tmp file.
        val generatedThumbnail = thumbnailGenerator.ensureThumbnail(
            sourceFile = sourceFile,
            destinationFile = destinationThumbnailFile,
            variant = variant,
        )
        generatedThumbnail?.let {
            coverStore.recordThumbnailFile(
                thumbnailDirectoryName = thumbnailDirectory,
                fileName = thumbnailName,
                file = it,
            )
        }
        generatedThumbnail ?: sourceFile
    }

    private fun findLegacyCachedCover(
        storage: RemoteCoverStorageDirectory,
        baseFileName: String,
        legacyBaseFileNames: List<String>,
    ): CachedRemoteCoverFile? = legacyBaseFileNames
        .asSequence()
        .filterNot { legacyBaseFileName -> legacyBaseFileName == baseFileName }
        .mapNotNull { legacyBaseFileName ->
            coverStore.cachedCoverFile(
                storageDirectoryName = storage.storageDirectoryName,
                fileName = legacyBaseFileName,
                legacyDirectoryName = storage.legacyDirectoryName,
            )
        }
        .firstOrNull()
}

private const val MaxOriginalTransfers = 4
