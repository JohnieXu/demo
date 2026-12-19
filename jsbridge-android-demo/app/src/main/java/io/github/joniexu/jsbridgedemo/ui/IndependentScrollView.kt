package io.github.joniexu.jsbridgedemo.ui

import android.content.Context
import android.util.AttributeSet
import android.view.MotionEvent
import androidx.core.widget.NestedScrollView

/**
 * 调试面板内独立滚动容器（JSD-004）。
 *
 * 在 `dispatchTouchEvent`（而非 `onTouchListener`）处理父级拦截锁：
 * 子视图（如 `textIsSelectable="true"` 的日志 TextView）消费 `ACTION_DOWN` 时，
 * 父视图 `onTouchListener` 不会被调用；在 `dispatchTouchEvent` 入口锁定可确保：
 * 1) 可滚动时阻止外层 `NestedScrollView` 与 `BottomSheetBehavior` 抢手势；
 * 2) 不干扰子视图的点击、长按自由选中与拖拽选区手柄（`Editor` 会自行调用 `requestDisallowInterceptTouchEvent`）。
 */
class IndependentScrollView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = androidx.core.R.attr.nestedScrollViewStyle
) : NestedScrollView(context, attrs, defStyleAttr) {

    init {
        // 构造完成后代码禁用嵌套滚动上报（勿写 XML 属性——androidx.core 1.16+ 构造器有 NPE 风险），
        // 避免被外层 NestedScrollView 以「根」名义转发到 BottomSheetBehavior 而拖走面板。
        isNestedScrollingEnabled = false
    }

    override fun dispatchTouchEvent(ev: MotionEvent): Boolean {
        val action = ev.actionMasked
        if (action == MotionEvent.ACTION_DOWN && (canScrollVertically(-1) || canScrollVertically(1))) {
            parent?.requestDisallowInterceptTouchEvent(true)
        }
        return try {
            super.dispatchTouchEvent(ev)
        } finally {
            if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
                parent?.requestDisallowInterceptTouchEvent(false)
            }
        }
    }
}
