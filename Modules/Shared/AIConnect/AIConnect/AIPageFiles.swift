import Domain
import Foundation

/// The files of the AI page (built from `AIPage/`), with the configuration the page reads on load.
nonisolated enum AIPageFiles {
    static func bundled(siteKey: String?, in bundle: Bundle = .module) throws -> [String: LoopbackServer.File] {
        let types = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8"]
        var files: [String: LoopbackServer.File] = [:]
        for name in ["index.html", "callback.html", "bridge.js", "callback.js"] {
            let url = URL(filePath: name)
            guard let source = bundle.url(
                forResource: url.deletingPathExtension().lastPathComponent, withExtension: url.pathExtension
            ) else {
                throw WritingError.failed("Missing \(name) in the app")
            }
            files["/\(name)"] = LoopbackServer.File(
                type: types[url.pathExtension] ?? "text/plain", body: try Data(contentsOf: source)
            )
        }
        // Life stories are private and free answers may train models, so a build has to ask for them.
        let config: [String: Any] = ["siteKey": siteKey ?? "", "freeAnswers": false]
        let json = try JSONSerialization.data(withJSONObject: config)
        files["/config.js"] = LoopbackServer.File(
            type: "text/javascript; charset=utf-8", body: Data("window.retoldConfig = ".utf8) + json + Data(";".utf8)
        )
        return files
    }
}
