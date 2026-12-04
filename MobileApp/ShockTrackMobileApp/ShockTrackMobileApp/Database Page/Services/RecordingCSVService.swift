import Foundation

struct RecordingCSVPoint: Identifiable {
    static let predictionOrder = [
        "idle", "braking", "coasting", "accelerating", "cruising"
    ]

    let id: Int
    let timestamp: Date
    let acelX: Double
    let acelY: Double
    let acelZ: Double
    let gyroX: Double
    let gyroY: Double
    let gyroZ: Double
    let prediction: String?

    var predictionLevel: Double? {
        guard let prediction,
              let index = Self.predictionOrder.firstIndex(of: prediction) else {
            return nil
        }
        return Double(index)
    }
}

struct RecordingCSV {
    let data: Data
    let points: [RecordingCSVPoint]
}

struct RecordingCSVService {
    func fetch(filePath: String) async throws -> RecordingCSV {
        let pathComponents = filePath.split(separator: "/")
        guard pathComponents.count == 4,
              pathComponents[0] == "users",
              pathComponents[2] == "sessions" else {
            throw RecordingCSVError.invalidStoragePath
        }

        let sessionID = String(pathComponents[3])
        guard sessionID.lowercased().hasSuffix(".csv") else {
            throw RecordingCSVError.invalidStoragePath
        }

        let url = ServerConfig.httpBaseURL
            .appendingPathComponent("logs")
            .appendingPathComponent(sessionID)
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let response = response as? HTTPURLResponse else {
            throw RecordingCSVError.invalidResponse
        }
        guard (200..<300).contains(response.statusCode) else {
            throw RecordingCSVError.httpStatus(response.statusCode)
        }
        guard let csv = String(data: data, encoding: .utf8) else {
            throw RecordingCSVError.invalidEncoding
        }

        return RecordingCSV(data: data, points: try parse(csv))
    }

    private func parse(_ csv: String) throws -> [RecordingCSVPoint] {
        let rows = csv.split(whereSeparator: \.isNewline).map(String.init)
        guard let headerRow = rows.first else {
            throw RecordingCSVError.emptyFile
        }

        let headers = parseRow(headerRow).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines.union(
                CharacterSet(charactersIn: "\u{feff}")
            ))
        }
        var columnIndices: [String: Int] = [:]
        for (index, header) in headers.enumerated() where columnIndices[header] == nil {
            columnIndices[header] = index
        }

        let requiredColumns = [
            "timestamp", "acel_x", "acel_y", "acel_z", "gyro_x", "gyro_y", "gyro_z"
        ]
        for column in requiredColumns where columnIndices[column] == nil {
            throw RecordingCSVError.missingColumn(column)
        }

        let points = rows.dropFirst().enumerated().compactMap { index, row -> RecordingCSVPoint? in
            let fields = parseRow(row)

            func field(_ name: String) -> String? {
                guard let column = columnIndices[name], fields.indices.contains(column) else {
                    return nil
                }
                return fields[column].trimmingCharacters(in: .whitespacesAndNewlines)
            }

            guard let rawTimestamp = field("timestamp"),
                  let timestamp = Self.parseTimestamp(rawTimestamp),
                  let acelX = Self.finiteDouble(field("acel_x")),
                  let acelY = Self.finiteDouble(field("acel_y")),
                  let acelZ = Self.finiteDouble(field("acel_z")),
                  let gyroX = Self.finiteDouble(field("gyro_x")),
                  let gyroY = Self.finiteDouble(field("gyro_y")),
                  let gyroZ = Self.finiteDouble(field("gyro_z")) else {
                return nil
            }

            let rawPrediction = field("prediction")?.lowercased()
            let prediction = rawPrediction.flatMap {
                RecordingCSVPoint.predictionOrder.contains($0) ? $0 : nil
            }

            return RecordingCSVPoint(
                id: index,
                timestamp: timestamp,
                acelX: acelX,
                acelY: acelY,
                acelZ: acelZ,
                gyroX: gyroX,
                gyroY: gyroY,
                gyroZ: gyroZ,
                prediction: prediction
            )
        }

        guard !points.isEmpty else {
            throw RecordingCSVError.noValidSamples
        }
        return points
    }

    private func parseRow(_ row: String) -> [String] {
        var fields: [String] = []
        var field = ""
        var isQuoted = false
        var index = row.startIndex

        while index < row.endIndex {
            let character = row[index]
            if character == "\"" {
                let nextIndex = row.index(after: index)
                if isQuoted, nextIndex < row.endIndex, row[nextIndex] == "\"" {
                    field.append("\"")
                    index = row.index(after: nextIndex)
                    continue
                }
                isQuoted.toggle()
            } else if character == ",", !isQuoted {
                fields.append(field)
                field = ""
            } else {
                field.append(character)
            }
            index = row.index(after: index)
        }

        fields.append(field)
        return fields
    }

    private static func finiteDouble(_ value: String?) -> Double? {
        guard let value, let number = Double(value), number.isFinite else { return nil }
        return number
    }

    private static func parseTimestamp(_ value: String) -> Date? {
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoFormatter.date(from: value) { return date }
        isoFormatter.formatOptions = [.withInternetDateTime]
        if let date = isoFormatter.date(from: value) { return date }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        for format in ["yyyy-MM-dd HH:mm:ss.SSS", "yyyy-MM-dd HH:mm:ss"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: value) { return date }
        }
        return nil
    }
}

private enum RecordingCSVError: LocalizedError {
    case invalidStoragePath
    case invalidResponse
    case httpStatus(Int)
    case invalidEncoding
    case emptyFile
    case missingColumn(String)
    case noValidSamples

    var errorDescription: String? {
        switch self {
        case .invalidStoragePath:
            return "This recording doesn't have a valid Firebase CSV path."
        case .invalidResponse:
            return "The server returned an invalid CSV response."
        case .httpStatus(let status) where status == 404:
            return "The CSV for this recording wasn't found on the server."
        case .httpStatus(let status):
            return "The server couldn't load this CSV (HTTP \(status))."
        case .invalidEncoding:
            return "The CSV response isn't valid UTF-8."
        case .emptyFile:
            return "The CSV file is empty."
        case .missingColumn(let column):
            return "The CSV is missing the \(column) column."
        case .noValidSamples:
            return "The CSV doesn't contain any valid sensor samples."
        }
    }
}
