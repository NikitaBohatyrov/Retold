import AIConnect
import DataLayer
import Domain
import Foundation
import Library
import PreviewSupport

/// Builds what the app runs on. Only this file knows which implementation stands behind a protocol.
struct AppContainer {
    let recordings: RecordingStore
    let books: BookStore
    let recorder: any VoiceRecorder
    let player: any VoicePlayer
    let write: WriteBookUseCase
    let aiConnect: AIConnectAssistant
    let speech: SpeechSetup

    static func make() -> AppContainer {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-mock") { return mock() }
        #endif
        return live()
    }

    private static func live() -> AppContainer {
        let repository = LiveRecordingRepository()
        let aiConnect = makeAIConnect()
        let transcription = DeviceTranscription()
        return AppContainer(
            recordings: RecordingStore(repository: repository, process: ProcessRecordingUseCase(
                repository: repository, transcriber: transcription, digester: OnDeviceDigester()
            )),
            books: BookStore(repository: LiveBookRepository()),
            recorder: LiveVoiceRecorder(), player: LiveVoicePlayer(), write: WriteBookUseCase(assistant: aiConnect),
            aiConnect: aiConnect, speech: SpeechSetup(models: transcription)
        )
    }

    /// `TensorPassSiteKey` in Info.plist lets readers use a TensorPass plan. It is public, and empty by default.
    private static func makeAIConnect() -> AIConnectAssistant {
        let siteKey = Bundle.main.object(forInfoDictionaryKey: "TensorPassSiteKey") as? String
        return AIConnectAssistant(siteKey: siteKey)
    }

    #if DEBUG
    /// Sample stories and a played AI. `-disconnected` leaves the real AI in place, which asks for an account.
    private static func mock() -> AppContainer {
        let repository = InMemoryRecordingRepository(SampleStories.recordings)
        let isPlayed = !ProcessInfo.processInfo.arguments.contains("-disconnected")
        let aiConnect = isPlayed ? AIConnectAssistant.played() : makeAIConnect()
        return AppContainer(
            recordings: RecordingStore(repository: repository, process: ProcessRecordingUseCase(
                repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
            )),
            books: BookStore(repository: InMemoryBookRepository([SampleStories.book])),
            recorder: PlayedVoiceRecorder(), player: PlayedVoicePlayer(),
            write: WriteBookUseCase(assistant: isPlayed ? SampleStories.assistant() : aiConnect),
            aiConnect: aiConnect, speech: SpeechSetup(models: PlayedSpeechModels())
        )
    }
    #endif
}
