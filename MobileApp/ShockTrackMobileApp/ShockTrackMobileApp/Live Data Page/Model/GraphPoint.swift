//
//  GraphPoint.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import Foundation

struct GraphPoint: Identifiable {
    let id = UUID()
    let index: Int
    let x: Double, y: Double, z: Double       // acceleration
    let gx: Double, gy: Double, gz: Double    // gyro
    let time: Date

    func values(for mode: GraphMode) -> (Double, Double, Double) {
        mode == .accel ? (x, y, z) : (gx, gy, gz)
    }
}

enum GraphMode: String, CaseIterable, Identifiable {
    case accel = "Acceleration"
    case gyro = "Gyro"
    var id: String { rawValue }
}

