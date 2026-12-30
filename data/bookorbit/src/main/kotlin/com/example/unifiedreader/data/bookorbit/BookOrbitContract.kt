package com.example.unifiedreader.data.bookorbit

import io.ktor.http.HttpStatusCode
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException

data class BookOrbitVersion(val major: Int, val minor: Int, val patch: Int) : Comparable<BookOrbitVersion> {
    override fun compareTo(other: BookOrbitVersion): Int =
        compareValuesBy(this, other, BookOrbitVersion::major, BookOrbitVersion::minor, BookOrbitVersion::patch)

    companion object {
        private val pattern = Regex("""v?([0-9]+)\.([0-9]+)\.([0-9]+)""")

        fun parse(version: String?): BookOrbitVersion? {
            val match = pattern.matchEntire(version.orEmpty().trim()) ?: return null
            val (major, minor, patch) = match.destructured.toList().map(String::toIntOrNull)
            return if (major != null && minor != null && patch != null) BookOrbitVersion(major, minor, patch) else null
        }
    }
}

data class BookOrbitServerInfo(
    val version: String? = null,
    val instanceId: String? = null,
    val features: List<String> = emptyList(),
) {
    val parsedVersion = BookOrbitVersion.parse(version)
    fun hasFeature(name: String): Boolean = name in features
}

data class BookOrbitUser(
    val id: Long? = null,
    val authenticationMethod: String? = null,
    val permissions: List<String> = emptyList(),
    val isSuperuser: Boolean = false,
) {
    val canDownload: Boolean get() = isSuperuser || "library_download" in permissions
}

object BookOrbitContract {
    const val OLDEST_TESTED_VERSION = "3.14.0"
    const val TESTED_VERSION = "3.14.0"
    private val tested = checkNotNull(BookOrbitVersion.parse(TESTED_VERSION))

    /** Call only for failures from known API routes. A new version alone is safe. */
    fun shouldHoldQueue(failure: Throwable, server: BookOrbitServerInfo): Boolean {
        val version = server.parsedVersion ?: return false
        return version > tested && when (failure) {
            is SerializationException -> true
            is BookOrbitApiException -> failure.statusCode == HttpStatusCode.BadRequest.value ||
                failure.statusCode == HttpStatusCode.NotFound.value
            else -> false
        }
    }
}

@Serializable
internal data class ServerInfoDto(
    val version: String? = null,
    val instanceId: String? = null,
    val features: List<String>? = null,
)

internal fun ServerInfoDto.toDomain() = BookOrbitServerInfo(version, instanceId, features.orEmpty())

@Serializable
internal data class UserDto(
    val id: Long? = null,
    val authenticationMethod: String? = null,
    val permissions: List<String>? = null,
    val isSuperuser: Boolean? = null,
)

internal fun UserDto.toDomain() = BookOrbitUser(id, authenticationMethod, permissions.orEmpty(), isSuperuser == true)
