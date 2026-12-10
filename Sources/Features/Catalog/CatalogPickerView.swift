import SwiftUI

/// "From the catalog": pick a category, then a service, then a plan; the form opens filled in.
/// Searching skips the categories and lists matching services from all of them.
struct CatalogPickerView: View {
    let catalog: ServiceCatalog
    let onFinish: () -> Void
    @Environment(AppStore.self) private var store
    @State private var query = ""

    var body: some View {
        Group {
            if query.isEmpty {
                categoryGrid
            } else {
                searchResults
            }
        }
        .background(Color.renew.bgScreen.ignoresSafeArea())
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search services")
        .navigationTitle("Catalog")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var categoryGrid: some View {
        let columns = [GridItem(.flexible(), spacing: Spacing.md), GridItem(.flexible(), spacing: Spacing.md)]
        return ScrollView {
            LazyVGrid(columns: columns, spacing: Spacing.md) {
                ForEach(SubscriptionCategory.allCases) { category in
                    let services = catalog.services(in: category)
                    if !services.isEmpty {
                        NavigationLink {
                            CatalogCategoryView(category: category, services: services, onFinish: onFinish)
                        } label: {
                            CategoryTile(category: category, count: services.count)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
        }
    }

    private var searchResults: some View {
        let results = catalog.search(query)
        return List {
            ForEach(results) { CatalogServiceRow(service: $0, onFinish: onFinish) }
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
    }

    private func manualViewModel(named name: String) -> ManualSubscriptionViewModel {
        let viewModel = ManualSubscriptionViewModel(store: store)
        viewModel.name = name.trimmingCharacters(in: .whitespaces)
        return viewModel
    }
}

/// One category in the two-column grid: its icon, name and how many services it has.
private struct CategoryTile: View {
    let category: SubscriptionCategory
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Image(systemName: category.symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.renew.textOnAccent)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: Radius.md, style: .continuous).fill(category.color))
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(category.title)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("\(count) services")
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .renewCard()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The services of one category, alphabetical.
private struct CatalogCategoryView: View {
    let category: SubscriptionCategory
    let services: [CatalogService]
    let onFinish: () -> Void

    var body: some View {
        List {
            ForEach(services) { CatalogServiceRow(service: $0, onFinish: onFinish) }
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A service; opens its plans, or the form straight away when it has only one.
private struct CatalogServiceRow: View {
    let service: CatalogService
    let onFinish: () -> Void
    @Environment(AppStore.self) private var store

    var body: some View {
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
