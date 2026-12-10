import SwiftUI

/// The "Groups" tab: groups of people who share what they pay for.
struct GroupsView: View {
    @State private var viewModel: GroupsViewModel
    @Environment(AppStore.self) private var store
    @State private var isNamingGroup = false
    @State private var isShowingLimit = false
    @State private var newGroupName = ""

    init(viewModel: GroupsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.sm) {
                    if viewModel.hasGroups {
                        ForEach(viewModel.rows) { row in
                            NavigationLink(value: row.group.id) {
                                GroupRowView(row: row)
                            }
                            .buttonStyle(.plain)
                        }
                        if viewModel.lockedGroupCount > 0 { lockedNote }
                        privateCard
                        if viewModel.showsFreePlanNote { freePlanNote }
                    } else {
                        ContentUnavailableView {
                            Label("No groups yet", systemImage: "person.2")
                        } description: {
                            Text("Create a group for your family, flat or team to see what everyone pays for. Subscriptions you don't share stay private.")
                        } actions: {
                            Button("New group") { startNewGroup() }
                                .buttonStyle(.renewPrimary)
                        }
                        .padding(.top, Spacing.xxxl)
                        if viewModel.showsFreePlanNote { freePlanNote }
                    }
                }
                .padding(.horizontal, Spacing.lg)
            }
            .clearsFloatingButton()
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle("Groups")
            .sidebarButton()
            .toolbar {
                if viewModel.hasGroups {
                    ToolbarItem(placement: .primaryAction) {
                        Button("New group", systemImage: "plus") { startNewGroup() }
                    }
                }
            }
            .navigationDestination(for: SubscriptionGroup.ID.self) { id in
                GroupDetailView(viewModel: viewModel.makeDetailViewModel(for: id))
            }
            .proLimitAlert(
                isPresented: $isShowingLimit,
                title: "Group limit reached",
                message: "The free plan has one group for up to 2 people. Pro removes these limits."
            )
            .alert("New group", isPresented: $isNamingGroup) {
                TextField("Name, e.g. Family", text: $newGroupName)
                Button("Create") {
                    viewModel.createGroup(named: newGroupName)
                    newGroupName = ""
                }
                Button("Cancel", role: .cancel) { newGroupName = "" }
            }
        }
    }

    /// On the free plan a second group asks for Pro instead of opening the name prompt.
    private func startNewGroup() {
        if viewModel.canCreateGroup {
            isNamingGroup = true
        } else {
            isShowingLimit = true
        }
    }

    private var freePlanNote: some View {
        Text("One group for up to 2 people")
            .font(.renewFootnote)
            .foregroundStyle(Color.renew.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.sm)
    }

    private var lockedNote: some View {
        Text("\(viewModel.lockedGroupCount) more groups are hidden on the free plan. Pro brings them back.")
            .font(.renewFootnote)
            .foregroundStyle(Color.renew.warning)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.sm)
    }

    private var privateCard: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Private")
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.textPrimary)
            Text(viewModel.privateSummary)
                .font(.renewFootnote)
                .foregroundStyle(Color.renew.textSecondary)
            Text("Only on this device. Nobody in a group sees these.")
                .font(.renewFootnote)
                .foregroundStyle(Color.renew.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .renewCard()
        .accessibilityElement(children: .combine)
    }
}

private struct GroupRowView: View {
    let row: GroupsViewModel.Row

    private var subtitle: String {
        "\(String(localized: "\(row.memberCount) members")) · \(String(localized: "\(row.activeCount) subscriptions"))"
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.renew.accent)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: Radius.md, style: .continuous).fill(Color.renew.accentSubtle))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(row.group.name)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.sm)
            Text(row.monthlyTotal)
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.textPrimary)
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
