import SwiftUI

enum AppPalette {
    static let backgroundBase = adaptiveColor(
        light: UIColor(red: 0.945, green: 0.961, blue: 0.976, alpha: 1),
        dark: UIColor(red: 0.058, green: 0.074, blue: 0.102, alpha: 1)
    )
    static let backgroundOverlay = adaptiveColor(
        light: UIColor(red: 0.796, green: 0.835, blue: 0.961, alpha: 1),
        dark: UIColor(red: 0.090, green: 0.121, blue: 0.168, alpha: 1)
    )
    static let backgroundBlueSpot = adaptiveColor(
        light: UIColor(red: 0.227, green: 0.525, blue: 1.0, alpha: 1),
        dark: UIColor(red: 0.176, green: 0.384, blue: 0.780, alpha: 1)
    )
    static let backgroundPurpleSpot = adaptiveColor(
        light: UIColor(red: 0.482, green: 0.380, blue: 1.0, alpha: 1),
        dark: UIColor(red: 0.302, green: 0.220, blue: 0.620, alpha: 1)
    )

    static let greenStart = Color(red: 0.086, green: 0.639, blue: 0.290)
    static let greenEnd = Color(red: 0.133, green: 0.773, blue: 0.369)
    static let redStart = Color(red: 0.863, green: 0.149, blue: 0.149)
    static let redEnd = Color(red: 0.937, green: 0.267, blue: 0.267)
    static let tealStart = Color(red: 0.024, green: 0.714, blue: 0.831)
    static let tealEnd = Color(red: 0.404, green: 0.910, blue: 0.976)
    static let purpleStart = Color(red: 0.545, green: 0.361, blue: 0.965)
    static let purpleEnd = Color(red: 0.655, green: 0.545, blue: 0.980)

    static let softBackgroundTop = backgroundBase
    static let softBackgroundMid = Color(
        red: (0.945 + 0.796) / 2,
        green: (0.961 + 0.835) / 2,
        blue: (0.976 + 0.961) / 2
    )
    static let softBackgroundBottom = backgroundOverlay

    static let green = greenStart
    static let red = redStart
    static let teal = tealStart
    static let purple = purpleStart

    static var greenGradient: LinearGradient {
        LinearGradient(colors: [greenStart, greenEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var redGradient: LinearGradient {
        LinearGradient(colors: [redStart, redEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var tealGradient: LinearGradient {
        LinearGradient(colors: [tealStart, tealEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var purpleGradient: LinearGradient {
        LinearGradient(colors: [purpleStart, purpleEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static func adaptiveColor(light: UIColor, dark: UIColor) -> Color {
        Color(
            UIColor { traits in
                traits.userInterfaceStyle == .dark ? dark : light
            }
        )
    }
}
