---
title: Classic Mode XP
summary: Expansion packs default to a hash-picked vanilla universe and ~2 partners. Named custom universes live in a shared expansions registry; characters and stages can join them.
order: 46
group: Characters
---

# Classic Mode XP

## Info

| Classic Mode XP |
| --- |
| Crash | `ClassicMode.getNextStage` → `stagesList[seriesList[id]].split` |
| Mode SWF | `Build/data/modes/classic_mode.ssf` (`ClassicModeData` / `setMatchListData` live here, not engine2) |
| Data | Pack `info.json` → `classicMode`; stages may set `classicUniverse`; shared `expansions/classic_universes.json` |
| Merge | `ExpansionCharacterPacks.applyClassicJsonPacks` |
| Editor | [Classic clear preview](classic-clear-preview.md) JUMP; [One-click install](one-click-install.md) pickers |
| Related | [Expansion character folder](expansion-character-folder.md), [Stage import](stage-import.md) |

Each expansion defaults to `seriesList[packId] = <vanilla universe>` (hash-stable) and about **2** partners, sharing `stagesList[universe]`. Named custom universes are **global** in `expansions/classic_universes.json` and appear in every universe picker.

## Contents

1. [How it works](#how-it-works)
2. [Pools vs JUMP slots](#pools-vs-jump-slots)
3. [Shared named universes](#shared-named-universes)
4. [info.json schema](#infojson-schema)
5. [Check](#check)
6. [Fixed](#fixed)
7. [References](#references)

## How it works

| Function | What it does | Log |
| --- | --- | --- |
| `applyClassicJsonPacks` | Runs when `classic_mode` is ready. Loads registry, merges character `classicMode`, stage `classicUniverse`. | `[xp_classic] id= series= teammates= stages= via=` / `universes n=` |
| `loadClassicUniverses` | Reads `expansions/classic_universes.json` into `stagesList[slug]`. | `via=universes` |
| `mergeClassicInfoFolder` | Character `classicMode` → `seriesList` / `teammateList`. Series may be vanilla or a registry slug. | `via=info` |
| `mergeStageClassicUniverse` | Stage `classicUniverse` appends that stage id into `stagesList[key]` (and keeps the registry in sync for custom keys). | `via=stage-universe` |
| `fillMissingClassicDefaults` | Missing character series → name-based vanilla universe. | `via=name` / `via=name-write` |
| `buildNameClassicRoute` | Hash-stable: **2** partners + one vanilla universe key. | used by `via=name` |
| JUMP / one-click | Create or pick named universes; partners on characters. | see [Classic clear preview](classic-clear-preview.md) / [One-click install](one-click-install.md) |
| Live `getNextStage(opponent)` | Reads `seriesList[id]` only when that row exists, then splits a string pool. A missing 9b id uses `stagesList["misc"]`, then `battlefield`. It does not call `split` on a missing pool. `getRandomTeammate` returns `mario` when that id has no teammate string. | classic_mode SWF |
| `ClassicModeMenu.stockLinkage` | Map icon uses `<id>_stock` when that clip is not `random_stock`. Otherwise it uses the first id in `seriesCharList` for `seriesList[id]`, or for `info.json` `classicMode.series` (`fzero` → `captainfalcon_stock`). | `[classic] stock id= via=` |
| `ClassicModeMenu.updateCharTag` | Tag text is `getCharacterStats(id).displayName`. When that is null, it uses `playerSettings.name`, then `info.json` `name` (`Kid Naruto`). | `[classic] name id= via=` |
| `ClassicMode.getNextOpponent` | Returns a `seriesList` id so the fighter spawns. A miss becomes `mario`. | `[classic] opponent id=` |
| `ClassicMode1V1EasyMatch.update` | Reads `getPlayers()[1].getLives()` only when that player exists. | classic_mode SWF |
| `mergeClassicInfoFolder` | Writes `seriesList` on the folder key and on `info.json` `id` (`kidnaruto`, not `Kid_Naruto`). | `[xp_classic] id=` |

A 9b id with no `seriesList` row uses the misc pool, then `battlefield`. `classicMode.series` is a vanilla key or a **registry slug**. The map uses that series key for the stock icon.

## Pools vs JUMP slots

| Field | Live Classic | JUMP / pack |
| --- | --- | --- |
| `seriesList[packId]` | Universe for that expansion | Vanilla key or named-universe slug |
| `stagesList[universe]` | Shared pool; random pick | Vanilla: read-only. Named custom: editable shared pool |
| `teammateList[packId]` | Partner pool | ~2 partners (editable) |

A downloaded pack’s `info.json` `classicMode` (`series`, `teammates`, `stages`) is merged on boot (`via=info`). Live Classic then uses those rows: `getNextStage(opponent)` reads `stagesList[seriesList[opponent]]`, and `getRandomTeammate(id)` reads `teammateList[id]`.

Sidebar map stocks stay live-rolled. “Map theme” = layout + BGM, not stage pick.

## Shared named universes

File: `expansions/classic_universes.json` (created on first **+ New**).

```json
{
  "adventure_time": {
    "name": "Adventure Time",
    "stages": ["ooo", "candykingdom"]
  }
}
```

Slug = sanitized display name (unique; collide → `_2`). JUMP and one-click list vanilla keys plus these entries (label = `name`). Editing stages on a named universe updates this file and live `stagesList`.

## info.json schema

Character:

```json
"classicMode": {
  "series": "sonic",
  "teammates": ["tails", "fox"],
  "stages": ["greenhillzone", "casinonightzone", "skysanctuary"]
}
```

`series` is a vanilla key or a registry slug. `stages` mirrors that pool for JUMP. Partners stay small (~2).

Stage (optional):

```json
"classicUniverse": "adventure_time"
```

When set, merge appends the stage’s id to that universe’s pool. One-click hides the universe picker when this field (or character `classicMode.series` / `teammates`) is already present.

Default map PA when `portraits.classicMap` is missing: `{ "x": 0, "y": -138, "scale": 1 }`.

## Check

Boot → `[xp_classic] … via=universes` then `via=name|info`. JUMP → Universe **+ New…** → name → `map pick universe=<slug> named=1`. Stage with `classicUniverse` → `via=stage-universe`.

## Fixed

### Classic tag says RANDOM

Symptom: the first Classic visit tags Kid Naruto as RANDOM. `getCharacterStats(kidnaruto).displayName` is null until a later visit. Function: `ClassicModeMenu.updateCharTag`. Log: `[classic] name id=kidnaruto via=Kid Naruto`.

### Map icon is random_stock for Kid Naruto

Symptom: the Classic map shows Kid Naruto as the random stock. `kidnaruto_stock` is missing, so the library returns `random_stock`. Function: `ClassicModeMenu.stockLinkage`. Log: `[classic] stock id=kidnaruto via=captainfalcon_stock`.

### Error #1010 in ClassicMode1V1EasyMatch while chars=1

Symptom: the first fight throws TypeError #1010 in `update` because `getPlayers()[1]` is missing. The opponent id never spawned. Function: `ClassicMode.getNextOpponent` and `ClassicMode1V1EasyMatch.update`. Log: `[classic] opponent id=` and no `#1010`.

### Error #1010 at getNextStage for a 9b id

Symptom: Classic ready-confirm throws TypeError #1010 in `getNextStage` for Kid Naruto and other 9b ids. The game id is `kidnaruto`. The pool was stored on the folder key, so `stagesList[seriesList[id]]` was undefined and `.split` threw. Function: `ClassicMode.getNextStage`. Log: no `#1010` after Classic start.

### Error #1010 at ClassicMode.getNextStage with XP

Symptom: Classic ready-confirm crashes when an expansion id is in the opponent pool without `seriesList` / `stagesList` data.

Function: `fillMissingClassicDefaults` / `mergeClassicInfoFolder`.

Log: `[xp_classic] id=<id> series=<id> … via=name` (or `via=info` when `classicMode` is set).

### Random misc pool for every expansion

Symptom: Packs without `classicMode` shared `misc` and a giant random teammate CSV.

Function: `buildNameClassicRoute` / `fillMissingClassicDefaults`.

Log: `[xp_classic] id=<id> series=<id> teammates=N stages=N via=name`.

### JUMP map empty route / PA too low without classicMap

Symptom: Expansion foes had no saved teammate/stage list on disk; Classic map PA sat at y=0 until hand-tuned.

Function: `fillMissingClassicDefaults` persists `classicMode`; `ExpansionPortraitLayout.readView` / `ensureClassicMapPaDefaults` use y=-138 scale=1.

Log: `[xp_classic] id=<id> … via=name-write`; `[xp_classic] id=<id> via=map-pa-default`.

### Short classicMode lists / fake route UI

Symptom: JUMP treated teammates/stages as a 13-match route; live Classic uses pools.

Function: JUMP `addPoolPanel`; defaults via `buildNameClassicRoute` (universe template copy).

Log: `map pool ui=1` / `pool save via=`.

## References

1. [Classic clear preview](classic-clear-preview.md) — JUMP pool panel + PA.
2. [One-click install](one-click-install.md) — install-time universe / partners.
3. [Expansion character folder](expansion-character-folder.md) — single `info.json`; `classic.json` is litter.
4. [Where things are](where-things-are.md) — expansions path under Shell Build.
