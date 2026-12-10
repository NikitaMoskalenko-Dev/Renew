import SwiftUI

enum RootTab: CaseIterable, Identifiable {
    case subscriptions, totals, calendar, groups

    var id: Self { self }

    var title: String {
        switch self {
        case .subscriptions: String(localized: "Subscriptions")
        case .totals: String(localized: "Totals")
        case .calendar: String(localized: "Calendar")
        case .groups: String(localized: "Groups")
        }
    }

    var systemImage: String {
        switch self {
        case .subscriptions: "list.bullet"
        case .totals: "chart.bar"
        case .calendar: "calendar"
        case .groups: "person.2"
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(NotificationCoordinator.self) private var notifications
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: RootTab = .subscriptions
    @State private var sidebar = SidebarState()
    @State private var showingAdd = false

    /// Adds what the share extension saved while the app was in the background.
    private func takeSharedSubscriptions() {
        guard !store.isMockData, let inbox = ImportInbox.shared else { return }
        let items = inbox.takeAll()
        if !items.isEmpty { store.addPending(items) }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            VStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                RenewTabBar(selection: $selection) { showingAdd = true }
            }

            if sidebar.isOpen {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture { sidebar.close() }
                    .transition(.opacity)
                    .zIndex(1)
                    .accessibilityHidden(true)

                SidebarView()
                    .transition(.move(edge: .leading))
                    .zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: sidebar.isOpen)
        #if DEBUG
        .overlay(alignment: .top) {
            if store.isMockData { MockDataBanner() }
        }
        #endif
        .environment(sidebar)
        .sheet(isPresented: $showingAdd) { AddSubscriptionSheet().environment(sidebar) }
        .sheet(item: $sidebar.destination) { SidebarDestinationView(destination: $0).environment(sidebar) }
        // Only one sheet can be up: a menu screen asked for from the add sheet (the Pro offer) waits for it to close.
        .onChange(of: sidebar.destination) { _, destination in
            guard let destination, showingAdd else { return }
            sidebar.destination = nil
            showingAdd = false
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                sidebar.destination = destination
            }
        }
        // Reminders follow the data: plan again at launch, when returning to the app and after any change.
        .task {
            takeSharedSubscriptions()
            WidgetSnapshotWriter.update(store: store)
            await notifications.start()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            takeSharedSubscriptions()
            WidgetSnapshotWriter.update(store: store)
            Task { await notifications.start() }
        }
        .onChange(of: store.subscriptions) { _, _ in
            WidgetSnapshotWriter.update(store: store)
            Task { await notifications.reschedule() }
        }
        .onChange(of: store.isPro) { _, _ in WidgetSnapshotWriter.update(store: store) }
        .onChange(of: store.currency) { _, _ in WidgetSnapshotWriter.update(store: store) }
        .onChange(of: store.isMockData) { _, _ in
            Task { await notifications.reschedule() }
        }
        // The permission prompt comes right after the user adds something, not at launch.
        .onChange(of: store.subscriptions.count) { old, new in
            if new > old { Task { await notifications.requestPermissionIfNeeded() } }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { store.lastError != nil },
                set: { if !$0 { store.lastError = nil } }
            ),
            actions: { Button("OK", role: .cancel) {} },
            message: { Text(store.lastError ?? "") }
        )
    }

    @ViewBuilder
    private var content: some View {
        switch selection {
        case .subscriptions:
            SubscriptionsView(viewModel: SubscriptionsViewModel(store: store))
        case .totals:
            TotalsView(viewModel: TotalsViewModel(store: store))
        case .calendar:
            CalendarView(viewModel: CalendarViewModel(store: store))
        case .groups:
            GroupsView(viewModel: GroupsViewModel(store: store))
        }
    }
}

/// Tab bar with a round "add" button floating above it, reachable from every tab.
struct RenewTabBar: View {
    @Binding var selection: RootTab
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(RootTab.allCases) { tab in
                let isSelected = selection == tab
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: Spacing.xxs) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 21, weight: .regular))
                            .frame(height: 26)
                        Text(tab.title)
                            .font(.renewCaption)
                    }
                    .foregroundStyle(isSelected ? Color.renew.accent : Color.renew.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.sm)
        .padding(.bottom, Spacing.xs)
        .background {
            VStack(spacing: 0) {
                Rectangle().fill(Color.renew.borderDefault).frame(height: 0.5)
                Color.renew.bgSurface.ignoresSafeArea(edges: .bottom)
            }
        }
        .overlay(alignment: .topTrailing) {
            FloatingAddButton(action: onAdd)
                .padding(.trailing, Spacing.lg)
                .offset(y: -(Layout.fabSize + Layout.fabGap))
        }
    }
}

struct FloatingAddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.renew.textOnAccent)
                .frame(width: Layout.fabSize, height: Layout.fabSize)
                .background(Circle().fill(Color.renew.accent))
                .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
        .accessibilityLabel("Add subscription")
    }
}
