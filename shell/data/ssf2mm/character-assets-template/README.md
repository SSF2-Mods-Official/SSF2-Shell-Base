# Character assets template

Shareable pack: `_Template Character/` — same parts as a full expansion character (e.g. `hero`).

```
_Template Character/
  Template_Character.swf   # you add
  announcer.mp3            # CSS callout (replace)
  info.json
  costumes.json            # 10 costume slots (edit)
  assets/
    select.png
    charselect.png
    series_icon.png
    stock.png
    classic.png
    allstar.png
    trophy.png
  README.md
```

No `select_src.png` in the shareable pack when `stock.png` ships — stock temp is only needed without stock. Soft extract may write `select_src` during bake.