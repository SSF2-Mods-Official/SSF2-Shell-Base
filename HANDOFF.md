# Handoff — warm CSS at boot removed — 2026-12-06

## Goal
Character Select starts its own roster warm. Boot menus do not.

## Done
- `warmCssRosterBudgeted` is called from the Character Select show again. Disclaimer, Title, and the home menu do not start it, and there is no skip-via-boot flag.
- `Build\data\ssf2mm\expansions.swf` matches `shell\data\ssf2mm\expansions.swf` at 314764 bytes. That SWF was already the build from before the boot-warm source edit. A fresh compile still cannot see Resource and EventMenu without the stub library, so the SWF was not rebuilt.

## Not Done / Next
- None for this undo.

## How to Verify
- Boot log has no `[real_expansions] css warm budget` before the first Character Select.

## Open Questions
- None.
