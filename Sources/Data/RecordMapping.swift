import Foundation

// Storage rows and `SyncRecord` carry the same fields, so reading and writing a row is a field copy.
// Money and enums are kept as text in both, which is what makes the row portable.

extension SubscriptionRecord {
    func write(_ record: SyncRecord) {
        guard let payload = record.subscription else { return }
        id = record.id
        createdAt = record.createdAt
        updatedAt = record.updatedAt
        deletedAt = record.deletedAt
        name = payload.name
        plan = payload.plan
        priceText = payload.priceText
        currency = payload.currency
        periodKind = payload.periodKind
        periodDays = payload.periodDays
        anchorDate = payload.anchorDate
        categoryRaw = payload.category
        memberID = payload.memberID
        groupID = payload.groupID
        statusRaw = payload.status
        trialEndDate = payload.trialEndDate
        note = payload.note ?? ""
        manageURL = payload.manageURL ?? ""
        catalogID = payload.catalogID
    }

    var syncRecord: SyncRecord {
        SyncRecord(
            kind: .subscription, id: id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            subscription: SyncRecord.SubscriptionPayload(
                name: name, plan: plan, priceText: priceText, currency: currency,
                periodKind: periodKind, periodDays: periodDays, anchorDate: anchorDate,
                category: categoryRaw, memberID: memberID, groupID: groupID, status: statusRaw,
                trialEndDate: trialEndDate, note: note, manageURL: manageURL, catalogID: catalogID
            )
        )
    }

    var domain: Subscription { syncRecord.subscriptionValue ?? Subscription(name: name, price: 0, anchorDate: anchorDate) }
}

extension MemberRecord {
    func write(_ record: SyncRecord) {
        guard let payload = record.member else { return }
        id = record.id
        createdAt = record.createdAt
        updatedAt = record.updatedAt
        deletedAt = record.deletedAt
        name = payload.name
        isKid = payload.isKid
        groupID = payload.groupID
        roleRaw = payload.role
    }

    var syncRecord: SyncRecord {
        SyncRecord(
            kind: .member, id: id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            member: SyncRecord.MemberPayload(groupID: groupID, name: name, isKid: isKid, role: roleRaw)
        )
    }

    var domain: Member { Member(id: id, name: name, isKid: isKid, groupID: groupID, role: GroupRole(storage: roleRaw)) }
}

extension GroupRecord {
    func write(_ record: SyncRecord) {
        guard let payload = record.group else { return }
        id = record.id
        createdAt = record.createdAt
        updatedAt = record.updatedAt
        deletedAt = record.deletedAt
        name = payload.name
    }

    var syncRecord: SyncRecord {
        SyncRecord(
            kind: .group, id: id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            group: SyncRecord.GroupPayload(name: name)
        )
    }

    var domain: SubscriptionGroup { SubscriptionGroup(id: id, name: name) }
}

extension PurchaseRecord {
    func write(_ record: SyncRecord) {
        guard let payload = record.purchase else { return }
        id = record.id
        createdAt = record.createdAt
        updatedAt = record.updatedAt
        deletedAt = record.deletedAt
        name = payload.name
        app = payload.app
        priceText = payload.priceText
        currency = payload.currency
        date = payload.date
        note = payload.note
    }

    var syncRecord: SyncRecord {
        SyncRecord(
            kind: .purchase, id: id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            purchase: SyncRecord.PurchasePayload(
                name: name, app: app, priceText: priceText, currency: currency, date: date, note: note
            )
        )
    }

    var domain: OneTimePurchase { syncRecord.purchaseValue ?? OneTimePurchase(name: name, price: 0, date: date) }
}
