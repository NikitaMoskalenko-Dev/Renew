import UIKit

/// Home Screen icons. `night` is the primary one; the others are alternate icons in the asset catalog.
enum AppIconChoice: String, CaseIterable, Identifiable, Sendable {
    case night, indigo, light

    var id: Self { self }

    /// Name for `setAlternateIconName`; nil is the primary icon.
    var alternateName: String? {
        switch self {
        case .night: nil
        case .indigo: "AppIcon-Indigo"
        case .light: "AppIcon-Light"
        }
    }

    var title: String {
        switch self {
        case .night: String(localized: "Night icon")
        case .indigo: String(localized: "Indigo icon")
        case .light: String(localized: "Light icon")
        }
    }

    init(alternateName: String?) {
        self = Self.allCases.first { $0.alternateName == alternateName } ?? .night
    }

    static let shortcutPrefix = "icon."

    var shortcutType: String { Self.shortcutPrefix + rawValue }

    init?(shortcutType: String) {
        guard shortcutType.hasPrefix(Self.shortcutPrefix) else { return nil }
        self.init(rawValue: String(shortcutType.dropFirst(Self.shortcutPrefix.count)))
    }
}

/// Switches the icon and keeps the Home Screen quick actions in step with it.
@MainActor
enum AppIconSwitcher {
    static var current: AppIconChoice {
        AppIconChoice(alternateName: UIApplication.shared.alternateIconName)
    }

    static func apply(_ choice: AppIconChoice) {
        guard UIApplication.shared.supportsAlternateIcons, choice != current else { return }
        UIApplication.shared.setAlternateIconName(choice.alternateName) { _ in
            Task { @MainActor in updateShortcuts() }
        }
    }

    /// One quick action per icon; the current one is marked as selected.
    static func updateShortcuts() {
        let current = current
        UIApplication.shared.shortcutItems = AppIconChoice.allCases.map { choice in
            UIApplicationShortcutItem(
                type: choice.shortcutType,
                localizedTitle: choice.title,
                localizedSubtitle: choice == current ? String(localized: "Current") : nil,
                icon: UIApplicationShortcutIcon(systemImageName: choice == current ? "checkmark.circle.fill" : "circle"),
                userInfo: nil
            )
        }
    }

    /// Handles a quick action; returns false when it is not an icon action.
    @discardableResult
    static func handle(_ item: UIApplicationShortcutItem) -> Bool {
        guard let choice = AppIconChoice(shortcutType: item.type) else { return false }
        apply(choice)
        return true
    }
}

/// Routes quick actions to the scene delegate, which is where UIKit delivers them in a SwiftUI app.
final class RenewAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = RenewSceneDelegate.self
        return configuration
    }
}

final class RenewSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let item = connectionOptions.shortcutItem else { return }
        // The icon can only change once the app is active.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            AppIconSwitcher.handle(item)
        }
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(AppIconSwitcher.handle(shortcutItem))
    }

    func sceneWillResignActive(_ scene: UIScene) {
        AppIconSwitcher.updateShortcuts()
    }
}
