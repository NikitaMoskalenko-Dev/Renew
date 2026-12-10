#if DEBUG
import Foundation
import Observation
import SwiftData

/// Switches the whole app between the real data and a throwaway mock dataset.
///
/// The two never mix: the real repository is left alone while mock is shown, and mock lives only in memory,
/// so nothing about it is ever written to the real store. Mock keeps its edits until the app quits or it is reset.
@MainActor
@Observable
final class DataModeController {
    private(set) var mode: DataMode

    private let store: AppStore
    private let real: any RenewRepository
    private let makeMock: () throws -> any RenewRepository
    private let modeStore: DataModeStore
    private var mock: (any RenewRepository)?

    /// - Parameters:
    ///   - mock: a mock repository that is already filled, when the app starts in mock mode.
    init(
        store: AppStore,
        real: any RenewRepository,
        mock: (any RenewRepository)? = nil,
        makeMock: @escaping () throws -> any RenewRepository = { try DataModeController.makeFilledMock() },
        modeStore: DataModeStore = DataModeStore()
    ) {
        self.store = store
        self.real = real
        self.mock = mock
        self.makeMock = makeMock
        self.modeStore = modeStore
        self.mode = mock == nil ? .real : .mock
    }

    /// An in-memory repository with the full mock dataset.
    static func makeFilledMock() throws -> any RenewRepository {
        let container = try RenewPersistence.makeContainer(inMemory: true)
        let repository = SwiftDataRenewRepository(context: container.mainContext, keeping: container)
        try MockData.populate(repository)
        return repository
    }

    func switchTo(_ newMode: DataMode) {
        guard newMode != mode else { return }
        do {
            switch newMode {
            case .real:
                store.use(real, isMock: false)
            case .mock:
                let repository = try mock ?? makeMock()
                mock = repository
                store.use(repository, isMock: true)
            }
            mode = newMode
            modeStore.mode = newMode
        } catch {
            store.lastError = error.localizedDescription
        }
    }

    /// Throws the mock edits away and builds the dataset again. Only meaningful in mock mode.
    func resetMock() {
        guard mode == .mock else { return }
        do {
            let fresh = try makeMock()
            mock = fresh
            store.use(fresh, isMock: true)
        } catch {
            store.lastError = error.localizedDescription
        }
    }
}
#endif
