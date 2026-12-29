import Domain
import Foundation
import Observation
import Testing
import WebKit
@testable import AIConnect

/// Runs the real page and the real AI Connect SDK in a web view. Only the provider's network answer is played.
@Suite(.serialized)
struct AIConnectAssistantTests {
    @Test func aPageWithNoAccountReportsNotConnected() async throws {
        let assistant = AIConnectAssistant(
            files: { try AIPageFiles.bundled(siteKey: nil) }, userScripts: [Self.script("localStorage.clear();")]
        )

        await #expect(throws: WritingError.notConnected) {
            try await assistant.run(WritingTask(system: "", prompt: "Hello"), onTool: { _, _ in "" })
        }
        #expect(!assistant.connection.canAnswer)
    }

    @Test func aToolCallReachesSwiftAndItsResultReachesTheModel() async throws {
        let assistant = AIConnectAssistant(
            files: { try AIPageFiles.bundled(siteKey: nil) }, userScripts: [Self.script(Self.playedProvider)]
        )
        let tool = WritingTool(name: "add_passage", description: "Adds a passage", parameters: [
            .init(name: "text", kind: .string, description: "The passage"),
        ])
        var received: [String] = []

        let answer = try await assistant.run(
            WritingTask(system: "You write books.", prompt: "Write", tools: [tool])
        ) { name, arguments in
            received.append("\(name): \(try arguments.text("text"))")
            return "saved as 7f3a"
        }

        #expect(received == ["add_passage: The workshop smelled of pine."])
        #expect(answer == "Done, tool said saved")
        #expect(assistant.connection.canAnswer)
    }

    /// The page tells it shortly after it has loaded, with no task run and nothing tapped.
    @Test(.timeLimit(.minutes(1))) func aSignInThatWasKeptIsFoundByLoadingThePage() async throws {
        let assistant = AIConnectAssistant(
            files: { try AIPageFiles.bundled(siteKey: nil) }, userScripts: [Self.script(Self.playedProvider)]
        )
        #expect(!assistant.connection.canAnswer)

        try await assistant.start()

        for await canAnswer in Observations({ assistant.connection.canAnswer }) where canAnswer { return }
        Issue.record("The kept sign-in was not found")
    }

    private static func script(_ source: String) -> WKUserScript {
        WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    /// A made-up OpenRouter sign-in, whose first answer calls the tool and whose second reads the result.
    private static let playedProvider = """
    localStorage.clear();
    localStorage.setItem('aiconnect:web-account', JSON.stringify({ account: 'openrouter', key: 'test-not-a-key' }));
    const sse = (deltas) => new Response(deltas.map((d) => 'data: ' + JSON.stringify(d) + '\\n\\n').join('')
      + 'data: [DONE]\\n\\n', { status: 200, headers: { 'content-type': 'text/event-stream' } });
    window.fetch = async (input, init) => {
      if (!String(input.url ?? input).endsWith('/chat/completions')) { return new Response('{}', { status: 404 }); }
      const last = JSON.parse(init.body).messages.at(-1);
      if (last.role !== 'tool') {
        return sse([{ model: 'test', choices: [{ index: 0, delta: { role: 'assistant', tool_calls: [{ index: 0,
          id: 'call_1', type: 'function', function: { name: 'add_passage',
          arguments: '{"text":"The workshop smelled of pine."}' } }] }, finish_reason: 'tool_calls' }] }]);
      }
      const said = JSON.stringify(last.content).includes('saved as 7f3a') ? 'saved' : 'nothing';
      return sse([{ model: 'test', choices: [{ index: 0, delta: { role: 'assistant',
        content: 'Done, tool said ' + said }, finish_reason: 'stop' }] }]);
    };
    """
}
