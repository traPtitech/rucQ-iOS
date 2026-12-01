import SwiftUI
import WebKit

struct LoginView: View {
    let onFinish: () -> Void

    var body: some View {
        LoginWebView(onFinish: onFinish)
            .ignoresSafeArea(edges: .bottom)
            .interactiveDismissDisabled()
    }
}

private struct LoginWebView: UIViewRepresentable {
    let onFinish: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.navigationDelegate = context.coordinator
        Coordinator.start(web)
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onFinish: () -> Void
        private var finished = false

        init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }

        static func start(_ webView: WKWebView) {
            webView.load(URLRequest(url: AppConfig.baseURL.appending(path: "api/me")))
        }

        // traQの同意送信が4xx（bad sessionなど）になったら認可をやり直す。
        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if let res = navigationResponse.response as? HTTPURLResponse,
               res.url?.path == "/api/v3/oauth2/authorize/decide",
               (400..<500).contains(res.statusCode) {
                decisionHandler(.cancel)
                Self.start(webView)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard !finished, let url = webView.url, url.host == AppConfig.baseURL.host else { return }
            finished = true
            webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                for c in cookies { HTTPCookieStorage.shared.setCookie(c) }
                DispatchQueue.main.async { self.onFinish() }
            }
        }
    }
}
