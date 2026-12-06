# Handoff — Mod Menu joins the Options ring — 2026-12-06

## Goal
The Mod Menu button is on the Options pad. `OptionsPad` is defined in `mod_menu.swf`.

## Done
- `ModMenuMod` imports `_shared.OptionsPad`. Options log: `join name=mod_menu ok=1` then `my_jukebox` with ring ending `mod_menu,my_jukebox`. No `#1065` after that boot.
- `Build\data\ssf2mm\mod_menu.swf` is 14253 bytes. Fixtures OK.

## Not Done / Next
- None for this button.

## How to Verify
- Open Options. Log has `[options_pad] join name=mod_menu ok=1` and no `Variable OptionsPad is not defined`.


## Goal
The first Character Select roster shows `loadingMask` until the icons fill, then removes it. Later opens do not.

## Done
- `CssEditorMod.showRosterLoad` adds a full-screen black fill, then `loadingMask`, on the first roster show when `CharMCHash` is under the saved count. Both leave at hash 120. `m_rosterLoadUsed` blocks a later show.
- Boot bar `Main.preloader` is not used. The mask is not tied to match start.
- `Build\data\ssf2mm\menu_editor.swf` is 82086 bytes.
- Boot log: `roster load show via=loadingMask+fill hash=49 need=120` then `roster load hide hash=120 need=120`.

## Not Done / Next
- A second Character Select open was not in that log. The process was closed after the first hide.

## How to Verify
- Open Versus once: the match loading mask, then the roster. Open it again: no mask. Log has one `roster load show via=loadingMask`.
