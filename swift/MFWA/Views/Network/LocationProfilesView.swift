import SwiftUI

struct LocationProfilesView: View {
    @StateObject private var viewModel = LocationViewModel()
    @State private var showAddSheet = false
    @State private var editingProfile: LocationProfile?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "location.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                Text("Location Profiles")
                    .font(DS.Fonts.title)

                Spacer()

                // Current network info
                if let ssid = viewModel.currentSSID {
                    HStack(spacing: 4) {
                        Image(systemName: "wifi")
                        Text(ssid)
                    }
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(4)
                }

                Toggle("Auto-switch", isOn: $viewModel.autoSwitch)
                    .toggleStyle(.checkbox)
                    .font(.caption)

                Button(action: { viewModel.detectCurrentNetwork() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)

                Button(action: { showAddSheet = true }) {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)

            Divider()

            // Profile cards
            ScrollView {
                LazyVStack(spacing: DS.Spacing.md) {
                    ForEach(viewModel.profiles) { profile in
                        profileCard(profile)
                    }
                }
                .padding(DS.Spacing.lg)
            }
        }
        .task {
            viewModel.detectCurrentNetwork()
        }
        .sheet(isPresented: $showAddSheet) {
            ProfileEditorSheet(
                profile: LocationProfile(
                    id: UUID().uuidString,
                    name: "New Location",
                    icon: "mappin.circle",
                    isActive: false,
                    useDHCP: true,
                    dns: [],
                    blockTelemetry: false,
                    strictMode: false
                ),
                onSave: { viewModel.addProfile($0) }
            )
        }
        .sheet(item: $editingProfile) { profile in
            ProfileEditorSheet(
                profile: profile,
                onSave: { viewModel.updateProfile($0) }
            )
        }
    }

    private func profileCard(_ profile: LocationProfile) -> some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon
            Image(systemName: profile.icon)
                .font(.title)
                .foregroundColor(profile.isActive ? .blue : .secondary)
                .frame(width: 44)

            // Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(profile.name)
                        .font(.headline)
                    if profile.isActive {
                        Text("ACTIVE")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green)
                            .cornerRadius(3)
                    }
                }
                Text(profile.displayDescription)
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack(spacing: DS.Spacing.sm) {
                    if profile.blockTelemetry {
                        badge("No Telemetry", .orange)
                    }
                    if profile.strictMode {
                        badge("Strict", .red)
                    }
                    if profile.vpnProfile != nil {
                        badge("VPN", .blue)
                    }
                    if let ssid = profile.ssid {
                        badge(ssid, .cyan)
                    }
                }
            }

            Spacer()

            // Actions
            VStack(spacing: DS.Spacing.xs) {
                Button(profile.isActive ? "Active" : "Activate") {
                    viewModel.activateProfile(profile)
                }
                .buttonStyle(profile.isActive ? .borderedProminent : .bordered)
                .controlSize(.small)
                .disabled(profile.isActive)

                HStack(spacing: DS.Spacing.xs) {
                    Button("Edit") {
                        editingProfile = profile
                    }
                    .controlSize(.small)

                    Button("Delete") {
                        viewModel.deleteProfile(profile.id)
                    }
                    .controlSize(.small)
                    .foregroundColor(.red)
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(Color.gray.opacity(profile.isActive ? 0.08 : 0.04))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(profile.isActive ? Color.blue.opacity(0.3) : Color.clear, lineWidth: 1)
        )
    }

    private func badge(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 9, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .foregroundColor(color)
            .cornerRadius(3)
    }
}

// MARK: - Editor Sheet

struct ProfileEditorSheet: View {
    @State var profile: LocationProfile
    let onSave: (LocationProfile) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: DS.Spacing.lg) {
            Text("Edit Location Profile")
                .font(DS.Fonts.title)

            Form {
                Section("General") {
                    TextField("Name", text: $profile.name)
                    TextField("Icon (SF Symbol)", text: $profile.icon)
                }

                Section("Network Fingerprint") {
                    TextField("Wi-Fi SSID", text: Binding(
                        get: { profile.ssid ?? "" },
                        set: { profile.ssid = $0.isEmpty ? nil : $0 }
                    ))
                    TextField("BSSID", text: Binding(
                        get: { profile.bssid ?? "" },
                        set: { profile.bssid = $0.isEmpty ? nil : $0 }
                    ))
                    TextField("Gateway MAC", text: Binding(
                        get: { profile.gatewayMAC ?? "" },
                        set: { profile.gatewayMAC = $0.isEmpty ? nil : $0 }
                    ))
                }

                Section("IP Configuration") {
                    Toggle("Use DHCP", isOn: $profile.useDHCP)
                    if !profile.useDHCP {
                        TextField("Static IP", text: Binding(
                            get: { profile.staticIP ?? "" },
                            set: { profile.staticIP = $0.isEmpty ? nil : $0 }
                        ))
                        TextField("Subnet", text: Binding(
                            get: { profile.subnet ?? "" },
                            set: { profile.subnet = $0.isEmpty ? nil : $0 }
                        ))
                        TextField("Gateway", text: Binding(
                            get: { profile.gateway ?? "" },
                            set: { profile.gateway = $0.isEmpty ? nil : $0 }
                        ))
                    }
                }

                Section("Security") {
                    Toggle("Block Telemetry", isOn: $profile.blockTelemetry)
                    Toggle("Strict Mode", isOn: $profile.strictMode)
                    TextField("VPN Profile", text: Binding(
                        get: { profile.vpnProfile ?? "" },
                        set: { profile.vpnProfile = $0.isEmpty ? nil : $0 }
                    ))
                }
            }
            .formStyle(.grouped)

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save") {
                    onSave(profile)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Spacing.lg)
        .frame(minWidth: 500, minHeight: 600)
    }
}
