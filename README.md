# wempe-kit

The house design system: one token source (`design/tokens.json`) that feeds
WempeKit, the SwiftUI kit (design tokens, motion presets, Liquid Glass
buttons, base components, haptics, Reduce Motion / Reduce Transparency
handling), and the web CSS variables. Native SwiftUI only. iOS, iPadOS, tvOS
and macOS 27.

Moved from wempe-ledger (`ios/WempeKit`, `design/`, `scripts/gen_tokens.py`,
JOE-536 / JOE-537, commit a6681aa) in JOE-538.

- Tokens: `design/tokens.json` -> `Sources/WempeKit/Generated/Tokens.swift`,
  `web/tokens.generated.css`, `web/motion.generated.ts` via `python3 scripts/gen_tokens.py`.
- Components and previews: `Sources/WempeKit/Catalog.swift` (`WempeKitCatalog(accent:)`).
- Check and release: `scripts/check.sh` (see `AGENTS.md`).
- Rules for app screens: `AGENTS.md`.

## Use it from an app

Xcode: File > Add Package Dependencies, `https://github.com/jwempe30/wempe-kit.git`,
rule "Exact Version". Commit the app's `Package.resolved`. The repo is
private, so the machine (and any CI) needs GitHub access to it.

XcodeGen:

```yaml
packages:
  WempeKit:
    url: https://github.com/jwempe30/wempe-kit.git
    exactVersion: 0.1.0
targets:
  MyApp:
    dependencies:
      - package: WempeKit
```

Then, once at the app root:

```swift
import WempeKit

WindowGroup { ContentView().kitAccent(.amber) }
```
