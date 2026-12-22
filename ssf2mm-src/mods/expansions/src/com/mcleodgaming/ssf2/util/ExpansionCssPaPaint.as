package com.mcleodgaming.ssf2.util
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.getDefinitionByName;
	import ssf2mm.shared.EngineRefs;
	import com.mcleodgaming.ssf2.*;

	/**
	 * After setPlayer/changePic, replace a Mario/rand fallback in the player-box pic
	 * with the pack's folder charselect.png. Also paint HUD name + series badge from
	 * Stats (info.json via ensurePickStats). Stock mario/rand fallback stays for stock.
	 */
	public class ExpansionCssPaPaint
	{
		/** Last applyPortCostume costume id / applied flag (probe + fixtures). */
		public static var lastCostumeId:int = -1;
		public static var lastCostumeApplied:Boolean = false;

		private static const COSTUME_CACHE_MAX:int = 24;
		private static var s_costumeCache:Object = {};
		private static var s_costumeOrder:Array = [];

		private static function getCachedCostume(key:String):Object
		{
			return s_costumeCache[key] as Object;
		}

		private static function putCachedCostume(key:String, bd:BitmapData, changed:Boolean, hits:int, hs:int):void
		{
			var old:Object;
			var evictKey:String;
			var evictObj:Object;
			old = s_costumeCache[key] as Object;
			if (old && old.bd && old.bd != bd)
			{
				try { BitmapData(old.bd).dispose(); } catch (dOld:*) {};
			};
			s_costumeCache[key] = {
				"bd": bd ? bd.clone() : null,
				"changed": changed,
				"hits": hits,
				"hs": hs
			};
			if (s_costumeOrder.indexOf(key) < 0)
			{
				s_costumeOrder.push(key);
			};
			while (s_costumeOrder.length > COSTUME_CACHE_MAX)
			{
				evictKey = String(s_costumeOrder.shift());
				evictObj = s_costumeCache[evictKey] as Object;
				delete s_costumeCache[evictKey];
				if (evictObj && evictObj.bd)
				{
					try { BitmapData(evictObj.bd).dispose(); } catch (dEv:*) {};
				};
			};
		}

		/**
		 * @return true when folder charselect was parked on the port (not Mario).
		 */
		public static function paintPort(menu:*, port:int, rosterId:String, via:String = "select"):Boolean
		{
			var mc:MovieClip;
			var boxes:*;
			var charDisplay:MovieClip;
			var pic:MovieClip;
			var old:DisplayObject;
			var bmp:Bitmap;
			var w:int;
			var h:int;
			if (!menu || port < 1 || !rosterId || ExpansionPickReadyRules.isStockOrJunkId(rosterId))
			{
				return false;
			};
			mc = ExpansionFolderUi.tryFolderAssetMC(rosterId, "charselect");
			if (!mc)
			{
				return false;
			};
			try
			{
				/* Public getter — m_charSelectionBoxes is protected across SWF (#1069). */
				try
				{
					boxes = menu.CharSelectionBoxes;
				}
				catch (boxErr:*)
				{
					boxes = null;
				};
				if (!boxes)
				{
					try
					{
						boxes = menu["CharSelectionBoxes"];
					}
					catch (box2:*)
					{
						boxes = null;
					};
				};
				if (!boxes || port > boxes.length)
				{
					logLine("pa_paint fail id=" + rosterId + " via=no-boxes");
					return false;
				};
				charDisplay = boxes[port - 1] as MovieClip;
				if (!charDisplay)
				{
					return false;
				};
				pic = null;
				try
				{
					pic = MovieClip(charDisplay.pic);
				}
				catch (picProp:*)
				{
					pic = MovieClip(charDisplay.getChildByName("pic"));
				};
				if (!pic)
				{
					logLine("pa_paint fail id=" + rosterId + " via=no-pic");
					return false;
				};
				old = pic.getChildByName("mc_pa");
				if (old && old["__expPaChar"] == rosterId && (old is MovieClip))
				{
					applyPortCostume(menu, port, rosterId, old as MovieClip, via);
					return true;
				};
				if (old && old.parent == pic)
				{
					pic.removeChild(old);
				};
				old = pic.getChildByName("mc");
				if (old && old["__expPaChar"] == rosterId && (old is MovieClip))
				{
					applyPortCostume(menu, port, rosterId, old as MovieClip, via);
					return true;
				};
				if (old && old.parent == pic)
				{
					pic.removeChild(old);
				};
				mc.name = "mc";
				mc["__expPaChar"] = rosterId;
				mc.mouseChildren = false;
				mc.mouseEnabled = false;
				pic.addChild(mc);
				w = 0;
				h = 0;
				if (mc.numChildren > 0)
				{
					bmp = mc.getChildAt(0) as Bitmap;
					if (bmp && bmp.bitmapData)
					{
						w = bmp.bitmapData.width;
						h = bmp.bitmapData.height;
					};
				};
				logLine("pa_paint id=" + rosterId + " port=" + port
					+ " w=" + w + " h=" + h + " surface=folder via=" + via);
				/* css_sprite_preview may be disabled — apply costume here after park. */
				applyPortCostume(menu, port, rosterId, mc, via);
				return w >= 64 && h >= 64;
			}
			catch (paintErr:*)
			{
				logLine("pa_paint fail id=" + rosterId + " " + paintErr);
				return false;
			};
		}

		/**
		 * Recolor parked folder PA from PlayerSettings.costume.
		 * Folder charselect is a Bitmap — setColorFilterCharacter cannot remap pixels;
		 * exact-RGB + AdjustColor bake (same as select bake) is required.
		 * @return true when costume&gt;0 actually changed pixels/filters (or base attempted).
		 */
		public static function applyPortCostume(
			menu:*,
			port:int,
			rosterId:String,
			mc:MovieClip,
			via:String = "select"):Boolean
		{
			var settings:*;
			var costumeId:int;
			var team:int;
			var Utils:*;
			var RM:*;
			var costume:Object;
			var bmp:Bitmap;
			var src:BitmapData;
			var painted:BitmapData;
			var bake:Object;
			var applied:Boolean;
			var hits:int;
			var hs:int;
			costumeId = -1;
			team = -1;
			applied = false;
			hits = 0;
			hs = 0;
			lastCostumeId = -1;
			lastCostumeApplied = false;
			if (!mc || !rosterId || ExpansionPickReadyRules.isStockOrJunkId(rosterId))
			{
				return false;
			};
			try
			{
				if (menu && menu.GameObj && menu.GameObj.PlayerSettings
					&& port >= 1 && port <= menu.GameObj.PlayerSettings.length)
				{
					settings = menu.GameObj.PlayerSettings[port - 1];
					if (settings)
					{
						costumeId = int(settings.costume);
						team = int(settings.team);
					};
				};
			}
			catch (setErr:*)
			{
				settings = null;
			};
			try
			{
				bmp = null;
				if (mc.numChildren > 0)
				{
					bmp = mc.getChildAt(0) as Bitmap;
				};
				if (bmp && bmp.bitmapData)
				{
					try
					{
						mc.filters = null;
						bmp.filters = null;
					}
					catch (clrFiltErr:*)
					{
					};
					var baseBd:BitmapData = mc["__expPaBaseBd"] as BitmapData;
					if (!baseBd)
					{
						baseBd = bmp.bitmapData.clone();
						mc["__expPaBaseBd"] = baseBd;
					};
					/* Folder PA is Bitmap — palette must hit pixels (filters alone stay natural). */
					RM = EngineRefs.ssf2("util.ResourceManager");
					if (!RM)
					{
						try
						{
							RM = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
						}
						catch (rmErr:*)
						{
							RM = null;
						};
					};
					costume = null;
					if (RM)
					{
						try
						{
							/*
							 * getCostume(name, team:String|null, num).
							 * Pass null team for strip index — an int team makes param2!=null and
							 * skips every non-team costume (hits=0).
							 * Class static — do not use ("getCostume" in RM).
							 */
							costume = RM["getCostume"](rosterId, null, costumeId) as Object;
						}
						catch (cosErr:*)
						{
							costume = null;
							logLine("costume_apply getCostume fail id=" + rosterId
								+ " costume=" + costumeId + " " + cosErr);
						};
					};
					if (!costume)
					{
						logLine("costume_apply nocostume id=" + rosterId
							+ " costume=" + costumeId + " via=" + via);
						if (bmp.bitmapData && bmp.bitmapData != baseBd)
						{
							try { bmp.bitmapData.dispose(); } catch (dispNcErr:*) {};
						};
						bmp.bitmapData = baseBd.clone();
					};
					if (costume)
					{
						src = baseBd;
						var cacheKey:String = rosterId + ":" + costumeId + ":" + src.width + "x" + src.height;
						var cachedEntry:Object = getCachedCostume(cacheKey);
						if (cachedEntry != null)
						{
							hits = int(cachedEntry.hits);
							hs = int(cachedEntry.hs);
							if (cachedEntry.changed && cachedEntry.bd)
							{
								painted = BitmapData(cachedEntry.bd).clone();
								try
								{
									if (bmp.bitmapData && bmp.bitmapData != baseBd)
									{
										bmp.bitmapData.dispose();
									};
								}
								catch (dispCacheErr:*)
								{
								};
								bmp.bitmapData = painted;
								applied = true;
							}
							else
							{
								if (bmp.bitmapData && bmp.bitmapData != baseBd)
								{
									try { bmp.bitmapData.dispose(); } catch (dispC0Err:*) {};
								};
								bmp.bitmapData = baseBd.clone();
								applied = costumeId <= 0;
							};
						}
						else
						{
							painted = src.clone();
							bake = ExpansionSelectBake.paintCostumeOntoBd(painted, costume);
							hits = bake && bake.hits != null ? int(bake.hits) : 0;
							hs = bake && bake.hs ? 1 : 0;
							if (bake && bake.changed)
							{
								putCachedCostume(cacheKey, painted, true, hits, hs);
								try
								{
									if (bmp.bitmapData && bmp.bitmapData != baseBd)
									{
										bmp.bitmapData.dispose();
									};
								}
								catch (dispErr:*)
								{
								};
								bmp.bitmapData = painted;
								applied = true;
							}
							else
							{
								putCachedCostume(cacheKey, null, false, hits, hs);
								try { painted.dispose(); } catch (d0:*) {};
								if (bmp.bitmapData && bmp.bitmapData != baseBd)
								{
									try { bmp.bitmapData.dispose(); } catch (dispB0Err:*) {};
								};
								bmp.bitmapData = baseBd.clone();
								/* Base / identity costume — park without remap still ok. */
								applied = costumeId <= 0;
							};
						};
					};
				}
				else
				{
					Utils = EngineRefs.Utils;
					if (!Utils)
					{
						Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
					};
					if (Utils && Utils.setColorFilterCharacter != null)
					{
						Utils.setColorFilterCharacter(mc, team, rosterId, costumeId, true, true);
						applied = true;
					};
				};
			}
			catch (applyErr:*)
			{
				applied = false;
				logLine("costume_apply fail id=" + rosterId + " " + applyErr);
			};
			lastCostumeId = costumeId;
			lastCostumeApplied = applied;
			logLine("costume_apply id=" + rosterId + " port=" + port
				+ " costume=" + costumeId + " applied=" + (applied ? 1 : 0)
				+ " hits=" + hits + " hs=" + hs
				+ " via=" + via);
			return ExpansionPickReadyRules.costumeApplyOk(true, "folder", costumeId, applied);
		}

		/**
		 * Set playerTxt + series badge from info.json (Stats alone can be wiped by costume load).
		 * @return true when name and series are both non-default for the pack.
		 */
		public static function paintHud(menu:*, port:int, rosterId:String, via:String = "select"):Boolean
		{
			var boxes:*;
			var charDisplay:MovieClip;
			var stats:*;
			var name:String;
			var series:String;
			var iconSlot:MovieClip;
			var old:DisplayObject;
			var iconMc:MovieClip;
			var txt:*;
			var Utils:*;
			var meta:Object;
			var cData:Object;
			if (!menu || port < 1 || !rosterId || ExpansionPickReadyRules.isStockOrJunkId(rosterId))
			{
				return false;
			};
			try
			{
				try
				{
					boxes = menu.CharSelectionBoxes;
				}
				catch (boxErr:*)
				{
					boxes = null;
				};
				if (!boxes)
				{
					try
					{
						boxes = menu["CharSelectionBoxes"];
					}
					catch (box2:*)
					{
						boxes = null;
					};
				};
				if (!boxes || port > boxes.length)
				{
					logLine("hud fail id=" + rosterId + " via=no-boxes");
					return false;
				};
				charDisplay = boxes[port - 1] as MovieClip;
				if (!charDisplay)
				{
					return false;
				};
				/* Prefer pack info.json — costume load can replace thin writeStats cData. */
				meta = resolveHudMeta(rosterId);
				name = meta && meta.name ? String(meta.name) : "";
				series = meta && meta.series ? String(meta.series) : "";
				try
				{
					stats = Stats.getStats(rosterId, -1);
					if (stats)
					{
						if (!ExpansionPickReadyRules.hudNameOk(name) && stats.DisplayName)
						{
							name = String(stats.DisplayName);
						};
						if (!ExpansionPickReadyRules.hudSeriesOk(series) && stats.SeriesIcon
							&& ExpansionPickReadyRules.hudSeriesOk(String(stats.SeriesIcon)))
						{
							series = String(stats.SeriesIcon);
						};
						/* Merge into existing cData so we do not wipe costume/attack bags. */
						try
						{
							cData = stats.exportData();
						}
						catch (exErr:*)
						{
							cData = null;
						};
						if (!cData)
						{
							cData = {"statsName":rosterId};
						};
						cData.statsName = rosterId;
						if (ExpansionPickReadyRules.hudNameOk(name))
						{
							cData.displayName = name;
						};
						if (ExpansionPickReadyRules.hudSeriesOk(series))
						{
							cData.seriesIcon = series;
						};
						Stats.writeStats({"cData":cData});
					};
				}
				catch (stErr:*)
				{
				};
				try
				{
					txt = charDisplay.playerTxt;
					if (txt)
					{
						txt.text = name;
						try
						{
							Utils = EngineRefs.Utils;
							if (Utils && Utils.fitText != null)
							{
								Utils.fitText(txt, 20, 1);
							};
						}
						catch (fitErr:*)
						{
						};
					};
				}
				catch (nameErr:*)
				{
				};
				iconSlot = null;
				try
				{
					iconSlot = MovieClip(charDisplay.getChildByName("icon"));
				}
				catch (iconErr:*)
				{
					iconSlot = null;
				};
				if (iconSlot)
				{
					old = iconSlot.getChildByName("mc");
					if (old && old.parent == iconSlot)
					{
						iconSlot.removeChild(old);
					};
					iconMc = null;
					try
					{
						iconMc = ResourceManager.getRosterSeriesIconMC(rosterId);
					}
					catch (blitErr:*)
					{
						iconMc = null;
					};
					if (!iconMc && series && series != rosterId)
					{
						try
						{
							iconMc = ResourceManager.getLiveSeriesIconMC(series);
						}
						catch (liveErr:*)
						{
							iconMc = null;
						};
					};
					if (!iconMc && series && ExpansionPickReadyRules.hudSeriesOk(series))
					{
						try
						{
							iconMc = ResourceManager.getSafeUiIconMC(series);
						}
						catch (safeErr:*)
						{
							iconMc = null;
						};
					};
					/* Never park smash_symbol for a mapped expansion — leave empty and log. */
					if (iconMc)
					{
						iconMc.name = "mc";
						iconSlot.addChild(iconMc);
					};
				};
				logLine("hud id=" + rosterId + " port=" + port
					+ " name=" + (name ? name : "")
					+ " series=" + (series ? series : "null")
					+ " icon=" + (iconMc ? 1 : 0)
					+ " via=" + via);
				return ExpansionPickReadyRules.hudNameOk(name)
					&& ExpansionPickReadyRules.hudSeriesOk(series);
			}
			catch (hudErr:*)
			{
				logLine("hud fail id=" + rosterId + " " + hudErr);
				return false;
			};
		}

		/** name + seriesIcon from info.json / index; empty strings when missing. */
		public static function resolveHudMeta(rosterId:String):Object
		{
			var path:String;
			var folder:File;
			var info:Object;
			var name:String;
			var series:String;
			var entry:Object;
			var stream:FileStream;
			var meta:File;
			var text:String;
			name = "";
			series = "";
			if (!rosterId)
			{
				return {"name":"", "series":""};
			};
			try
			{
				path = RealExpansionsMod.packFolderPath(rosterId);
				if (path)
				{
					folder = new File(path);
					if (folder.exists)
					{
						meta = folder.resolvePath("info.json");
						if (!meta.exists)
						{
							meta = folder.resolvePath("css_meta.json");
						};
						if (meta.exists)
						{
							stream = new FileStream();
							stream.open(meta, FileMode.READ);
							text = stream.readUTFBytes(stream.bytesAvailable);
							stream.close();
							info = JSON.parse(text) as Object;
							if (info)
							{
								if (info.name)
								{
									name = String(info.name);
								}
								else if (info.displayName)
								{
									name = String(info.displayName);
								};
								if (info.seriesIcon)
								{
									series = String(info.seriesIcon);
								};
							};
						};
						if (!ExpansionPickReadyRules.hudNameOk(name))
						{
							name = folder.name;
						};
					};
				};
			}
			catch (folderErr:*)
			{
			};
			if (!ExpansionPickReadyRules.hudNameOk(name) || !ExpansionPickReadyRules.hudSeriesOk(series))
			{
				try
				{
					entry = ExpansionRosterIndex.getEntry(rosterId);
					if (entry)
					{
						if (!ExpansionPickReadyRules.hudNameOk(name))
						{
							if (entry.DisplayName)
							{
								name = String(entry.DisplayName);
							}
							else if (entry.displayName)
							{
								name = String(entry.displayName);
							};
						};
						if (!ExpansionPickReadyRules.hudSeriesOk(series))
						{
							if (entry.seriesIcon)
							{
								series = String(entry.seriesIcon);
							}
							else if (entry.SeriesIcon)
							{
								series = String(entry.SeriesIcon);
							};
						};
					};
				}
				catch (idxErr:*)
				{
				};
			};
			return {"name":name, "series":series};
		}

		private static function logLine(msg:String):void
		{
			try
			{
				EngineRefs.gameLog("[pick_ready] " + msg);
			}
			catch (e:*)
			{
				try
				{
					GameLog.write("[pick_ready] " + msg);
				}
				catch (g:*)
				{
				};
			};
		}
	}
}
