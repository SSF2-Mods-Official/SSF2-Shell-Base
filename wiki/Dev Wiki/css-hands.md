---
title: CSS hands
summary: Player hand and chip cursor scale with the fitted CSS cell. Hands must paint above the select chips.
order: 26
group: Characters
---

# CSS hands

## Info

| CSS hands |
| --- |
| Mod | `menu_editor` |
| Class | `CssHands` |
| Related | [CSS grid add](css-grid-add.md), [Performance](performance.md) |

On Character Select, each human slot has a chip token (`PlayerChips[i].MC`) and a hand (`HandMC`). When the roster grows, [fit](performance.md) shrinks `icon_size` and the same scale is applied to hands. Hands must stay above every select chip.

## Contents

1. [How it works](#how-it-works)
2. [Fixed](#fixed)
3. [Files](#files)
4. [References](#references)

## How it works

| Function | What it does | Log line |
| --- | --- | --- |
| `CssShow.accepts` | Home Run Contest, Target Test, Crystal Smash, Race to the Finish, and Versus all take the saved grid. | `[css_editor] show` |
| `CssGridLayout.layoutLiveCss` | Fits the grid; when not editing, calls `raiseHands` then `scalePlayerCursors` with `fit.scale`. | `grid … cell=` / `cursor page=` |
| `CssHands.scalePlayerCursors` | Sets `HandMC` and chip `MC` `scaleX`/`scaleY` to the fit scale (clamped 0.5–2). Hides CPU hands when not editing. | `[css_editor] cursor page= scale= handSx= chipSx=` |
| `CssHands.raiseHands` | Raises all chip tokens, then all hands, so every hand sits above every chip on the shared parent. | — |
| `CssHands.liftHandsOverChrome` | Edit mode: reparents human hands onto the chrome layer over the Edit button. | — |
| `CssEditorMod.enterLiveEdit` | Sets `css.blockLevel` so `Chip.checkGrab` returns before a null chip. `exitLiveEdit` clears the flag. | `edit enter host=` |

## Fixed

### Jukebox after a match crashes in Chip.checkGrab

Symptom: After a match, opening the jukebox from stage select throws TypeError #2007 in `Chip.checkGrab` (`hitTestObject` parameter is null) and the stream quits to the title.

Function: `Chip.checkGrab`. It returns when the hand, `hitBox`, chip, or character-select menu is missing, or when that menu is not on screen.

Log: no `Error #2007` from `Chip/checkGrab` after leaving a match for the jukebox.

### Options after Versus crashes in Chip.checkControls

Symptom: Leaving Versus with the pad back to Options throws TypeError #1009 at `Chip.checkControls` from `Chip.checkGrab`, `stage=0 started=0`, and recovers to the title.

Function: `Chip.checkControls`. It returns when the character-select menu, `GameObj`, `m_keys`, or `m_hand` is missing. `checkGrab` still runs while that menu reports on screen.

Log: no `Error #1009` from `Chip/checkControls` after pad back to Options.

### Edit CSS after Versus crashes in Chip.checkGrab

Symptom: Versus, then Mod Menu, then Edit character select throws TypeError #1009 in `Chip.checkControls` / `checkGrab` and recovers to the title. Function: `CssEditorMod.enterLiveEdit`. Log: `edit enter host=1` and no `Error #1009`.

### Hand and chip scale skipped in Home Run Contest

Symptom: Solo modes such as Home Run Contest left the hand and chip at the stock size. Versus scaled them. Function: `CssShow.accepts`. The show hook never called `layoutLiveCss`, so `scalePlayerCursors` did not run. Log: `[css_editor] show` names `HomeRunContestMenu`, then `cursor page=` with `handSx=` equal to `chipSx=`.

### Hands under chips when the roster shrinks the cell

Symptom: With a large CSS save (`icon_size` ~23), player hands (especially P2–P4) sat under select chips. Function: `CssHands.raiseHands`. Cause: the loop raised each chip then that hand; the next player's chip was brought to the top and covered the previous hand. Fix: raise every chip first, then every hand. Check: Versus with a fitted cell — all human hands draw on top of the grid; log `cursor … handSx=` matches `chipSx=`.

## Files

| What | Path |
| --- | --- |
| Hands | `SSF2 Shell Base/ssf2mm-src/mods/menu_editor/src/CssHands.as` |
| Fit + call | `CssGridLayout.as` `layoutLiveCss` |

## References

1. [Performance](performance.md) — CSS fit, park, and show timing.
2. [CSS grid add](css-grid-add.md) — how rows grow when characters are added.
