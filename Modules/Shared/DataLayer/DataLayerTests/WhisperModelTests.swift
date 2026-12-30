import CoreML
import Domain
import Foundation
import os
import PreviewSupport
import Testing
import WhisperKit
@testable import DataLayer

struct WhisperModelTests {
    private let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private let gate = PlayedGate()

    init() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    @Test func aModelWhoseDownloadWasCutShortIsNotReady() async throws {
        let model = WhisperModel(root: root, variant: "small")
        try FileManager.default.createDirectory(
            at: WhisperDownload.folder(of: "small", in: root), withIntermediateDirectories: true
        )

        #expect(await !model.isReady)
    }

    @Test(.timeLimit(.minutes(1)))
    func everyoneWaitsForOneDownloadAndSeesItsProgress() async throws {
        let downloads = Log<Int>()
        let model = makeModel { [gate] report in
            downloads.add(1)
            report(0.4)
            await gate.pass()
        }
        let (first, second) = (Log<Double>(), Log<Double>())
        async let one = model.folder { first.add($0) }
        await gate.reached()
        await first.wait { $0.contains(0.4) }

        async let two = model.folder { second.add($0) }
        await second.wait { !$0.isEmpty }
        // Not from 0 again: the second caller learns at once how far the download is.
        #expect(second.all.first == 0.4)
        await gate.open()

        #expect(try await one == two)
        #expect(downloads.all.count == 1)
        #expect(await model.isReady)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingOneCallerLeavesTheDownloadToTheOthers() async throws {
        let model = makeModel { [gate] _ in await gate.pass() }
        let impatient = Task { try await model.folder() }
        await gate.reached()

        impatient.cancel()
        await #expect(throws: CancellationError.self) { try await impatient.value }
        await gate.open()

        _ = try await model.folder()
        #expect(await model.isReady)
    }

    @Test func aFailedDownloadSaysWhyAndCanBeTriedAgain() async throws {
        let attempts = Log<Int>()
        let model = makeModel { _ in
            attempts.add(1)
            if attempts.all.count == 1 { throw DomainError.diskFull }
        }

        await #expect(throws: DomainError.diskFull) { try await model.folder() }
        #expect(await !model.isReady)

        _ = try await model.folder()
        #expect(await model.isReady)
    }

    /// Its files were damaged after the download.
    @Test func aModelThatNoLongerLoadsIsFetchedAgain() async throws {
        let fetches = Log<Int>()
        let model = makeModel { _ in fetches.add(1) }
        _ = try await model.folder()

        await #expect(throws: DomainError.speechModelNotReady) { _ = try await model.load() }

        #expect(await !model.isReady)
        _ = try await model.folder()
        #expect(fetches.all.count == 2)
    }

    /// A download keeps the files it has, so a damaged one has to go. On a device where the model never loads, that
    /// must not become a download for every story that waits.
    @Test func filesThatMakeNoModelAreThrownAwayOnce() async throws {
        let files = root.appending(path: "models")
        let downloads = Log<Int>()
        let model = makeModel { _ in
            if !FileManager.default.fileExists(atPath: files.path) {
                try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
                downloads.add(1)
            }
            throw DomainError.speechModelNotReady
        }

        for _ in 1...6 {
            await #expect(throws: DomainError.speechModelNotReady) { try await model.folder() }
        }

        #expect(downloads.all.count == 2)
    }

    /// The recording that waits for the model did nothing wrong, so it goes on once the model works.
    @Test(arguments: [
        (WhisperError.modelsUnavailable() as any Error, DomainError.speechModelNotReady),
        (NSError(domain: MLModelErrorDomain, code: 0), .speechModelNotReady),
        (URLError(.notConnectedToInternet), .speechModelMissing),
        (CocoaError(.fileWriteOutOfSpace), .diskFull),
    ])
    func aModelThatDoesNotLoadIsAPassingFailure(error: any Error, failure: DomainError) {
        #expect(WhisperDownload.explained(error) == failure)
        #expect(failure.isPassing)
    }

    private func makeModel(_ fetch: @escaping WhisperModel.Fetch) -> WhisperModel {
        WhisperModel(root: root, variant: "small", fetch: fetch)
    }
}

/// What callbacks said, in order.
private final class Log<Value: Sendable>: Sendable {
    private let values = OSAllocatedUnfairLock(initialState: [Value]())

    var all: [Value] { values.withLock { $0 } }

    func add(_ value: Value) {
        values.withLock { $0.append(value) }
    }

    func wait(until isDone: ([Value]) -> Bool) async {
        // Ends with the test's time limit, too.
        while !isDone(all), !Task.isCancelled { await Task.yield() }
    }
}
