import Foundation

/// The steps of the introduction. One small story runs through all of them.
enum OnboardingStep: Int, CaseIterable, Identifiable {
    case language, tell, shape, hold, connect

    var id: Self { self }

    var next: OnboardingStep? { Self(rawValue: rawValue + 1) }

    var title: String {
        switch self {
        case .language: String(localized: "Your life, told by you")
        case .tell: String(localized: "Talk as you would to a friend")
        case .shape: String(localized: "Choose how it sounds")
        case .hold: String(localized: "It becomes a book")
        case .connect: String(localized: "Who writes it down?")
        }
    }

    var text: String {
        switch self {
        case .language: String(localized: """
            Tell stories out loud, and Retold makes a book of them. Which language will you tell them in?
            """)
        case .tell: String(localized: """
            Ten minutes today, five on Thursday. Every story is written down on this device, with a note of what it's \
            about.
            """)
        case .shape: String(localized: """
            Pick another tone and see the page change. Nothing goes into your book until you keep it.
            """)
        case .hold: String(localized: """
            Tap the cover to open it. Page through it, tap a paragraph to hear yourself tell it, or print it.
            """)
        case .connect: String(localized: """
            AI Connect by TensorPass does, with an account of your own. Only the words of the stories you choose are \
            sent, never your voice.
            """)
        }
    }
}
