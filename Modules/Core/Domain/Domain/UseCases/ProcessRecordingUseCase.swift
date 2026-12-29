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

    public func callAsFunction(_ recording: Recording) async throws -> Recording {
        var recording = recording
        if recording.stage == .recorded {
            let audio = try await repository.audioURL(for: recording.id)
            recording.transcript = try await transcriber.transcribe(audio, language: recording.language)
            guard !recording.transcript.isEmpty else { throw DomainError.nothingHeard }
            recording.stage = .transcribed
            try await repository.save(recording)
        }
        if recording.stage == .transcribed {
            recording.digest = try await digester.digest(recording)
            recording.stage = .ready
            try await repository.save(recording)
        }
        return recording
    }
}
