# Handoff — CSS partial build & roster retry loop — 2026-12-08

## Goal
Fix CSS only building partially (`hash=120 need=232`) and `roster retry` looping 400 times behind `loadingMask`.

## Done
- `ExpansionRosterIndex.as` skips alt/disabled entries (`isAltOrDisabledFolder`) even on stale `v1` `roster-index.json`.
- `CssRosterStore.as` prunes stale unregistered IDs from `m_pages[m_page]` and persists (`[css_editor] prune saved=232 live=121`).
- `RosterPump.as` + `CssEditorMod.as` cap `savedRosterIdCount` against live rows and release `loadingMask` after `STALL_LIMIT` (12) unchanged retries (`[css_editor] roster retry stalled ...` -> `roster load hide`).
- Rebuilt `expansions.swf` (`315172` bytes) and `menu_editor.swf` (`88035` bytes), copied to `Build\data\ssf2mm\`.
- Passed `RosterColsFixture`, `CssPagesFixture`, `StageSelectRulesFixture`, `GridRowsFixture`, `ExpansionPickRulesFixture`, and `ExpansionPickFixture`.

## Not Done / Next
- Open `Group -> Smash` in the launched `SSF2.exe` window and confirm `[css_editor] roster load hide` / full CSS icons in-game.

## How to Verify
- `powershell -NoProfile -ExecutionPolicy Bypass -File "tools/build-mod.ps1" menu_editor`
- `ssf2mm-src/mods/expansions/fixture/run-build-fixtures.ps1`
