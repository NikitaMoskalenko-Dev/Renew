import PhotosUI
import SwiftUI

/// Step one of the screenshot import: choose photos, read them, then hand the result to the confirmation screen.
struct ScreenshotImportView: View {
    @State private var viewModel: ScreenshotImportViewModel
    @State private var selection: [PhotosPickerItem] = []
    @Environment(AppStore.self) private var store
    let onFinish: () -> Void

    init(viewModel: ScreenshotImportViewModel, onFinish: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onFinish = onFinish
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Import from a screenshot")
                        .font(.renewTitle1)
                        .foregroundStyle(Color.renew.textPrimary)
                    Text("Renew reads the list of subscriptions from your Apple ID. The text is recognized on your device and the image is never uploaded.")
                        .font(.renewSubhead)
                        .foregroundStyle(Color.renew.textSecondary)
                }

                VStack(alignment: .leading, spacing: Spacing.sm) {
                    step(1, "Open Settings, tap your name, then Subscriptions.")
                    step(2, "Take a screenshot. For a long list, scroll and take another.")
                    step(3, "Choose up to \(ScreenshotImportViewModel.maxImages) screenshots below.")
                }
                .padding(Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .renewCard()

                // The picker label is a Sendable closure, so it gets a plain value, not the view model.
                let pickerTitle = viewModel.isReading
                    ? String(localized: "Reading…") : String(localized: "Choose screenshots")
                PhotosPicker(
                    selection: $selection,
                    maxSelectionCount: ScreenshotImportViewModel.maxImages,
                    matching: .images
                ) {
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
            ImportConfirmationView(
                viewModel: ImportConfirmationViewModel(candidates: batch.candidates, store: store),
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
            problem(String(localized: "No subscriptions found. Make sure the screenshot shows the Subscriptions list with names and dates."))
        }
    }

    private func problem(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(message)
                .font(.renewSubhead)
                .foregroundStyle(Color.renew.danger)
            NavigationLink {
                ManualSubscriptionView(viewModel: ManualSubscriptionViewModel(store: store), onFinish: onFinish)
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
