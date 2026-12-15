---
title: Custom colors isolate
summary: Isolate hides sprites that do not own a color the current selection uses alone.
order: 41
group: Palette
---

# Custom colors isolate

## Info

| Custom colors isolate |
| --- |
| Button | `ISOLATE`, left of SAME, on the active swatch strip |
| Place | x `166`, width `52`, then SAME at x `222` and SWITCH PRIMARY at x `266` |
| Related | [Palette maker studio](palette-maker-studio.md) |

While Isolate is on, the unique-sprite grid shows a sprite only when that sprite contains a selected color no other sprite contains. While it is off, every sprite in the current grid stays.

## Contents

1. [How it works](#how-it-works)
2. [Files](#files)
3. [Check](#check)
4. [References](#references)

## How it works

`refreshActiveSwatchStrip` adds the button when the strip shows SAME and SWITCH PRIMARY. `IsolateFilter.keep` is the filter for group mode and palette mode. A selected color is owned by the sprites whose opaque pixels use that base RGB. A sprite stays when it owns at least one selected color that no other sprite owns. A sprite whose selected colors all appear on other sprites is shared, and the grid does not draw it. Turning Isolate off passes every sprite through.

| Function | What it does | Log |
| --- | --- | --- |
| `IsolateFilter.keep` | Returns sprite ids to draw. Off returns every id. On keeps a sprite that alone contains a selected color | None |
| `onToggleIsolate` | Flips the button and lays the unique-sprite grid out again | `[SimplePaletteView] isolate on=` |
| `rebuildUniqueDisplayBitmaps` | Draws the ids `IsolateFilter.keep` returned for the active group members or the palette swatch selection | `[SimplePaletteView] isolate kept=` |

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
