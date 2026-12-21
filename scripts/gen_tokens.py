"""Generate WempeKit Swift tokens and web CSS variables from design/tokens.json (JOE-536, JOE-537, JOE-538).

    python3 scripts/gen_tokens.py           # validate, then write every generated file
    python3 scripts/gen_tokens.py --check   # validate; exit 1 if a file is stale

The token file is the single source. The generator refuses to write when a
token breaks a house rule: hex format, the 4 pt spacing grid, the radius set,
spring names (bouncy only for celebrate), exits faster than entrances, and
every declared contrast pair in light and dark. The `web` section (JOE-537) holds
the Teller's own values (fonts, type scale, radii, category ramp, shadows, web
motion); it feeds the CSS and the Motion spring file only, never the Swift.
Standard library only.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
TOKENS = REPO / "design" / "tokens.json"
SWIFT_OUT = REPO / "Sources" / "WempeKit" / "Generated" / "Tokens.swift"
# Web consumers (the Teller) copy or import these two files.
CSS_OUT = REPO / "web" / "tokens.generated.css"
TS_OUT = REPO / "web" / "motion.generated.ts"

THEMES = ("light", "dark")
HEX = re.compile(r"^#[0-9a-f]{6}$")
SPACE_GRID = [4, 8, 12, 16, 24, 32, 48]
RADII = {"sm": 8, "md": 12, "lg": 16, "xl": 24}
SPRINGS = {"snappy", "smooth", "bouncy"}
MOTION_NAMES = ["press", "reveal", "dismiss", "confirm", "reorder", "celebrate"]
TYPE_STYLES = ["largeTitle", "title", "title2", "title3", "headline", "body",
               "callout", "subheadline", "footnote", "caption", "caption2"]
APPLE_SYSTEM = {"background", "secondaryBackground", "primary", "secondary", "separator"}
ACCENT_PARTS = ("fill", "on", "text", "solid", "onSolid")
EXIT_RATIO = 0.8  # dismiss must be at most 80% of reveal (exits ~25% faster)
PILL = 999
# Web (JOE-537): Teller section 5 timings. Springs use Motion's visualDuration.
WEB_COLOR = re.compile(r"^(#[0-9a-f]{6}|rgba\(\d{1,3}, \d{1,3}, \d{1,3}, (0|1|0?\.\d+)\))$")
WEB_REVEAL = (0.12, 0.16)        # drawer / sheet entry, design language section 5
WEB_SPRING = (0.08, 0.35)        # any web spring visualDuration (s)
WEB_BOUNCE_MAX = 0.15
WEB_CATEGORY_STEPS = 12


class TokenError(ValueError):
    """A token breaks a house rule."""


# ---------------------------------------------------------------- contrast

def _channel(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def luminance(hex_color: str) -> float:
    """WCAG 2 relative luminance of #rrggbb."""
    h = hex_color.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return 0.2126 * _channel(r) + 0.7152 * _channel(g) + 0.0722 * _channel(b)


def contrast(a: str, b: str) -> float:
    hi, lo = sorted((luminance(a), luminance(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


# ---------------------------------------------------------------- validate

def _pair(node: object, where: str) -> dict[str, str]:
    if not isinstance(node, dict) or set(THEMES) - set(node):
        raise TokenError(f"{where}: needs light and dark")
    for t in THEMES:
        v = node[t]
        if not isinstance(v, str) or not HEX.match(v):
            raise TokenError(f"{where}.{t}: {v!r} is not a lowercase #rrggbb hex")
    return {t: node[t] for t in THEMES}


def _lookup(tokens: dict, ref: str) -> dict[str, str]:
    node: object = tokens
    for part in ref.split("."):
        if not isinstance(node, dict) or part not in node:
            raise TokenError(f"contrast: unknown token {ref}")
        node = node[part]
    return _pair(node, ref)


def validate(tokens: dict) -> None:
    """Raise TokenError on the first broken rule."""
    for name, c in tokens["color"].items():
        _pair(c, f"color.{name}")
        if "css" in c and not re.match(r"^[a-z][a-z0-9-]*$", str(c["css"])):
            raise TokenError(f"color.{name}.css: {c['css']!r} is not a CSS custom property name")
        if c.get("apple") is not None and c["apple"] not in APPLE_SYSTEM:
            raise TokenError(f"color.{name}.apple: {c['apple']!r} is not one of {sorted(APPLE_SYSTEM)}")
    if not tokens["accent"]:
        raise TokenError("accent: at least one accent")
    for name, a in tokens["accent"].items():
        for part in ACCENT_PARTS:
            _pair(a.get(part), f"accent.{name}.{part}")
    for name in ("success", "warning", "danger"):
        s = tokens["status"].get(name)
        if s is None:
            raise TokenError(f"status.{name}: missing")
        for part in ("fg", "bg"):
            _pair(s.get(part), f"status.{name}.{part}")

    types = tokens["type"]
    if list(types) != TYPE_STYLES:
        raise TokenError(f"type: must be exactly the 11 Dynamic Type styles in order: {TYPE_STYLES}")
    for name, t in types.items():
        if not (0.5 <= float(t["rem"]) <= 4) or int(t["weight"]) % 100 or not (1 <= float(t["lineHeight"]) <= 2):
            raise TokenError(f"type.{name}: rem 0.5-4, weight in hundreds, lineHeight 1-2")

    space = tokens["space"]
    values = list(space.values())
    if values != SPACE_GRID or any(not isinstance(v, int) or v % 4 for v in values):
        raise TokenError(f"space: must be the 4 pt grid {SPACE_GRID}, got {values}")

    radius = dict(tokens["radius"])
    if radius.pop("pill", None) != "pill" or radius != RADII:
        raise TokenError(f"radius: must be {RADII} plus pill")

    motion = tokens["motion"]
    for name in MOTION_NAMES:
        m = motion.get(name)
        if m is None:
            raise TokenError(f"motion.{name}: missing")
        if m["spring"] not in SPRINGS:
            raise TokenError(f"motion.{name}.spring: {m['spring']!r} not in {sorted(SPRINGS)}")
        if m["spring"] == "bouncy" and name != "celebrate":
            raise TokenError(f"motion.{name}: bouncy is only for celebrate")
        if not (0.08 <= float(m["duration"]) <= 0.5):
            raise TokenError(f"motion.{name}.duration: 0.08-0.5 s")
        if not (0 <= float(m["bounce"]) <= 0.2):
            raise TokenError(f"motion.{name}.bounce: 0-0.2")
        if m["spring"] != "bouncy" and float(m["bounce"]) != 0:
            raise TokenError(f"motion.{name}: only celebrate bounces")
    if motion["celebrate"]["spring"] != "bouncy":
        raise TokenError("motion.celebrate: must be bouncy")
    if float(motion["dismiss"]["duration"]) > EXIT_RATIO * float(motion["reveal"]["duration"]) + 1e-9:
        raise TokenError("motion.dismiss: exits must be faster than entrances (<= 0.8 x reveal)")
    fade = motion.get("reducedMotionFade")
    if not isinstance(fade, (int, float)) or not (0.05 <= fade <= 0.3):
        raise TokenError("motion.reducedMotionFade: 0.05-0.3 s")

    for pair in tokens["contrast"]:
        fg, bg = _lookup(tokens, pair["fg"]), _lookup(tokens, pair["bg"])
        for t in THEMES:
            ratio = contrast(fg[t], bg[t])
            if ratio + 1e-9 < float(pair["min"]):
                raise TokenError(
                    f"contrast {pair['fg']} on {pair['bg']} ({t}): {ratio:.2f}:1 < {pair['min']}:1")
    if "web" in tokens:
        shared = {line.split(":", 1)[0].strip().lstrip("-")
                  for line in _css_colors({k: v for k, v in tokens.items() if k != "web"}, "light")}
        validate_web(tokens["web"], shared)


def _web_pair(node: object, where: str) -> dict[str, str]:
    if not isinstance(node, dict) or set(THEMES) - set(node):
        raise TokenError(f"{where}: needs light and dark")
    for t in THEMES:
        if not isinstance(node[t], str) or not WEB_COLOR.match(node[t]):
            raise TokenError(f"{where}.{t}: {node[t]!r} is not #rrggbb or rgba(r, g, b, a)")
    return {t: node[t] for t in THEMES}


def validate_web(web: dict, shared_css_names: set[str] = frozenset()) -> None:
    """The Teller's web-only tokens: same house rules, web timings."""
    reserved = set(shared_css_names)
    for name, c in web["color"].items():
        _web_pair(c, f"web.color.{name}")
        if not re.match(r"^[a-z][a-z0-9-]*$", str(c.get("css", ""))):
            raise TokenError(f"web.color.{name}.css: needs a CSS custom property name")
        if c["css"] in reserved or re.match(
                r"^((cat|cat-ink|shadow)-\d+|(space|radius|motion|text|font|fs|lh)-.+)$", c["css"]):
            raise TokenError(f"web.color.{name}.css: --{c['css']} is already a generated variable")
        reserved.add(c["css"])
    cats = web["category"]
    if len(cats) != WEB_CATEGORY_STEPS:
        raise TokenError(f"web.category: must have {WEB_CATEGORY_STEPS} steps")
    for i, c in enumerate(cats, start=1):
        bg, ink = _pair(c.get("bg"), f"web.category[{i}].bg"), _pair(c.get("ink"), f"web.category[{i}].ink")
        for t in THEMES:
            ratio = contrast(ink[t], bg[t])
            if ratio + 1e-9 < 4.5:
                raise TokenError(f"contrast web.category[{i}] ink on bg ({t}): {ratio:.2f}:1 < 4.5:1")
    for name, sh in web["shadow"].items():
        if not isinstance(sh, dict) or set(THEMES) - set(sh) or not all(isinstance(sh[t], str) for t in THEMES):
            raise TokenError(f"web.shadow.{name}: needs light and dark strings")
    if set(web["font"]) != {"display", "body", "mono"}:
        raise TokenError("web.font: needs display, body and mono")
    for name, rem in web["type"].items():
        if not (0.5 <= float(rem) <= 4):
            raise TokenError(f"web.type.{name}: rem 0.5-4")
    for name, em in web.get("typeRelative", {}).items():
        if not (0.5 <= float(em) <= 2):
            raise TokenError(f"web.typeRelative.{name}: em 0.5-2")
    for name, lh in web["lineHeight"].items():
        if not (1 <= float(lh) <= 2):
            raise TokenError(f"web.lineHeight.{name}: 1-2")
    radius = dict(web["radius"])
    if radius.pop("pill", None) != "pill" or any(not isinstance(v, int) or v <= 0 for v in radius.values()):
        raise TokenError("web.radius: positive px values plus pill")

    m = web["motion"]
    for name in MOTION_NAMES:
        t = m.get(name)
        if t is None:
            raise TokenError(f"web.motion.{name}: missing")
        if not (WEB_SPRING[0] <= float(t["duration"]) <= WEB_SPRING[1]):
            raise TokenError(f"web.motion.{name}.duration: {WEB_SPRING[0]}-{WEB_SPRING[1]} s")
        if not (0 <= float(t["bounce"]) <= WEB_BOUNCE_MAX):
            raise TokenError(f"web.motion.{name}.bounce: 0-{WEB_BOUNCE_MAX}")
        if name != "celebrate" and float(t["bounce"]) != 0:
            raise TokenError(f"web.motion.{name}: only celebrate bounces")
    if not (WEB_REVEAL[0] <= float(m["reveal"]["duration"]) <= WEB_REVEAL[1]):
        raise TokenError(f"web.motion.reveal: the Teller reveals in {WEB_REVEAL[0]}-{WEB_REVEAL[1]} s")
    for leave in ("dismiss", "confirm"):  # both take things off screen
        if float(m[leave]["duration"]) > EXIT_RATIO * float(m["reveal"]["duration"]) + 1e-9:
            raise TokenError(f"web.motion.{leave}: exits must be faster than entrances (<= 0.8 x reveal)")
    if not (0.05 <= float(m["hover"]) <= 0.1):
        raise TokenError("web.motion.hover: 0.05-0.1 s")
    for name, v in m["loop"].items():
        if not (0.5 <= float(v) <= 3):
            raise TokenError(f"web.motion.loop.{name}: 0.5-3 s")


# ---------------------------------------------------------------- render

def _kebab(name: str) -> str:
    return re.sub(r"(?<!^)(?=[A-Z0-9])", "-", name).lower()


def _hex_int(h: str) -> str:
    return "0x" + h.lstrip("#").upper()


def _num(v: float) -> str:
    s = f"{float(v):.4f}".rstrip("0").rstrip(".")
    return s if s else "0"


HEADER = "Generated by scripts/gen_tokens.py from design/tokens.json (wempe-kit). Do not edit."


def render_swift(tokens: dict) -> str:
    out = [f"// {HEADER}", "// Raw token values. Screens use the Kit API (Kit.Colors, Kit.font, Kit.Motion), not these.",
           "", "import CoreGraphics", "", "extension Kit {"]

    out += ["    /// Spacing on the 4 pt grid.", "    public enum Space {"]
    for name, v in tokens["space"].items():
        out.append(f"        public static let {name}: CGFloat = {v}")
    out += ["    }", ""]

    out += ["    /// Corner radii. Use Capsule() for pill shapes; pill is for places that need a number.",
            "    public enum Radius {"]
    for name, v in tokens["radius"].items():
        out.append(f"        public static let {name}: CGFloat = {PILL if v == 'pill' else v}")
    out += ["    }", ""]

    out += ["    /// Raw color tokens (light / dark hex). Kit.Colors turns them into SwiftUI colors.",
            "    public enum Tokens {"]
    for name, c in tokens["color"].items():
        sys_ = f".{c['apple']}" if c.get("apple") else "nil"
        out.append(f"        public static let {name} = ColorToken(name: \"{name}\", "
                   f"light: {_hex_int(c['light'])}, dark: {_hex_int(c['dark'])}, system: {sys_})")
    for aname, a in tokens["accent"].items():
        for part in ACCENT_PARTS:
            ident = f"accent{aname[0].upper()}{aname[1:]}{part[0].upper()}{part[1:]}"
            out.append(f"        public static let {ident} = ColorToken(name: \"{ident}\", "
                       f"light: {_hex_int(a[part]['light'])}, dark: {_hex_int(a[part]['dark'])}, system: nil)")
    for sname, s in tokens["status"].items():
        for part in ("fg", "bg"):
            ident = f"{sname}{part[0].upper()}{part[1:]}"
            out.append(f"        public static let {ident} = ColorToken(name: \"{ident}\", "
                       f"light: {_hex_int(s[part]['light'])}, dark: {_hex_int(s[part]['dark'])}, system: nil)")
    out += ["    }", ""]

    out += ["    /// Accents by app: teal for the Ledger apps, amber for AidenBrew, indigo for Link Deck.",
            "    public enum AccentName: String, CaseIterable, Sendable {"]
    for aname in tokens["accent"]:
        out.append(f"        case {aname}")
    out += ["    }", ""]

    out += ["    /// Dynamic Type styles with their web sizes (rem) for reference.",
            "    public static let textStyles: [TextStyleToken] = ["]
    for name, t in tokens["type"].items():
        out.append(f"        TextStyleToken(name: \"{name}\", rem: {_num(t['rem'])}, "
                   f"weight: {int(t['weight'])}, lineHeight: {_num(t['lineHeight'])}),")
    out += ["    ]", ""]

    m = tokens["motion"]
    out += ["    /// Motion token values: native spring kind, duration (s) and bounce.",
            "    public static let motionSpecs: [Motion: MotionSpec] = ["]
    for name in MOTION_NAMES:
        t = m[name]
        out.append(f"        .{name}: MotionSpec(spring: .{t['spring']}, duration: {_num(t['duration'])}, "
                   f"bounce: {_num(t['bounce'])}),")
    out += ["    ]", "",
            "    /// Under Reduce Motion every token becomes an opacity fade of this length (s).",
            f"    public static let reducedMotionFade: Double = {_num(m['reducedMotionFade'])}",
            "}", ""]

    # Accent lookup: generated so a new accent never needs a hand edit in Kit.swift.
    out += ["extension Kit.Accent {", "    public static func named(_ name: Kit.AccentName) -> Kit.Accent {",
            "        switch name {"]
    for aname in tokens["accent"]:
        cap = f"{aname[0].upper()}{aname[1:]}"
        args = ", ".join(f"{part}: Kit.Tokens.accent{cap}{part[0].upper()}{part[1:]}.hexColor" for part in ACCENT_PARTS)
        out.append(f"        case .{aname}: Kit.Accent({args})")
    out += ["        }", "    }", ""]
    for aname in tokens["accent"]:
        out.append(f"    public static var {aname}: Kit.Accent {{ named(.{aname}) }}")
    out += ["}", ""]
    return "\n".join(out)


def _css_colors(tokens: dict, theme: str) -> list[str]:
    lines = []
    for name, c in tokens["color"].items():
        lines.append(f"  --{c.get('css') or _kebab(name)}: {c[theme]};")
    for aname, a in tokens["accent"].items():
        lines.append(f"  --accent-{aname}: {a['fill'][theme]};")
        lines.append(f"  --accent-{aname}-contrast: {a['on'][theme]};")
        lines.append(f"  --accent-{aname}-text: {a['text'][theme]};")
        lines.append(f"  --accent-{aname}-solid: {a['solid'][theme]};")
        lines.append(f"  --accent-{aname}-on-solid: {a['onSolid'][theme]};")
    first = next(iter(tokens["accent"]))
    lines += [f"  --accent: var(--accent-{first});",
              f"  --accent-contrast: var(--accent-{first}-contrast);",
              f"  --accent-text: var(--accent-{first}-text);"]
    for sname, s in tokens["status"].items():
        lines.append(f"  --{sname}: {s['fg'][theme]};")
        lines.append(f"  --{sname}-bg: {s['bg'][theme]};")
    web = tokens.get("web")
    if web:
        for c in web["color"].values():
            lines.append(f"  --{c['css']}: {c[theme]};")
        for i, c in enumerate(web["category"], start=1):
            lines.append(f"  --cat-{i}: {c['bg'][theme]};")
            lines.append(f"  --cat-ink-{i}: {c['ink'][theme]};")
        for name, sh in web["shadow"].items():
            lines.append(f"  --shadow-{name}: {sh[theme]};")
    lines.append(f"  color-scheme: {theme};")
    return lines


def render_css(tokens: dict) -> str:
    web = tokens.get("web")
    out = [f"/* {HEADER}", " * Imported first by main.tsx; tokens.css maps the Teller names onto it.",
           " * Theme resolution: :root light, OS dark unless data-theme is set, explicit [data-theme] wins. */",
           "", ":root {"]
    out += _css_colors(tokens, "light")
    out += ["", "  /* type: the 11 Dynamic Type styles; rem scales with browser text size */",
            '  --font-system: system-ui, -apple-system, "SF Pro Text", sans-serif;']
    for name, t in tokens["type"].items():
        k = _kebab(name)
        out += [f"  --text-{k}-size: {_num(t['rem'])}rem;",
                f"  --text-{k}-weight: {int(t['weight'])};",
                f"  --text-{k}-line-height: {_num(t['lineHeight'])};"]
    if web:
        out += ["", "  /* web type (the Teller): Charter display, Avenir body, mono figures */"]
        for name, stack in web["font"].items():
            out.append(f"  --font-{name}: {stack};")
        for name, rem in web["type"].items():
            out.append(f"  --fs-{name}: {_num(rem)}rem;")
        for name, lh in web["lineHeight"].items():
            out.append(f"  --lh-{name}: {_num(lh)};")
        for name, em in web.get("typeRelative", {}).items():
            out.append(f"  --fs-{name}: {_num(em)}em;")
    out += ["", "  /* spacing: 4 pt grid (rem on the web, so it scales with browser text size) */"]
    for i, v in enumerate(tokens["space"].values(), start=1):
        out.append(f"  --space-{i}: {_num(v / 16) if web else v}{'rem' if web else 'px'};")
    out += ["", "  /* radius" + (" (web values; Apple uses the shared set)" if web else "") + " */"]
    radius = dict(tokens["radius"])
    if web:
        radius.update(web["radius"])
    for name, v in radius.items():
        out.append(f"  --radius-{name}: {PILL if v == 'pill' else v}px;")
    out += ["", "  /* motion: spring visual duration and bounce (Motion: type 'spring', visualDuration, bounce)."]
    m = web["motion"] if web else tokens["motion"]
    if web:
        out += ["     Web timings (Teller section 5); Reduce Motion = instant. Springs for JS live in motion.generated.ts. */"]
    else:
        out[-1] += " */"
    for name in MOTION_NAMES:
        out += [f"  --motion-{name}-duration: {round(float(m[name]['duration']) * 1000)}ms;",
                f"  --motion-{name}-bounce: {_num(m[name]['bounce'])};"]
    if web:
        out.append(f"  --motion-hover: {round(float(m['hover']) * 1000)}ms;")
        for name, v in m["loop"].items():
            out.append(f"  --motion-loop-{name}: {_num(v)}s;")
    else:
        out.append(f"  --motion-reduced-fade: {round(float(m['reducedMotionFade']) * 1000)}ms;")
    out += ["}", "",
            "@media (prefers-color-scheme: dark) {", "  :root:not([data-theme]) {"]
    out += ["  " + line for line in _css_colors(tokens, "dark")]
    out += ["  }", "}", "", '[data-theme="dark"] {']
    out += _css_colors(tokens, "dark")
    out += ["}", "", '[data-theme="light"] {']
    out += _css_colors(tokens, "light")
    out += ["}", ""]
    return "\n".join(out)


def render_ts(tokens: dict) -> str:
    m = tokens["web"]["motion"]
    out = [f"// {HEADER}",
           "// Web motion tokens for Motion (motion.dev): springs with visualDuration (s) and bounce.",
           "// Use them through theme/motion.tsx (useMotionToken), which makes them instant under Reduce Motion.",
           "",
           "export type MotionTokenName = " + " | ".join(f'"{n}"' for n in MOTION_NAMES) + ";",
           "",
           "export interface SpringToken {",
           "  readonly visualDuration: number;",
           "  readonly bounce: number;",
           "}",
           "",
           "export const MOTION_TOKENS: Readonly<Record<MotionTokenName, SpringToken>> = {"]
    for name in MOTION_NAMES:
        out.append(f"  {name}: {{ visualDuration: {_num(m[name]['duration'])}, bounce: {_num(m[name]['bounce'])} }},")
    out += ["};", ""]
    return "\n".join(out)


def load(path: Path = TOKENS) -> dict:
    return json.loads(path.read_text())


def outputs(tokens: dict) -> dict[Path, str]:
    validate(tokens)
    files = {SWIFT_OUT: render_swift(tokens), CSS_OUT: render_css(tokens)}
    if "web" in tokens:
        files[TS_OUT] = render_ts(tokens)
    return files


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="exit 1 if a generated file is stale")
    ap.add_argument("--tokens", type=Path, default=TOKENS)
    args = ap.parse_args(argv)
    try:
        files = outputs(load(args.tokens))
    except TokenError as e:
        print(f"tokens: {e}", file=sys.stderr)
        return 2
    stale = [p for p, text in files.items() if not p.exists() or p.read_text() != text]
    if args.check:
        for p in stale:
            print(f"stale: {p.relative_to(REPO)} (run: python3 scripts/gen_tokens.py)", file=sys.stderr)
        if not stale:
            print("tokens: generated files are current")
        return 1 if stale else 0
    for p, text in files.items():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)
        print(f"wrote {p.relative_to(REPO)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
