import SwiftUI

/// "From the catalog": pick a service, then a plan; the form opens filled in.
struct CatalogPickerView: View {
    let catalog: ServiceCatalog
    let onFinish: () -> Void
    @Environment(AppStore.self) private var store
    @State private var query = ""

    var body: some View {
        let results = catalog.search(query)
        List {
            if query.isEmpty {
                ForEach(SubscriptionCategory.allCases) { category in
                    let services = results.filter { $0.category == category }
                    if !services.isEmpty {
                        Section(category.title) {
                            ForEach(services) { row($0) }
                        }
                    }
                }
            } else {
                ForEach(results) { row($0) }
            }
        }
        .overlay {
            if results.isEmpty {
                ContentUnavailableView {
                    Label("Not in the catalog", systemImage: "magnifyingglass")
                } description: {
                    Text("Add it by hand instead.")
                } actions: {
                    NavigationLink("Enter manually") {
                        ManualSubscriptionView(viewModel: manualViewModel(named: query), onFinish: onFinish)
                    }
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search services")
        .navigationTitle("Catalog")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ service: CatalogService) -> some View {
        NavigationLink {
            if service.plans.count > 1 {
                CatalogPlanPicker(service: service, onFinish: onFinish)
            } else {
                ManualSubscriptionView(
                    viewModel: ManualSubscriptionViewModel(store: store, service: service, plan: service.plans.first),
                    onFinish: onFinish
                )
            }
        } label: {
            HStack(spacing: Spacing.md) {
                CategoryIconView(category: service.category, initial: String(service.name.prefix(1)).uppercased(), size: 32)
                Text(service.name)
                    .font(.renewBody)
                    .foregroundStyle(Color.renew.textPrimary)
            }
        }
    }

    private func manualViewModel(named name: String) -> ManualSubscriptionViewModel {
        let viewModel = ManualSubscriptionViewModel(store: store)
        viewModel.name = name.trimmingCharacters(in: .whitespaces)
        return viewModel
    }
}

/// The plans of one service, with their price in the main currency when the catalog has it.
private struct CatalogPlanPicker: View {
    let service: CatalogService
    let onFinish: () -> Void
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            Section {
                ForEach(service.plans, id: \.self) { plan in
                    NavigationLink {
                        ManualSubscriptionView(
                            viewModel: ManualSubscriptionViewModel(store: store, service: service, plan: plan),
                            onFinish: onFinish
                        )
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: Spacing.xxs) {
                                Text(plan.name)
                                    .font(.renewBody)
                                    .foregroundStyle(Color.renew.textPrimary)
                                Text(plan.billingPeriod.perLabel)
                                    .font(.renewFootnote)
                                    .foregroundStyle(Color.renew.textSecondary)
                            }
                            Spacer()
                            if let price = priceText(for: plan) {
                                Text(price)
                                    .font(.renewSubheadSemibold)
                                    .foregroundStyle(Color.renew.textPrimary)
                            }
                        }
                    }
                }
            } footer: {
                Text("Typical prices. Change it if yours is different.")
            }
            Section {
                NavigationLink("Other plan") {
                    ManualSubscriptionView(
                        viewModel: ManualSubscriptionViewModel(store: store, service: service, plan: nil),
                        onFinish: onFinish
                    )
                }
            }
        }
        .navigationTitle(service.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func priceText(for plan: CatalogService.Plan) -> String? {
        if let price = plan.price(in: store.currency) { return price.asCurrency(store.currency) }
        guard let code = Currencies.common.first(where: { plan.prices[$0] != nil }), let price = plan.price(in: code) else {
            return nil
        }
        return price.asCurrency(code)
    }
}
