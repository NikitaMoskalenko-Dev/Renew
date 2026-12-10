import SwiftUI

struct CalendarView: View {
    @State private var viewModel: CalendarViewModel

    init(viewModel: CalendarViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let now = viewModel.now
        let sections = viewModel.sections

        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.md) {
                    if sections.isEmpty {
                        ContentUnavailableView(
                            "No charges in the next 30 days",
                            systemImage: "calendar",
                            description: Text("Charges of active subscriptions show up here by date.")
                        )
                        .padding(.top, Spacing.xxxl)
                    } else {
                        Text(viewModel.summary)
                            .font(.renewSubhead)
                            .foregroundStyle(Color.renew.textSecondary)
                    }
                    ForEach(sections) { day in
                        VStack(spacing: Spacing.sm) {
                            HStack {
                                SectionHeaderView(title: day.title)
                                Text(day.totalText)
                                    .font(.renewFootnote)
                                    .foregroundStyle(Color.renew.textSecondary)
                                    .padding(.trailing, Spacing.lg)
                            }
                            ForEach(day.charges) { charge in
                                Button {
                                    viewModel.open(charge)
                                } label: {
                                    SubscriptionRowView(
                                        subscription: charge.item.subscription,
                                        memberName: charge.endsTrial ? String(localized: "Trial ends") : charge.item.memberName,
                                        groupName: charge.item.groupName,
                                        nextCharge: charge.item.nextCharge,
                                        now: now
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Opens details")
                            }
                        }
                    }
                }
                .padding(.horizontal, Spacing.lg)
            }
            .clearsFloatingButton()
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle("Calendar")
            .sidebarButton()
            .sheet(item: $viewModel.selected) { item in
                SubscriptionDetailView(viewModel: viewModel.makeDetailViewModel(for: item))
            }
        }
    }
}
