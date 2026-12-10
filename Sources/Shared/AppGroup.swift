import Foundation

/// The container the app shares with its widgets and share extension.
/// Its id comes from Info.plist (`RenewAppGroup`), which Tuist fills from the bundle id.
enum AppGroup {
    static var identifier: String? {
        Bundle.main.object(forInfoDictionaryKey: "RenewAppGroup") as? String
    }

    static var containerURL: URL? {
        identifier.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }
    }

    /// A file in the shared container, or nil where there is none (tests, a missing entitlement).
    static func file(_ name: String) -> URL? {
        containerURL?.appendingPathComponent(name)
    }
}

/// Reads and writes one Codable value as a JSON file.
struct JSONFile<Value: Codable> {
    let url: URL

    func read() -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? Self.decoder.decode(Value.self, from: data)
    }

    func write(_ value: Value) throws {
        try Self.encoder.encode(value).write(to: url, options: .atomic)
    }

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
