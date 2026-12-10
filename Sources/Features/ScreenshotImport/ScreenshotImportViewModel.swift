import Foundation
import Observation

/// What a screenshot import found, ready for the confirmation screen.
struct ImportBatch: Identifiable, Hashable {
    let id = UUID()
    let candidates: [ImportCandidate]
}

@MainActor
@Observable
final class ScreenshotImportViewModel {
    enum Phase: Equatable {
        case idle
        case reading
        case failed(String)
        case nothingFound
    }

    static let maxImages = 5

    private(set) var phase: Phase = .idle
    /// Set when candidates were found; the view pushes the confirmation screen for it.
    var batch: ImportBatch?

    private let reader: any ScreenshotTextReader
    private let now: () -> Date
    private let calendar: Calendar

    init(reader: any ScreenshotTextReader, now: @escaping () -> Date = { .now }, calendar: Calendar = .current) {
        self.reader = reader
        self.now = now
        self.calendar = calendar
    }

    var isReading: Bool { phase == .reading }

    /// Reads every image and merges what was found. One unreadable image does not stop the others.
    func process(_ images: [Data]) async {
        guard !images.isEmpty else {
            phase = .failed(String(localized: "The photos could not be opened. Try again."))
            return
        }
        phase = .reading

        let parser = SubscriptionScreenParser(now: now(), calendar: calendar)
        var groups: [[ImportCandidate]] = []
        var unreadable = 0
        for data in images.prefix(Self.maxImages) {
            do {
                let lines = ScreenRows.lines(from: try await reader.fragments(in: data))
                groups.append(parser.parse(lines: lines))
            } catch {
                unreadable += 1
            }
        }

        guard !Task.isCancelled else { phase = .idle; return }
        if unreadable == min(images.count, Self.maxImages) {
            phase = .failed(String(localized: "The screenshot could not be read. Try another one."))
            return
        }
        let candidates = ImportMatching.merge(groups)
        if candidates.isEmpty {
            phase = .nothingFound
        } else {
            phase = .idle
            batch = ImportBatch(candidates: candidates)
        }
    }

    func reset() {
        phase = .idle
        batch = nil
    }
}
