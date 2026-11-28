import SwiftUI
import WebKit
import CoreMotion
import UIKit

struct PhoneLinkWeb: UIViewRepresentable {
    let url: URL
    var onChangePC: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        let uc = WKUserContentController()
        uc.add(context.coordinator, name: "haptic")
        uc.add(context.coordinator, name: "changePC")
        cfg.userContentController = uc
        let web = WKWebView(frame: .zero, configuration: cfg)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.navigationDelegate = context.coordinator
        context.coordinator.web = web
        context.coordinator.startMotion()
        web.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        coordinator.stopMotion()
        web.configuration.userContentController.removeAllScriptMessageHandlers()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: PhoneLinkWeb
        weak var web: WKWebView?
        private let motion = CMMotionManager()
        private let light = UIImpactFeedbackGenerator(style: .light)
        private let heavy = UIImpactFeedbackGenerator(style: .heavy)

        init(_ parent: PhoneLinkWeb) {
            self.parent = parent
            light.prepare(); heavy.prepare()
        }

        // Taptic Engine haptics requested by the page
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            switch m.name {
            case "haptic":
                if (m.body as? String) == "heavy" { heavy.impactOccurred(); heavy.prepare() }
                else { light.impactOccurred(); light.prepare() }
            case "changePC":
                DispatchQueue.main.async { self.parent.onChangePC() }
            default: break
            }
        }

        // Gyro / gravity -> page (same maths as the browser version, calibrate + invert still apply)
        func startMotion() {
            guard motion.isDeviceMotionAvailable else { return }
            motion.deviceMotionUpdateInterval = 1.0 / 60.0
            motion.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in
                guard let g = d?.gravity else { return }
                self?.web?.evaluateJavaScript("window.plMotion&&plMotion(\(g.x),\(g.y))", completionHandler: nil)
            }
        }
        func stopMotion() { motion.stopDeviceMotionUpdates() }

        // Your PC makes its own certificate: trust it, but only for the PC address you typed in.
        func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge,
                     completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
            let ps = challenge.protectionSpace
            if ps.authenticationMethod == NSURLAuthenticationMethodServerTrust,
               let trust = ps.serverTrust, ps.host == parent.url.host {
                completionHandler(.useCredential, URLCredential(trust: trust))
            } else {
                completionHandler(.performDefaultHandling, nil)
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let html = """
            <body style="background:#0e1013;color:#e8eaed;font-family:-apple-system;text-align:center;padding-top:40px">
            <h2>Can't reach your PC</h2><p style="color:#9aa0a6">Check that PhoneLink is running on the PC, both are on the same Wi-Fi, and the address is right.</p>
            <button style="font-size:17px;padding:12px 22px;border-radius:12px;border:0;background:#2f6bff;color:#fff" onclick="location.href='\(parent.url.absoluteString)'">Retry</button>
            <button style="font-size:17px;padding:12px 22px;border-radius:12px;border:0;background:#232932;color:#fff;margin-left:10px" onclick="webkit.messageHandlers.changePC.postMessage(1)">Change PC</button>
            </body>
            """
            webView.loadHTMLString(html, baseURL: nil)
        }
    }
}
