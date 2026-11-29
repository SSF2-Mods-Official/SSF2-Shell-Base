package com.sbxmod.paletteMaker
{
	/**
	 * Pure open-budget gates for the costume strip (AIR fixture + live).
	 * Sync work on open is shells/labels only; PA art fills under OPEN_BUDGET_MS.
	 */
	public class CostumeSelectorOpenRules
	{
		/** Max ms of fillCostumeTileArt work per ENTER_FRAME. */
		public static const OPEN_BUDGET_MS:int = 8;

		/** Soft cap for shell-only open tick (labels/tint; no PA). Live shells ≈9 ms. */
		public static const OPEN_SHELL_BUDGET_MS:int = 16;

		/** Shell tiles painted sync before fade (2 rows × 7). */
		public static const SYNC_SHELL_TILES:int = 14;

		/**
		 * Local / CSS opens defer PA art. Vault online import keeps its own catch-up path.
		 */
		public static function shouldDeferTileArt(onlineImportMode:Boolean):Boolean
		{
			return !onlineImportMode;
		}

		/**
		 * Open tick must not sync-recolor PA. Shell ms may exceed OPEN_BUDGET_MS
		 * but stays under OPEN_SHELL_BUDGET_MS.
		 */
		public static function openTickOk(syncArtTiles:int, openMs:int):Boolean
		{
			if (syncArtTiles > 0)
			{
				return false;
			};
			return openMs <= OPEN_SHELL_BUDGET_MS;
		}

		/** How many shell tiles to paint sync before reveal. */
		public static function syncShellCount(totalCostumes:int):int
		{
			if (totalCostumes < 1)
			{
				return 0;
			};
			if (totalCostumes < SYNC_SHELL_TILES)
			{
				return totalCostumes;
			};
			return SYNC_SHELL_TILES;
		}
	}
}
