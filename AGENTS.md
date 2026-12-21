# wempe-kit: rules for agents

This repo is the house design system (JOE-536, moved here in JOE-538):

- `design/tokens.json`: the single token source (colors, accents, type, space,
  radius, motion, contrast pairs, and a `web` section for the Teller).
- `scripts/gen_tokens.py`: validates the tokens and writes every generated file.
  Standard library only.
- `Sources/WempeKit`: the SwiftUI kit (a Swift package; `Package.swift` at the root).
- `web/tokens.generated.css`, `web/motion.generated.ts`: the web output.
- `scripts/check.sh`: the check and release script.

Consumers: AidenBrew and Link Deck (SwiftPM, exact tag). Ledger Sort and the Ledger web app
still carry their own copy in wempe-ledger until they switch (follow-up).

WempeKit is self-contained: no dependencies, nothing imported from any app.
Latest OS only: iOS / iPadOS / tvOS / macOS 27. No back-deployment, no
`#available` checks. (`#if os(tvOS)` is fine where an API does not exist on a
platform.)

## Changing a token

Edit `design/tokens.json`, then `python3 scripts/gen_tokens.py`. Never edit
`Sources/WempeKit/Generated/Tokens.swift` or `web/*.generated.*` by hand. The
generator refuses tokens that break the rules (contrast in light and dark, 4 pt
grid, bouncy only for celebrate, exits faster than entrances).

A new accent is one entry under `accent` plus its contrast pairs (copy teal's
eight). The generator adds the `Kit.AccentName` case, `Kit.Accent.named(_:)` and
`Kit.Accent.<name>`. The first accent (teal) stays the web default `--accent`.

## Check, then release

```sh
scripts/check.sh               # gen --check, Python tests, Swift tests, tvOS + macOS builds
scripts/check.sh --tag 0.2.0   # same on a clean, committed tree, then tag and push the tag
```

Apps pin an exact version, so a change reaches an app only through a new tag
and a version bump in that app (which updates its `Package.resolved`). Never
move or delete a pushed tag: apps have resolved it. Tags are plain semver
(`0.1.0`), no `v`. Bump the minor version for anything an app could notice;
the patch version for fixes.

## In app screens (rules apps copy into their own AGENTS.md)

- **Tokens only.** Never type a hex color, a color literal (`.red`, `Color.green`,
  `.orange.opacity(...)`), a point font size (`.system(size:)`), a spacing or
  radius number, or an animation timing (`.snappy`, `.smooth`, `.spring(...)`,
  `.easeInOut(duration:)`) into a view. Use:
  - color: `Kit.Colors.text / textMuted / background / surface / separator`,
    `Kit.Colors.success / warning / danger`, `Kit.Tone`, `Kit.Accent.teal / amber / indigo`,
    `.kitAccent(_:)` once at the app root
  - type: `Kit.font(.body)`, `Kit.font(.title2, weight: .semibold)`, `Kit.figure()` for numbers
  - layout: `Kit.Space.xxs ... xxl` (4, 8, 12, 16, 24, 32, 48), `Kit.Radius.sm ... xl`
  - motion: `Kit.Motion.press / reveal / dismiss / confirm / reorder / celebrate`
    through `withKitAnimation`, `.kitAnimation`, `.kitTransition`, `.kitDragEffect`
  - haptics: `.kitFeedback(.confirm, trigger:)` (confirm, undo, select, warning, error, celebrate)
- **No duplicate components.** Use `KitButton`, `KitCard`, `KitListRow`, `KitBadge`,
  `KitTag`, `KitBanner`, `KitProgressBar`, `KitActionPill`, `KitEmptyState`, and
  `.kitCelebrate(_:)`. Need something new and reusable? Add it here, with a
  preview in `Catalog.swift` and a test, then tag a release. Not in the app.
- **Look.** System font, system colors, one accent per app. Liquid Glass on
  controls and bars only (`kitButtonStyle`, `kitGlass`); content sits on solid
  `KitCard` / `Kit.Colors.surface`.
- **Motion.** Purpose first; don't animate what people do all day. Every
  animation must be interruptible. Exits are faster than entrances. `.bouncy`
  only for a rare celebration. Numbers never animate.
- **Accessibility.** Kit motion becomes a fade under Reduce Motion; Kit glass
  becomes solid under Reduce Transparency. Don't read those settings yourself
  to do something different. Text is always a Dynamic Type style.

`FORBIDDEN_IN_VIEWS` in `scripts/tests/test_gen_tokens.py` is the reference
pattern list for an app's own view scan (AidenBrew: `ViewGuardrailTests`).
