# JSD-005 决策记录（REASONING）

> 形态：用户已单轮授权全链路（「按照文档实现 → 本机 Android Studio 冒烟 → 自动冒烟完成后直接提交推送」）。
> 本文件记录执行中的关键取舍与依据，供事后审计；无阻塞等待用户的决策点。

## R-1 容器形态为什么做成 A/B 双形态而非固定一种

- 契约 §5.3-6 要求宿主「二选一」。生产推荐 A（零桥依赖）；但 demo 的存在意义是**验证**新能力——固定 A 则 `getSystemBarHeight` 恒 0、避让无从验证；
- 固定 B 则 C 端联调外部页面（不可控的第三方页）长期顶到状态栏下，回归 JSD-002 联调入口；
- 双形态（默认 A + 面板开关切 B）两个矛盾同时消解，且开关与既有「导航栏总闸」同一交互范式，无新增概念。

## R-2 insets 落位从 XML 移到代码监听

契约 §4.5 要求桥值与 CSS `env()` **不得矛盾**。Android insets 机制：父视图消费 insets → 子 WebView env()=0；透传 → env()=真实值。XML `fitsSystemWindows` 是「恒消费」，无法表达 B 形态，因此必须代码监听（A=消费 / B=透传），并顺带记录原始 px 供桥换算。A 形态行为与原 XML 逐像素等价（冒烟 jsd005-02 vs jsd005-12 对照）。

## R-3 getSystemBarHeight 读「最近一次派发值」而非实时查询

insets 只能通过派发获得（`getRootWindowInsets` 在消费链路上语义不稳定）。监听器在每次派发时写 `@Volatile` 字段，桥调用直接读——天然满足「同步返回」与「横竖屏 / 分屏切换后可重新获取」（切换会触发重派发）。

## R-4 setSystemBarStyle 不做状态还原

契约 §4.6 只要求「以最后一次为准」。关窗 / 页面返回时是否还原主题初始值，契约未约定——加还原逻辑属于无依据的防御（违反最小化设计）。demo 直接覆盖式设置，主题 `windowLightStatusBar=true` 仅作初始值。

## R-5 状态栏图标验证用像素统计而非人眼

自动冒烟无人值守，但状态栏图标明暗是视觉断言。取状态栏条带（y 5~55）在已知背景上做亮 / 暗像素计数：dark=true（深底）→ 亮像素 ~391（图标）；dark=false（白底）→ 暗像素 ~386（图标）。两组数值互斥且稳定，可复核（截图留存）。

## R-6 冒烟页面重载走「重载默认页」而非 location.reload

demo 安全策略拦截页面侧 file:// 导航（JSD-002 既有行为，非本期改动）。页面重载必须经宿主程序化 `loadUrl`（面板「重载默认页」/ `stack.reset`）。这本身也验证了 §5.3-2「宿主控制导航」的边界语义。

## R-7 构建工具链（机器级，不入库）

本机仅 Android Studio JBR 25，无法运行 Gradle 8.13（JVM 兼容性）。下载 Temurin 21 至 `D:\DevCache\jdk`（机器级缓存目录，仓库零改动）作构建 JDK；`GRADLE_USER_HOME`（D:\DevCache\gradle）与 SDK（D:\DevCache\android-sdk）均已在环境变量中。另修复 `tools/cdp-eval.ps1` 无 BOM 编码问题（PS 5.1 按 GBK 解析导致脚本不可用），属工具可用性修复而非逻辑变更。

## R-8 契约源读取方式

h5-journey-monorepo 工作区落后 origin/master 275+ 提交，用户要求「最新 master」且「只读不改」。因此 `git fetch` 后经 `git show origin/master:<path>` 读取（工作区零触碰、零检出）。
