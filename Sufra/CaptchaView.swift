import SwiftUI
import WebKit

/// The Supabase project has CAPTCHA protection switched on for password sign-in,
/// so the app has to hand Supabase a Cloudflare Turnstile token. Turnstile has no
/// native SDK: it must run in a browser document. The sitekey is bound to the web
/// app's origin, so the document is loaded with that origin.
struct CaptchaView: UIViewRepresentable {
    var reloadToken: Int
    var onToken: (String) -> Void
    var onError: (String) -> Void
    var onStatus: (String) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let ucc = WKUserContentController()
        ucc.add(context.coordinator, name: "ts")
        config.userContentController = ucc
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.isOpaque = false
        wv.backgroundColor = .clear
        wv.scrollView.isScrollEnabled = false
        wv.navigationDelegate = context.coordinator
        context.coordinator.webView = wv
        context.coordinator.start()
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.reloadToken != reloadToken {
            context.coordinator.reloadToken = reloadToken
            context.coordinator.start()
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "ts")
        uiView.stopLoading()
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var parent: CaptchaView
        weak var webView: WKWebView?
        var reloadToken = 0

        private var delivered = false
        private var didFallback = false
        private var timer: Timer?

        init(_ parent: CaptchaView) {
            self.parent = parent
            self.reloadToken = parent.reloadToken
        }

        func start() {
            delivered = false
            didFallback = false
            timer?.invalidate()
            parent.onStatus("html")
            webView?.loadHTMLString(Self.html(siteKey: Config.turnstileSiteKey), baseURL: Config.captchaOrigin)
            // No timeout-driven fallback: the widget may simply be waiting for the
            // visitor to tick the box. Only a real error replaces the document.
            timer = Timer.scheduledTimer(withTimeInterval: 40, repeats: false) { [weak self] _ in
                guard let self, !self.delivered else { return }
                self.parent.onStatus("waiting")
            }
        }

        /// If the widget refuses a string-loaded document, load a real page from the
        /// allowed origin and put the widget into it.
        private func fallback() {
            guard !delivered, !didFallback else { return }
            didFallback = true
            parent.onStatus("fallback")
            webView?.load(URLRequest(url: Config.captchaOrigin))
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.onStatus("page")
            guard didFallback, !delivered else { return }
            webView.evaluateJavaScript(Self.injectScript(siteKey: Config.turnstileSiteKey)) { _, _ in }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.onStatus("fail")
            parent.onError("webview: \(error.localizedDescription)")
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? String else { return }
            if body.hasPrefix("log:") {
                parent.onStatus(String(body.dropFirst(4)))
                return
            }
            if body.hasPrefix("err:") {
                parent.onStatus("err " + body)
                parent.onError(body)
                fallback()
                return
            }
            guard !body.isEmpty else { return }
            delivered = true
            timer?.invalidate()
            parent.onStatus("token")
            parent.onToken(body)
        }

        static func html(siteKey: String) -> String {
            """
            <!doctype html><html dir="rtl"><head>
            <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
            <style>html,body{margin:0;padding:0;background:#FFFFFF;height:100%;display:flex;align-items:center;justify-content:center;border-radius:12px}</style>
            <script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" async defer></script>
            </head><body><div id="w"></div>
            <script>
            function post(m){try{window.webkit.messageHandlers.ts.postMessage(String(m))}catch(e){}}
            window.onerror=function(m){post('log:jserr '+m)};
            function boot(){
              if(!window.turnstile){setTimeout(boot,200);return}
              post('log:api-ready');
              try{
                turnstile.render('#w',{sitekey:'\(siteKey)',language:'ar',theme:'light',
                  callback:function(t){post(t)},
                  'error-callback':function(e){post('err:'+e)},
                  'timeout-callback':function(){post('err:timeout')}});
                post('log:rendered');
              }catch(e){post('err:'+e)}
            }
            boot();
            </script></body></html>
            """
        }

        static func injectScript(siteKey: String) -> String {
            """
            (function(){
              try{
                function post(m){try{window.webkit.messageHandlers.ts.postMessage(String(m))}catch(e){}}
                var id='sofra-ts-host';
                var host=document.getElementById(id);
                if(!host){
                  host=document.createElement('div');
                  host.id=id;
                  host.style.cssText='position:fixed;left:0;right:0;bottom:10px;display:flex;justify-content:center;z-index:2147483647';
                  document.body.appendChild(host);
                }
                function boot(){
                  if(!window.turnstile){setTimeout(boot,200);return}
                  post('log:api-ready-injected');
                  try{
                    turnstile.render(host,{sitekey:'\(siteKey)',language:'ar',theme:'light',
                      callback:function(t){post(t)},
                      'error-callback':function(e){post('err:'+e)}});
                    post('log:rendered-injected');
                  }catch(e){post('err:'+e)}
                }
                if(window.turnstile){boot()}
                else{
                  var s=document.createElement('script');
                  s.src='https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
                  s.onload=boot;
                  document.head.appendChild(s);
                }
              }catch(e){}
            })();
            """
        }
    }
}
