# Renew

Renew is an iOS app that tracks subscriptions. It shows what is charged next and what you spend each month, and reminds you before charges and before a free trial ends. Data stays on the device and in the user's private iCloud. Renew has no accounts, servers or analytics.

SwiftUI and SwiftData, Swift 6, iOS 17+. Languages: English, German, French, Spanish, Italian, Portuguese (Portugal), Dutch, Polish, Russian.

## Features

- **Ways to add a subscription:** import from a screenshot of Apple's Subscriptions screen (read on the device), pick from a catalog of ~100 services, share a receipt email to Renew, or type it in by hand.
- **Charges:** next charge for weekly, monthly, quarterly, yearly or every-N-days billing; free trials; a 30-day calendar.
- **Totals:** per month, split by currency (no exchange rates); top spending; categories.
- **Reminders:** local notifications before charges and before a trial ends.
- **Groups:** for family or shared subscriptions, with a payer per subscription.
- **Widgets:** Home Screen (small, medium) and Lock Screen.
- **Export:** CSV.
- **Sync:** iCloud through the private database (SwiftData + CloudKit).
- **App icons:** three to choose from in the Home Screen quick actions.
- **Pro (StoreKit 2):** yearly, monthly and lifetime. The free plan has up to 5 subscriptions and one group of 2 people.

## Getting started

Install [Tuist 1.48](https://tuist.io). The Xcode project is generated and not checked in.

```bash
tuist generate
```

Open `Renew.xcworkspace` and run the `Renew` scheme. The scheme uses `StoreKit/Renew.storekit`, so purchases work locally without App Store Connect.

Run `tuist generate` again after adding or removing files.

## Configuration

Everything is set at the top of `Project.swift`:

| Constant | Used for |
| --- | --- |
| `bundleID` | App id. The extensions, App Group (`group.<bundleID>`) and iCloud container (`iCloud.<bundleID>`) are derived from it |
| `developmentTeam` | Signing team |
| `version`, `build` | Version of the app and its extensions |

Product ids live in `Sources/Data/Purchases.swift` and `StoreKit/Renew.storekit`: `renew.pro.yearly`, `renew.pro.monthly`, `renew.pro.lifetime`.

## Layout

| Path | Contents |
| --- | --- |
| `Sources/Domain` | Models and pure logic: billing dates, totals, catalog, parsers, notification planning |
| `Sources/Data` | SwiftData schema (V1 → V2 → V3 with migrations), repository, settings, purchases, iCloud sync |
| `Sources/Features` | Screens and view models |
| `Sources/DesignSystem` | Colors, spacing, shared components |
| `Sources/Shared` | Files shared with the extensions through the App Group (widget snapshot, share inbox) |
| `Extensions/Widgets`, `Extensions/Share` | Widget and Share extensions |
| `Resources` | Assets, `Localizable.xcstrings`, `catalog.json`, privacy manifest |
| `Tests` | Swift Testing suites; they always run in English |
| `Tools` | Icon generator, catalog builder, translation scripts |

## Tests

Run them from Xcode (⌘U), or:

```bash
xcodebuild test -workspace Renew.xcworkspace -scheme Renew -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Translations

UI strings are English keys in code. To add translations:

1. Add the keys to `Tools/l10n/translations.py`.
2. Rebuild the catalog with `python3 Tools/l10n/build_catalog.py`.
3. Build the app.
4. Run `python3 Tools/l10n/check_keys.py <DerivedData folder>` to compare the keys the compiler found with the catalog.

## Before the first App Store upload

- Set a real `bundleID`. Create the App Group and iCloud container in the developer portal, or let automatic signing do it.
- Create the three in-app purchases in App Store Connect and set the final prices. Prices in `Renew.storekit` are placeholders.
- Check the prices and links in `Resources/catalog.json` (`Tools/catalog/build_catalog.py` generates it).
- Deploy the CloudKit schema to production in the CloudKit Console after testing sync on two devices.
- Switch `aps-environment` in `Entitlements/RenewApp.entitlements` to `production` if the archive does not do it.
