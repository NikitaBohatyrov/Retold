#if DEBUG
/// Holds played work until a test lets it go on, so a test decides what happens in between instead of waiting.
public actor PlayedGate {
    private var isOpen = false
    private var arrivals = 0
    private var inside: [CheckedContinuation<Void, Never>] = []
    private var watching: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []

    public init() {}

    /// Waits here until the gate is open. Cancelling the work does not open it.
    public func pass() async {
        arrivals += 1
        for watcher in watching where watcher.count <= arrivals { watcher.continuation.resume() }
        watching.removeAll { $0.count <= arrivals }
        guard !isOpen else { return }
        await withCheckedContinuation { inside.append($0) }
    }

    /// Returns once work has come to the gate `count` times.
    public func reached(_ count: Int = 1) async {
        guard arrivals < count else { return }
        await withCheckedContinuation { watching.append((count, $0)) }
    }

    public func open() {
        isOpen = true
        inside.forEach { $0.resume() }
        inside = []
    }
}
#endif
