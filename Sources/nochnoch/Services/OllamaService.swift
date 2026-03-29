import Foundation

struct LLMTaskSuggestion: Equatable, Sendable {
    var title: String?
    var assignedDay: Date?
    var priority: TaskPriority?
    var category: String?
    var reason: String?

    var isEmpty: Bool {
        title == nil
            && assignedDay == nil
            && priority == nil
            && category == nil
    }
}

struct OllamaAvailability: Equatable, Sendable {
    let isAvailable: Bool
    let modelName: String?
    let message: String
}

actor OllamaService {
    private let baseURL: URL
    private let session: URLSession
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    private let preferredModels = [
        "llama3.2:3b",
        "qwen2.5:3b",
        "phi4-mini:3.8b",
    ]

    init(baseURL: URL = URL(string: "http://127.0.0.1:11434")!, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
        decoder.dateDecodingStrategy = .iso8601
        encoder.dateEncodingStrategy = .iso8601
    }

    func availability() async -> OllamaAvailability {
        do {
            let tags = try await listModels()
            guard let model = preferredModels.first(where: tags.contains) ?? tags.first else {
                return OllamaAvailability(
                    isAvailable: false,
                    modelName: nil,
                    message: "Ollama is running, but no model is installed. Run `ollama pull llama3.2:3b`."
                )
            }

            return OllamaAvailability(
                isAvailable: true,
                modelName: model,
                message: "AI suggestions are available with \(model)."
            )
        } catch {
            return OllamaAvailability(
                isAvailable: false,
                modelName: nil,
                message: "Ollama is unavailable. Tasks still save locally. Start Ollama and install `llama3.2:3b` to enable AI organization."
            )
        }
    }

    func suggestTask(
        for text: String,
        selectedDay: Date,
        visibleWeek: [Date]
    ) async -> LLMTaskSuggestion? {
        do {
            let models = try await listModels()
            guard let model = preferredModels.first(where: models.contains) ?? models.first else {
                return nil
            }

            let prompt = buildPrompt(text: text, selectedDay: selectedDay, visibleWeek: visibleWeek)
            let request = GenerateRequest(model: model, prompt: prompt, stream: false)
            let response = try await postJSON("/api/generate", requestBody: request, responseType: GenerateResponse.self)
            return try parseSuggestion(from: response.response)
        } catch {
            return nil
        }
    }

    private func listModels() async throws -> [String] {
        let response = try await getJSON("/api/tags", responseType: TagsResponse.self)
        return response.models.map(\.name)
    }

    private func buildPrompt(text: String, selectedDay: Date, visibleWeek: [Date]) -> String {
        let formatter = ISO8601DateFormatter()
        let selectedDayString = formatter.string(from: selectedDay)
        let visibleWeekString = visibleWeek.map(formatter.string(from:)).joined(separator: ", ")

        return """
        You organize a personal todo item into structured fields.
        Return JSON only with this shape:
        {
          "title": "short rewritten title or null",
          "assigned_day_iso8601": "ISO-8601 day string or null",
          "priority": "none|low|medium|high",
          "category": "short category or null",
          "reason": "one sentence summary"
        }

        Rules:
        - Keep the title concise.
        - Only assign assigned_day_iso8601 if the text clearly refers to a day in the visible week.
        - If the date is unclear or outside the visible week, return null for assigned_day_iso8601.
        - Keep category short.

        Selected day: \(selectedDayString)
        Visible week: \(visibleWeekString)
        Raw task: \(text)
        """
    }

    private func parseSuggestion(from rawResponse: String) throws -> LLMTaskSuggestion {
        let data = Data(rawResponse.utf8)
        let decoded = try decoder.decode(DecodedSuggestion.self, from: data)

        let assignedDay = decoded.assignedDayISO8601.flatMap { ISO8601DateFormatter().date(from: $0) }
        let priority = decoded.priority.flatMap(TaskPriority.init(rawValue:))

        return LLMTaskSuggestion(
            title: decoded.title,
            assignedDay: assignedDay,
            priority: priority == TaskPriority.none ? nil : priority,
            category: decoded.category,
            reason: decoded.reason
        )
    }

    private func getJSON<Response: Decodable>(_ path: String, responseType: Response.Type) async throws -> Response {
        let url = baseURL.appending(path: path)
        let (data, _) = try await session.data(from: url)
        return try decoder.decode(responseType, from: data)
    }

    private func postJSON<Request: Encodable, Response: Decodable>(
        _ path: String,
        requestBody: Request,
        responseType: Response.Type
    ) async throws -> Response {
        let url = baseURL.appending(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(requestBody)

        let (data, _) = try await session.data(for: request)
        return try decoder.decode(responseType, from: data)
    }
}

private struct TagsResponse: Decodable {
    struct Model: Decodable {
        let name: String
    }

    let models: [Model]
}

private struct GenerateRequest: Encodable {
    let model: String
    let prompt: String
    let stream: Bool
}

private struct GenerateResponse: Decodable {
    let response: String
}

private struct DecodedSuggestion: Decodable {
    let title: String?
    let assignedDayISO8601: String?
    let priority: String?
    let category: String?
    let reason: String?

    enum CodingKeys: String, CodingKey {
        case title
        case assignedDayISO8601 = "assigned_day_iso8601"
        case priority
        case category
        case reason
    }
}
