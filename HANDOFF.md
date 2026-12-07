# Handoff — mode pill — 2026-12-06

## Goal
Edit CSS and Edit Stage Select use slider look 4, one pill.

## Done
- `EditBar.paintPill` draws the pill. The light half sits on SORT or REMOVE. Click flips the mode. The separate Remove button is hidden.
- Versus CSS log: `mode pill remove=1` then `0`. Stage Select log: `[stage_editor] mode pill remove=1` then `0`.
- `menu_editor.swf` is 83521 bytes. Window stayed Responding.

## Not Done / Next
- None for this pill.

## How to Verify
- Open Edit CSS or Edit Stage Select. The pill shows SORT or REMOVE. Click it. The log flips `mode pill remove=`.
