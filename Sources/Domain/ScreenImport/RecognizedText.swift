import Foundation

/// One piece of text found by OCR. Coordinates are 0...1 with the origin at the top left.
struct RecognizedFragment: Equatable, Sendable {
    var text: String
    var minX: Double
    var midY: Double
    var height: Double
}

enum ScreenReadError: LocalizedError {
    case unreadableImage

    var errorDescription: String? { String(localized: "This image could not be read.") }
}

/// Reads the text of a screenshot. The Vision implementation lives in `Data`; tests use a fake.
protocol ScreenshotTextReader: Sendable {
    func fragments(in imageData: Data) async throws -> [RecognizedFragment]
}

enum ScreenRows {
    /// Fragments on the same visual row are joined left to right; rows go from top to bottom.
    /// This keeps "Netflix" and its right-aligned price together even when OCR returns them separately.
    static func lines(from fragments: [RecognizedFragment]) -> [String] {
        let usable = fragments
            .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.midY < $1.midY }

        var rows: [[RecognizedFragment]] = []
        for fragment in usable {
            if let first = rows.last?.first,
               abs(fragment.midY - first.midY) < max(first.height, fragment.height) * 0.5 {
                rows[rows.count - 1].append(fragment)
            } else {
                rows.append([fragment])
            }
        }
        return rows.map { row in
            row.sorted { $0.minX < $1.minX }
                .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                .joined(separator: " ")
        }
    }
}
