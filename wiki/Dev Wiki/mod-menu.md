# Mod menu

| Mod menu | |
| --- | --- |
| Mod | `mod_menu` |
| Opens from | Options, beside Sound, Quality, and Controls |

The Options button opens four choices in the Options screen. The header and footer stay. Each choice returns to that list.

## Contents

1. [How it works](#how-it-works)
2. [Fixed](#fixed)
3. [References](#references)

## How it works

| Function | What it does | Log line |
| --- | --- | --- |
| `ensureOptionsButton` | On `MENU_SHOW` for `optionsMenu`, adds the button to the first Options clip that has `addChild`, at `x=-306`, `y=93`. | `[mod_menu] options button box=<name>` |
| `ModHubMenu` | Same path as [Replay browser](replay-browser.md). Clicking Mod Menu calls `optionsMenu.removeSelf()` and `show()` on a `Menu` built from `menu_options`. Stock `_btn` clips are hidden. The rows are `MenuMapperNode`s, so the gamepad mapper is this screen's. Back is `bg_top.back_btn` and calls `optionsMenu.show()`. A black `MOD MENU` label moves with the arrow keys and changes size with the wheel. | `[mod_menu] screen=hub via=menu-mapper` |
| `showMods` | Takes the click `MouseEvent`. Lists `ModHost.getModList`, skips essential mods, and toggles `setModEnabled`. Off rows are dim and prefixed Off. | `[ModHost] setModEnabled` |
| `openStageEdit` | Takes the click `MouseEvent`. Emits `stage_editor.open` with `hub: true`. Options is removed, then `stageSelectMenu.show` runs. Back's character-select slot is the Options menu, so `backCharSelect_CLICK` does not call `show` on null. Hide emits `mod_menu.open`. | `[stage_editor] Stage Select shown` |
| `openCssEdit` | Takes the click `MouseEvent`. Emits `css_editor.open` with `hub: true`. The Edit label is hidden. Done exits edit and emits `mod_menu.open`. | |
| `openBackground` | Takes the click `MouseEvent`. Emits `menu_background.hubPick`. A stage click previews. Confirm saves the stage. Cancel restores. Default clears the stage. Upload copies an image or video and saves `menu_background_file`. | |

## Fixed

### Stage select argument count

Opening stage select threw `ArgumentError #1063` on `openStageEdit` (expected 0, got 1). `openStageEdit`, `openCssEdit`, `openBackground`, `showMods`, and `showHub` take the click `MouseEvent`.

### Options buttons under the hub

The hub was a dark panel on top of Options. `hideOptions` hides only the button column (`via=options-chrome`). The Options header and footer stay visible.

## References

1. [Built-in mods](built-in-mods.md) — `mod_menu` is one of the shell mods.
2. [Menu background](menu-background.md) — stage paint and the saved stage id.
3. [Replay browser](replay-browser.md) — `ReplaySelectMenu` keeps `bg_top.back_btn` and hides the vault action buttons.
