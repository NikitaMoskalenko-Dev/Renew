import Foundation
import Testing
@testable import Renew

private final class FakeReader: ScreenshotTextReader, @unchecked Sendable {
    /// Lines per image; the image data is just its index.
    var screens: [Int: [String]] = [:]
    var failing: Set<Int> = []
    private(set) var calls = 0

    func fragments(in imageData: Data) async throws -> [RecognizedFragment] {
        calls += 1
        let index = Int(imageData.first ?? 0)
        if failing.contains(index) { throw ScreenReadError.unreadableImage }
        return (screens[index] ?? []).enumerated().map { offset, text in
            RecognizedFragment(text: text, minX: 0.1, midY: 0.1 + Double(offset) * 0.05, height: 0.02)
        }
    }
}

private let netflix = ["Netflix", "Premium", "Renews Jun 12, 2025", "$22.99/month"]
private let spotify = ["Spotify", "Family", "Renews Jul 4, 2025", "$17.99/month"]

@MainActor
@Suite("Screenshot import view model")
struct ScreenshotImportViewModelTests {
    private func make(_ reader: FakeReader) -> ScreenshotImportViewModel {
        ScreenshotImportViewModel(reader: reader, now: { day(2025, 5, 10) }, calendar: utc)
    }

    private func images(_ count: Int) -> [Data] { (0..<count).map { Data([UInt8($0)]) } }

    @Test func startsIdle() {
        let vm = make(FakeReader())
        #expect(vm.phase == .idle)
        #expect(vm.batch == nil)
    }

    @Test func foundSubscriptionsGoToTheConfirmationScreen() async {
        let reader = FakeReader()
        reader.screens = [0: netflix + spotify]
        let vm = make(reader)

        await vm.process(images(1))

        #expect(vm.batch?.candidates.map(\.name) == ["Netflix", "Spotify"])
        #expect(vm.phase == .idle)
    }

    @Test func overlappingScreenshotsAreMerged() async {
        let reader = FakeReader()
        reader.screens = [0: netflix + spotify, 1: spotify + ["Hulu", "Basic", "Renews Jun 20, 2025", "$9.99/month"]]
        let vm = make(reader)

        await vm.process(images(2))

        #expect(vm.batch?.candidates.map(\.name) == ["Netflix", "Spotify", "Hulu"])
    }

    @Test func aScreenWithoutSubscriptionsSaysSo() async {
        let reader = FakeReader()
        reader.screens = [0: ["Hello", "Nice sunset"]]
        let vm = make(reader)

        await vm.process(images(1))

        #expect(vm.phase == .nothingFound)
        #expect(vm.batch == nil)
    }

    @Test func noPhotosIsAFailure() async {
        let vm = make(FakeReader())
        await vm.process([])
        guard case .failed = vm.phase else { Issue.record("expected a failure"); return }
    }

    @Test func ifEveryImageIsUnreadableItFails() async {
        let reader = FakeReader()
        reader.failing = [0, 1]
        let vm = make(reader)

        await vm.process(images(2))

        guard case .failed = vm.phase else { Issue.record("expected a failure"); return }
        #expect(vm.batch == nil)
    }

    @Test func oneUnreadableImageDoesNotStopTheOthers() async {
        let reader = FakeReader()
        reader.screens = [1: netflix]
        reader.failing = [0]
        let vm = make(reader)

        await vm.process(images(2))

        #expect(vm.batch?.candidates.map(\.name) == ["Netflix"])
    }

    @Test func readsAtMostFiveImages() async {
        let reader = FakeReader()
        let vm = make(reader)

        await vm.process(images(8))

        #expect(reader.calls == ScreenshotImportViewModel.maxImages)
    }

    @Test func resetClearsTheResult() async {
        let reader = FakeReader()
        reader.screens = [0: netflix]
        let vm = make(reader)
        await vm.process(images(1))

        vm.reset()

        #expect(vm.batch == nil)
        #expect(vm.phase == .idle)
    }

    @Test func aNewAttemptReplacesAnEarlierError() async {
        let reader = FakeReader()
        reader.screens = [0: ["Hello"], 1: netflix]
        let vm = make(reader)
        await vm.process(images(1))
        #expect(vm.phase == .nothingFound)

        await vm.process([Data([1])])

        #expect(vm.phase == .idle)
        #expect(vm.batch != nil)
    }
}
