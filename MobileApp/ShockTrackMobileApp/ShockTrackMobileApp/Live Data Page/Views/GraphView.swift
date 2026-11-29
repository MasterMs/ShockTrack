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
        .chartYAxis { AxisMarks(position: .leading) }
        .chartYAxisLabel(position: .automatic) {
            if !compact { Text(mode == .accel ? "Acceleration" : "Gyro (°/s)") }
        }
        .chartXAxisLabel(position: .bottom) {
            if !compact { Text("Sample") }
        }
        .chartLegend(position: compact ? .overlay : .bottom,
                     alignment: compact ? .topTrailing : .center)
        .background(Color.white.opacity(0.02))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.3), lineWidth: 1)
        )
    }
}
