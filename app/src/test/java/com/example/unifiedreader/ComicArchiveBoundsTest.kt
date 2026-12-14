package com.example.unifiedreader

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.feature.reader.comics.ComicPageImageSource
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadPriority
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadResult
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewOptions
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewResult
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.OutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.CRC32
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ComicArchiveBoundsTest {
    @get:Rule val folder = TemporaryFolder()
    private val context = ApplicationProvider.getApplicationContext<Context>()

    @Test
    fun `large compressed XML bypasses heap byte reads`() = runBlocking {
        val archive = folder.newFile("metadata.cbz")
        ZipOutputStream(archive.outputStream()).use { zip ->
            zip.putNextEntry(ZipEntry("ComicInfo.xml"))
            val chunk = ByteArray(8192)
            repeat(1024) { zip.write(chunk) }
        }
        assertNull(ZipComicArchiveCodec.readEntryBytes(context, Uri.fromFile(archive), "ComicInfo.xml"))
    }

    @Test
    fun `large CBZ and CBR pages retain original bounds and sampled images without a full byte array`() = runBlocking {
        val png = ByteArrayOutputStream().use { out ->
            Bitmap.createBitmap(8192, 32, Bitmap.Config.ARGB_8888).compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        }
        // Padding after the PNG end marker expands to 8 MiB from a single reusable 8 KiB chunk.
        val chunk = ByteArray(8192)
        val length = png.size + 1024 * chunk.size
        val crc = CRC32().apply { update(png); repeat(1024) { update(chunk) } }
        fun writePage(output: OutputStream) {
            output.write(png)
            repeat(1024) { output.write(chunk) }
        }
        val zip = folder.newFile("pages.cbz")
        ZipOutputStream(zip.outputStream()).use {
            it.putNextEntry(ZipEntry("page.png"))
            writePage(it)
        }
        val rar = folder.newFile("pages.cbr")
        rar.outputStream().buffered().use {
            it.writeStoredRarHeader("page.png", length, crc.value.toInt())
            writePage(it)
        }

        for ((archive, codec) in listOf(zip to ZipComicArchiveCodec, rar to RarComicArchiveCodec(context))) {
            val uri = Uri.fromFile(archive)
            var temporary: File? = null
            val result = codec.readEntry(context, uri, "page.png", ComicEntryReader(
                bytes = { error("unexpected byte array of ${it.size}") },
                file = { file ->
                    temporary = file
                    val source = ComicPageImageSource(file)
                    listOf(
                        file.length().toInt(),
                        source.metadata?.width,
                        source.image()?.image?.width,
                        source.preview(ComicPagePreviewOptions())?.image?.width,
                    )
                },
            ))
            assertEquals(archive.name, listOf(length, 8192, 4096, 128), result)
            assertFalse(checkNotNull(temporary).exists())
            val cover = codec.readEntryBytes(context, uri, "page.png")
            assertNotNull(cover)
            assertTrue(checkNotNull(cover).size < ComicEntryHeapLimit)
            assertEquals(4096, codec.decodePageImage(context, uri, "page.png")?.width)
            val record = LocalDocumentRecord("test", uri.toString(), archive.name, "Test", codec.format, 1, listOf("page.png"))
            val item = recordToReadableItem(record)
            val loader = LocalComicPageLoader(context, listOf(codec), this)
            assertEquals(8192, loader.loadPageMetadata(item, record, "page.png")?.width)
            val image = loader.loadPageImage(item, record, "page.png", ComicPageLoadPriority.Visible)
            assertEquals(4096, (image as ComicPageLoadResult.Success).image.width)
            val preview = loader.loadPagePreview(item, record, "page.png", ComicPagePreviewOptions())
            assertTrue(preview is ComicPagePreviewResult.Success)
            assertTrue(context.cacheDir.listFiles().orEmpty().none { it.name.startsWith("comic-page-") })
        }
    }
}

// Single stored RAR4 member, so the test exercises junrar without a binary fixture or an external tool.
private fun OutputStream.writeStoredRarHeader(name: String, size: Int, checksum: Int) {
    fun header(type: Int, flags: Int, length: Int, fields: ByteBuffer.() -> Unit) {
        val buffer = ByteBuffer.allocate(length).order(ByteOrder.LITTLE_ENDIAN)
        buffer.position(2)
        buffer.put(type.toByte()).putShort(flags.toShort()).putShort(length.toShort())
        buffer.fields()
        val crc = CRC32().apply { update(buffer.array(), 2, length - 2) }
        buffer.putShort(0, crc.value.toShort())
        write(buffer.array())
    }
    write(byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1a, 0x07, 0))
    header(0x73, 0, 13) {}
    header(0x74, 0x8000, 32 + name.length) {
        putInt(size).putInt(size).put(2).putInt(checksum).putInt(0)
        put(20).put(0x30).putShort(name.length.toShort()).putInt(0x20).put(name.toByteArray())
    }
}
