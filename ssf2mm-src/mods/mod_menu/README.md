# Mod Menu

Open **Options** in-game and select the **Mods** hub button alongside Sound, Quality, and Controls.

The hub offers four choices inside Options while keeping the header and footer visible:

- **Mods** — lists non-essential installed packs and toggles them on or off. Toggling a pack reloads mods and reopens the menu. Essential packs are skipped so they stay on.
- **Stage Editor** — opens Stage Select in edit mode (`stage_editor.open` with `hub: true`).
- **Character Select Editor** — opens Character Select in edit mode (`css_editor.open` with `hub: true`).
- **Menu Background** — opens the background picker (`menu_background.hubPick`).

`host.emit("mod_menu.open")` reopens the hub programmatically.
