import Foundation

/// Guesses a category from well-known service names. Anything else is `.other`.
enum CategoryGuesser {
    // Music comes before video so "YouTube Music" is not read as "YouTube".
    private static let table: [(SubscriptionCategory, [String])] = [
        (.music, ["spotify", "apple music", "youtube music", "deezer", "tidal", "audible", "soundcloud", "shazam"]),
        (.cloud, ["icloud", "dropbox", "google one", "onedrive", "pcloud"]),
        (.software, ["adobe", "creative cloud", "microsoft 365", "office", "notion", "1password", "github", "chatgpt",
                     "claude", "canva", "figma", "jetbrains", "dashlane", "nordvpn", "proton"]),
        (.games, ["xbox", "game pass", "playstation", "nintendo", "apple arcade", "steam", "geforce"]),
        (.news, ["new york times", "nytimes", "wall street journal", "economist", "apple news", "washington post", "guardian"]),
        (.fitness, ["strava", "calm", "headspace", "fitbod", "peloton", "apple fitness", "myfitnesspal", "gentler"]),
        (.video, ["netflix", "disney", "hulu", "max", "hbo", "prime video", "apple tv", "youtube", "paramount",
                  "peacock", "dazn", "crunchyroll", "twitch"]),
    ]

    static func category(forName name: String) -> SubscriptionCategory {
        let tokens = name.lowercased().split { !($0.isLetter || $0.isNumber) }.joined(separator: " ")
        let padded = " \(tokens) "
        for (category, keywords) in table where keywords.contains(where: { padded.contains(" \($0) ") }) {
            return category
        }
        return .other
    }
}
