package io.github.joniexu.jsbridgedemo

import android.content.Intent
import android.os.Bundle
import android.view.View
import androidx.appcompat.app.AppCompatActivity
import com.google.android.material.card.MaterialCardView
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig

/**
 * 入口选择页（LAUNCHER，JSD-004「主次卡片」）：两套入口共用同一容器与桥能力集。
 *
 * ① JSBridge 能力自测：内置自测页，逐项验证 demo 自身桥能力（12 项）。
 * ② 电信 H5 联调：C 端联调登录页 → 「疗休养（中旅）」去办理 → 我方 entry 真实链路。
 *    账号密码不入库（AGENTS.md §6），由人工输入。
 * 入口语义（EXTRA_ENTRY / 默认 URL）与 JSD-002 一致；联调说明卡默认收起、无持久化（PRD 流程 1）。
 */
class HomeActivity : AppCompatActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_home)

        findViewById<MaterialCardView>(R.id.cardSelfTest).setOnClickListener {
            open(BridgeConfig.ENTRY_SELF_TEST)
        }
        findViewById<MaterialCardView>(R.id.cardTelecomH5).setOnClickListener {
            open(BridgeConfig.ENTRY_TELECOM_H5)
        }
        setupGuide()
    }

    /** 联调说明卡：点头部切换主体可见性并旋转箭头（150ms）；不持久化，每次启动为收起。 */
    private fun setupGuide() {
        val body = findViewById<View>(R.id.guideBody)
        val chevron = findViewById<View>(R.id.guideChevron)
        findViewById<View>(R.id.guideHeader).setOnClickListener {
            val show = body.visibility != View.VISIBLE
            body.visibility = if (show) View.VISIBLE else View.GONE
            chevron.animate()
                .rotation(if (show) 180f else 0f)
                .setDuration(150L)
                .start()
        }
    }

    private fun open(entry: String) {
        startActivity(
            Intent(this, MainActivity::class.java).putExtra(BridgeConfig.EXTRA_ENTRY, entry)
        )
    }
}