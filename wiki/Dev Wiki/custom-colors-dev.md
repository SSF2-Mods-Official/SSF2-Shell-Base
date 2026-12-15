---
title: Custom colors dev mode
summary: Settings Dev mode lists every color group and shows a sprite linkage id on hover.
order: 42
group: Palette
---

# Custom colors dev mode

## Info

| Custom colors dev mode |
| --- |
| Toggle | Settings checkbox `Dev mode` |
| Saved | `simpleDevMode` in `ssf2_palette_maker_settings` |
| Related | [Custom colors isolate](custom-colors-isolate.md) |

Dev mode is off until the checkbox is on. It stays on for the next launch.

## Contents

1. [How it works](#how-it-works)
2. [Files](#files)
3. [Check](#check)
4. [References](#references)

## How it works

`openProfilePopup` draws the checkbox under the hidden-sprite row. Turning it on notifies `Dev mode ON`. `getVisibleGroupIndices` uses `CustomColorsDev.includeGroup`, so a hidden group and a hidden-only group both stay in the list. `updateDevLinkageTip` writes `crop.label` at the top of the unique-sprite pane, above the swatch strip.

| Function | What it does | Log |
| --- | --- | --- |
| `CustomColorsDev.includeGroup` | Dev mode keeps every group. Off still drops a user-hidden group and a hidden-only group when hidden sprites are off | None |
| `CustomColorsDev.linkageTip` | Returns the linkage id while dev mode is on, otherwise an empty string | None |
| `updateDevLinkageTip` | Writes that id under the unique-sprite view | `[SimplePaletteView] dev linkage=` |

## Files

| What | Path |
| --- | --- |
| Rules | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/CustomColorsDev.as` |
| Settings and hover | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/SimplePaletteView.as` |
| Save | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/SimplePaletteData.as` |

## Check

`powershell -NoProfile -ExecutionPolicy Bypass -File ssf2mm-src\mods\palette_maker\fixture\run-isolate-fixture.ps1` from Shell Base prints `fixture OK`.

## References

1. [Custom colors isolate](custom-colors-isolate.md) — the sprite grid the linkage tip sits under.
