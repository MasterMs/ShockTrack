//
//  DatabaseDetailsView.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2025-12-07.
//

import SwiftUI
import Charts
import FirebaseFirestore
import UniformTypeIdentifiers

struct DatabaseDetailsView: View {
    let recording: RecordingDetails
    
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    @State private var chartPoints: [RecordingCSVPoint] = []
    @State private var csvData: Data?
    @State private var isLoadingCSV = false
    @State private var csvError: String?
    @State private var csvDownloadError: String?
    @State private var isExportingCSV = false
    @State private var csvDocument = RecordingCSVDocument(data: Data())

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                Text("Recording Details")
                    .font(.largeTitle)
                    .bold()
                    .frame(maxWidth: .infinity, alignment: .leading)
                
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

                recordingGraphs

                if csvData != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            guard let csvData else { return }
                            csvDocument = RecordingCSVDocument(data: csvData)
                            csvDownloadError = nil
                            isExportingCSV = true
                        } label: {
                            Label("Download CSV", systemImage: "square.and.arrow.down")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        if let csvDownloadError {
                            Text(csvDownloadError)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                }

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
                /*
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
                 */
                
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
        .navigationTitle("\(recording.vehicle_model) Recording Details")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(.systemBackground))
        .fileExporter(
            isPresented: $isExportingCSV,
            document: csvDocument,
            contentType: .commaSeparatedText,
            defaultFilename: fileName ?? "sensor-data.csv"
        ) { result in
            if case .failure(let error) = result,
               (error as? CocoaError)?.code != .userCancelled {
                csvDownloadError = error.localizedDescription
            }
        }
        .task(id: recording.filePath) { await loadCSV() }
        .alert("Delete this recording?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) { deleteRecording() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This permanently deletes this entry. This can't be undone.")
        }
    }

    private var recordingGraphs: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Sensor Graphs")
                .font(.headline)

            if isLoadingCSV {
                ProgressView("Loading sensor data…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else if let csvError {
                Label(csvError, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if chartPoints.isEmpty {
                Text("No sensor data is available for this recording.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                sensorChart(title: "Acceleration X", value: \.acelX, color: .red)
                sensorChart(title: "Acceleration Y", value: \.acelY, color: .orange)
                sensorChart(title: "Acceleration Z", value: \.acelZ, color: .yellow)
                sensorChart(title: "Gyroscope X", value: \.gyroX, color: .green)
                sensorChart(title: "Gyroscope Y", value: \.gyroY, color: .blue)
                sensorChart(title: "Gyroscope Z", value: \.gyroZ, color: .purple)
                predictionChart
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func sensorChart(
        title: String,
        value: KeyPath<RecordingCSVPoint, Double>,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))

            Chart(chartPoints) { point in
                LineMark(
                    x: .value("Time", point.timestamp),
                    y: .value(title, point[keyPath: value])
                )
                .foregroundStyle(color)
            }
            .chartXAxis {
                AxisMarks { _ in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .chartXAxisLabel("Time")
            .frame(height: 180)
        }
    }

    private var predictionChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Prediction Over Time")
                .font(.subheadline.weight(.semibold))

            Chart(chartPoints) { point in
                if let level = point.predictionLevel {
                    LineMark(
                        x: .value("Time", point.timestamp),
                        y: .value("Prediction", level)
                    )
                    .foregroundStyle(.teal)
                }
            }
            .chartYScale(domain: -0.5...4.5)
            .chartXAxis {
                AxisMarks { _ in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .chartYAxis {
                AxisMarks(
                    position: .leading,
                    values: RecordingCSVPoint.predictionOrder.indices.map(Double.init)
                ) { axisValue in
                    AxisGridLine()
                    AxisValueLabel {
                        if let level = axisValue.as(Double.self) {
                            let index = Int(level)
                            if level == Double(index),
                               RecordingCSVPoint.predictionOrder.indices.contains(index) {
                                Text(RecordingCSVPoint.predictionOrder[index])
                            }
                        }
                    }
                }
            }
            .chartXAxisLabel("Time")
            .frame(height: 200)
        }
    }

    private func loadCSV() async {
        guard let filePath = recording.filePath, !filePath.isEmpty else {
            csvError = "This recording doesn't have a saved CSV path."
            return
        }

        isLoadingCSV = true
        csvError = nil
        defer { isLoadingCSV = false }

        do {
            let csv = try await RecordingCSVService().fetch(filePath: filePath)
            csvData = csv.data
            chartPoints = csv.points
        } catch is CancellationError {
            return
        } catch {
            csvError = error.localizedDescription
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
