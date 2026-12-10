import Foundation
@testable import Renew

/// Fixed calendar so date maths in tests never depends on the machine's time zone.
let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}()

func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day))!
}

/// A monthly subscription whose next charge is exactly `days` after `now`.
func makeSubscription(
    _ name: String,
    in days: Int,
    from now: Date,
    category: SubscriptionCategory = .other,
    price: Decimal = 10,
    period: BillingPeriod = .monthly,
    status: SubscriptionStatus = .active,
    member: Member? = nil
) -> Subscription {
    Subscription(
        name: name,
        price: price,
        period: period,
        anchorDate: utc.date(byAdding: .day, value: days, to: now)!,
        category: category,
        memberID: member?.id,
        status: status
    )
}
