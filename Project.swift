import ProjectDescription

// Change these before the first upload to App Store Connect.
let bundleID = "com.renew.dev"
let developmentTeam = "7USD4UF8Y2"
/// iCloud sync needs a paid Apple Developer Program team: a free Personal Team cannot sign iCloud or Push.
/// Off: the app keeps its data on the device only. Turn on after switching `developmentTeam` to a paid team.
let iCloudSync = false

let appGroup = "group.\(bundleID)"
let cloudContainer = "iCloud.\(bundleID)"
let version = "1.0.0"
let build = "1"

let signing: SettingsDictionary = [
    "DEVELOPMENT_TEAM": .string(developmentTeam),
    "CODE_SIGN_STYLE": "Automatic",
    "RENEW_APP_GROUP": .string(appGroup),
    "RENEW_CLOUD_CONTAINER": .string(cloudContainer),
    "SWIFT_VERSION": "6.0",
    // Tuist's generated Bundle.module accessor does not compile in Swift 6, and nothing uses it.
    "EXCLUDED_SOURCE_FILE_NAMES": "Bundle+Renew*.swift",
]

/// Code the app shares with its extensions: domain rules, the design system and the App Group files.
let sharedSources: SourceFilesList = ["Sources/Domain/**", "Sources/DesignSystem/**", "Sources/Shared/**"]

func extensionTarget(name: String, suffix: String, sources: String, resources: ResourceFileElements, extensionInfo: [String: InfoPlist.Value]) -> Target {
    Target(
        name: name,
        platform: .iOS,
        product: .appExtension,
        bundleId: "\(bundleID).\(suffix)",
        deploymentTarget: .iOS(targetVersion: "17.0", devices: .iphone),
        infoPlist: .extendingDefault(with: [
            "CFBundleDisplayName": "Renew",
            "CFBundleDevelopmentRegion": "en",
            "CFBundleShortVersionString": .string(version),
            "CFBundleVersion": .string(build),
            "RenewAppGroup": .string(appGroup),
            "NSExtension": .dictionary(extensionInfo),
        ]),
        sources: SourceFilesList(globs: sharedSources.globs + [SourceFileGlob(stringLiteral: sources)]),
        resources: resources,
        entitlements: "Entitlements/Renew.entitlements",
        settings: Settings(base: signing.merging(["APPLICATION_EXTENSION_API_ONLY": "YES", "SWIFT_EMIT_LOC_STRINGS": "YES"]) { $1 })
    )
}

let project = Project(
    name: "Renew",
    targets: [
        Target(
            name: "Renew",
            platform: .iOS,
            product: .app,
            bundleId: bundleID,
            deploymentTarget: .iOS(targetVersion: "17.0", devices: .iphone),
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Renew",
                "CFBundleDevelopmentRegion": "en",
                "CFBundleLocalizations": ["en", "de", "fr", "es", "it", "pt-PT", "nl", "pl", "ru"],
                "CFBundleShortVersionString": .string(version),
                "CFBundleVersion": .string(build),
                "RenewAppGroup": .string(appGroup),
                "UILaunchScreen": [:],
                "ITSAppUsesNonExemptEncryption": false,
                "RenewCloudSync": .boolean(iCloudSync),
            ].merging(iCloudSync ? [
                "RenewCloudContainer": .string(cloudContainer),
                // CloudKit pushes wake the app to fetch changes from other devices.
                "UIBackgroundModes": ["remote-notification"],
            ] : [:]) { $1 }),
            sources: ["Sources/**"],
            resources: ["Resources/**"],
            entitlements: iCloudSync ? "Entitlements/RenewApp.entitlements" : "Entitlements/Renew.entitlements",
            dependencies: [.target(name: "RenewWidgets"), .target(name: "RenewShare")],
            settings: Settings(base: signing.merging([
                "SWIFT_EMIT_LOC_STRINGS": "YES",
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES": "AppIcon-Indigo AppIcon-Light",
            ]) { $1 })
        ),
        Target(
            name: "RenewTests",
            platform: .iOS,
            product: .unitTests,
            bundleId: "\(bundleID).tests",
            deploymentTarget: .iOS(targetVersion: "17.0", devices: .iphone),
            infoPlist: .default,
            sources: ["Tests/**"],
            dependencies: [.target(name: "Renew")],
            settings: Settings(base: signing)
        ),
        extensionTarget(
            name: "RenewWidgets", suffix: "widgets", sources: "Extensions/Widgets/**",
            resources: ["Resources/Localizable.xcstrings"],
            extensionInfo: ["NSExtensionPointIdentifier": "com.apple.widgetkit-extension"]
        ),
        extensionTarget(
            name: "RenewShare", suffix: "share", sources: "Extensions/Share/**",
            resources: ["Resources/Localizable.xcstrings", "Resources/catalog.json"],
            extensionInfo: [
                "NSExtensionPointIdentifier": "com.apple.share-services",
                "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).ShareViewController",
                "NSExtensionAttributes": [
                    "NSExtensionActivationRule": [
                        "NSExtensionActivationSupportsText": true,
                        "NSExtensionActivationSupportsWebURLWithMaxCount": 1,
                    ],
                ],
            ]
        ),
    ],
    schemes: [
        Scheme(
            name: "Renew",
            shared: true,
            buildAction: BuildAction(targets: ["Renew"]),
            testAction: TestAction(
                targets: ["RenewTests"],
                // Tests compare English texts, so they always run in English whatever the simulator language is.
                arguments: Arguments(launchArguments: [
                    LaunchArgument(name: "-AppleLanguages (en)", isEnabled: true),
                    LaunchArgument(name: "-AppleLocale en_US", isEnabled: true),
                ])
            ),
            runAction: RunAction(
                executable: "Renew",
                options: .options(storeKitConfigurationPath: "StoreKit/Renew.storekit")
            )
        ),
    ]
)
