package com.sbxmod.paletteMaker
{
	/**
	 * Hayven open gates (AIR fixture + live).
	 * Show first; all live PA+stock tiles under budget; real labels; no broken bitmap-cache art.
	 */
	public class CostumeSelectorOpenRules
	{
		public static const OPEN_BLOCK_MS:int = 32;

		/** Paint-all budget (~500ms Hayven-like; fixture rejects multi-second). */
		public static const PAINT_ALL_BUDGET_MS:int = 500;

		public static const FIXTURE_TILE_COUNT:int = 20;

		public static const DEFAULT_LABEL:String = "In-Game";

		/** Broken art path — fixture rejects this via. */
		public static const ART_VIA_BITMAP_CACHE:String = "bitmap-cache";

		public static const ART_VIA_LIVE:String = "live-mc";

		/**
		 * Stock/engine row: share palette refs. Never write profile:undefined
		 * (that becomes the label string "undefined").
		 */
		public static function tagEngineCostume(costume:Object, gameIndex:int):Object
		{
			var tagged:Object;
			var label:String;
			if (!costume)
			{
				return { _gameCostumeIndex: gameIndex };
			};
			tagged = {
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
			if (costume.info != null && costume.info !== undefined)
			{
				tagged.info = costume.info;
			};
			if (costume.character != null && costume.character !== undefined)
			{
				tagged.character = costume.character;
			};
			label = tileCostumeLabel(costume);
			if (label && label != DEFAULT_LABEL)
			{
				tagged.profile = label;
			}
			else if (costume.profile != null && costume.profile !== undefined && String(costume.profile).length > 0
				&& String(costume.profile) != "undefined" && String(costume.profile) != "null")
			{
				tagged.profile = String(costume.profile);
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

		/** Display name for a tile — never the literal "undefined". */
		public static function tileCostumeLabel(costume:Object):String
		{
			var name:String;
			if (!costume)
			{
				return DEFAULT_LABEL;
			};
			name = "";
			if (costume.profile != null && costume.profile !== undefined)
			{
				name = String(costume.profile);
			};
			if (!name || name == "undefined" || name == "null")
			{
				name = "";
			};
			if (!name && costume.info != null && costume.info !== undefined)
			{
				name = String(costume.info);
				if (name.indexOf(" by ") > 0)
				{
					name = name.substring(0, name.indexOf(" by "));
				};
			};
			if (!name || name == "undefined" || name == "null")
			{
				return DEFAULT_LABEL;
			};
			return name;
		}

		public static function tileLabelOk(label:String):Boolean
		{
			if (!label || label.length < 1)
			{
				return false;
			};
			if (label == "undefined" || label == "null")
			{
				return false;
			};
			return true;
		}

		/**
		 * PA must be present; artVia must be live-mc (not bitmap-cache).
		 * stockPlaced: stock icon was parented into ph2 (Hayven placement).
		 */
		public static function tileArtOk(paVisible:Boolean, stockPlaced:Boolean, artVia:String):Boolean
		{
			if (!paVisible)
			{
				return false;
			};
			if (!stockPlaced)
			{
				return false;
			};
			if (artVia == ART_VIA_BITMAP_CACHE)
			{
				return false;
			};
			return artVia == ART_VIA_LIVE || artVia == "shallow" || artVia == "hayven";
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
			paintMs:int = 0,
			labelsOk:Boolean = true,
			artOk:Boolean = true):Boolean
		{
			if (!showFirst)
			{
				return false;
			};
			if (!preRevealOk(preRevealMs))
			{
				return false;
			};
			if (!labelsOk || !artOk)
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
			if (via == "stock" || via == "pa-deep-batch" || via == "drip" || via == ART_VIA_BITMAP_CACHE)
			{
				return false;
			};
			if ((via == "paint-all" || via == "hayven" || via == "shallow" || via == ART_VIA_LIVE)
				&& !paintAllBudgetOk(paintMs))
			{
				return false;
			};
			return via == "shallow" || via == "hayven" || via == "paint-all" || via == ART_VIA_LIVE;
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
