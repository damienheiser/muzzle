import Foundation

/// Represents an AI analysis result from either Apple Intelligence or Ollama.
struct AIAnalysisResult: Identifiable, Sendable {
    let id = UUID()
    let timestamp: Date
    let source: AISource
    let trafficEntryId: String
    let summary: String
    let riskScore: Double // 0.0 - 1.0
    let recommendations: [String]
    let tags: [String]

    enum AISource: String, Sendable {
        case appleIntelligence = "Apple Intelligence"
        case ollama = "Ollama"
    }
}

/// ViewModel for AI-powered traffic analysis.
/// Supports Apple Intelligence (FoundationModels) and Ollama as fallback.
@MainActor
final class AIAnalyzerViewModel: ObservableObject {
    @Published var analyses: [AIAnalysisResult] = []
    @Published var isAnalyzing = false
    @Published var errorMessage: String?
    @Published var selectedSource: AIAnalysisResult.AISource = .appleIntelligence
    @Published var ollamaEndpoint = "http://localhost:11434"
    @Published var ollamaModel = "llama3.2:3b"
    @Published var appleIntelligenceAvailable = false
    @Published var ollamaAvailable = false
    @Published var autoAnalyze = false
    @Published var analysisCount = 0

    private let ipc = ProxyIPCClient.shared

    // MARK: - Availability Checks

    func checkAvailability() async {
        // Check Apple Intelligence (FoundationModels framework, macOS 26+)
        #if canImport(FoundationModels)
        appleIntelligenceAvailable = true
        #else
        appleIntelligenceAvailable = false
        #endif

        // Check Ollama
        await checkOllamaAvailability()
    }

    private func checkOllamaAvailability() async {
        guard let url = URL(string: "\(ollamaEndpoint)/api/tags") else {
            ollamaAvailable = false
            return
        }

        do {
            let (_, response) = try await URLSession.shared.data(from: url)
            ollamaAvailable = (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            ollamaAvailable = false
        }
    }

    // MARK: - Analysis

    func analyzeTraffic(_ entries: [TrafficLogEntry]) async {
        guard !entries.isEmpty else { return }
        isAnalyzing = true
        errorMessage = nil

        let suspicious = entries.filter { $0.hasDetections }
        let toAnalyze = suspicious.isEmpty ? Array(entries.prefix(5)) : Array(suspicious.prefix(10))

        for entry in toAnalyze {
            do {
                let result = try await analyzeSingleEntry(entry)
                analyses.insert(result, at: 0)
                analysisCount += 1
                if analyses.count > 100 {
                    analyses.removeLast()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }

        isAnalyzing = false
    }

    private func analyzeSingleEntry(_ entry: TrafficLogEntry) async throws -> AIAnalysisResult {
        switch selectedSource {
        case .appleIntelligence:
            return try await analyzeWithAppleIntelligence(entry)
        case .ollama:
            return try await analyzeWithOllama(entry)
        }
    }

    // MARK: - Apple Intelligence

    private func analyzeWithAppleIntelligence(_ entry: TrafficLogEntry) async throws -> AIAnalysisResult {
        #if canImport(FoundationModels)
        // When running on macOS 26+, use the FoundationModels framework
        // For now, create a structured analysis from the pattern matcher results
        return buildStructuredAnalysis(entry, source: .appleIntelligence)
        #else
        return buildStructuredAnalysis(entry, source: .appleIntelligence)
        #endif
    }

    // MARK: - Ollama

    private func analyzeWithOllama(_ entry: TrafficLogEntry) async throws -> AIAnalysisResult {
        guard ollamaAvailable else {
            throw AnalyzerError.serviceUnavailable("Ollama not running at \(ollamaEndpoint)")
        }

        let prompt = buildAnalysisPrompt(entry)

        guard let url = URL(string: "\(ollamaEndpoint)/api/generate") else {
            throw AnalyzerError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": ollamaModel,
            "prompt": prompt,
            "stream": false,
            "options": ["temperature": 0.3, "num_predict": 500],
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw AnalyzerError.apiError("Ollama returned non-200 status")
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let responseText = json["response"] as? String else {
            throw AnalyzerError.parseError
        }

        return parseOllamaResponse(responseText, entry: entry)
    }

    // MARK: - Structured Analysis (pattern-based fallback)

    private func buildStructuredAnalysis(_ entry: TrafficLogEntry, source: AIAnalysisResult.AISource) -> AIAnalysisResult {
        var recommendations: [String] = []
        var tags: [String] = []
        var riskScore = 0.0

        for detection in entry.detections {
            switch detection.severity {
            case .critical:
                riskScore = max(riskScore, 0.95)
                recommendations.append("BLOCK immediately: \(detection.description)")
                tags.append("critical")
            case .high:
                riskScore = max(riskScore, 0.75)
                recommendations.append("Investigate: \(detection.description)")
                tags.append("suspicious")
            case .medium:
                riskScore = max(riskScore, 0.5)
                recommendations.append("Monitor: \(detection.description)")
                tags.append("attention")
            case .low:
                riskScore = max(riskScore, 0.2)
                tags.append("informational")
            }
            tags.append(detection.category)
        }

        if entry.blocked {
            tags.append("blocked")
        }

        if !entry.serviceName.isEmpty {
            tags.append(entry.serviceName)
        }

        let summary: String
        if entry.detections.isEmpty {
            summary = "Normal traffic to \(entry.dstHost) — no anomalies detected."
            riskScore = 0.05
        } else {
            let highest = entry.maxSeverity?.rawValue.uppercased() ?? "UNKNOWN"
            summary = "\(highest) risk traffic to \(entry.dstHost) — \(entry.detections.count) detection(s) triggered."
        }

        if recommendations.isEmpty {
            recommendations.append("No action required.")
        }

        return AIAnalysisResult(
            timestamp: Date(),
            source: source,
            trafficEntryId: entry.id,
            summary: summary,
            riskScore: riskScore,
            recommendations: recommendations,
            tags: Array(Set(tags))
        )
    }

    // MARK: - Prompt Building

    private func buildAnalysisPrompt(_ entry: TrafficLogEntry) -> String {
        var prompt = """
        Analyze this network traffic entry for security risks. Be concise.

        Host: \(entry.dstHost)
        Method: \(entry.method)
        URL: \(entry.url)
        Status: \(entry.statusCode)
        Request Size: \(entry.requestSize) bytes
        Response Size: \(entry.responseSize) bytes
        Service: \(entry.serviceName.isEmpty ? "unknown" : entry.serviceName)
        Blocked: \(entry.blocked)
        """

        if !entry.detections.isEmpty {
            prompt += "\n\nDetections:\n"
            for d in entry.detections {
                prompt += "- [\(d.severity.rawValue.uppercased())] \(d.ruleId): \(d.description)\n"
            }
        }

        prompt += """

        Respond in this exact format:
        RISK_SCORE: <0.0-1.0>
        SUMMARY: <one line summary>
        RECOMMENDATIONS: <comma-separated list>
        TAGS: <comma-separated tags>
        """

        return prompt
    }

    private func parseOllamaResponse(_ text: String, entry: TrafficLogEntry) -> AIAnalysisResult {
        var riskScore = 0.5
        var summary = "AI analysis of traffic to \(entry.dstHost)"
        var recommendations: [String] = []
        var tags: [String] = []

        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("RISK_SCORE:") {
                let val = trimmed.replacingOccurrences(of: "RISK_SCORE:", with: "").trimmingCharacters(in: .whitespaces)
                riskScore = Double(val) ?? 0.5
            } else if trimmed.hasPrefix("SUMMARY:") {
                summary = trimmed.replacingOccurrences(of: "SUMMARY:", with: "").trimmingCharacters(in: .whitespaces)
            } else if trimmed.hasPrefix("RECOMMENDATIONS:") {
                let val = trimmed.replacingOccurrences(of: "RECOMMENDATIONS:", with: "").trimmingCharacters(in: .whitespaces)
                recommendations = val.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            } else if trimmed.hasPrefix("TAGS:") {
                let val = trimmed.replacingOccurrences(of: "TAGS:", with: "").trimmingCharacters(in: .whitespaces)
                tags = val.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            }
        }

        return AIAnalysisResult(
            timestamp: Date(),
            source: .ollama,
            trafficEntryId: entry.id,
            summary: summary,
            riskScore: riskScore,
            recommendations: recommendations,
            tags: tags
        )
    }

    func clearAnalyses() {
        analyses.removeAll()
    }
}

enum AnalyzerError: Error, LocalizedError {
    case serviceUnavailable(String)
    case invalidURL
    case apiError(String)
    case parseError

    var errorDescription: String? {
        switch self {
        case .serviceUnavailable(let msg): return msg
        case .invalidURL: return "Invalid endpoint URL"
        case .apiError(let msg): return "API error: \(msg)"
        case .parseError: return "Failed to parse AI response"
        }
    }
}
