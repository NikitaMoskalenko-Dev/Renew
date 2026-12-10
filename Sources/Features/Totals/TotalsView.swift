import SwiftUI

struct TotalsView: View {
    @State private var viewModel: TotalsViewModel

    init(viewModel: TotalsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let now = viewModel.now

        NavigationStack {
            ScrollView {
                if viewModel.hasNoSubscriptions {
                    ContentUnavailableView(
                        "Nothing to total yet",
                        systemImage: "chart.bar",
                        description: Text("Totals appear once you add a subscription.")
                    )
                    .padding(.top, Spacing.xxxl)
                } else {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    Picker("Period", selection: $viewModel.period) {
                        ForEach(TotalsViewModel.Period.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if viewModel.showsCurrencyPicker {
                        Picker("Currency", selection: Binding(
                            get: { viewModel.currency }, set: { viewModel.selectedCurrency = $0 }
                        )) {
                            ForEach(viewModel.currencies, id: \.self) { Text(verbatim: $0).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }

                    SummaryCardView(
                        label: viewModel.cardLabel,
                        amount: viewModel.cardAmount,
                        subtitle: viewModel.cardSubtitle
                    )

                    if let other = viewModel.otherCurrenciesText {
                        Text(other)
                            .font(.renewFootnote)
                            .foregroundStyle(Color.renew.textSecondary)
                    }

                    VStack(spacing: Spacing.sm) {
                        SectionHeaderView(title: String(localized: "By category"))
                        VStack(spacing: Spacing.md) {
                            ForEach(viewModel.categoryBars) { bar in
                                CategoryBarRow(bar: bar)
                            }
                        }
                        .padding(Spacing.lg)
                        .frame(maxWidth: .infinity)
                        .renewCard()
                    }

                    VStack(spacing: Spacing.sm) {
                        SectionHeaderView(title: String(localized: "Most expensive"))
                        ForEach(viewModel.topItems) { item in
                            SubscriptionRowView(
                                subscription: item.subscription,
                                memberName: item.memberName,
                                nextCharge: item.nextCharge,
                                now: now
                            )
                        }
                    }
                }
                .padding(.horizontal, Spacing.lg)
                }
            }
            .clearsFloatingButton()
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle("Totals")
            .sidebarButton()
        }
    }
}

private struct CategoryBarRow: View {
    let bar: TotalsViewModel.CategoryBar

    var body: some View {
        VStack(spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                Circle().fill(bar.category.color).frame(width: 8, height: 8)
                Text(bar.category.title)
                    .font(.renewSubhead)
                    .foregroundStyle(Color.renew.textPrimary)
                Spacer()
                Text(bar.amountText)
                    .font(.renewSubheadSemibold)
                    .foregroundStyle(Color.renew.textPrimary)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.renew.bgFill)
                    Capsule().fill(bar.category.color)
                        .frame(width: max(8, proxy.size.width * bar.fraction))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .combine)
    }
}
