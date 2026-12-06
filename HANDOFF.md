# Handoff — Options ring and menu music row — 2026-12-06

## Goal
My Jukebox is last on the Options gamepad ring. Mod Menu is the node before it. The Mod Menu hub has a Change menu music row that opens the menu music playlist.

## Done
- `OptionsPad.insert` and `OptionsMenu.joinPad` put `my_jukebox` last and `mod_menu` just before it. Log: `[options_pad] join name=` with `ring=`.
- `OptionsPadBridge.attach` holds sort x (mod 100000, jukebox 100001) across the join, then restores the drawn x. The current engine still sorts by x.
- Hub row "Change menu music" leaves the hub and opens My Jukebox on playlist `menu_music` (`MusicPlayerUi.showMenuPlaylist`). Log: `[music_player] menu playlist via=jukebox`.
- Closing My Jukebox opened from the Options button shows Options again. Log: `[music_player] close via=options`.
- Fixtures: `OptionsPadFixture` and `HubRowFixture` OK. SWFs copied to `Build\data\ssf2mm`. SSF2 restarted while Responding (pid 51308).

## Not Done / Next
- Open Options and move right. The join log should end with `mod_menu,my_jukebox`.
- Open Mod Menu, move to Change menu music, confirm the playlist screen and header Back.
- `joinPad` name order is in the patch. It is in the played engine only after an engine compile. This session did not run `build.ps1`.

## Key Decisions & Context
- Do not restyle the hub. Quality SelectHand `4d470e5` was not touched.
- The template character name for this pass is Frankie.

## How to Verify
- `tools\build-mod.ps1 mod_menu music_player` (fixtures must print OK).
- In game: `[options_pad] join name=my_jukebox ok=1 ring=` ends with `mod_menu,my_jukebox`.
- `[mod_menu] screen=music via=hub-row` then `[mod_menu] screen=hub via=header-back`.

## Open Questions
- None.
