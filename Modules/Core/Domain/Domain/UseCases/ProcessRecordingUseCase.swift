import Foundation

/// Takes a recording from sound to a summary. Each stage is saved, so work an interruption stopped goes on from
/// where it was.
public struct ProcessRecordingUseCase: Sendable {
    let repository: any RecordingRepository
    let transcriber: any Transcriber
    let digester: any Digester

    public init(repository: any RecordingRepository, transcriber: any Transcriber, digester: any Digester) {
        self.repository = repository
        self.transcriber = transcriber
        self.digester = digester
    }

    /// Returns the recording as far as it got, with its failure if it could not be finished. Cancelled work has none.
    ///
    /// `onModelDownload` gets the share of the speech model that is there, when it has to be downloaded first, and nil
    /// once nothing has to be waited for.
    public func callAsFunction(
        _ recording: Recording, onModelDownload: @escaping @Sendable (Double?) -> Void = { _ in }
    ) async -> Recording {
        var recording = recording
        do {
            recording.failure = nil
            if recording.stage == .recorded {
                try await transcriber.prepare(recording.language) { onModelDownload($0) }
                onModelDownload(nil)
                try await transcribe(&recording)
            }
            if recording.stage == .transcribed { try await summarise(&recording) }
        } catch is CancellationError where Task.isCancelled {
            return recording
        } catch {
            recording.failure = await failure(of: recording, after: error)
            recording.attempts = 0
            // On a full disk this fails too. The list still shows the failure until the app closes.
            try? await repository.save(recording)
        }
        return recording
    }

    private func transcribe(_ recording: inout Recording) async throws {
        try await countAttempt(at: &recording)
        let audio = try await repository.audioURL(for: recording.id)
        let transcript = try await transcriber.transcribe(audio, language: recording.language)
        // A recogniser may answer a cancellation with the part it had. That is never the whole story.
        try Task.checkCancellation()
        guard !transcript.isEmpty else { throw DomainError.nothingHeard }
        recording.transcript = transcript
        recording.stage = .transcribed
        recording.attempts = 0
        try await repository.save(recording)
    }

    private func summarise(_ recording: inout Recording) async throws {
        try await countAttempt(at: &recording)
        let digest = try await digester.digest(recording)
        try Task.checkCancellation()
        recording.digest = digest
        recording.stage = .ready
        recording.attempts = 0
        try await repository.save(recording)
    }

    /// Saved before the work starts, so work that ends the whole app is noticed on the next launch.
    private func countAttempt(at recording: inout Recording) async throws {
        recording.attempts += 1
        try await repository.save(recording)
    }

    /// Each recogniser has its own error for a sound it can't open. When the device is locked, that is no failure of
    /// the recording, and it goes on later.
    private func failure(of recording: Recording, after error: any Error) async -> DomainError {
        let failure = DomainError(error, otherwise: .transcriptionFailed)
        guard failure == .transcriptionFailed, recording.stage == .recorded else { return failure }
        return await repository.canOpenSound(of: recording.id) ? failure : .deviceLocked
    }
}
