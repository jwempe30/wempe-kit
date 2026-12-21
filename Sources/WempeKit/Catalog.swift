import SwiftUI

/// Every WempeKit component on one screen: the reference agents and people
/// check before building anything new. Open the previews at the bottom of this
/// file in Xcode (light, dark, Reduce Motion / Transparency via the canvas
/// settings), or embed `WempeKitCatalog()` in a debug screen.
public struct WempeKitCatalog: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showPill = true
    @State private var celebrate = false
    @State private var done = 3
    @State private var rows = ["Groceries", "Dining", "Transfer", "Utilities"].map(DemoRow.init(id:))
    @State private var confirms = 0
    @State private var saved = false
    let accent: Kit.AccentName

    /// - Parameter accent: the app accent to preview (teal for the Ledger apps, amber for AidenBrew, indigo for Link Deck).
    public init(accent: Kit.AccentName = .teal) {
        self.accent = accent
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.l) {
                section("Buttons") {
                    KitButton("Groceries", systemImage: "checkmark", role: .primary, large: true) { confirms += 1 }
                    HStack(spacing: Kit.Space.xs) {
                        KitButton("Dining") { confirms += 1 }
                        KitButton("Transfer", systemImage: "arrow.left.arrow.right") { confirms += 1 }
                    }
                }
                section("Card, badge, banner") {
                    KitCard {
                        VStack(alignment: .leading, spacing: Kit.Space.xs) {
                            HStack {
                                Text("Taco Verde").font(Kit.font(.title2, weight: .semibold))
                                Spacer()
                                KitBadge("Pending", tone: .warning)
                            }
                            Text("$23.18").font(Kit.figure())
                            Text("Nov 10 · Blue Cash").font(Kit.font(.subheadline)).foregroundStyle(Kit.Colors.textMuted)
                        }
                    }
                    KitBanner("Could not reach the ledger.", tone: .warning) {}
                    HStack { ForEach(Kit.Tone.allCases, id: \.self) { KitBadge("\($0)".capitalized, tone: $0) } }
                }
                section("Tags") {
                    HStack(spacing: Kit.Space.xs) {
                        KitTag("Ethiopia", systemImage: "globe")
                        KitTag("Washed", systemImage: "drop")
                        KitTag("Jasmine")
                    }
                }
                section("Small celebration (once)") {
                    HStack(spacing: Kit.Space.s) {
                        Image(systemName: saved ? "checkmark.circle.fill" : "circle")
                            .font(Kit.font(.title2))
                            .foregroundStyle(saved ? AnyShapeStyle(Kit.Colors.success) : AnyShapeStyle(Kit.Colors.textMuted))
                            .kitCelebrate(saved)
                        KitButton(saved ? "Saved" : "Save", role: .primary, fullWidth: false) { saved = true }
                            .disabled(saved)
                    }
                }
                section("Progress (snaps, no animation)") {
                    KitProgressBar(done: done, total: 12, label: "Sorted")
                    HStack(spacing: Kit.Space.xs) {
                        KitButton("Less") { done = max(0, done - 1) }
                        KitButton("More") { done = min(12, done + 1) }
                    }
                }
                section("List rows with swipe actions and reorder") {
                    rowsDemo
                }
                section("Action pill") {
                    ZStack {
                        if showPill {
                            KitActionPill("Taco Verde → Dining", actionTitle: "Undo") { showPill = false }
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: Kit.largeTapHeight)
                    .kitAnimation(.reveal, value: showPill)
                    KitButton(showPill ? "Hide pill" : "Show pill") { showPill.toggle() }
                }
                section("Empty state with celebration") {
                    KitEmptyState("All sorted", systemImage: "checkmark.seal.fill",
                                  message: "Nothing to categorize.", celebrate: celebrate) {
                        Button("Celebrate again") { celebrate.toggle() }
                    }
                    .id(celebrate)
                    .frame(height: 260)
                }
                section("Motion tokens") {
                    ForEach(Kit.Motion.allCases, id: \.self) { m in
                        KitListRow(m.rawValue, subtitle: "\(m.spec.spring) \(Int(m.spec.duration * 1000)) ms")
                    }
                    Text(reduceMotion ? "Reduce Motion is on: every token fades." : "Reduce Motion is off.")
                        .font(Kit.font(.footnote)).foregroundStyle(Kit.Colors.textMuted)
                }
            }
            .padding(Kit.Space.m)
        }
        .background(Kit.Colors.background)
        .kitFeedback(.confirm, trigger: confirms)
        .kitAccent(accent)
    }

    @ViewBuilder
    private var rowsDemo: some View {
        #if os(tvOS)
        VStack(spacing: Kit.Space.xs) {
            ForEach(rows) { KitListRow($0.id, subtitle: "Category") }
        }
        #else
        LazyVStack(spacing: Kit.Space.xs) {
            ForEach(rows) { row in
                KitListRow(row.id, subtitle: "Swipe or drag") {
                    Image(systemName: "line.3.horizontal").foregroundStyle(Kit.Colors.textMuted)
                }
                .padding(.horizontal, Kit.Space.s)
                .background(Kit.Colors.surface, in: RoundedRectangle(cornerRadius: Kit.Radius.md, style: .continuous))
                .swipeActions(edge: .trailing) {
                    Button("Skip", systemImage: "forward") {}
                }
                .swipeActions(edge: .leading) {
                    Button("Confirm", systemImage: "checkmark") { confirms += 1 }.tint(Kit.Accent.named(accent).solid)
                }
            }
            .reorderable()
        }
        .swipeActionsContainer()
        .reorderContainer(for: DemoRow.self) { diff in
            var before: String?
            if case let .before(id) = diff.destination.position { before = id }
            rows = Kit.applyReorder(rows.map(\.id), sources: diff.sources, before: before).map(DemoRow.init(id:))
        }
        #endif
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Kit.Space.s) {
            Text(title).font(Kit.font(.headline)).foregroundStyle(Kit.Colors.text)
            content()
        }
    }
}

extension Kit {
    /// Apply a reorder: move `sources` (in their current order) before `before`,
    /// or to the end when `before` is nil. Items are their own ids.
    public static func applyReorder<ID: Hashable>(_ items: [ID], sources: [ID], before: ID?) -> [ID] {
        let moving = items.filter { sources.contains($0) }
        var rest = items.filter { !sources.contains($0) }
        let at = before.flatMap { rest.firstIndex(of: $0) } ?? rest.endIndex
        rest.insert(contentsOf: moving, at: at)
        return rest
    }
}

private struct DemoRow: Identifiable, Hashable {
    let id: String
}

#Preview("Catalog, light") {
    WempeKitCatalog().preferredColorScheme(.light)
}

#Preview("Catalog, dark") {
    WempeKitCatalog().preferredColorScheme(.dark)
}

#Preview("Catalog, amber light") {
    WempeKitCatalog(accent: .amber).preferredColorScheme(.light)
}

#Preview("Catalog, amber dark") {
    WempeKitCatalog(accent: .amber).preferredColorScheme(.dark)
}

#Preview("Catalog, indigo light") {
    WempeKitCatalog(accent: .indigo).preferredColorScheme(.light)
}

#Preview("Catalog, indigo dark") {
    WempeKitCatalog(accent: .indigo).preferredColorScheme(.dark)
}

#Preview("Buttons and pill") {
    VStack(spacing: Kit.Space.m) {
        KitButton("Confirm", systemImage: "checkmark", role: .primary, large: true) {}
        KitButton("Secondary") {}
        KitActionPill("Saved", actionTitle: "Undo") {}
    }
    .padding(Kit.Space.m)
    .kitAccent(.teal)
}

#Preview("Empty state, celebrating") {
    KitEmptyState("All sorted", systemImage: "checkmark.seal.fill", message: "Nothing to categorize.", celebrate: true)
}
