//
//  LiveUploader.swift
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

// Function for uploading suspension data taken in from the websocket and sending it to Firebase.
@Observable
final class LiveUploader: NSObject, URLSessionWebSocketDelegate {
    @ObservationIgnored private var webSocketTask: URLSessionWebSocketTask?
    @ObservationIgnored private var session: URLSession!
    @ObservationIgnored private let socketURLString: String
    @ObservationIgnored private let basePath: String
    @ObservationIgnored var onConnectionChange: ((Bool) -> Void)?

    private(set) var isConnected: Bool = false
    
    private static let sensorKeys = ["accel_x", "accel_y", "accel_z", "gyro_x", "gyro_y", "gyro_z"]

    init(socketURLString: String, basePath: String = "sensors/current") {
        self.socketURLString = socketURLString
        self.basePath = basePath
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
    }

    func start() {
        stop()
        guard let uid = Auth.auth().currentUser?.uid else {
            print("[LiveUploader] No authenticated user; aborting start().")
            return
        }
        guard let url = URL(string: socketURLString) else {
            print("[LiveUploader] Invalid WebSocket URL: \(socketURLString)")
            return
        }
        let task = session.webSocketTask(with: url)
        webSocketTask = task
        task.resume()
        listen(on: task, uid: uid)
    }

    func stop() {
        let task = webSocketTask
        webSocketTask = nil
        task?.cancel(with: .goingAway, reason: nil)
        setConnected(false)
    }

    private func setConnected(_ value: Bool) {
        guard isConnected != value else { return }
        isConnected = value
        onConnectionChange?(value)
    }
    
    private func listen(on task: URLSessionWebSocketTask, uid: String) {
        task.receive { [weak self] result in
            // Ignore callbacks from a task that has been replaced or stopped
            guard let self, task === self.webSocketTask else { return }

            switch result {
            case .failure(let error):
                print("[LiveUploader] WebSocket receive error: \(error)")
                self.setConnected(false)
                return
            case .success(let message):
                switch message {
                case .string(let text):
                    self.handleText(text, uid: uid)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        self.handleText(text, uid: uid)
                    }
                @unknown default:
                    break
                }
            }
            self.listen(on: task, uid: uid)
        }
    }

    private func handleText(_ text: String, uid: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        let fields: [String: Any]
        if trimmed.hasPrefix("{") {
            guard let data = trimmed.data(using: .utf8),
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let parsed = Self.payload(fromJSON: json) else {
                print("[LiveUploader] Unrecognized JSON message: \(trimmed)")
                return
            }
            fields = parsed
        } else {
            // Old format: "ax,ay,az,gx,gy,gz"
            let parts = trimmed
                .split(separator: ",")
                .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard parts.count == 6 else {
                print("[LiveUploader] Expected 6 values, got \(parts.count): \(text)")
                return
            }
            var csv: [String: Any] = [:]
            for (key, value) in zip(Self.sensorKeys, parts) { csv[key] = value }
            fields = csv
        }

        var message = fields
        message["t"] = ServerValue.timestamp()
        Database.database().reference(withPath: "\(basePath)/\(uid)")
            .setValue(message) { error, _ in
                if let error { print("[LiveUploader] Failed to write live payload: \(error)") }
            }
    }

    private static func number(_ value: Any?) -> Double? {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) }
        return nil
    }

    // Pulls the six sensor values and the prediction out of the server's JSON. Returns nil if any sensor value is missing.
    private static func payload(fromJSON json: [String: Any]) -> [String: Any]? {
        var out: [String: Any] = [:]
        for key in sensorKeys {
            // Accepts both "accel" and "acel"
            let alias = key.replacingOccurrences(of: "accel", with: "acel")
            guard let value = number(json[key] ?? json[alias]) else { return nil }
            out[key] = value
        }
        if let label = json["prediction"] as? String {
            out["prediction"] = label     // null or missing just means no prediction yet
        }
        return out
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didOpenWithProtocol protocol: String?) {
        guard webSocketTask === self.webSocketTask else { return }
        setConnected(true)
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        guard webSocketTask === self.webSocketTask else { return }
        setConnected(false)
    }
}
