import SwiftUI
import WidgetKit

@main
struct RenewWidgets: WidgetBundle {
    var body: some Widget {
        UpcomingChargesWidget()
    }
}

struct ChargesEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

/// Reads the snapshot the app wrote and steps through the next days at midnight, so "tomorrow" stays true.
struct ChargesProvider: TimelineProvider {
    func placeholder(in context: Context) -> ChargesEntry {
        ChargesEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (ChargesEntry) -> Void) {
        completion(ChargesEntry(date: .now, snapshot: context.isPreview ? .preview : WidgetSnapshot.file?.read() ?? .preview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ChargesEntry>) -> Void) {
        let snapshot = WidgetSnapshot.file?.read()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var entries = [ChargesEntry(date: .now, snapshot: snapshot)]
        for offset in 1...7 {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                entries.append(ChargesEntry(date: day, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct UpcomingChargesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UpcomingCharges", provider: ChargesProvider()) { entry in
            ChargesWidgetView(entry: entry)
                .containerBackground(Color.renew.bgSurface, for: .widget)
        }
        .configurationDisplayName("Upcoming charges")
        .description("What is charged next, and what you spend a month.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct ChargesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ChargesEntry

    var body: some View {
        if let snapshot = entry.snapshot, snapshot.isPro {
            let charges = snapshot.charges(from: entry.date)
            switch family {
            case .systemMedium: medium(snapshot, charges)
            case .accessoryRectangular: rectangular(charges)
            case .accessoryInline: inline(charges)
            default: small(snapshot, charges)
            }
        } else {
            locked(hasData: entry.snapshot != nil)
        }
    }

    private func due(_ charge: WidgetSnapshot.Charge) -> String {
        charge.endsTrial ? String(localized: "Trial ends \(ChargeLabel.text(for: charge.date, now: entry.date))")
            : ChargeLabel.text(for: charge.date, now: entry.date)
    }

    private func small(_ snapshot: WidgetSnapshot, _ charges: [WidgetSnapshot.Charge]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Next charge")
                .font(.renewCaption)
                .foregroundStyle(Color.renew.textSecondary)
            if let next = charges.first {
                CategoryIconView(category: next.subscriptionCategory, initial: next.initial, size: 32)
                Spacer(minLength: 0)
                Text(next.name)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                    .lineLimit(1)
                Text(next.priceText)
                    .font(.renewSubheadSemibold)
                    .foregroundStyle(Color.renew.textPrimary)
                Text(due(next))
                    .font(.renewCaption)
                    .foregroundStyle(ChargeLabel.isSoon(next.date, now: entry.date) ? Color.renew.danger : Color.renew.textSecondary)
            } else {
                Spacer(minLength: 0)
                Text("Nothing due soon")
                    .font(.renewSubhead)
                    .foregroundStyle(Color.renew.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func medium(_ snapshot: WidgetSnapshot, _ charges: [WidgetSnapshot.Charge]) -> some View {
        HStack(alignment: .top, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("Per month")
                    .font(.renewCaption)
                    .foregroundStyle(Color.renew.textSecondary)
                Text(snapshot.monthlyTotalText)
                    .font(.renewTitle3)
                    .foregroundStyle(Color.renew.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
                Spacer(minLength: 0)
                Text("\(snapshot.activeCount) active subscriptions")
                    .font(.renewCaption)
                    .foregroundStyle(Color.renew.textSecondary)
            }
            .frame(maxWidth: 110, alignment: .leading)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                if charges.isEmpty {
                    Text("Nothing due soon")
                        .font(.renewSubhead)
                        .foregroundStyle(Color.renew.textSecondary)
                }
                ForEach(charges.prefix(3)) { charge in
                    HStack(spacing: Spacing.sm) {
                        CategoryIconView(category: charge.subscriptionCategory, initial: charge.initial, size: 26)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(charge.name)
                                .font(.renewSubheadSemibold)
                                .foregroundStyle(Color.renew.textPrimary)
                                .lineLimit(1)
                            Text(due(charge))
                                .font(.renewCaption)
                                .foregroundStyle(Color.renew.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Text(charge.priceText)
                            .font(.renewCaption)
                            .foregroundStyle(Color.renew.textPrimary)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func rectangular(_ charges: [WidgetSnapshot.Charge]) -> some View {
        if let next = charges.first {
            VStack(alignment: .leading) {
                Text(next.name).font(.headline).widgetAccentable().lineLimit(1)
                Text(next.priceText).font(.caption)
                Text(due(next)).font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text("Nothing due soon").font(.caption)
        }
    }

    @ViewBuilder
    private func inline(_ charges: [WidgetSnapshot.Charge]) -> some View {
        if let next = charges.first {
            Text(verbatim: "\(next.name) · \(ChargeLabel.text(for: next.date, now: entry.date))")
        } else {
            Text("Nothing due soon")
        }
    }

    private func locked(hasData: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Image(systemName: "sparkles")
                .foregroundStyle(Color.renew.accent)
            Text(hasData ? "Widgets are part of Renew Pro" : "Open Renew to set up the widget")
                .font(.renewCaption)
                .foregroundStyle(Color.renew.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
