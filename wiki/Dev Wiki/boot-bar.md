# Boot bar

## Info

| Boot bar |
| --- |
| Where | `Main.resourceLoadProgress`, `Main.initGame`, `ModHost.loadOneModSwf` |
| 80 | Core resources finished |
| Last 20 | `initGame` after every boot SWF reports complete |
| Log | `[ModHost] swf expansions step=` |

Core resources draw the bar to 80. The last 20 runs only after `whenBootModsReady`, which waits until the expansions SWF fires complete.

## Contents

1. [How it works](#how-it-works)
2. [Check](#check)
3. [References](#references)

## How it works

| Function | What it does | Log line |
| --- | --- | --- |
| `resourceLoadProgress` | Draws `5 + 0.75 * percent`. A finished core load is 80. | none |
| `loadOneModSwf` | Loads one mod SWF with `loadBytes`. A 1s timer logs while that load has not reached `step=init`. | `[ModHost] swf <id> step=call api=loadBytes n=` then `step=progress` / `step=init` / `step=complete` / `step=onBoot` / `step=onBoot-done` / `step=wait ticks=` |
| `whenBootModsReady` | Runs `initGame` once `m_pendingSwfLoads` is 0. | `[ModHost] boot mods ready` |
| `initGame` | Palette sync draws 80–100. CSS finish draws 95–99. Then the bar is set to 100. | none |

`step=wait` with `loaded` equal to `total` and no `step=init` means every byte is in the loader and the first frame never started. `step=init` without `step=complete` means the first frame ran and a later frame did not finish. `step=onBoot` without `step=onBoot-done` means `onBoot` did not return.

Cold boot on 2026-12-05: `step=call api=loadBytes n=149591`, `step=progress loaded=149591 total=149591`, then `step=wait ticks=1` through `ticks=8` with `pending=10`. No `step=init`, no `step=complete`, no `step=uncaught`. The player kept timers, so this is not a tight loop inside the constructor.

## Check

Cold boot. The expansions lines are `step=call`, then `step=init`, `step=complete`, `step=onBoot`, `step=onBoot-done`, then `[ModHost] SWF ready expansions` and `[ModHost] boot mods ready`. A hang repeats `step=wait ticks=` and stops on the last step above.

`expansions.swf` was missing the SymbolClass tag and the ShowFrame tag, so the player stored every byte and never started frame 1. `ExpansionsLoadFixture` loads `engine1.swf`, then engine2's classes, then that SWF. The original file stays on `step=wait`. The file with those two tags logs `expansions step=init` and the result ends `OK`.

## References

1. [Expansion asset boot](expansion-asset-boot.md) — what the expansions mod does after it is loaded.
2. [Where things are](where-things-are.md) — ModHost and the shell tree.
