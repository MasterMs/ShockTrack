//
//  LiveSensorData.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

// Variables for suspension data received from websocket
struct LiveSensorData: Codable {
    let accel_x: Double
    let accel_y: Double
    let accel_z: Double
    let gyro_x: Double
    let gyro_y: Double
    let gyro_z: Double
}
