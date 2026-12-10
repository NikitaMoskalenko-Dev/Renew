import SwiftUI

/// Spacing scale, mirrored from the Figma "Spacing" collection.
enum Spacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
}

/// Corner radii, mirrored from the Figma "Radius" collection.
enum Radius {
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
}

enum Layout {
    /// Round "add" button that floats above the tab bar.
    static let fabSize: CGFloat = 56
    /// Space between the top of the tab bar and the bottom of the button.
    static let fabGap: CGFloat = 16
    /// Bottom scroll margin: the last row can be scrolled clear of the button.
    static let fabClearance: CGFloat = fabSize + fabGap + Spacing.lg
}

extension View {
    /// Keeps the end of scrollable content from hiding behind the floating add button.
    func clearsFloatingButton() -> some View {
        contentMargins(.bottom, Layout.fabClearance, for: .scrollContent)
    }
}

extension Font {
    static let renewTitle1 = Font.title.weight(.bold)
    static let renewTitle2 = Font.title2.weight(.bold)
    static let renewTitle3 = Font.title3.weight(.semibold)
    static let renewHeadline = Font.headline
    static let renewBody = Font.body
    static let renewSubhead = Font.subheadline
    static let renewSubheadSemibold = Font.subheadline.weight(.semibold)
    static let renewFootnote = Font.footnote
    static let renewCaption = Font.caption
    static let renewAmountDisplay = Font.system(size: 40, weight: .bold)
}

extension View {
    /// White (dark: raised) rounded card used for rows and grouped content.
    func renewCard(radius: CGFloat = Radius.lg) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.renew.bgSurface))
    }
}
