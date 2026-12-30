import Domain
import Foundation
import Observation
import Testing
import UIKit
import WebKit
@testable import AIConnect

/// What the AI connection does when something stops, breaks or is left halfway. In the suite of the other AI tests,
/// because they all use the page's one port and so have to take turns.
extension AIConnectAssistantTests {
    @Test(.timeLimit(.minutes(1))) func stoppingWhileTheAccountIsCheckedAsksNothing() async throws {
        // The account is known only once this lookup ends, and it never does.
        let assistant = PlayedPage.assistant(answer: "() => say('Done')")
        try await assistant.start()
        try await assistant.page("""
        window.fetch = ((played) => (input, init) => String(input.url ?? input).endsWith('/chat/completions')
          ? played(input, init) : new Promise(() => {}))(window.fetch);
        """)

        let run = Task { try await assistant.run(WritingTask(system: "", prompt: "Write"), onTool: { _, _ in "" }) }
        await Task.yield()
        run.cancel()

        await #expect(throws: CancellationError.self) { try await run.value }
        #expect(try await assistant.page("return String(window.asked)") == "0")
    }

    @Test func anAnswerGivenOnTheLastStepIsUnfinished() async throws {
        let assistant = PlayedPage.assistant(answer: """
        (messages) => messages.at(-1).role === 'tool' && JSON.stringify(messages.at(-1)).includes('no tool calls left')
          ? say('I did not get to the end') : call('add_act', { title: 'More' })
        """)
        let tool = WritingTool(name: "add_act", description: "Adds an act", parameters: [])
        var calls = 0

        await #expect(throws: WritingError.unfinished) {
            try await assistant.run(WritingTask(system: "", prompt: "Write", tools: [tool], maxSteps: 3)) { _, _ in
                calls += 1
                return "Added"
            }
        }
        #expect(calls == 2)
    }

    @Test func aRevokedAccountAsksToConnectAgain() async throws {
        let assistant = PlayedPage.assistant(answer: "() => refuse(401, { error: { message: 'No such key' } })")

        await #expect(throws: WritingError.notConnected) {
            try await assistant.run(WritingTask(system: "", prompt: "Write"), onTool: { _, _ in "" })
        }
    }

    @Test(.timeLimit(.minutes(1))) func leavingASignInLetsTheNextTaskSayWhatIsMissing() async throws {
        let assistant = AIConnectAssistant(
            files: { try AIPageFiles.bundled(siteKey: PlayedPage.siteKey) },
            userScripts: [PlayedPage.script(PlayedPage.quiet)]
        )
        try await assistant.start()
        try await assistant.page("await window.retold.state(); document.querySelector('#actions button').click();")
        for await window in Observations({ assistant.signInWindow }) where window != nil { break }

        assistant.leaveSignIn()

        let clock = ContinuousClock()
        let waited = await clock.measure {
            await #expect(throws: WritingError.notConnected) {
                try await assistant.run(WritingTask(system: "", prompt: "Write"), onTool: { _, _ in "" })
            }
        }
        #expect(waited < .seconds(10))
        #expect(assistant.signInWindow == nil)
    }

    @Test func thePageCannotBeReplaced() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Done')")
        try await assistant.start()

        // The same server under another name, so only the policy can be what stops it.
        try await assistant.page("""
        location.href = 'http://127.0.0.1:47931/index.html';
        await new Promise((done) => setTimeout(done, 500));
        """)

        #expect(assistant.webView.url?.host() == "localhost")
        #expect(try await assistant.run(WritingTask(system: "", prompt: "Write"), onTool: { _, _ in "" }) == "Done")
    }

    @Test(.timeLimit(.minutes(1))) func thePagesAddressComesBackAfterItWasTaken() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Done')")
        try await assistant.start()
        let first = try #require(assistant.listener)
        first.cancel()
        while assistant.listener != nil { try await Task.sleep(for: .milliseconds(10)) }

        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        while assistant.listener == nil { try await Task.sleep(for: .milliseconds(10)) }

        #expect(assistant.listener !== first)
        #expect(try await assistant.page("return String((await fetchReal('/callback.html')).status)") == "200")
    }

    @Test(.timeLimit(.minutes(1))) func anAddressThatOnlySeemsToAnswerIsReplacedToo() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Done')")
        try await assistant.start()
        let first = try #require(assistant.listener)

        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        while assistant.listener == nil { try await Task.sleep(for: .milliseconds(10)) }

        #expect(assistant.listener !== first)
        #expect(try await assistant.page("return String((await fetchReal('/callback.html')).status)") == "200")
    }

    @Test func aPageLostInTheBackgroundComesBackAtANewAddress() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Done')")
        try await assistant.start()
        let first = try #require(assistant.listener)

        assistant.webViewWebContentProcessDidTerminate(assistant.webView)
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)

        #expect(try await assistant.run(WritingTask(system: "", prompt: "Write"), onTool: { _, _ in "" }) == "Done")
        #expect(assistant.listener !== first)
    }

    @Test func aPageThatDoesNotOpenIsNotTheAccountsFault() async {
        let assistant = AIConnectAssistant(files: { throw CocoaError(.fileNoSuchFile) })

        await #expect(throws: WritingError.pageNotOpened) {
            try await assistant.run(WritingTask(system: "", prompt: "Write"), onTool: { _, _ in "" })
        }
    }

    @Test func thePhoneStaysAwakeOnlyWhileTheAIWrites() async throws {
        let assistant = PlayedPage.assistant(answer: """
        (messages) => messages.at(-1).role === 'tool' ? say('Done') : call('add_act', { title: 'More' })
        """)
        let tool = WritingTool(name: "add_act", description: "Adds an act", parameters: [])
        var wasAwake = false

        _ = try await assistant.run(WritingTask(system: "", prompt: "Write", tools: [tool])) { _, _ in
            wasAwake = UIApplication.shared.isIdleTimerDisabled
            return "Added"
        }

        #expect(wasAwake)
        #expect(!UIApplication.shared.isIdleTimerDisabled)
    }

    @Test func aPageThatWasLostIsLoadedAgain() async throws {
        let assistant = PlayedPage.assistant(answer: "() => say('Done')")
        try await assistant.start()

        assistant.webViewWebContentProcessDidTerminate(assistant.webView)

        #expect(assistant.pageLosses == 1)
        #expect(try await assistant.run(WritingTask(system: "", prompt: "Write"), onTool: { _, _ in "" }) == "Done")
    }

    @Test(arguments: [
        ("account_signed_out", WritingError.notConnected), ("account_key_invalid", .notConnected),
        ("account_removed", .notConnected), ("no_account", .notConnected), ("account_no_credit", .outOfCredit),
        ("plan_inactive", .outOfCredit), ("plan_budget_spent", .outOfCredit), ("account_limit", .busy),
        ("provider_unreachable", .offline), ("answer_interrupted", .interrupted), ("site_tools_failed", .failed("why")),
    ])
    func theSDKsFailuresAreUnderstood(code: String, error: WritingError) {
        #expect(throws: error) { try AITaskReply(ok: false, code: code, message: "why").answer() }
    }
}
