//
//  LandscapeLayout.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
import MapKit

// Recording View Layout when phone is rotated horizontally (Landscape)
struct LandscapeLayout: View {
    let kph: Int
    let direction: String
    @Binding var isUploading: Bool
    @Binding var isFakeSensorData: Bool
    @Binding var cameraPosition: MapCameraPosition
    @Binding var trail: [CLLocationCoordinate2D]
    let isSaving: Bool
    let onStop: () -> Void
    var remoteCoordinate: CLLocationCoordinate2D? = nil
    var stopTitle: String = "Stop Recording"

    var body: some View {
        HStack(spacing: 20) {
            // Left: the graph now runs the full height of the screen
            GraphView(compact: true)
                .frame(width: 350)
                .frame(maxHeight: .infinity)

            // Right: map, with the stop button underneath it
            VStack(spacing: 12) {
                ZStack(alignment: .bottom) {
                    Map(position: $cameraPosition) {
                        if let remote = remoteCoordinate {
                            Annotation("", coordinate: remote) {
                                Circle()
                                    .fill(Color.accentColor)
                                    .frame(width: 16, height: 16)
                                    .overlay(Circle().stroke(.white, lineWidth: 2))
                            }
                        } else {
                            UserAnnotation()
                        }
                        MapPolyline(coordinates: trail)
                            .stroke(Color.accentColor, lineWidth: 3)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.20), lineWidth: 1)
                    )

                    HStack {
                        SpeedDisplay(kph: kph).padding()
                        Spacer()
                        CompassDisplay(direction: direction).padding()
                    }
                    .padding(.bottom, 8)
                }

                Button { onStop() } label: {
                    if isSaving { ProgressView().tint(.white) } else { Text(stopTitle) }
                }
                .disabled(isSaving)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.red)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

