import Domain
import Foundation
import Testing
import UIKit
@testable import AIConnect

/// AI Connect's own chat in the page, with tools that run in Swift. In the suite of the other AI tests, because they
/// all use the page's one port and so have to take turns.
extension AIConnectAssistantTests {
    @Test(.timeLimit(.minutes(1))) func theChatUsesTheBooksTools() async throws {
        let assistant = PlayedPage.assistant(answer: """
        (messages) => messages.at(-1).role === 'tool'
          ? say(JSON.stringify(messages.at(-1)).includes('Removed') ? 'It is out.' : 'Nothing happened.')
          : call('remove_passage', { id: 'p-one' })
        """)
        var received: [String] = []

        try await assistant.openChat(Self.chat("b-one")) { name, arguments in
            received.append("\(name) \(try arguments.text("id"))")
            return "Removed passage p-one."
        }
        try await assistant.ask("Take out the workshop")

        try await assistant.waitForChat(toSay: "It is out.")
        #expect(received == ["remove_passage p-one"])
        #expect(try await assistant.chat().contains("Taking out a passage"))
        #expect(try await assistant.page("return String(document.getElementById('connect').hidden)") == "true")
    }

    @Test(.timeLimit(.minutes(1))) func theChatWaitsWhileItsToolWritesOnTheSamePage() async throws {
        let assistant = PlayedPage.assistant(answer: """
        (messages) => messages.at(-1).content === 'Retell it' ? say('Retold')
          : messages.at(-1).role === 'tool'
            ? say(JSON.stringify(messages.at(-1)).includes('Retold') ? 'It is simpler now.' : 'Nothing happened.')
            : call('remove_passage', { id: 'p-one' })
        """)

        try await assistant.openChat(Self.chat("b-one")) { [weak assistant] _, _ in
            try await assistant?.run(WritingTask(system: "", prompt: "Retell it"), onTool: { _, _ in "" }) ?? ""
        }
        try await assistant.ask("Make it simpler")

        try await assistant.waitForChat(toSay: "It is simpler now.")
    }

    @Test(.timeLimit(.minutes(1))) func aChatOpensAlthoughThePagesAddressWasGone() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Hello')")
        try await assistant.start()
        assistant.listener?.cancel()
        while assistant.listener != nil { try await Task.sleep(for: .milliseconds(10)) }

        try await assistant.openChat(Self.chat("b-one")) { _, _ in "" }
        try await assistant.ask("Hi")

        try await assistant.waitForChat(toSay: "Hello")
    }

    @Test(.timeLimit(.minutes(1))) func thePhoneStaysAwakeWhileTheChatIsOpen() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Hello')")

        try await assistant.openChat(Self.chat("b-one")) { _, _ in "" }
        try await assistant.openChat(Self.chat("b-one")) { _, _ in "" }
        #expect(UIApplication.shared.isIdleTimerDisabled)

        assistant.closeChat("b-one")
        assistant.closeChat("b-one")
        #expect(!UIApplication.shared.isIdleTimerDisabled)
    }

    @Test(.timeLimit(.minutes(1))) func twoBooksNeverShareAConversation() async throws {
        let assistant = PlayedPage.assistant(answer: """
        (messages) => say('I know ' + messages.filter((message) => message.role === 'user').length)
        """)
        try await assistant.openChat(Self.chat("b-one")) { _, _ in "" }
        try await assistant.ask("My brother is called Elio")
        try await assistant.waitForChat(toSay: "I know 1")

        assistant.closeChat("b-one")
        try await assistant.openChat(Self.chat("b-two")) { _, _ in "" }
        #expect(try await !assistant.chat().contains("Elio"))
        try await assistant.ask("Hello")
        try await assistant.waitForChat(toSay: "I know 1")

        assistant.closeChat("b-two")
        try await assistant.openChat(Self.chat("b-one")) { _, _ in "" }
        try await assistant.waitForChat(toSay: "Elio")
        try await assistant.ask("And now?")
        try await assistant.waitForChat(toSay: "I know 2")
    }

    @Test(.timeLimit(.minutes(1))) func stopEndsTheToolThatRuns() async throws {
        let assistant = PlayedPage.assistant(answer: "() => call('remove_passage', { id: 'p-one' })")
        let (events, event) = AsyncStream.makeStream(of: String.self)
        try await assistant.openChat(Self.chat("b-one")) { _, _ in
            event.yield("started")
            do { try await Task.sleep(for: .seconds(600)) } catch { event.yield("stopped") }
            return ""
        }
        try await assistant.ask("Take out the workshop")
        var steps = events.makeAsyncIterator()
        #expect(await steps.next() == "started")

        try await assistant.page("document.querySelector('.aic-stop').click();")

        #expect(await steps.next() == "stopped")
    }

    @Test(.timeLimit(.minutes(1))) func closingTheChatEndsItsWorkAndBringsTheConnectPageBack() async throws {
        let assistant = PlayedPage.assistant(answer: "() => call('remove_passage', { id: 'p-one' })")
        let (events, event) = AsyncStream.makeStream(of: String.self)
        try await assistant.openChat(Self.chat("b-one")) { _, _ in
            event.yield("started")
            do { try await Task.sleep(for: .seconds(600)) } catch { event.yield("stopped") }
            return ""
        }
        try await assistant.ask("Take out the workshop")
        var steps = events.makeAsyncIterator()
        #expect(await steps.next() == "started")

        assistant.closeChat("b-one")

        #expect(await steps.next() == "stopped")
        #expect(try await assistant.page("return String(document.getElementById('connect').hidden)") == "false")
        #expect(try await assistant.chat().isEmpty)
    }

    @Test(.timeLimit(.minutes(1))) func aLostPageEndsTheToolItCalled() async throws {
        let assistant = PlayedPage.assistant(answer: "() => call('remove_passage', { id: 'p-one' })")
        let (events, event) = AsyncStream.makeStream(of: String.self)
        try await assistant.openChat(Self.chat("b-one")) { _, _ in
            event.yield("started")
            do { try await Task.sleep(for: .seconds(600)) } catch { event.yield("stopped") }
            return ""
        }
        try await assistant.ask("Take out the workshop")
        var steps = events.makeAsyncIterator()
        #expect(await steps.next() == "started")

        assistant.webViewWebContentProcessDidTerminate(assistant.webView)

        #expect(await steps.next() == "stopped")
    }

    @Test func thePageLoadsNothingFromElsewhere() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Done')")
        try await assistant.start()

        let blocked = try await assistant.page("""
        const blocked = new Promise((done) =>
          document.addEventListener('securitypolicyviolation', (event) => done(event.effectiveDirective)));
        document.body.append(Object.assign(new Image(), { src: 'https://example.com/?story=told' }));
        return await blocked;
        """)

        #expect(blocked == "img-src")
    }

    private static func chat(_ id: String) -> ChatSetup {
        ChatSetup(
            id: id, system: "You talk about book \(id).", tools: [
                WritingTool(name: "remove_passage", description: "Takes a passage out", parameters: [
                    .init(name: "id", kind: .string, description: "The passage id"),
                ]),
            ], toolLabels: ["remove_passage": "Taking out a passage"]
        )
    }
}

extension AIConnectAssistant {
    /// Types a question into the chat and sends it, as the reader would.
    fileprivate func ask(_ question: String) async throws {
        _ = try await webView.callAsyncJavaScript("""
        const until = async (find) => {
          while (!find()) { await new Promise((done) => setTimeout(done, 20)); }
          return find();
        };
        const field = await until(() => document.querySelector('.aic-field-input'));
        Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, 'value').set.call(field, question);
        field.dispatchEvent(new Event('input', { bubbles: true }));
        (await until(() => document.querySelector('.aic-send:not(:disabled)'))).click();
        """, arguments: ["question": question], contentWorld: .page)
    }

    /// What the chat shows.
    fileprivate func chat() async throws -> String {
        try await page("return document.getElementById('chat').innerText;") ?? ""
    }

    fileprivate func waitForChat(toSay text: String) async throws {
        while try await !chat().contains(text) { try await Task.sleep(for: .milliseconds(20)) }
    }
}
