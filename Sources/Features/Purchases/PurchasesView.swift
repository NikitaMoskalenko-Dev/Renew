import SwiftUI

/// One-time purchases (in-app purchases and other things paid once), grouped by month.
/// Their totals are shown here only and never mixed into the subscription totals.
struct PurchasesView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: OneTimePurchase?
    @State private var isAdding = false

    var body: some View {
        let months = PurchaseStats.byMonth(store.purchases)
        List {
            Section {
                SummaryCardView(
                    label: String(localized: "Spent this month"),
                    amount: store.purchaseTotalText(in: .month),
                    subtitle: String(localized: "This year: \(store.purchaseTotalText(in: .year))")
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } footer: {
                Text("In-app purchases and other things you pay for once. They are not counted in your subscription totals.")
            }

            ForEach(months, id: \.month) { month in
                Section(Self.monthTitle(month.month)) {
                    ForEach(month.purchases) { purchase in
                        Button { editing = purchase } label: { PurchaseRow(purchase: purchase) }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Delete", role: .destructive) { store.delete(purchase) }
                            }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .overlay {
            if months.isEmpty {
                ContentUnavailableView {
                    Label("No purchases yet", systemImage: "bag")
                } description: {
                    Text("Add coins, unlocks and other one-time purchases to see what they add up to.")
                } actions: {
                    Button("Add purchase") { isAdding = true }
                }
                .padding(.top, 200)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add purchase", systemImage: "plus") { isAdding = true }
            }
        }
        .sheet(isPresented: $isAdding) {
            AddPurchaseSheet()
        }
        .sheet(item: $editing) { purchase in
            NavigationStack { PurchaseFormView(viewModel: PurchaseFormViewModel(store: store, editing: purchase)) }
        }
    }

    /// "December 2025"; capitalized because some languages (Russian, Polish…) write month names in lowercase.
    private static func monthTitle(_ month: Date) -> String {
        let text = month.formatted(.dateTime.month(.wide).year())
        return text.prefix(1).localizedUppercase + text.dropFirst()
    }
}

private struct PurchaseRow: View {
    let purchase: OneTimePurchase

    var body: some View {
        let app = purchase.app.trimmingCharacters(in: .whitespaces)
        let day = purchase.date.formatted(.dateTime.day().month(.abbreviated))
        HStack(spacing: Spacing.md) {
            Text(purchase.initial)
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.accent)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: Radius.md, style: .continuous).fill(Color.renew.accentSubtle))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(purchase.name)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                    .lineLimit(2)
                Text(app.isEmpty ? day : "\(app) · \(day)")
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.sm)
            Text(purchase.price.asCurrency(purchase.currency))
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.textPrimary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens to edit")
    }
}

// MARK: - Form

@MainActor
@Observable
final class PurchaseFormViewModel {
    var name = ""
    var app = ""
    var priceText = ""
    var currency: String
    var date = Date.now
    var note = ""
    /// Errors show only after the first attempt to save, so an empty form does not start red.
    private(set) var triedToSave = false
    private(set) var saveError: String?

    private let store: AppStore
    private let editing: OneTimePurchase?

    init(store: AppStore, editing: OneTimePurchase? = nil) {
        self.store = store
        self.editing = editing
        currency = editing?.currency ?? store.currency
        if let editing {
            name = editing.name
            app = editing.app
            priceText = (editing.price as NSDecimalNumber).stringValue
            date = editing.date
            note = editing.note
        }
    }

    var isEditing: Bool { editing != nil }
    var title: String { isEditing ? String(localized: "Edit purchase") : String(localized: "New purchase") }
    var currencies: [String] { Currencies.options(including: currency) }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var nameError: String? { trimmedName.isEmpty ? String(localized: "Enter what you bought.") : nil }
    var price: PriceInput { PriceInput(priceText) }

    var visibleNameError: String? { triedToSave ? nameError : nil }
    var visiblePriceError: String? { triedToSave ? price.message : nil }

    /// Saves and returns true, or shows what is wrong and returns false.
    func save() -> Bool {
        triedToSave = true
        guard nameError == nil, case .valid(let value) = price else { return false }
        let purchase = OneTimePurchase(
            id: editing?.id ?? UUID(),
            name: trimmedName,
            app: app.trimmingCharacters(in: .whitespacesAndNewlines),
            price: value,
            currency: currency,
            date: date,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        guard store.save(purchase) else {
            saveError = store.lastError
            return false
        }
        return true
    }

    func delete() {
        if let editing { store.delete(editing) }
    }
}

struct PurchaseFormView: View {
    @State private var viewModel: PurchaseFormViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDelete = false
    /// Set when the form is pushed inside the add flow: closes the whole flow. Without it the form is a sheet of its own.
    private let onFinish: (() -> Void)?

    init(viewModel: PurchaseFormViewModel, onFinish: (() -> Void)? = nil) {
        _viewModel = State(initialValue: viewModel)
        self.onFinish = onFinish
    }

    private func finish() {
        if let onFinish { onFinish() } else { dismiss() }
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        Form {
            Section {
                TextField("What you bought, e.g. 500 gems", text: $viewModel.name)
                    .accessibilityLabel("Purchase")
                TextField("App (optional), e.g. Clash Royale", text: $viewModel.app)
                    .textInputAutocapitalization(.words)
                    .accessibilityLabel("App")
            } footer: {
                errorText(viewModel.visibleNameError)
            }

            Section {
                HStack {
                    TextField("0.00", text: $viewModel.priceText)
                        .keyboardType(.decimalPad)
                        .accessibilityLabel("Price")
                    Picker("Currency", selection: $viewModel.currency) {
                        ForEach(viewModel.currencies, id: \.self) { Text(verbatim: $0).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                DatePicker("Date", selection: $viewModel.date, in: ...Date.now, displayedComponents: .date)
            } header: {
                Text("Price")
            } footer: {
                errorText(viewModel.visiblePriceError)
            }

            Section {
                TextField("Note (optional)", text: $viewModel.note, axis: .vertical)
                    .lineLimit(1...4)
                    .accessibilityLabel("Note")
            }

            if viewModel.isEditing {
                Section {
                    Button("Delete purchase", role: .destructive) { confirmsDelete = true }
                        .frame(maxWidth: .infinity)
                }
            }

            if let error = viewModel.saveError {
                Section { errorText(error) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.renew.bgScreen.ignoresSafeArea())
        .navigationTitle(viewModel.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if onFinish == nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(viewModel.isEditing ? "Save" : "Add") {
                    if viewModel.save() { finish() }
                }
                .fontWeight(.semibold)
            }
        }
        .confirmationDialog("Delete this purchase?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                viewModel.delete()
                finish()
            }
        }
    }

    @ViewBuilder
    private func errorText(_ message: String?) -> some View {
        if let message {
            Text(message).foregroundStyle(Color.renew.danger)
        }
    }
}
