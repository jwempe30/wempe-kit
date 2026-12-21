"""Design token generator (JOE-536, JOE-537, JOE-538): design/tokens.json -> WempeKit Swift + web CSS + web motion."""

from __future__ import annotations

import copy
import importlib.util
import re
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("gen_tokens", REPO / "scripts" / "gen_tokens.py")
gen = importlib.util.module_from_spec(_spec)
sys.modules["gen_tokens"] = gen
_spec.loader.exec_module(gen)


@pytest.fixture
def tokens() -> dict:
    return copy.deepcopy(gen.load())


def test_committed_files_are_current():
    """The generated Swift, CSS and motion TS in the repo match design/tokens.json."""
    assert gen.main(["--check"]) == 0


def test_check_reports_stale_file(tmp_path, monkeypatch, tokens):
    monkeypatch.setattr(gen, "SWIFT_OUT", tmp_path / "Tokens.swift")
    monkeypatch.setattr(gen, "CSS_OUT", tmp_path / "tokens.css")
    monkeypatch.setattr(gen, "TS_OUT", tmp_path / "motion.generated.ts")
    monkeypatch.setattr(gen, "REPO", tmp_path)
    assert gen.main(["--check"]) == 1          # missing files are stale
    assert gen.main([]) == 0                   # write
    assert gen.main(["--check"]) == 0
    (tmp_path / "tokens.css").write_text("/* hand edit */")
    assert gen.main(["--check"]) == 1
    gen.main([])
    (tmp_path / "motion.generated.ts").write_text("// hand edit")
    assert gen.main(["--check"]) == 1


def test_output_is_deterministic(tokens):
    a = gen.outputs(tokens)
    b = gen.outputs(copy.deepcopy(tokens))
    assert a == b


def test_contrast_matches_wcag_reference_values():
    assert gen.contrast("#000000", "#ffffff") == pytest.approx(21.0)
    assert gen.contrast("#ffffff", "#ffffff") == pytest.approx(1.0)
    # The web's old warning color fails body text on white (why tokens.json darkens it).
    assert gen.contrast("#a9761c", "#ffffff") == pytest.approx(3.97, abs=0.01)
    assert gen.contrast("#0f6b5c", "#ffffff") == pytest.approx(6.41, abs=0.01)


def test_every_declared_pair_passes_in_both_themes(tokens):
    for pair in tokens["contrast"]:
        fg, bg = gen._lookup(tokens, pair["fg"]), gen._lookup(tokens, pair["bg"])
        for theme in ("light", "dark"):
            assert gen.contrast(fg[theme], bg[theme]) >= pair["min"], (pair, theme)


@pytest.mark.parametrize("mutate, message", [
    (lambda t: t["color"]["text"].__setitem__("light", "#12345"), "not a lowercase"),
    (lambda t: t["color"]["text"].__setitem__("dark", "#ABCDEF"), "not a lowercase"),
    (lambda t: t["color"]["text"].pop("dark"), "needs light and dark"),
    (lambda t: t["color"]["textMuted"].__setitem__("light", "#a0a0a0"), "contrast color.textMuted"),
    (lambda t: t["status"]["warning"]["fg"].__setitem__("light", "#a9761c"), "contrast status.warning.fg"),
    (lambda t: t["accent"]["teal"]["on"].__setitem__("dark", "#ffffff"), "contrast accent.teal.on"),
    (lambda t: t["accent"]["teal"]["fill"].__setitem__("dark", "#17806f"), "contrast accent.teal"),
    (lambda t: t["accent"]["teal"]["solid"].__setitem__("dark", "#2e9d8a"), "contrast accent.teal.onSolid"),
    (lambda t: t["accent"]["teal"].pop("solid"), "accent.teal.solid"),
    (lambda t: t["space"].__setitem__("s", 10), "4 pt grid"),
    (lambda t: t["radius"].__setitem__("md", 10), "radius"),
    (lambda t: t["motion"]["press"].__setitem__("spring", "bouncy"), "only for celebrate"),
    (lambda t: t["motion"]["press"].__setitem__("spring", "linear"), "not in"),
    (lambda t: t["motion"]["reveal"].__setitem__("bounce", 0.1), "only celebrate bounces"),
    (lambda t: t["motion"]["dismiss"].__setitem__("duration", 0.30), "exits must be faster"),
    (lambda t: t["motion"].pop("reorder"), "motion.reorder: missing"),
    (lambda t: t["type"].pop("caption2"), "11 Dynamic Type styles"),
    (lambda t: t["color"]["surface"].__setitem__("apple", "systemPink"), "apple"),
    (lambda t: t["contrast"].append({"fg": "color.nope", "bg": "color.surface", "min": 3}), "unknown token"),
    # web (JOE-537)
    (lambda t: t["web"]["motion"]["reveal"].__setitem__("duration", 0.30), "Teller reveals in"),
    (lambda t: t["web"]["motion"]["dismiss"].__setitem__("duration", 0.16), "web.motion.dismiss: exits"),
    (lambda t: t["web"]["motion"]["reorder"].__setitem__("bounce", 0.1), "only celebrate bounces"),
    (lambda t: t["web"]["motion"]["celebrate"].__setitem__("bounce", 0.3), "web.motion.celebrate.bounce"),
    (lambda t: t["web"]["motion"]["celebrate"].__setitem__("duration", 0.5), "web.motion.celebrate.duration"),
    (lambda t: t["web"]["motion"].pop("press"), "web.motion.press: missing"),
    (lambda t: t["web"]["category"][0]["ink"].__setitem__("light", "#c0c0c0"), "contrast web.category[1]"),
    (lambda t: t["web"]["category"].pop(), "12 steps"),
    (lambda t: t["web"]["color"]["scrim"].__setitem__("dark", "black"), "rgba"),
    (lambda t: t["web"]["font"].pop("mono"), "display, body and mono"),
    (lambda t: t["web"]["color"]["accentSoft"].__setitem__("css", "text"), "already a generated variable"),
    (lambda t: t["web"]["color"]["scrim"].__setitem__("css", "cat-3"), "already a generated variable"),
    (lambda t: t["web"]["color"]["scrim"].__setitem__("css", "motion-hover"), "already a generated variable"),
    (lambda t: t["web"]["motion"]["confirm"].__setitem__("duration", 0.16), "web.motion.confirm: exits"),
])
def test_validation_rejects_broken_rules(tokens, mutate, message):
    mutate(tokens)
    with pytest.raises(gen.TokenError, match=re.escape(message)):
        gen.validate(tokens)


def test_main_refuses_to_write_invalid_tokens(tmp_path, monkeypatch, tokens, capsys):
    tokens["space"]["xs"] = 9
    bad = tmp_path / "tokens.json"
    bad.write_text(__import__("json").dumps(tokens))
    monkeypatch.setattr(gen, "SWIFT_OUT", tmp_path / "Tokens.swift")
    monkeypatch.setattr(gen, "CSS_OUT", tmp_path / "tokens.css")
    assert gen.main(["--tokens", str(bad)]) == 2
    assert not (tmp_path / "Tokens.swift").exists()
    assert "4 pt grid" in capsys.readouterr().err


def test_css_has_every_token_in_light_and_dark(tokens):
    css = gen.render_css(tokens)
    root, rest = css.split("@media (prefers-color-scheme: dark)")
    dark_media, rest = rest.split('[data-theme="dark"]')
    dark_explicit, light_explicit = rest.split('[data-theme="light"]')
    colors = ["--bg", "--surface", "--text", "--text-muted", "--separator", "--accent", "--accent-contrast",
              "--accent-text", "--success", "--success-bg", "--warning", "--warning-bg", "--danger", "--danger-bg"]
    for block in (root, dark_media, dark_explicit, light_explicit):
        for var in colors:
            assert f"  {var}:" in block, var
    assert "--surface: #171e21;" in dark_explicit and "--surface: #ffffff;" in light_explicit
    # Web values (JOE-537): rem spacing, the Teller's radii and web motion timings.
    for i, rem in enumerate(["0.25", "0.5", "0.75", "1", "1.5", "2", "3"], start=1):
        assert f"--space-{i}: {rem}rem;" in root
    for name, px in [("sm", 6), ("md", 10), ("lg", 16), ("xl", 24), ("pill", 999)]:
        assert f"--radius-{name}: {px}px;" in root
    for name in gen.MOTION_NAMES:
        assert f"--motion-{name}-duration:" in root and f"--motion-{name}-bounce:" in root
    assert "--motion-reveal-duration: 160ms;" in root and "--motion-dismiss-duration: 120ms;" in root
    assert "--motion-confirm-duration: 120ms;" in root
    assert "--motion-hover: 80ms;" in root
    for style in gen.TYPE_STYLES:
        assert f"--text-{gen._kebab(style)}-size:" in root
    assert "--text-large-title-size: 2.125rem;" in root


def test_css_without_web_section_keeps_the_apple_values(tokens):
    """The shared values still render on their own (iOS-only consumers, older files)."""
    tokens.pop("web")
    root = gen.render_css(tokens).split("@media (prefers-color-scheme: dark)")[0]
    assert "--space-1: 4px;" in root and "--radius-sm: 8px;" in root
    assert "--motion-dismiss-duration: 220ms;" in root
    assert gen.TS_OUT not in gen.outputs(tokens)


def test_web_palette_type_and_motion_in_css(tokens):
    css = gen.render_css(tokens)
    root, rest = css.split("@media (prefers-color-scheme: dark)")
    dark_explicit = rest.split('[data-theme="dark"]')[1].split('[data-theme="light"]')[0]
    for var in ["--accent-bg", "--card-strata", "--scrim", "--cat-1", "--cat-ink-12", "--shadow-3"]:
        assert f"  {var}:" in root and f"  {var}:" in dark_explicit, var
    assert "--card-strata: rgba(255, 255, 255, 0.04);" in dark_explicit
    assert '--font-display: Charter, Georgia, "Times New Roman", serif;' in root
    assert "--fs-body: 0.9375rem;" in root and "--fs-caret: 0.7em;" in root


def test_web_motion_ts_matches_tokens(tokens):
    ts = gen.render_ts(tokens)
    m = tokens["web"]["motion"]
    for name in gen.MOTION_NAMES:
        assert (f"  {name}: {{ visualDuration: {gen._num(m[name]['duration'])}, "
                f"bounce: {gen._num(m[name]['bounce'])} }}," in ts)


def test_swift_ignores_the_web_section(tokens):
    with_web = gen.render_swift(tokens)
    tokens.pop("web")
    assert gen.render_swift(tokens) == with_web


def test_swift_has_every_token(tokens):
    swift = gen.render_swift(tokens)
    for name, v in tokens["space"].items():
        assert f"public static let {name}: CGFloat = {v}" in swift
    assert "public static let pill: CGFloat = 999" in swift
    assert 'ColorToken(name: "background", light: 0xF7F8F6, dark: 0x101517, system: .background)' in swift
    assert 'ColorToken(name: "accentTealFill", light: 0x0F6B5C, dark: 0x2E9D8A, system: nil)' in swift
    assert 'ColorToken(name: "accentTealSolid", light: 0x0F6B5C, dark: 0x17806F, system: nil)' in swift
    assert "case teal" in swift
    for name in gen.MOTION_NAMES:
        assert f".{name}: MotionSpec(spring: ." in swift
    assert ".celebrate: MotionSpec(spring: .bouncy, duration: 0.35, bounce: 0.15)" in swift
    assert ".press: MotionSpec(spring: .snappy, duration: 0.12, bounce: 0)" in swift
    assert swift.count("TextStyleToken(name:") == 11
    assert swift.startswith("// Generated by scripts/gen_tokens.py")


def test_colors_keep_the_teller_palette(tokens):
    """The shared tokens carry the Teller's paper/ink/teal (JOE-537: keep the look)."""
    c, a = tokens["color"], tokens["accent"]["teal"]
    assert (c["background"]["light"], c["text"]["light"], a["fill"]["light"]) == ("#f7f8f6", "#1c2b33", "#0f6b5c")
    assert (c["background"]["dark"], c["surface"]["dark"], a["on"]["dark"]) == ("#101517", "#171e21", "#061512")
    # The web's own light good/warn fail 4.5:1 on their chips, so the token values win.
    assert gen.contrast("#2e7d4f", tokens["status"]["success"]["bg"]["light"]) < 4.5
    assert gen.contrast("#a9761c", "#ffffff") < 4.5


# Guardrail (AGENTS.md "Design tokens and WempeKit"): app screens use Kit tokens only.
FORBIDDEN_IN_VIEWS = [
    (re.compile(r"#[0-9a-fA-F]{6}\b"), "hex color"),
    (re.compile(r"Color\(\s*(red|hue):"), "color literal"),
    (re.compile(r"\.system\(\s*size\s*:"), "point font size"),
    (re.compile(r"(?<!Accent)\.(red|green|orange|yellow|blue|pink|purple|mint|cyan|indigo|teal|brown|gray)\b"), "color literal"),
    (re.compile(r"\.(snappy|smooth|bouncy|spring|easeIn|easeOut|easeInOut|linear|interactiveSpring)\b"),
     "animation timing"),
    (re.compile(r"\.padding\([^)]*\b[1-9]|spacing:\s*[1-9]"), "spacing number"),
    (re.compile(r"Kit\.Space\.\w+\s*/"), "off-grid spacing arithmetic"),
    (re.compile(r"cornerRadius[:(]\s*[1-9]"), "radius number"),
    (re.compile(r"UI(Impact|Notification|Selection)FeedbackGenerator"), "UIKit haptics"),
]


@pytest.mark.parametrize("line", [
    "    .foregroundColor(.brown)",
    '    Text("x").font(.system(size: 56, weight: .bold))',
    "    .padding(.horizontal, 24)",
    "    VStack(spacing: 12) {",
    "    .cornerRadius(16)",
    "    .background(Color.orange.opacity(0.1))",
    "    withAnimation(.spring(duration: 0.3)) {",
    "    let c = Color(red: 0.2, green: 0.3, blue: 0.4)",
])
def test_view_guardrail_catches_literals(line):
    """Apps copy FORBIDDEN_IN_VIEWS into their own view scan (AidenBrew: ViewGuardrailTests)."""
    assert any(p.search(line) for p, _ in FORBIDDEN_IN_VIEWS), line


@pytest.mark.parametrize("line", [
    "    .foregroundStyle(Kit.Colors.textMuted)",
    "    .font(Kit.font(.title2, weight: .semibold))",
    "    VStack(spacing: Kit.Space.s) {",
    "    .padding(Kit.Space.m)",
    "    .tint(Kit.Accent.amber.fill)",
    "    .kitAnimation(.reveal, value: x)",
])
def test_view_guardrail_allows_tokens(line):
    assert not any(p.search(line) for p, _ in FORBIDDEN_IN_VIEWS), line


# Guardrail patterns (JOE-537): web screens use the CSS token variables only. The Teller runs the scan.
FORBIDDEN_IN_WEB = [
    (re.compile(r"(?<![\w/&?=}])#(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3,4})\b(?![-\w])"), "hex color"),
    (re.compile(r"\brgba?\(|\bhsla?\("), "color function"),
    (re.compile(r"font-size:\s*[0-9.]+(px|rem|em|pt)\b|fontSize[=:]\s*\{?\s*[\"']?\s*\.?[0-9]"), "font size"),
    (re.compile(r"(transition|animation)[^;{]*\b[0-9.]+m?s\b"), "timing"),
    (re.compile(r"(duration|visualDuration|bounce|stiffness|damping)\s*:\s*[0-9.]"), "motion timing"),
    (re.compile(r"\b(ease(In|Out|InOut)?|linear)\s*\("), "easing"),
]


@pytest.mark.parametrize("line", [
    "  color: #1c2b33;",
    "  color: #1c2b33cc;",
    "  border-color: #abc;",
    '              fontSize="12px"',
    '              fontSize=".8rem"',
    "  style={{ fontSize: '0.8rem' }}",
    "  background: rgba(0, 0, 0, 0.35);",
    "  font-size: 12px;",
    "              fontSize={11}",
    "  transition: transform 80ms ease-out;",
    "  animation: pulse 1.2s ease-in-out infinite;",
    "  transition={{ duration: 0.2 }}",
    '  transition={{ type: "spring", bounce: 0.3 }}',
])
def test_web_guardrail_catches_literals(line):
    assert any(p.search(line) for p, _ in FORBIDDEN_IN_WEB), line


@pytest.mark.parametrize("line", [
    "  color: var(--ink);",
    "  font-size: var(--fs-small);",
    "  transition: transform var(--motion-hover) ease-out;",
    '  <a href="/accounts#holdings">',
    '  <a href="/accounts#abc">',
    "  navigate(`/transactions?id=${id}#add`);",
    "  const total = sumMoney(items);",
])
def test_web_guardrail_allows_tokens(line):
    assert not any(p.search(line) for p, _ in FORBIDDEN_IN_WEB), line


def test_amber_accent_for_aidenbrew(tokens):
    """JOE-538: AidenBrew's warm amber passes the same contrast rules as teal, in light and dark."""
    a = tokens["accent"]["amber"]
    assert (a["fill"]["light"], a["fill"]["dark"]) == ("#9a5b13", "#e0a050")
    for part in ("fill", "text"):
        for theme, bg in (("light", "#ffffff"), ("dark", "#171e21")):
            assert gen.contrast(a[part][theme], bg) >= 4.5
    declared = {(p["fg"], p["bg"]) for p in tokens["contrast"]}
    for part, bg in [("on", "accent.amber.fill"), ("fill", "color.background"), ("text", "color.surface"),
                     ("onSolid", "accent.amber.solid"), ("solid", "color.background")]:
        assert (f"accent.amber.{part}", bg) in declared


def test_indigo_accent_for_link_deck(tokens):
    """JOE-551: Link Deck's indigo, with all eight of teal's contrast pairs, in light and dark."""
    a = tokens["accent"]["indigo"]
    assert (a["fill"]["light"], a["fill"]["dark"]) == ("#4b47c9", "#7976f0")
    assert (a["on"]["light"], a["on"]["dark"]) == ("#ffffff", "#0b0a2a")
    assert (a["text"]["light"], a["text"]["dark"]) == ("#4b47c9", "#a3a1ff")
    assert (a["solid"]["light"], a["solid"]["dark"]) == ("#4b47c9", "#5955ed")
    assert (a["onSolid"]["light"], a["onSolid"]["dark"]) == ("#ffffff", "#ffffff")
    for part in ("fill", "text"):
        for theme in ("light", "dark"):
            for ground in ("background", "surface"):
                assert gen.contrast(a[part][theme], tokens["color"][ground][theme]) >= 4.5
    declared = {(p["fg"], p["bg"], p["min"]) for p in tokens["contrast"]}
    expected_indigo_pairs = {(fg.replace("teal", "indigo"), bg.replace("teal", "indigo"), m)
                             for fg, bg, m in declared if fg.startswith("accent.teal.")}
    assert len(expected_indigo_pairs) == 8 and expected_indigo_pairs <= declared


def test_indigo_rejects_the_old_dark_fill(tokens):
    """The app's old dark fill #7471f0 is 4.31:1 on surface: the generator refuses it."""
    tokens["accent"]["indigo"]["fill"]["dark"] = "#7471f0"
    with pytest.raises(gen.TokenError, match=re.escape("contrast accent.indigo.fill")):
        gen.validate(tokens)


def test_swift_generates_the_accent_lookup(tokens):
    swift = gen.render_swift(tokens)
    assert "case amber" in swift and "case teal" in swift
    assert "case .amber: Kit.Accent(fill: Kit.Tokens.accentAmberFill.hexColor" in swift
    assert "public static var amber: Kit.Accent { named(.amber) }" in swift
    assert "public static var indigo: Kit.Accent { named(.indigo) }" in swift
    assert 'ColorToken(name: "accentAmberOn", light: 0xFFFFFF, dark: 0x1A0F04, system: nil)' in swift


def test_teal_stays_the_default_web_accent(tokens):
    """Adding amber must not change the Teller: --accent still points at teal."""
    root = gen.render_css(tokens).split("@media")[0]
    assert "--accent: var(--accent-teal);" in root
    assert "--accent-amber: #9a5b13;" in root


@pytest.mark.parametrize("mutate, message", [
    (lambda t: t["accent"]["amber"]["on"].__setitem__("dark", "#ffffff"), "contrast accent.amber.on"),
    (lambda t: t["accent"]["amber"]["fill"].__setitem__("light", "#c88a3a"), "contrast accent.amber"),
])
def test_amber_rejects_low_contrast(tokens, mutate, message):
    mutate(tokens)
    with pytest.raises(gen.TokenError, match=re.escape(message)):
        gen.validate(tokens)

