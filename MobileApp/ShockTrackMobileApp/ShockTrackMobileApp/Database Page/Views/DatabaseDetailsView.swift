//
//  DatabaseDetailsView.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2025-12-07.
//

import SwiftUI
import FirebaseFirestore

struct DatabaseDetailsView: View {
    let recording: RecordingDetails
    
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    
    // Variables for downloading the CSV
    @State private var isDownloading = false
    @State private var downloadedFile: URL?
    @State private var downloadError: String?
    @State private var showDownloadConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                Text("Recording Details")
                    .font(.largeTitle)
                    .bold()
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                Image(recording.imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 200)
                    .frame(maxWidth: 370)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Year / Make / Model
                VStack(alignment: .leading, spacing: 8) {
                    Text("Vehicle Info")
                        .font(.headline)
                    HStack {
                        Text("Year").font(.headline)
                        Spacer()
                        Text(String(recording.vehicle_year)).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Make").font(.headline)
                        Spacer()
                        Text(recording.vehicle_make).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Model").font(.headline)
                        Spacer()
                        Text(recording.vehicle_model).foregroundStyle(.secondary)
                    }
                }
                .padding()
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // Recording metadata
                VStack(alignment: .leading, spacing: 8) {
                    Text("Location Info")
                        .font(.headline)
                    HStack {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundStyle(.secondary)
                        Text(recording.locationName ?? coordinatesText ?? "Location unavailable")
                        Spacer()
                    }
                    HStack {
                        Image(systemName: "calendar")
                            .foregroundStyle(.secondary)
                        Text(recording.recordedAt?.formatted(date: .abbreviated, time: .shortened)
                             ?? "Date unavailable")
                        Spacer()
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // Recording info (only rows that have data)
                if durationText != nil || coordinatesText != nil || fileName != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recording Info")
                            .font(.headline)

                        if let durationText { DetailRow(label: "Duration", value: durationText) }
                        if let coordinatesText { DetailRow(label: "Coordinates", value: coordinatesText) }
                        if let fileName { DetailRow(label: "Sensor file", value: fileName) }
                    }
                    .padding()
                    .background(.thinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                // Graph image at bottom
                // This is for the file link if readded to "/stopCSV"
                VStack(alignment: .leading, spacing: 8) {
                    Text("Recording")
                        .font(.headline)

                    if recording.fileLink != nil {
                        Button {
                            showDownloadConfirm = true      // was: downloadCSV()
                        } label: {
                            Group {
                                if isDownloading {
                                    ProgressView()
                                } else {
                                    Label("Download CSV", systemImage: "arrow.down.doc")
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isDownloading || recording.fileLink == nil)
                    } else {
                        Text("No sensor file was saved for this recording.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                
                // Delete Recording Button
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Group {
                        if isDeleting { ProgressView() }
                        else { Label("Delete Recording", systemImage: "trash") }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(isDeleting)
                
            }
            .padding()
            .alert("Couldn't delete recording", isPresented: Binding(
                get: { deleteError != nil },
                set: { if !$0 { deleteError = nil } })
            ) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(deleteError ?? "")
            }
        }
        .sheet(isPresented: Binding( // For downloading a file
            get: { downloadedFile != nil },
            set: { if !$0 { downloadedFile = nil } })
        ) {
            if let file = downloadedFile {
                ShareSheet(items: [file])
                    .presentationDetents([.medium, .large])
            }
        }
        .navigationTitle("\(recording.vehicle_model) Recording Details")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(.systemBackground))
        .alert("Delete this recording?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) { deleteRecording() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This permanently deletes this entry. This can't be undone.")
        }
        .alert("Couldn't download CSV", isPresented: Binding( // Error while downloading CSV
            get: { downloadError != nil },
            set: { if !$0 { downloadError = nil } })
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(downloadError ?? "")
        }
        .confirmationDialog("Download CSV?", isPresented: $showDownloadConfirm, titleVisibility: .visible) {
            Button("Download") { downloadCSV() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This downloads the recording's data file so you can save or share it.")
        }
    }

    // MARK: - Formatting

    private var durationText: String? {
        guard let seconds = recording.duration else { return nil }
        let d = Duration.seconds(seconds)
        return seconds >= 3600
            ? d.formatted(.time(pattern: .hourMinuteSecond))
            : d.formatted(.time(pattern: .minuteSecond))
    }

    private var coordinatesText: String? {
        guard let p = recording.location else { return nil }
        return String(format: "%.5f, %.5f", p.latitude, p.longitude)
    }

    private var fileName: String? {
        guard let path = recording.filePath else { return nil }
        return (path as NSString).lastPathComponent
    }
    
    private func deleteRecording() {
        isDeleting = true
        Task {
            defer { isDeleting = false }
            do {
                try await RecordingService().delete(recording)
                dismiss()
            } catch {
                deleteError = error.localizedDescription
            }
        }
    }
    
    private func downloadCSV() {
        isDownloading = true
        Task {
            defer { isDownloading = false }
            do {
                downloadedFile = try await CSVDownloader().download(from: recording.fileLink)
            } catch {
                downloadError = error.localizedDescription
            }
        }
    }
    
}

private struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        DatabaseDetailsView(recording: RecordingDetails(
            id: nil,
            vehicle_make: "Nissan",
            vehicle_model: "240SX",
            vehicle_year: 1993,
            location: GeoPoint(latitude: 33.7701, longitude: -118.1937),
            locationName: "Long Beach, CA",
            duration: 754,
            recordedAt: Date(),
            fileLink: "https://example.com/run.csv"
        ))
    }
}
