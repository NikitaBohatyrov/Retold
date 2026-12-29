import Domain
import Foundation
import Network
import WebKit

/// Serves the bundled AI page to the app's own web view at `http://localhost:<port>`.
///
/// AI Connect needs a real web origin: it keeps the sign-in in that origin's storage and site keys work on `https`
/// domains and on localhost only. The port is fixed because another port is another origin, and the reader would have
/// to sign in again. It listens on the loopback interface, so nothing outside this device can reach it.
nonisolated final class LoopbackServer: Sendable {
    struct File: Sendable {
        let type: String
        let body: Data
    }

    static let port: UInt16 = 47_931
    static let origin = "http://localhost:\(port)"

    private let files: [String: File]
    private let queue = DispatchQueue(label: "com.retold.loopback")

    /// Whether a page address is one of ours.
    static func serves(_ url: URL) -> Bool {
        url.scheme == "http" && url.host() == "localhost" && url.port == Int(port)
    }

    @MainActor static func isOrigin(_ origin: WKSecurityOrigin) -> Bool {
        origin.protocol == "http" && origin.host == "localhost" && origin.port == Int(port)
    }

    init(files: [String: File]) {
        self.files = files
    }

    /// Starts listening and returns the listener once it is ready. The caller keeps it alive, and `onStop` tells when
    /// it ended.
    func start(onStop: @escaping @Sendable (NWListener) -> Void) async throws -> NWListener {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        parameters.allowLocalEndpointReuse = true
        guard let port = NWEndpoint.Port(rawValue: Self.port) else { throw WritingError.failed("Invalid port") }
        let listener = try NWListener(using: parameters, on: port)
        listener.newConnectionHandler = { [self] connection in
            connection.start(queue: queue)
            receive(on: connection, buffer: Data())
        }
        let states = AsyncStream<NWListener.State> { continuation in
            listener.stateUpdateHandler = { [weak listener] state in
                continuation.yield(state)
                switch state {
                case .failed, .cancelled: if let listener { onStop(listener) }
                default: break
                }
            }
        }
        listener.start(queue: queue)
        for await state in states {
            switch state {
            case .ready: return listener
            case .failed(let error), .waiting(let error):
                listener.cancel()
                throw error
            default: continue
            }
        }
        throw CancellationError()
    }

    /// The answer to a request's first line, such as `GET /index.html HTTP/1.1`.
    func response(to requestLine: String) -> Data {
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET" else {
            return Self.message(status: "405 Method Not Allowed", file: nil)
        }
        let path = parts[1].prefix { $0 != "?" && $0 != "#" }
        let file = files[path == "/" ? "/index.html" : String(path)]
        return Self.message(status: file == nil ? "404 Not Found" : "200 OK", file: file)
    }

    private func receive(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [self] data, _, isComplete, error in
            let request = buffer + (data ?? Data())
            let headersEnded = request.range(of: Data("\r\n\r\n".utf8)) != nil
            guard headersEnded else {
                if isComplete || error != nil || request.count > 65_536 {
                    connection.cancel()
                } else {
                    receive(on: connection, buffer: request)
                }
                return
            }
            let firstLine = String(decoding: request.prefix { $0 != 13 }, as: UTF8.self)
            connection.send(content: response(to: firstLine), completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private static func message(status: String, file: File?) -> Data {
        let body = file?.body ?? Data()
        let head = """
        HTTP/1.1 \(status)\r
        Content-Type: \(file?.type ?? "text/plain")\r
        Content-Length: \(body.count)\r
        Cache-Control: no-store\r
        X-Content-Type-Options: nosniff\r
        Connection: close\r
        \r

        """
        return Data(head.utf8) + body
    }
}
