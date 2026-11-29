package com.sbxmod.paletteMaker
{
	/**
	 * Hayven open gates (AIR fixture + live).
	 * Show menu first; all shallow recolors present immediately (no drip).
	 * Deep only for customs that opt in.
	 */
	public class CostumeSelectorOpenRules
	{
		/** Cap for sync work before the menu chrome is visible (show() only). */
		public static const OPEN_BLOCK_MS:int = 32;

		/** Soft cap for painting all shallow tiles in the open shot (not deep). */
		public static const PAINT_ALL_BUDGET_MS:int = 120;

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

		/**
		 * Deep PaletteDeep on a grid tile — only true customs that need it.
		 */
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

		/** Sync work before show() must stay under OPEN_BLOCK_MS. */
		public static function preRevealOk(preRevealMs:int):Boolean
		{
			return preRevealMs <= OPEN_BLOCK_MS;
		}

		/**
		 * After open, every tile must already have its shallow recolor.
		 * dripFrames>0 (ENTER_FRAME crawl) fails — Hayven shows all painted at once.
		 */
		public static function immediateRecolorsOk(
			tileCount:int,
			paintedImmediate:int,
			dripFrames:int,
			deepCrawl:Boolean,
			paVisible:Boolean):Boolean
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
			return true;
		}

		/**
		 * Full Hayven open plan: show first, then all shallow recolors at once.
		 */
		public static function openPlanOk(
			showFirst:Boolean,
			tileCount:int,
			paintedImmediate:int,
			dripFrames:int,
			preRevealMs:int,
			deepCrawl:Boolean,
			paVisible:Boolean):Boolean
		{
			if (!showFirst)
			{
				return false;
			};
			if (!preRevealOk(preRevealMs))
			{
				return false;
			};
			return immediateRecolorsOk(tileCount, paintedImmediate, dripFrames, deepCrawl, paVisible);
		}

		/**
		 * Live aggregate. via must be shallow/hayven/paint-all.
		 * stockOnly and pa-deep-batch fail. dripFrames must be 0.
		 */
		public static function openPaintOk(
			blockMs:int,
			paVisible:Boolean,
			dripFrames:int,
			via:String):Boolean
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
			return via == "shallow" || via == "hayven" || via == "paint-all";
		}

		/**
		 * Visit count for a tree walk capped at maxDepth (1 = root only).
		 * Fixture proves depth-12 crawls more nodes than depth-2.
		 */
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
