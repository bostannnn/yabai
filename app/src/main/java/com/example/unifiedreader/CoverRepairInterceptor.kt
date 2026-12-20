package com.example.unifiedreader

import android.net.Uri
import androidx.core.net.toUri
import coil.intercept.Interceptor
import coil.request.ErrorResult
import coil.request.ImageResult
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.library.covers.ThumbnailRepair
import java.io.File
import javax.inject.Inject

/** Keep successful Coil requests on the normal memory/disk path. Retry a failed local thumbnail once. */
class CoverRepairInterceptor @Inject constructor(
    private val repair: ThumbnailRepair,
) : Interceptor {
    override suspend fun intercept(chain: Interceptor.Chain): ImageResult {
        val request = chain.request
        val result = chain.proceed(request)
        if (result !is ErrorResult) return result
        val file = localFile(request.data)
        val repaired = file != null && runSuspendCatching { repair.recover(file) }.getOrDefault(false)
        return if (repaired) chain.proceed(request) else result
    }

    private fun localFile(data: Any): File? {
        val uri = when (data) {
            is String -> data.toUri()
            is Uri -> data
            else -> return null
        }
        return uri.takeIf { it.scheme == "file" && it.authority.isNullOrEmpty() }?.path?.let(::File)
    }
}
