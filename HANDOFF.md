# Handoff — roster columns grow with the icon count — 2026-12-06

## Goal
Large CSS rosters use more than 14 columns so each icon stays as large as the 588 by 216 box allows. Vanilla rosters stay at 14.

## Done
- `GridRows.rosterCols` picks the column count. 150 is 8 rows by 20, cell about 27. 120 grows past 14. 49 stays at 14.
- Edit CSS log for the live page: `grid grow cols=16 rows=6 cell=36 n=93`, then `grid rows=6 cols=16`.
- `RosterColsFixture` is OK. `menu_editor.swf` is 82546 bytes. Window was Responding.

## Not Done / Next
- None for column growth.

## How to Verify
- Open Edit CSS. The grow line has cols above 14 when N is past a vanilla page.
