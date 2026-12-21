import SwiftUI
import Testing
@testable import WempeKit

@Suite struct TokenTests {
    @Test func spacingIsTheFourPointGrid() {
        #expect([Kit.Space.xxs, Kit.Space.xs, Kit.Space.s, Kit.Space.m, Kit.Space.l, Kit.Space.xl, Kit.Space.xxl]
                == [4, 8, 12, 16, 24, 32, 48])
    }

    @Test func radii() {
        #expect([Kit.Radius.sm, Kit.Radius.md, Kit.Radius.lg, Kit.Radius.xl] == [8, 12, 16, 24])
    }

    @Test func elevenDynamicTypeStyles() {
        #expect(Kit.textStyles.map(\.name) == ["largeTitle", "title", "title2", "title3", "headline", "body",
                                               "callout", "subheadline", "footnote", "caption", "caption2"])
    }

    @Test func accentAndStatusUseTokenHex() {
        #expect(Kit.Tokens.accentTealFill.light == 0x0F6B5C)
        #expect(Kit.Tokens.accentTealFill.system == nil)
        #expect(Kit.Tokens.background.system == .background)
        #expect(Kit.Tokens.text.system == .primary)
    }
}

@Suite struct MotionTests {
    @Test func everyTokenHasASpec() {
        for m in Kit.Motion.allCases { #expect(Kit.motionSpecs[m] != nil) }
    }

    @Test func nativeSpringMapping() {
        #expect(Kit.Motion.press.spec.spring == .snappy)
        #expect(Kit.Motion.reveal.spec.spring == .smooth)
        #expect(Kit.Motion.celebrate.spec.spring == .bouncy)
    }

    @Test func onlyCelebrateIsBouncy() {
        let bouncy = Kit.Motion.allCases.filter { $0.spec.spring == .bouncy }
        #expect(bouncy == [.celebrate])
    }

    @Test func exitsAreFasterThanEntrances() {
        #expect(Kit.Motion.dismiss.spec.duration < Kit.Motion.reveal.spec.duration)
    }

    @Test func reduceMotionFadesEveryToken() {
        let fade = Animation.easeInOut(duration: Kit.reducedMotionFade)
        for m in Kit.Motion.allCases {
            #expect(m.animation(reduceMotion: true) == fade)
            #expect(m.animation(reduceMotion: false) != fade)
        }
        #expect(Kit.Motion.press.animation(reduceMotion: false) == .snappy(duration: Kit.Motion.press.spec.duration))
        #expect(Kit.Motion.celebrate.animation(reduceMotion: false) == .bouncy(duration: Kit.Motion.celebrate.spec.duration))
    }

    @Test func dragFadeUnderReduceMotion() {
        #expect(Kit.dragFade(offset: .zero, distance: 240) == 1)
        #expect(abs(Kit.dragFade(offset: CGSize(width: -240, height: 0), distance: 240) - 0.4) < 0.0001)
        #expect(abs(Kit.dragFade(offset: CGSize(width: 1000, height: 0), distance: 240) - 0.4) < 0.0001)
    }
}

@Suite struct ReduceTransparencyTests {
    @Test func buttonsAreGlassUnlessReduceTransparency() {
        #expect(Kit.buttonLook(.primary, reduceTransparency: false) == .glassProminent)
        #expect(Kit.buttonLook(.secondary, reduceTransparency: false) == .glass)
        #expect(Kit.buttonLook(.primary, reduceTransparency: true) == .borderedProminent)
        #expect(Kit.buttonLook(.secondary, reduceTransparency: true) == .bordered)
    }

    @Test func glassSurfacesGoSolid() {
        #expect(Kit.surfaceLook(reduceTransparency: false) == .glass)
        #expect(Kit.surfaceLook(reduceTransparency: true) == .solid)
    }
}

@Suite struct AccentTests {
    @Test func darkFillIsTheWebAccentWithInkLabel() {
        #expect(Kit.Tokens.accentTealFill.dark == 0x2E9D8A)
        #expect(Kit.Tokens.accentTealOn.dark == 0x061512)
        #expect(Kit.Tokens.accentTealSolid.dark == 0x17806F)
        #expect(Kit.Tokens.accentTealOnSolid.dark == 0xFFFFFF)
    }

    @Test func amberIsAidenBrewsWarmAccent() {
        #expect(Kit.Tokens.accentAmberFill.light == 0x9A5B13)
        #expect(Kit.Tokens.accentAmberFill.dark == 0xE0A050)
        #expect(Kit.Tokens.accentAmberOn.light == 0xFFFFFF)
        #expect(Kit.Tokens.accentAmberOn.dark == 0x1A0F04)
        #expect(Kit.Tokens.accentAmberSolid.dark == 0x9C5D16)
        #expect(Kit.Tokens.accentAmberFill.system == nil)
    }

    @Test func indigoIsLinkDecksAccent() {
        #expect(Kit.Tokens.accentIndigoFill.light == 0x4B47C9)
        #expect(Kit.Tokens.accentIndigoFill.dark == 0x7976F0)
        #expect(Kit.Tokens.accentIndigoOn.light == 0xFFFFFF)
        #expect(Kit.Tokens.accentIndigoOn.dark == 0x0B0A2A)
        #expect(Kit.Tokens.accentIndigoText.dark == 0xA3A1FF)
        #expect(Kit.Tokens.accentIndigoSolid.dark == 0x5955ED)
        #expect(Kit.Tokens.accentIndigoOnSolid.dark == 0xFFFFFF)
        #expect(Kit.Tokens.accentIndigoFill.system == nil)
    }

    @Test func everyAccentNameResolves() {
        #expect(Kit.AccentName.allCases == [.teal, .amber, .indigo])
        var light = EnvironmentValues()
        light.colorScheme = .light
        var dark = EnvironmentValues()
        dark.colorScheme = .dark
        func rgb(_ c: Color, _ env: EnvironmentValues) -> [Int] {
            let r = c.resolve(in: env)
            return [r.red, r.green, r.blue].map { Int(($0 * 255).rounded()) }
        }
        // 0x9A5B13 = (154, 91, 19); 0xE0A050 = (224, 160, 80); 0x0F6B5C = (15, 107, 92)
        #expect(rgb(Kit.Accent.named(.amber).fill, light) == [154, 91, 19])
        #expect(rgb(Kit.Accent.amber.text, dark) == [224, 160, 80])
        #expect(rgb(Kit.Accent.teal.fill, light) == [15, 107, 92])
        // 0x4B47C9 = (75, 71, 201); 0xA3A1FF = (163, 161, 255)
        #expect(rgb(Kit.Accent.indigo.fill, light) == [75, 71, 201])
        #expect(rgb(Kit.Accent.named(.indigo).text, dark) == [163, 161, 255])
    }
}

@Suite struct FeedbackTests {
    @Test func mapping() {
        #expect(Kit.Feedback.confirm.sensory == .success)
        #expect(Kit.Feedback.undo.sensory == .impact(weight: .light))
        #expect(Kit.Feedback.select.sensory == .selection)
        #expect(Kit.Feedback.error.sensory == .error)
    }
}

@Suite @MainActor struct ComponentTests {
    @Test func progressFraction() {
        #expect(KitProgressBar(done: 3, total: 12, label: "").fraction == 0.25)
        #expect(KitProgressBar(done: 0, total: 0, label: "").fraction == 0)
        #expect(KitProgressBar(done: 20, total: 12, label: "").fraction == 1)
    }

    @Test func newComponentsBuild() {
        _ = KitTag("Ethiopia", systemImage: "globe").body
        _ = KitTag("Jasmine").body
        _ = Image(systemName: "checkmark.circle.fill").kitCelebrate(true)
    }

    @Test func reorder() {
        let items = ["a", "b", "c", "d"]
        #expect(Kit.applyReorder(items, sources: ["d"], before: "a") == ["d", "a", "b", "c"])
        #expect(Kit.applyReorder(items, sources: ["a", "c"], before: nil) == ["b", "d", "a", "c"])
        #expect(Kit.applyReorder(items, sources: ["b"], before: "d") == ["a", "c", "b", "d"])
    }
}
