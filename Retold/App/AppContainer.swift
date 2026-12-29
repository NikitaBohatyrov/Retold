import AIConnect
import DataLayer
import Domain
import Foundation
import Library

/// Builds what the app runs on. Only this file knows which implementation stands behind a protocol.
struct AppContainer {
    let recordings: RecordingStore
    let books: BookStore
    let recorder: any VoiceRecorder
    let player: any VoicePlayer
    let assistant: AIConnectAssistant
    let languages: () async -> [String]

    static func live() -> AppContainer {
        let repository = LiveRecordingRepository()
        let siteKey = Bundle.main.object(forInfoDictionaryKey: "TensorPassSiteKey") as? String
        return AppContainer(
            recordings: RecordingStore(repository: repository, process: ProcessRecordingUseCase(
                repository: repository, transcriber: SpeechTranscription(), digester: OnDeviceDigester()
            )),
            books: BookStore(repository: LiveBookRepository()),
            recorder: LiveVoiceRecorder(), player: LiveVoicePlayer(), assistant: AIConnectAssistant(siteKey: siteKey),
            languages: SpeechTranscription.languages
        )
    }
}
