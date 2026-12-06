# Handoff — match load uses the boot bar — 2026-12-06

## Goal
The stock boot loading bar (`Main.preloader`) covers the engine match `loadingMask`, then leaves when that mask leaves.

## Done
- `CssEditorMod.onMatchMaskFrame` watches `Main.Root`. A centered `loadingMask` is hidden and the saved boot bar is shown. Log: `[css_editor] match load show via=mask`.
- `Build\data\ssf2mm\menu_editor.swf` is 82770 bytes. The roster no longer shows that bar.

## Not Done / Next
- Start one match and confirm `match load show via=mask` then `match load hide got=` in `Build\expansions\state\game.log`.

## How to Verify
- Fully quit, start `Build\SSF2.exe`, start a versus match. The boot bar should be the load screen. The log line is `via=mask`.
