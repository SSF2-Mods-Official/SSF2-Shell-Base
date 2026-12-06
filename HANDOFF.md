# Handoff — edit CSS blocks the stock chip — 2026-12-06

## Goal
Opening Edit character select after a normal CSS visit must not crash in `Chip.checkGrab`.

## Done
- `enterLiveEdit` sets `css.blockLevel` so the stock chip returns before the null access. `exitLiveEdit` clears it.
- Path: Versus, back, Options, Mod Menu, Edit CSS. Log has `edit enter host=1` and no `Error #1009`. Window stayed Responding.
- `menu_editor.swf` is 82554 bytes.

## Not Done / Next
- None for this crash.

## How to Verify
- Open Versus, leave, Mod Menu, Edit character select. No `#1009` in `game.log`.
