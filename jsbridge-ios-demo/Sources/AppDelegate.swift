import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        // demo 固定浅色主题（与 Android Theme.Material3.Light 一致；内置页面亦为固定浅色）
        window.overrideUserInterfaceStyle = .light
        let navigation = AppNavigationController(rootViewController: HomeViewController())
        navigation.setNavigationBarHidden(true, animated: false)
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}

/// 导航栏全隐藏的导航控制器：显式把状态栏样式 / 显隐交给顶层页面（容器页按 setSystemBarStyle 切换深浅图标）。
final class AppNavigationController: UINavigationController {
    override var childForStatusBarStyle: UIViewController? { topViewController }

    override var childForStatusBarHidden: UIViewController? { topViewController }
}
