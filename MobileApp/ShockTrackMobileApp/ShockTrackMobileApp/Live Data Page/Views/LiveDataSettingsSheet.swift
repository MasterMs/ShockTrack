import SwiftUI
import FirebaseAuthSwiftUI
internal import FirebaseAuth

struct LiveDataSettingsSheet: View {
    @Environment(AuthService.self) private var authService
    var onClose: () -> Void

    @State private var showUID = false
    @State private var hostDraft = ServerConfig.host
    @State private var savedHost = ServerConfig.host
    @State private var justSaved = false

    private var uid: String? { authService.currentUser?.uid }
    private var trimmedDraft: String { hostDraft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var draftIsValid: Bool { ServerConfig.isValid(trimmedDraft) }
    private var hasChanges: Bool { trimmedDraft != savedHost }

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Firebase User ID")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(displayedUID)
                            .font(.system(.callout, design: .monospaced))
                    }

                    HStack {
                        Button(showUID ? "Hide" : "Show") { showUID.toggle() }
                        Spacer()
                        if showUID, let uid {
                            Button("Copy") { UIPasteboard.general.string = uid }
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(uid == nil)
                }

                Section {
                    LabeledContent("IP Address") {
                        TextField(ServerConfig.defaultHost, text: $hostDraft)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit(save)
                            .onChange(of: hostDraft) { _, _ in justSaved = false }
                    }
                    LabeledContent("Port", value: String(ServerConfig.port))

                    if !trimmedDraft.isEmpty && !draftIsValid {
                        Text("Enter just the address, like 192.168.2.12. No http:// and no port.")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    HStack {
                        Button("Save", action: save)
                            .disabled(!draftIsValid || !hasChanges)
                        Spacer()
                        if savedHost != ServerConfig.defaultHost {
                            Button("Reset to Default", role: .destructive, action: reset)
                        }
                    }
                    .buttonStyle(.borderless)
                } header: {
                    Text("Sensor Server")
                } footer: {
                    Text(justSaved
                         ? "Saved. New recordings will use this address."
                         : "Used for the live sensor stream and CSV recording.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { onClose() }
                }
            }
        }
    }

    private var displayedUID: String {
        guard let uid else { return "Not signed in" }
        return showUID ? uid : String(repeating: "•", count: 20)
    }

    private func save() {
        guard draftIsValid, hasChanges else { return }
        ServerConfig.host = trimmedDraft
        savedHost = trimmedDraft
        hostDraft = trimmedDraft
        justSaved = true
    }

    private func reset() {
        ServerConfig.host = ServerConfig.defaultHost
        savedHost = ServerConfig.defaultHost
        hostDraft = ServerConfig.defaultHost
        justSaved = true
    }
}
