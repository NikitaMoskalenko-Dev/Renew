import Foundation
import Testing
import UIKit
@testable import Renew

/// Draws a screen like Settings > Subscriptions and runs the real OCR on it.
/// It proves the Vision wiring works; it is a drawing, not a real Apple screenshot.
@Suite("Vision text reader")
struct VisionTextReaderTests {
    private func render(_ rows: [(text: String, y: CGFloat, size: CGFloat, gray: Bool)]) -> Data {
        let size = CGSize(width: 390, height: 844)
        return UIGraphicsImageRenderer(size: size).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for row in rows {
                (row.text as NSString).draw(
                    at: CGPoint(x: 24, y: row.y),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: row.size, weight: row.size > 16 ? .semibold : .regular),
                        .foregroundColor: row.gray ? UIColor.darkGray : UIColor.black,
                    ]
                )
            }
        }
    }

    @Test func readsADrawnSubscriptionsScreen() async throws {
        let png = render([
            ("Subscriptions", 80, 28, false),
            ("Netflix", 160, 20, false),
            ("Premium", 190, 15, true),
            ("Renews Jun 12, 2025", 212, 15, true),
            ("$22.99/month", 234, 15, true),
            ("Spotify", 300, 20, false),
            ("Family", 330, 15, true),
            ("Renews Jul 4, 2025", 352, 15, true),
            ("$17.99/month", 374, 15, true),
        ])

        let fragments = try await VisionTextReader().fragments(in: png)
        let lines = ScreenRows.lines(from: fragments)
        let result = SubscriptionScreenParser(now: day(2025, 5, 10), calendar: utc).parse(lines: lines)

        #expect(result.map(\.name) == ["Netflix", "Spotify"], "OCR lines: \(lines)")
        #expect(result.map(\.plan) == ["Premium", "Family"], "OCR lines: \(lines)")
        #expect(result.map(\.price) == [Decimal(string: "22.99"), Decimal(string: "17.99")], "OCR lines: \(lines)")
    }

    @Test func refusesBytesThatAreNotAnImage() async {
        await #expect(throws: ScreenReadError.self) {
            _ = try await VisionTextReader().fragments(in: Data([1, 2, 3, 4]))
        }
    }
}
