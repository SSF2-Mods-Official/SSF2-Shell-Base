package com.mcleodgaming.ssf2.util
{
	/**
	 * Pure pick-ready gates (AIR fixture + live). Stock _charselect resolves must never
	 * arm expansion PA refresh — that froze Versus CSS (mario/null storm).
	 */
	public class ExpansionPickReadyRules
	{
		/**
		 * OG cast roster ids (lowercase). Pack folders must never alias these —
		 * live bug: expansions/character/Tails with info.json id=silver stole silver
		 * and made vanilla Tails resolve Silver assets.
		 */
		private static const VANILLA_IDS:Object = {
			mario:1, luigi:1, peach:1, bowser:1, yoshi:1, wario:1, waluigi:1, donkeykong:1,
			link:1, zelda:1, sheik:1, ganondorf:1, gameandwatch:1, pikachu:1, jigglypuff:1,
			pichu:1, lucario:1, kirby:1, dedede:1, metaknight:1, bandanadee:1, fox:1, falco:1,
			krystal:1, samus:1, zamus:1, captainfalcon:1, ness:1, marth:1, pit:1, isaac:1,
			chibirobo:1, sonic:1, tails:1, megaman:1, ryu:1, pacman:1, lloyd:1, simon:1,
			bomberman:1, blackmage:1, sora:1, rayman:1, goku:1, luffy:1, naruto:1, ichigo:1,
			sandbag:1, gigabowser:1
		};

		/** True for vanilla/OG cast ids (case-insensitive). */
		public static function isVanillaRosterId(rosterId:String):Boolean
		{
			var key:String;
			if (!rosterId)
			{
				return false;
			};
			key = String(rosterId).toLowerCase();
			return Boolean(VANILLA_IDS[key]);
		}

		/**
		 * Vanilla Tails must resolve Tails symbols, never Silver (or any other pack).
		 * Fails when a pack folder alias would hijack the stock id.
		 */
		public static function tailsNotSilverOk(
			tailsIsVanilla:Boolean,
			packFolderForTails:Boolean,
			resolvedLibraryId:String):Boolean
		{
			var resolved:String;
			if (!tailsIsVanilla)
			{
				return true;
			};
			if (packFolderForTails)
			{
				return false;
			};
			resolved = resolvedLibraryId ? String(resolvedLibraryId).toLowerCase() : "";
			if (resolved == "silver" || resolved.indexOf("silver") == 0)
			{
				return false;
			};
			return resolved == "" || resolved == "tails";
		}

		/**
		 * Duplicate pack ids (Silver folder, then Tails folder both Id=silver):
		 * keep the first path. Empty existing yields the incoming path.
		 */
		public static function firstPackPath(existing:String, incoming:String):String
		{
			if (existing && String(existing).length > 0)
			{
				return String(existing);
			};
			return incoming ? String(incoming) : "";
		}

		/** Roster ids that are never expansion packs. */
		public static function isStockOrJunkId(rosterId:String):Boolean
		{
			if (!rosterId || rosterId == "null" || rosterId == "undefined")
			{
				return true;
			};
			if (rosterId == "random" || rosterId == "cxp" || rosterId == "xp")
			{
				return true;
			};
			/* Engine size-ref / fallback clips changePic may request. */
			if (rosterId == "mario" || rosterId == "rand" || rosterId == "blankmc")
			{
				return true;
			};
			/* Full OG cast — packFolderPath / getLibraryMC must not treat these as packs. */
			if (isVanillaRosterId(rosterId))
			{
				return true;
			};
			return false;
		}

		/**
		 * True only when this pick should load pack announcer + charselect + refresh.
		 * hasPackFolder: index notePackFolder / folderNativePath resolved a real folder.
		 */
		public static function shouldArmPick(rosterId:String, hasPackFolder:Boolean):Boolean
		{
			if (isStockOrJunkId(rosterId))
			{
				return false;
			};
			return Boolean(hasPackFolder);
		}

		/** Arm PA waiter / refresh at most once per roster id per session. */
		public static function shouldArmPaWaiter(alreadyArmed:Boolean, paReady:Boolean):Boolean
		{
			if (alreadyArmed)
			{
				return false;
			};
			/* Cold or warm: one refresh path is enough; warm still needs one changePic. */
			return true;
		}

		/**
		 * What changePic should park for expansionNum &lt; 0 (mapped roster id).
		 * Returns "folder" | "library" | "mario" | "empty".
		 * Expansion packs must NEVER resolve to "mario" (that was the live bug).
		 */
		public static function mappedPickPaSurface(
			hasFolderPa:Boolean,
			hasLibraryMc:Boolean,
			isExpansion:Boolean):String
		{
			if (hasFolderPa)
			{
				return "folder";
			};
			if (hasLibraryMc)
			{
				return "library";
			};
			if (isExpansion)
			{
				return "empty";
			};
			return "mario";
		}

		/** Pack pick HUD: display name must be non-empty (not blank / not junk). */
		public static function hudNameOk(displayName:String):Boolean
		{
			var s:String;
			if (!displayName)
			{
				return false;
			};
			s = displayName.replace(/^\s+|\s+$/g, "");
			if (!s || s == "null" || s == "undefined")
			{
				return false;
			};
			return true;
		}

		/**
		 * Pack pick HUD: series badge must not be the default smash_symbol / empty.
		 * Stock may keep smash_symbol; expansions must use pack seriesIcon (or blit).
		 */
		public static function hudSeriesOk(seriesIcon:String):Boolean
		{
			var s:String;
			if (!seriesIcon)
			{
				return false;
			};
			s = seriesIcon.replace(/^\s+|\s+$/g, "");
			if (!s || s == "null" || s == "undefined" || s == "smash_symbol")
			{
				return false;
			};
			return true;
		}

		/**
		 * After a costume step: expansion PA surface must not be mario.
		 * Stock may still use mario fallback.
		 */
		public static function costumePaOk(isExpansion:Boolean, surface:String):Boolean
		{
			if (!isExpansion)
			{
				return true;
			};
			return surface != "mario";
		}

		/**
		 * Select / costume switch: expansion with costume&gt;0 must have recolor applied
		 * and must not land Mario. Stock may keep Mario / skip apply.
		 */
		public static function costumeApplyOk(
			isExpansion:Boolean,
			surface:String,
			costumeId:int,
			applied:Boolean):Boolean
		{
			if (!isExpansion)
			{
				return true;
			};
			if (surface == "mario")
			{
				return false;
			};
			if (costumeId > 0 && !applied)
			{
				return false;
			};
			return true;
		}

		/**
		 * Exact-RGB remap on a BitmapData (folder PA path). Returns hit count.
		 * Live apply uses ExpansionSelectBake.paintCostumeOntoBd — same rule.
		 */
		public static function remapPaBitmapExact(
			bmd:*,
			colors:Array,
			replacements:Array):int
		{
			var map:Object;
			var i:int;
			var w:int;
			var h:int;
			var x:int;
			var y:int;
			var px:uint;
			var rgb:uint;
			var hits:int;
			if (!bmd || !colors || !replacements)
			{
				return 0;
			};
			map = {};
			i = 0;
			while (i < colors.length && i < replacements.length)
			{
				map[uint(colors[i]) & 0xFFFFFF] = uint(replacements[i]) & 0xFFFFFF;
				i++;
			};
			hits = 0;
			w = int(bmd.width);
			h = int(bmd.height);
			y = 0;
			while (y < h)
			{
				x = 0;
				while (x < w)
				{
					px = uint(bmd.getPixel32(x, y));
					rgb = px & 0xFFFFFF;
					if (map.hasOwnProperty(rgb))
					{
						bmd.setPixel32(x, y, (px & 0xFF000000) | uint(map[rgb]));
						hits++;
					};
					x++;
				};
				y++;
			};
			return hits;
		}

		/** Folder PA costume apply must change pixels (not filters-only). */
		public static function costumeBitmapRecolorOk(
			beforeArgb:uint,
			afterArgb:uint,
			hits:int):Boolean
		{
			if (hits < 1)
			{
				return false;
			};
			return beforeArgb != afterArgb;
		}
	}
}
