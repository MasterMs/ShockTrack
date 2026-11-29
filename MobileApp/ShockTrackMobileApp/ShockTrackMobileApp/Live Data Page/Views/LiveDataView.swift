//
//  LiveDataView.swift
//  ShockTrack
//
//  Created by Nicholas Sullivan on 2025-10-30.
//

import SwiftUI
import CoreLocation
import MapKit
import FirebaseDatabaseInternal
internal import FirebaseAuth

struct LiveDataView: View {
    @State private var inputedMake: String = ""
    @State private var inputedModel: String = ""
    @State private var inputedYear: String = ""
    @State private var showRecording = false
    @State private var showViewer = false
    @State private var monitor = LiveRecordingMonitor()
    @State private var showingSettings = false

    private var vehicleIsValid: Bool {
        guard let y = Int(inputedYear.trimmingCharacters(in: .whitespaces)) else { return false }
        return !inputedMake.trimmingCharacters(in: .whitespaces).isEmpty
            && !inputedModel.trimmingCharacters(in: .whitespaces).isEmpty
            && (1900...2100).contains(y)
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    LocationCard()

                    VStack(spacing: 20) {
                        if let title = monitor.activeTitle { liveNowCard(title) }
                        VehicleInputCard(make: $inputedMake, model: $inputedModel, year: $inputedYear)
                        startButton
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                    .background(
                        UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                            .fill(Theme.card)
                    )
                    .padding(.top, -24)          // sheet overlaps the map
                }
            }
            .background(Theme.card)
            .navigationTitle("Live Data")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Image("ShockTrack Transparent")
                            .resizable()
                            .foregroundStyle(Theme.brand)
                            .frame(width: 30, height: 30)
                        Text("ShockTrack").font(.title3.bold())
                    }
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true } label: { Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(isPresented: $showViewer) { LiveViewerView() }
            .sheet(isPresented: $showingSettings) {
                LiveDataSettingsSheet(onClose: { showingSettings = false })
            }
        }
        .onAppear {
            //UITabBar.appearance().isHidden = false
            monitor.start()
        }
        .onDisappear {
            //UITabBar.appearance().isHidden = true
            monitor.stop()
        }
        .fullScreenCover(isPresented: $showRecording) {
            RecordingView(vehicleMake: inputedMake, vehicleModel: inputedModel, vehicleYear: inputedYear)
        }
    }

    private var startButton: some View {
        Button { showRecording = true } label: {
            HStack(spacing: 10) {
                Text("Start Recording").font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Theme.brand, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .disabled(!vehicleIsValid)
        .opacity(vehicleIsValid ? 1 : 0.5)
    }

    private func liveNowCard(_ title: String) -> some View {
        Button { showViewer = true } label: {
            HStack(spacing: 12) {
                Circle().fill(.red).frame(width: 10, height: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Live now").font(.headline)
                    Text(title).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Text("Watch").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brand)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.brand)
            }
            .padding(14)
            .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct LocationCard: View {
    @State private var locationManager = LocationManager()
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        Map(position: $position) { UserAnnotation() }
            .mapControls { MapUserLocationButton() }
            .frame(height: 300)
            .overlay(alignment: .bottomLeading) {
                chip
                    .padding(.leading, 16)
                    .padding(.bottom, 40)        
            }
            .task { locationManager.start() }
            .onDisappear { locationManager.stop() }
    }

    @ViewBuilder
    private var chip: some View {
        switch locationManager.authorization {
        case .denied, .restricted:
            Label("Location access is off", systemImage: "location.slash").chipStyle()
        default:
            Label(placeText, systemImage: "mappin.and.ellipse").chipStyle()
        }
    }

    private var placeText: String {
        if let locality = locationManager.locality, !locality.isEmpty { return locality }
        return locationManager.placeName ?? "Locating…"
    }
}

private extension View {
    func chipStyle() -> some View {
        self.font(.footnote.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
    }
}

struct VehicleInputCard: View {
    @Binding var make: String
    @Binding var model: String
    @Binding var year: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label {
                Text("Vehicle Information").font(.headline)
            } icon: {
                Image(systemName: "car.fill").foregroundStyle(Theme.brand)
            }
            CustomTextField(title: "Vehicle Make", text: $make)
            CustomTextField(title: "Vehicle Model", text: $model)
            CustomTextField(title: "Year", text: $year, keyboard: .numberPad)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CustomTextField: View {
    let title: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.medium))
            TextField(title, text: $text)
                .keyboardType(keyboard)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color(.separator), lineWidth: 1))
        }
    }
}

@Observable
final class LiveRecordingMonitor {
    // Non-nil when another device on this account is recording live
    private(set) var activeTitle: String?

    @ObservationIgnored private var ref: DatabaseReference?
    @ObservationIgnored private var handle: DatabaseHandle?

    func start() {
        stop()
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = Database.database().reference(withPath: "live/\(uid)/status")
        self.ref = ref
        handle = ref.observe(.value) { [weak self] snap in
            guard let d = snap.value as? [String: Any], d["active"] as? Bool == true else {
                self?.activeTitle = nil
                return
            }
            // Check to not offer to watch a recording that this same phone is broadcasting
            let thisDevice = UIDevice.current.identifierForVendor?.uuidString
            self?.activeTitle = (d["device"] as? String) == thisDevice
                ? nil
                : (d["title"] as? String ?? "Live recording")
        }
    }

    func stop() {
        if let ref, let handle { ref.removeObserver(withHandle: handle) }
        ref = nil
        handle = nil
    }
}



