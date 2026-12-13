import SwiftUI
import WebKit

/// The Mac's SignInWebView, as a UIKit view: calls `onLoad` each time a page finishes loading. Its cookie
/// store is non-persistent, so ytms keeps the only copy of the session.
struct SignInWebView: UIViewRepresentable {
    let start: URL
    let userAgent: String
    let onLoad: (WKWebView) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.customUserAgent = userAgent
        web.navigationDelegate = context.coordinator
        web.load(URLRequest(url: start))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.onLoad = onLoad
    }

    func makeCoordinator() -> Loads { Loads(onLoad: onLoad) }

    final class Loads: NSObject, WKNavigationDelegate {
        var onLoad: (WKWebView) -> Void

        init(onLoad: @escaping (WKWebView) -> Void) { self.onLoad = onLoad }

        func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) { onLoad(web) }
    }
}
