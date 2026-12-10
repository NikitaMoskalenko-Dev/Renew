import SwiftUI

@MainActor
@Observable
final class ShareFormModel {
    var name: String
    var priceText: String
    var currency: String
    var period: PeriodChoice
    var nextCharge: Date
    var category: SubscriptionCategory
    let catalogID: String?
    let foundAnything: Bool
    /// True when the free plan has no room, as the app last reported.
    let isPlanFull: Bool
    var errorText: String?

    init(text: String, catalog: ServiceCatalog, now: Date, calendar: Calendar) {
        let parsed = ReceiptTextParser.parse(text, catalog: catalog, now: now, calendar: calendar)
        name = parsed.name ?? ""
        priceText = parsed.price.map { String(format: "%.2f", ($0 as NSDecimalNumber).doubleValue) } ?? ""
        currency = parsed.currency ?? Currencies.defaultCode()
        period = parsed.period.flatMap(PeriodChoice.init) ?? .monthly
        nextCharge = parsed.nextCharge ?? now
        category = parsed.category
        catalogID = parsed.catalogID
        foundAnything = parsed.name != nil || parsed.price != nil
        isPlanFull = WidgetSnapshot.file?.read()?.freeSlotsLeft == 0
    }

    var price: Decimal? { PriceFinder.decimal(from: priceText) }
    var canSave: Bool { !isPlanFull && !name.trimmingCharacters(in: .whitespaces).isEmpty && (price ?? 0) > 0 }

    /// Puts the subscription in the App Group inbox; the app adds it when it opens next.
    func save(inbox: ImportInbox? = .shared, calendar: Calendar = .current) -> Bool {
        guard canSave, let price, let inbox else {
            errorText = String(localized: "Could not save. Open Renew and add it there.")
            return false
        }
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: nextCharge) ?? nextCharge
        let item = PendingSubscription(
            name: name.trimmingCharacters(in: .whitespaces), price: price, currency: currency,
            period: period.fixedPeriod ?? .monthly, nextCharge: noon, category: category, catalogID: catalogID
        )
        do {
            try inbox.append(item)
            return true
        } catch {
            errorText = String(localized: "Could not save. Open Renew and add it there.")
            return false
        }
    }
}

struct ShareFormView: View {
    @State var model: ShareFormModel
    let finish: (Bool) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $model.name)
                } footer: {
                    if !model.foundAnything {
                        Text("Renew could not read this text. Fill in what you know.")
                    }
                }
                Section("Price") {
                    HStack {
                        TextField("0.00", text: $model.priceText)
                            .keyboardType(.decimalPad)
                        Picker("Currency", selection: $model.currency) {
                            ForEach(Currencies.options(including: model.currency), id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                    }
                    Picker("Billed", selection: $model.period) {
                        ForEach(PeriodChoice.allCases.filter { $0 != .custom }) { Text($0.title).tag($0) }
                    }
                }
                Section {
                    DatePicker("Charge date", selection: $model.nextCharge, displayedComponents: .date)
                    Picker("Category", selection: $model.category) {
                        ForEach(SubscriptionCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                } footer: {
                    if model.isPlanFull {
                        Text("The free plan tracks up to \(Entitlements.freeSubscriptionCount) subscriptions. Pro removes the limit.")
                            .foregroundStyle(Color.renew.danger)
                    } else if let error = model.errorText {
                        Text(error).foregroundStyle(Color.renew.danger)
                    } else {
                        Text("It appears in Renew the next time you open the app.")
                    }
                }
            }
            .navigationTitle("Add to Renew")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { finish(false) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { if model.save() { finish(true) } }
                        .disabled(!model.canSave)
                }
            }
        }
    }
}
