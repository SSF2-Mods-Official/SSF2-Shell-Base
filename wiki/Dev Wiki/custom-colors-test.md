---
title: Custom colors test
summary: The TEST button opens Training on the zoom camera with no CPUs.
order: 43
group: Palette
---

# Custom colors test

## Info

| Custom colors test |
| --- |
| Button | `TEST` on the custom colors screen |
| Match | Training, the character plus a sandbag on standby |
| Related | [Custom colors dev mode](custom-colors-dev.md) |

TEST opens Training with the costume you are editing.

## Contents

1. [How it works](#how-it-works)
2. [Files](#files)
3. [Check](#check)
4. [References](#references)

## How it works

`onTestTrainingClick` starts a two-player Training match. Player 1 is the character. Player 2 is a sandbag. `applyTestTrainingDefaults` waits until the player is out of the entrance and `ItemsRef` exists. It calls `prev_cpuNum_CLICK` and reads `cpuNum_txt` again until that text is `0`, and it puts the sandbag on standby. It then calls `removeStageFocus`, `forceSetMode` with `Vcam.ZOOM_MODE`, `PERFORMALL`, and `forceTarget`, so the zoom sits on player 1 instead of the stage center.

| Function | What it does | Log |
| --- | --- | --- |
| `onTestTrainingClick` | Saves the editor and starts Training on the character's stage | `[SimplePaletteView] training start fail:` |
| `applyTestTrainingDefaults` | Sets the Training CPU count to 0 and snaps the zoom camera onto player 1 | `[SimplePaletteView] test camera=` |

## Files

| What | Path |
| --- | --- |
| Launch | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/SimplePaletteView.as` |
| Defaults | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/CustomColorsDev.as` |

## Check

`powershell -NoProfile -ExecutionPolicy Bypass -File ssf2mm-src\mods\palette_maker\fixture\run-isolate-fixture.ps1` from Shell Base prints `fixture OK`. In a match, the log line is `[SimplePaletteView] test camera=1 cpus=0`. A line `[SimplePaletteView] test wait cpus=` means the menu count was not 0 yet.

## References

1. [Custom colors dev mode](custom-colors-dev.md) — the same screen's settings and magnifier.
