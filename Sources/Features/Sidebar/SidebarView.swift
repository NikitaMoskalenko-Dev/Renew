import SwiftUI

struct SidebarView: View {
    @Environment(AppStore.self) private var store
    @Environment(SidebarState.self) private var sidebar
    @Environment(CloudSyncMonitor.self) private var cloudSync
    #if DEBUG
    @State private var showsDeveloper = false
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    profileCard
                    summaryCard
                    ForEach(SidebarSection.all) { section in
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            if let title = section.title {
                                Text(title.uppercased())
                                    .font(.renewFootnote)
                                    .foregroundStyle(Color.renew.textSecondary)
                                    .padding(.horizontal, Spacing.sm)
                                    .padding(.bottom, Spacing.xs)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            ForEach(section.items) { item in
                                SidebarRow(destination: item) { sidebar.show(item) }
                            }
                        }
                    }
                }
                .padding(Spacing.lg)
            }
            .scrollIndicators(.hidden)
            #if DEBUG
            Button { showsDeveloper = true } label: {
                Label { Text(verbatim: "Developer") } icon: { Image(systemName: "hammer") }
            }
            .font(.renewSubhead)
            .foregroundStyle(Color.renew.textSecondary)
            .padding(.horizontal, Spacing.xl)
            .padding(.bottom, Spacing.sm)
            #endif
            footer
        }
        #if DEBUG
        .sheet(isPresented: $showsDeveloper) { DeveloperView() }
        #endif
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.renew.bgSurface.ignoresSafeArea())
        .containerRelativeFrame(.horizontal) { width, _ in width * 0.78 }
        .gesture(
            DragGesture().onEnded { value in
                if value.translation.width < -60 { sidebar.close() }
            }
        )
        .accessibilityAddTraits(.isModal)
    }

    private var header: some View {
        HStack {
            Text("Renew")
                .font(.renewTitle3)
                .foregroundStyle(Color.renew.textPrimary)
            Spacer()
            Button("Close menu", systemImage: "xmark") { sidebar.close() }
                .labelStyle(.iconOnly)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.renew.textSecondary)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.lg)
    }

    private var profileCard: some View {
        HStack(spacing: Spacing.md) {
            Text(store.profile.initial)
                .font(.renewTitle3)
                .foregroundStyle(Color.renew.accent)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color.renew.accentSubtle))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(store.profile.displayName)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                Text(cloudSync.isWorking ? "Synced with iCloud" : "Stored on this device")
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Monthly spending")
                .font(.renewFootnote)
                .foregroundStyle(Color.renew.textSecondary)
            Text(store.monthlyTotalText(store.subscriptions))
                .font(.renewTitle2)
                .foregroundStyle(Color.renew.textPrimary)
            Text("\(store.activeSubscriptions.count) active subscriptions")
                .font(.renewFootnote)
                .foregroundStyle(Color.renew.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .background(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).fill(Color.renew.bgScreen))
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        Button {
            sidebar.show(.pro)
        } label: {
            Label("Upgrade to Pro", systemImage: SidebarDestination.pro.systemImage)
        }
        .buttonStyle(.renewPrimary)
        .padding(Spacing.lg)
    }
}

private struct SidebarRow: View {
    let destination: SidebarDestination
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                Image(systemName: destination.systemImage)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Color.renew.accent)
                    .frame(width: 28)
                Text(destination.title)
                    .font(.renewBody)
                    .foregroundStyle(Color.renew.textPrimary)
                Spacer(minLength: Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.renew.textTertiary)
            }
            .padding(.horizontal, Spacing.sm)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Destinations

struct SidebarDestinationView: View {
    let destination: SidebarDestination
    @Environment(\.dismiss) private var dismiss
    @Environment(NotificationCoordinator.self) private var notifications

    var body: some View {
        NavigationStack {
            Group {
                switch destination {
                case .purchases:
                    PurchasesView()
                case .archive:
                    ArchiveView()
                case .reminders:
                    RemindersView(viewModel: RemindersViewModel(coordinator: notifications))
                case .pro:
                    ProView()
                case .currency:
                    CurrencySettingsView()
                case .importExport:
                    ExportView()
                case .help:
                    HelpView()
                case .privacy:
                    PrivacyView()
                case .iCloudSync:
                    ICloudSyncView()
                case .rate:
                    RateView()
                }
            }
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle(destination.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}

struct ArchiveView: View {
    @Environment(AppStore.self) private var store
    @State private var selected: Subscription?

    var body: some View {
        let items = store.archivedSubscriptions
        Group {
            if items.isEmpty {
                ContentUnavailableView("Archive is empty", systemImage: "archivebox", description: Text("Paused and cancelled subscriptions will appear here."))
            } else {
                ScrollView {
                    VStack(spacing: Spacing.sm) {
                        ForEach(items) { subscription in
                            Button {
                                selected = subscription
                            } label: {
                                ArchivedRow(subscription: subscription)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens details")
                        }
                    }
                    .padding(.horizontal, Spacing.lg)
                }
            }
        }
        .sheet(item: $selected) { subscription in
            SubscriptionDetailView(
                viewModel: SubscriptionDetailViewModel(subscriptionID: subscription.id, store: store)
            )
        }
    }
}

private struct ArchivedRow: View {
    let subscription: Subscription

    var body: some View {
        let status = subscription.status.title
        HStack(spacing: Spacing.md) {
            CategoryIconView(category: subscription.category, initial: subscription.initial)
                .opacity(0.6)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(subscription.name)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                Text(status)
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
            }
            Spacer(minLength: Spacing.sm)
            Text(subscription.price.asCurrency(subscription.currency))
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.textTertiary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .renewCard()
        .accessibilityElement(children: .combine)
    }
}
