package com.example.unifiedreader

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.test.core.app.ApplicationProvider
import coil.ImageLoader
import coil.request.ErrorResult
import coil.request.ImageRequest
import coil.request.SuccessResult
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.feature.library.covers.KAVITA_COVER_DIRECTORY_NAME
import com.example.unifiedreader.feature.library.covers.LibraryCoverThumbnailGenerator
import com.example.unifiedreader.feature.library.covers.LibraryCoverVariant
import com.example.unifiedreader.feature.library.covers.PersistentRemoteCoverStore
import com.example.unifiedreader.feature.library.covers.ThumbnailRepair
import com.example.unifiedreader.feature.library.covers.thumbnailDirectoryName
import com.example.unifiedreader.feature.library.covers.thumbnailFileName
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@OptIn(ExperimentalCoroutinesApi::class)
class CoverRepairInterceptorTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val store = PersistentRemoteCoverStore(context)
    private val dispatchers = AppDispatchers()
    private val repair = ThumbnailRepair(context, store, LibraryCoverThumbnailGenerator(dispatchers), dispatchers)
    private val storage = KAVITA_COVER_DIRECTORY_NAME
    private val variant = LibraryCoverVariant.Grid
    private val directory = thumbnailDirectoryName(storage, variant)
    private val original = store.persistentCoverFile(storage, "book.cover")
    private val thumbnail = store.thumbnailCoverFile(directory, thumbnailFileName(original.name, variant))

    @Test(timeout = 30000)
    fun `Coil repairs an unreadable thumbnail and returns the image in the same request`() = runBlocking {
        original.writeBitmap(48, 72)
        thumbnail.writeText("damaged")
        store.warmStorageDirectoryIndex(directory)
        Dispatchers.setMain(Dispatchers.Unconfined)
        val loader = ImageLoader.Builder(context)
            .components { add(CoverRepairInterceptor(repair)) }
            .build()
        try {
            val request = ImageRequest.Builder(context).data(Uri.fromFile(thumbnail).toString())
                .size(48, 72).allowHardware(false).build()
            val result = loader.execute(request)
            if (result is ErrorResult) throw result.throwable
            assertTrue(result is SuccessResult)
            assertEquals(48, BitmapFactory.decodeFile(thumbnail.path).width)
            assertEquals(thumbnail, store.cachedThumbnailFile(directory, thumbnail.name))
            assertTrue(loader.execute(request) is SuccessResult)
        } finally {
            loader.shutdown()
            Dispatchers.resetMain()
        }
    }

    @Test
    fun `concurrent repairs reuse the winner and leave a newer valid file untouched`() = runBlocking {
        original.writeBitmap(30, 40)
        thumbnail.writeText("bad")
        val results = List(6) { async(Dispatchers.IO) { repair.recover(thumbnail) } }.awaitAll()
        assertTrue(results.all { it })
        assertEquals(30, BitmapFactory.decodeFile(thumbnail.path).width)
        thumbnail.writeBitmap(80, 90)
        val newer = thumbnail.readBytes()
        assertTrue(repair.recover(thumbnail))
        assertArrayEquals(newer, thumbnail.readBytes())
        assertEquals(listOf(thumbnail), thumbnail.parentFile!!.listFiles()!!.toList())
    }

    @Test
    fun `missing originals and unrelated files are left alone and reset never recreates a file`() = runBlocking {
        thumbnail.writeText("broken")
        assertFalse(repair.recover(thumbnail))
        original.writeText("broken original")
        assertFalse(repair.recover(thumbnail))
        assertEquals("broken", thumbnail.readText())
        original.writeBitmap(30, 40)
        val other = File(context.cacheDir, "${directory}/${thumbnail.name}")
        other.parentFile!!.mkdirs()
        other.writeText("unrelated")
        assertFalse(repair.recover(other))
        assertEquals("unrelated", other.readText())
        store.clearStorageDirectory(storage, additionalStorageDirectories = listOf(directory))
        assertFalse(repair.recover(thumbnail))
        assertFalse(thumbnail.exists())
    }

    private fun File.writeBitmap(width: Int, height: Int) {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        outputStream().use { assertTrue(bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)) }
        bitmap.recycle()
    }
}
