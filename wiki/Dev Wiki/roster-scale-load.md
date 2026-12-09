# Roster-scale load

## Info

| Roster-scale load |
| --- |
| Where | `expansions/state/roster-index.json`; Shell `ExpansionRosterIndex` + `ExpansionFolderUi.warmCssRosterBudgeted`; menu_editor `RosterScaleSave` + defer-icons |
| Play rule | Index register + PNG File/`loadBytes` chips only; no fighter SWF for CSS paint; 8 ms ENTER_FRAME slices |
| Kill-switch | `expansions/state/roster-scale.off` |
| Bake | Mod Manager `RosterIndexService` on install / soft-extract / EnsureIndex migrate |
| Log | `[roster_index] load n=` / `pump start` / `applied` / `[real_expansions] css warm budget` / `[css_editor] show defer-icons via=roster-scale` |

Stamp-only Play stays Responding; CSS open uses the index so it does not sync-walk `expansions/character` or sync-`updateIcons` the full page.

## Contents

1. [How it works](#how-it-works)
2. [Files](#files)
3. [Rebuild](#rebuild)
4. [Check](#check)
5. [Fixed](#fixed)
6. [References](#references)

## How it works

| Function | What it does | Log line |
| --- | --- | --- |
| `RosterIndexService.EnsureIndex` / `RebuildFromFolders` | MM writes `roster-index.json` (id, folder, select/charselect paths, stamp flag) | (MM) |
| `ExpansionRosterIndex.enabled` | Index present and kill-switch absent → default ON | `[roster_index] load n=<n> on=1` or `disabled via=kill-switch` |
| `ExpansionRosterIndex.applyRegister` | Register mappings from index under 8 ms ENTER_FRAME pump; no directory listing | `[roster_index] pump start n=` then `applied n=` |
| `RealExpansionsMod.registerFromIndex` | One pack into mappings + `notePackFolder`; no info.json FileStream | (via pump) |
| `RealExpansionsMod.resolveLibraryMC` (select/event) | When index on: stamp → `tryFolderAssetMC` only; missing stamp → blank (no fighter SWF) | (return null / PNG MC) |
| `ExpansionFolderUi.warmCssRosterBudgeted` | Page-first then rest of index ids; kick select PNG decode under 8 ms | `[real_expansions] css warm budget n=` / `css warm slice` |
| `CssEditorMod.timeCssShowWork` | The first roster show adds a black fill and `loadingMask` until `CharMCHash` reaches the saved count, then removes both. Edit character select keeps that fill until the same count. A later show does not. | `[css_editor] roster load show via=loadingMask+fill` / `roster load hide hash=` |
| `CssAddPopup` / `RosterScaleSave.orderedIds` | Add-to-Roster ids from index | (menu_editor) |

## Files

| File | Role |
| --- | --- |
| `SSF2ModManager/src/Services/RosterScale/RosterIndexService.cs` | Bake / migrate index |
| `SSF2 Shell Base/.../ExpansionRosterIndex.as` | Load index + budgeted register |
| `SSF2 Shell Base/.../ExpansionFolderUi.as` | Budgeted PNG warm |
| `SSF2 Shell Base/.../RealExpansionsMod.as` | Index apply on menu show; PNG-only select resolve |
| `SSF2 Shell Base/.../RosterScaleSave.as` / `CssEditorMod.as` | Defer sync icons; Add-from-index |
| AIR fixture | `ssf2mm-src/mods/expansions/fixture/roster-scale/` |

## Rebuild

```
powershell -NoProfile -ExecutionPolicy Bypass -File "SSF2 Shell Base/tools/build-mod.ps1" expansions menu_editor
```

## Check

Cold Play on Build with `roster-index.json` and no `roster-scale.off`. Log: `[roster_index] load n=` (≥1), `pump start` / `applied`, `[css_editor] show defer-icons via=roster-scale`, `[real_expansions] css warm budget`. Windows `Process.Responding` true through Title and CSS open; expansion chips are real `select.png` (not empty). AIR fixture still green for N=1000 PNG path.

## Fixed

### Sync updateIcons / folder walk on CSS open Not Responding

Symptom: first CSS / Add walk + sync `updateIcons`/`getLibraryMC` froze the AIR window at ~75 packs.  
Function: `ExpansionRosterIndex.applyRegister`, `warmCssRosterBudgeted`, `timeCssShowWork` defer-icons.  
Log: `[css_editor] show defer-icons via=roster-scale`, `[roster_index] applied n=`

### registerMappedCharacter fighter css-cache storm

Symptom: cold Play Responding flipped false on Title→CSS while index pump registered ~75 packs (`nrHits` climbed before CSS show).  
Function: `registerFromIndex` → `registerMappedLight` (no fighter css-cache); ModHost also honors `skipCssCache`.  
Log: `[roster_index] map id=<id> via=light-skip-css-cache`

### hasStamp info.json storm on CSS open

Symptom: CSS open maxStreak Responding≈false for seconds; `ensureMappedSelectIcons` → `getLibraryMC` → `ExpansionSelectFromHead.hasStamp` sync-read every pack `info.json`.  
Function: `resolveLibraryMC` prefers `ExpansionRosterIndex.hasStamp` (O(1)) before `ExpansionSelectFromHead.hasStamp`.  
Log: `[css_editor] show defer-icons via=roster-scale` with Responding streak <3

### applySaved hideLeftoverIcons constructed every CSS menu

Symptom: `applySaved` finishMs≈800; CSS Responding false after show.  
Function: `CssGridLayout.hideLeftoverIcons` only touches `CurrentCharacterSelectMenu` (not `trainingMenu`/`classicMenu` getters).  
Log: `[css_editor] applySaved … bookMs=… finishMs=` (finish under ~50 when pages already loaded)

### Alt packs in roster-index.json caused CSS retry loop

Symptom: CSS opened partially (`hash=120 need=232`) and `roster retry` looped 400 times because `RosterIndexService.EntryFromFolder` indexed 111 alt packs (`info.json` `alts`), `CssRosterStore` saved them into `SAVE_PAGES`, and `CssEditorMod.retryIncompleteRoster` never stopped when unresolvable/unstamped entries stalled.  
Function: `RosterIndexService.EntryFromFolder` + `EnsureIndex` (`Version=2`), `ExpansionRosterIndex.isAltOrDisabledFolder`, `CssRosterStore.applyRows`, `RosterPump.nextStall` / `isStalled`, `CssEditorMod.retryIncompleteRoster`.  
Log: `[css_editor] prune saved=232 live=121`, `[css_editor] roster retry stalled hash=… need=… stall=12`, `[css_editor] roster load hide`

## References

1. [Expansion asset boot](expansion-asset-boot.md) — stamp-only Play / no fighter for CSS
2. [Soft extract](soft-extract.md) — where stamps are baked
3. [CSS grid add](css-grid-add.md) — Add to Roster UI
4. [Where things are](where-things-are.md) — Build / expansions paths
