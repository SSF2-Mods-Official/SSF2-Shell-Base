# Handoff — trophy picture — 2026-12-07

## Goal
Trophy stand shows the captive's `assets/trophy.png`. `setYSpeed` already accepts the second argument.

## Done
- `e180907` keeps `SSF2GameObject.setYSpeed(value, absolute)`.
- `Item.Attack` calls `expansions.trophyStandPose` after `playFrame` for a trophystand item.
- `TrophyReleaseTests` checks that signature and the forward.
- `Item.Attack(frame, isForward)` passes `frame` into the trophy pose. `engine2.swf` is 606532 bytes.

## Not Done / Next
- Full quit `SSF2.exe`, then confirm `[real_expansions] trophy stand id=<id> via=trophy.png`.

## How to Verify
- `python -m unittest tools.tests.test_shellbase.TrophyReleaseTests`
