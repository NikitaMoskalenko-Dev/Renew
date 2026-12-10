import StoreKit
import SwiftUI

/// The main currency: totals lead with it and new subscriptions start in it.
struct CurrencySettingsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            Section {
                ForEach(Currencies.common, id: \.self) { code in
                    Button {
                        store.setCurrency(code)
                    } label: {
                        HStack {
                            Text(Currencies.title(for: code))
                                .foregroundStyle(Color.renew.textPrimary)
                            Spacer()
                            if code == store.currency {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.renew.accent)
                                    .accessibilityLabel("Selected")
                            }
                        }
                    }
                }
            } footer: {
                Text("Totals are kept per currency and never converted. Each subscription keeps the currency it is billed in.")
            }
        }
    }
}

/// Exports everything to CSV. Part of Pro.
struct ExportView: View {
    @Environment(AppStore.self) private var store
    @Environment(SidebarState.self) private var sidebar
    @State private var file: URL?
    @State private var error: String?

    var body: some View {
        List {
            Section {
                if store.isPro {
                    if let file {
                        ShareLink(item: file) {
                            Label("Share CSV file", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Button("Prepare CSV file", systemImage: "tablecells") { prepare() }
                            .disabled(store.subscriptions.isEmpty)
                    }
                } else {
                    Button("Export is part of Pro", systemImage: "sparkles") { sidebar.show(.pro) }
                }
            } header: {
                Text("Export")
            } footer: {
                Text("A spreadsheet of all your subscriptions, archived ones included: prices, dates, groups and notes.")
            }
            if let error {
                Section { Text(error).foregroundStyle(Color.renew.danger) }
            }
            Section {
                Text("To import, tap + on the main screen: from a screenshot of your Apple subscriptions, from the catalog or by hand.")
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
            } header: {
                Text("Import")
            }
        }
    }

    private func prepare() {
        let csv = CSVExport.make(store, now: .now)
        let name = "Renew \(Date.now.formatted(.iso8601.year().month().day())).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try Data(csv.utf8).write(to: url, options: .atomic)
            file = url
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Short answers to the questions people ask first.
struct HelpView: View {
    var body: some View {
        List {
            faq("Does Renew cancel subscriptions?", "No. Renew only tracks them. To stop a charge, cancel with the provider or in Apple subscriptions; the details screen links there.")
            faq("Where is my data?", "On this device, and in your private iCloud if sync is on. Renew has no accounts and no servers.")
            faq("Why are totals split by currency?", "Exchange rates change every day, so Renew never mixes currencies. Choose the main one in Currency.")
            faq("How do reminders work?", "Renew schedules local notifications before each charge and the day before a free trial ends. Change the days and time in Reminders.")
            faq("How do I switch the app icon?", "Touch and hold the Renew icon on the Home Screen and pick one of the icons.")
        }
    }

    private func faq(_ question: LocalizedStringKey, _ answer: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(question)
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.textPrimary)
            Text(answer)
                .font(.renewSubhead)
                .foregroundStyle(Color.renew.textSecondary)
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

struct PrivacyView: View {
    var body: some View {
        List {
            Section {
                Label("No account and no sign-in", systemImage: "person.crop.circle.badge.xmark")
                Label("No analytics, ads or tracking", systemImage: "eye.slash")
                Label("Screenshots are read on the device and never uploaded", systemImage: "iphone")
                Label("No access to your bank or email", systemImage: "lock")
            } footer: {
                Text("Your subscriptions stay on this device and, if iCloud sync is on, in your private iCloud database. Reminder and currency choices are kept in the app's settings.")
            }
        }
    }
}

/// Asks the system for the rating prompt, which may decide not to show it.
struct RateView: View {
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        ContentUnavailableView {
            Label("Rate Renew", systemImage: "star")
        } description: {
            Text("If Renew is useful, a rating helps a lot.")
        } actions: {
            Button("Rate Renew") { requestReview() }
                .buttonStyle(.renewPrimary)
                .fixedSize()
        }
    }
}

/// Turns iCloud sync on or off and shows how it is doing.
struct ICloudSyncView: View {
    @Environment(CloudSyncMonitor.self) private var monitor
    @State private var isEnabled = SyncSettingsStore().isEnabled

    var body: some View {
        List {
            Section {
                Toggle("Sync with iCloud", isOn: $isEnabled)
                    .onChange(of: isEnabled) { _, value in SyncSettingsStore().isEnabled = value }
            } footer: {
                Text("Subscriptions, groups and your profile sync through your private iCloud database. Renew has no servers of its own and cannot read it.")
            }

            if isEnabled != monitor.isActive {
                Section {
                    Label(isEnabled ? "Sync starts the next time you open Renew." : "Sync stops the next time you open Renew.",
                          systemImage: "arrow.clockwise")
                } footer: {
                    Text("To apply it now, close Renew in the app switcher and open it again.")
                }
            }

            if monitor.isActive {
                Section("Status") {
                    LabeledContent("iCloud", value: accountText)
                    if monitor.isSyncing {
                        LabeledContent("Last sync") { ProgressView() }
                    } else {
                        LabeledContent("Last sync", value: monitor.lastSync.map { $0.formatted(.relative(presentation: .named)) }
                            ?? String(localized: "Not yet"))
                    }
                    // Without an account every attempt fails the same way; the row above already says why.
                    if monitor.account == .available, let error = monitor.lastError {
                        Text(error)
                            .font(.renewFootnote)
                            .foregroundStyle(Color.renew.danger)
                    }
                }
            }
        }
        .task { await monitor.refreshAccount() }
    }

    private var accountText: String {
        switch monitor.account {
        case .available: String(localized: "Signed in")
        case .noAccount: String(localized: "Sign in to iCloud in Settings")
        case .restricted: String(localized: "Restricted on this device")
        case .temporarilyUnavailable: String(localized: "Temporarily unavailable")
        case .unknown: String(localized: "Checking…")
        }
    }
}
