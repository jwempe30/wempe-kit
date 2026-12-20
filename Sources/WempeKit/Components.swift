import SwiftUI

// Base components. Apps compose these instead of writing their own versions.

extension Kit {
    /// Minimum tap target (HIG).
    public static let minTapHeight: CGFloat = 44
    /// The one big action on a screen.
    public static let largeTapHeight: CGFloat = 56
}

/// A button in the house style: glass (primary is prominent and tinted),
/// optional full width, minimum 44 pt tall (56 pt for `large`).
public struct KitButton: View {
    let title: String
    let systemImage: String?
    let role: Kit.ButtonRole
    let fullWidth: Bool
    let large: Bool
    let action: () -> Void

    public init(_ title: String, systemImage: String? = nil, role: Kit.ButtonRole = .secondary,
                fullWidth: Bool = true, large: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.fullWidth = fullWidth
        self.large = large
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
            .font(large ? Kit.font(.title3, weight: .semibold) : Kit.font(.body))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: large ? Kit.largeTapHeight : Kit.minTapHeight)
        }
        .kitButtonStyle(role)
    }
}

/// Solid content surface. Content never sits on glass.
public struct KitCard<Content: View>: View {
    let padding: CGFloat
    let content: Content

    public init(padding: CGFloat = Kit.Space.m, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Kit.Colors.surface, in: RoundedRectangle(cornerRadius: Kit.Radius.lg, style: .continuous))
    }
}

/// A list row: title, optional subtitle, optional trailing content. Selected
/// rows switch to the accent's `on` color through `Kit.Colors.text/textMuted`.
public struct KitListRow<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let trailing: Trailing

    public init(_ title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: Kit.Space.s) {
            VStack(alignment: .leading, spacing: Kit.Space.xxs) {
                Text(title).font(Kit.font(.body, weight: .medium)).foregroundStyle(Kit.Colors.text).lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(Kit.font(.caption)).foregroundStyle(Kit.Colors.textMuted).lineLimit(1)
                }
            }
            Spacer(minLength: Kit.Space.xs)
            trailing
        }
        .padding(.vertical, Kit.Space.xxs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension KitListRow where Trailing == EmptyView {
    public init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

/// A small status capsule ("Pending", "Offline").
public struct KitBadge: View {
    let text: String
    let tone: Kit.Tone

    public init(_ text: String, tone: Kit.Tone) {
        self.text = text
        self.tone = tone
    }

    public var body: some View {
        Text(text)
            .font(Kit.font(.caption, weight: .semibold))
            .foregroundStyle(tone.foreground)
            .padding(.horizontal, Kit.Space.xs)
            .padding(.vertical, Kit.Space.xxs)
            .background(tone.background, in: Capsule())
    }
}

/// A full-width message strip with a tone and an optional dismiss button.
public struct KitBanner: View {
    let text: String
    let tone: Kit.Tone
    let onDismiss: (() -> Void)?

    public init(_ text: String, tone: Kit.Tone = .warning, onDismiss: (() -> Void)? = nil) {
        self.text = text
        self.tone = tone
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Kit.Space.xs) {
            Image(systemName: tone == .danger ? "xmark.octagon" : "exclamationmark.triangle")
                .foregroundStyle(tone.foreground)
                .accessibilityHidden(true)
            Text(text).font(Kit.font(.footnote)).foregroundStyle(Kit.Colors.text)
            Spacer(minLength: 0)
            if let onDismiss {
                Button(action: onDismiss) { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Kit.Colors.textMuted)
                    .accessibilityLabel("Dismiss")
            }
        }
        .padding(Kit.Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tone.background)
    }
}

/// Progress through a queue. The value snaps: a ledger doesn't wiggle, and
/// progress after each of many decisions is not worth animating.
public struct KitProgressBar: View {
    let done: Int
    let total: Int
    let label: String

    public init(done: Int, total: Int, label: String) {
        self.done = done
        self.total = total
        self.label = label
    }

    public var fraction: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }

    public var body: some View {
        ProgressView(value: fraction)
            .progressViewStyle(.linear)
            .accessibilityLabel(label)
            .accessibilityValue("\(done) of \(total)")
            .transaction { $0.animation = nil }
    }
}

/// A floating glass pill that names the last action and offers one button
/// (Undo). Enters with `reveal`, leaves faster with `dismiss`.
public struct KitActionPill: View {
    let text: String
    let actionTitle: String
    let systemImage: String
    let action: () -> Void

    public init(_ text: String, actionTitle: String, systemImage: String = "arrow.uturn.backward",
                action: @escaping () -> Void) {
        self.text = text
        self.actionTitle = actionTitle
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some View {
        HStack(spacing: Kit.Space.s) {
            Text(text)
                .font(Kit.font(.subheadline))
                .foregroundStyle(Kit.Colors.text)
                .lineLimit(1)
                .truncationMode(.middle)
            Button(action: action) {
                Label(actionTitle, systemImage: systemImage)
                    .font(Kit.font(.subheadline, weight: .semibold))
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, Kit.Space.m)
        .padding(.vertical, Kit.Space.xs)
        .kitGlass()
        .kitTransition(enter: .reveal, exit: .dismiss, edge: .bottom)
        .accessibilityElement(children: .contain)
    }
}

/// An empty state. When `celebrate` is (or becomes) true, the symbol plays one
/// bounce with a success haptic, once per view: it never replays, and turning
/// `celebrate` off again does not bounce. No bounce under Reduce Motion.
/// Callers hand out a celebration once (e.g. a store flag they consume), so a
/// rebuilt view does not celebrate again.
public struct KitEmptyState<Actions: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let systemImage: String
    let message: String
    let celebrate: Bool
    let actions: Actions
    @State private var played = false
    /// Bumped once when the celebration plays with motion on; the symbol
    /// effect keys on it, so toggling Reduce Motion never replays it.
    @State private var bounces = 0

    public init(_ title: String, systemImage: String, message: String, celebrate: Bool = false,
                @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
        self.celebrate = celebrate
        self.actions = actions()
    }

    public var body: some View {
        ContentUnavailableView {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(played ? AnyShapeStyle(Kit.Colors.success) : AnyShapeStyle(Kit.Colors.textMuted))
                    .symbolEffect(.bounce, options: .nonRepeating, value: bounces)
            }
        } description: {
            Text(message)
        } actions: {
            actions
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .kitFeedback(trigger: played) { $0 ? .celebrate : nil }
        .onChange(of: celebrate, initial: true) { _, now in
            guard now, !played else { return }
            withKitAnimation(.celebrate, reduceMotion: reduceMotion) { played = true }
            if !reduceMotion { bounces += 1 }
        }
    }
}

extension KitEmptyState where Actions == EmptyView {
    public init(_ title: String, systemImage: String, message: String, celebrate: Bool = false) {
        self.init(title, systemImage: systemImage, message: message, celebrate: celebrate) { EmptyView() }
    }
}

/// A neutral info chip ("Ethiopia", "Washed", a tasting note). Not a status:
/// use `KitBadge` for that. Muted text on the ground color, so it reads on a
/// `KitCard`.
public struct KitTag: View {
    let text: String
    let systemImage: String?

    public init(_ text: String, systemImage: String? = nil) {
        self.text = text
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: Kit.Space.xxs) {
            if let systemImage {
                Image(systemName: systemImage).accessibilityHidden(true)
            }
            Text(text)
        }
        .font(Kit.font(.caption))
        .foregroundStyle(Kit.Colors.textMuted)
        .padding(.horizontal, Kit.Space.xs)
        .padding(.vertical, Kit.Space.xxs)
        .background(Kit.Colors.background, in: Capsule())
        .overlay(Capsule().stroke(Kit.Colors.separator, lineWidth: 1))
    }
}

extension View {
    /// One small celebration on a symbol: the first time `active` is (or
    /// becomes) true, the symbol bounces once with `Motion.celebrate` and the
    /// celebrate haptic plays. It never replays for this view, and turning
    /// `active` off again does nothing. Under Reduce Motion: haptic only, no bounce.
    public func kitCelebrate(_ active: Bool) -> some View {
        modifier(KitCelebrateModifier(active: active))
    }
}

struct KitCelebrateModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let active: Bool
    @State private var played = false
    @State private var bounces = 0

    func body(content: Content) -> some View {
        content
            .symbolEffect(.bounce, options: .nonRepeating, value: bounces)
            .kitFeedback(trigger: played) { $0 ? .celebrate : nil }
            .onChange(of: active, initial: true) { _, now in
                guard now, !played else { return }
                withKitAnimation(.celebrate, reduceMotion: reduceMotion) { played = true }
                if !reduceMotion { bounces += 1 }
            }
    }
}
