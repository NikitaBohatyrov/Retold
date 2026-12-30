import WebKit
@testable import AIConnect

/// The real AI page with a made-up TensorPass sign-in, and a provider that answers each request with what `answer`, a
/// JavaScript function of the request's messages, gives.
enum PlayedPage {
    static let siteKey = "tpk_test"
    /// The SDK tells TensorPass of each page that loads with a site key, which a test must not do.
    static let quiet = "navigator.sendBeacon = () => true;"
    static let signedIn = quiet + """
    localStorage.setItem('aiconnect:web-account', JSON.stringify({
      account: 'tensorpass', accessToken: 'test', refreshToken: 'test', expiresAt: Date.now() + 1e10
    }));
    """

    static func assistant(answer: String) -> AIConnectAssistant {
        AIConnectAssistant(files: { try AIPageFiles.bundled(siteKey: siteKey) }, userScripts: [script("""
        \(signedIn)
        window.asked = 0;
        window.fetchReal = window.fetch.bind(window);
        const say = (text) => ({ delta: { role: 'assistant', content: text }, finish_reason: 'stop' });
        const call = (name, args) => ({ finish_reason: 'tool_calls', delta: { role: 'assistant', tool_calls: [
          { index: 0, id: 'call_' + window.asked, type: 'function',
            function: { name, arguments: JSON.stringify(args) } }
        ] } });
        const refuse = (status, body) => new Response(JSON.stringify(body ?? {}), { status });
        const answer = \(answer);
        window.fetch = async (input, init) => {
          if (!String(input.url ?? input).endsWith('/chat/completions')) { return refuse(404); }
          window.asked += 1;
          const said = await answer(JSON.parse(init.body).messages, init.signal);
          if (said instanceof Response) { return said; }
          const event = { model: 'test', choices: [{ index: 0, ...said }] };
          return new Response('data: ' + JSON.stringify(event) + '\\n\\ndata: [DONE]\\n\\n',
            { status: 200, headers: { 'content-type': 'text/event-stream' } });
        };
        """)])
    }

    static func script(_ source: String) -> WKUserScript {
        WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }
}

extension AIConnectAssistant {
    /// Runs JavaScript in the page, to look at it or to do what its reader would.
    @discardableResult
    func page(_ script: String) async throws -> String? {
        try await webView.callAsyncJavaScript(script, contentWorld: .page) as? String
    }
}
