package com.sbxmod.paletteMaker
{
	/**
	 * Hayven open gates (AIR fixture + live).
	 * Show menu first; all shallow recolors present immediately under a tight paint budget.
	 * Deep only for customs that opt in.
	 */
	public class CostumeSelectorOpenRules
	{
		/** Cap for sync work before the menu chrome is visible (show() only). */
		public static const OPEN_BLOCK_MS:int = 32;

		/** Cap for painting all shallow tiles in the open shot (hundreds of ms, not multi-second). */
		public static const PAINT_ALL_BUDGET_MS:int = 500;

		/** Pikachu-sized strip used by the external fixture. */
		public static const FIXTURE_TILE_COUNT:int = 20;

		/**
		 * Stock/engine row for the grid: share palette array refs (Hayven).
		 * Do not Utils.cloneObject — that deep-copies every palette on open.
		 */
		public static function tagEngineCostume(costume:Object, gameIndex:int):Object
		{
			var tagged:Object;
			if (!costume)
			{
				return { _gameCostumeIndex: gameIndex };
			};
			tagged = {
				profile: costume.profile,
				info: costume.info,
				character: costume.character,
				base: costume.base,
				team: costume.team,
				metal: costume.metal,
				cssTeam: costume.cssTeam,
				hue: costume.hue,
				saturation: costume.saturation,
				brightness: costume.brightness,
				contrast: costume.contrast,
				paletteSwap: costume.paletteSwap,
				paletteSwapPA: costume.paletteSwapPA,
				_gameCostumeIndex: gameIndex
			};
			if (costume.noRecolor)
			{
				tagged.noRecolor = true;
			};
			if (costume.deepPreview === true)
			{
				tagged.deepPreview = true;
			};
			if (costume.forceDeepTile === true)
			{
				tagged.forceDeepTile = true;
			};
			return tagged;
		}

		public static function needsDeepTilePaint(costume:Object):Boolean
		{
			if (!costume)
			{
				return false;
			};
			if (costume.deepPreview === true || costume.forceDeepTile === true)
			{
				return true;
			};
			return false;
		}

		public static function preRevealOk(preRevealMs:int):Boolean
		{
			return preRevealMs <= OPEN_BLOCK_MS;
		}

		public static function paintAllBudgetOk(paintMs:int):Boolean
		{
			return paintMs >= 0 && paintMs <= PAINT_ALL_BUDGET_MS;
		}

		/**
		 * All tiles painted at open, no drip, PA on, paintMs under budget.
		 */
		public static function immediateRecolorsOk(
			tileCount:int,
			paintedImmediate:int,
			dripFrames:int,
			deepCrawl:Boolean,
			paVisible:Boolean,
			paintMs:int = 0):Boolean
		{
			if (tileCount < 0 || paintedImmediate < 0)
			{
				return false;
			};
			if (tileCount > 0 && paintedImmediate < tileCount)
			{
				return false;
			};
			if (dripFrames > 0)
			{
				return false;
			};
			if (deepCrawl)
			{
				return false;
			};
			if (tileCount > 0 && !paVisible)
			{
				return false;
			};
			if (!paintAllBudgetOk(paintMs))
			{
				return false;
			};
			return true;
		}

		public static function openPlanOk(
			showFirst:Boolean,
			tileCount:int,
			paintedImmediate:int,
			dripFrames:int,
			preRevealMs:int,
			deepCrawl:Boolean,
			paVisible:Boolean,
			paintMs:int = 0):Boolean
		{
			if (!showFirst)
			{
				return false;
			};
			if (!preRevealOk(preRevealMs))
			{
				return false;
			};
			return immediateRecolorsOk(tileCount, paintedImmediate, dripFrames, deepCrawl, paVisible, paintMs);
		}

		public static function openPaintOk(
			blockMs:int,
			paVisible:Boolean,
			dripFrames:int,
			via:String,
			paintMs:int = 0):Boolean
		{
			if (!preRevealOk(blockMs))
			{
				return false;
			};
			if (!paVisible)
			{
				return false;
			};
			if (dripFrames > 0)
			{
				return false;
			};
			if (via == "stock" || via == "pa-deep-batch" || via == "drip")
			{
				return false;
			};
			if ((via == "paint-all" || via == "hayven" || via == "shallow") && !paintAllBudgetOk(paintMs))
			{
				return false;
			};
			return via == "shallow" || via == "hayven" || via == "paint-all";
		}

		public static function treeVisitCount(branching:int, height:int, maxDepth:int):int
		{
			return treeVisitCountAt(branching, height, maxDepth, 1);
		}

		private static function treeVisitCountAt(branching:int, height:int, maxDepth:int, depth:int):int
		{
			var i:int;
			var n:int;
			if (depth > maxDepth || height < 0)
			{
				return 0;
			};
			n = 1;
			if (height == 0 || depth == maxDepth)
			{
				return n;
			};
			for (i = 0; i < branching; i++)
			{
				n += treeVisitCountAt(branching, height - 1, maxDepth, depth + 1);
			};
			return n;
		}
	}
}
