package com.liuzq2002.adguard_home_manager

import android.app.LocaleManager
import android.content.ComponentName
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.LocaleList
import android.service.quicksettings.TileService
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.Activity
import android.app.WallpaperManager
import android.content.Intent
import android.graphics.drawable.BitmapDrawable
import java.io.File
import java.io.FileOutputStream
import java.io.ByteArrayOutputStream

class MainActivity: FlutterActivity() {
    private val channelName = "com.jgeek00.adguard_home_manager/locale"
    private val localNetworkChannelName = "com.jgeek00.adguard_home_manager/local_network"
    private val wallpaperChannelName = "com.jgeek00.adguard_home_manager/wallpaper"
    private val pickImageRequestCode = 0x5101
    private var pendingPickResult: MethodChannel.Result? = null
    private val installedAppsChannelName = "com.jgeek00.adguard_home_manager/installed_apps"

    // String literal on purpose: the constant only exists in API 37 SDK and
    // the project compiles with 36.
    private val localNetworkPermission = "android.permission.ACCESS_LOCAL_NETWORK"
    private val localNetworkRequestCode = 0x4C4E
    private var localNetworkResult: MethodChannel.Result? = null

    @Volatile
    private var cachedInstalledApps: List<Map<String, Any?>>? = null
    @Volatile
    private var cachedInstalledAppsIncludeSystem: Boolean = false
    @Volatile
    private var cachedInstalledAppsTimestamp: Long = 0L

    override fun onStart() {
        super.onStart()
        TileService.requestListeningState(
            this,
            ComponentName(this, AdGuardTileService::class.java)
        )
    }

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ) {
        if (requestCode == pickImageRequestCode) {
            val pending = pendingPickResult
            pendingPickResult = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null || pending == null) {
                pending?.success(null)
                return
            }
            Thread {
                try {
                    val input = contentResolver.openInputStream(uri)
                        ?: throw IllegalStateException("open stream failed")
                    val target = File(cacheDir, "custom_wallpaper.jpg")
                    FileOutputStream(target).use { output ->
                        input.copyTo(output, 8 * 1024)
                    }
                    input.close()
                    runOnUiThread { pending.success(target.absolutePath) }
                } catch (t: Throwable) {
                    runOnUiThread { pending.error("PICK_FAILED", t.message, null) }
                }
            }.start()
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getApplicationLocale" -> result.success(getApplicationLocale())
                "setApplicationLocale" -> {
                    setApplicationLocale(call.argument<String>("tag"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            localNetworkChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isGranted" -> result.success(isLocalNetworkGranted())
                "request" -> requestLocalNetworkPermission(result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            wallpaperChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSystemWallpaper" -> Thread {
                    val out = File(cacheDir, "system_wallpaper.png")
                    var ok = false
                    try {
                        val wm = WallpaperManager.getInstance(applicationContext)
                        val drawable = wm.drawable
                            ?: throw IllegalStateException("no wallpaper")
                        val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                            drawable.bitmap
                        } else {
                            val w = drawable.intrinsicWidth.coerceAtLeast(1)
                            val h = drawable.intrinsicHeight.coerceAtLeast(1)
                            val created = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                            val canvas = Canvas(created)
                            drawable.setBounds(0, 0, w, h)
                            drawable.draw(canvas)
                            created
                        }
                        FileOutputStream(out).use {
                            bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 92, it)
                        }
                        ok = out.length() > 1024
                    } catch (t: Throwable) {
                        ok = false
                    }

                    // WallpaperManager 拿不到（MIUI/HyperOS 常见）就用 root 直接读系统壁纸文件
                    var finalPath = out.absolutePath
                    if (!ok) {
                        val rootPath = copySystemWallpaperWithRoot(out)
                        if (rootPath != null) {
                            ok = true
                            finalPath = rootPath
                        }
                    }

                    runOnUiThread {
                        if (ok) {
                            result.success(finalPath)
                        } else {
                            result.error(
                                "WALLPAPER_FAILED",
                                if (lastWallpaperError.isEmpty()) "root read failed"
                                else lastWallpaperError,
                                null,
                            )
                        }
                    }
                }.start()
                "pickImage" -> {
                    pendingPickResult?.success(null)
                    pendingPickResult = result
                    try {
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            type = "image/*"
                            addCategory(Intent.CATEGORY_OPENABLE)
                        }
                        startActivityForResult(
                            Intent.createChooser(intent, "选择壁纸"),
                            pickImageRequestCode,
                        )
                    } catch (t: Throwable) {
                        pendingPickResult = null
                        result.error("PICK_FAILED", t.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            installedAppsChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInstalledApps" -> {
                    val includeSystem = call.argument<Boolean>("includeSystem") ?: false
                    val forceRefresh = call.argument<Boolean>("forceRefresh") ?: false
                    val now = System.currentTimeMillis()
                    val cached = cachedInstalledApps
                    if (!forceRefresh &&
                        cached != null &&
                        cachedInstalledAppsIncludeSystem == includeSystem &&
                        now - cachedInstalledAppsTimestamp < 60_000L
                    ) {
                        result.success(cached)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val apps = queryInstalledApps(includeSystem)
                            cachedInstalledApps = apps
                            cachedInstalledAppsIncludeSystem = includeSystem
                            cachedInstalledAppsTimestamp = System.currentTimeMillis()
                            runOnUiThread { result.success(apps) }
                        } catch (t: Throwable) {
                            runOnUiThread {
                                result.error("QUERY_APPS_FAILED", t.message, null)
                            }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun queryInstalledApps(includeSystem: Boolean): List<Map<String, Any?>> {
        val pm = packageManager
        val installed = pm.getInstalledApplications(0)
        val selfPkg = applicationContext.packageName
        val list = ArrayList<Map<String, Any?>>(installed.size)
        for (app in installed) {
            val pkg = app.packageName ?: continue
            if (pkg == selfPkg) continue
            val isSystem = (app.flags and ApplicationInfo.FLAG_SYSTEM) != 0 &&
                (app.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0
            if (isSystem && !includeSystem) continue

            val label = try {
                pm.getApplicationLabel(app)?.toString()?.trim().takeUnless { it.isNullOrEmpty() } ?: pkg
            } catch (_: Throwable) {
                pkg
            }
            val iconBytes = try {
                drawableToPngBytes(pm.getApplicationIcon(app), 72)
            } catch (_: Throwable) {
                null
            }
            list.add(
                mapOf(
                    "package" to pkg,
                    "name" to label,
                    "uid" to app.uid,
                    "isSystem" to isSystem,
                    "icon" to iconBytes
                )
            )
        }
        return list
    }

    private fun drawableToPngBytes(drawable: Drawable, sizePx: Int): ByteArray? {
        val bitmap = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, sizePx, sizePx)
        drawable.draw(canvas)
        val stream = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 90, stream)
        bitmap.recycle()
        return stream.toByteArray()
    }

    /** Local Network Protection is only enforced on Android 16+, and the
        ACCESS_LOCAL_NETWORK runtime permission only exists on Android 17+ for
        apps targeting SDK 37. Below that, INTERNET implicitly covers the LAN. */
    private fun isLocalNetworkGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.BAKLAVA) return true
        return ContextCompat.checkSelfPermission(this, localNetworkPermission) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun requestLocalNetworkPermission(result: MethodChannel.Result) {
        if (isLocalNetworkGranted()) {
            result.success(true)
            return
        }
        localNetworkResult?.success(false)
        localNetworkResult = result
        ActivityCompat.requestPermissions(
            this, arrayOf(localNetworkPermission), localNetworkRequestCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == localNetworkRequestCode) {
            localNetworkResult?.success(
                grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
            )
            localNetworkResult = null
        }
    }

    private fun getApplicationLocale(): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return null

        val localeManager = getSystemService(LocaleManager::class.java) ?: return null
        val locales = localeManager.applicationLocales
        if (locales.isEmpty) return null
        return locales.get(0)?.toLanguageTag()
    }

    private fun setApplicationLocale(tag: String?) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return

        val localeManager = getSystemService(LocaleManager::class.java) ?: return
        localeManager.applicationLocales = if (tag.isNullOrEmpty()) {
            LocaleList.getEmptyLocaleList()
        } else {
            LocaleList.forLanguageTags(tag)
        }
    }

    /// 用 root 直接读取系统壁纸文件并转成 PNG。
    /// MIUI/HyperOS 上普通应用拿不到 WallpaperManager，但壁纸文件一直在。
    /// 同时把尝试过程写进 [lastWallpaperError]，方便定位失败原因。
    private var lastWallpaperError: String = ""

    private fun copySystemWallpaperWithRoot(out: File): String? {
        // 先试应用缓存目录；不行再退到外部私有目录（/sdcard/Android/data/<pkg>/files）
        val targets = listOfNotNull(
            out,
            File(getExternalFilesDir(null) ?: cacheDir, "system_wallpaper.png"),
        )
        val candidates = listOf(
            "/data/system/theme/wallpaper",
            "/data/system/theme_magic/wallpaper",
            "/data/system/users/0/wallpaper_orig",
            "/data/system/users/0/wallpaper",
        )
        val diag = StringBuilder()
        for (target in targets) {
            for (src in candidates) {
                try {
                    target.delete()
                    val cmd = "cat '" + src + "' > '" + target.absolutePath +
                        "' && chmod 644 '" + target.absolutePath + "'"
                    val proc = Runtime.getRuntime().exec(arrayOf("su", "-c", cmd))
                    val code = proc.waitFor()
                    val size = if (target.exists()) target.length() else 0L
                    diag.append(src).append(": exit=").append(code)
                        .append(" size=").append(size).append("; ")
                    if (code != 0 || size < 1024) continue
                    val bmp = android.graphics.BitmapFactory.decodeFile(target.absolutePath)
                    if (bmp == null) {
                        diag.append("decode=fail; ")
                        continue
                    }
                    FileOutputStream(target).use {
                        bmp.compress(Bitmap.CompressFormat.PNG, 92, it)
                    }
                    lastWallpaperError = diag.toString()
                    if (target.length() > 1024) return target.absolutePath
                } catch (t: Throwable) {
                    diag.append(src).append(": ").append(t.message).append("; ")
                }
            }
        }
        lastWallpaperError = diag.toString()
        return null
    }
}
