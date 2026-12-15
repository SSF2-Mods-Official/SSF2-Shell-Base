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
4. [Fixed](#fixed)
5. [References](#references)

## How it works

`onTestTrainingClick` starts a two-player Training match. The sandbag is `Players[0]` and the character is the other slot. `applyTestTrainingDefaults` uses `GameController.hud`. It waits until the character's `X` and `Y` match that slot's `x_start` and `y_start`. A clip still at `0,371` is the pre-load position. It then sets the sandbag `StandBy`, which hides it, calls `prev_cpuNum_CLICK`, and reads `cpuNum_txt` until that text is `0`. It calls `removeStageFocus`, `forceSetMode` with `Vcam.ZOOM_MODE`, `deleteAllTargets`, and `addTarget` on the character, then `PERFORMALL` and `forceTarget`.

| Function | What it does | Log |
| --- | --- | --- |
| `onTestTrainingClick` | Saves the editor and starts Training on the character's stage | `[SimplePaletteView] training start fail:` |
| `applyTestTrainingDefaults` | Sets the Training CPU count to 0 and snaps the zoom camera onto the character. `Players[0]` is the sandbag | `[SimplePaletteView] test camera=` |

## Files

| What | Path |
| --- | --- |
| Launch | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/SimplePaletteView.as` |
| Defaults | `ssf2mm-src/mods/palette_maker/src/com/sbxmod/paletteMaker/CustomColorsDev.as` |

## Check

`powershell -NoProfile -ExecutionPolicy Bypass -File ssf2mm-src\mods\palette_maker\fixture\run-isolate-fixture.ps1` from Shell Base prints `fixture OK`. In a match, the log line is `[SimplePaletteView] test camera=1 cpus=0`. A line `[SimplePaletteView] test wait cpus=` means the menu count was not 0 yet.

## Fixed

### Test setup threw

The camera stayed normal and CPUs stayed at 1. `applyTestTrainingDefaults` threw `ReferenceError: Error #1069` every frame because `stageData.HUD` is private. The menu is `GameController.hud`. The zoom target is the character, because `Players[0]` is the sandbag.

### Zoom before the spawn

Pit was still at `0,371` and the log line was `px=0 py=371`, before `Pit initialized.` The sandbag loaded after that and stayed visible. `applyTestTrainingDefaults` now waits until `X` and `Y` match `x_start` and `y_start`, then hides the sandbag and snaps the zoom.

## References

1. [Custom colors dev mode](custom-colors-dev.md) — the same screen's settings and magnifier.
