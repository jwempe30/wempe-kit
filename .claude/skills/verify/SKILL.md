---
name: verify
description: "Check a change to wempe-kit by running its check script and trying to break the change. Use before shipping any change to tokens or components, but not for docs or tests alone."
user-invocable: true
---

# Verify wempe-kit

There is no app to run here: this is a package. A pass means that the tokens are valid, the tests
pass and the kit compiles. It does not show how anything looks.

1. Build and test: `scripts/check.sh`. Run Xcode builds one at a time. Never add `--tag` for a
   check: that publishes a release. Proof: `all checks passed`.

2. Try to break the change.
   - Tokens: put a bad value in `design/tokens.json` (a spacing off the 4 pt grid, a text color with
     too little contrast, `bouncy` outside celebrate) and run `python3 -I scripts/gen_tokens.py`. It
     must refuse. Undo only that edit, then run `python3 -I scripts/gen_tokens.py --check`.
   - Components: add a test in `Tests/WempeKitTests` for the odd case: empty text, very long text, a
     progress count below 0 or above the total, Reduce Motion on.

3. Say what you ran and what it showed. If it did not build, give the error. Report a skipped or
   blocked check as "not run", never as a pass. Stop only the processes you started.

## Cannot be checked here

- How a component looks, moves or feels (haptics): open `WempeKitCatalog` in an Xcode preview, or
  check it in an app that uses the kit.
- tvOS and macOS behavior: the script only builds for them.
