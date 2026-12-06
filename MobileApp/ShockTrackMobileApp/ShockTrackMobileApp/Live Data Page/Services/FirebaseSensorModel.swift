//
//  FirebaseSensorModel.swift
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

// Function for receving sensor data recieved from the websocket
@Observable
final class FirebaseSensorModel {
    var samples: [GraphPoint] = []
    private var index: Int = 0
    private let maxCount: Int

    private var ref: DatabaseReference?
    private var handle: DatabaseHandle?
    private let path: String
    
    var prediction: String?

    init(path: String = "sensors/current", maxCount: Int = 240) {
        self.path = path
        self.maxCount = maxCount
    }

    func start() {
        stop()
        guard let uid = Auth.auth().currentUser?.uid else {
            print("[FirebaseSensorModel] No authenticated user; aborting start().")
            return
        }
        let fullPath = path.hasSuffix("/") ? path + uid : path + "/" + uid
        let ref = Database.database().reference(withPath: fullPath)
        self.ref = ref
        // Listen for value changes on the node that contains the six fields
        handle = ref.observe(.value) { [weak self] (snapshot: DataSnapshot) in
            guard let self else { return }
            guard let dict = snapshot.value as? [String: Any] else { return }
            func d(_ key: String) -> Double? {
                if let v = dict[key] as? Double { return v }
                if let s = dict[key] as? String, let v = Double(s) { return v }
                if let n = dict[key] as? NSNumber { return n.doubleValue }
                return nil
            }
            guard let ax = d("accel_x"),
                  let ay = d("accel_y"),
                  let az = d("accel_z"),
                  let gx = d("gyro_x"),
                  let gy = d("gyro_y"),
                  let gz = d("gyro_z") else {
                return
            }
            prediction = dict["prediction"] as? String
            // Build and append a new sample
            let point = GraphPoint(index: index, x: ax, y: ay, z: az, gx: gx, gy: gy, gz: gz, time: Date())
            samples.append(point)
            index += 1
            if samples.count > maxCount {
                samples.removeFirst(samples.count - maxCount)
            }
        }
    }

    func stop() {
        if let ref, let handle {
            ref.removeObserver(withHandle: handle)
        }
        handle = nil
        ref = nil
    }
}
