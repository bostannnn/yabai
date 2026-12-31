package com.example.unifiedreader.feature.library

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.Drawable
import androidx.test.core.app.ApplicationProvider
import coil.Coil
import coil.ImageLoader
import coil.decode.DataSource
import coil.imageLoader
import coil.intercept.Interceptor
import coil.request.CachePolicy
import coil.request.ImageRequest
import coil.request.ImageResult
import coil.request.SuccessResult
import coil.size.Precision
import coil.size.Scale
import coil.size.Size
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@OptIn(ExperimentalCoroutinesApi::class)
class CoverPaletteSamplerTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val directory = File(context.cacheDir, "cover_palettes")
    private val requests = mutableListOf<ImageRequest>()
    private val bitmap = Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888)
    private var drawable: Drawable = BitmapDrawable(context.resources, bitmap)
    private lateinit var previous: ImageLoader
    private lateinit var loader: ImageLoader

    @Before
    fun installLoader() {
        Dispatchers.setMain(Dispatchers.Unconfined)
        previous = context.imageLoader
        loader = ImageLoader.Builder(context).components {
            add(object : Interceptor {
                override suspend fun intercept(chain: Interceptor.Chain): ImageResult {
                    requests += chain.request
                    return SuccessResult(drawable, chain.request, DataSource.DISK)
                }
            })
        }.build()
        Coil.setImageLoader(loader)
    }

    @After
    fun restoreLoader() {
        Coil.setImageLoader(previous)
        loader.shutdown()
        Dispatchers.resetMain()
    }

    @Test
    fun `a legacy SHA-1 filename supplies the palette without a decode`() = runBlocking {
        // A cache key only. The interceptor never fetches a URL.
        val url = "http://example.com"
        directory.mkdirs()
        File(directory, "89dce6a446a69d6b9bdc01ac75251e4c322bcdff").writeText("ff0000ff,ff00ff00,")
        val expected = AppCoverSwatches(Color.BLUE, Color.GREEN, null)
        assertNull(CoverPaletteSampler.inMemory(url))
        assertEquals(expected, CoverPaletteSampler.swatches(context, url))
        assertEquals(expected, CoverPaletteSampler.inMemory(url))
        assertEquals(0, requests.size)
    }

    @Test
    fun `a stored none blocks another decode`() = runBlocking {
        directory.mkdirs()
        File(directory, "a9993e364706816aba3e25717850c26c9cd0d89d").writeText("none")
        repeat(2) { assertNull(CoverPaletteSampler.swatches(context, "abc")) }
        assertEquals(0, requests.size)
    }

    @Test
    fun `a cold cover decodes once at the exact software size and repeats from memory`() = runBlocking {
        val url = "file:///red.cover"
        bitmap.eraseColor(Color.RED)
        val expected = AppCoverSwatches(Color.RED, Color.RED, Color.RED)
        val samples = mutableListOf<Int>()
        val fresh = CoverPaletteSampler.swatches(context, url) { pixelCount, _ ->
            assertNull(CoverPaletteSampler.inMemory(url))
            samples += pixelCount
        }
        assertEquals(listOf(1), samples)
        assertEquals(expected, fresh)
        assertEquals("ffff0000,ffff0000,ffff0000", directory.listFiles()!!.single().readText())
        assertEquals(expected, CoverPaletteSampler.inMemory(url))
        assertEquals(expected, CoverPaletteSampler.swatches(context, url))
        val request = requests.single()
        assertEquals(url, request.data)
        assertEquals(Size(60, 90), request.sizeResolver.size())
        assertEquals(Scale.FILL, request.scale)
        assertEquals(Precision.EXACT, request.precision)
        assertFalse(request.allowHardware)
        assertEquals(Bitmap.Config.ARGB_8888, request.bitmapConfig)
        assertEquals(CachePolicy.DISABLED, request.memoryCachePolicy)
    }

    @Test
    fun `transparent covers remember none while failed decodes retry`() = runBlocking {
        val url = "file:///clear.cover"
        bitmap.eraseColor(Color.TRANSPARENT)
        repeat(2) { assertNull(CoverPaletteSampler.swatches(context, url)) }
        assertEquals(1, requests.size)
        assertEquals("none", directory.listFiles()!!.single().readText())

        drawable = ColorDrawable(Color.RED)
        repeat(2) { assertNull(CoverPaletteSampler.swatches(context, "file:///broken.cover")) }
        assertEquals(3, requests.size)
        assertEquals(1, directory.listFiles()!!.size)
    }
}
