package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.sha256
import com.example.unifiedreader.core.model.toLowerHex
import java.net.URI

fun String.toSafeFileSegment(): String = replace(Regex("[^A-Za-z0-9._-]"), "_")

internal fun String.toStableCacheHashSegment(): String = toByteArray(Charsets.UTF_8).sha256().copyOf(8).toLowerHex()

fun ReadableItem.coverIdentityFileSegment(): String? = coverIdentityFileSegment(coverUrl)

internal fun ReadableItem.coverIdentityFileSegment(
    coverUrl: String?,
): String? = coverUrl
    ?.takeIf(String::isNotBlank)
    ?.toCoverCacheIdentity()
    ?.toStableCacheHashSegment()
    ?.let { hash -> "cover-$hash" }

internal fun ReadableItem.alternateAddressCoverCacheFileNames(
    extension: String,
    session: StoredSourceSession?,
    cacheFileName: ReadableItem.(extension: String, coverUrl: String?) -> String,
): List<String> {
    val originalCoverUrl = coverUrl?.takeIf(String::isNotBlank) ?: return emptyList()
    val sourceSession = session?.takeIf { it.sourceType == sourceType } ?: return emptyList()
    val baseFileName = cacheFileName(extension, originalCoverUrl)
    return sourceSession.baseUrlCandidates()
        .asSequence()
        .mapNotNull { baseUrl ->
            rewriteRemoteAssetUrlForServerAddress(
                url = originalCoverUrl,
                session = sourceSession,
                targetBaseUrl = baseUrl,
            )
        }
        .filter { candidateCoverUrl -> candidateCoverUrl != originalCoverUrl }
        .map { candidateCoverUrl -> cacheFileName(extension, candidateCoverUrl) }
        .filter { fileName -> fileName != baseFileName }
        .distinct()
        .toList()
}

private fun String.toCoverCacheIdentity(): String = runCatching {
    val uri = URI(this)
    val filteredQuery = uri.query
        ?.split("&")
        ?.filterNot { queryPart ->
            queryPart.substringBefore("=").equals("apiKey", ignoreCase = true)
        }
        ?.joinToString("&")
        ?.takeIf(String::isNotBlank)
    URI(
        uri.scheme,
        uri.userInfo,
        uri.host,
        uri.port,
        uri.path,
        filteredQuery,
        uri.fragment,
    ).toString()
}.getOrDefault(this)

/**
 * The cache file name of a server item's [extension] file: the item's id, its [fileKey] (Kavita and Stump use the
 * file type, Grimmory the file id) and the cover's identity, so a changed cover gets a new file.
 */
fun ReadableItem.remoteCacheFileName(
    extension: String,
    coverUrl: String? = this.coverUrl,
    fileKey: String? = remoteFileType,
): String = listOfNotNull(
    id.toSafeFileSegment(),
    fileKey?.toSafeFileSegment(),
    coverIdentityFileSegment(coverUrl),
).joinToString(separator = "-").plus(".$extension")

/** Older names of [remoteCacheFileName]: the same file saved from the other address, or before covers had an identity. */
fun ReadableItem.remoteLegacyCacheFileNames(
    extension: String,
    session: StoredSourceSession? = null,
    fileKey: String? = remoteFileType,
): List<String> {
    val alternateAddressFileNames = alternateAddressCoverCacheFileNames(
        extension = extension,
        session = session,
        cacheFileName = { fileExtension, coverUrl -> remoteCacheFileName(fileExtension, coverUrl, fileKey) },
    )
    if (coverIdentityFileSegment() != null) return alternateAddressFileNames
    return alternateAddressFileNames + listOf(
        listOfNotNull(id.toSafeFileSegment(), fileKey?.toSafeFileSegment()).joinToString(separator = "-").plus(".$extension"),
    )
}
