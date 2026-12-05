package com.mcleodgaming.ssf2.util
{
	import flash.display.*;
	import flash.geom.*;
	import ssf2mm.shared.EngineRefs;

	/**
	 * select.png bust recolor: exact-RGB palette map + costume AdjustColor bake.
	 * Extracted from ExpansionSelectFromHead so the ensure path stays readable.
	 */
	public class ExpansionSelectBake
	{
		/**
		 * Live CSS player-box PA: remap a folder BitmapData clone with costume
		 * paletteSwapPA (body if PA empty) + AdjustColor bake. Mutates `bd`.
		 * @return { hits:int, hs:Boolean, changed:Boolean }
		 */
		public static function paintCostumeOntoBd(bd:BitmapData, costume:Object):Object
		{
			var pal:Object;
			var hits:int;
			var hs:Boolean;
			var UtilsCls:*;
			if (!bd)
			{
				return { hits:0, hs:false, changed:false };
			};
			if (!costume)
			{
				return { hits:0, hs:false, changed:false };
			};
			pal = null;
			if (costume.paletteSwapPA && costume.paletteSwapPA.colors is Array
				&& (costume.paletteSwapPA.colors as Array).length > 0)
			{
				pal = costume.paletteSwapPA;
			}
			else if (costume.paletteSwap && costume.paletteSwap.colors is Array
				&& (costume.paletteSwap.colors as Array).length > 0)
			{
				pal = costume.paletteSwap;
			};
			hits = pal ? applyExactRgbMap(bd, pal) : 0;
			hs = false;
			UtilsCls = EngineRefs.Utils;
			if (UtilsCls && ("setColorFilter" in UtilsCls) && costumeHasAdjust(costume))
			{
				hs = applyCostumeAdjustToBd(bd, costume, UtilsCls);
			};
			return { hits:hits, hs:hs, changed:(hits > 0 || hs) };
		}

		/**
		 * select.png PA: clone natural chip BD, exact-RGB palette map, then costume
		 * AdjustColor (hue/sat/…) via Utils.setColorFilter — same order as
		 * setColorFilterCharacter (filter on remapped pixels). Buu base is
		 * hue:-40 saturation:-50 on top of paletteSwapPA.
		 */
		public static function paintChipExactMap(
			natural:BitmapData, packId:String):BitmapData
		{
			var RM:*;
			var UtilsCls:*;
			var costume:Object;
			var pal:Object;
			var chose:String;
			var bd:BitmapData;
			var hits:int;
			var hs:Boolean;
			if (!natural || !packId)
			{
				return null;
			};
			RM = EngineRefs.ssf2("util.ResourceManager");
			costume = (RM && ("getCostume" in RM))
				? RM.getCostume(packId, null, -1) as Object
				: null;
			pal = null;
			chose = "none";
			if (costume)
			{
				if (costume.paletteSwapPA && costume.paletteSwapPA.colors is Array
					&& (costume.paletteSwapPA.colors as Array).length > 0)
				{
					pal = costume.paletteSwapPA;
					chose = "pa";
				}
				else if (costume.paletteSwap && costume.paletteSwap.colors is Array
					&& (costume.paletteSwap.colors as Array).length > 0)
				{
					pal = costume.paletteSwap;
					chose = "body";
				};
			};
			ExpansionSelectFromHead.logBake(
				"pa_recolor id=" + packId
				+ " body=" + paletteDiffStats(costume ? costume.paletteSwap : null)
				+ " pa=" + paletteDiffStats(costume ? costume.paletteSwapPA : null)
				+ " chose=" + chose
				+ " hue=" + costumeAdjustField(costume, "hue")
				+ " sat=" + costumeAdjustField(costume, "saturation"));
			if (!pal && !costumeHasAdjust(costume))
			{
				ExpansionSelectFromHead.logBake("pa_recolor id=" + packId + " err=no-pal");
				return null;
			};
			bd = null;
			hs = false;
			try
			{
				bd = natural.clone();
				hits = pal ? applyExactRgbMap(bd, pal) : 0;
				UtilsCls = EngineRefs.Utils;
				if (UtilsCls && ("setColorFilter" in UtilsCls) && costumeHasAdjust(costume))
				{
					hs = applyCostumeAdjustToBd(bd, costume, UtilsCls);
				};
				ExpansionSelectFromHead.logBake(
					"pa_recolor id=" + packId
					+ " pairs=" + (pal && pal.colors is Array
						? (pal.colors as Array).length
						: 0)
					+ " hits=" + hits
					+ " hs=" + (hs ? "1" : "0")
					+ " via=map-hs");
				if (hits < 1 && !hs)
				{
					try { bd.dispose(); } catch (d0:*) {}
					return null;
				};
				ExpansionSelectFromHead.logBake("pa_draw src=map-hs via=chip-map-hs");
				return bd;
			}
			catch (err:*)
			{
				ExpansionSelectFromHead.logBake("pa_recolor id=" + packId + " err=" + err);
				if (bd)
				{
					try { bd.dispose(); } catch (d1:*) {}
				};
				return null;
			};
		}

		private static function costumeAdjustField(costume:Object, key:String):String
		{
			if (!costume || !(key in costume) || costume[key] == null)
			{
				return "0";
			};
			return String(costume[key]);
		}

		private static function costumeHasAdjust(costume:Object):Boolean
		{
			if (!costume)
			{
				return false;
			};
			return Number(costume.hue || 0) != 0
				|| Number(costume.saturation || 0) != 0
				|| Number(costume.brightness || 0) != 0
				|| Number(costume.contrast || 0) != 0;
		}

		private static function applyCostumeAdjustToBd(
			bd:BitmapData, costume:Object, UtilsCls:*):Boolean
		{
			var bmp:Bitmap;
			var wrap:Sprite;
			var out:BitmapData;
			if (!bd || !costume || !UtilsCls)
			{
				return false;
			};
			bmp = new Bitmap(bd);
			wrap = new Sprite();
			wrap.addChild(bmp);
			try
			{
				UtilsCls.setColorFilter(wrap, costume);
			}
			catch (cfErr:*)
			{
				return false;
			};
			if (!wrap.filters || wrap.filters.length < 1)
			{
				return false;
			};
			out = new BitmapData(bd.width, bd.height, true, 0);
			try
			{
				out.draw(wrap);
				bd.copyPixels(out, out.rect, new Point(0, 0));
			}
			catch (drErr:*)
			{
				try { out.dispose(); } catch (d2:*) {}
				return false;
			};
			try { out.dispose(); } catch (d3:*) {}
			return true;
		}

		/** Max per-channel delta for soft match when exact RGB misses (8× SWF AA). */
		private static const NEAR_RGB_SLACK:int = 12;

		private static function applyExactRgbMap(bd:BitmapData, pal:Object):int
		{
			var colors:Array;
			var reps:Array;
			var map:Object;
			var srcList:Array;
			var i:int;
			var src:uint;
			var dst:uint;
			var srcRgb:uint;
			var x:int;
			var y:int;
			var px:uint;
			var rgb:uint;
			var a:uint;
			var hits:int;
			var near:int;
			var w:int;
			var h:int;
			var best:uint;
			var bestD:int;
			var d:int;
			var pr:int;
			var pg:int;
			var pb:int;
			var sr:int;
			var sg:int;
			var sb:int;
			var j:int;
			var cand:uint;
			if (!bd || !pal || !(pal.colors is Array) || !(pal.replacements is Array))
			{
				return 0;
			};
			colors = pal.colors as Array;
			reps = pal.replacements as Array;
			map = {};
			srcList = [];
			for (i = 0; i < colors.length && i < reps.length; i++)
			{
				src = uint(colors[i]);
				dst = uint(reps[i]);
				srcRgb = src & 0x00FFFFFF;
				if (srcRgb == (dst & 0x00FFFFFF))
				{
					continue;
				};
				map[srcRgb] = dst;
				srcList.push(srcRgb);
			};
			hits = 0;
			near = 0;
			w = bd.width;
			h = bd.height;
			for (y = 0; y < h; y++)
			{
				for (x = 0; x < w; x++)
				{
					px = bd.getPixel32(x, y);
					a = (px >> 24) & 0xFF;
					if (a < 8)
					{
						continue;
					};
					rgb = px & 0x00FFFFFF;
					if (map[rgb] !== undefined)
					{
						dst = uint(map[rgb]);
						if (((dst >> 24) & 0xFF) != 0)
						{
							a = (dst >> 24) & 0xFF;
						};
						bd.setPixel32(x, y, (a << 24) | (dst & 0x00FFFFFF));
						hits++;
						continue;
					};
					// Soft match for AA fringe — keep mask alpha.
					pr = (rgb >> 16) & 0xFF;
					pg = (rgb >> 8) & 0xFF;
					pb = rgb & 0xFF;
					bestD = 9999;
					best = 0;
					for (j = 0; j < srcList.length; j++)
					{
						cand = uint(srcList[j]);
						sr = (cand >> 16) & 0xFF;
						sg = (cand >> 8) & 0xFF;
						sb = cand & 0xFF;
						d = Math.abs(pr - sr) + Math.abs(pg - sg) + Math.abs(pb - sb);
						if (d < bestD)
						{
							bestD = d;
							best = cand;
						};
					};
					if (bestD > NEAR_RGB_SLACK * 3 || map[best] === undefined)
					{
						continue;
					};
					dst = uint(map[best]);
					if (((dst >> 24) & 0xFF) != 0)
					{
						a = (dst >> 24) & 0xFF;
					};
					bd.setPixel32(x, y, (a << 24) | (dst & 0x00FFFFFF));
					hits++;
					near++;
				};
			};
			if (near > 0)
			{
				ExpansionSelectFromHead.logBake(
					"pa_recolor near=" + near + " slack=" + NEAR_RGB_SLACK);
			};
			return hits;
		}

		/** n=total pairs, diff=source≠replacement (real remaps). */
		private static function paletteDiffStats(block:Object):String
		{
			var colors:Array;
			var reps:Array;
			var i:int;
			var diff:int;
			if (!block || !(block.colors is Array))
			{
				return "0/0";
			};
			colors = block.colors as Array;
			reps = (block.replacements is Array) ? block.replacements as Array : [];
			diff = 0;
			for (i = 0; i < colors.length; i++)
			{
				if (i >= reps.length || colors[i] !== reps[i])
				{
					diff++;
				};
			};
			return String(colors.length) + "/" + String(diff);
		}
	}
}