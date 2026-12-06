//
//  ServerStatusMonitor.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-30.
//


import SwiftUI
import Observation

struct ServerStatus: Decodable {
    let connected: Bool
    let csv_logging: Bool
    let csv_file: String?
}

@MainActor
@Observable
final class ServerStatusMonitor {
    enum State { case unknown, healthy, notLogging, unreachable }

    var state: State = .unknown
    var lastRefresh: Date?

    private var task: Task<Void, Never>?

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.check()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func check() async {
        var request = URLRequest(url: ServerConfig.httpBaseURL.appendingPathComponent("status"))
        request.timeoutInterval = 8
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let status = try JSONDecoder().decode(ServerStatus.self, from: data)
            if !status.connected {
                state = .unreachable          // server up, sensor not connected
            } else {
                state = status.csv_logging ? .healthy : .notLogging
            }
        } catch {
            state = .unreachable
        }
        lastRefresh = Date()
    }
}
