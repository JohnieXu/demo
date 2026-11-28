package io.github.joniexu.jsbridgedemo

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import android.os.Bundle
import android.view.View
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.EditText
import android.widget.Spinner
import android.widget.TextView
import io.github.joniexu.jsbridgedemo.bridge.AmapJsBridge
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig
import io.github.joniexu.jsbridgedemo.location.AmapLocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationTier
import io.github.joniexu.jsbridgedemo.location.MockLocationProvider
import io.github.joniexu.jsbridgedemo.location.SystemLocationProvider

/**
 * WebView 容器：地址栏 + 域名白名单拦截 + loader.js 注入 + 定位档位切换。
 *
 * 职责边界（开发方案 §5.4 / §7 TASK-D01）：
 * - 页面加载受白名单约束（只管页面加载，不管 XHR）；
 * - 每次页面加载注入 loader.js（覆盖跳域名后的新文档）；
 * - loader.js 只定义 window.loadJSBridge，window.JSBridge 由页面侧调用完成挂载。
 */
class MainActivity : Activity() {

    private lateinit var webView: WebView
    private lateinit var urlInput: EditText
    private lateinit var statusText: TextView
    private lateinit var locationSpinner: Spinner

    private var locationProvider: LocationProvider = MockLocationProvider()
    private var loaderSource: String = ""
    private val statusLines: MutableList<String> = mutableListOf()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        webView = findViewById(R.id.webView)
        urlInput = findViewById(R.id.urlInput)
        statusText = findViewById(R.id.statusText)
        locationSpinner = findViewById(R.id.locationTier)

        loaderSource = runCatching {
            assets.open("loader.js").bufferedReader().use { it.readText() }
        }.getOrElse {
            appendStatus("读取 loader.js 失败：${it.message}")
            ""
        }

        setupWebView()
        setupLocationTier()
        setupActions()

        appendStatus("就绪｜定位档位：${locationProvider.tier.label}")
        loadUrl(DEFAULT_URL)
    }

    private fun setupWebView() {
        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            // API 30+ 默认关闭 file 访问，内置自测页需要显式开启
            allowFileAccess = true
            javaScriptCanOpenWindowsAutomatically = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT) {
            WebView.setWebContentsDebuggingEnabled(true)
        }

        webView.addJavascriptInterface(
            AmapJsBridge(
                activity = this,
                locationProviderProvider = { locationProvider },
                onTitleChanged = { title -> appendStatus("宿主标题已设置：$title") },
                deliver = { callbackId, resultJson -> deliverCallback(callbackId, resultJson) }
            ),
            BridgeConfig.NATIVE_OBJECT
        )

        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                val url = request.url.toString()
                return if (BridgeConfig.isAllowed(url, BuildConfig.DEBUG)) {
                    appendStatus("放行跳转：${request.url.host}")
                    false
                } else {
                    appendStatus("⛔ 已拦截非白名单域名：${request.url.host}")
                    true
                }
            }

            override fun onPageStarted(view: WebView, url: String, favicon: android.graphics.Bitmap?) {
                // 每次页面加载都注入（覆盖跳高德域名后的新文档）
                injectLoader()
                appendStatus("加载中：${url.take(80)}")
            }

            override fun onPageFinished(view: WebView, url: String) {
                // 兜底重注入：loader.js 幂等，页面脚本先于 onPageStarted 注入时不会丢门面
                injectLoader()
                appendStatus("已加载：${url.take(80)}")
                // 注入存活自检：每次页面加载（含跳域名后的新文档）都能读到 loadJSBridge
                view.evaluateJavascript("({loader: typeof window.loadJSBridge, bridge: typeof window.JSBridge})") { result ->
                    Log.d("JSBridge", "loader injected: $result @ $url")
                }
            }
        }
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
        findViewById<Button>(R.id.loadButton).setOnClickListener {
            loadUrl(urlInput.text.toString())
        }
        findViewById<Button>(R.id.selfTestButton).setOnClickListener {
            urlInput.setText(DEFAULT_URL)
            loadUrl(DEFAULT_URL)
        }
        // 联调预设：我方 H5 测试域名（白名单内），用于验证跨域跳转后的注入存活
        findViewById<Button>(R.id.remoteH5Button).setOnClickListener {
            urlInput.setText(REMOTE_H5_URL)
            loadUrl(REMOTE_H5_URL)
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
        webView.loadUrl(url)
    }

    /** 注入 loader.js（幂等）。 */
    private fun injectLoader() {
        if (loaderSource.isEmpty()) return
        webView.evaluateJavascript(loaderSource, null)
    }

    /** 回调结果回传 JS：window.__jsbCallbacks[id](resultJson)。 */
    private fun deliverCallback(callbackId: String, resultJson: String) {
        val escapedId = callbackId.replace("\\", "\\\\").replace("'", "\\'")
        val js = "(function(){var r=window.${BridgeConfig.CALLBACK_REGISTRY};" +
            "if(r&&r['$escapedId']){r['$escapedId']($resultJson);}})();"
        webView.evaluateJavascript(js, null)
    }

    private fun requestLocationPermission() {
        val granted = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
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
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        appendStatus(if (granted) "定位权限已授予" else "定位权限被拒绝（定位调用将按失败回调）")
    }

    override fun onBackPressed() {
        if (webView.canGoBack()) {
            webView.goBack()
        } else {
            super.onBackPressed()
        }
    }

    /** 状态栏追加一行（最多保留 6 行）。 */
    private fun appendStatus(message: String) {
        statusLines.add(message)
        while (statusLines.size > MAX_STATUS_LINES) {
            statusLines.removeAt(0)
        }
        statusText.text = statusLines.joinToString("\n")
    }

    companion object {
        private const val DEFAULT_URL = "file:///android_asset/test.html"
        private const val REMOTE_H5_URL = "https://ts-h5.ourtour.com/"
        private const val REQUEST_LOCATION_PERMISSION = 1001
        private const val MAX_STATUS_LINES = 6
    }
}
