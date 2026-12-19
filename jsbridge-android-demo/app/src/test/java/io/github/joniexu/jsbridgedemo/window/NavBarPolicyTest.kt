package io.github.joniexu.jsbridgedemo.window

import io.github.joniexu.jsbridgedemo.window.NavBarPolicy.resolve
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** JSD-003 TASK-U03：NavBarPolicy 五级优先级 + 组合冲突（PRD 流程 7 / 需求分析 §7.1）。 */
class NavBarPolicyTest {

    private val base = "https://demo.local/pay-transit.html"

    // ---------- ① 总闸 ----------

    @Test fun masterOff_hides_evenWithTitleAndH5Title() {
        val s = resolve(masterOn = false, title = "收银台", url = "$base?h5Title=1")
        assertFalse(s.show); assertNull(s.title); assertFalse(s.followPageTitle); assertEquals("总闸关", s.reason)
    }

    // ---------- ② hideBar=1 ----------

    @Test fun hideBar_hides_withoutTitle() {
        val s = resolve(true, null, "$base?hideBar=1")
        assertFalse(s.show); assertEquals("hideBar=1", s.reason)
    }

    @Test fun hideBar_overridesTitle() {
        val s = resolve(true, "X", "$base?hideBar=1")
        assertFalse(s.show); assertNull(s.title)
    }

    @Test fun hideBar_overridesH5Title() {
        val s = resolve(true, null, "$base?hideBar=1&h5Title=1")
        assertFalse(s.show)
    }

    // ---------- ③ title ----------

    @Test fun title_shows_withExplicitTitle_andNoFollow() {
        val s = resolve(true, "收银台", base)
        assertTrue(s.show); assertEquals("收银台", s.title); assertFalse(s.followPageTitle); assertEquals("title", s.reason)
    }

    @Test fun title_beatsH5Title() {
        val s = resolve(true, "收银台", "$base?h5Title=1")
        assertTrue(s.show); assertEquals("收银台", s.title); assertFalse(s.followPageTitle)
    }

    @Test fun blankTitle_isTreatedAsEmpty() {
        val s = resolve(true, "   ", base)
        assertFalse(s.show); assertEquals("无 title / 无 query", s.reason)
    }

    // ---------- ④ h5Title=1 ----------

    @Test fun h5Title_shows_andFollowsPageTitle() {
        val s = resolve(true, null, "$base?h5Title=1")
        assertTrue(s.show); assertNull(s.title); assertTrue(s.followPageTitle); assertEquals("h5Title=1", s.reason)
    }

    @Test fun h5Title_withBlankTitle_stillFollows() {
        val s = resolve(true, "", "$base?h5Title=1")
        assertTrue(s.show); assertTrue(s.followPageTitle)
    }

    // ---------- ⑤ 无参 ----------

    @Test fun noTitleNoQuery_hides() {
        val s = resolve(true, null, base)
        assertFalse(s.show); assertEquals("无 title / 无 query", s.reason)
    }

    @Test fun rootWindowAsset_neverShows() {
        val s = resolve(true, null, "file:///android_asset/test.html")
        assertFalse(s.show)
    }

    // ---------- queryFlag 边界 ----------

    @Test fun queryFlag_onlyAcceptsExactlyOne() {
        assertFalse(NavBarPolicy.queryFlag("$base?hideBar=0", "hideBar"))
        assertFalse(NavBarPolicy.queryFlag("$base?hideBar=true", "hideBar"))
        assertFalse(NavBarPolicy.queryFlag("$base?hideBar=01", "hideBar"))
        assertTrue(NavBarPolicy.queryFlag("$base?a=1&hideBar=1&b=2", "hideBar"))
    }

    @Test fun queryFlag_ignoresFragment_andDecodesValue() {
        assertFalse(NavBarPolicy.queryFlag("$base#h5Title=1", "h5Title"))
        assertTrue(NavBarPolicy.queryFlag("$base?h5Title=%31", "h5Title"))
        assertTrue(NavBarPolicy.queryFlag("$base?hideBar=1#section", "hideBar"))
    }

    @Test fun queryFlag_malformedUrl_isFalse() {
        assertFalse(NavBarPolicy.queryFlag("", "hideBar"))
        assertFalse(NavBarPolicy.queryFlag("not a url", "hideBar"))
        assertFalse(NavBarPolicy.queryFlag("$base?&&&", "hideBar"))
    }
}