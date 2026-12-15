package com.ailem.soyagaci

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentProvider
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.database.Cursor
import android.database.MatrixCursor
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.CalendarContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private val kanal = "soyagaci/yerel"
    private var bekleyenDosya: MethodChannel.Result? = null
    private var bekleyenIzin: MethodChannel.Result? = null
    private var bekleyenKayit: MethodChannel.Result? = null
    private var kayitYolu: String? = null
    private val ana = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, kanal).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "dosyaOlustur" -> {
                        bekleyenDosya?.success(null)
                        bekleyenDosya = result
                        val i = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("ad") ?: "soyagaci.json")
                        }
                        startActivityForResult(i, 4101)
                    }
                    "dosyaAc" -> {
                        bekleyenDosya?.success(null)
                        bekleyenDosya = result
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                            )
                        }
                        startActivityForResult(i, 4102)
                    }
                    "oku" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        Thread {
                            try {
                                val metin = contentResolver.openInputStream(uri)?.use {
                                    String(it.readBytes(), Charsets.UTF_8)
                                }
                                ana.post { result.success(metin) }
                            } catch (e: Exception) {
                                ana.post { result.error("oku", "Dosya okunamadı: ${e.message}", null) }
                            }
                        }.start()
                    }
                    "yaz" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        val metin = call.argument<String>("metin") ?: ""
                        Thread {
                            try {
                                val akis = contentResolver.openOutputStream(uri, "wt")
                                    ?: throw Exception("dosya açılamadı")
                                akis.use { it.write(metin.toByteArray(Charsets.UTF_8)) }
                                ana.post { result.success(true) }
                            } catch (e: Exception) {
                                ana.post { result.error("yaz", "Dosyaya yazılamadı: ${e.message}", null) }
                            }
                        }.start()
                    }
                    "dosyaAdi" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        var ad: String? = null
                        try {
                            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                                if (c.moveToFirst()) ad = c.getString(0)
                            }
                        } catch (e: Exception) {
                        }
                        result.success(ad)
                    }
                    "izniBirak" -> {
                        try {
                            val uri = Uri.parse(call.argument<String>("uri"))
                            contentResolver.releasePersistableUriPermission(
                                uri,
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                            )
                        } catch (e: Exception) {
                        }
                        result.success(true)
                    }
                    "takvimIzni" -> {
                        if (takvimIzniVar()) {
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= 23) {
                            bekleyenIzin?.success(false)
                            bekleyenIzin = result
                            requestPermissions(
                                arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR),
                                4201
                            )
                        } else {
                            result.success(true)
                        }
                    }
                    "takvimler" -> {
                        if (!takvimIzniVar()) {
                            result.error("izin", "Takvim izni yok", null)
                        } else {
                            val liste = ArrayList<HashMap<String, Any?>>()
                            val sutunlar = arrayOf(
                                CalendarContract.Calendars._ID,
                                CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
                                CalendarContract.Calendars.ACCOUNT_NAME,
                                CalendarContract.Calendars.ACCOUNT_TYPE,
                                CalendarContract.Calendars.CALENDAR_COLOR,
                                CalendarContract.Calendars.IS_PRIMARY,
                                CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
                                CalendarContract.Calendars.VISIBLE
                            )
                            try {
                                contentResolver.query(CalendarContract.Calendars.CONTENT_URI, sutunlar, null, null, null)?.use { c ->
                                    while (c.moveToNext()) {
                                        if (c.getInt(6) >= CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR && c.getInt(7) == 1) {
                                            liste.add(
                                                hashMapOf(
                                                    "id" to c.getLong(0),
                                                    "ad" to (c.getString(1) ?: ""),
                                                    "hesap" to (c.getString(2) ?: ""),
                                                    "tur" to (c.getString(3) ?: ""),
                                                    "renk" to c.getInt(4),
                                                    "birincil" to (c.getInt(5) == 1)
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (e: Exception) {
                            }
                            result.success(liste)
                        }
                    }
                    "takvimYaz" -> {
                        if (!takvimIzniVar()) {
                            result.error("izin", "Takvim izni yok", null)
                        } else {
                            val eskiId = call.argument<Number>("id")?.toLong()
                            val baslik = call.argument<String>("baslik") ?: ""
                            val aciklama = call.argument<String>("aciklama") ?: ""
                            val baslangic = call.argument<Number>("baslangic")?.toLong() ?: 0L
                            val kural = call.argument<String>("kural") ?: "FREQ=YEARLY"
                            val tercih = call.argument<Number>("takvim")?.toLong()
                            Thread {
                                try {
                                    val id = takvimYaz(eskiId, baslik, aciklama, baslangic, kural, tercih)
                                    ana.post { result.success(id) }
                                } catch (e: Exception) {
                                    ana.post { result.error("takvim", e.message, null) }
                                }
                            }.start()
                        }
                    }
                    "metinPaylas" -> {
                        val i = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, call.argument<String>("metin") ?: "")
                        }
                        startActivity(Intent.createChooser(i, null))
                        result.success(true)
                    }
                    "uygulamayiPaylas" -> {
                        val uri = Uri.parse("content://${ApkSaglayici.YETKI}/seher.apk")
                        val i = Intent(Intent.ACTION_SEND).apply {
                            type = ApkSaglayici.TUR
                            putExtra(Intent.EXTRA_STREAM, uri)
                            clipData = ClipData.newRawUri("seher.apk", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        val secici = Intent.createChooser(i, null).apply {
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(secici)
                        result.success(true)
                    }
                    "dosyaKaydet" -> {
                        // Hazırlanan dosyayı kullanıcının seçtiği yere (İndirilenler, Drive...) kaydeder.
                        bekleyenKayit?.success(false)
                        bekleyenKayit = result
                        kayitYolu = call.argument<String>("yol")
                        val i = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = call.argument<String>("tur") ?: "application/octet-stream"
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("ad") ?: "soyagaci")
                        }
                        startActivityForResult(i, 4103)
                    }
                    "dosyaPaylas" -> {
                        val uri = ApkSaglayici.paylasUri(File(call.argument<String>("yol")!!).name)
                        val i = Intent(Intent.ACTION_SEND).apply {
                            type = call.argument<String>("tur") ?: "application/octet-stream"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            clipData = ClipData.newRawUri("", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(i, null).apply { addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION) })
                        result.success(true)
                    }
                    "dosyaGoster" -> {
                        val uri = ApkSaglayici.paylasUri(File(call.argument<String>("yol")!!).name)
                        val i = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, call.argument<String>("tur") ?: "application/octet-stream")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        try {
                            startActivity(i)
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                    "driveAc" -> {
                        val i = packageManager.getLaunchIntentForPackage("com.google.android.apps.docs")
                        if (i != null) startActivity(i)
                        result.success(i != null)
                    }
                    "takvimSil" -> {
                        val id = call.argument<Number>("id")?.toLong()
                        try {
                            if (id != null && takvimIzniVar()) {
                                contentResolver.delete(
                                    ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, id), null, null
                                )
                            }
                        } catch (e: Exception) {
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("hata", e.message, null)
            }
        }
    }

    private fun takvimIzniVar(): Boolean {
        if (Build.VERSION.SDK_INT < 23) return true
        return checkSelfPermission(Manifest.permission.WRITE_CALENDAR) == PackageManager.PERMISSION_GRANTED &&
            checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED
    }

    private fun takvimSec(tercih: Long?): Long? {
        if (tercih != null) {
            try {
                contentResolver.query(
                    CalendarContract.Calendars.CONTENT_URI,
                    arrayOf(CalendarContract.Calendars._ID),
                    CalendarContract.Calendars._ID + " = ?",
                    arrayOf(tercih.toString()),
                    null
                )?.use { c -> if (c.moveToFirst()) return tercih }
            } catch (e: Exception) {
            }
        }
        val sutunlar = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.IS_PRIMARY,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.VISIBLE
        )
        var yedek: Long? = null
        contentResolver.query(CalendarContract.Calendars.CONTENT_URI, sutunlar, null, null, null)?.use { c ->
            while (c.moveToNext()) {
                val id = c.getLong(0)
                val birincil = c.getInt(1)
                val erisim = c.getInt(2)
                val gorunur = c.getInt(3)
                if (erisim >= CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR && gorunur == 1) {
                    if (birincil == 1) return id
                    if (yedek == null) yedek = id
                }
            }
        }
        return yedek
    }

    private fun takvimYaz(eskiId: Long?, baslik: String, aciklama: String, baslangic: Long, kural: String, tercih: Long?): Long {
        val degerler = ContentValues().apply {
            put(CalendarContract.Events.TITLE, baslik)
            put(CalendarContract.Events.DESCRIPTION, aciklama)
            put(CalendarContract.Events.DTSTART, baslangic)
            put(CalendarContract.Events.DURATION, "PT15M")
            put(CalendarContract.Events.RRULE, kural)
            put(CalendarContract.Events.EVENT_TIMEZONE, TimeZone.getDefault().id)
            put(CalendarContract.Events.HAS_ALARM, 1)
        }
        if (eskiId != null) {
            val n = contentResolver.update(
                ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eskiId), degerler, null, null
            )
            if (n > 0) return eskiId
        }
        val takvim = takvimSec(tercih) ?: throw Exception("Yazılabilir takvim bulunamadı")
        degerler.put(CalendarContract.Events.CALENDAR_ID, takvim)
        val uri = contentResolver.insert(CalendarContract.Events.CONTENT_URI, degerler)
            ?: throw Exception("Etkinlik eklenemedi")
        val id = ContentUris.parseId(uri)
        val hatirlatici = ContentValues().apply {
            put(CalendarContract.Reminders.EVENT_ID, id)
            put(CalendarContract.Reminders.MINUTES, 0)
            put(CalendarContract.Reminders.METHOD, CalendarContract.Reminders.METHOD_ALERT)
        }
        contentResolver.insert(CalendarContract.Reminders.CONTENT_URI, hatirlatici)
        return id
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 4103) {
            val r = bekleyenKayit
            val yol = kayitYolu
            bekleyenKayit = null
            kayitYolu = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null || yol == null) {
                r?.success(false)
                return
            }
            Thread {
                val tamam = try {
                    contentResolver.openOutputStream(uri, "w")!!.use { cikis ->
                        File(yol).inputStream().use { it.copyTo(cikis) }
                    }
                    true
                } catch (e: Exception) {
                    false
                }
                ana.post { r?.success(tamam) }
            }.start()
            return
        }
        if (requestCode != 4101 && requestCode != 4102) return
        val r = bekleyenDosya
        bekleyenDosya = null
        val uri = data?.data
        if (resultCode == Activity.RESULT_OK && uri != null) {
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
            } catch (e: Exception) {
                try {
                    contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                } catch (e2: Exception) {
                }
            }
            r?.success(uri.toString())
        } else {
            r?.success(null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4201) {
            val r = bekleyenIzin
            bekleyenIzin = null
            r?.success(grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED })
        }
    }
}

/**
 * Salt okunur, dışa kapalı sağlayıcı: uygulamanın kendi kurulum dosyasını (APK) ve
 * dışa aktarılan soy ağacı dosyalarını (önbellekteki "paylas" klasörü) başka uygulamalara verir.
 */
class ApkSaglayici : ContentProvider() {
    companion object {
        const val YETKI = "com.ailem.soyagaci.apk"
        const val TUR = "application/vnd.android.package-archive"
        fun paylasUri(ad: String): Uri = Uri.parse("content://$YETKI/paylas/" + Uri.encode(ad))
    }

    private fun apk(): File = File(context!!.applicationInfo.sourceDir)

    /** Paylaşılan dosya; klasör dışına çıkmaya izin vermez. Değilse null. */
    private fun paylasilan(uri: Uri): File? {
        val p = uri.pathSegments
        if (p.size != 2 || p[0] != "paylas") return null
        val kok = File(context!!.cacheDir, "paylas").canonicalFile
        val f = File(kok, p[1]).canonicalFile
        if (f.parentFile != kok || !f.isFile) throw FileNotFoundException(uri.toString())
        return f
    }

    private fun dosya(uri: Uri): File = paylasilan(uri) ?: apk()

    override fun onCreate(): Boolean = true

    override fun getType(uri: Uri): String {
        val f = paylasilan(uri) ?: return TUR
        return when (f.extension.lowercase()) {
            "png" -> "image/png"
            "pdf" -> "application/pdf"
            else -> "application/octet-stream"
        }
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor =
        ParcelFileDescriptor.open(dosya(uri), ParcelFileDescriptor.MODE_READ_ONLY)

    override fun query(
        uri: Uri,
        projection: Array<String>?,
        selection: String?,
        selectionArgs: Array<String>?,
        sortOrder: String?
    ): Cursor {
        val sutunlar = projection ?: arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        val c = MatrixCursor(sutunlar)
        val f = dosya(uri)
        val ad = if (f == apk()) "seher.apk" else f.name
        val satir = Array<Any?>(sutunlar.size) { i ->
            when (sutunlar[i]) {
                OpenableColumns.DISPLAY_NAME -> ad
                OpenableColumns.SIZE -> f.length()
                else -> null
            }
        }
        c.addRow(satir)
        return c
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<String>?): Int = 0

    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<String>?): Int = 0
}
