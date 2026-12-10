import SwiftUI

/// The screen every import path ends on: the user reviews what was found and confirms.
struct ImportConfirmationView: View {
    @State private var viewModel: ImportConfirmationViewModel
    @State private var pricing: ImportCandidate?
    let onFinish: () -> Void

    init(viewModel: ImportConfirmationViewModel, onFinish: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onFinish = onFinish
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(viewModel.title)
                        .font(.renewTitle1)
                        .foregroundStyle(Color.renew.textPrimary)
                    Text("Review the list and uncheck what you don't need. Everything was read on your device. Tap a row marked with ! to enter its price.")
                        .font(.renewSubhead)
                        .foregroundStyle(Color.renew.textSecondary)
                }

                if !viewModel.groups.isEmpty {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Add to")
                            .font(.renewFootnote)
                            .foregroundStyle(Color.renew.textSecondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Spacing.sm) {
                                ChipView(title: String(localized: "Private"), isSelected: viewModel.groupID == nil) {
                                    viewModel.selectGroup(nil)
                                }
                                ForEach(viewModel.groups) { group in
                                    ChipView(title: group.name, isSelected: viewModel.groupID == group.id) {
                                        viewModel.selectGroup(group.id)
                                    }
                                }
                            }
                        }
                        if !viewModel.members.isEmpty {
                            Text("Who pays")
                                .font(.renewFootnote)
                                .foregroundStyle(Color.renew.textSecondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: Spacing.sm) {
                                    ForEach(viewModel.members) { member in
                                        ChipView(title: member.name, isSelected: viewModel.assignee == member.id) {
                                            viewModel.assignee = member.id
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                VStack(spacing: Spacing.sm) {
                    ForEach(viewModel.candidates) { candidate in
                        ImportRowView(
                            candidate: candidate,
                            isSelected: viewModel.isSelected(candidate),
                            isAlreadyAdded: viewModel.isAlreadyAdded(candidate)
                        ) {
                            if candidate.needsReview {
                                pricing = candidate
                            } else {
                                viewModel.toggle(candidate)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.lg)
        }
        .background(Color.renew.bgScreen.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $pricing) { candidate in
            PriceEntrySheet(candidate: candidate) { text in viewModel.setPrice(text, for: candidate) }
                .presentationDetents([.height(260)])
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Spacing.sm) {
                if let notice = viewModel.limitNotice {
                    Text(notice)
                        .font(.renewFootnote)
                        .foregroundStyle(Color.renew.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button(viewModel.addButtonTitle) {
                    viewModel.confirm()
                    onFinish()
                }
                .buttonStyle(.renewPrimary)
                .disabled(!viewModel.canAdd)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .background(.bar)
        }
    }
}

/// Asks for a price the screenshot did not show.
private struct PriceEntrySheet: View {
    let candidate: ImportCandidate
    /// Returns an error message, or nil when the price was accepted.
    let save: (String) -> String?

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var error: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text("Price for \(candidate.name)")
                .font(.renewTitle3)
                .foregroundStyle(Color.renew.textPrimary)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    TextField("0.00", text: $text)
                        .keyboardType(.decimalPad)
                        .focused($focused)
                        .accessibilityLabel("Price")
                    Text(candidate.currency)
                        .foregroundStyle(Color.renew.textSecondary)
                }
                .padding(Spacing.md)
                .renewCard()
                Text(error ?? String(localized: "The price you pay each time you are charged."))
                    .font(.renewFootnote)
                    .foregroundStyle(error == nil ? Color.renew.textSecondary : Color.renew.danger)
            }
            Button("Save price") {
                error = save(text)
                if error == nil { dismiss() }
            }
            .buttonStyle(.renewPrimary)
        }
        .padding(Spacing.lg)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color.renew.bgScreen.ignoresSafeArea())
        .onAppear { focused = true }
    }
}
