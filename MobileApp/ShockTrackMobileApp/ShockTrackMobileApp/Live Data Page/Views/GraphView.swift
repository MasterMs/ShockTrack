//
//  GraphView.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
import MapKit
import Charts

// View for graphing suspenion data
struct GraphView: View {
    var compact = false
    @State private var model = FirebaseSensorModel(path: "sensors/current")
    @State private var mode: GraphMode = .accel
    
    private var legendItems: [(name: String, color: Color)] {
        mode == .accel
            ? [("X", .orange), ("Y", .green), ("Z", .blue)]
            : [("Gx", .orange), ("Gy", .green), ("Gz", .blue)]
    }

    var body: some View {
        VStack(spacing: compact ? 6 : 8) {
            if compact {
                HStack(spacing: 8) {
                    PredictionBanner(prediction: model.prediction, compact: true)
                    GraphModePicker(mode: $mode, compact: true)
                }
            } else {
                PredictionBanner(prediction: model.prediction)
                GraphModePicker(mode: $mode)
                GraphLegend(items: legendItems)
            }
            chart
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    private var chart: some View {
        let xMax = (model.samples.last?.index ?? 0)
        let window = max(60, min(240, model.samples.count))
        let xMin = max(0, xMax - window)

        
        return Chart {
            ForEach(model.samples) { point in
                let v = point.values(for: mode)
                LineMark(x: .value("Index", point.index), y: .value(mode.rawValue, v.0))
                    .foregroundStyle(by: .value("Axis", "X"))
                LineMark(x: .value("Index", point.index), y: .value(mode.rawValue, v.1))
                    .foregroundStyle(by: .value("Axis", "Y"))
                LineMark(x: .value("Index", point.index), y: .value(mode.rawValue, v.2))
                    .foregroundStyle(by: .value("Axis", "Z"))
            }
        }
        .chartXScale(domain: xMin...xMax)
        //.chartYAxis { AxisMarks(position: .leading) }
        .chartXAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(.white.opacity(0.15))
                AxisValueLabel()
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(.white.opacity(0.15))
                AxisValueLabel()
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
            }
        }
        .chartYAxisLabel(position: .automatic) {
            if !compact { Text(mode == .accel ? "Acceleration" : "Gyro (°/s)") }
        }
        .chartXAxisLabel(position: .bottom) {
            if !compact { Text("Sample") }
        }
        .chartLegend(.hidden)
        .background(Color.white.opacity(0.02))
        .cornerRadius(12)
        .overlay(alignment: .topTrailing) {
            if compact {
                GraphLegend(items: legendItems, compact: true)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.5), in: Capsule())
                    .padding(6)
            }
        }
        /*
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.3), lineWidth: 1)
        )
        */
    }
}

private struct GraphLegend: View {
    let items: [(name: String, color: Color)]
    var compact: Bool = false

    var body: some View {
        HStack(spacing: compact ? 12 : 18) {
            ForEach(items, id: \.name) { item in
                HStack(spacing: 6) {
                    Circle()
                        .fill(item.color)
                        .frame(width: 10, height: 10)
                    Text(item.name)
                        .font(.system(size: compact ? 14 : 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
    }
}
