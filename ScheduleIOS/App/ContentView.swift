import SwiftUI
import WebKit

private let appBackground = Color(red: 13 / 255, green: 16 / 255, blue: 23 / 255)   // #0d1017

struct ContentView: View {
    var body: some View {
        ZStack {
            appBackground.ignoresSafeArea()
            // Веб-вью на весь экран (под чёлку и home-индикатор); отступы делает CSS через env(safe-area-inset-*).
            // Клавиатуру не игнорируем: при её появлении вью сжимается и поле остаётся видно.
            WebView()
                .ignoresSafeArea(.container)
        }
    }
}

struct WebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let bg = UIColor(red: 13 / 255, green: 16 / 255, blue: 23 / 255, alpha: 1)

        let controller = WKUserContentController()
        // Сохранённое нативно расписание отдаём странице до её загрузки (index.html читает window.__nativeInitial)
        controller.addUserScript(WKUserScript(source: Bridge.initialScript(),
                                              injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true))
        controller.add(context.coordinator, name: Bridge.handlerName)

        let config = WKWebViewConfiguration()
        config.userContentController = controller

        let web = WKWebView(frame: .zero, configuration: config)
        web.uiDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = bg
        web.allowsLinkPreview = false
        web.allowsBackForwardNavigationGestures = false

        let scroll = web.scrollView
        scroll.backgroundColor = bg
        scroll.contentInsetAdjustmentBehavior = .never   // без чёрных полос: safe area обрабатывает CSS
        scroll.bounces = false                           // как OVER_SCROLL_NEVER на Android
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 1
        scroll.pinchGestureRecognizer?.isEnabled = false // никакого щипка-зума

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: Bridge.handlerName)
    }

    // MARK: - Coordinator: мост JS → Swift и нативные диалоги

    final class Coordinator: NSObject, WKScriptMessageHandler, WKUIDelegate {

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.name == Bridge.handlerName, let json = message.body as? String else { return }
            Bridge.receive(json)
        }

        // confirm() из JS (кнопка «Очистить уроки») — в WKWebView без этого метода всегда возвращает false
        func webView(_ webView: WKWebView,
                     runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo,
                     completionHandler: @escaping (Bool) -> Void) {
            guard let vc = Self.topController(for: webView) else { completionHandler(false); return }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Отмена", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "OK", style: .destructive) { _ in completionHandler(true) })
            vc.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView,
                     runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo,
                     completionHandler: @escaping () -> Void) {
            guard let vc = Self.topController(for: webView) else { completionHandler(); return }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
            vc.present(alert, animated: true)
        }

        private static func topController(for view: UIView) -> UIViewController? {
            var top = view.window?.rootViewController
            while let presented = top?.presentedViewController { top = presented }
            return top
        }
    }
}
