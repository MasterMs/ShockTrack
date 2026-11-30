//
//  PortraitLayout.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
import MapKit

// Recording View Layout when phone is rotated vertically (Portrait)
struct PortraitLayout: View {
    // Variables for speed and direction
    let kph: Int
    let direction: String
    // Variables for uploading and Fake sensor data
    @Binding var isConnected: Bool
    @Binding var isUploading: Bool
    @Binding var isFakeSensorData: Bool
    // Additional variables for Mapping with camera positon and the drawn trail.
    @Binding var cameraPosition: MapCameraPosition
    @Binding var trail: [CLLocationCoordinate2D]
    
    // Database Variables
    let isSaving: Bool
    let onStop: () -> Void
    
    // For Viewing Live Streaming data
    var remoteCoordinate: CLLocationCoordinate2D? = nil
    var stopTitle: String = "Stop Recording"

    var body: some View {
        VStack(spacing: 12) {
            // Top: Graph
            VStack {
                GraphView()
                    .frame(maxWidth: .infinity)
                    .frame(height: 300)
                    .padding(.horizontal)
            }
            // Bottom: Map with overlays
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
                    // Trail polyline
                    MapPolyline(coordinates: trail)
                        .stroke(Color.accentColor, lineWidth: 3)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.20), lineWidth: 1)
                )
                // Speed and compass display on top of the Map
                HStack {
                    SpeedDisplay(kph: kph)
                        .padding()
                    Spacer()
                    CompassDisplay(direction: direction)
                        .padding()
                }
                .padding(.bottom, 8)
            }
            .padding(.horizontal)

            Button {
                onStop()
            } label: {
                if isSaving { ProgressView().tint(.white) } else { Text(stopTitle) }
            }
            .disabled(isSaving)
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red)
            .foregroundColor(.white)
            .cornerRadius(10)
        }
        .padding(.vertical)
    }
}
