package com.mcleodgaming.ssf2.util
{
	import flash.display.Sprite;
	import flash.display.Stage;
	import flash.events.Event;
	import flash.desktop.NativeApplication;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.text.TextField;
	import flash.text.TextFormat;
	import flash.text.TextFieldAutoSize;
	import flash.utils.getTimer;
	import ssf2mm.shared.EngineRefs;
	import ssf2mm.shared.JsonFile;

	/**
	 * Quiet post-install job from expansions/state/extract.json:
	 * bake only listed character CSS stamps and stagepreview.png, then exit.
	 * Full-screen progress HUD — no disclaimer/title.
	 */
	public class ExpansionSoftExtract
	{
		private static var s_loaded:Boolean;
		private static var s_active:Boolean;
		private static var s_characters:Object;
		private static var s_charCount:int;
		private static var s_stages:Array;
		private static var s_charsDone:Boolean;
		private static var s_stagesDone:Boolean;
		private static var s_exited:Boolean;

		private static var s_phase:String;
		private static var s_current:int;
		private static var s_total:int;
		private static var s_detail:String;
		/** getTimer() when current detail started — HUD shows elapsed so long bakes do not look frozen. */
		private static var s_busySince:int;
		private static var s_lastHudBeat:int;
		private static var s_charDoneCount:int;
		private static var s_stageDoneCount:int;
		private static var s_stageTotal:int;
		/** Stage preview pump is armed. Late win-stamp remaps must not run. */
		private static var s_stagePump:Boolean;

		public static function get stagePump():Boolean
		{
			return s_stagePump;
		}

		private static var s_hud:Sprite;
		private static var s_title:TextField;
		private static var s_phaseTf:TextField;
		private static var s_detailTf:TextField;
		private static var s_barBg:Sprite;
		private static var s_barFill:Sprite;
		private static var s_listening:Boolean;

		public static function get active():Boolean
		{
			ensureLoaded();
			return s_active;
		}

		public static function get stageIds():Array
		{
			ensureLoaded();
			return s_stages ? s_stages.concat() : [];
		}

		public static function get characterCount():int
		{
			ensureLoaded();
			return s_charCount;
		}

		/** True when the job has stages but no characters to stamp. */
		public static function get stagesOnly():Boolean
		{
			ensureLoaded();
			return s_active && s_charCount < 1 && s_stages && s_stages.length > 0;
		}

		public static function load():void
		{
			ensureLoaded();
		}

		public static function wantsCharacter(id:String):Boolean
		{
			var norm:String;
			var k:String;
			ensureLoaded();
			if (!s_active)
			{
				return true;
			};
			if (!id || !s_characters)
			{
				return false;
			};
			if (Boolean(s_characters[id]) || Boolean(s_characters[id.toLowerCase()]))
			{
				return true;
			};
			// Job may list folder "Dio Brando" while scan uses linkage "Dio_Brando".
			norm = sanitizeId(id);
			if (norm && (Boolean(s_characters[norm]) || Boolean(s_characters[norm.toLowerCase()])))
			{
				return true;
			};
			for (k in s_characters)
			{
				if (k && sanitizeId(k).toLowerCase() == norm.toLowerCase())
				{
					return true;
				};
			};
			return false;
		}

		/** Folder / display id → alnum+underscore (same as CSS extract scan). */
		public static function sanitizeId(id:String):String
		{
			if (!id)
			{
				return "";
			};
			return id.replace(/[^a-zA-Z0-9_]/g, "_");
		}

		public static function hasCharacterFilter():Boolean
		{
			ensureLoaded();
			return s_active;
		}

		/** One character CSS bake finished (not queued). */
		public static function noteCharItem(id:String):void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			s_charDoneCount++;
			s_busySince = getTimer();
			report("characters", s_charDoneCount, Math.max(s_charCount, s_charDoneCount), id);
		}

		/** Expected character bake count before SWF load (HUD total only). */
		public static function noteCharQueue(total:int):void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			if (total > s_charCount)
			{
				s_charCount = total;
			};
			s_busySince = getTimer();
			report("characters", s_charDoneCount, Math.max(s_charCount, 1), "loading SWFs…");
		}

		/** Stage preview queue size known (after filter). */
		public static function noteStageQueue(total:int):void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			s_stageTotal = total < 0 ? 0 : total;
			s_stageDoneCount = 0;
			if (s_stageTotal < 1)
			{
				report("stages", 0, 0, "");
				return;
			};
			s_stagePump = true;
			report("stages", 0, s_stageTotal, "starting…");
		}

		/** One stage preview capture started. */
		public static function noteStageItem(id:String):void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			s_stageDoneCount++;
			s_busySince = getTimer();
			report("stages", s_stageDoneCount, Math.max(s_stageTotal, s_stageDoneCount), id);
		}

		public static function report(phase:String, current:int, total:int, detail:String):void
		{
			var nextDetail:String;
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			nextDetail = detail || "";
			if (nextDetail != s_detail)
			{
				s_busySince = getTimer();
			};
			s_phase = phase || "";
			s_current = current;
			s_total = total;
			s_detail = nextDetail;
			softLog("progress phase=" + s_phase + " " + s_current + "/" + s_total
				+ (s_detail ? " id=" + s_detail : ""));
			writeProgressFile();
			ensureHud();
			refreshHud();
		}

		/** Stage preview draw — hide progress HUD so rasterRoot is the live match. */
		public static function hideForCapture():void
		{
			if (s_hud)
			{
				s_hud.visible = false;
			};
		}

		public static function showAfterCapture():void
		{
			if (!s_active || s_exited)
			{
				return;
			};
			ensureHud();
			if (s_hud)
			{
				s_hud.visible = true;
			};
			refreshHud();
		}

		public static function noteCharsDone():void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			s_charsDone = true;
			softLog("chars done");
			report("stages", 0, s_stages ? s_stages.length : 0, "queueing…");
			tryFinish();
		}

		public static function noteStagesDone():void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			s_stagePump = false;
			s_stagesDone = true;
			softLog("stages done");
			report("done", 1, 1, "");
			tryFinish();
		}

		private static function ensureLoaded():void
		{
			var file:File;
			var data:Object;
			var list:Array;
			var i:int;
			var id:String;
			if (s_loaded)
			{
				return;
			};
			s_loaded = true;
			s_active = false;
			s_characters = {};
			s_charCount = 0;
			s_stages = [];
			s_charsDone = false;
			s_stagesDone = false;
			s_exited = false;
			s_phase = "boot";
			s_current = 0;
			s_total = 0;
			s_detail = "";
			s_charDoneCount = 0;
			s_stageDoneCount = 0;
			s_stageTotal = 0;
			try
			{
				file = File.applicationDirectory.resolvePath("expansions/state/extract.json");
				if (!file.exists)
				{
					return;
				};
				var doneFile:File = File.applicationDirectory.resolvePath("expansions/state/extract.done");
				var ageMs:Number = 0;
				try
				{
					if (file.modificationDate)
					{
						ageMs = new Date().time - file.modificationDate.time;
					};
				}
				catch (ageErr:*)
				{
					ageMs = 0;
				};
				// If extract.done already exists or extract.json is older than 90s, this job is an
				// orphan from an interrupted Mod Manager install — clean it up and boot normally.
				if ((doneFile && doneFile.exists) || ageMs > 90000)
				{
					softLog("stale extract.json ignored done=" + (doneFile && doneFile.exists ? 1 : 0) + " ageMs=" + int(ageMs));
					deleteStateFiles(true);
					return;
				};
				data = JsonFile.read(file);
				if (!data)
				{
					deleteStateFiles(true);
					return;
				};
				list = data.characters as Array;
				if (list)
				{
					i = 0;
					while (i < list.length)
					{
						id = String(list[i] || "");
						i++;
						if (id && !s_characters[id])
						{
							s_characters[id] = true;
							s_characters[id.toLowerCase()] = true;
							// Alias sanitized form so folder "Dio Brando" matches scan id Dio_Brando.
							if (sanitizeId(id) && sanitizeId(id) != id)
							{
								s_characters[sanitizeId(id)] = true;
								s_characters[sanitizeId(id).toLowerCase()] = true;
							};
							s_charCount++;
						};
					};
				};
				list = data.stages as Array;
				if (list)
				{
					i = 0;
					while (i < list.length)
					{
						id = String(list[i] || "");
						i++;
						if (id)
						{
							s_stages.push(id);
						};
					};
				};
				s_active = true;
				s_stageTotal = s_stages ? s_stages.length : 0;
				if (s_charCount < 1)
				{
					s_charsDone = true;
				};
				if (!s_stages || s_stages.length < 1)
				{
					s_stagesDone = true;
				};
				softLog("load chars=" + s_charCount + " stages=" + s_stages.length);
				report("boot", 0, s_charCount + s_stageTotal, "starting…");
				ensureHud();
				armHud();
				if (s_charsDone && s_stagesDone)
				{
					tryFinish();
				};
			}
			catch (err:*)
			{
				softLog("load err " + err);
				s_active = false;
			};
		}

		private static function tryFinish():void
		{
			var out:File;
			var stream:FileStream;
			var app:*;
			if (!s_active || s_exited || !s_charsDone || !s_stagesDone)
			{
				return;
			};
			s_exited = true;
			try
			{
				out = File.applicationDirectory.resolvePath("expansions/state/extract.done");
				out = new File(out.nativePath);
				stream = new FileStream();
				stream.open(out, FileMode.WRITE);
				stream.writeUTFBytes("ok\n");
				stream.close();
			}
			catch (writeErr:*)
			{
				softLog("done write err " + writeErr);
			};
			// Remove extract.json on finish so a direct SSF2 launch can never re-run this job.
			deleteStateFiles(false);
			softLog("exit chars=1 stages=1");
			removeHud();
			try
			{
				app = NativeApplication.nativeApplication;
				if (app)
				{
					app.exit();
				};
			}
			catch (exitErr:*)
			{
				softLog("exit err " + exitErr);
			};
		}

		private static function deleteStateFiles(includeDone:Boolean):void
		{
			var rels:Array = includeDone
				? ["expansions/state/extract.json", "expansions/state/extract.done", "expansions/state/extract.progress.json"]
				: ["expansions/state/extract.json"];
			var i:int = 0;
			while (i < rels.length)
			{
				try
				{
					var f:File = File.applicationDirectory.resolvePath(String(rels[i]));
					f = new File(f.nativePath);
					if (f.exists)
					{
						f.deleteFile();
					};
				}
				catch (delErr:*)
				{
				};
				i++;
			};
		}

		private static function writeProgressFile():void
		{
			var out:File;
			var payload:Object;
			var detailOut:String;
			var sec:int;
			try
			{
				out = File.applicationDirectory.resolvePath("expansions/state/extract.progress.json");
				out = new File(out.nativePath);
				detailOut = s_detail || "";
				if (detailOut && s_busySince > 0)
				{
					sec = int((getTimer() - s_busySince) / 1000);
					if (sec > 0)
					{
						detailOut = detailOut + " (" + sec + "s)";
					};
				};
				payload = {
					phase: s_phase || "",
					current: s_current,
					total: s_total,
					detail: detailOut,
					charsTotal: s_charCount,
					charsDone: s_charDoneCount,
					stagesTotal: s_stageTotal,
					stagesDone: s_stageDoneCount,
					busyMs: s_busySince > 0 ? (getTimer() - s_busySince) : 0
				};
				JsonFile.write(out, payload, true);
			}
			catch (err:*)
			{
				/* ignore — HUD still works */
			};
		}

		private static function armHud():void
		{
			var root:*;
			if (s_listening)
			{
				return;
			};
			try
			{
				root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
				if (root)
				{
					root.addEventListener(Event.ENTER_FRAME, onHudFrame, false, 0, true);
					s_listening = true;
				};
			}
			catch (e0:*)
			{
			};
		}

		private static function onHudFrame(e:Event):void
		{
			var now:int;
			if (!s_active || s_exited)
			{
				removeHud();
				return;
			};
			now = getTimer();
			// Refresh ~4×/sec when a long bake would otherwise leave the bar idle.
			if (s_detail && (now - s_lastHudBeat) >= 250)
			{
				s_lastHudBeat = now;
				writeProgressFile();
			};
			ensureHud();
			refreshHud();
		}

		private static function ensureHud():void
		{
			var root:*;
			var st:Stage;
			var w:Number;
			var h:Number;
			var fmtTitle:TextFormat;
			var fmtBody:TextFormat;
			try
			{
				root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			}
			catch (e0:*)
			{
				root = null;
			};
			if (!root)
			{
				return;
			};
			st = root.stage as Stage;
			w = st ? st.stageWidth : 853;
			h = st ? st.stageHeight : 480;
			if (w < 100)
			{
				w = 853;
			};
			if (h < 100)
			{
				h = 480;
			};
			if (!s_hud)
			{
				s_hud = new Sprite();
				s_hud.mouseEnabled = true;
				s_hud.mouseChildren = false;
				fmtTitle = new TextFormat("_sans", 22, 0xffffff, true);
				fmtBody = new TextFormat("_sans", 16, 0xdddddd);
				s_title = new TextField();
				s_title.defaultTextFormat = fmtTitle;
				s_title.autoSize = TextFieldAutoSize.LEFT;
				s_title.selectable = false;
				s_title.text = "Preparing imported mods";
				s_phaseTf = new TextField();
				s_phaseTf.defaultTextFormat = fmtBody;
				s_phaseTf.autoSize = TextFieldAutoSize.LEFT;
				s_phaseTf.selectable = false;
				s_detailTf = new TextField();
				s_detailTf.defaultTextFormat = fmtBody;
				s_detailTf.autoSize = TextFieldAutoSize.LEFT;
				s_detailTf.selectable = false;
				s_barBg = new Sprite();
				s_barFill = new Sprite();
				s_hud.addChild(s_title);
				s_hud.addChild(s_phaseTf);
				s_hud.addChild(s_detailTf);
				s_hud.addChild(s_barBg);
				s_hud.addChild(s_barFill);
			};
			s_hud.graphics.clear();
			s_hud.graphics.beginFill(0x0c0c10, 1);
			s_hud.graphics.drawRect(0, 0, w, h);
			s_hud.graphics.endFill();
			s_title.x = 48;
			s_title.y = h * 0.32;
			s_phaseTf.x = 48;
			s_phaseTf.y = s_title.y + 40;
			s_detailTf.x = 48;
			s_detailTf.y = s_phaseTf.y + 28;
			s_barBg.graphics.clear();
			s_barBg.graphics.beginFill(0x2a2a32, 1);
			s_barBg.graphics.drawRect(0, 0, Math.min(520, w - 96), 14);
			s_barBg.graphics.endFill();
			s_barBg.x = 48;
			s_barBg.y = s_detailTf.y + 36;
			s_barFill.x = s_barBg.x;
			s_barFill.y = s_barBg.y;
			if (s_hud.parent != root)
			{
				root.addChild(s_hud);
			}
			else
			{
				try
				{
					root.setChildIndex(s_hud, root.numChildren - 1);
				}
				catch (zErr:*)
				{
				};
			};
		}

		private static function refreshHud():void
		{
			var label:String;
			var frac:Number;
			var barW:Number;
			if (!s_hud)
			{
				return;
			};
			if (s_phase == "characters")
			{
				label = "CSS portraits  " + s_current + " / " + s_total;
			}
			else if (s_phase == "stages")
			{
				label = "Stage previews  " + s_current + " / " + s_total;
			}
			else if (s_phase == "done")
			{
				label = "Finishing…";
			}
			else
			{
				label = "Starting  (" + s_charCount + " characters, "
					+ (s_stages ? s_stages.length : 0) + " stages)";
			};
			s_phaseTf.text = label;
			if (s_detail)
			{
				var sec:int = s_busySince > 0 ? int((getTimer() - s_busySince) / 1000) : 0;
				s_detailTf.text = sec > 0
					? ("Now: " + s_detail + "  (" + sec + "s)")
					: ("Now: " + s_detail);
			}
			else
			{
				s_detailTf.text = "";
			};
			frac = s_total > 0 ? (s_current / s_total) : 0;
			if (frac < 0)
			{
				frac = 0;
			};
			if (frac > 1)
			{
				frac = 1;
			};
			barW = s_barBg.width * frac;
			s_barFill.graphics.clear();
			s_barFill.graphics.beginFill(0xf0c040, 1);
			s_barFill.graphics.drawRect(0, 0, barW, 14);
			s_barFill.graphics.endFill();
		}

		private static function removeHud():void
		{
			var root:*;
			if (s_listening)
			{
				try
				{
					root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
					if (root)
					{
						root.removeEventListener(Event.ENTER_FRAME, onHudFrame);
					};
				}
				catch (e0:*)
				{
				};
				s_listening = false;
			};
			if (s_hud && s_hud.parent)
			{
				try
				{
					s_hud.parent.removeChild(s_hud);
				}
				catch (e1:*)
				{
				};
			};
			s_hud = null;
			s_title = null;
			s_phaseTf = null;
			s_detailTf = null;
			s_barBg = null;
			s_barFill = null;
		}

		private static function softLog(msg:String):void
		{
			var line:String;
			line = "[soft_extract] " + msg;
			try
			{
				EngineRefs.gameLog(line);
			}
			catch (e0:*)
			{
				trace(line);
			};
		}
	}
}
