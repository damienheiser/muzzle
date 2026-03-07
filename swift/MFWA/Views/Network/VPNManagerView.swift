import SwiftUI

struct VPNManagerView: View {
    @StateObject private var viewModel = VPNViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "lock.shield")
                    .font(.title2)
                    .foregroundColor(.green)
                Text("VPN Manager")
                    .font(DS.Fonts.title)

                Spacer()

                if viewModel.isRefreshing {
                    ProgressView()
                        .scaleEffect(0.7)
                }

                Button(action: { Task { await viewModel.detectVPNs() } }) {
                    Label("Scan", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)

            Divider()

            if viewModel.profiles.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: DS.Spacing.md) {
                        ForEach(viewModel.profiles) { profile in
                            vpnCard(profile)
                        }
                    }
                    .padding(DS.Spacing.lg)
                }
            }

            // Error banner
            if let error = viewModel.errorMessage {
                HStack {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundColor(.red)
                    Text(error)
                        .font(.caption)
                    Spacer()
                    Button("Dismiss") { viewModel.errorMessage = nil }
                        .font(.caption)
                }
                .padding(DS.Spacing.sm)
                .background(Color.red.opacity(0.1))
            }
        }
        .task {
            await viewModel.detectVPNs()
        }
    }

    private var emptyState: some View {
        VStack(spacing: DS.Spacing.lg) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("No VPN Services Detected")
                .font(DS.Fonts.title)

            Text("Install WireGuard, Tailscale, ZeroTier, or OpenVPN\nto manage VPN connections from Muzzle.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            Button("Scan Again") {
                Task { await viewModel.detectVPNs() }
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func vpnCard(_ profile: VPNProfile) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: profile.icon)
                .font(.title)
                .foregroundColor(profile.isConnected ? .green : .secondary)
                .frame(width: 44)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(profile.name)
                        .font(.headline)

                    Text(profile.type.rawValue)
                        .font(.system(size: 10, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.gray.opacity(0.15))
                        .cornerRadius(3)

                    if profile.isConnected {
                        Text("CONNECTED")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green)
                            .cornerRadius(3)
                    }
                }

                if let config = profile.configPath {
                    Text(config)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: DS.Spacing.sm) {
                    Toggle("Auto-connect", isOn: .constant(profile.autoConnect))
                        .toggleStyle(.checkbox)
                        .font(.caption)
                        .disabled(true)
                }
            }

            Spacer()

            Button(profile.isConnected ? "Disconnect" : "Connect") {
                Task {
                    if profile.isConnected {
                        await viewModel.disconnect(profile)
                    } else {
                        await viewModel.connect(profile)
                    }
                }
            }
            .buttonStyle(profile.isConnected ? .bordered : .borderedProminent)
            .tint(profile.isConnected ? .red : .green)
        }
        .padding(DS.Spacing.md)
        .background(Color.gray.opacity(profile.isConnected ? 0.08 : 0.04))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(profile.isConnected ? Color.green.opacity(0.3) : Color.clear, lineWidth: 1)
        )
    }
}
