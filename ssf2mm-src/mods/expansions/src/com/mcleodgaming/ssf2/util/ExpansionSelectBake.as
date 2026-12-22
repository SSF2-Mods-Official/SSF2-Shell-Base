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
			natural:BitmapData, packId:String, displayName:String = null, sourceCharId:String = null):BitmapData
		{
			var RM:*;
			var UtilsCls:*;
			var costume:Object;
			var pal:Object;
			var chose:String;
			var fallbackChar:String;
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
			fallbackChar = "";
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
			if (!pal && !costumeHasAdjust(costume) && RM && sourceCharId && sourceCharId != packId)
			{
				var srcCostume:Object = null;
				try { srcCostume = RM.getCostume(sourceCharId, null, -1) as Object; } catch (scErr:*) { srcCostume = null; };
				if (srcCostume)
				{
					if (srcCostume.paletteSwapPA && srcCostume.paletteSwapPA.colors is Array
						&& (srcCostume.paletteSwapPA.colors as Array).length > 0)
					{
						costume = srcCostume;
						pal = srcCostume.paletteSwapPA;
						chose = "pa";
						fallbackChar = sourceCharId;
					}
					else if (srcCostume.paletteSwap && srcCostume.paletteSwap.colors is Array
						&& (srcCostume.paletteSwap.colors as Array).length > 0)
					{
						costume = srcCostume;
						pal = srcCostume.paletteSwap;
						chose = "body";
						fallbackChar = sourceCharId;
					}
					else if (costumeHasAdjust(srcCostume))
					{
						costume = srcCostume;
						fallbackChar = sourceCharId;
					};
				};
			};
			if (!pal && !costumeHasAdjust(costume) && RM && displayName)
			{
				var fb:Object = findBaseCostumeByDisplayName(RM, packId, displayName);
				if (fb)
				{
					costume = fb.costume;
					fallbackChar = String(fb.id || "");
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
			};
			ExpansionSelectFromHead.logBake(
				"pa_recolor id=" + packId
				+ (fallbackChar ? (" fallback_char=" + fallbackChar) : "")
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

		private static function findBaseCostumeByDisplayName(
			RM:*, packId:String, displayName:String):Object
		{
			var target:String = String(displayName || "").replace(/^\s+|\s+$/g, "").toLowerCase();
			if (!target || !RM || !("getCostume" in RM) || !("getResourceByID" in RM))
			{
				return null;
			};
			var mappingsRes:* = null;
			try { mappingsRes = RM["getResourceByID"]("mappings"); } catch (mrErr:*) { return null; };
			if (!mappingsRes)
			{
				return null;
			};
			var meta:Object = null;
			try { meta = mappingsRes.getProp("metadata"); } catch (mdErr:*) { return null; };
			if (!meta || !meta.character)
			{
				return null;
			};
			var chars:Object = meta.character;
			var vanillaHits:Array = [];
			var otherHits:Array = [];
			var cid:String;
			var entry:Object;
			var entryName:String;
			for (cid in chars)
			{
				if (!cid || cid == packId)
				{
					continue;
				};
				entry = chars[cid];
				if (!entry || !entry.name)
				{
					continue;
				};
				entryName = String(entry.name).replace(/^\s+|\s+$/g, "").toLowerCase();
				if (entryName != target)
				{
					continue;
				};
				if (entry.expansion || entry.isExpansion)
				{
					otherHits.push(cid);
				}
				else
				{
					vanillaHits.push(cid);
				};
			};
			var ordered:Array = vanillaHits.concat(otherHits);
			var i:int;
			var candId:String;
			var c:Object;
			var hasPal:Boolean;
			for (i = 0; i < ordered.length; i++)
			{
				candId = String(ordered[i]);
				c = null;
				try { c = RM.getCostume(candId, null, -1) as Object; } catch (gcErr:*) { c = null; };
				if (!c)
				{
					continue;
				};
				hasPal = Boolean(
					(c.paletteSwapPA && c.paletteSwapPA.colors is Array && (c.paletteSwapPA.colors as Array).length > 0)
					|| (c.paletteSwap && c.paletteSwap.colors is Array && (c.paletteSwap.colors as Array).length > 0)
					|| costumeHasAdjust(c));
				if (hasPal)
				{
					return { id:candId, costume:c };
				};
			};
			return null;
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

		/** Max per-channel delta for soft match when exact RGB misses (AA rounding only). */
		private static const NEAR_RGB_SLACK:int = 4;

		private static function applyExactRgbMap(bd:BitmapData, pal:Object):int
		{
			var colors:Array;
			var reps:Array;
			var map:Object;
			var resolved:Object;
			var srcR:Vector.<int>;
			var srcG:Vector.<int>;
			var srcB:Vector.<int>;
			var srcDst:Vector.<uint>;
			var srcCount:int;
			var i:int;
			var src:uint;
			var dst:uint;
			var srcRgb:uint;
			var pixels:Vector.<uint>;
			var len:int;
			var idx:int;
			var px:uint;
			var rgb:uint;
			var a:uint;
			var hits:int;
			var near:int;
			var bestDst:uint;
			var bestD:int;
			var d:int;
			var pr:int;
			var pg:int;
			var pb:int;
			var dr:int;
			var dg:int;
			var db:int;
			var j:int;
			var slack3:int;
			var cached:*;
			if (!bd || !pal || !(pal.colors is Array) || !(pal.replacements is Array))
			{
				return 0;
			};
			colors = pal.colors as Array;
			reps = pal.replacements as Array;
			map = {};
			srcR = new Vector.<int>();
			srcG = new Vector.<int>();
			srcB = new Vector.<int>();
			srcDst = new Vector.<uint>();
			for (i = 0; i < colors.length && i < reps.length; i++)
			{
				src = uint(colors[i]);
				dst = uint(reps[i]);
				srcRgb = src & 0x00FFFFFF;
				if (srcRgb == (dst & 0x00FFFFFF))
				{
					// Protect identity palette entries (e.g. skin tones) from being stolen by near-match.
					if (map[srcRgb] === undefined)
					{
						map[srcRgb] = -2;
					};
					continue;
				};
				if (map[srcRgb] === undefined)
				{
					srcR.push((srcRgb >> 16) & 0xFF);
					srcG.push((srcRgb >> 8) & 0xFF);
					srcB.push(srcRgb & 0xFF);
					srcDst.push(dst);
				};
				map[srcRgb] = dst;
			};
			srcCount = srcDst.length;
			if (srcCount == 0)
			{
				return 0;
			};
			pixels = bd.getVector(bd.rect);
			len = pixels.length;
			resolved = {};
			slack3 = NEAR_RGB_SLACK * 3;
			hits = 0;
			near = 0;
			for (idx = 0; idx < len; idx++)
			{
				px = pixels[idx];
				a = (px >>> 24) & 0xFF;
				if (a < 8)
				{
					continue;
				};
				rgb = px & 0x00FFFFFF;
				cached = map[rgb];
				if (cached !== undefined)
				{
					if (cached === -2)
					{
						continue;
					};
					dst = uint(cached);
					if (((dst >>> 24) & 0xFF) != 0)
					{
						a = (dst >>> 24) & 0xFF;
					};
					pixels[idx] = (a << 24) | (dst & 0x00FFFFFF);
					hits++;
					continue;
				};
				cached = resolved[rgb];
				if (cached !== undefined)
				{
					if (cached === -1)
					{
						continue;
					};
					dst = uint(cached);
					if (((dst >>> 24) & 0xFF) != 0)
					{
						a = (dst >>> 24) & 0xFF;
					};
					pixels[idx] = (a << 24) | (dst & 0x00FFFFFF);
					hits++;
					near++;
					continue;
				};
				// Soft match for AA fringe — memoized per unique RGB.
				pr = (rgb >> 16) & 0xFF;
				pg = (rgb >> 8) & 0xFF;
				pb = rgb & 0xFF;
				bestD = slack3 + 1;
				bestDst = 0;
				for (j = 0; j < srcCount; j++)
				{
					dr = pr - srcR[j];
					if (dr < 0) dr = -dr;
					if (dr > NEAR_RGB_SLACK || dr >= bestD) continue;
					dg = pg - srcG[j];
					if (dg < 0) dg = -dg;
					if (dg > NEAR_RGB_SLACK || dr + dg >= bestD) continue;
					db = pb - srcB[j];
					if (db < 0) db = -db;
					if (db > NEAR_RGB_SLACK) continue;
					d = dr + dg + db;
					if (d < bestD)
					{
						bestD = d;
						bestDst = srcDst[j];
					};
				};
				if (bestD > slack3)
				{
					resolved[rgb] = -1;
					continue;
				};
				resolved[rgb] = bestDst;
				if (((bestDst >>> 24) & 0xFF) != 0)
				{
					a = (bestDst >>> 24) & 0xFF;
				};
				pixels[idx] = (a << 24) | (bestDst & 0x00FFFFFF);
				hits++;
				near++;
			};
			if (hits > 0)
			{
				bd.setVector(bd.rect, pixels);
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