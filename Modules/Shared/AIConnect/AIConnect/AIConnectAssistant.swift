import Domain
import Foundation
import Network
import Observation
import WebKit

/// Writes with the reader's own AI account, through TensorPass's AI Connect SDK.
///
/// The SDK is JavaScript, so it runs in one web view this class owns. The reader sees that page only in "Connect your
/// AI". For everything else Swift sends a `WritingTask` in, the SDK runs the conversation, and each tool call comes
/// back here.
@Observable
public final class AIConnectAssistant: NSObject, WritingAssistant {
    public private(set) var connection = AIConnection.unknown
    /// The provider's sign-in window, shown over the page while it is open.
    private(set) var signInWindow: WKWebView?

    @ObservationIgnored let webView: WKWebView
    @ObservationIgnored private let files: () throws -> [String: LoopbackServer.File]
    @ObservationIgnored private var listener: NWListener?
    @ObservationIgnored private var starting: Task<Void, any Error>?
    @ObservationIgnored private var pageLoad: CheckedContinuation<Void, any Error>?
    @ObservationIgnored private var toolHandlers: [String: ToolHandler] = [:]

    /// `siteKey` is the TensorPass key that lets readers use a TensorPass plan. Without it they can connect OpenRouter.
    public convenience init(siteKey: String?) {
        self.init(files: { try AIPageFiles.bundled(siteKey: siteKey) })
    }

    init(files: @escaping () throws -> [String: LoopbackServer.File], userScripts: [WKUserScript] = []) {
        self.files = files
        let configuration = WKWebViewConfiguration()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        userScripts.forEach(configuration.userContentController.addUserScript)
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 600), configuration: configuration)
        super.init()
        let bridge = ScriptBridge(owner: self)
        configuration.userContentController.addScriptMessageHandler(bridge, contentWorld: .page, name: "retoldTool")
        configuration.userContentController.addScriptMessageHandler(bridge, contentWorld: .page, name: "retoldEvent")
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear
    }

    /// The network stack keeps a running listener alive, so its port would stay taken after this object is gone.
    isolated deinit {
        listener?.cancel()
    }

    /// Loads the page once, which is what finds an account that was connected before; `connection` then tells. Later
    /// calls wait for the same load, and a failed load can be tried again.
    public func start() async throws {
        if let starting {
            return try await starting.value
        }
        let task = Task { try await loadPage() }
        starting = task
        do {
            try await task.value
        } catch {
            starting = nil
            throw error
        }
    }

    public func run(_ task: WritingTask, onTool: @escaping ToolHandler) async throws -> String {
        try await start()
        let id = task.id.uuidString
        toolHandlers[id] = onTool
        defer { toolHandlers[id] = nil }
        let payload = try AITaskPayload(task).json()
        let reply = try await withTaskCancellationHandler {
            try await webView.callAsyncJavaScript(
                "return JSON.stringify(await window.retold.run(JSON.parse(task)));",
                arguments: ["task": payload], contentWorld: .page
            )
        } onCancel: {
            Task { @MainActor [weak self] in self?.cancel(id) }
        }
        try Task.checkCancellation()
        guard let text = reply as? String else { throw WritingError.failed("The AI page gave no answer") }
        return try JSONDecoder().decode(AITaskReply.self, from: Data(text.utf8)).answer()
    }

    func closeSignIn() {
        signInWindow = nil
    }

    fileprivate func received(_ message: WKScriptMessage) -> Result<String, WritingError> {
        guard message.frameInfo.isMainFrame, message.webView === webView,
              let body = message.body as? [String: Any] else {
            return .failure(.failed("Unexpected message"))
        }
        if message.name == "retoldEvent" {
            if body["kind"] as? String == "state",
               let data = try? JSONSerialization.data(withJSONObject: body),
               let state = try? JSONDecoder().decode(AIConnection.self, from: data) {
                connection = state
            }
            return .success("")
        }
        guard let task = body["task"] as? String, let name = body["name"] as? String,
              let arguments = body["arguments"] as? String, let handler = toolHandlers[task] else {
            return .failure(.failed("This task has ended"))
        }
        do {
            return .success(try handler(name, try ToolArguments(json: arguments)))
        } catch let WritingError.badArguments(reason) {
            return .failure(.badArguments(reason))
        } catch {
            return .failure(.failed(error.localizedDescription))
        }
    }

    private func cancel(_ id: String) {
        webView.callAsyncJavaScript(
            "window.retold.cancel(id);", arguments: ["id": id], in: nil, in: .page, completionHandler: nil
        )
    }

    private func loadPage() async throws {
        if listener == nil {
            listener = try await LoopbackServer(files: files()).start()
        }
        guard let url = URL(string: LoopbackServer.origin + "/index.html") else { return }
        try await withCheckedThrowingContinuation { continuation in
            pageLoad = continuation
            webView.load(URLRequest(url: url))
        }
    }

    private func finishLoad(_ result: Result<Void, any Error>) {
        pageLoad?.resume(with: result)
        pageLoad = nil
    }
}

extension AIConnectAssistant: WKNavigationDelegate {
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
        guard webView === self.webView else { return }
        starting = nil
        connection = .unknown
        finishLoad(.failure(WritingError.failed("The AI page stopped")))
    }
}

extension AIConnectAssistant: WKUIDelegate {
    /// AI Connect opens its sign-in with `window.open` and waits on this page for the answer, so the window has to be
    /// a second web view. Loading it in this one would lose the page that waits.
    public func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        let window = WKWebView(frame: webView.bounds, configuration: configuration)
        window.uiDelegate = self
        window.navigationDelegate = self
        signInWindow = window
        return window
    }

    public func webViewDidClose(_ webView: WKWebView) {
        if webView === signInWindow { closeSignIn() }
    }
}

/// Receives the page's messages without keeping the assistant alive: the web view's configuration holds its handlers
/// strongly.
private final class ScriptBridge: NSObject, WKScriptMessageHandlerWithReply {
    private weak var owner: AIConnectAssistant?

    init(owner: AIConnectAssistant) {
        self.owner = owner
    }

    func userContentController(
        _ controller: WKUserContentController, didReceive message: WKScriptMessage
    ) async -> (Any?, String?) {
        switch owner?.received(message) {
        case .success(let text): (text, nil)
        case .failure(.badArguments(let reason)), .failure(.failed(let reason)): (nil, reason)
        case .failure, nil: (nil, "Retold is not available")
        }
    }
}
