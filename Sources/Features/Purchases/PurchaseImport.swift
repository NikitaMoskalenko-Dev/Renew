import PhotosUI
import SwiftUI

/// "+" on the purchases screen: read purchases from screenshots, or type one in.
struct AddPurchaseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.sm) {
                    NavigationLink {
                        PurchaseImportView(viewModel: PurchaseImportViewModel(reader: VisionTextReader())) { dismiss() }
                    } label: {
                        OptionRow(systemImage: "camera", title: "From a screenshot", subtitle: "Import your Apple purchase history")
                    }
                    NavigationLink {
                        PurchaseFormView(viewModel: PurchaseFormViewModel(store: store)) { dismiss() }
                    } label: {
                        OptionRow(systemImage: "square.and.pencil", title: "Enter manually", subtitle: "What, where, price and date")
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, Spacing.lg)
            }
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle("Add purchase")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Reading screenshots

/// What a purchase-history screenshot import found, ready for the confirmation screen.
struct PurchaseImportBatch: Identifiable, Hashable {
    let id = UUID()
    let candidates: [PurchaseCandidate]
}

@MainActor
@Observable
final class PurchaseImportViewModel {
    enum Phase: Equatable {
        case idle
        case reading
        case failed(String)
        case nothingFound
    }

    static let maxImages = 5

    private(set) var phase: Phase = .idle
    /// Set when purchases were found; the view pushes the confirmation screen for it.
    var batch: PurchaseImportBatch?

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

        let parser = PurchaseHistoryParser(now: now(), calendar: calendar)
        var groups: [[PurchaseCandidate]] = []
        var unreadable = 0
        for data in images.prefix(Self.maxImages) {
            do {
                groups.append(parser.parse(lines: ScreenRows.lines(from: try await reader.fragments(in: data))))
            } catch {
                unreadable += 1
            }
        }

        guard !Task.isCancelled else { phase = .idle; return }
        if unreadable == min(images.count, Self.maxImages) {
            phase = .failed(String(localized: "The screenshot could not be read. Try another one."))
            return
        }
        let candidates = PurchaseHistoryParser.merge(groups)
        if candidates.isEmpty {
            phase = .nothingFound
        } else {
            phase = .idle
            batch = PurchaseImportBatch(candidates: candidates)
        }
    }
}

struct PurchaseImportView: View {
    @State private var viewModel: PurchaseImportViewModel
    @State private var selection: [PhotosPickerItem] = []
    @Environment(AppStore.self) private var store
    let onFinish: () -> Void

    init(viewModel: PurchaseImportViewModel, onFinish: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onFinish = onFinish
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Import purchases")
                        .font(.renewTitle1)
                        .foregroundStyle(Color.renew.textPrimary)
                    Text("Renew reads your Apple purchase history. The text is recognized on your device and the image is never uploaded.")
                        .font(.renewSubhead)
                        .foregroundStyle(Color.renew.textSecondary)
                }

                VStack(alignment: .leading, spacing: Spacing.sm) {
                    step(1, "Open Settings, tap your name, then Media & Purchases → View Account → Purchase History.")
                    step(2, "Take a screenshot. For a long list, scroll and take another.")
                    step(3, "Choose up to \(PurchaseImportViewModel.maxImages) screenshots below.")
                }
                .padding(Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .renewCard()

                // The picker label is a Sendable closure, so it gets a plain value, not the view model.
                let pickerTitle = viewModel.isReading
                    ? String(localized: "Reading…") : String(localized: "Choose screenshots")
                PhotosPicker(selection: $selection, maxSelectionCount: PurchaseImportViewModel.maxImages, matching: .images) {
                    Label(pickerTitle, systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.renewPrimary)
                .disabled(viewModel.isReading)

                status
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxl)
        }
        .background(Color.renew.bgScreen.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selection) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var images: [Data] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self) { images.append(data) }
                }
                selection = []
                await viewModel.process(images)
            }
        }
        .navigationDestination(item: $viewModel.batch) { batch in
            PurchaseImportConfirmationView(
                viewModel: PurchaseImportConfirmationViewModel(candidates: batch.candidates, store: store),
                onFinish: onFinish
            )
        }
    }

    @ViewBuilder
    private var status: some View {
        switch viewModel.phase {
        case .idle:
            EmptyView()
        case .reading:
            HStack(spacing: Spacing.md) {
                ProgressView()
                Text("Reading your screenshot…")
                    .font(.renewSubhead)
                    .foregroundStyle(Color.renew.textSecondary)
            }
        case .failed(let message):
            problem(message)
        case .nothingFound:
            problem(String(localized: "No purchases found. Make sure the screenshot shows the purchase history with prices."))
        }
    }

    private func problem(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(message)
                .font(.renewSubhead)
                .foregroundStyle(Color.renew.danger)
            NavigationLink {
                PurchaseFormView(viewModel: PurchaseFormViewModel(store: store), onFinish: onFinish)
            } label: {
                Text("Enter manually instead")
            }
            .buttonStyle(.renewSecondary)
        }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
            Text("\(number)")
                .font(.renewSubheadSemibold)
                .foregroundStyle(Color.renew.accent)
                .frame(width: 20)
            Text(text)
                .font(.renewSubhead)
                .foregroundStyle(Color.renew.textPrimary)
        }
    }
}

// MARK: - Confirming

@MainActor
@Observable
final class PurchaseImportConfirmationViewModel {
    let candidates: [PurchaseCandidate]
    private(set) var selected: Set<PurchaseCandidate.ID>
    private let alreadyAdded: Set<PurchaseCandidate.ID>
    private let store: AppStore

    init(candidates: [PurchaseCandidate], store: AppStore, calendar: Calendar = .current) {
        self.candidates = candidates
        self.store = store
        let stored = store.purchases
        let added = Set(candidates.filter { candidate in stored.contains { candidate.matches($0, calendar: calendar) } }.map(\.id))
        alreadyAdded = added
        selected = Set(candidates.map(\.id)).subtracting(added)
    }

    func isAlreadyAdded(_ candidate: PurchaseCandidate) -> Bool { alreadyAdded.contains(candidate.id) }
    func isSelected(_ candidate: PurchaseCandidate) -> Bool { selected.contains(candidate.id) }

    func toggle(_ candidate: PurchaseCandidate) {
        guard !isAlreadyAdded(candidate) else { return }
        if selected.contains(candidate.id) { selected.remove(candidate.id) } else { selected.insert(candidate.id) }
    }

    var selectedCount: Int { selected.count }

    /// Saves the chosen purchases. Returns false if saving failed; the store then holds the error.
    /// Saved bottom-up: the list shows the newest-added first within a day, so this keeps the screenshot's order.
    func add() -> Bool {
        candidates.filter { selected.contains($0.id) }.reversed().allSatisfy { store.save($0.purchase) }
    }
}

struct PurchaseImportConfirmationView: View {
    @State private var viewModel: PurchaseImportConfirmationViewModel
    let onFinish: () -> Void

    init(viewModel: PurchaseImportConfirmationViewModel, onFinish: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onFinish = onFinish
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Found \(viewModel.candidates.count) purchases")
                    .font(.renewTitle2)
                    .foregroundStyle(Color.renew.textPrimary)
                Text("Untick what you don't want to add. You can change any purchase later.")
                    .font(.renewSubhead)
                    .foregroundStyle(Color.renew.textSecondary)
                    .padding(.bottom, Spacing.sm)
                ForEach(viewModel.candidates) { candidate in
                    PurchaseCandidateRow(
                        candidate: candidate,
                        isSelected: viewModel.isSelected(candidate),
                        isAlreadyAdded: viewModel.isAlreadyAdded(candidate)
                    ) { viewModel.toggle(candidate) }
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.lg)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Add \(viewModel.selectedCount) purchases") {
                if viewModel.add() { onFinish() }
            }
            .buttonStyle(.renewPrimary)
            .disabled(viewModel.selectedCount == 0)
            .padding(Spacing.lg)
            .background(Color.renew.bgScreen)
        }
        .background(Color.renew.bgScreen.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PurchaseCandidateRow: View {
    let candidate: PurchaseCandidate
    let isSelected: Bool
    let isAlreadyAdded: Bool
    let action: () -> Void

    private var meta: String {
        if isAlreadyAdded { return String(localized: "Already added") }
        let date = candidate.date.formatted(.dateTime.day().month(.abbreviated).year())
        let when = candidate.dateIsAssumed ? String(localized: "Date not found, today is used") : date
        return candidate.app.isEmpty ? when : "\(candidate.app) · \(when)"
    }

    var body: some View {
        let dimmed = isAlreadyAdded || !isSelected
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                checkbox
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(candidate.name)
                        .font(.renewHeadline)
                        .foregroundStyle(dimmed ? Color.renew.textTertiary : Color.renew.textPrimary)
                        .lineLimit(2)
                    Text(meta)
                        .font(.renewFootnote)
                        .foregroundStyle(candidate.dateIsAssumed && !isAlreadyAdded ? Color.renew.warning : Color.renew.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: Spacing.sm)
                Text(candidate.price.asCurrency(candidate.currency))
                    .font(.renewHeadline)
                    .foregroundStyle(dimmed ? Color.renew.textTertiary : Color.renew.textPrimary)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .renewCard()
        }
        .buttonStyle(.plain)
        .disabled(isAlreadyAdded)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var checkbox: some View {
        if isSelected {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.renew.textOnAccent)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.renew.accent))
        } else {
            Circle()
                .strokeBorder(Color.renew.textTertiary, lineWidth: 1.5)
                .frame(width: 24, height: 24)
        }
    }
}
