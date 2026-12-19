package io.github.joniexu.jsbridgedemo

import android.Manifest
import android.content.ClipData
import android.content.ClipboardManager
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.view.MotionEvent
import android.view.WindowManager
import android.view.View
import android.view.ViewConfiguration
import android.webkit.WebView
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.Spinner
import android.widget.TextView
import android.widget.Toast
import androidx.activity.addCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.widget.NestedScrollView
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.materialswitch.MaterialSwitch
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig
import io.github.joniexu.jsbridgedemo.location.AmapLocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationTier
import io.github.joniexu.jsbridgedemo.location.MockLocationProvider
import io.github.joniexu.jsbridgedemo.location.SystemLocationProvider
import io.github.joniexu.jsbridgedemo.log.StatusLog
import io.github.joniexu.jsbridgedemo.ui.UrlDisplay
import io.github.joniexu.jsbridgedemo.window.WindowStack
import kotlin.math.abs

/**
 * WebView 容器（JSD-003 开发方案 §3.3 / §3.4 / §3.5 / §3.7；JSD-004 开发方案 §3.4 / §3.5）：WebView 占满 + 胶囊 FAB「调试」（数字未读）+ BottomSheet 调试面板（头部 + 地址 / 定位 / 窗口 / 日志四卡）。
 *
 * 职责边界：
 * - 按 EXTRA_ENTRY 决定根窗口默认 URL（自测页 / C 端联调登录页）；
 * - 页面加载受白名单约束（只管主框架页面加载，不管 XHR）；
 * - 调试能力全部在面板内：地址 / 定位档位 / 授予定位于 / 清空与复制日志 / pushWindow 导航栏总闸；
 * - 返回键：面板打开 → 先关面板；否则窗口栈语义；根窗口 → 关闭容器；
 * - 状态日志走 StatusLog（环形 200 行 + 时间戳 + logcat 同步）；面板关闭期间新日志以 FAB 徽标提示。
 */
class MainActivity : AppCompatActivity() {

    private lateinit var container: FrameLayout
    private lateinit var fabWrap: View
    private lateinit var fabBadge: TextView
    private lateinit var dialog: BottomSheetDialog
    private lateinit var urlInput: EditText
    private lateinit var locationSpinner: Spinner
    private lateinit var logCount: TextView
    private lateinit var panelSubtitle: TextView
    private lateinit var logText: TextView
    private lateinit var logScroll: NestedScrollView
    private lateinit var swNavBar: MaterialSwitch
    private lateinit var stack: WindowStack
    private lateinit var defaultUrl: String

    private val statusLog = StatusLog()
    private var locationProvider: LocationProvider = MockLocationProvider()

    /** 打开面板同步控件状态期间为 true：拦截 Switch 的同步回调（Spinner 回调异步，改用摘 listener）。 */
    private var syncingPanel = false

    private val loaderSource: String by lazy {
        runCatching {
            assets.open("loader.js").bufferedReader().use { it.readText() }
        }.getOrElse {
            appendStatus("读取 loader.js 失败：${it.message}")
            ""
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        container = findViewById(R.id.windowContainer)
        fabWrap = findViewById(R.id.fabWrap)
        fabBadge = findViewById(R.id.fabBadge)
        defaultUrl = BridgeConfig.defaultUrlFor(intent.getStringExtra(BridgeConfig.EXTRA_ENTRY))

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT) {
            WebView.setWebContentsDebuggingEnabled(true)
        }

        setupPanel()
        setupFab()
        setupBackDispatcher()

        stack = WindowStack(
            activity = this,
            container = container,
            loaderSource = loaderSource,
            locationProviderProvider = { locationProvider },
            onStatus = { message -> appendStatus(message) },
            onEmpty = {
                appendStatus("根窗口已关闭，返回入口选择页")
                finish()
            }
        )

        appendStatus("就绪｜定位档位：${locationProvider.tier.label}")
        stack.pushRoot(defaultUrl)
    }

    // ---------------------------------------------------------------- 调试面板

    private fun setupPanel() {
        val panel = layoutInflater.inflate(R.layout.dialog_debug_panel, null)
        urlInput = panel.findViewById(R.id.urlInput)
        locationSpinner = panel.findViewById(R.id.locationTier)
        logCount = panel.findViewById(R.id.logCount)
        panelSubtitle = panel.findViewById(R.id.panelSubtitle)
        logText = panel.findViewById(R.id.logText)
        logScroll = panel.findViewById(R.id.logScroll)
        // 日志区独立滚动（material 1.14 + 外层 NestedScrollView）：
        // 1) 禁用嵌套滚动上报（构造后代码设置，勿写 XML 属性——androidx.core 1.16+ 构造器有 NPE 风险），
        //    避免被外层 NestedScrollView 以「根」名义转发到 BottomSheetBehavior 而拖走面板；
        // 2) 仅禁用嵌套滚动还不够：外层 NestedScrollView.onInterceptTouchEvent 见 getNestedScrollAxes()==0
        //    会在 ACTION_MOVE 时抢走手势（Redmi K30 真机实证仍拖走整个面板、日志零滚动）。
        //    因此在日志区可滚动时，ACTION_DOWN 主动 requestDisallowInterceptTouchEvent(true) 锁定手势归属；
        //    日志区外及日志未溢出时，仍由外层容器 / Behavior 正常滚动与拖拽面板。
        logScroll.isNestedScrollingEnabled = false
        logScroll.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    if (v.canScrollVertically(-1) || v.canScrollVertically(1)) {
                        v.parent?.requestDisallowInterceptTouchEvent(true)
                    }
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    v.parent?.requestDisallowInterceptTouchEvent(false)
                }
            }
            false
        }
        swNavBar = panel.findViewById(R.id.swNavBar)
        urlInput.setText(defaultUrl)

        dialog = BottomSheetDialog(this).apply { setContentView(panel) }
        dialog.setOnDismissListener { renderBadge() }

        // JSD-004 体验修正：开面板不自动聚焦地址输入框、不自动弹软键盘；点输入框仍可正常输入。
        // 用 STATE_HIDDEN（仅窗口首次获焦时隐藏）而非 ALWAYS_HIDDEN——后者会永久压制键盘，点输入框也弹不出（真机实测）
        dialog.window?.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_HIDDEN)

        panel.findViewById<Button>(R.id.btnLoad).setOnClickListener {
            loadUrl(urlInput.text.toString())
        }
        panel.findViewById<Button>(R.id.btnReload).setOnClickListener {
            urlInput.setText(defaultUrl)
            dialog.dismiss()
            stack.reset(defaultUrl)
            panelSubtitle.text = panelSubtitleFor(defaultUrl)
        }
        panel.findViewById<Button>(R.id.btnEntry).setOnClickListener {
            dialog.dismiss()
            finish()
        }
        panel.findViewById<Button>(R.id.btnPermission).setOnClickListener {
            requestLocationPermission()
        }
        panel.findViewById<Button>(R.id.btnClearLog).setOnClickListener {
            statusLog.clear()
            renderLog()
        }
        panel.findViewById<Button>(R.id.btnCopyLog).setOnClickListener {
            copyLog()
        }
        swNavBar.setOnCheckedChangeListener { _, checked ->
            if (syncingPanel) return@setOnCheckedChangeListener
            stack.masterNavBarEnabled = checked
            appendStatus(if (checked) getString(R.string.nav_bar_master_on) else getString(R.string.nav_bar_master_off))
        }

        setupLocationTier()
    }

    /** 打开面板：URL 预填当前顶层窗口地址；同步档位与总闸；刷新日志；未读清零。 */
    private fun openPanel() {
        val topUrl = stack.top?.webView?.url?.takeIf { it.isNotBlank() } ?: defaultUrl
        urlInput.setText(topUrl)
        panelSubtitle.text = panelSubtitleFor(topUrl)
        // 同步控件状态时临时摘掉 listener：避免 setSelection / setChecked 触发「切换档位」（会重建 provider、注销进行中的定位监听）与总闸日志
        val tierListener = locationSpinner.onItemSelectedListener
        locationSpinner.onItemSelectedListener = null
        locationSpinner.setSelection(LocationTier.values().indexOf(locationProvider.tier))
        locationSpinner.onItemSelectedListener = tierListener
        syncingPanel = true
        swNavBar.isChecked = stack.masterNavBarEnabled
        syncingPanel = false
        renderLog()
        statusLog.markRead()
        renderBadge()
        dialog.show()
        dialog.behavior.state = BottomSheetBehavior.STATE_EXPANDED
    }

    private fun renderLog() {
        val lines = statusLog.snapshot()
        logCount.text = getString(R.string.log_count_fmt, lines.size, StatusLog.DEFAULT_CAPACITY)
        logText.text = if (lines.isEmpty()) getString(R.string.log_empty) else lines.joinToString("\n")
        // 用 scrollTo 而非 fullScroll：fullScroll 会把焦点交给可选中的日志文本，触发外层 NestedScrollView.scrollToChild，
        // 小屏（面板超屏）上会把面板顶部顶出窗口（JSD-004 AC-15 实测）；滚到底的行为不变
        logScroll.post { logScroll.scrollTo(0, logScroll.getChildAt(0)?.bottom ?: 0) }
    }

    /** FAB 数字未读：面板关闭且 unreadCount > 0 时显示数字胶囊（JSD-004，形态由 JSD-003 红点改为数字）。 */
    private fun renderBadge() {
        val count = statusLog.unreadCount
        val show = count > 0 && !dialog.isShowing
        fabBadge.text = count.toString()
        fabBadge.contentDescription = getString(R.string.fab_badge_desc, count)
        fabBadge.visibility = if (show) View.VISIBLE else View.GONE
    }

    private fun copyLog() {
        val lines = statusLog.snapshot()
        if (lines.isEmpty()) {
            appendStatus("复制日志：暂无内容")
            return
        }
        try {
            val clipboard = getSystemService(CLIPBOARD_SERVICE) as ClipboardManager
            clipboard.setPrimaryClip(ClipData.newPlainText("JSBridge log", lines.joinToString("\n")))
            Toast.makeText(this, getString(R.string.copied_fmt, lines.size), Toast.LENGTH_SHORT).show()
        } catch (e: Throwable) {
            Toast.makeText(this, R.string.copy_failed, Toast.LENGTH_SHORT).show()
        }
    }

    private fun setupLocationTier() {
        val tiers = LocationTier.values()
        // JSD-004：item 布局换成 M3 风格（D-01 沿用 Spinner 与异步守卫，行为不变）
        val adapter = ArrayAdapter(this, R.layout.item_tier, tiers.map { it.label }).also {
            it.setDropDownViewResource(R.layout.item_tier_dropdown)
        }
        locationSpinner.adapter = adapter
        locationSpinner.setSelection(tiers.indexOf(locationProvider.tier))
        locationSpinner.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) {
                val tier = tiers[position]
                // AdapterView 的 onItemSelected 为异步派发：面板同步 / 重复选择同档位时不得重建 provider
                // （重建会注销进行中的定位监听）；只有档位真正变化才切换
                if (tier == locationProvider.tier) return
                // 切换档位前释放旧 provider（注销定位监听，避免残留回调）
                locationProvider.release()
                locationProvider = createProvider(tier)
                appendStatus("切换定位档位：${locationProvider.tier.label}")
            }

            override fun onNothingSelected(parent: AdapterView<*>?) = Unit
        }
    }

    // ---------------------------------------------------------------- FAB

    /** FAB：按下 / 移动拖动容器（限制在父布局内），位移小于 touchSlop 视为点击；松手吸附左右边。 */
    private fun setupFab() {
        val fab = findViewById<View>(R.id.fabDebug)
        val slop = ViewConfiguration.get(this).scaledTouchSlop
        var downRawX = 0f
        var downRawY = 0f
        var startX = 0f
        var startY = 0f
        var dragging = false
        fab.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    startX = fabWrap.x
                    startY = fabWrap.y
                    dragging = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downRawX
                    val dy = event.rawY - downRawY
                    if (!dragging && (abs(dx) > slop || abs(dy) > slop)) dragging = true
                    if (dragging) {
                        val parent = fabWrap.parent as View
                        // maxOf 兜底：极端窄窗口下 parent 小于 FAB 时 coerceIn 的 min > max 会抛异常（CodeReview F-2）
                        val maxX = maxOf(0f, (parent.width - fabWrap.width).toFloat())
                        val maxY = maxOf(0f, (parent.height - fabWrap.height).toFloat())
                        fabWrap.x = (startX + dx).coerceIn(0f, maxX)
                        fabWrap.y = (startY + dy).coerceIn(0f, maxY)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (dragging) {
                        snapFabToEdge()
                    } else {
                        fab.performClick()
                        openPanel()
                    }
                    true
                }
                else -> false
            }
        }
    }

    private fun snapFabToEdge() {
        val parent = fabWrap.parent as View
        val right = (parent.width - fabWrap.width).toFloat()
        val target = if (fabWrap.x + fabWrap.width / 2f < parent.width / 2f) 0f else right
        fabWrap.animate().x(target).setDuration(150).start()
    }

    // ---------------------------------------------------------------- 返回键 / 地址 / 定位

    /** 返回键：面板打开先关面板；否则窗口栈语义（可后退 → history.back；栈 >1 → 关窗）；根窗口 → 关闭容器。 */
    private fun setupBackDispatcher() {
        onBackPressedDispatcher.addCallback(this) {
            if (dialog.isShowing) {
                dialog.dismiss()
            } else if (!stack.onBackPressed()) {
                finish()
            }
        }
    }

    /** 地址区块「加载」：白名单校验不通过则保留面板并提示；通过则关面板并重置根窗口。 */
    private fun loadUrl(rawUrl: String) {
        val url = rawUrl.trim()
        if (url.isEmpty()) {
            appendStatus("请输入地址")
            renderLog()
            return
        }
        if (!BridgeConfig.isAllowed(url, BuildConfig.DEBUG)) {
            appendStatus("⛔ 地址不在白名单，未加载：${url.take(80)}")
            renderLog()
            return
        }
        dialog.dismiss()
        stack.reset(url)
        panelSubtitle.text = panelSubtitleFor(url)
    }

    /** 面板副标题：按栈深显示「根窗口」/「窗口 N」+ 当前 URL 简写（开发方案 D-08：多窗口时顶层并非根窗口）。 */
    private fun panelSubtitleFor(url: String?): String {
        val prefix = if (!::stack.isInitialized || stack.size <= 1) {
            getString(R.string.panel_window_root)
        } else {
            getString(R.string.panel_window_n, stack.size)
        }
        val shown = UrlDisplay.short(url ?: defaultUrl).ifEmpty { defaultUrl }
        return getString(R.string.panel_subtitle_fmt, prefix, shown)
    }

    private fun requestLocationPermission() {
        val granted = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            appendStatus("定位权限已授予")
            return
        }
        requestPermissions(
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
            REQUEST_LOCATION_PERMISSION
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_LOCATION_PERMISSION) return
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        appendStatus(if (granted) "定位权限已授予" else "定位权限被拒绝（定位调用将按失败回调）")
    }

    private fun createProvider(tier: LocationTier): LocationProvider = when (tier) {
        LocationTier.MOCK -> MockLocationProvider()
        LocationTier.SYSTEM -> SystemLocationProvider(this)
        LocationTier.AMAP -> AmapLocationProvider(this)
    }

    override fun onDestroy() {
        // 面板随 Activity 销毁（防 window 泄漏）；释放全部 WebView，避免多窗口与 CDP 调试目标残留
        if (::dialog.isInitialized && dialog.isShowing) {
            runCatching { dialog.dismiss() }
        }
        if (::stack.isInitialized) {
            stack.dispose()
        }
        locationProvider.release()
        super.onDestroy()
    }

    /** 状态日志：写 StatusLog（含时间戳 + logcat 同步）；面板打开则刷新，否则更新未读徽标。后台线程回调切主线程。 */
    private fun appendStatus(message: String) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            runOnUiThread { appendStatus(message) }
            return
        }
        statusLog.append(message)
        if (::dialog.isInitialized && dialog.isShowing) renderLog() else renderBadge()
    }

    companion object {
        private const val REQUEST_LOCATION_PERMISSION = 1001
    }
}