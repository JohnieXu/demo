import UIKit
import WebKit

final class BridgeViewController: UIViewController {
    private var webViewIfLoaded: WKWebView?

    private(set) lazy var webView: WKWebView = {
        let view = makeWebView()
        webViewIfLoaded = view
        return view
    }()

    private func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(bridge, name: JsBridge.messageHandlerName)
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: JsBridge.compatibilityScript(),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        injectLoaderScript(into: configuration.userContentController)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.backgroundColor = .systemBackground
        webView.translatesAutoresizingMaskIntoConstraints = false
        return webView
    }

    var prefersDarkStatusBar = false {
        didSet {
            navigationController?.navigationBar.barStyle = prefersDarkStatusBar ? .black : .default
            setNeedsStatusBarAppearanceUpdate()
            navigationController?.setNeedsStatusBarAppearanceUpdate()
        }
    }

    private let bridge = JsBridge()
    private let initialPageName: String
    private let initialRemoteURL: URL?

    init(pageName: String) {
        self.initialPageName = pageName
        self.initialRemoteURL = nil
        super.init(nibName: nil, bundle: nil)
        bridge.viewController = self
        title = "JSBridge iOS Demo"
    }

    init(remoteURL: URL) {
        self.initialPageName = ""
        self.initialRemoteURL = remoteURL
        super.init(nibName: nil, bundle: nil)
        bridge.viewController = self
        title = "JSBridge Window"
    }

    required init?(coder: NSCoder) {
        fatalError("Storyboard is not used in this demo.")
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        prefersDarkStatusBar ? .lightContent : .darkContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        loadInitialPage()
    }

    deinit {
        if let webView = webViewIfLoaded {
            webView.configuration.userContentController.removeScriptMessageHandler(forName: JsBridge.messageHandlerName)
        }
    }

    private func loadInitialPage() {
        if let remoteURL = initialRemoteURL {
            if remoteURL.isFileURL {
                webView.loadFileURL(remoteURL, allowingReadAccessTo: remoteURL.deletingLastPathComponent())
            } else {
                webView.load(URLRequest(url: remoteURL))
            }
            return
        }

        guard let pageURL = Bundle.main.url(forResource: initialPageName, withExtension: "html") else {
            webView.loadHTMLString("<h1>缺少演示页面</h1>", baseURL: nil)
            return
        }
        webView.loadFileURL(pageURL, allowingReadAccessTo: pageURL.deletingLastPathComponent())
    }

    private func injectLoaderScript(into userContentController: WKUserContentController) {
        guard let loaderURL = Bundle.main.url(forResource: "loader", withExtension: "js"),
              let source = try? String(contentsOf: loaderURL, encoding: .utf8) else {
            return
        }
        userContentController.addUserScript(
            WKUserScript(
                source: source,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
    }
}

extension BridgeViewController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url,
              let scheme = url.scheme?.lowercased() else {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(["https", "file"].contains(scheme) ? .allow : .cancel)
    }
}
