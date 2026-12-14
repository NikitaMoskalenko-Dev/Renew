import SwiftUI

struct AddSubscriptionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.sm) {
                    NavigationLink {
                        ScreenshotImportView(
                            viewModel: ScreenshotImportViewModel(reader: VisionTextReader()),
                            onFinish: { dismiss() }
                        )
                    } label: {
                        OptionRow(systemImage: "camera", title: "From a screenshot", subtitle: "Import the Apple subscriptions screen")
                    }
                    NavigationLink {
                        CatalogPickerView(catalog: .bundled, onFinish: { dismiss() })
                    } label: {
                        OptionRow(systemImage: "square.grid.2x2", title: "From the catalog", subtitle: "100+ popular services")
                    }
                    OptionRow(systemImage: "envelope", title: "From an email", subtitle: "Share a receipt to Renew")
                    NavigationLink {
                        ManualSubscriptionView(
                            viewModel: ManualSubscriptionViewModel(store: store),
                            onFinish: { dismiss() }
                        )
                    } label: {
                        OptionRow(systemImage: "square.and.pencil", title: "Enter manually", subtitle: "Name, price and date")
                    }
                    Link(destination: ProviderLinks.appleSubscriptions) {
                        OptionRow(systemImage: "arrow.up.right.square", title: "Open Apple subscriptions", subtitle: "See what you pay in the App Store")
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, Spacing.lg)
            }
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle("Add subscription")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// A card that leads to one way of adding something.
struct OptionRow: View {
    let systemImage: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.renew.accent)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: Radius.md, style: .continuous).fill(Color.renew.accentSubtle))
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                Text(subtitle)
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
            }
            Spacer(minLength: Spacing.sm)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.renew.textTertiary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .renewCard()
        .accessibilityElement(children: .combine)
    }
}
