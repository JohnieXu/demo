package io.github.joniexu.jsbridgedemo

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.view.View
import android.webkit.WebView
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.EditText
import android.widget.Spinner
import android.widget.TextView
import android.widget.FrameLayout
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig
import io.github.joniexu.jsbridgedemo.location.AmapLocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationTier
import io.github.joniexu.jsbridgedemo.location.MockLocationProvider
import io.github.joniexu.jsbridgedemo.location.SystemLocationProvider
import io.github.joniexu.jsbridgedemo.window.WindowStack

/**
 * WebView 容器：地址栏 + 定位档位 + 状态栏 + 窗口栈宿主（开发方案 §3.2 / §3.3）。
 *
 * 职责边界：
 * - 按 EXTRA_ENTRY 决定根窗口默认 URL（自测页 / C 端联调登录页）；
 * - 页面加载受白名单约束（只管主框架页面加载，不管 XHR）；
 * - 每个窗口每次页面加载注入 loader.js（覆盖跳域名后的新文档）；
 * - loader.js 只定义 window.loadJSBridge，window.JSBridge 由页面侧调用完成挂载。
 */
class MainActivity : Activity() {

    private lateinit var container: FrameLayout
    private lateinit var urlInput: EditText
    private lateinit var statusText: TextView
    private lateinit var locationSpinner: Spinner
    private lateinit var stack: WindowStack
    private lateinit var defaultUrl: String

    private var locationProvider: LocationProvider = MockLocationProvider()
    private val statusLines: MutableList<String> = mutableListOf()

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
        urlInput = findViewById(R.id.urlInput)
        statusText = findViewById(R.id.statusText)
        locationSpinner = findViewById(R.id.locationTier)

        defaultUrl = BridgeConfig.defaultUrlFor(intent.getStringExtra(BridgeConfig.EXTRA_ENTRY))
        urlInput.setText(defaultUrl)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT) {
            WebView.setWebContentsDebuggingEnabled(true)
        }

        setupLocationTier()
        setupActions()

        stack = WindowStack(
            activity = this,
            container = container,
            loaderSource = loaderSource,
            locationProviderProvider = { locationProvider },
            onStatus = { message -> appendStatus(message) },
            onEmpty = {
                // 根窗口 popWindow / 自动关窗后栈空 → 关闭容器回入口选择页
                appendStatus("根窗口已关闭，返回入口选择页")
                finish()
            }
        )

        appendStatus("就绪｜定位档位：${locationProvider.tier.label}")
        stack.pushRoot(defaultUrl)
    }

    private fun setupLocationTier() {
        val tiers = LocationTier.values()
        val adapter = ArrayAdapter(
            this,
            android.R.layout.simple_spinner_dropdown_item,
            tiers.map { it.label }
        )
        locationSpinner.adapter = adapter
        locationSpinner.setSelection(tiers.indexOf(locationProvider.tier))
        locationSpinner.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) {
                // 切换档位前释放旧 provider（注销定位监听，避免残留回调）
                locationProvider.release()
                locationProvider = createProvider(tiers[position])
                appendStatus("切换定位档位：${locationProvider.tier.label}")
            }

            override fun onNothingSelected(parent: AdapterView<*>?) = Unit
        }
    }

    private fun setupActions() {
        // 地址栏「加载」：重置为根窗口并加载（白名单校验不通过则不加载）
        findViewById<Button>(R.id.loadButton).setOnClickListener {
            loadUrl(urlInput.text.toString())
        }
        // 「重载默认页」：按入口默认 URL 重置
        findViewById<Button>(R.id.reloadButton).setOnClickListener {
            urlInput.setText(defaultUrl)
            stack.reset(defaultUrl)
        }
        // 「入口」：关闭容器回入口选择页
        findViewById<Button>(R.id.entryButton).setOnClickListener {
            finish()
        }
        findViewById<Button>(R.id.permissionButton).setOnClickListener {
            requestLocationPermission()
        }
    }

    private fun createProvider(tier: LocationTier): LocationProvider = when (tier) {
        LocationTier.MOCK -> MockLocationProvider()
        LocationTier.SYSTEM -> SystemLocationProvider(this)
        LocationTier.AMAP -> AmapLocationProvider(this)
    }

    /** 地址栏加载：白名单校验不通过则不加载。 */
    private fun loadUrl(rawUrl: String) {
        val url = rawUrl.trim()
        if (url.isEmpty()) {
            appendStatus("请输入地址")
            return
        }
        if (!BridgeConfig.isAllowed(url, BuildConfig.DEBUG)) {
            appendStatus("⛔ 地址不在白名单，未加载：${url.take(80)}")
            return
        }
        stack.reset(url)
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

    override fun onBackPressed() {
        // 返回键：top 可后退 → goBack；栈 >1 → 弹栈；否则关闭容器
        if (!stack.onBackPressed()) {
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        // 释放全部 WebView，避免多窗口与 CDP 调试目标残留
        if (::stack.isInitialized) {
            stack.dispose()
        }
        locationProvider.release()
        super.onDestroy()
    }

    /** 状态栏追加一行（最多保留 6 行）；shouldInterceptRequest 等后台线程回调时切主线程。 */
    private fun appendStatus(message: String) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            runOnUiThread { appendStatus(message) }
            return
        }
        statusLines.add(message)
        while (statusLines.size > MAX_STATUS_LINES) {
            statusLines.removeAt(0)
        }
        statusText.text = statusLines.joinToString("\n")
    }

    companion object {
        private const val REQUEST_LOCATION_PERMISSION = 1001
        private const val MAX_STATUS_LINES = 6
    }
}