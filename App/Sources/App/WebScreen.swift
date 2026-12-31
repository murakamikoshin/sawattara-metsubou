import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// 島と画面を出すWebView。中身は全部アプリに入っていて、通信しない。
struct WebScreen: UIViewRepresentable {
    let model: AppModel

    func makeCoordinator() -> Coordinator { Coordinator(model) }

    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(context.coordinator, forURLScheme: "metsubou-app")
        c.userContentController.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "app")
        c.mediaTypesRequiringUserActionForPlayback = []
        c.allowsInlineMediaPlayback = true
        let w = WKWebView(frame: .zero, configuration: c)
        w.isOpaque = false
        w.backgroundColor = .white
        w.scrollView.backgroundColor = .white
        w.scrollView.isScrollEnabled = false
        w.scrollView.contentInsetAdjustmentBehavior = .never
        w.allowsLinkPreview = false
        w.navigationDelegate = context.coordinator
        context.coordinator.web = w
        model.emit = { [weak c = context.coordinator] in c?.send($0) }
        context.coordinator.load()
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandlerWithReply, WKURLSchemeHandler, WKNavigationDelegate {
        let model: AppModel
        weak var web: WKWebView?
        private static let home = URL(string: "metsubou-app://local/index.html")!
        /// フォルダは元の名前(Web/dist の dist)でアプリに入る。project.yml の name は Xcode での見え方だけ
        private let root = Bundle.main.url(forResource: "dist", withExtension: nil)!

        init(_ m: AppModel) { model = m }

        func load() { web?.load(URLRequest(url: Self.home)) }

        func send(_ e: [String: Any]) {
            web?.callAsyncJavaScript("fromNative(e)", arguments: ["e": e], in: nil, in: .page, completionHandler: nil)
        }

        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage, replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
            guard let b = m.body as? [String: Any], let name = b["name"] as? String else { return replyHandler(nil, "bad message") }
            Task { @MainActor in replyHandler(await model.handle(name, b), nil) }
        }

        func webView(_ w: WKWebView, start t: any WKURLSchemeTask) {
            let u = t.request.url!, file = root.appendingPathComponent(u.path).standardizedFileURL
            guard file.path.hasPrefix(root.standardizedFileURL.path), let d = try? Data(contentsOf: file) else {
                return t.didFailWithError(URLError(.fileDoesNotExist))
            }
            let type = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            t.didReceive(HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type + (type.hasPrefix("text") ? "; charset=utf-8" : ""), "Content-Length": String(d.count)])!)
            t.didReceive(d)
            t.didFinish()
        }
        func webView(_ w: WKWebView, stop t: any WKURLSchemeTask) {}

        /// 画面の部分だけがメモリ不足などで落ちたら作り直す。判定とタイマーは動き続けている
        func webViewWebContentProcessDidTerminate(_ w: WKWebView) {
            model.webReady = false
            load()
        }

        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
            a.request.url?.scheme == Self.home.scheme ? .allow : .cancel
        }
    }
}

/// タイマー中に画面全体を覆い、触れた瞬間を拾う。画面(Web)の調子に左右されないようにネイティブで受ける。
struct TouchShield: UIViewRepresentable {
    let onTouch: (CGPoint) -> Void

    func makeUIView(context: Context) -> Shield { let v = Shield(); v.onTouch = onTouch; return v }
    func updateUIView(_ v: Shield, context: Context) { v.onTouch = onTouch }

    final class Shield: UIView {
        var onTouch: ((CGPoint) -> Void)?
        override init(frame: CGRect) { super.init(frame: frame); isMultipleTouchEnabled = true }
        required init?(coder: NSCoder) { fatalError() }
        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { if let p = t.first?.location(in: nil) { onTouch?(p) } }
    }
}
