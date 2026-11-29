//
//  ServerConfig.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//


import Foundation

enum ServerConfig {
    static let hostKey = "serverHost"
    static let defaultHost = "127.0.0.1"
    static let port = 8000

    static var host: String {
        get { UserDefaults.standard.string(forKey: hostKey) ?? defaultHost }
        set { UserDefaults.standard.set(newValue, forKey: hostKey) }
    }

    static var httpBaseURL: URL {
        URL(string: "http://\(host):\(port)") ?? URL(string: "http://\(defaultHost):\(port)")!
    }

    static var websocketURL: String { "ws://\(host):\(port)/ws" }

    // An IP address like 192.168.2.12, or a host name like my-mac.local. No scheme, no port.
    static func isValid(_ host: String) -> Bool {
        guard !host.isEmpty, host.count <= 253 else { return false }
        let pattern = #"^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$"#
        return host.range(of: pattern, options: .regularExpression) != nil
    }
}
