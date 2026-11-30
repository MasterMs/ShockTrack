//
//  ServerConfig.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import Foundation

enum ServerConfig {
    static let urlKey = "serverURL"
    static let defaultURL = "https://your-tunnel.trycloudflare.com"

    // The saved server address, e.g. "https://abc.trycloudflare.com" or "http://192.168.2.12:8000"
    static var urlString: String {
        get { UserDefaults.standard.string(forKey: urlKey) ?? defaultURL }
        set {
            if let clean = normalized(newValue) {
                UserDefaults.standard.set(clean, forKey: urlKey)
            }
        }
    }

    // Base URL for the HTTP commands (/startCSV, /stopCSV)
    static var httpBaseURL: URL {
        URL(string: urlString) ?? URL(string: defaultURL)!
    }

    // Same server as a websocket: https becomes wss, http becomes ws, path is /ws
    static var websocketURL: String {
        guard var c = URLComponents(url: httpBaseURL, resolvingAgainstBaseURL: false) else { return "" }
        c.scheme = (c.scheme == "https") ? "wss" : "ws"
        c.path = "/ws"
        return c.string ?? ""
    }

    // Returns a clean "scheme://host[:port]", or nil if the input isn't a usable address.
    // A bare host like "abc.trycloudflare.com" is treated as https.
    static func normalized(_ input: String) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") { text = "https://" + text }
        guard let c = URLComponents(string: text),
              let scheme = c.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = c.host, !host.isEmpty else { return nil }

        var out = URLComponents()
        out.scheme = scheme
        out.host = host
        out.port = c.port
        return out.string
    }
}
