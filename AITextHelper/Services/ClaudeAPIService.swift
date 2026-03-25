import Foundation

class OpenAIAPIService: NSObject, URLSessionDataDelegate {
    private let apiKey: String
    private let model: String
    private let maxTokens: Int

    private var dataTask: URLSessionDataTask?
    private var session: URLSession?
    private var buffer: String = ""
    private var currentEventType: String?

    var onToken: ((String) -> Void)?
    var onComplete: (() -> Void)?
    var onError: ((APIError) -> Void)?

    enum APIError: LocalizedError {
        case networkError(String)
        case authError
        case rateLimited(retryAfter: Int?)
        case serverError(String)
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .networkError(let msg): return "Network error: \(msg)"
            case .authError: return "Invalid API key. Check your key in Settings."
            case .rateLimited(let retry):
                if let seconds = retry {
                    return "Rate limited. Retrying in \(seconds) seconds..."
                }
                return "Rate limited. Please wait a moment."
            case .serverError(let msg): return "Server error: \(msg)"
            case .invalidResponse: return "Invalid response from API."
            }
        }
    }

    init(apiKey: String, model: String, maxTokens: Int) {
        self.apiKey = apiKey
        self.model = model
        self.maxTokens = maxTokens
        super.init()
    }

    func sendRequest(systemPrompt: String, userMessage: String, temperature: Double) {
        let url = URL(string: "https://api.openai.com/v1/responses")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "model": model,
            "max_output_tokens": maxTokens,
            "temperature": temperature,
            "stream": true,
            "instructions": systemPrompt,
            "input": userMessage
        ]

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        session = URLSession(configuration: config, delegate: self, delegateQueue: .main)
        dataTask = session?.dataTask(with: request)
        dataTask?.resume()
    }

    func cancel() {
        dataTask?.cancel()
        dataTask = nil
        session?.invalidateAndCancel()
        session = nil
    }

    // MARK: - URLSessionDataDelegate

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        if let httpResponse = response as? HTTPURLResponse {
            switch httpResponse.statusCode {
            case 200:
                completionHandler(.allow)
            case 401:
                onError?(.authError)
                completionHandler(.cancel)
            case 429:
                let retryAfter = httpResponse.value(forHTTPHeaderField: "retry-after").flatMap(Int.init)
                onError?(.rateLimited(retryAfter: retryAfter))
                completionHandler(.cancel)
            default:
                onError?(.serverError("HTTP \(httpResponse.statusCode)"))
                completionHandler(.cancel)
            }
        } else {
            completionHandler(.allow)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let text = String(data: data, encoding: .utf8) else { return }
        buffer += text

        while let lineEnd = buffer.range(of: "\n") {
            let line = String(buffer[buffer.startIndex..<lineEnd.lowerBound])
            buffer = String(buffer[lineEnd.upperBound...])
            processSSELine(line)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            if (error as NSError).code != NSURLErrorCancelled {
                onError?(.networkError(error.localizedDescription))
            }
        }
    }

    private func processSSELine(_ line: String) {
        // SSE format: "event: <type>" followed by "data: <json>"
        if line.hasPrefix("event: ") {
            currentEventType = String(line.dropFirst(7))
            return
        }

        guard line.hasPrefix("data: ") else { return }
        let jsonString = String(line.dropFirst(6))

        guard let data = jsonString.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }

        let eventType = currentEventType ?? json["type"] as? String ?? ""

        switch eventType {
        case "response.output_text.delta":
            if let delta = json["delta"] as? String {
                onToken?(delta)
            }
        case "response.completed":
            onComplete?()
        case "error":
            if let message = json["message"] as? String {
                onError?(.serverError(message))
            } else if let error = json["error"] as? [String: Any],
                      let message = error["message"] as? String {
                onError?(.serverError(message))
            }
        default:
            break
        }

        currentEventType = nil
    }
}
