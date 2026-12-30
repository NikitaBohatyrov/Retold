import Foundation
import WebKit

extension AIConnectAssistant: WKNavigationDelegate {
    /// The page gets the reader's stories and answers for their account, so nothing else may take its place. A site
    /// opened from it, as a sign-in is, could otherwise send it anywhere.
    public func webView(
        _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .cancel }
        if LoopbackServer.serves(url) { return .allow }
        // The only window the chat opens is the one where a plan is paid for.
        if webView !== self.webView, isChatOpen, let page = PaymentPage(url) {
            paymentPage = page
            signInWindow = nil
            return .cancel
        }
        let isSignIn = webView !== self.webView && (url.scheme == "https" || url.absoluteString == "about:blank")
        return isSignIn ? .allow : .cancel
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
        if webView === self.webView { finishLoad(.success(())) }
    }

    public func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation?, withError error: any Error
    ) {
        if webView === self.webView { finishLoad(.failure(error)) }
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation?, withError error: any Error) {
        if webView === self.webView { finishLoad(.failure(error)) }
    }

    /// iOS may end the page's process in the background. The next task loads the page again; the sign-in is kept.
    public func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if webView === self.webView { pageWasLost() }
    }
}

extension AIConnectAssistant: WKUIDelegate {
    /// AI Connect opens its sign-in with `window.open` and waits on this page for the answer, so the window has to be
    /// a second web view. Loading it in this one would lose the page that waits.
    public func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // A link in the chat has an address from the start. A sign-in gets its own once the window is there.
        if webView === self.webView, let url = navigationAction.request.url, url.scheme == "https" {
            openOutside(url)
            return nil
        }
        let window = WKWebView(frame: webView.bounds, configuration: configuration)
        window.uiDelegate = self
        window.navigationDelegate = self
        signInWindow = window
        return window
    }

    public func webViewDidClose(_ webView: WKWebView) {
        if webView === signInWindow { signInWindow = nil }
    }
}
