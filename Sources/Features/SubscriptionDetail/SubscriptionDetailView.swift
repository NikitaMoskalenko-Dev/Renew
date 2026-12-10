import SwiftUI

struct SubscriptionDetailView: View {
    @State private var viewModel: SubscriptionDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(AppStore.self) private var store
    @State private var isEditing = false

    init(viewModel: SubscriptionDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let subscription = viewModel.subscription {
                    content(for: subscription)
                } else {
                    Color.clear
                }
            }
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle("Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
                if let subscription = viewModel.subscription {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Edit") { isEditing = true }
                            .sheet(isPresented: $isEditing) {
                                NavigationStack {
                                    ManualSubscriptionView(
                                        viewModel: ManualSubscriptionViewModel(store: store, editing: subscription),
                                        onFinish: { isEditing = false }
                                    )
                                    .toolbar {
                                        ToolbarItem(placement: .cancellationAction) {
                                            Button("Cancel") { isEditing = false }
                                        }
                                    }
                                }
                            }
                    }
                }
            }
        }
        // A deleted subscription has nothing left to show.
        .onChange(of: viewModel.isGone) { _, gone in
            if gone { dismiss() }
        }
        .confirmationDialog(
            viewModel.confirmationTitle,
            isPresented: Binding(
                get: { viewModel.confirmation != nil },
                set: { if !$0 { viewModel.confirmation = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(viewModel.confirmButtonTitle, role: .destructive) { viewModel.confirm() }
            Button("Keep", role: .cancel) { viewModel.confirmation = nil }
        } message: {
            Text(viewModel.confirmationMessage)
        }
    }

    /// Moves the subscription between "private" and a group, and picks who pays.
    private var sharing: some View {
        VStack(spacing: 0) {
            Picker(
                "Share with",
                selection: Binding(get: { viewModel.group?.id }, set: { viewModel.setGroup($0) })
            ) {
                Text("Private").tag(SubscriptionGroup.ID?.none)
                ForEach(viewModel.groupOptions) { group in
                    Text(group.name).tag(SubscriptionGroup.ID?.some(group.id))
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.xs)
            if !viewModel.payerOptions.isEmpty {
                Divider().padding(.leading, Spacing.lg)
                Picker(
                    "Who pays",
                    selection: Binding(
                        get: { viewModel.subscription?.memberID },
                        set: { viewModel.setPayer($0) }
                    )
                ) {
                    Text("Not assigned").tag(Member.ID?.none)
                    ForEach(viewModel.payerOptions) { member in
                        Text(member.name).tag(Member.ID?.some(member.id))
                    }
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.xs)
            }
        }
        .renewCard()
    }

    private func content(for subscription: Subscription) -> some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                VStack(spacing: Spacing.sm) {
                    CategoryIconView(category: subscription.category, initial: subscription.initial, size: 64)
                    Text(subscription.name)
                        .font(.renewTitle2)
                        .foregroundStyle(Color.renew.textPrimary)
                    Text(viewModel.priceText)
                        .font(.renewSubhead)
                        .foregroundStyle(Color.renew.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.lg)
                .accessibilityElement(children: .combine)

                VStack(spacing: 0) {
                    DetailRow(title: "Status", value: viewModel.statusText)
                    if let next = viewModel.nextChargeText {
                        DetailRow(title: "Next charge", value: next)
                    }
                    if let trial = viewModel.trialText {
                        DetailRow(title: "Trial", value: trial)
                    }
                    if !subscription.plan.isEmpty {
                        DetailRow(title: "Plan", value: subscription.plan)
                    }
                    DetailRow(title: "Category", value: subscription.category.title)
                    if let member = viewModel.memberName {
                        DetailRow(title: "Member", value: member)
                    }
                    DetailRow(title: "Shared with", value: viewModel.groupTitle, showsDivider: viewModel.note != nil)
                    if let note = viewModel.note {
                        DetailRow(title: "Note", value: note, showsDivider: false)
                    }
                }
                .renewCard()

                if !viewModel.groupOptions.isEmpty {
                    sharing
                }

                if let link = viewModel.manageLink {
                    VStack(spacing: Spacing.sm) {
                        Button(link.title) { openURL(link.url) }
                            .buttonStyle(.renewPrimary)
                        if let note = link.note {
                            Text(note)
                                .font(.renewFootnote)
                                .foregroundStyle(Color.renew.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }

                VStack(spacing: Spacing.sm) {
                    if viewModel.canPause {
                        Button(viewModel.pauseTitle) { viewModel.pause() }
                            .buttonStyle(.renewSecondary)
                    }
                    if viewModel.canResume {
                        Button(viewModel.resumeTitle) { viewModel.resume() }
                            .buttonStyle(.renewSecondary)
                    }
                    if viewModel.canCancel {
                        Button(viewModel.cancelTitle) { viewModel.request(.cancel) }
                            .buttonStyle(.renewDestructive)
                    }
                    Button("Delete") { viewModel.request(.delete) }
                        .buttonStyle(.renewDestructive)
                    Text(viewModel.trackingNote)
                        .font(.renewFootnote)
                        .foregroundStyle(Color.renew.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, Spacing.xs)
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxl)
        }
    }
}

private struct DetailRow: View {
    let title: LocalizedStringKey
    let value: String
    var showsDivider = true

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(.renewBody)
                    .foregroundStyle(Color.renew.textSecondary)
                Spacer(minLength: Spacing.md)
                Text(value)
                    .font(.renewBody)
                    .foregroundStyle(Color.renew.textPrimary)
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            if showsDivider {
                Divider().padding(.leading, Spacing.lg)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
