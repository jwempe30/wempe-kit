import SwiftUI

extension Kit {
    /// Semantic motion. Each token maps to a native spring (`.snappy` press,
    /// `.smooth` reveal, `.bouncy` only for celebrate). Under Reduce Motion every
    /// token becomes a short opacity fade: no movement, rotation or spring.
    ///
    /// Rules: purpose first (don't animate what people do all day), every
    /// animation is interruptible (SwiftUI springs retarget), exits are faster
    /// than entrances, numbers never animate.
    public enum Motion: String, CaseIterable, Sendable {
        case press, reveal, dismiss, confirm, reorder, celebrate

        public var spec: MotionSpec { Kit.motionSpecs[self]! }

        /// The animation for this token. With `reduceMotion`, a plain ease fade.
        public func animation(reduceMotion: Bool) -> Animation {
            if reduceMotion { return .easeInOut(duration: Kit.reducedMotionFade) }
            switch spec.spring {
            case .snappy: return .snappy(duration: spec.duration)
            case .smooth: return .smooth(duration: spec.duration)
            case .bouncy: return .bouncy(duration: spec.duration)
            }
        }

        /// A transition that moves from `edge` and fades; only fades under Reduce Motion.
        public func transition(edge: Edge = .bottom, reduceMotion: Bool) -> AnyTransition {
            let base: AnyTransition = reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
            return base.animation(animation(reduceMotion: reduceMotion))
        }
    }
}

/// `withAnimation` for a Kit token. Pass the view's `accessibilityReduceMotion`.
@MainActor
public func withKitAnimation<Result>(_ motion: Kit.Motion, reduceMotion: Bool,
                                     _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(motion.animation(reduceMotion: reduceMotion), body)
}

extension View {
    /// Animate changes of `value` with a Kit token (Reduce Motion aware).
    public func kitAnimation<V: Equatable>(_ motion: Kit.Motion, value: V) -> some View {
        modifier(KitAnimationModifier(motion: motion, value: value))
    }

    /// Insertion and removal with Kit tokens: enter with `enter`, leave with `exit`
    /// (faster). Fades only under Reduce Motion.
    public func kitTransition(enter: Kit.Motion = .reveal, exit: Kit.Motion = .dismiss,
                              edge: Edge = .bottom) -> some View {
        modifier(KitTransitionModifier(enter: enter, exit: exit, edge: edge))
    }

    /// Follow a drag: offset and tilt the view. Under Reduce Motion the view stays
    /// put and fades with distance instead.
    public func kitDragEffect(offset: CGSize, tiltPerPoint: Double = 1.0 / 40, fadeDistance: CGFloat = 240) -> some View {
        modifier(KitDragEffect(offset: offset, tiltPerPoint: tiltPerPoint, fadeDistance: fadeDistance))
    }
}

struct KitAnimationModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let motion: Kit.Motion
    let value: V

    func body(content: Content) -> some View {
        content.animation(motion.animation(reduceMotion: reduceMotion), value: value)
    }
}

struct KitTransitionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let enter: Kit.Motion
    let exit: Kit.Motion
    let edge: Edge

    func body(content: Content) -> some View {
        content.transition(.asymmetric(insertion: enter.transition(edge: edge, reduceMotion: reduceMotion),
                                       removal: exit.transition(edge: edge, reduceMotion: reduceMotion)))
    }
}

struct KitDragEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let offset: CGSize
    let tiltPerPoint: Double
    let fadeDistance: CGFloat

    func body(content: Content) -> some View {
        if reduceMotion {
            content.opacity(Kit.dragFade(offset: offset, distance: fadeDistance))
        } else {
            content
                .offset(offset)
                .rotationEffect(.degrees(Double(offset.width) * tiltPerPoint))
        }
    }
}

extension Kit {
    /// Opacity for a dragged view under Reduce Motion: 1 at rest, 0.4 at `distance`.
    public static func dragFade(offset: CGSize, distance: CGFloat) -> Double {
        let d = min(1, abs(offset.width) / max(1, distance))
        return 1 - 0.6 * Double(d)
    }
}
