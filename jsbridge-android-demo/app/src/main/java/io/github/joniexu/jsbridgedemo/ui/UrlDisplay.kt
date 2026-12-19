package io.github.joniexu.jsbridgedemo.ui

/**
 * 面板副标题用的 URL 简写（JSD-004 REQ-004）：去协议前缀；`file:///android_asset/` 缩写为 `assets/`；去末尾 `/`；空值返回空串。
 * 纯 Kotlin、无 Android 依赖，JVM 单测锚定（UrlDisplayTest）。
 */
internal object UrlDisplay {

    private val SCHEME = Regex("^[a-zA-Z][a-zA-Z0-9+.-]*://")
    private const val ASSET_DIR = "android_asset/"

    fun short(raw: String?): String {
        val url = raw?.trim().orEmpty()
        if (url.isEmpty()) return ""
        val noScheme = SCHEME.replace(url, "").trimStart('/')
        val shortened = if (noScheme.startsWith(ASSET_DIR)) "assets/" + noScheme.removePrefix(ASSET_DIR) else noScheme
        return shortened.trimEnd('/')
    }
}