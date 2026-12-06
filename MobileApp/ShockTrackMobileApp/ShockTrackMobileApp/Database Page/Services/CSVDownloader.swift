//
//  CSVDownloader.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-12-02.
//


import SwiftUI
import UIKit

enum CSVDownloadError: LocalizedError {
    case badLink, failed(Int)
    var errorDescription: String? {
        switch self {
        case .badLink: return "This recording has no valid file link."
        case .failed(let code): return "The server returned an error (\(code))."
        }
    }
}

struct CSVDownloader {
    /// Downloads the CSV and returns a local file URL named after the server's filename.
    func download(from link: String?) async throws -> URL {
        guard let link, let url = URL(string: link) else { throw CSVDownloadError.badLink }

        let (tempURL, response) = try await URLSession.shared.download(from: url)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw CSVDownloadError.failed(http.statusCode)
        }

        var name = response.suggestedFilename ?? url.lastPathComponent
        if !name.lowercased().hasSuffix(".csv") { name += ".csv" }

        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: tempURL, to: dest)
        return dest
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
