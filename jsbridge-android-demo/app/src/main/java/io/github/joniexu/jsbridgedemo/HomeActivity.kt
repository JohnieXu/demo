package io.github.joniexu.jsbridgedemo

import androidx.appcompat.app.AppCompatActivity
import android.content.Intent
import android.os.Bundle
import android.widget.Button
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig

/**
 * 入口选择页（LAUNCHER，开发方案 §3.2）：两套入口共用同一容器与桥能力集。
 *
 * ① JSBridge 能力自测：内置自测页，逐项验证 demo 自身桥能力（12 项）。
 * ② 电信 H5 联调：C 端联调登录页 → 「疗休养（中旅）」去办理 → 我方 entry 真实链路。
 *    账号密码不入库（AGENTS.md §6），由人工输入。
 */
class HomeActivity : AppCompatActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_home)

        findViewById<Button>(R.id.btnSelfTest).setOnClickListener {
            open(BridgeConfig.ENTRY_SELF_TEST)
        }
        findViewById<Button>(R.id.btnTelecomH5).setOnClickListener {
            open(BridgeConfig.ENTRY_TELECOM_H5)
        }
    }

    private fun open(entry: String) {
        startActivity(
            Intent(this, MainActivity::class.java).putExtra(BridgeConfig.EXTRA_ENTRY, entry)
        )
    }
}