//
//  SettingsSheet.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
import MapKit

// View for settings screen in Recording View
struct SettingsSheet: View {
    let isConnected: Bool
    @Binding var isUploading: Bool
    @Binding var isFakeSensorData: Bool
    var onClose: () -> Void

    var body: some View {
        NavigationStack {
            // Status of connection to Websocket
            Form {
                Section(header: Text("Status")) {
                    HStack {
                        Text("Websocket")
                        Spacer()
                        Text(isConnected ? "Connected" : "Disconnected")
                            .foregroundStyle(isConnected ? .green : .red)
                    }
                }
                // Controls for toggling upload from phone and the testing data.
                Section(header: Text("Controls")) {
                    Toggle("Uploading Live", isOn: $isUploading)
                    Toggle("Debug Mode", isOn: $isFakeSensorData)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { onClose() }
                }
            }
        }
    }
}
