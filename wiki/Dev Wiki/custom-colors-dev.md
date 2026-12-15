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
4. [Fixed](#fixed)
5. [References](#references)

## How it works

`openProfilePopup` draws the checkbox under the hidden-sprite row. `getVisibleGroupIndices` uses `CustomColorsDev.includeGroup`, so a hidden group and a hidden-only group both stay in the list. `CustomColorsDev.canEditGroup` puts EDIT on every row, and `saveEditedGroup` stores a vanilla group's name and members. The magnifier writes the full group name from `CustomColorsDev.magGroupLabel`, wrapping inside the box, then the hovered color's hex from `HsvWheel.formatHex`. Dev mode adds `crop.label` under that hex. Ctrl+C calls `copyHoveredColor`. Dev mode copies one line of group, hex, and linkage. Off copies the hex only.

| Function | What it does | Log |
| --- | --- | --- |
| `CustomColorsDev.includeGroup` | Dev mode keeps every group. Off still drops a user-hidden group and a hidden-only group when hidden sprites are off | None |
| `CustomColorsDev.canEditGroup` | Dev mode can edit a vanilla group. Off can edit a custom group only | None |
| `saveEditedGroup` | Stores that vanilla group's name and members in `simpleEditedGroups` | None |
| `renderMagnifierForHit` | Full group name, wrapping inside the loupe, then the hovered color's hex. Dev mode adds the linkage id under that hex | None |
| `onMagWheel` | Scroll wheel while the loupe is open. The box stays 122×176. Down shows more source pixels in that same 110px view (5, 11, 15, 21, 27, 35, 55, 109). Up shows fewer | `[SimplePaletteView] mag zoom=` |
| `copyHoveredColor` | Ctrl+C while the magnifier is showing. Dev mode copies `group hex linkage`. Off copies the hex | `[SimplePaletteView] copy color=` |

## Files

| What | Path |
| --- | --- |
| Rules | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/CustomColorsDev.as` |
| Settings and hover | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/SimplePaletteView.as` |
| Save | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/SimplePaletteData.as` |

## Check

`powershell -NoProfile -ExecutionPolicy Bypass -File ssf2mm-src\mods\palette_maker\fixture\run-isolate-fixture.ps1` from Shell Base prints `fixture OK`.

## Fixed

### Group name cut off

A long group showed as `Gauntlets & .` `renderMagnifierForHit` kept 12 characters. `CustomColorsDev.magGroupLabel` returns the full name, and the loupe wraps it. No log line.

## References

1. [Custom colors isolate](custom-colors-isolate.md) — the sprite grid the linkage tip sits under.
