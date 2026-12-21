import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The house kit. Raw values come from `design/tokens.json` (Generated/Tokens.swift);
/// this file turns them into SwiftUI colors and fonts.
///
/// Screens use only `Kit.*`: no hex colors, point sizes or animation timings in views.
public enum Kit {}

// MARK: - Token value types (filled in by the generated file)

/// A light/dark color pair. With `system` set, apps get the Apple system color
/// (standard Apple look); the hex is what the web uses and what contrast is checked on.
public struct ColorToken: Sendable, Hashable {
    public enum System: Sendable, Hashable {
        case background, secondaryBackground, primary, secondary, separator
    }

    public let name: String
    public let light: UInt32
    public let dark: UInt32
    public let system: System?

    public init(name: String, light: UInt32, dark: UInt32, system: System?) {
        self.name = name
        self.light = light
        self.dark = dark
        self.system = system
    }

    /// The color screens use.
    public var color: Color {
        if let system { return Self.systemColor(system, fallback: self) }
        return hexColor
    }

    /// The token's own hex pair as a dynamic color (ignores `system`).
    public var hexColor: Color {
        let l = light, d = dark
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? d : l)
        })
        #elseif canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(rgb: isDark ? d : l)
        })
        #endif
    }

    private static func systemColor(_ s: System, fallback: ColorToken) -> Color {
        switch s {
        case .primary: return .primary
        case .secondary: return .secondary
        #if os(iOS)
        case .background: return Color(uiColor: .systemBackground)
        case .secondaryBackground: return Color(uiColor: .secondarySystemBackground)
        case .separator: return Color(uiColor: .separator)
        #elseif os(tvOS)
        case .background, .secondaryBackground: return fallback.hexColor
        case .separator: return Color(uiColor: .separator)
        #elseif os(macOS)
        case .background: return Color(nsColor: .windowBackgroundColor)
        case .secondaryBackground: return Color(nsColor: .controlBackgroundColor)
        case .separator: return Color(nsColor: .separatorColor)
        #endif
        }
    }
}

#if canImport(UIKit)
extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
#elseif canImport(AppKit)
extension NSColor {
    convenience init(rgb: UInt32) {
        self.init(srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
#endif

/// One Dynamic Type style with its web size, for reference and tests.
public struct TextStyleToken: Sendable, Hashable {
    public let name: String
    public let rem: Double
    public let weight: Int
    public let lineHeight: Double
}

/// A motion token: which native spring, how long (s), and the web bounce.
public struct MotionSpec: Sendable, Hashable {
    public enum Spring: Sendable, Hashable { case snappy, smooth, bouncy }
    public let spring: Spring
    public let duration: Double
    /// The web (Motion) spring bounce. SwiftUI uses the named preset's own bounce.
    public let bounce: Double
}

// MARK: - Colors

extension Kit {
    /// Semantic colors. Backgrounds and text are Apple system colors; accent and
    /// status come from the token hex so their contrast is checked.
    public enum Colors {
        public static var background: Color { Tokens.background.color }
        public static var surface: Color { Tokens.surface.color }
        /// Body text: the system label color; on a selected row (drawn on the
        /// accent) the accent's `on` color.
        public static var text: KitTextStyle { KitTextStyle(role: .primary) }
        /// Secondary text: the contrast-checked token gray (system secondary
        /// is only ~3.4:1 on white). On a selected row it follows the selection
        /// like the system secondary label does.
        public static var textMuted: KitTextStyle { KitTextStyle(role: .muted) }
        /// Positive amounts and success text; the accent's `on` color on a selected row.
        public static var successText: KitTextStyle { KitTextStyle(role: .success) }
        public static var separator: Color { Tokens.separator.color }

        /// Solid surface used where glass falls back under Reduce Transparency.
        public static var solidFallback: Color { Tokens.surface.color }

        public static let success = Tokens.successFg.hexColor
        public static let successBackground = Tokens.successBg.hexColor
        public static let warning = Tokens.warningFg.hexColor
        public static let warningBackground = Tokens.warningBg.hexColor
        public static let danger = Tokens.dangerFg.hexColor
        public static let dangerBackground = Tokens.dangerBg.hexColor
    }

    /// An app accent. `fill` is the tint (controls, text actions); `on` is the
    /// label on a prominent fill; `text` is accent text on the ground; `solid`
    /// is for places the system draws white content on the accent (list
    /// selection, swipe actions), with `onSolid` on it.
    public struct Accent: Sendable {
        public let fill: Color
        public let on: Color
        public let text: Color
        public let solid: Color
        public let onSolid: Color

        // `named(_:)` and one static per accent (`Kit.Accent.teal`, `.amber`, `.indigo`)
        // are generated from design/tokens.json (Generated/Tokens.swift).
    }

    /// Status tones for badges and banners.
    public enum Tone: Sendable, CaseIterable {
        case success, warning, danger

        public var foreground: Color {
            switch self {
            case .success: Colors.success
            case .warning: Colors.warning
            case .danger: Colors.danger
            }
        }

        public var background: Color {
            switch self {
            case .success: Colors.successBackground
            case .warning: Colors.warningBackground
            case .danger: Colors.dangerBackground
            }
        }
    }
}

// MARK: - Type

extension Kit {
    /// A Dynamic Type font. Always a text style, so it scales with the user's size.
    public static func font(_ style: Font.TextStyle, weight: Font.Weight? = nil,
                            design: Font.Design? = nil) -> Font {
        .system(style, design: design, weight: weight)
    }

    /// Money and other figures: rounded, tabular, still Dynamic Type.
    public static func figure(_ style: Font.TextStyle = .largeTitle, weight: Font.Weight = .bold) -> Font {
        .system(style, design: .rounded, weight: weight).monospacedDigit()
    }
}

extension View {
    /// Apply an app accent: the tint for everything below, and the accent
    /// Kit components read for accent-colored text.
    public func kitAccent(_ name: Kit.AccentName) -> some View {
        tint(Kit.Accent.named(name).fill)
            .environment(\.kitAccentName, name)
    }
}

/// Text color. Normal: system primary, or the contrast-checked token gray when
/// muted. On an increased-prominence background (a selected list row, which
/// the system draws in the accent) both use the accent's `on` color, which is
/// contrast-checked against the accent in light and dark.
public struct KitTextStyle: ShapeStyle {
    public enum Role: Sendable { case primary, muted, success }
    let role: Role

    public func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        if environment.backgroundProminence == .increased, let accent = environment.kitAccentName {
            return AnyShapeStyle(Kit.Accent.named(accent).on)
        }
        switch role {
        case .primary: return AnyShapeStyle(HierarchicalShapeStyle.primary)
        case .muted: return AnyShapeStyle(Kit.Tokens.textMuted.hexColor)
        case .success: return AnyShapeStyle(Kit.Tokens.successFg.hexColor)
        }
    }
}

extension EnvironmentValues {
    /// The app accent set by `kitAccent(_:)`; nil means system tint.
    @Entry public var kitAccentName: Kit.AccentName? = nil
}
