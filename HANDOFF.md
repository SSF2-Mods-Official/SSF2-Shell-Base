# Handoff — jukebox close returns to Mod Menu — 2026-12-06

## Goal
Closing My Jukebox opened from Change menu music shows the Mod Menu hub.

## Done
- `onOpenMenuPlaylist` sets return-to-hub. Close emits `mod_menu.showHub`.
- Log: `[mod_menu] screen=music via=hub-row`, `[music_player] menu playlist via=jukebox`, then `MENU_SHOW ModHubMenu`, `screen=hub via=jukebox-close`, `close via=mod-menu`.
- `mod_menu.swf` 14306 bytes, `music_player.swf` 138832 bytes. Window was Responding.

## Not Done / Next
- None for this close.

## How to Verify
- Options, Mod Menu, Change menu music, close. The hub log lines above, no black screen.
