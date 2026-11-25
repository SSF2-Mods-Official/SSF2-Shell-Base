# Character pack template

Layout matches a complete expansion pack (same parts as `hero`), minus bake intermediates soft extract can refill.

1. Copy `_Template Character` into `expansions/character/` (or use the zip).
2. Add your fighter SWF as `Template_Character.swf` (or change `info.json` `id` / SWF name together).
3. Set `info.json` `name` to the CSS display name (spaces OK).
4. Replace PNGs under `assets/` — keep the same filenames.
5. Replace pack-root `announcer.mp3` with your CSS callout.
6. Edit `costumes.json` hue / palette slots (10 slots included as a starting shape).

`select_src.png` is optional: with `stock.png` present it is not needed for HUD stock. Soft extract / select-from-head may write it when baking.