---
title: Custom colors isolate
summary: Isolate shows sprites that use a selected color, and off paints the full grid again.
order: 41
group: Palette
---

# Custom colors isolate

## Info

| Custom colors isolate |
| --- |
| Button | `ISOLATE` on the active swatch strip, including one palette color and the hidden-colors group |
| Place | x `166`, width `52`, then SAME at x `222` and SWITCH PRIMARY at x `266` |
| Related | [Palette maker studio](palette-maker-studio.md) |

While Isolate is on, the unique-sprite grid shows a sprite when one of its opaque pixels is a selected base color. A sprite with none of those colors stays off the grid. The sprites that remain share the 184×156 view, so two sprites use cells of 92×156 instead of 46×52. While it is off, `rebuildUniqueDisplayBitmaps` draws every sprite at the normal cell size and `renderRecoloredSprites` paints them.

## Contents

1. [How it works](#how-it-works)
2. [Files](#files)
3. [Check](#check)
4. [References](#references)

## How it works

`refreshActiveSwatchStrip` calls `addIsolateButton` whenever `IsolateFilter.showsButton` is true, including one selected palette color and the hidden-colors group next to SWITCH ACTIVE COLOR. `IsolateFilter.keep` is the filter for group mode and palette mode. A sprite stays when it contains a selected base RGB, even if another sprite uses that same RGB. A sprite that contains none of the selected colors is shared across the rest of the costume, and the grid does not draw it. `onToggleIsolate` lays the grid out again and paints it, so turning Isolate off puts the previous sprites back.

| Function | What it does | Log |
| --- | --- | --- |
| `IsolateFilter.showsButton` | True when at least one color is selected, so one palette pixel still gets the button | None |
| `addIsolateButton` | Places `ISOLATE` at x `166` on the normal strip and on the hidden-colors strip | None |
| `IsolateFilter.grid` | Picks column and row counts so the visible sprites fill the 184×156 view. Two sprites use 2 columns and 1 row | None |
| `IsolateFilter.keep` | Returns sprite ids to draw. Off returns every id. On keeps a sprite that contains a selected color | None |
| `onToggleIsolate` | Flips the button, lays the unique-sprite grid out again, and paints it | `[SimplePaletteView] isolate on=` |
| `rebuildUniqueDisplayBitmaps` | Draws the ids `IsolateFilter.keep` returned, then `renderRecoloredSprites` copies the sheet into those bitmaps | `[SimplePaletteView] isolate kept=` |

## Files

| What | Path |
| --- | --- |
| Filter | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/IsolateFilter.as` |
| Button and grid | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/SimplePaletteView.as` |
| Fixture | `ssf2mm-src/mods/palette_maker/fixture/run-isolate-fixture.ps1` |

## Check

`powershell -NoProfile -ExecutionPolicy Bypass -File ssf2mm-src\mods\palette_maker\fixture\run-isolate-fixture.ps1` from Shell Base prints `fixture OK`. The build hook `run-build-fixtures.ps1` runs that script. The fixture fails when the button call is missing, and when an on-state still lists a sprite shared by the selected colors, in group mode and in palette mode.

## References

1. [Palette maker studio](palette-maker-studio.md) — the studio that opens custom colors.
