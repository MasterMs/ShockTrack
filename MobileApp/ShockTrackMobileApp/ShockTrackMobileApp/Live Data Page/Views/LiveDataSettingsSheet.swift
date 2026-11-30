//
//  LiveDataSettingsSheet.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
import FirebaseAuthSwiftUI
internal import FirebaseAuth

struct LiveDataSettingsSheet: View {
    @Environment(AuthService.self) private var authService
    var onClose: () -> Void

    @State private var showUID = false
    @State private var urlDraft = ServerConfig.urlString
    @State private var savedURL = ServerConfig.urlString
    @State private var justSaved = false

    private var uid: String? { authService.currentUser?.uid }
    private var cleanDraft: String? { ServerConfig.normalized(urlDraft) }
    private var draftIsValid: Bool { cleanDraft != nil }
    private var hasChanges: Bool { cleanDraft != savedURL }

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
                    TextField("https://your-tunnel.trycloudflare.com", text: $urlDraft)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit(save)
                        .onChange(of: urlDraft) { _, _ in justSaved = false }

                    if !urlDraft.trimmingCharacters(in: .whitespaces).isEmpty && !draftIsValid {
                        Text("Enter a web address like https://your-tunnel.trycloudflare.com, or http://192.168.2.12:8000 on your local network.")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    HStack {
                        Button("Save", action: save)
                            .disabled(!draftIsValid || !hasChanges)
                        Spacer()
                        if savedURL != ServerConfig.defaultURL {
                            Button("Reset to Default", role: .destructive, action: reset)
                        }
                    }
                    .buttonStyle(.borderless)
                } header: {
                    Text("Sensor Server")
                } footer: {
                    Text(justSaved
                         ? "Saved. New recordings will use this address."
                         : "Quick tunnel addresses change each time the tunnel restarts. Paste the new one here.")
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
        guard let clean = cleanDraft, clean != savedURL else { return }
        ServerConfig.urlString = clean
        savedURL = clean
        urlDraft = clean
        justSaved = true
    }

    private func reset() {
        ServerConfig.urlString = ServerConfig.defaultURL
        savedURL = ServerConfig.defaultURL
        urlDraft = ServerConfig.defaultURL
        justSaved = true
    }
}
