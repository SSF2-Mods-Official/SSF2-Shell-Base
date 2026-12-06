# Handoff — edit CSS hides the roster mask — 2026-12-06

## Goal
Edit character select from the Mod Menu takes the loading mask down when the roster reaches the saved count.

## Done
- Roster retry keeps running while the mask is up, including after `edit enter`.
- Log: `screen=css via=hub-row`, `roster load show via=loadingMask+fill hash=49 need=120`, `edit enter host=1`, then `roster load hide hash=120 need=120`.
- `menu_editor.swf` is 82170 bytes. Window was Responding.

## Not Done / Next
- None for this hide.

## How to Verify
- Mod Menu, Edit character select. The hide line follows edit enter.
