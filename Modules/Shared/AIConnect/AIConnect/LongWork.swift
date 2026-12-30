import UIKit

/// Keeps the phone awake while the AI writes, which takes minutes in which nobody touches the screen. A locked phone
/// suspends the app, and the answer that was on its way is lost and has to be paid for again.
///
/// It also asks iOS for the short time it grants an app that was left, so that a look at a message ends nothing.
final class LongWork {
    private var running = 0
    private var background = UIBackgroundTaskIdentifier.invalid

    func begin() {
        running += 1
        guard running == 1 else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        renew()
    }

    /// Asks for the time again, which iOS grants anew each time the app was in front.
    func renew() {
        guard running > 0, background == .invalid else { return }
        background = UIApplication.shared.beginBackgroundTask(withName: "Writing") { [weak self] in
            self?.leaveBackground()
        }
    }

    func end() {
        running -= 1
        guard running == 0 else { return }
        UIApplication.shared.isIdleTimerDisabled = false
        leaveBackground()
    }

    /// iOS ends an app that keeps its background time past the limit.
    private func leaveBackground() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }
}
