//
//  GPSTelemetry.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
import Foundation
import Charts
import FirebaseDatabase
import FirebaseFirestore
internal import FirebaseAuth
import CoreLocation
import MapKit

// Function for GPS handling for displaying postion on Map in real time
@Observable
final class GPSTelemetry: NSObject, CLLocationManagerDelegate {
    // GPS variables
    private let manager = CLLocationManager()
    private(set) var kph: Int = 0
    private(set) var direction: String = "N"
    private(set) var latestLocation: CLLocation?

    private var lastDirectionDegrees: CLLocationDirection = 0
    private var hasDirection: Bool = false

    // Set map variables on intialization
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
        manager.allowsBackgroundLocationUpdates = false
        manager.pausesLocationUpdatesAutomatically = true
    }

    // Functon to start displaying postion on map
    func start() {
        // Request GPS authorization if needed
        if CLLocationManager.authorizationStatus() == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        // Start updating the GPS location
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            manager.headingFilter = 1 // degrees
            manager.startUpdatingHeading()
        }
    }

    // Stop updating location on Recording View close
    func stop() {
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
    }

    // CLLocationManagerDelegate for handling the location tracking and gathering speed with smoothing
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let speedMS = max(0, last.speed)
        let rawKPH = speedMS * 3.6
        // Low-pass filter speed (alpha 0.2)
        let smoothed = 0.8 * Double(kph) + 0.2 * rawKPH
        kph = Int(max(0, smoothed).rounded())

        // Smooth direction using course if valid
        if last.course >= 0 {
            let alpha = 0.2
            if !hasDirection { lastDirectionDegrees = last.course; hasDirection = true }
            let delta = angleDeltaDegrees(from: lastDirectionDegrees, to: last.course)
            lastDirectionDegrees = normalizeDegrees(lastDirectionDegrees + alpha * delta)
            direction = GPSTelemetry.directionString(from: lastDirectionDegrees)
        }
        latestLocation = last
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        // Fallback to heading if course wasn't available
        let trueHeading = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        direction = GPSTelemetry.directionString(from: trueHeading)
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
            if CLLocationManager.headingAvailable() {
                manager.startUpdatingHeading()
            }
        }
    }

    // Function for getting compass direction for an 8 point compass
    private static func directionString(from degrees: CLLocationDirection) -> String {
        // 8-point compass
        let dirs = ["N","NE","E","SE","S","SW","W","NW"]
        let index = Int((degrees + 22.5).truncatingRemainder(dividingBy: 360) / 45)
        return dirs[max(0, min(dirs.count - 1, index))]
    }

    // Functions for getting degrees required for determining compass position
    private func normalizeDegrees(_ deg: CLLocationDirection) -> CLLocationDirection {
        var d = deg.truncatingRemainder(dividingBy: 360)
        if d < 0 { d += 360 }
        return d
    }

    private func angleDeltaDegrees(from: CLLocationDirection, to: CLLocationDirection) -> CLLocationDirection {
        var diff = (to - from).truncatingRemainder(dividingBy: 360)
        if diff > 180 { diff -= 360 }
        if diff < -180 { diff += 360 }
        return diff
    }
}
