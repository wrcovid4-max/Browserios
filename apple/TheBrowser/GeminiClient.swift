import Foundation

struct GeminiError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Minimal Gemini REST client. Verified against Google's API reference (14 Nov 2026):
/// header `x-goog-api-key`; `POST /v1beta/models/{model}:streamGenerateContent` streams SSE.
/// The `alt=sse` flag and `GET /v1beta/models` follow the public REST convention; confirm on first run.
final class GeminiClient {
    static let base = "https://generativelanguage.googleapis.com"
    static let systemPrompt = "You are Gemini inside TheBrowser, a web browser. Be accurate and concise. " +
        "Only use page content the user attached to this message; if none is attached, say so rather than guessing."
    static let summarise = "Summarise this page in a short paragraph followed by 3-6 key points."
    static let explain = "Explain the selected text clearly, adding context from the page if it helps."
    static let compare = "Compare the attached pages: what they agree on, where they differ, and which is more reliable and why."
    static func translate(to target: String) -> String {
        "Translate the following text into \(target). Keep meaning, tone and formatting. Return only the translation."
    }

    /// Chosen by the developer only (GEMINI_MODEL build setting → Info.plist). Users cannot change it.
    static var builtInModel: String {
        let v = (Bundle.main.object(forInfoDictionaryKey: "GEMINI_MODEL") as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return (v.isEmpty || v.hasPrefix("$(")) ? "gemini-3.8-flash" : v
    }

    private func request(_ path: String, method: String) throws -> URLRequest {
        // Injected at build time (Info.plist ← GEMINI_API_KEY build setting). Users cannot enter their own.
        let raw = (Bundle.main.object(forInfoDictionaryKey: "GEMINI_API_KEY") as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let key = raw.hasPrefix("$(") ? "" : raw
        guard !key.isEmpty else {
            throw GeminiError(message: "Gemini is not configured in this build.")
        }
        var r = URLRequest(url: URL(string: Self.base + path)!)
        r.httpMethod = method
        r.timeoutInterval = 60
        r.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return r
    }

    /// Streams text fragments. Cancel the surrounding Task to stop generation.
    func stream(model: String, system: String?, messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var req = try request("/v1beta/models/\(model):streamGenerateContent?alt=sse", method: "POST")
                    var body: [String: Any] = [
                        "contents": messages.map { ["role": $0.role == "model" ? "model" : "user", "parts": [["text": $0.text]]] },
                    ]
                    if let system, !system.isEmpty { body["systemInstruction"] = ["parts": [["text": system]]] }
                    req.httpBody = try JSONSerialization.data(withJSONObject: body)
                    let (bytes, response) = try await URLSession.shared.bytes(for: req)
                    if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        var text = ""
                        for try await line in bytes.lines { text += line }
                        throw GeminiError(message: Self.errorMessage(text) ?? "Gemini request failed (HTTP \(http.statusCode))")
                    }
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:") else { continue }
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        if payload.isEmpty || payload == "[DONE]" { continue }
                        let t = Self.text(in: payload)
                        if !t.isEmpty { continuation.yield(t) }
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func listModels() async throws -> [String] {
        let (data, response) = try await URLSession.shared.data(for: request("/v1beta/models?pageSize=200", method: "GET"))
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw GeminiError(message: Self.errorMessage(String(data: data, encoding: .utf8) ?? "") ?? "HTTP \(http.statusCode)")
        }
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let models = root?["models"] as? [[String: Any]] ?? []
        return models.compactMap { m -> String? in
            guard let methods = m["supportedGenerationMethods"] as? [String], methods.contains("generateContent"),
                  let name = m["name"] as? String else { return nil }
            let id = name.replacingOccurrences(of: "models/", with: "")
            return id.hasPrefix("gemini") ? id : nil
        }.sorted(by: >)
    }

    private static func text(in payload: String) -> String {
        guard let d = payload.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let cand = (root["candidates"] as? [[String: Any]])?.first,
              let parts = (cand["content"] as? [String: Any])?["parts"] as? [[String: Any]] else { return "" }
        return parts.compactMap { $0["text"] as? String }.joined()
    }

    private static func errorMessage(_ body: String) -> String? {
        guard let d = body.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let err = root["error"] as? [String: Any] else { return nil }
        return err["message"] as? String
    }
}

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Optional private, on-device alternative (Apple Intelligence, Foundation Models, iOS/macOS 26+).
/// Nothing leaves the device. The on-device context window is small, so long pages are truncated.
enum OnDeviceAI {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    static func respond(system: String, prompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            let session = LanguageModelSession(instructions: system)
            let r = try await session.respond(to: String(prompt.prefix(9000)))
            return r.content
        }
        #endif
        throw GeminiError(message: "On-device model isn't available on this device.")
    }
}