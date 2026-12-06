//
//  RecordingView.swift
//  ShockTrack
//
//  Created by Nicholas Sullivan on 2025-11-17.
//

import SwiftUI
import Foundation
import Charts
import FirebaseDatabase
import FirebaseFirestore
internal import FirebaseAuth
import CoreLocation
import MapKit

// Overarching Recording View
struct RecordingView: View {
    
    // Variable for GPS telemetry
    @State private var telemetry = GPSTelemetry()
    // Variable for websocket data uploaded
    @State private var uploader = LiveUploader(socketURLString: ServerConfig.websocketURL)
    // @State private var uploader = LiveUploader(socketURLString: "ws://127.0.0.1:8000/ws")
    // Variable for Testing Sensor Data
    @State private var fakeSensorData = FakeSensorWriter()
    // States of uploading, fake sensor data and websocket connection.
    @State private var isUploading: Bool = true
    @State private var isFakeSensorData: Bool = false
    @State private var isConnected: Bool = false
    // Settings for Map view
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var trail: [CLLocationCoordinate2D] = []
    @State private var showingSettings: Bool = false
    @Environment(\.dismiss) private var dismiss
    
    // For streaming to viewing user/devices
    @State private var livePublisher = LivePublisher()
    
    // Properties for databasing
    let vehicleMake: String
    let vehicleModel: String
    let vehicleYear: String
    @State private var startedAt = Date()
    @State private var isSaving = false
    @State private var saveError: String?
    @State private var pending: RecordingDetails?
    private let recordingService = RecordingService()
    
    // Websocket Properties
    @State private var isStarting = true
    @State private var startError: String?
    // filepath from /startCSV
    @State private var csvFilePath: String?
    @State private var csvStopped = false
    // For status monitor of websocket connection
    @State private var statusMonitor = ServerStatusMonitor()

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                layout(for: proxy.size)
                    .background(Color.black)
                    .foregroundColor(.white)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .overlay(alignment: .topTrailing) {
                ServerStatusBadge(monitor: statusMonitor)
                    .padding(.leading, 12)
                    //.padding(.top, 4)
            }
            .toolbar(.hidden, for: .tabBar)
            .navigationTitle("Recording")
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { recordingToolbar }
            .sheet(isPresented: $showingSettings) {
                SettingsSheet(
                    isConnected: isConnected,
                    isUploading: $isUploading,
                    isFakeSensorData: $isFakeSensorData,
                    onClose: { showingSettings = false }
                )
            }
            .onAppear {
                handleAppear()
            }
            .task {
                await beginRecording()
            }
            .onDisappear {
                handleDisappear()
            }
            .onChange(of: isUploading) { _, on in setUploading(on) }
            .onChange(of: isFakeSensorData) { _, on in setFakeSensor(on) }
            .onChange(of: telemetry.latestLocation) { _, newLoc in
                if let loc = newLoc { handleLocation(loc) }
            }
        }
        .alert("Couldn't start recording", isPresented: Binding(
            get: { startError != nil },
            set: { if !$0 { startError = nil } })
        ) {
            Button("Retry") { Task { await beginRecording() } }
            Button("Cancel", role: .cancel) { dismiss() }
        } message: {
            Text(startError ?? "")
        }
    }

    // MARK: - Layout

    @ViewBuilder
    private func layout(for size: CGSize) -> some View {
        if size.width > size.height {
            LandscapeLayout(kph: telemetry.kph, direction: telemetry.direction,
                            isUploading: $isUploading, isFakeSensorData: $isFakeSensorData,
                            cameraPosition: $cameraPosition, trail: $trail,
                            isSaving: isSaving, onStop: stopAndSave)
        } else {
            PortraitLayout(kph: telemetry.kph, direction: telemetry.direction,
                           isConnected: $isConnected, isUploading: $isUploading,
                           isFakeSensorData: $isFakeSensorData,
                           cameraPosition: $cameraPosition, trail: $trail,
                           isSaving: isSaving, onStop: stopAndSave)
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var recordingToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            BreathingDot()
                .padding(.trailing, 4)
                .accessibilityLabel("Recording")
        }
        .sharedBackgroundVisibility(.hidden)

        ToolbarItem(placement: .topBarTrailing) {
            Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                .accessibilityLabel("Settings")
        }
    }

    // MARK: - Lifecycle and toggles

    private func handleAppear() {
        OrientationManager.set(.allButUpsideDown)
        telemetry.start()
        if isUploading { uploader.start() }
        uploader.onConnectionChange = { connected in isConnected = connected }
        if isFakeSensorData { fakeSensorData.start() }
        statusMonitor.start()
    }

    private func handleDisappear() {
        OrientationManager.set(.portrait)
        telemetry.stop()
        uploader.stop()
        fakeSensorData.stop()
        livePublisher.stop()
        statusMonitor.stop()
    }

    private var liveTitle: String { "\(vehicleYear) \(vehicleMake) \(vehicleModel)" }

    private func setUploading(_ on: Bool) {
        if on {
            uploader.start()
            livePublisher.start(title: liveTitle)
        } else {
            uploader.stop()
            livePublisher.stop()
        }
    }

    private func setFakeSensor(_ on: Bool) {
        if on { fakeSensorData.start() } else { fakeSensorData.stop() }
    }

    private func beginRecording() async {
        isStarting = true
        startError = nil
        guard let reply = await SensorServerClient.startCSV(), reply.recording else {
            isStarting = false
            startError = "Couldn't start recording on the sensor server. Check that it's running and reachable."
            return
        }
        csvFilePath = reply.filepath
        startedAt = Date()
        isStarting = false
        if isUploading { livePublisher.start(title: liveTitle) }
    }
    
    // MARK: - GPS

    private func handleLocation(_ loc: CLLocation) {
        trail.append(loc.coordinate)
        if trail.count > 200 { trail.removeFirst(trail.count - 200) }

        let spanVal = zoomSpan(forKPH: Double(telemetry.kph))
        let span = MKCoordinateSpan(latitudeDelta: spanVal, longitudeDelta: spanVal)
        cameraPosition = .region(MKCoordinateRegion(center: loc.coordinate, span: span))
        livePublisher.publish(location: loc, kph: telemetry.kph, direction: telemetry.direction)
    }

    // Camera Zoom in and out
    // Maps 0...120 km/h to a 0.003...0.02 degree span.
    private func zoomSpan(forKPH kph: Double) -> Double {
        let minSpan: Double = 0.003
        let maxSpan: Double = 0.02
        let t: Double = min(max(kph / 120.0, 0.0), 1.0)
        return minSpan + (maxSpan - minSpan) * t
    }
    
    private func stopAndSave() {
        statusMonitor.stop()
        guard !isSaving else { return }
        isSaving = true
        saveError = nil

        // Freeze everything at the moment of the tap
        if pending == nil {
            telemetry.stop()
            uploader.stop()                 // back in the freeze block
            fakeSensorData.stop()
            livePublisher.stop()
            pending = makeDetails()
        }

        Task {
            guard var details = pending else { return }

            if !csvStopped, let reply = await SensorServerClient.stopCSV() {
                details.filePath = reply.filepath ?? csvFilePath
                details.fileLink = reply.public_url
                pending = details
                csvStopped = true
            }

            if details.locationName == nil {
                details.locationName = await placeName(for: telemetry.latestLocation)
                pending = details
            }

            do {
                try recordingService.save(details)
                dismiss()
            } catch {
                isSaving = false
                saveError = error.localizedDescription
            }
        }
    }

    private func makeDetails() -> RecordingDetails {
        let loc = telemetry.latestLocation
        var details = RecordingDetails(
            id: nil,
            vehicle_make: vehicleMake.trimmingCharacters(in: .whitespaces),
            vehicle_model: vehicleModel.trimmingCharacters(in: .whitespaces),
            vehicle_year: Int(vehicleYear.trimmingCharacters(in: .whitespaces)) ?? 0,
            location: loc.map { GeoPoint(latitude: $0.coordinate.latitude,
                                         longitude: $0.coordinate.longitude) },
            locationName: nil,
            duration: Date().timeIntervalSince(startedAt),
            recordedAt: nil,          // Filled in by the server
            fileLink: nil
        )
        details.assetImageName = VehicleImages.assetName(make: vehicleMake, model: vehicleModel)
        return details
    }

    private func placeName(for location: CLLocation?) async -> String? {
        guard let location,
              let p = try? await CLGeocoder().reverseGeocodeLocation(location).first else { return nil }
        let parts = [p.locality, p.administrativeArea].compactMap { $0 }
        return parts.isEmpty ? p.name : parts.joined(separator: ", ")
    }
}

// MARK: - Components
extension GraphMode {
    var shortTitle: String { self == .accel ? "Accel" : "Gyro" }
}

// Two capsule buttons: selected is brand blue, unselected is clearly readable on black.
struct GraphModePicker: View {
    @Binding var mode: GraphMode
    var compact = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(GraphMode.allCases) { m in
                Button { mode = m } label: {
                    Text(compact ? m.shortTitle : m.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .frame(maxWidth: compact ? nil : CGFloat.infinity)
                        .foregroundStyle(mode == m ? Color.white : Color.white.opacity(0.7))
                        .background(mode == m ? Theme.brand : Color.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: mode)
    }
}

struct PredictionBanner: View {
    let prediction: String?
    var compact = false

    var body: some View {
        HStack {
            Text("Prediction")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(prediction ?? "—")
                .font(compact ? Font.subheadline.weight(.semibold) : Font.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 6 : 8)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .animation(.default, value: prediction)
    }
}

// View for speed display on top of map
struct SpeedDisplay: View {
    let kph: Int

    var body: some View {
        VStack {
            Text("\(kph)")
                .font(.system(size: 48, weight: .bold))
            Text("KPH")
                .font(.subheadline)
                .opacity(0.9)
        }
        .padding(16)
        .background(Color.black.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

// View for compass display on top of map
struct CompassDisplay: View {
    let direction: String

    var body: some View {
        VStack {
            //Image(systemName: "location.north.line.fill")
            //    .font(.system(size: 40))
            Text(direction)
                .font(.title2)
                .opacity(0.9)
        }
        .padding(16)
        .background(Color.black.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

// View for recording dot
struct BreathingDot: View {
    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let phase = (sin(t * 2 * .pi / 3.0) + 1) / 2   // 0...1, 1.6 s per breath

            Circle()
                .fill(.red)
                .frame(width: 24, height: 24)
                .scaleEffect(0.7 + 0.3 * phase)
                .opacity(0.5 + 0.5 * phase)
        }
        .frame(width: 32, height: 32)   // fixed size so the toolbar lays it out correctly
    }
}

// Dummy Fake Sensor Data for Testing sending and reciving data from Firebase
@Observable
final class FakeSensorWriter {
    private var task: Task<Void, Never>?

    func start(path: String = "sensors/current", hz: Double = 10) {
        stop()
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = Database.database().reference(withPath: "\(path)/\(uid)")

        task = Task {
            var phase = 0.0
            while !Task.isCancelled {
                phase += 0.2
                let values: [String: Any] = [
                    "t": ServerValue.timestamp(),
                    "accel_x": sin(phase),
                    "accel_y": cos(phase) - 1,
                    "accel_z": 0.1 * sin(phase * 3),
                    "gyro_x": 20 * sin(phase),
                    "gyro_y": 20 * cos(phase),
                    "gyro_z": 0
                ]
                do { try await ref.setValue(values) }
                catch { print("Fake write failed: \(error)"); break }
                try? await Task.sleep(for: .seconds(1 / hz))
            }
        }
    }

    func stop() { task?.cancel(); task = nil }
}

