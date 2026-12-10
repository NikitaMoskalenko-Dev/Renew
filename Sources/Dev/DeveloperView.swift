#if DEBUG
import SwiftUI

/// Debug-only panel: switch between real and mock data, reset the mock data, pretend to have Pro.
/// Plain strings on purpose: it is not part of the product, so it is not translated.
struct DeveloperView: View {
    @Environment(DataModeController.self) private var controller
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(selection: Binding(get: { controller.mode }, set: { controller.switchTo($0) })) {
                        ForEach(DataMode.allCases) { mode in
                            Text(verbatim: mode.title).tag(mode)
                        }
                    } label: {
                        Text(verbatim: "Data")
                    }
                    .pickerStyle(.segmented)

                    if controller.mode == .mock {
                        Button(role: .destructive) {
                            controller.resetMock()
                        } label: {
                            Text(verbatim: "Reset mock data")
                        }
                    }
                } header: {
                    Text(verbatim: "Data")
                } footer: {
                    Text(verbatim: controller.mode == .mock
                         ? "Mock data lives only in memory and is rebuilt when the app restarts or you reset it. Your real data is untouched, and no reminders are scheduled for mock subscriptions."
                         : "Your real data. Switch to mock to try the app with a full demo dataset.")
                }

                Section {
                    Toggle(isOn: Binding(get: { store.isPro }, set: { store.setDebugPro($0) })) {
                        Text(verbatim: "Pretend Pro is on")
                    }
                } header: {
                    Text(verbatim: "Plan")
                } footer: {
                    Text(verbatim: "The mock data has two groups, of 4 and 3 people. The free plan shows one group of 2, so turn Pro on to see all of it.")
                }

                Section {
                    row("Subscriptions", store.subscriptions.count)
                    row("Groups shown", store.groups.count)
                    row("Groups hidden by the plan", store.lockedGroupCount)
                    row("People shown", store.members.count)
                } header: {
                    Text(verbatim: "Right now")
                }
            }
            .navigationTitle(Text(verbatim: "Developer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text(verbatim: "Done") }
                }
            }
        }
    }

    private func row(_ title: String, _ value: Int) -> some View {
        LabeledContent {
            Text(verbatim: "\(value)")
        } label: {
            Text(verbatim: title)
        }
    }
}

/// Always visible while mock data is shown, so it is never mistaken for real data.
struct MockDataBanner: View {
    var body: some View {
        Text(verbatim: "MOCK DATA")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Color.white)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xxs)
            .background(Capsule().fill(Color.orange))
            .padding(.top, 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
#endif
