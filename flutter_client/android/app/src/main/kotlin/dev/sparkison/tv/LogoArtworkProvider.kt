package dev.sparkison.tv

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

/**
 * Channel logos for Android Auto's lists. Those draw every icon as a square
 * and stretch whatever they're given to fill it, which squashed wide logos;
 * they also want artwork from a `content://` URI rather than the web. This
 * serves each logo centred on a transparent square, downloaded once and
 * cached.
 *
 * Only logos [CarMediaService] has listed are served, by an opaque key, so
 * other apps can't use this to fetch arbitrary URLs. The key map lives in
 * memory: after a restart the car asks for its lists again and gets fresh
 * keys.
 *
 * Also serves the Android TV home screen's channel cards (`cards/<key>.png`,
 * see [HomeScreenRows]): those are drawn ahead of time, since the launcher
 * reads them whenever it likes, the app running or not, so only a card
 * already on disk is served.
 */
class LogoArtworkProvider : ContentProvider() {
    override fun onCreate(): Boolean = true

    override fun getType(uri: Uri): String = "image/png"

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        val context = context ?: throw FileNotFoundException(uri.toString())
        val key = uri.lastPathSegment?.removeSuffix(".png") ?: throw FileNotFoundException(uri.toString())
        if (uri.pathSegments.firstOrNull() == CARDS_PATH) {
            val card = cardFile(context, key)
            if (!card.exists()) throw FileNotFoundException(uri.toString())
            return ParcelFileDescriptor.open(card, ParcelFileDescriptor.MODE_READ_ONLY)
        }
        val url = logoUrls[key] ?: throw FileNotFoundException(uri.toString())
        val file = File(File(context.cacheDir, CACHE_DIR).apply { mkdirs() }, "$key.png")
        if (!file.exists()) {
            // Called on a binder thread, so the download can block.
            val logo = download(url) ?: throw FileNotFoundException(uri.toString())
            val square = squareLogo(logo)
            val temp = File(file.parentFile, "$key.tmp")
            temp.outputStream().use { square.compress(Bitmap.CompressFormat.PNG, 100, it) }
            if (!temp.renameTo(file)) temp.delete()
        }
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor? = null

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0

    companion object {
        private const val TAG = "LogoArtworkProvider"
        private const val CACHE_DIR = "car_logos"
        private const val CARDS_PATH = "cards"
        private const val CARDS_DIR = "home_screen_cards"
        private const val CARD_FAILURES_DIR = "home_screen_card_failures"
        private const val CARD_WIDTH = 640
        private const val CARD_HEIGHT = 360
        private const val CARD_BACKGROUND = 0xFF15171C.toInt()
        private const val SIZE = 256
        private const val TIMEOUT_MS = 10_000

        // Logos are small; anything past this is the wrong URL, and reading
        // it whole would spike memory.
        private const val MAX_IMAGE_BYTES = 5 * 1024 * 1024

        // A card is drawn again after this, in case a provider replaced the
        // logo behind the same URL (or a game card is missing a team).
        private val CARD_MAX_AGE_MS = TimeUnit.DAYS.toMillis(7)

        // A card none of whose logos could be fetched isn't tried again
        // before this, so a dead URL doesn't hold up every refresh.
        private val CARD_RETRY_MS = TimeUnit.HOURS.toMillis(6)

        // Keeps the logo clear of the rounded corners the car draws.
        private const val INSET_FRACTION = 0.1f

        private val logoUrls = ConcurrentHashMap<String, String>()

        internal fun download(url: String): Bitmap? {
            return try {
                val connection = URL(url).openConnection() as HttpURLConnection
                connection.connectTimeout = TIMEOUT_MS
                connection.readTimeout = TIMEOUT_MS
                connection.instanceFollowRedirects = true
                try {
                    if (connection.responseCode >= 400) return null
                    if (connection.contentLengthLong > MAX_IMAGE_BYTES) {
                        Log.w(TAG, "Logo skipped: ${connection.contentLengthLong} bytes")
                        return null
                    }
                    val bytes = connection.inputStream.use { readCapped(it) } ?: run {
                        Log.w(TAG, "Logo skipped: over $MAX_IMAGE_BYTES bytes")
                        return null
                    }
                    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                    var sample = 1
                    while (bounds.outWidth / (sample * 2) >= SIZE && bounds.outHeight / (sample * 2) >= SIZE) {
                        sample *= 2
                    }
                    BitmapFactory.decodeByteArray(
                        bytes,
                        0,
                        bytes.size,
                        BitmapFactory.Options().apply { inSampleSize = sample },
                    )
                } finally {
                    connection.disconnect()
                }
            } catch (error: IOException) {
                Log.w(TAG, "Logo download failed", error)
                null
            } catch (error: IllegalArgumentException) {
                Log.w(TAG, "Bad logo URL", error)
                null
            }
        }

        /** [input] whole, or null once it passes [MAX_IMAGE_BYTES]. */
        private fun readCapped(input: InputStream): ByteArray? {
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(8 * 1024)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) return out.toByteArray()
                if (out.size() + read > MAX_IMAGE_BYTES) return null
                out.write(buffer, 0, read)
            }
        }

        /** The square version of the logo at [url], served by this provider. */
        fun uriFor(context: Context, url: String): Uri {
            val key = keyFor(url)
            logoUrls[key] = url
            return Uri.Builder()
                .scheme("content")
                .authority("${context.packageName}.logos")
                .appendPath("$key.png")
                .build()
        }

        internal fun squareLogo(logo: Bitmap): Bitmap {
            val square = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888)
            if (logo.width <= 0 || logo.height <= 0) return square
            val box = SIZE * (1 - 2 * INSET_FRACTION)
            val scale = minOf(box / logo.width, box / logo.height)
            val width = logo.width * scale
            val height = logo.height * scale
            val left = (SIZE - width) / 2f
            val top = (SIZE - height) / 2f
            Canvas(square).drawBitmap(
                logo,
                null,
                RectF(left, top, left + width, top + height),
                Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG),
            )
            return square
        }

        /** Where the home screen card [key] is drawn ([writeCard]). */
        internal fun cardFile(context: Context, key: String): File =
            File(File(context.filesDir, CARDS_DIR).apply { mkdirs() }, "$key.png")

        private fun failureFile(context: Context, key: String): File =
            File(File(context.cacheDir, CARD_FAILURES_DIR).apply { mkdirs() }, key)

        /**
         * The `content://` URI the launcher reads card [key] from. [version]
         * (when it was drawn) only changes the URI, so a redrawn card is a
         * changed card and the launcher reads it again; [openFile] ignores it.
         */
        internal fun cardUri(context: Context, key: String, version: Long): Uri = Uri.Builder()
            .scheme("content")
            .authority("${context.packageName}.logos")
            .appendPath(CARDS_PATH)
            .appendPath("$key.png")
            .appendQueryParameter("v", version.toString())
            .build()

        /**
         * Draws [urls] (a channel's logo, or a game's two teams) side by side
         * on a dark 16:9 card, once: home screen cards are landscape and
         * cropped to fill, which cut wide and square logos apart. Drawn
         * again once [CARD_MAX_AGE_MS] old, keeping the old one if that
         * fails. The card's version for [cardUri], or null when there's no
         * card (no logo could be fetched, lately).
         */
        internal fun writeCard(context: Context, key: String, urls: List<String>): Long? {
            val file = cardFile(context, key)
            val now = System.currentTimeMillis()
            val existing = file.lastModified().takeIf { it > 0L }
            if (existing != null && now - existing < CARD_MAX_AGE_MS) return existing
            val failure = failureFile(context, key)
            if (failure.exists() && now - failure.lastModified() < CARD_RETRY_MS) return existing
            val logos = urls.mapNotNull { download(it) }.filter { it.width > 0 && it.height > 0 }
            if (logos.isEmpty()) {
                // Empty marker; its time is when this last failed.
                failure.writeBytes(ByteArray(0))
                return existing
            }
            failure.delete()
            val card = Bitmap.createBitmap(CARD_WIDTH, CARD_HEIGHT, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(card)
            canvas.drawColor(CARD_BACKGROUND)
            val paint = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
            val slotWidth = CARD_WIDTH * 0.8f / logos.size
            val boxWidth = slotWidth * (if (logos.size == 1) 0.75f else 0.8f)
            val boxHeight = CARD_HEIGHT * 0.6f
            logos.forEachIndexed { index, logo ->
                val scale = minOf(boxWidth / logo.width, boxHeight / logo.height)
                val width = logo.width * scale
                val height = logo.height * scale
                val centreX = CARD_WIDTH * 0.1f + slotWidth * (index + 0.5f)
                val left = centreX - width / 2f
                val top = (CARD_HEIGHT - height) / 2f
                canvas.drawBitmap(logo, null, RectF(left, top, left + width, top + height), paint)
            }
            logos.forEach(Bitmap::recycle)
            val temp = File(file.parentFile, "$key.tmp")
            temp.outputStream().use { card.compress(Bitmap.CompressFormat.PNG, 100, it) }
            card.recycle()
            if (!temp.renameTo(file)) temp.delete()
            return file.lastModified().takeIf { it > 0L }
        }

        /**
         * Removes the drawn cards whose keys aren't in [keep], and failure
         * markers that no longer hold anything back.
         */
        internal fun pruneCards(context: Context, keep: Set<String>) {
            File(context.filesDir, CARDS_DIR).listFiles()?.forEach { file ->
                if (file.name.removeSuffix(".png") !in keep) file.delete()
            }
            val now = System.currentTimeMillis()
            File(context.cacheDir, CARD_FAILURES_DIR).listFiles()?.forEach { file ->
                if (file.name !in keep && now - file.lastModified() >= CARD_RETRY_MS) file.delete()
            }
        }

        /** A stable opaque key for [url]. */
        internal fun keyFor(url: String): String = MessageDigest.getInstance("SHA-256")
            .digest(url.toByteArray())
            .joinToString("") { "%02x".format(it) }
            .take(32)
    }
}
