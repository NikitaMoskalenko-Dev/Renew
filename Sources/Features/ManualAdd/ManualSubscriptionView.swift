import SwiftUI

/// The subscription form: name, price, how often it is charged and when. Also used to edit.
struct ManualSubscriptionView: View {
    @State private var viewModel: ManualSubscriptionViewModel
    let onFinish: () -> Void

    init(viewModel: ManualSubscriptionViewModel, onFinish: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onFinish = onFinish
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        Form {
            Section {
                TextField("Name, e.g. Netflix", text: $viewModel.name)
                    .textInputAutocapitalization(.words)
                    .accessibilityLabel("Name")
                TextField("Plan (optional), e.g. Premium", text: $viewModel.plan)
                    .textInputAutocapitalization(.words)
                    .accessibilityLabel("Plan")
            } footer: {
                errorText(viewModel.visibleNameError)
                if let notice = viewModel.duplicateNotice {
                    Text(notice)
                }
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
                Picker("Billed", selection: $viewModel.periodChoice) {
                    ForEach(PeriodChoice.allCases) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                if viewModel.periodChoice == .custom {
                    HStack {
                        Text("Every")
                        TextField("30", text: $viewModel.customDaysText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("Number of days")
                        Text("days")
                            .foregroundStyle(Color.renew.textSecondary)
                    }
                }
            } header: {
                Text("Price")
            } footer: {
                errorText(viewModel.visiblePriceError)
                errorText(viewModel.visiblePeriodError)
                if let monthly = viewModel.monthlyEquivalent {
                    Text(monthly)
                }
            }

            Section {
                Toggle("Free trial", isOn: $viewModel.hasTrial.animation())
                if viewModel.hasTrial {
                    DatePicker("Trial ends", selection: $viewModel.trialEndDate, displayedComponents: .date)
                } else {
                    DatePicker("Charge date", selection: $viewModel.chargeDate, displayedComponents: .date)
                }
            } footer: {
                if viewModel.hasTrial {
                    Text("The first charge comes when the trial ends. Renew reminds you the day before, so you can cancel in time.")
                } else {
                    Text("The date of the next charge. A past charge works too; Renew counts forward from it.")
                }
            }

            Section {
                Picker("Category", selection: $viewModel.category) {
                    ForEach(SubscriptionCategory.allCases) { category in
                        Text(category.title).tag(category)
                    }
                }
                if !viewModel.groups.isEmpty {
                    Picker(
                        "Share with",
                        selection: Binding(get: { viewModel.groupID }, set: { viewModel.selectGroup($0) })
                    ) {
                        Text("Private").tag(SubscriptionGroup.ID?.none)
                        ForEach(viewModel.groups) { group in
                            Text(group.name).tag(SubscriptionGroup.ID?.some(group.id))
                        }
                    }
                }
                if !viewModel.members.isEmpty {
                    Picker("Who pays", selection: $viewModel.memberID) {
                        Text("Not assigned").tag(Member.ID?.none)
                        ForEach(viewModel.members) { member in
                            Text(member.name).tag(Member.ID?.some(member.id))
                        }
                    }
                }
            }

            Section {
                TextField("Manage link (optional)", text: $viewModel.manageURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel("Manage link")
                TextField("Note (optional)", text: $viewModel.note, axis: .vertical)
                    .lineLimit(1...4)
                    .accessibilityLabel("Note")
            } footer: {
                Text("Where you manage or cancel it, for example the provider's account page.")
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
            ToolbarItem(placement: .confirmationAction) {
                Button(viewModel.isEditing ? "Save" : "Add") {
                    if viewModel.save() { onFinish() }
                }
                .fontWeight(.semibold)
            }
        }
        .proLimitAlert(
            isPresented: $viewModel.isShowingLimit,
            title: "The free plan is full",
            message: "The free plan tracks up to \(Entitlements.freeSubscriptionCount) subscriptions. Pro removes the limit."
        )
    }

    @ViewBuilder
    private func errorText(_ message: String?) -> some View {
        if let message {
            Text(message).foregroundStyle(Color.renew.danger)
        }
    }
}
