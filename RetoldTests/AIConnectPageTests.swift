import Domain
import Foundation
import Testing
@testable import AIConnect

/// What a reader finds under "AI Connect". In the suite of the other AI tests, because they all use the page's one port
/// and so have to take turns.
extension AIConnectAssistantTests {
    @Test(.timeLimit(.minutes(1))) func tensorPassIsTheOnlyWayToSignIn() async throws {
        let assistant = AIConnectAssistant(
            files: { try AIPageFiles.bundled(siteKey: PlayedPage.siteKey) },
            userScripts: [PlayedPage.script(PlayedPage.quiet)]
        )

        try await assistant.start()

        try await assistant.waitForPage(toSay: "Continue with TensorPass")
        #expect(try await assistant.buttons() == "Continue with TensorPass")
    }

    @Test(.timeLimit(.minutes(1))) func anAccountWithoutAPlanIsLedToOne() async throws {
        let assistant = Self.signedIn(subscription: """
        { status: 'none', plan: null, levels: [], plans: [
          { id: 'light', name: 'Light', levels: ['quick'], price: { amount: 500, currency: 'USD' } }
        ] }
        """)

        try await assistant.start()
        try await assistant.waitForPage(toSay: "Choose Light, $5.00 a month")
        try await assistant.page("document.querySelector('#actions button').click()")

        while assistant.paymentPage == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(assistant.paymentPage?.url.absoluteString == "https://pay.example/light")
        #expect(assistant.signInWindow == nil)
    }

    @Test(.timeLimit(.minutes(1))) func aPlanIsFoundOnTheWayBackFromPaying() async throws {
        let assistant = Self.signedIn(subscription: "{ status: window.paid ? 'active' : 'none', plan: null, plans: [] }")
        try await assistant.start()
        try await assistant.waitForPage(toSay: "Choose a plan")

        try await assistant.page("window.paid = true")
        assistant.leavePayment()

        try await assistant.waitForPage(toSay: "your plan is active")
    }

    /// The chat opens its window empty and sends it to the payment page later.
    @Test(.timeLimit(.minutes(1))) func aPlanChosenInTheChatIsPaidForOnTensorPasssPage() async throws {
        let assistant = PlayedPage.assistant(answer: "() => refuse(402, { error: { code: 'plan_inactive' } })")
        try await assistant.openChat(ChatSetup(id: "b-one", system: "", tools: []), onTool: { _, _ in "" })

        try await assistant.page("window.open('', '_blank').location.href = 'https://pay.example/light'")

        while assistant.paymentPage == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(assistant.paymentPage?.url.absoluteString == "https://pay.example/light")
        #expect(assistant.signInWindow == nil)
    }

    private static func signedIn(subscription: String) -> AIConnectAssistant {
        AIConnectAssistant(files: { try AIPageFiles.bundled(siteKey: PlayedPage.siteKey) }, userScripts: [
            PlayedPage.script(PlayedPage.signedIn + """
            window.fetch = async (input) => {
              const address = String(input.url ?? input);
              if (address.endsWith('/subscription')) { return new Response(JSON.stringify(\(subscription))); }
              if (address.endsWith('/billing-page')) { return new Response('{"url":"https://pay.example/light"}'); }
              return new Response('{}', { status: 404 });
            };
            """),
        ])
    }
}

extension AIConnectAssistant {
    fileprivate func buttons() async throws -> String? {
        try await page("return [...document.querySelectorAll('#actions button')].map((b) => b.textContent).join()")
    }

    fileprivate func waitForPage(toSay text: String) async throws {
        while try await page("return document.getElementById('connect').innerText")?.contains(text) != true {
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
