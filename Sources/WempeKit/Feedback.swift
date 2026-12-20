import SwiftUI

extension Kit {
    /// Haptics, paired with the moment they mark. Thin names over `sensoryFeedback`.
    public enum Feedback: Sendable, CaseIterable {
        /// A decision landed (saved, categorized, done).
        case confirm
        /// Something was taken back.
        case undo
        /// A pick changed (a row, a segment, a skip).
        case select
        case warning
        case error
        /// A rare big moment (queue emptied). Pair with `Motion.celebrate`.
        case celebrate

        public var sensory: SensoryFeedback {
            switch self {
            case .confirm: .success
            case .undo: .impact(weight: .light)
            case .select: .selection
            case .warning: .warning
            case .error: .error
            case .celebrate: .success
            }
        }
    }
}

extension View {
    /// Play `feedback` each time `trigger` changes.
    public func kitFeedback<T: Equatable>(_ feedback: Kit.Feedback, trigger: T) -> some View {
        sensoryFeedback(feedback.sensory, trigger: trigger)
    }

    /// Pick the feedback from the new trigger value; nil plays nothing.
    public func kitFeedback<T: Equatable>(trigger: T, _ pick: @escaping (T) -> Kit.Feedback?) -> some View {
        sensoryFeedback(trigger: trigger) { _, new in pick(new)?.sensory }
    }
}
