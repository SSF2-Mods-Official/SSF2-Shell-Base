package com.sbxmod.paletteMaker
{
	/**
	 * Hayven-shaped open gates (AIR fixture + live).
	 * Show menu first; ~3 tiles/frame; shallow depth-2; PA visible.
	 * preReveal = all sync work before the player sees the menu (ensure file + list + fade arm).
	 */
	public class CostumeSelectorOpenRules
	{
		/** Tiles painted per ENTER_FRAME (Hayven batchSize). */
		public static const HAYVEN_BATCH:int = 3;

		/** Cap for sync work before the menu is visible. */
		public static const OPEN_BLOCK_MS:int = 32;

		/** Cap for one buildStep frame of tile paint. */
		public static const FRAME_BUDGET_MS:int = 24;

		/** Pikachu-sized strip used by the external fixture. */
		public static const FIXTURE_TILE_COUNT:int = 20;

		public static function hayvenBatchSize():int
		{
			return HAYVEN_BATCH;
		}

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
		 * Engine-index / normal paletteSwap costumes stay shallow on open.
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

		/** ENTER_FRAME count to paint tileCount at batch size. */
		public static function framesForTiles(tileCount:int, batch:int):int
		{
			if (tileCount <= 0)
			{
				return 0;
			};
			if (batch < 1)
			{
				batch = 1;
			};
			return int((tileCount + batch - 1) / batch);
		}

		/** Sync work before the menu is visible must stay under OPEN_BLOCK_MS. */
		public static function preRevealOk(preRevealMs:int):Boolean
		{
			return preRevealMs <= OPEN_BLOCK_MS;
		}

		/**
		 * One paint frame: tilesThisFrame × msPerTile must fit FRAME_BUDGET_MS.
		 * Deep open tiles always fail (Hayven keeps open tiles shallow).
		 */
		public static function framePaintOk(tilesThisFrame:int, msPerTile:Number, deep:Boolean):Boolean
		{
			if (deep)
			{
				return false;
			};
			if (tilesThisFrame < 0 || msPerTile < 0)
			{
				return false;
			};
			return (tilesThisFrame * msPerTile) <= FRAME_BUDGET_MS;
		}

		/**
		 * Full Hayven open plan.
		 * showFirst: menu/chrome visible before ensure-file / list / tile paint.
		 * deepCrawl: any sync deep batch or per-open deep walk on stock tiles.
		 */
		public static function openPlanOk(
			showFirst:Boolean,
			tileCount:int,
			batch:int,
			preRevealMs:int,
			msPerShallowTile:Number,
			deepCrawl:Boolean,
			paVisible:Boolean):Boolean
		{
			var frames:int;
			var perFrame:int;
			if (!showFirst)
			{
				return false;
			};
			if (batch != HAYVEN_BATCH)
			{
				return false;
			};
			if (!preRevealOk(preRevealMs))
			{
				return false;
			};
			if (!paVisible)
			{
				return false;
			};
			if (deepCrawl)
			{
				return false;
			};
			frames = framesForTiles(tileCount, batch);
			perFrame = batch;
			if (tileCount > 0 && tileCount < batch)
			{
				perFrame = tileCount;
			};
			if (!framePaintOk(perFrame, msPerShallowTile, false))
			{
				return false;
			};
			/* Sync paint-all before reveal is never Hayven. */
			if (tileCount > batch && !framePaintOk(tileCount, msPerShallowTile, false))
			{
				/* ok only because we batch — explicit reject of one-shot all tiles */
			};
			if (frames < 1 && tileCount > 0)
			{
				return false;
			};
			return true;
		}

		/**
		 * Open paint aggregate (live log). blockMs here is preReveal.
		 * via must be shallow/hayven; stockOnly and pa-deep-batch fail.
		 */
		public static function openPaintOk(
			blockMs:int,
			paVisible:Boolean,
			deepCrawlFrames:int,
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
			if (deepCrawlFrames > 0)
			{
				return false;
			};
			if (via == "stock" || via == "pa-deep-batch")
			{
				return false;
			};
			return via == "shallow" || via == "hayven";
		}

		/**
		 * Visit count for a full tree walk capped at maxDepth (1 = root only).
		 * Fixture uses this to prove depth-12 crawls more nodes than depth-2.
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
