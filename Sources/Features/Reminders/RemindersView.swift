import SwiftUI

struct RemindersView: View {
    @State private var viewModel: RemindersViewModel
    @Environment(\.openURL) private var openURL

    init(viewModel: RemindersViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                card {
                    Toggle(
                        "Charge reminders",
                        isOn: Binding(
                            get: { viewModel.isEnabled },
                            set: { enabled in Task { await viewModel.setEnabled(enabled) } }
                        )
                    )
                    .font(.renewBody)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.vertical, Spacing.sm)
                }

                if viewModel.isEnabled {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        SectionHeaderView(title: String(localized: "Remind me"))
                        card {
                            ForEach(viewModel.options, id: \.self) { days in
                                Button {
                                    Task { await viewModel.toggle(days: days) }
                                } label: {
                                    HStack {
                                        Text(viewModel.title(forDays: days))
                                            .font(.renewBody)
                                            .foregroundStyle(Color.renew.textPrimary)
                                        Spacer()
                                        if viewModel.isSelected(days: days) {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(Color.renew.accent)
                                        }
                                    }
                                    .padding(.horizontal, Spacing.lg)
                                    .frame(minHeight: 48)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(viewModel.isSelected(days: days) ? .isSelected : [])
                                if days != viewModel.options.last {
                                    Divider().padding(.leading, Spacing.lg)
                                }
                            }
                        }
                    }

                    card {
                        DatePicker(
                            "Time of day",
                            selection: Binding(
                                get: { viewModel.reminderTime },
                                set: { time in Task { await viewModel.setTime(time) } }
                            ),
                            displayedComponents: .hourAndMinute
                        )
                        .font(.renewBody)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.sm)
                    }
                }

                if let message = viewModel.statusMessage {
                    Text(message)
                        .font(.renewFootnote)
                        .foregroundStyle(Color.renew.textSecondary)
                        .padding(.horizontal, Spacing.sm)
                }

                if viewModel.showsOpenSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                    Button("Open Settings") { openURL(url) }
                        .buttonStyle(.renewSecondary)
                }

                Text("Paused and cancelled subscriptions get no reminders.")
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
                    .padding(.horizontal, Spacing.sm)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxl)
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .frame(maxWidth: .infinity)
            .renewCard()
    }
}
