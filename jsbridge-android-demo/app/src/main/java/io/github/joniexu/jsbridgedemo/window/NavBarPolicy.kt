package io.github.joniexu.jsbridgedemo.window

import java.net.URLDecoder

/**
 * `pushWindow` 新窗口原生导航栏规则（开发方案 §3.6；PRD 流程 7 / 需求分析 §7.1）。
 *
 * 五级优先级（从高到低）：
 *  ① 容器总闸关            → 无栏
 *  ② url query `hideBar=1` → 无栏（覆盖 title；中旅口径：收银台 / 自绘导航页）
 *  ③ `title` 非空          → 有栏，标题 = title（中旅 OPEN_PAGE 同构主路径）
 *  ④ url query `h5Title=1` → 有栏，标题取网页标题（v2 §4.3「未传时可取网页标题」）
 *  ⑤ 其余                  → 无栏（中旅「不传 title 丢失导航头」同构）
 *
 * 组合冲突：`title` + `hideBar=1` → 无栏（title 仅记日志）；`title` + `h5Title=1` → 标题 = title（显式 > 隐式）；
 * `hideBar=1` + `h5Title=1` → 无栏。
 *
 * 纯 Kotlin（不依赖 android.net.Uri，JVM 可单测）；根窗口不走本规则（永不建栏）由 WindowStack 保证。
 */
object NavBarPolicy {

    const val QUERY_HIDE_BAR = "hideBar"
    const val QUERY_H5_TITLE = "h5Title"

    /** 解析结果：[show] 是否建栏；[title] 显式标题（h5Title 模式为 null，由页面标题填充）；[followPageTitle] 是否持续跟随网页标题；[reason] 日志用原因。 */
    data class NavBarSpec(
        val show: Boolean,
        val title: String?,
        val followPageTitle: Boolean,
        val reason: String
    )

    val NONE_MASTER_OFF = NavBarSpec(false, null, false, "总闸关")
    val NONE_HIDE_BAR = NavBarSpec(false, null, false, "hideBar=1")
    val NONE_DEFAULT = NavBarSpec(false, null, false, "无 title / 无 query")

    fun resolve(masterOn: Boolean, title: String?, url: String): NavBarSpec {
        if (!masterOn) return NONE_MASTER_OFF
        if (queryFlag(url, QUERY_HIDE_BAR)) return NONE_HIDE_BAR
        val explicit = title?.trim()
        if (!explicit.isNullOrEmpty()) return NavBarSpec(true, explicit, false, "title")
        if (queryFlag(url, QUERY_H5_TITLE)) return NavBarSpec(true, null, true, "h5Title=1")
        return NONE_DEFAULT
    }

    /** 只认 `key=1`（值经 URL 解码后严格等于 "1"）；query 取 `?` 与 `#` 之间；畸形输入一律 false。 */
    fun queryFlag(url: String, key: String): Boolean {
        val query = url.substringAfter('?', "").substringBefore('#')
        if (query.isEmpty()) return false
        return query.split('&').any { pair ->
            if (pair.isEmpty()) return@any false
            val k = pair.substringBefore('=')
            val raw = pair.substringAfter('=', "")
            val v = runCatching { URLDecoder.decode(raw, "UTF-8") }.getOrDefault(raw)
            k == key && v == "1"
        }
    }
}