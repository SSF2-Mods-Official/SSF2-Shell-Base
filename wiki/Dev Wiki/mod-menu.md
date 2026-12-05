# Mod menu

| Mod menu | |
| --- | --- |
| Mod | `mod_menu` |
| Opens from | Options, beside Sound, Quality, and Controls |

The Options button opens four choices. Each choice returns to that list.

## Contents

1. [How it works](#how-it-works)
2. [References](#references)

## How it works

| Function | What it does | Log line |
| --- | --- | --- |
| `ensureOptionsButton` | On `MENU_SHOW` for `optionsMenu`, adds a Mod Menu button next to the Sound, Quality, or Controls clip. | `[mod_menu] boot — Options button` |
| `showMods` | Lists `ModHost.getModList`, skips essential mods, and toggles `setModEnabled`. Off rows are dim and prefixed Off. | `[ModHost] setModEnabled` |
| `openStageEdit` | Emits `stage_editor.open` with `hub: true`. Stage select opens in edit mode. The Edit/Done button stays hidden. Back hides the menu and emits `mod_menu.open`. | |
| `openCssEdit` | Emits `css_editor.open` with `hub: true`. The Edit label is hidden. Done exits edit and emits `mod_menu.open`. | |
| `openBackground` | Emits `menu_background.hubPick`. A stage click previews. Confirm saves the stage. Cancel restores. Default clears the stage. Upload copies an image or video and saves `menu_background_file`. | |

## References

1. [Built-in mods](built-in-mods.md) — `mod_menu` is one of the shell mods.
2. [Menu background](menu-background.md) — stage paint and the saved stage id.
