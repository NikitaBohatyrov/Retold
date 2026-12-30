import Domain
import Foundation

/// The files of the AI page (built from `AIPage/`), with the configuration the page reads on load.
nonisolated enum AIPageFiles {
    static func bundled(siteKey: String?, in bundle: Bundle = .module) throws -> [String: LoopbackServer.File] {
        let types = ["html": "text/html", "js": "text/javascript", "css": "text/css"]
        var files: [String: LoopbackServer.File] = [:]
        // The build names the scripts that the page's parts share, so all there are get served.
        for (kind, type) in types {
            for source in bundle.urls(forResourcesWithExtension: kind, subdirectory: nil) ?? [] {
                files["/\(source.lastPathComponent)"] = LoopbackServer.File(
                    type: "\(type); charset=utf-8", body: try Data(contentsOf: source)
                )
            }
        }
        guard files["/index.html"] != nil else { throw WritingError.failed("The AI page is missing in the app") }
        // Life stories are private and free answers may train models, so a build has to ask for them.
        let config: [String: Any] = ["siteKey": siteKey ?? "", "freeAnswers": false]
        let json = try JSONSerialization.data(withJSONObject: config)
        files["/config.js"] = LoopbackServer.File(
            type: "text/javascript; charset=utf-8", body: Data("window.retoldConfig = ".utf8) + json + Data(";".utf8)
        )
        return files
    }
}
