import SwiftUI

// MARK: - Button styles

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.renewHeadline)
            .foregroundStyle(isEnabled ? Color.renew.textOnAccent : Color.renew.textDisabled)
            .renewButtonLayout()
            .background(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .fill(isEnabled ? Color.renew.accent : Color.renew.bgFill)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

extension View {
    /// Full-width 50pt button body. The side padding keeps long or translated titles (and title + price rows)
    /// off the rounded edges; long titles wrap to a second line instead of touching them.
    fileprivate func renewButtonLayout() -> some View {
        multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 50)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var renewPrimary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

/// Tinted button for secondary actions (Pause, Resume).
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.renewHeadline)
            .foregroundStyle(Color.renew.accent)
            .renewButtonLayout()
            .background(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).fill(Color.renew.accentSubtle))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Tinted red button for actions that remove or end something.
struct DestructiveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.renewHeadline)
            .foregroundStyle(Color.renew.danger)
            .renewButtonLayout()
            .background(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).fill(Color.renew.dangerSubtle))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var renewSecondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == DestructiveButtonStyle {
    static var renewDestructive: DestructiveButtonStyle { DestructiveButtonStyle() }
}

// MARK: - Chip

struct ChipView: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.renewSubheadSemibold)
                .foregroundStyle(isSelected ? Color.renew.textOnAccent : Color.renew.textPrimary)
                .padding(.horizontal, Spacing.lg)
                .frame(minHeight: 36)
                .background(Capsule().fill(isSelected ? Color.renew.accent : Color.renew.bgFill))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Section header

struct SectionHeaderView: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Text(title.localizedUppercase)
                .font(.renewFootnote)
                .foregroundStyle(Color.renew.textSecondary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.renewFootnote)
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Summary card

struct SummaryCardView: View {
    let label: String
    let amount: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(label)
                .font(.renewSubhead)
                .opacity(0.8)
            Text(amount)
                .font(.renewAmountDisplay)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(subtitle)
                .font(.renewFootnote)
                .opacity(0.8)
        }
        .foregroundStyle(Color.renew.textOnAccent)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.xl)
        .background(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous).fill(Color.renew.accent))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Category icon

struct CategoryIconView: View {
    let category: SubscriptionCategory
    let initial: String
    var size: CGFloat = 44

    var body: some View {
        Text(initial)
            .font(.renewHeadline)
            .foregroundStyle(Color.renew.textOnAccent)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: Radius.md, style: .continuous).fill(category.color))
            .accessibilityHidden(true)
    }
}

// MARK: - Subscription row

struct SubscriptionRowView: View {
    let subscription: Subscription
    let memberName: String?
    var groupName: String?
    let nextCharge: Date
    var now: Date = .now

    var body: some View {
        let soon = ChargeLabel.isSoon(nextCharge, now: now)
        let dueText = ChargeLabel.text(for: nextCharge, now: now)
        let trial = subscription.isInTrial(on: now) ? String(localized: "Trial") : nil
        let meta = [trial, subscription.plan, memberName, groupName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        let price = subscription.price.asCurrency(subscription.currency)

        HStack(spacing: Spacing.md) {
            CategoryIconView(category: subscription.category, initial: subscription.initial)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(subscription.name)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                    .lineLimit(1)
                Text(meta)
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.sm)
            VStack(alignment: .trailing, spacing: Spacing.xxs) {
                Text(price)
                    .font(.renewHeadline)
                    .foregroundStyle(Color.renew.textPrimary)
                Text(dueText)
                    .font(.renewFootnote)
                    .foregroundStyle(soon ? Color.renew.danger : Color.renew.textSecondary)
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .renewCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(subscription.name), \(price), \(subscription.period.perLabel), charges \(dueText)")
    }
}

// MARK: - Member row

struct MemberRowView: View {
    let member: Member
    let subscriptionCount: Int
    let monthlyTotal: String

    var body: some View {
        HStack(spacing: Spacing.md) {
            Text(member.initial)
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.accent)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.renew.accentSubtle))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                HStack(spacing: Spacing.sm) {
                    Text(member.name)
                        .font(.renewHeadline)
                        .foregroundStyle(Color.renew.textPrimary)
                    if member.role == .owner {
                        Text(member.role.title)
                            .font(.renewCaption)
                            .foregroundStyle(Color.renew.accent)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, Spacing.xxs)
                            .background(Capsule().fill(Color.renew.accentSubtle))
                    }
                    if member.isKid {
                        Text("Kid")
                            .font(.renewCaption)
                            .foregroundStyle(Color.renew.warning)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, Spacing.xxs)
                            .background(Capsule().fill(Color.renew.warningSubtle))
                    }
                }
                Text("\(subscriptionCount) subscriptions")
                    .font(.renewFootnote)
                    .foregroundStyle(Color.renew.textSecondary)
            }
            Spacer(minLength: Spacing.sm)
            Text(monthlyTotal)
                .font(.renewHeadline)
                .foregroundStyle(Color.renew.textPrimary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .renewCard()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Import row

struct ImportRowView: View {
    let candidate: ImportCandidate
    let isSelected: Bool
    var isAlreadyAdded = false
    let action: () -> Void

    private var meta: String {
        if isAlreadyAdded { return String(localized: "Already added") }
        if candidate.needsReview { return String(localized: "Price not recognized · tap to enter") }
        if candidate.isExpired { return String(localized: "Expired") }
        var parts: [String] = []
        if let date = candidate.nextCharge {
            parts.append(String(localized: "Renews \(date.formatted(.dateTime.month(.abbreviated).day()))"))
        }
        parts.append(candidate.periodIsAssumed
            ? String(localized: "\(candidate.period.adjective) (assumed)")
            : candidate.period.adjective)
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let title = candidate.plan.isEmpty ? candidate.name : "\(candidate.name) · \(candidate.plan)"
        let dimmed = isAlreadyAdded || (!isSelected && !candidate.needsReview)

        Button(action: action) {
            HStack(spacing: Spacing.md) {
                checkbox
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title)
                        .font(.renewHeadline)
                        .foregroundStyle(dimmed ? Color.renew.textTertiary : Color.renew.textPrimary)
                        .lineLimit(1)
                    Text(meta)
                        .font(.renewFootnote)
                        .foregroundStyle(candidate.needsReview || candidate.periodIsAssumed ? Color.renew.warning : Color.renew.textSecondary)
                }
                Spacer(minLength: Spacing.sm)
                Text(candidate.price?.asCurrency(candidate.currency) ?? "—")
                    .font(.renewHeadline)
                    .foregroundStyle(isSelected ? Color.renew.textPrimary : Color.renew.textTertiary)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .renewCard()
        }
        .buttonStyle(.plain)
        .disabled(isAlreadyAdded)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var checkbox: some View {
        if candidate.needsReview {
            Text("!")
                .font(.renewSubheadSemibold)
                .foregroundStyle(Color.renew.textOnAccent)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.renew.warning))
        } else if isSelected {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.renew.textOnAccent)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.renew.accent))
        } else {
            Circle()
                .strokeBorder(Color.renew.textTertiary, lineWidth: 1.5)
                .frame(width: 24, height: 24)
        }
    }
}
