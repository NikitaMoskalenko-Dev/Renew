import SwiftUI

struct GroupDetailView: View {
    @State private var viewModel: GroupDetailViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var isRenamingGroup = false
    @State private var groupName = ""
    @State private var isConfirmingDelete = false
    @State private var memberForm: MemberForm?
    @State private var isShowingLimit = false
    @State private var memberToRemove: Member?

    init(viewModel: GroupDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let now = viewModel.now

        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text(viewModel.summary)
                    .font(.renewSubhead)
                    .foregroundStyle(Color.renew.textSecondary)

                VStack(spacing: Spacing.sm) {
                    SectionHeaderView(title: String(localized: "Members"))
                    ForEach(viewModel.memberRows) { row in
                        MemberRowView(
                            member: row.member,
                            subscriptionCount: row.activeCount,
                            monthlyTotal: row.monthlyTotal
                        )
                        .contextMenu {
                            Button("Rename", systemImage: "pencil") { memberForm = .rename(row.member) }
                            if viewModel.canRemove(row.member) {
                                Button("Remove", systemImage: "person.badge.minus", role: .destructive) {
                                    memberToRemove = row.member
                                }
                            }
                        }
                    }
                    Button("Add member", systemImage: "plus") {
                        if viewModel.canAddPerson { memberForm = .add } else { isShowingLimit = true }
                    }
                        .buttonStyle(.renewSecondary)
                }

                VStack(spacing: Spacing.sm) {
                    SectionHeaderView(title: String(localized: "Shared subscriptions"))
                    if viewModel.items.isEmpty {
                        Text("Nothing is shared yet. Open a subscription and choose this group to share it.")
                            .font(.renewFootnote)
                            .foregroundStyle(Color.renew.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(viewModel.items) { item in
                        Button { viewModel.open(item) } label: {
                            SubscriptionRowView(
                                subscription: item.subscription,
                                memberName: item.memberName,
                                nextCharge: item.nextCharge,
                                now: now
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens details")
                    }
                }

                Text("Profiles are labels inside the app. Kid profiles are managed by an adult and store no data about the child.")
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxl)
        }
        .clearsFloatingButton()
        .background(Color.renew.bgScreen.ignoresSafeArea())
        .navigationTitle(viewModel.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Group", systemImage: "ellipsis.circle") {
                    Button("Rename group", systemImage: "pencil") {
                        groupName = viewModel.title
                        isRenamingGroup = true
                    }
                    Button("Delete group", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                }
            }
        }
        .proLimitAlert(
            isPresented: $isShowingLimit,
            title: "People limit reached",
            message: "This group already has 2 people, the limit of the free plan. Pro removes the limit."
        )
        .onChange(of: viewModel.isGone) { _, gone in
            if gone { dismiss() }
        }
        .alert("Rename group", isPresented: $isRenamingGroup) {
            TextField("Name", text: $groupName)
            Button("Save") { viewModel.rename(to: groupName) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            String(localized: "Delete this group?"),
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete group", role: .destructive) { viewModel.delete() }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("The group and its people are removed. Its subscriptions stay on this device as private ones.")
        }
        .confirmationDialog(
            String(localized: "Remove this person?"),
            isPresented: Binding(get: { memberToRemove != nil }, set: { if !$0 { memberToRemove = nil } }),
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                if let member = memberToRemove { viewModel.remove(member) }
                memberToRemove = nil
            }
            Button("Keep", role: .cancel) { memberToRemove = nil }
        } message: {
            Text("Their subscriptions stay in the group with nobody marked as the payer.")
        }
        .sheet(item: $memberForm) { form in
            MemberFormSheet(form: form) { name, isKid in
                switch form {
                case .add: viewModel.addMember(named: name, isKid: isKid)
                case .rename(let member): viewModel.rename(member, to: name)
                }
            }
            .presentationDetents([.height(320)])
        }
        .sheet(item: $viewModel.selected) { item in
            SubscriptionDetailView(viewModel: viewModel.makeDetailViewModel(for: item))
        }
    }
}

/// What the member sheet is doing.
private enum MemberForm: Identifiable {
    case add
    case rename(Member)

    var id: String {
        switch self {
        case .add: "add"
        case .rename(let member): member.id.uuidString
        }
    }
}

private struct MemberFormSheet: View {
    let form: MemberForm
    let save: (String, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var isKid = false
    @FocusState private var focused: Bool

    private var isAdding: Bool {
        if case .add = form { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)
                        .focused($focused)
                    if isAdding {
                        Toggle("Kid profile", isOn: $isKid)
                    }
                } footer: {
                    if isAdding {
                        Text("Adults can join later. For now you add what this person pays for.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.renew.bgScreen.ignoresSafeArea())
            .navigationTitle(isAdding ? "Add member" : "Rename")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save(name, isKid)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if case .rename(let member) = form { name = member.name }
                focused = true
            }
        }
    }
}
