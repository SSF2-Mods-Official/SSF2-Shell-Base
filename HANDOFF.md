# Handoff — CSS pages and next button — 2026-12-06

## Goal
Each CSS page keeps its own characters, and the next button uses `nextpage.png`.

## Done
- Next button loads `Build\data\ssf2mm\templates\nextpage.png`. Log: `next page art via=nextpage.png`.
- `GridRows.keepOwnPages` drops a character from later pages. `writePages` logs that page's count: `ids=116 own=116,6` and `ids=6 own=116,6`.
- The next clip is stored on `CharMCHash`. Log: `roster load hide hash=116 need=116`.
- Fixture `CssPagesFixture` OK. `menu_editor.swf` is 83174 bytes. Window stayed Responding.

## Not Done / Next
- None for this report.

## How to Verify
- Open a 2-page CSS and press next. `writePages` `own=` must differ per page. The mask hides.
