//
//  Theme.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-22.
//

import SwiftUI
import UIKit

enum Theme {
    static let brand = Color(red: 0.09, green: 0.36, blue: 0.95)
    static let background = Color(.systemGroupedBackground)
    static let card = Color(.secondarySystemGroupedBackground)
    static let cornerRadius: CGFloat = 16
}

extension View {
    func cardStyle(padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
    }
}

// "Recent Recordings        See All →"
struct SectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title).font(.title3.bold())
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    Text("\(actionTitle) →")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.brand)
                }
            }
        }
    }
}

// Thumbnail + title + date + location/duration + chevron. Used on Home and Database.
struct RecordingListRow: View {
    let recording: RecordingDetails
    var showsThumbnail = true

    var body: some View {
        HStack(spacing: showsThumbnail ? 14 : 0) {
            if showsThumbnail {
                Image(recording.imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(recording.displayTitle)
                    .font(.headline)
                    .lineLimit(1)
                if let dateLine {
                    Text(dateLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Label(recording.locationName ?? "Unknown location", systemImage: "mappin.and.ellipse")
                        .lineLimit(1)
                    if let d = recording.shortDuration {
                        Label(d, systemImage: "clock")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.brand)
        }
        .padding(12)
        .contentShape(Rectangle())
    }

    private var dateLine: String? {
        guard let d = recording.recordedAt else { return nil }
        return "\(d.formatted(date: .abbreviated, time: .omitted)) • \(d.formatted(date: .omitted, time: .shortened))"
    }
}

extension RecordingDetails {
    var displayTitle: String { "\(vehicle_year) \(vehicle_make) \(vehicle_model)" }

    var shortDuration: String? {
        guard let s = duration else { return nil }
        let minutes = Int((s / 60).rounded())
        if minutes < 1 { return "\(Int(s)) sec" }
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }
}

enum VehicleImages {
    // Looks in Assets for an image named after the car, most specific first:
    // "RX7 FC", "Mazda RX7 FC", then the first word of the model ("RX7").
    static func assetName(make: String, model: String) -> String? {
        let make = make.trimmingCharacters(in: .whitespaces)
        let model = model.trimmingCharacters(in: .whitespaces)
        let candidates = [
            model,
            "\(make) \(model)",
            model.split(separator: " ").first.map(String.init) ?? ""
        ]
        return candidates.first { !$0.isEmpty && UIImage(named: $0) != nil }
    }
}

extension RecordingDetails {
    // Stored image if it exists in Assets, else one matching the car, else the graph placeholder.
    var imageName: String {
        if let name = assetImageName, UIImage(named: name) != nil { return name }
        return VehicleImages.assetName(make: vehicle_make, model: vehicle_model) ?? "Graph"
    }
}

// Status badge in recording view
struct ServerStatusBadge: View {
    let monitor: ServerStatusMonitor

    private var color: Color {
        switch monitor.state {
        case .healthy:     return .green // All systems good
        case .notLogging:  return .orange // Connected but not logging to CSV
        case .unreachable: return .red // Not connected
        case .unknown:     return .gray // Unknown case
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 10, height: 10)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(label(at: context.date))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.black.opacity(0.55), in: Capsule())
    }

    private func label(at now: Date) -> String {
        guard let last = monitor.lastRefresh else { return "Checking…" }
        return "Updated \(max(0, Int(now.timeIntervalSince(last))))s ago"
    }
}
