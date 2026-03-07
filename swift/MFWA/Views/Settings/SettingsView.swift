import SwiftUI

/// Application settings view covering proxy config, notifications,
/// AI analyzer preferences, and general app behavior.
struct SettingsView: View {
    // Proxy
    @AppStorage("proxyPort") private var proxyPort = 8080
    @AppStorage("proxySocketPath") private var proxySocketPath = "/tmp/mfwa-proxy.sock"
    @AppStorage("proxyAutoStart") private var proxyAutoStart = false

    // Notifications
    @AppStorage("notificationAutoBlockDelay") private var autoBlockDelay = 15.0
    @AppStorage("notificationSound") private var notificationSound = true

    // AI
    @AppStorage("aiSource") private var aiSource = "apple"
    @AppStorage("ollamaEndpoint") private var ollamaEndpoint = "http://localhost:11434"
    @AppStorage("ollamaModel") private var ollamaModel = "llama3.2:3b"

    // DNS Ad Blocker
    @AppStorage("dnsPort") private var dnsPort = 5353
    @AppStorage("upstreamDNS") private var upstreamDNS = "1.1.1.1"

    // General
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "gear")
                    .font(.title2)
                Text("Settings")
                    .font(DS.Fonts.title)
                Spacer()
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)

            Divider()

            Form {
                Section("General") {
                    Toggle("Launch at login", isOn: $launchAtLogin)
                    Toggle("Show menu bar icon", isOn: $showMenuBarIcon)
                }

                Section("Proxy Daemon") {
                    TextField("Listen port", value: $proxyPort, format: .number)
                    TextField("Socket path", text: $proxySocketPath)
                    Toggle("Auto-start proxy on launch", isOn: $proxyAutoStart)
                }

                Section("Notifications") {
                    Slider(value: $autoBlockDelay, in: 5...60, step: 5) {
                        Text("Auto-block delay: \(Int(autoBlockDelay))s")
                    }
                    Toggle("Notification sound", isOn: $notificationSound)
                }

                Section("AI Analyzer") {
                    Picker("Analysis engine", selection: $aiSource) {
                        Text("Apple Intelligence").tag("apple")
                        Text("Ollama (Local LLM)").tag("ollama")
                    }
                    if aiSource == "ollama" {
                        TextField("Ollama endpoint", text: $ollamaEndpoint)
                        TextField("Model", text: $ollamaModel)
                    }
                }

                Section("DNS Ad Blocker") {
                    TextField("Listen port", value: $dnsPort, format: .number)
                    TextField("Upstream DNS", text: $upstreamDNS)
                }

                Section("About") {
                    HStack {
                        Text("Muzzle")
                            .fontWeight(.bold)
                        Spacer()
                        Text("v1.0.0")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("by")
                        Link("arf.io", destination: URL(string: "https://muzzle.arf.io")!)
                            .foregroundColor(.accentColor)
                    }
                }
            }
            .formStyle(.grouped)
        }
    }
}
