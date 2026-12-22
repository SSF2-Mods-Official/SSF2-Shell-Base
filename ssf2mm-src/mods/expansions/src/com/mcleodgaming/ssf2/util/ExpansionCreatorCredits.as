package com.mcleodgaming.ssf2.util
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.display.Stage;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.filters.GlowFilter;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.utils.getTimer;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Displays creator credits in-game:
	 * 1) Match start / stage load toast showing the custom stage creator + any custom fighter creators.
	 * 2) Character Select (CSS) subtle "Creator: <name>" pill when hovering/selecting an expansion fighter.
	 */
	public class ExpansionCreatorCredits
	{
		private static var s_attached:Boolean = false;
		private static var s_host:*;
		private static var s_stageCache:Object = {};
		private static var s_charCache:Object = {};

		private static var s_toast:Sprite = null;
		private static var s_toastStartMs:int = 0;
		private static const TOAST_HOLD_MS:int = 3200;
		private static const TOAST_FADE_MS:int = 600;

		private static var s_cssBadge:Sprite = null;
		private static var s_lastCssText:String = "";
		private static var s_cssTick:int = 0;

		public static function attach(host:*):void
		{
			if (s_attached || !host)
			{
				return;
			};
			s_attached = true;
			s_host = host;
			try
			{
				if ("addHook" in host && host["addHook"] is Function)
				{
					host["addHook"]("MATCH_START", onMatchStart);
					host["addHook"]("MATCH_END", onMatchEnd);
					host["addHook"]("CHAR_SELECT", onCharSelect);
				};
			}
			catch (err:*)
			{
				trace("[credits_ui] hook error: " + err);
			};
		}

		private static function resolveStage():Stage
		{
			try
			{
				var main:* = EngineRefs.ssf2("Main");
				if (main && ("Stage" in main) && main["Stage"] is Stage)
				{
					return main["Stage"] as Stage;
				};
				if (s_host && ("stage" in s_host) && s_host["stage"] is Stage)
				{
					return s_host["stage"] as Stage;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function readInfoFromFolder(folder:File, fallbackName:String):Object
		{
			if (!folder || !folder.exists || !folder.isDirectory)
			{
				return null;
			};
			var infoFile:File = folder.resolvePath("info.json");
			if (!infoFile || !infoFile.exists)
			{
				return null;
			};
			try
			{
				var fs:FileStream = new FileStream();
				fs.open(infoFile, FileMode.READ);
				var raw:String = fs.readUTFBytes(fs.bytesAvailable);
				fs.close();
				var obj:Object = JSON.parse(raw);
				if (!obj)
				{
					return null;
				};
				var creator:String = String(obj["originalAuthor"] || obj["creator"] || "").replace(/^\s+|\s+$/g, "");
				if (!creator || creator == "SSF2 Mod Manager")
				{
					return null;
				};
				return {
					"name": String(obj["name"] || fallbackName || folder.name),
					"creator": creator,
					"ported": String(obj["portedFrom"] || "")
				};
			}
			catch (parseErr:*)
			{
			};
			return null;
		}

		/** O(1) lazy per-character credit lookup (zero full-directory scans on Match #1 or CSS). */
		private static function lookupCharCredit(cid:String):Object
		{
			if (!cid)
			{
				return null;
			};
			var low:String = cid.toLowerCase();
			if (s_charCache.hasOwnProperty(low))
			{
				return s_charCache[low] ? s_charCache[low] : null;
			};
			if (ExpansionPickReadyRules.isVanillaRosterId(cid) || ExpansionPickReadyRules.isStockOrJunkId(cid))
			{
				s_charCache[low] = false;
				return null;
			};
			var rec:Object = null;
			try
			{
				var folder:File = null;
				var mapped:String = RealExpansionsMod.packFolderPath(cid);
				if (mapped && mapped.length > 0)
				{
					folder = new File(mapped);
				}
				else
				{
					folder = File.applicationDirectory.resolvePath("expansions/character/" + cid);
				};
				rec = readInfoFromFolder(folder, cid);
			}
			catch (err:*)
			{
			};
			s_charCache[low] = rec ? rec : false;
			return rec;
		}

		/** O(1) lazy per-stage credit lookup (zero full-directory scans on Match #1). */
		private static function lookupStageCredit(stageId:String):Object
		{
			if (!stageId)
			{
				return null;
			};
			var low:String = stageId.toLowerCase();
			if (s_stageCache.hasOwnProperty(low))
			{
				return s_stageCache[low] ? s_stageCache[low] : null;
			};
			var rec:Object = null;
			try
			{
				var folder:File = File.applicationDirectory.resolvePath("expansions/stages/" + stageId);
				rec = readInfoFromFolder(folder, stageId);
				if (!rec)
				{
					// Check ResourceManager.m_stageExpansions in case folder name differs from stageId
					var RM:* = EngineRefs.ResourceManager;
					var list:* = RM ? RM["m_stageExpansions"] : null;
					if (list)
					{
						for (var i:int = 0; i < list.length; i++)
						{
							var e:Object = list[i];
							if (!e) continue;
							var eid:String = String(e.id || e.linkage || "").toLowerCase();
							if (eid == low && e.folder)
							{
								rec = readInfoFromFolder(File.applicationDirectory.resolvePath("expansions/stages/" + String(e.folder)), stageId);
								break;
							};
						};
					};
				};
			}
			catch (err:*)
			{
			};
			s_stageCache[low] = rec ? rec : false;
			return rec;
		}

		private static function formatSourceTag(ported:String):String
		{
			if (!ported)
			{
				return "";
			};
			var low:String = ported.toLowerCase();
			if (low.indexOf("rivals") >= 0 || low.indexOf("roa") >= 0)
			{
				return " (RoA Workshop)";
			};
			if (low.indexOf("crusade") >= 0)
			{
				return " (SSB Crusade)";
			};
			return "";
		}

		private static function onMatchStart(ctx:Object = null):void
		{
			removeCssBadge();
			removeToast();

			var lines:Array = [];
			try
			{
				var stageId:String = "";
				if (ctx && ctx["stageId"])
				{
					stageId = String(ctx["stageId"]);
				};
				if (!stageId)
				{
					var ge:* = EngineRefs.ssf2("engine.GameEngine");
					var sd:* = (ge && ("Instance" in ge) && ge["Instance"]) ? ge["Instance"]["StageData"] : null;
					if (sd && ("LevelData" in sd) && sd["LevelData"] && ("stage" in sd["LevelData"]))
					{
						stageId = String(sd["LevelData"]["stage"]);
					};
				};
				if (stageId)
				{
					var stRec:Object = lookupStageCredit(stageId);
					if (stRec && stRec.creator)
					{
						lines.push("Stage: " + stRec.name + "  —  Creator: " + stRec.creator + formatSourceTag(stRec.ported));
					};
				};

				var api:* = EngineRefs.ssf2("api.SSF2API");
				if (api && ("getPlayers" in api) && api["getPlayers"] is Function)
				{
					var players:Array = api["getPlayers"]() as Array;
					var seenChars:Object = {};
					if (players)
					{
						for (var i:int = 0; i < players.length; i++)
						{
							var p:* = players[i];
							if (!p || !("getCharacterStat" in p))
							{
								continue;
							};
							var cid:String = String(p["getCharacterStat"]("statsName") || "");
							if (!cid)
							{
								continue;
							};
							var lowCid:String = cid.toLowerCase();
							if (seenChars[lowCid])
							{
								continue;
							};
							seenChars[lowCid] = true;
							var cRec:Object = lookupCharCredit(cid);
							if (cRec && cRec.creator)
							{
								lines.push(cRec.name + "  —  Creator: " + cRec.creator + formatSourceTag(cRec.ported));
							};
						};
					};
				};
			}
			catch (err:*)
			{
			};

			if (lines.length == 0)
			{
				return;
			};

			var st:Stage = resolveStage();
			if (!st)
			{
				return;
			};
			showMatchToast(st, lines);
		}

		private static function onMatchEnd(ctx:Object = null):void
		{
			removeToast();
		}

		private static function showMatchToast(st:Stage, lines:Array):void
		{
			var box:Sprite = new Sprite();
			box.name = "exp_match_creator_toast";
			box.mouseEnabled = false;
			box.mouseChildren = false;

			var tf:TextField = new TextField();
			tf.mouseEnabled = false;
			tf.selectable = false;
			tf.multiline = true;
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.defaultTextFormat = new TextFormat("_sans", 11, 0xFFFFFF, true);
			tf.text = lines.join("\n");
			tf.filters = [new GlowFilter(0x000000, 0.9, 2.5, 2.5, 4, 2)];
			tf.x = 10;
			tf.y = 6;

			var w:Number = tf.textWidth + 24;
			var h:Number = tf.textHeight + 14;
			box.graphics.beginFill(0x0D1017, 0.78);
			box.graphics.lineStyle(1, 0xFFFFFF, 0.18);
			box.graphics.drawRoundRect(0, 0, w, h, 8, 8);
			box.graphics.endFill();
			box.addChild(tf);

			box.x = 14;
			box.y = 14;
			st.addChild(box);
			s_toast = box;
			s_toastStartMs = getTimer();
			st.removeEventListener(Event.ENTER_FRAME, onToastTick);
			st.addEventListener(Event.ENTER_FRAME, onToastTick, false, 0, true);
		}

		private static function onToastTick(e:Event):void
		{
			if (!s_toast)
			{
				return;
			};
			var elapsed:int = getTimer() - s_toastStartMs;
			if (elapsed < TOAST_HOLD_MS)
			{
				return;
			};
			var fade:Number = 1.0 - ((elapsed - TOAST_HOLD_MS) / Number(TOAST_FADE_MS));
			if (fade <= 0)
			{
				removeToast();
			}
			else
			{
				s_toast.alpha = fade;
			};
		}

		private static function removeToast():void
		{
			var st:Stage = resolveStage();
			if (st)
			{
				st.removeEventListener(Event.ENTER_FRAME, onToastTick);
			};
			if (s_toast && s_toast.parent)
			{
				s_toast.parent.removeChild(s_toast);
			};
			s_toast = null;
		}

		private static function onCharSelect(ctx:Object = null):void
		{
			var st:Stage = resolveStage();
			if (!st)
			{
				return;
			};
			s_lastCssText = "";
			s_cssTick = 0;
			st.removeEventListener(Event.ENTER_FRAME, onCssTick);
			st.addEventListener(Event.ENTER_FRAME, onCssTick, false, 0, true);
		}

		private static function onCssTick(e:Event):void
		{
			if ((++s_cssTick % 6) != 0)
			{
				return;
			};
			var st:Stage = resolveStage();
			if (!st)
			{
				return;
			};
			var cssMenu:* = findActiveCssMenu();
			if (!cssMenu)
			{
				removeCssBadge();
				st.removeEventListener(Event.ENTER_FRAME, onCssTick);
				return;
			};

			var credits:Array = [];
			var seen:Object = {};
			try
			{
				var cards:Array = collectCssSelectedCharacterIds(cssMenu);
				for (var i:int = 0; i < cards.length; i++)
				{
					var cid:String = String(cards[i] || "").toLowerCase();
					if (!cid || seen[cid])
					{
						continue;
					};
					seen[cid] = true;
					var rec:Object = lookupCharCredit(String(cards[i] || ""));
					if (rec && rec.creator)
					{
						credits.push(rec.name + " — Creator: " + rec.creator);
					};
				};
			}
			catch (err:*)
			{
			};

			var text:String = credits.join("   |   ");
			if (text == s_lastCssText)
			{
				return;
			};
			s_lastCssText = text;
			if (!text)
			{
				removeCssBadge();
				return;
			};
			showCssBadge(st, text);
		}

		private static function findActiveCssMenu():*
		{
			try
			{
				var main:* = EngineRefs.ssf2("Main");
				var mc:* = (main && ("MC" in main)) ? main["MC"] : null;
				if (mc && ("characterSelectMenu" in mc) && mc["characterSelectMenu"] && mc["characterSelectMenu"].stage != null)
				{
					return mc["characterSelectMenu"];
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function collectCssSelectedCharacterIds(cssMenu:*):Array
		{
			var out:Array = [];
			try
			{
				var propNames:Array = ["m_playerSettings", "playerSettings", "m_players"];
				for (var p:int = 0; p < propNames.length; p++)
				{
					var key:String = propNames[p];
					if (key in cssMenu && cssMenu[key] is Array)
					{
						var arr:Array = cssMenu[key] as Array;
						for (var i:int = 0; i < arr.length; i++)
						{
							var item:* = arr[i];
							if (!item)
							{
								continue;
							};
							if ("character" in item && item["character"])
							{
								out.push(String(item["character"]));
							}
							else if ("Character" in item && item["Character"])
							{
								out.push(String(item["Character"]));
							};
						};
						if (out.length > 0)
						{
							return out;
						};
					};
				};
			}
			catch (err:*)
			{
			};
			return out;
		}

		private static function showCssBadge(st:Stage, text:String):void
		{
			removeCssBadge();
			var box:Sprite = new Sprite();
			box.name = "exp_css_creator_badge";
			box.mouseEnabled = false;
			box.mouseChildren = false;

			var tf:TextField = new TextField();
			tf.mouseEnabled = false;
			tf.selectable = false;
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.defaultTextFormat = new TextFormat("_sans", 10.5, 0xFFFFFF, true);
			tf.text = text;
			tf.filters = [new GlowFilter(0x000000, 0.9, 2.2, 2.2, 4, 2)];
			tf.x = 8;
			tf.y = 3;

			var w:Number = Math.min(st.stageWidth - 20, tf.textWidth + 18);
			var h:Number = tf.textHeight + 8;
			box.graphics.beginFill(0x0D1017, 0.72);
			box.graphics.drawRoundRect(0, 0, w, h, 6, 6);
			box.graphics.endFill();
			box.addChild(tf);

			box.x = Math.max(8, (st.stageWidth - w) * 0.5);
			box.y = Math.max(4, st.stageHeight - h - 6);
			st.addChild(box);
			s_cssBadge = box;
		}

		private static function removeCssBadge():void
		{
			if (s_cssBadge && s_cssBadge.parent)
			{
				s_cssBadge.parent.removeChild(s_cssBadge);
			};
			s_cssBadge = null;
			s_lastCssText = "";
		}
	}
}
