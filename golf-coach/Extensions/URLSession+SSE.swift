import Foundation

struct SSEEvent: Sendable {
    let name: String?
    let data: String
}

enum SSEError: Error {
    case nonHTTPResponse
    case badStatus(Int, String)
}

extension URLSession {
    func sseEvents(for request: URLRequest) -> AsyncThrowingStream<SSEEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await self.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        throw SSEError.nonHTTPResponse
                    }
                    guard (200..<300).contains(http.statusCode) else {
                        var snippet = ""
                        for try await byte in bytes.prefix(512) {
                            snippet.append(Character(UnicodeScalar(byte)))
                        }
                        throw SSEError.badStatus(http.statusCode, snippet)
                    }

                    var eventName: String?
                    var dataLines: [String] = []

                    func flush() {
                        guard !dataLines.isEmpty else { return }
                        let combined = dataLines.joined(separator: "\n")
                        continuation.yield(SSEEvent(name: eventName, data: combined))
                        eventName = nil
                        dataLines.removeAll(keepingCapacity: true)
                    }

                    for try await rawLine in bytes.lines {
                        let line = rawLine.hasSuffix("\r") ? String(rawLine.dropLast()) : rawLine
                        if line.isEmpty {
                            flush()
                            continue
                        }
                        if line.hasPrefix(":") { continue }
                        if line.hasPrefix("event:") {
                            flush()
                            eventName = String(line.dropFirst("event:".count)).trimmingCharacters(in: .whitespaces)
                            continue
                        }
                        if line.hasPrefix("data:") {
                            let value = String(line.dropFirst("data:".count))
                            let trimmed = value.hasPrefix(" ") ? String(value.dropFirst()) : value
                            dataLines.append(trimmed)
                            continue
                        }
                    }
                    flush()
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
