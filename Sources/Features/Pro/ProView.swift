import StoreKit
import SwiftUI

/// What the free plan and Pro include, and where Pro is bought. Debug builds also have a switch for testing.
struct ProView: View {
    @Environment(AppStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @Environment(SidebarState.self) private var sidebar
    @State private var busyProductID: String?
    @State private var message: String?
    @State private var showingManage = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                plan(
                    title: "Free",
                    lines: [
                        "Up to 5 subscriptions, reminders and import",
                        "One group for up to 2 people",
                    ],
                    highlighted: !store.isPro
                )
                plan(
                    title: "Pro",
                    lines: [
                        "Unlimited subscriptions",
                        "Unlimited groups and people",
                        "Home Screen and Lock Screen widgets",
                        "Export to CSV",
                    ],
                    highlighted: store.isPro
                )
                purchaseSection

                #if DEBUG
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Toggle(
                        isOn: Binding(get: { store.isPro }, set: { store.setDebugPro($0) })
                    ) {
                        Text(verbatim: "Pretend Pro is on (debug builds only)")
                    }
                    Text(verbatim: "Turns Pro on without buying it. Release builds ignore this switch.")
                        .font(.renewFootnote)
                        .foregroundStyle(Color.renew.textSecondary)
                }
                .padding(Spacing.lg)
                .renewCard()
                #endif
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxl)
        }
        .task { await purchases.loadProducts() }
        .manageSubscriptionsSheet(isPresented: $showingManage)
        .alert("Renew Pro", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    @ViewBuilder
    private var purchaseSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if purchases.activeProductID != nil {
                Label("Pro is on. Thank you!", systemImage: "checkmark.seal.fill")
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.accent)
                if !purchases.isLifetime {
                    Button("Manage subscription") { showingManage = true }
                        .buttonStyle(.renewSecondary)
                }
            } else if purchases.products.isEmpty {
                if purchases.loadFailed {
                    Text("Prices could not be loaded. Check the connection and try again.")
                        .font(.renewFootnote)
                        .foregroundStyle(Color.renew.textSecondary)
                    Button("Try again") { Task { await purchases.loadProducts() } }
                        .buttonStyle(.renewSecondary)
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            } else {
                ForEach(purchases.products, id: \.id) { product in
                    productButton(product)
                }
            }

            Button("Restore purchases") {
                Task {
                    let restored = await purchases.restore()
                    message = restored ? String(localized: "Pro is restored.") : String(localized: "No Pro purchase was found for this Apple Account.")
                }
            }
            .font(.renewSubhead)
            .frame(maxWidth: .infinity)

            Text("Subscriptions renew automatically until cancelled in Settings at least 24 hours before the period ends. Payment is charged to your Apple Account.")
                .font(.renewCaption)
                .foregroundStyle(Color.renew.textSecondary)
            HStack(spacing: Spacing.lg) {
                Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Button("Privacy") { sidebar.show(.privacy) }
            }
            .font(.renewCaption)
        }
    }

    private func productButton(_ product: Product) -> some View {
        Button {
            Task {
                busyProductID = product.id
                defer { busyProductID = nil }
                switch await purchases.purchase(product) {
                case .purchased: message = String(localized: "Pro is on. Thank you!")
                case .pending: message = String(localized: "The purchase is waiting for approval.")
                case .failed(let text): message = text
                case .cancelled: break
                }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Self.title(for: product))
                        .font(.renewHeadline)
                    if let note = Self.note(for: product) {
                        Text(note).font(.renewCaption)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer()
                if busyProductID == product.id {
                    ProgressView()
                } else {
                    Text(product.displayPrice).font(.renewHeadline)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.renewPrimary)
        .disabled(busyProductID != nil)
    }

    private static func title(for product: Product) -> String {
        switch product.subscription?.subscriptionPeriod.unit {
        case .year: String(localized: "Yearly")
        case .month: String(localized: "Monthly")
        default: String(localized: "Once, for good")
        }
    }

    private static func note(for product: Product) -> String? {
        if let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
            let days = offer.period.unit == .week ? offer.period.value * 7 : offer.period.value
            return offer.period.unit == .week || offer.period.unit == .day ? String(localized: "\(days) days free") : nil
        }
        return product.type == .nonConsumable ? String(localized: "One payment, no subscription") : nil
    }

    private func plan(title: LocalizedStringKey, lines: [LocalizedStringKey], highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .font(.renewHeadline)
                .foregroundStyle(highlighted ? Color.renew.accent : Color.renew.textPrimary)
            ForEach(lines.indices, id: \.self) { index in
                Label {
                    Text(lines[index])
                        .font(.renewSubhead)
                        .foregroundStyle(Color.renew.textPrimary)
                } icon: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.renew.accent)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .renewCard()
        .overlay(
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(highlighted ? Color.renew.accent : .clear, lineWidth: 1.5)
        )
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(highlighted ? .isSelected : [])
    }
}

/// Offers the Pro screen when a free-plan limit is hit.
private struct ProLimitAlert: ViewModifier {
    @Binding var isPresented: Bool
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    @Environment(SidebarState.self) private var sidebar

    func body(content: Content) -> some View {
        content.alert(title, isPresented: $isPresented) {
            Button("See Pro") { sidebar.show(.pro) }
            Button("Not now", role: .cancel) {}
        } message: {
            Text(message)
        }
    }
}

extension View {
    func proLimitAlert(isPresented: Binding<Bool>, title: LocalizedStringKey, message: LocalizedStringKey) -> some View {
        modifier(ProLimitAlert(isPresented: isPresented, title: title, message: message))
    }
}
