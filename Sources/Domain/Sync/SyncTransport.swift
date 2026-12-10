import Foundation

/// Where in the stream of remote changes a device has got to. The content is up to the transport
/// (a CloudKit change token today, a server cursor later), the app only stores and returns it.
struct SyncCursor: Codable, Hashable, Sendable {
    var token: Data?

    static let start = SyncCursor(token: nil)
}

struct SyncPull: Sendable {
    var records: [SyncRecord]
    var cursor: SyncCursor
}

/// Moves `SyncRecord`s between this device and somewhere shared. Not used yet: groups are local for now.
/// The first real implementation will be CloudKit (iOS only); a server can replace it later without touching
/// the repositories, because both sides only speak `SyncRecord`.
protocol SyncTransport: Sendable {
    func push(_ records: [SyncRecord]) async throws
    func pull(after cursor: SyncCursor) async throws -> SyncPull
}

/// The transport used while there is nothing to sync with.
struct LocalOnlyTransport: SyncTransport {
    func push(_ records: [SyncRecord]) async throws {}

    func pull(after cursor: SyncCursor) async throws -> SyncPull {
        SyncPull(records: [], cursor: cursor)
    }
}
