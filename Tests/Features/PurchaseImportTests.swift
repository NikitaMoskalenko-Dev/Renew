import Foundation
import Testing
@testable import Renew

private final class LinesReader: ScreenshotTextReader, @unchecked Sendable {
    /// Lines per image; the image data is just its index.
    var screens: [Int: [String]] = [:]
    var failing: Set<Int> = []

    func fragments(in imageData: Data) async throws -> [RecognizedFragment] {
        let index = Int(imageData.first ?? 0)
        if failing.contains(index) { throw ScreenReadError.unreadableImage }
        return (screens[index] ?? []).enumerated().map { offset, text in
            RecognizedFragment(text: text, minX: 0.1, midY: 0.1 + Double(offset) * 0.05, height: 0.02)
        }
    }
}

@MainActor
@Suite("Purchase import")
struct PurchaseImportTests {
    private func make(_ reader: LinesReader) -> PurchaseImportViewModel {
        PurchaseImportViewModel(reader: reader, now: { day(2025, 12, 10) }, calendar: utc)
    }

    private func images(_ count: Int) -> [Data] { (0..<count).map { Data([UInt8($0)]) } }

    @Test func foundPurchasesFromAllScreenshotsGoToConfirmation() async {
        let reader = LinesReader()
        reader.screens = [
            0: ["Dec 8, 2025", "Game $4.99", "Coins"],
            1: ["Dec 8, 2025", "Game $4.99", "Coins", "Dec 1, 2025", "Halide $59.99", "Unlock"],
        ]
        let vm = make(reader)
        await vm.process(images(2))
        #expect(vm.batch?.candidates.map(\.name) == ["Coins", "Unlock"])
        #expect(vm.phase == .idle)
    }

    @Test func aScreenWithoutPricesFindsNothing() async {
        let reader = LinesReader()
        reader.screens = [0: ["Purchase History", "Some App", "Free"]]
        let vm = make(reader)
        await vm.process(images(1))
        #expect(vm.phase == .nothingFound)
        #expect(vm.batch == nil)
    }

    @Test func onlyUnreadableImagesFail() async {
        let reader = LinesReader()
        reader.failing = [0]
        let vm = make(reader)
        await vm.process(images(1))
        if case .failed = vm.phase {} else { Issue.record("expected a failure, got \(vm.phase)") }
    }

    @Test func confirmationSkipsWhatIsStoredAndAddsTheRest() {
        let parser = PurchaseHistoryParser(now: day(2025, 12, 10), calendar: utc)
        let candidates = parser.parse(lines: ["Dec 8, 2025", "Game $4.99", "Coins", "Halide $59.99", "Unlock", "Telegram $1.99", "Stickers"])
        let store = AppStore()
        store.save(candidates[0].purchase)

        let vm = PurchaseImportConfirmationViewModel(candidates: candidates, store: store, calendar: utc)
        #expect(vm.isAlreadyAdded(candidates[0]))
        #expect(!vm.isSelected(candidates[0]))
        #expect(vm.selectedCount == 2)

        vm.toggle(candidates[0])
        #expect(vm.selectedCount == 2)
        vm.toggle(candidates[2])
        #expect(vm.selectedCount == 1)

        #expect(vm.add())
        #expect(Set(store.purchases.map(\.name)) == ["Coins", "Unlock"])
        #expect(store.purchases.first { $0.name == "Unlock" }?.app == "Halide")
    }
}
