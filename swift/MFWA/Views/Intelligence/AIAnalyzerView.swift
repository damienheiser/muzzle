import SwiftUI

struct AIAnalyzerView: View {
    @StateObject private var viewModel = AIAnalyzerViewModel()
    @StateObject private var trafficVM = TrafficDashboardViewModel()

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()

            HSplitView {
                // Left: Analysis results
                analysisListView
                    .frame(minWidth: 450)

                // Right: Config + status
                configSidebar
                    .frame(minWidth: 260, idealWidth: 300)
            }
        }
        .task {
            await viewModel.checkAvailability()
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "brain")
                .font(.title2)
                .foregroundColor(.purple)

            Text("AI Analyzer")
                .font(DS.Fonts.title)

            Spacer()

            if viewModel.isAnalyzing {
                ProgressView()
                    .scaleEffect(0.7)
                Text("Analyzing...")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("\(viewModel.analysisCount) analyses")
                .font(.caption)
                .foregroundColor(.secondary)

            Button("Analyze Now") {
                Task {
                    await viewModel.analyzeTraffic(trafficVM.entries)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
            .disabled(viewModel.isAnalyzing)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
    }

    // MARK: - Analysis List

    private var analysisListView: some View {
        VStack(spacing: 0) {
            if viewModel.analyses.isEmpty {
                VStack(spacing: DS.Spacing.md) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)

                    Text("No Analyses Yet")
                        .font(DS.Fonts.title)

                    Text("Connect to the proxy daemon and click 'Analyze Now'\nto run AI-powered traffic analysis.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: DS.Spacing.sm) {
                        ForEach(viewModel.analyses) { analysis in
                            analysisCard(analysis)
                        }
                    }
                    .padding(DS.Spacing.md)
                }
            }
        }
    }

    private func analysisCard(_ analysis: AIAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // Header
            HStack {
                riskBadge(analysis.riskScore)

                Text(analysis.summary)
                    .font(.callout)
                    .lineLimit(2)

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(analysis.source.rawValue)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(.purple)
                    Text(timeString(analysis.timestamp))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            // Recommendations
            if !analysis.recommendations.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(analysis.recommendations, id: \.self) { rec in
                        HStack(alignment: .top, spacing: 4) {
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.caption2)
                                .foregroundColor(.accentColor)
                            Text(rec)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }

            // Tags
            if !analysis.tags.isEmpty {
                HStack(spacing: 4) {
                    ForEach(analysis.tags, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 9, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.purple.opacity(0.1))
                            .cornerRadius(3)
                    }
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(Color.gray.opacity(0.06))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(riskColor(analysis.riskScore).opacity(0.3), lineWidth: 1)
        )
    }

    // MARK: - Config Sidebar

    private var configSidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                // Source selection
                GroupBox("Analysis Engine") {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Picker("Source", selection: $viewModel.selectedSource) {
                            Text("Apple Intelligence").tag(AIAnalysisResult.AISource.appleIntelligence)
                            Text("Ollama (Local LLM)").tag(AIAnalysisResult.AISource.ollama)
                        }
                        .pickerStyle(.segmented)

                        // Status indicators
                        HStack {
                            statusDot(viewModel.appleIntelligenceAvailable)
                            Text("Apple Intelligence")
                                .font(.caption)
                            Spacer()
                            Text(viewModel.appleIntelligenceAvailable ? "Available" : "macOS 26+")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        HStack {
                            statusDot(viewModel.ollamaAvailable)
                            Text("Ollama")
                                .font(.caption)
                            Spacer()
                            Text(viewModel.ollamaAvailable ? "Connected" : "Not Running")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, DS.Spacing.xs)
                }

                // Ollama config
                if viewModel.selectedSource == .ollama {
                    GroupBox("Ollama Configuration") {
                        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                            TextField("Endpoint", text: $viewModel.ollamaEndpoint)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)

                            TextField("Model", text: $viewModel.ollamaModel)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)

                            Button("Test Connection") {
                                Task { await viewModel.checkAvailability() }
                            }
                            .font(.caption)
                        }
                        .padding(.vertical, DS.Spacing.xs)
                    }
                }

                // Auto-analyze toggle
                GroupBox("Automation") {
                    Toggle("Auto-analyze new detections", isOn: $viewModel.autoAnalyze)
                        .font(.caption)
                        .padding(.vertical, DS.Spacing.xs)
                }

                // Error display
                if let error = viewModel.errorMessage {
                    GroupBox {
                        HStack {
                            Image(systemName: "exclamationmark.triangle")
                                .foregroundColor(.red)
                            Text(error)
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                    }
                }

                Spacer()

                Button("Clear Analyses") {
                    viewModel.clearAnalyses()
                }
                .font(.caption)
                .foregroundColor(.red)
            }
            .padding(DS.Spacing.md)
        }
    }

    // MARK: - Helpers

    private func riskBadge(_ score: Double) -> some View {
        Text(String(format: "%.0f%%", score * 100))
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(riskColor(score))
            .cornerRadius(4)
    }

    private func riskColor(_ score: Double) -> Color {
        switch score {
        case 0..<0.3: return .green
        case 0.3..<0.6: return .yellow
        case 0.6..<0.8: return .orange
        default: return .red
        }
    }

    private func statusDot(_ available: Bool) -> some View {
        Circle()
            .fill(available ? .green : .gray)
            .frame(width: 6, height: 6)
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}
