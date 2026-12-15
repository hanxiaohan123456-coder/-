package com.xiaohan.english_learner

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.xiaohan.english_learner/update_installer"
    private val shareChannelName = "com.xiaohan.english_learner/share"

    /** 优先拉起指定 App；未安装或该 App 不支持纯文本分享时降级为系统分享面板，
     *  连系统分享都不可用时把文案复制到剪贴板。 */
    private fun shareText(
        text: String,
        title: String,
        targetPackage: String?,
        result: MethodChannel.Result,
    ) {
        val base = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            putExtra(Intent.EXTRA_SUBJECT, title)
        }
        if (!targetPackage.isNullOrBlank()) {
            val direct = Intent(base).apply { setPackage(targetPackage) }
            try {
                startActivity(direct)
                result.success("started")
                return
            } catch (_: Exception) {
                // 目标 App 未安装或不接受 text/plain，继续降级。
            }
        }
        try {
            startActivity(Intent.createChooser(base, "分享到"))
            result.success("fallback")
        } catch (_: Exception) {
            val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            clipboard.setPrimaryClip(ClipData.newPlainText(title, text))
            result.success("copied")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, shareChannelName)
            .setMethodCallHandler { call, result ->
                val text = call.argument<String>("text")
                    ?: "我在用「晓寒词典」背单词，边玩边学，推荐给你！"
                val title = call.argument<String>("title") ?: "晓寒词典"
                when (call.method) {
                    "shareToWeChat" -> shareText(text, title, "com.tencent.mm", result)
                    "shareToQQ" -> shareText(text, title, "com.tencent.mobileqq", result)
                    "shareToDouyin" ->
                        shareText(text, title, "com.ss.android.ugc.aweme", result)
                    "shareSystem" -> shareText(text, title, null, result)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "installApk") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("bad_path", "更新文件路径为空", null)
                    return@setMethodCallHandler
                }
                val allowedRoot = File(cacheDir, "updates").canonicalFile
                val apk = File(path).canonicalFile
                if (!apk.path.startsWith(allowedRoot.path + File.separator) ||
                    !apk.name.endsWith(".apk") ||
                    !apk.isFile
                ) {
                    result.error("bad_path", "更新文件不存在或路径不安全", null)
                    return@setMethodCallHandler
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                    !packageManager.canRequestPackageInstalls()
                ) {
                    val settings = Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName")
                    )
                    startActivity(settings)
                    result.success("permission-required")
                    return@setMethodCallHandler
                }
                try {
                    val uri = FileProvider.getUriForFile(
                        this,
                        "$packageName.update_provider",
                        apk
                    )
                    val install = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, "application/vnd.android.package-archive")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(Intent.createChooser(install, "安装晓寒词典更新"))
                    result.success("started")
                } catch (e: Exception) {
                    result.error("install_failed", e.message ?: "无法打开系统安装器", null)
                }
            }
    }
}
