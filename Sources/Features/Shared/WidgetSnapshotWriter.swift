import Foundation
import WidgetKit

/// Keeps the widgets' snapshot in step with the store.
@MainActor
enum WidgetSnapshotWriter {
    /// Days of charges the snapshot carries; the timeline moves through them without the app.
    static let days = 35

    static func makeSnapshot(store: AppStore, now: Date, calendar: Calendar = .current) -> WidgetSnapshot {
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: days, to: start) ?? start
        var charges: [WidgetSnapshot.Charge] = []
        for subscription in store.activeSubscriptions {
            for date in subscription.upcomingCharges(count: days + 1, onOrAfter: start, calendar: calendar) where date < end {
                charges.append(WidgetSnapshot.Charge(
                    id: "\(subscription.id.uuidString)-\(Int(date.timeIntervalSince1970))",
                    name: subscription.name,
                    category: subscription.category.rawValue,
                    priceText: subscription.price.asCurrency(subscription.currency),
                    date: date,
                    endsTrial: subscription.trialEndDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
                ))
            }
        }
        charges.sort { ($0.date, $0.name) < ($1.date, $1.name) }
        return WidgetSnapshot(
            generatedAt: now,
            isPro: store.isPro,
            monthlyTotalText: store.monthlyTotalText(store.subscriptions),
            activeCount: store.activeSubscriptions.count,
            freeSlotsLeft: store.remainingSubscriptionSlots,
            charges: Array(charges.prefix(60))
        )
    }

    /// Writes the snapshot and asks the widgets to reload, only when something they show changed.
    static func update(store: AppStore, now: Date = .now) {
        guard let file = WidgetSnapshot.file else { return }
        var snapshot = makeSnapshot(store: store, now: now)
        if var old = file.read() {
            old.generatedAt = snapshot.generatedAt
            if old == snapshot { return }
        }
        snapshot.generatedAt = now
        try? file.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
