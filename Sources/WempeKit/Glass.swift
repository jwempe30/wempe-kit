import SwiftUI

// Liquid Glass is for controls and bars only; content stays solid.
// Under Reduce Transparency every glass surface becomes a solid surface.

extension Kit {
    /// Button roles. Primary = the one main action on a screen.
    public enum ButtonRole: Sendable, CaseIterable {
        case primary, secondary
    }

    /// The system button style a role gets.
    public enum ButtonLook: Sendable, Equatable {
        case glassProminent, glass, borderedProminent, bordered
    }

    /// Glass for controls; under Reduce Transparency the bordered (solid) styles.
    public static func buttonLook(_ role: ButtonRole, reduceTransparency: Bool) -> ButtonLook {
        switch (role, reduceTransparency) {
        case (.primary, false): .glassProminent
        case (.primary, true): .borderedProminent
        case (.secondary, false): .glass
        case (.secondary, true): .bordered
        }
    }

    /// What a `kitGlass` surface draws.
    public enum SurfaceLook: Sendable, Equatable { case glass, solid }

    public static func surfaceLook(reduceTransparency: Bool) -> SurfaceLook {
        reduceTransparency ? .solid : .glass
    }
}

extension View {
    /// Glass behind a control (a pill, a floating bar). Solid under Reduce Transparency.
    public func kitGlass<S: Shape>(in shape: S, interactive: Bool = true) -> some View {
        modifier(KitGlassModifier(shape: shape, interactive: interactive))
    }

    /// Glass behind a control in a capsule.
    public func kitGlass(interactive: Bool = true) -> some View {
        kitGlass(in: Capsule(), interactive: interactive)
    }

    /// The house button look: `.glassProminent` (primary) or `.glass` (secondary);
    /// `.borderedProminent` / `.bordered` under Reduce Transparency.
    public func kitButtonStyle(_ role: Kit.ButtonRole) -> some View {
        modifier(KitButtonModifier(role: role))
    }
}

struct KitGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        switch Kit.surfaceLook(reduceTransparency: reduceTransparency) {
        case .solid:
            content
                .background(Kit.Colors.solidFallback, in: shape)
                .overlay(shape.stroke(Kit.Colors.separator, lineWidth: 1))
        case .glass:
            content.glassEffect(.regular.interactive(interactive), in: shape)
        }
    }
}

struct KitButtonModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.kitAccentName) private var accent
    @Environment(\.isEnabled) private var isEnabled
    let role: Kit.ButtonRole

    func body(content: Content) -> some View {
        switch Kit.buttonLook(role, reduceTransparency: reduceTransparency) {
        case .glassProminent: primaryLabel(content).buttonStyle(.glassProminent)
        case .borderedProminent: primaryLabel(content).buttonStyle(.borderedProminent)
        case .glass: secondaryLabel(content).buttonStyle(.glass)
        case .bordered: secondaryLabel(content).buttonStyle(.bordered)
        }
    }

    /// Primary labels sit on the accent fill: they use its `on` color (dark ink
    /// in dark mode, where the fill is bright).
    @ViewBuilder
    private func primaryLabel(_ content: Content) -> some View {
        if let accent, isEnabled {
            content.foregroundStyle(Kit.Accent.named(accent).on)
        } else {
            content
        }
    }

    /// Secondary labels are text on a neutral control: they use the accent's
    /// `text` color (4.5:1 checked), not the fill (3:1, for shapes only).
    @ViewBuilder
    private func secondaryLabel(_ content: Content) -> some View {
        if let accent, isEnabled {
            content.foregroundStyle(Kit.Accent.named(accent).text)
        } else {
            content
        }
    }
}
