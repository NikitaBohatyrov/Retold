import Domain
import Foundation
import Network
import Observation
import OSLog
import UIKit
import WebKit

/// Writes with the reader's own AI account, through TensorPass's AI Connect SDK.
///
/// The SDK is JavaScript, so it runs in one web view this class owns. The reader sees that page only in "AI
/// Connect" and in the chat. For everything else Swift sends a `WritingTask` in, the SDK runs the conversation, and each tool call comes
/// back here.
@Observable
public final class AIConnectAssistant: NSObject, WritingAssistant {
    public internal(set) var connection = AIConnection.unknown
    /// The provider's sign-in window, shown over the page while it is open.
    var signInWindow: WKWebView?
    /// Where TensorPass takes the payment for a plan, while the reader is there.
    var paymentPage: PaymentPage?
    /// Counts the times iOS ended the page's process, so that a screen showing the page can load it again.
    private(set) var pageLosses = 0

    @ObservationIgnored let webView: WKWebView
    @ObservationIgnored private(set) var listener: NWListener?
    @ObservationIgnored private let files: () throws -> [String: LoopbackServer.File]
    @ObservationIgnored private var starting: Task<Void, any Error>?
    @ObservationIgnored private var pageLoad: CheckedContinuation<Void, any Error>?
    @ObservationIgnored private var toolHandlers: [String: ChatToolHandler] = [:]
    /// The tool calls the page waits for, so that it can stop them.
    @ObservationIgnored private var toolCalls: [String: Task<String, any Error>] = [:]
    @ObservationIgnored private let longWork = LongWork()
    @ObservationIgnored private(set) var isChatOpen = false
    /// Opens a link from the chat in Safari.
    @ObservationIgnored var openOutside: (URL) -> Void = { UIApplication.shared.open($0) }
    @ObservationIgnored private let log = Logger(subsystem: "com.retold.app", category: "ai")

    /// `siteKey` is the TensorPass key that lets readers sign in and use their TensorPass plan. Without it
    /// nobody can sign in.
    public convenience init(siteKey: String?) {
        self.init(files: { try AIPageFiles.bundled(siteKey: siteKey) }, dataStore: .default())
    }

    /// The page keeps the sign-in in `dataStore`. Unless told otherwise that is one of its own, gone with this object,
    /// so that tests never touch the account of whoever runs them.
    init(
        files: @escaping () throws -> [String: LoopbackServer.File], userScripts: [WKUserScript] = [],
        dataStore: WKWebsiteDataStore = .nonPersistent()
    ) {
        self.files = files
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = dataStore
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
        NotificationCenter.default.addObserver(
            self, selector: #selector(cameToForeground), name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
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
            // The next try gets a new address too, in case this one is why the page did not load.
            closeAddress()
            throw error
        }
    }

    public func run(_ task: WritingTask, onTool: @escaping ToolHandler) async throws -> String {
        longWork.begin()
        defer { longWork.end() }
        do { try await start() } catch where !(error is CancellationError) { throw WritingError.pageNotOpened }
        // From here to the call nothing waits, so a Stop comes either before the page knows the task or after.
        try Task.checkCancellation()
        let id = task.id.uuidString
        toolHandlers[id] = { try onTool($0, $1) }
        defer { toolHandlers[id] = nil }
        let payload = try AITaskPayload(task).json()
        let reply = try await withTaskCancellationHandler {
            do {
                return try await webView.callAsyncJavaScript(
                    "return JSON.stringify(await window.retold.run(JSON.parse(task)));",
                    arguments: ["task": payload], contentWorld: .page
                )
            } catch let error as WKError where error.code == .webContentProcessTerminated {
                throw WritingError.interrupted
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.tellPage("cancel", id) }
        }
        try Task.checkCancellation()
        guard let text = reply as? String else { throw WritingError.failed("The AI page gave no answer") }
        return try JSONDecoder().decode(AITaskReply.self, from: Data(text.utf8)).answer()
    }

    /// Puts the chat on the page in place of "AI Connect". A conversation the reader had about the same thing
    /// is still there.
    func openChat(_ setup: ChatSetup, onTool: @escaping ChatToolHandler) async throws {
        try await start()
        // The chat is a script of its own, which the page fetches only now.
        try await serve()
        try Task.checkCancellation()
        toolHandlers[setup.id] = onTool
        // The page writes its answers by itself, so the phone stays awake for as long as the chat is open.
        if !isChatOpen { longWork.begin() }
        isChatOpen = true
        scaleChat()
        _ = try await webView.callAsyncJavaScript(
            "await window.retold.openChat(JSON.parse(chat));", arguments: ["chat": try AIChatPayload(setup).json()],
            contentWorld: .page
        )
    }

    /// The page scales as a whole, since the sizes in AI Connect's chat do not follow the phone's text size.
    func scaleChat() {
        // Beyond this a line holds two or three words.
        tellPage("scale", String(Double(min(UIFontMetrics.default.scaledValue(for: 100) / 100, 1.9))))
    }

    /// Takes the chat off the page, which also stops the answer it is giving.
    func closeChat(_ id: String) {
        toolHandlers[id] = nil
        for (call, work) in toolCalls where call.hasPrefix(id + ":") { work.cancel() }
        if isChatOpen { longWork.end() }
        isChatOpen = false
        tellPage("closeChat")
    }

    /// Leaves a sign-in whose window is still open. The page has to know, or it would wait for the answer.
    ///
    /// A window that closed by itself has brought its answer, and the page is trading that for the account. Nothing may
    /// be cancelled then.
    func leaveSignIn() {
        guard signInWindow != nil else { return }
        signInWindow = nil
        tellPage("cancelSignIn")
    }

    /// The page looks at the plan again, which the reader may have paid for.
    func leavePayment() { tellPage("returned") }

    /// Makes sure the page's address answers, which a sign-in needs to come back to.
    func serve() async throws {
        guard listener == nil else { return }
        let started = try await LoopbackServer(files: files()).start { [weak self] stopped in
            Task { @MainActor in
                if self?.listener === stopped { self?.listener = nil }
            }
        }
        // Another call may have been faster.
        if listener == nil { listener = started } else { started.cancel() }
    }

    func finishLoad(_ result: Result<Void, any Error>) {
        pageLoad?.resume(with: result)
        pageLoad = nil
    }

    func pageWasLost() {
        starting = nil
        connection = .unknown
        signInWindow = nil
        pageLosses += 1
        // Nobody is left to take their answers, or to stop them.
        toolCalls.values.forEach { $0.cancel() }
        finishLoad(.failure(WritingError.failed("The AI page stopped")))
    }

    /// The result of a tool the page calls for a task.
    func callTool(_ body: [String: Any]) async throws(WritingError) -> String {
        guard let task = body["task"] as? String, let name = body["name"] as? String,
              let arguments = body["arguments"] as? String, let handler = toolHandlers[task] else {
            throw .failed("This task has ended")
        }
        let work = Task { try await handler(name, try ToolArguments(json: arguments)) }
        let call = body["call"] as? String ?? UUID().uuidString
        toolCalls[call] = work
        defer { toolCalls[call] = nil }
        do {
            return try await work.value
        } catch let error as WritingError {
            throw error
        } catch {
            throw .failed(error.localizedDescription)
        }
    }

    func stopTool(_ call: String) { toolCalls[call]?.cancel() }

    private func tellPage(_ function: String, _ argument: String = "") {
        webView.callAsyncJavaScript(
            "window.retold?.[name](argument);", arguments: ["name": function, "argument": argument], in: nil, in: .page,
            completionHandler: nil
        )
    }

    /// iOS takes a listening socket away from an app it suspends, and does not always say so. A reader who left for
    /// Mail to get a sign-in code would come back to an address that no longer answers.
    @objc private func cameToForeground() {
        longWork.renew()
        closeAddress()
        guard starting != nil else { return }
        tellPage("returned")
        Task {
            do { try await serve() } catch { log.error("The AI page's address is gone: \(error)") }
        }
    }

    private func closeAddress() {
        listener?.cancel()
        listener = nil
    }

    private func loadPage() async throws {
        try await serve()
        guard let url = URL(string: LoopbackServer.origin + "/index.html") else { return }
        try await withCheckedThrowingContinuation { continuation in
            pageLoad = continuation
            webView.load(URLRequest(url: url))
        }
        // WebKit calls a page finished before its modules have run.
        _ = try await webView.callAsyncJavaScript("await import('/bridge.js');", contentWorld: .page)
    }
}
