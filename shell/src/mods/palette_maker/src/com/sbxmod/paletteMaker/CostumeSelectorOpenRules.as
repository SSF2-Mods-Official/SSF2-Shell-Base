package com.sbxmod.paletteMaker
{
	/**
	 * Pure open-budget gates for the costume strip (AIR fixture + live).
	 * Open uses stock-icon recolor only — full PA deep was ~4s on Pikachu.
	 */
	public class CostumeSelectorOpenRules
	{
		/** Legacy below-fold drip budget (unused when stock fills with shells). */
		public static const OPEN_BUDGET_MS:int = 8;

		/** Soft cap for shell-only open tick (labels/tint). */
		public static const OPEN_SHELL_BUDGET_MS:int = 16;

		/**
		 * Max ms for stock-icon recolor of the visible batch in one shot.
		 * PA open path (ms≈4000) must fail instantRecolorOk.
		 */
		public static const INSTANT_RECOLOR_MS:int = 48;

		/** Visible tiles before fade (2 rows × 7). */
		public static const SYNC_SHELL_TILES:int = 14;

		/** Open tile art must be stock icons, not PA deep. */
		public static const TILE_ART_VIA_STOCK:String = "stock";
		public static const TILE_ART_VIA_PA:String = "pa";

		public static function shouldDeferTileArt(onlineImportMode:Boolean):Boolean
		{
			return !onlineImportMode;
		}

		public static function tileArtViaForOpen():String
		{
			return TILE_ART_VIA_STOCK;
		}

		public static function openTickOk(syncArtTiles:int, openMs:int):Boolean
		{
			if (syncArtTiles > 0)
			{
				return false;
			};
			return openMs <= OPEN_SHELL_BUDGET_MS;
		}

		/**
		 * Visible recolors: via=stock, one frame, under INSTANT_RECOLOR_MS.
		 * via=pa or frames&gt;1 or over-budget fails (Pikachu 4314 ms PA path).
		 */
		public static function instantRecolorOk(
			visibleTiles:int,
			recolored:int,
			framesUsed:int,
			ms:int,
			via:String = "stock"):Boolean
		{
			if (visibleTiles < 1)
			{
				return true;
			};
			if (via != TILE_ART_VIA_STOCK)
			{
				return false;
			};
			if (recolored < visibleTiles)
			{
				return false;
			};
			if (framesUsed > 1)
			{
				return false;
			};
			return ms <= INSTANT_RECOLOR_MS;
		}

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
