import SwiftUI

/// Everything the sidebar can open. Items without a real screen yet show a placeholder.
enum SidebarDestination: String, CaseIterable, Identifiable {
    case purchases, archive, reminders, currency
    case importExport, iCloudSync
    case help, privacy, rate
    case pro

    var id: Self { self }

    var title: String {
        switch self {
        case .purchases: String(localized: "One-time purchases")
        case .archive: String(localized: "Archive")
        case .reminders: String(localized: "Reminders")
        case .currency: String(localized: "Currency")
        case .importExport: String(localized: "Import & export")
        case .iCloudSync: String(localized: "iCloud sync")
        case .help: String(localized: "Help & feedback")
        case .privacy: String(localized: "Privacy")
        case .rate: String(localized: "Rate Renew")
        case .pro: String(localized: "Renew Pro")
        }
    }

    var systemImage: String {
        switch self {
        case .purchases: "bag"
        case .archive: "archivebox"
        case .reminders: "bell"
        case .currency: "dollarsign.circle"
        case .importExport: "square.and.arrow.down"
        case .iCloudSync: "icloud"
        case .help: "questionmark.circle"
        case .privacy: "hand.raised"
        case .rate: "star"
        case .pro: "sparkles"
        }
    }
}

struct SidebarSection: Identifiable {
    let id: String
    let title: String?
    let items: [SidebarDestination]

    /// Built on each call so titles follow the current language.
    static var all: [SidebarSection] {
        [
            SidebarSection(id: "main", title: nil, items: [.purchases, .archive, .reminders, .currency]),
            SidebarSection(id: "data", title: String(localized: "Data"), items: [.importExport, .iCloudSync]),
            SidebarSection(id: "support", title: String(localized: "Support"), items: [.help, .privacy, .rate]),
        ]
    }
}

/// Shared open/close state, so any screen can open the menu from its navigation bar.
@MainActor
@Observable
final class SidebarState {
    var isOpen = false
    var destination: SidebarDestination?

    func open() { isOpen = true }
    func close() { isOpen = false }

    func show(_ destination: SidebarDestination) {
        isOpen = false
        self.destination = destination
    }
}

/// Adds the hamburger button that opens the sidebar to a screen's navigation bar.
private struct SidebarButtonModifier: ViewModifier {
    @Environment(SidebarState.self) private var sidebar

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Menu", systemImage: "line.3.horizontal") { sidebar.open() }
            }
        }
    }
}

extension View {
    func sidebarButton() -> some View {
        modifier(SidebarButtonModifier())
    }
}
