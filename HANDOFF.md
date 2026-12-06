# Handoff — first CSS uses the match loading mask — 2026-12-06

## Goal
The first Character Select roster shows `loadingMask` until the icons fill, then removes it. Later opens do not.

## Done
- `CssEditorMod.showRosterLoad` adds `ResourceManager.getLibraryMC("loadingMask")` on the first roster show when `CharMCHash` is under the saved count. `hideRosterLoad` removes it at hash 120. `m_rosterLoadUsed` blocks a later show.
- Boot bar `Main.preloader` is not used. The mask is not tied to match start.
- `Build\data\ssf2mm\menu_editor.swf` is 82086 bytes.
- Boot log: `roster load show via=loadingMask hash=49 need=120` then `roster load hide hash=120 need=120`.

## Not Done / Next
- A second Character Select open was not in that log. The process was closed after the first hide.

## How to Verify
- Open Versus once: the match loading mask, then the roster. Open it again: no mask. Log has one `roster load show via=loadingMask`.
