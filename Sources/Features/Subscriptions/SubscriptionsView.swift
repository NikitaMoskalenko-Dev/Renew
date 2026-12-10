import SwiftUI

struct SubscriptionsView: View {
    @State private var viewModel: SubscriptionsViewModel

    init(viewModel: SubscriptionsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let now = viewModel.now

        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.md) {
                    if viewModel.hasNoSubscriptions {
                        ContentUnavailableView(
                            "No subscriptions yet",
                            systemImage: "plus.circle",
                            description: Text("Tap + to add one by hand or from a screenshot of your Apple subscriptions.")
                        )
                        .padding(.top, Spacing.xxxl)
                    } else {
                        if viewModel.showsScopes { scopes }
                        filters
                        Text(viewModel.summary)
                            .font(.renewSubhead)
                            .foregroundStyle(Color.renew.textSecondary)
                    }

                    if viewModel.isEmpty, !viewModel.hasNoSubscriptions {
                        ContentUnavailableView("No subscriptions", systemImage: "magnifyingglass", description: Text("Try another search or filter."))
                    }
                    ForEach(viewModel.sections) { section in
                        VStack(spacing: Spacing.sm) {
                            SectionHeaderView(title: section.title)
                            ForEach(section.items) { item in
                                Button {
                                    viewModel.open(item)
                                } label: {
                                    SubscriptionRowView(
                                        subscription: item.subscription,
                                        memberName: item.memberName,
                                        groupName: item.groupName,
                                        nextCharge: item.nextCharge,
                                        now: now
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Opens details")
                            }
                        }
                    }
                }
                .padding(.horizontal, Spacing.lg)
            }
            .clearsFloatingButton()
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle("Subscriptions")
            .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always))
            .sidebarButton()
            .sheet(item: $viewModel.selected) { item in
                SubscriptionDetailView(viewModel: viewModel.makeDetailViewModel(for: item))
            }
        }
    }

    private var scopes: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ChipView(title: String(localized: "All together"), isSelected: viewModel.isSelected(scope: .all)) {
                    viewModel.scope = .all
                }
                ChipView(title: String(localized: "Mine"), isSelected: viewModel.isSelected(scope: .mine)) {
                    viewModel.scope = .mine
                }
                ForEach(viewModel.groups) { group in
                    ChipView(title: group.name, isSelected: viewModel.isSelected(scope: .group(group.id))) {
                        viewModel.scope = .group(group.id)
                    }
                }
            }
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ChipView(title: String(localized: "All"), isSelected: viewModel.isSelected(nil)) { viewModel.select(nil) }
                ForEach(viewModel.categories) { category in
                    ChipView(title: category.title, isSelected: viewModel.isSelected(category)) {
                        viewModel.select(category)
                    }
                }
            }
        }
    }
}
