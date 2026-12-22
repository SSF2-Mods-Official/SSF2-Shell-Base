package
{
	import flash.display.Stage;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.system.System;
	import flash.utils.getTimer;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Lightweight match frame-drop watchdog. Measures real frame delta during active matches,
	 * buffers severe unexpected hitches in RAM (zero disk I/O mid-match), and flushes them to
	 * expansions/state/frame-drops.log on MATCH_END for post-match root-cause review.
	 */
	public class FrameDropLoggerMod
	{
		private static const LOG_REL_PATH:String = "expansions/state/frame-drops.log";
		private static const WARMUP_FRAMES:int = 20;
		private static const MAX_EVENTS_PER_MATCH:int = 200;
		private static const MAX_LOG_BYTES:int = 1024 * 1024;

		private var m_host:*;
		private var m_stage:Stage;
		private var m_inMatch:Boolean = false;
		private var m_matchFrame:int = 0;
		private var m_lastTickMs:int = 0;
		private var m_lastMemBytes:Number = 0;
		private var m_stageId:String = "";
		private var m_buffer:Array = [];
		private var m_maxDtMs:int = 0;
		private var m_dropCount:int = 0;

		public function onBoot(host:*):void
		{
			m_host = host;
			try
			{
				if (host && host["addHook"] is Function)
				{
					host["addHook"]("MATCH_START", onMatchStart);
					host["addHook"]("MATCH_END", onMatchEnd);
				};
			}
			catch (err:*)
			{
				trace("[framedrops] hook attach failed: " + err);
			};
		}

		private function resolveStage():Stage
		{
			if (m_stage)
			{
				return m_stage;
			};
			try
			{
				var main:* = EngineRefs.ssf2("Main");
				if (main && ("Stage" in main) && main["Stage"] is Stage)
				{
					m_stage = main["Stage"] as Stage;
					return m_stage;
				};
				if (m_host && ("stage" in m_host) && m_host["stage"] is Stage)
				{
					m_stage = m_host["stage"] as Stage;
					return m_stage;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private function onMatchStart(ctx:Object = null):void
		{
			flushBuffer();
			m_inMatch = true;
			m_matchFrame = 0;
			m_lastTickMs = getTimer();
			m_lastMemBytes = System.totalMemoryNumber;
			m_stageId = readStageId(ctx);
			m_buffer = [];
			m_maxDtMs = 0;
			m_dropCount = 0;

			var st:Stage = resolveStage();
			if (st)
			{
				st.removeEventListener(Event.ENTER_FRAME, onEnterFrame);
				st.addEventListener(Event.ENTER_FRAME, onEnterFrame, false, 0, true);
			};
		}

		private function onMatchEnd(ctx:Object = null):void
		{
			m_inMatch = false;
			if (m_stage)
			{
				m_stage.removeEventListener(Event.ENTER_FRAME, onEnterFrame);
			};
			flushBuffer();
		}

		private function onEnterFrame(e:Event):void
		{
			if (!m_inMatch)
			{
				return;
			};
			var now:int = getTimer();
			var dt:int = now - m_lastTickMs;
			m_lastTickMs = now;

			var memNow:Number = System.totalMemoryNumber;
			var memDeltaMB:Number = (memNow - m_lastMemBytes) / (1024 * 1024);
			m_lastMemBytes = memNow;

			m_matchFrame++;
			if (m_matchFrame <= WARMUP_FRAMES)
			{
				return;
			};

			// Ignore paused frames so opening pause menu doesn't log as a hitch.
			if (isMatchPaused())
			{
				return;
			};

			var fps:Number = (m_stage && m_stage.frameRate >= 15) ? m_stage.frameRate : 30;
			var targetMs:Number = 1000.0 / fps;
			var thresholdMs:int = Math.max(55, Math.round(targetMs * 2.5));
			if (dt < thresholdMs)
			{
				return;
			};

			m_dropCount++;
			if (dt > m_maxDtMs)
			{
				m_maxDtMs = dt;
			};
			if (m_buffer.length >= MAX_EVENTS_PER_MATCH)
			{
				return;
			};

			var memMB:Number = memNow / (1024 * 1024);
			var hint:String = dt >= 1500 ? "freeze_or_alttab"
				: (memDeltaMB <= -4.0 ? "gc_pause"
				: (memDeltaMB >= 4.0 ? "asset_alloc" : "script_or_render"));

			var snapshot:String = captureMatchSnapshot();
			var line:String = "[" + formatTimestamp() + "]"
				+ " dt=" + dt + "ms"
				+ " target=" + Math.round(targetMs) + "ms"
				+ " frame=" + m_matchFrame
				+ " stage=" + (m_stageId || "unknown")
				+ " hint=" + hint
				+ " mem=" + memMB.toFixed(1) + "MB"
				+ " dMem=" + (memDeltaMB >= 0 ? "+" : "") + memDeltaMB.toFixed(1) + "MB"
				+ (snapshot.length > 0 ? " " + snapshot : "");

			m_buffer.push(line);
		}

		private function isMatchPaused():Boolean
		{
			try
			{
				var api:* = EngineRefs.ssf2("api.SSF2API");
				if (api && ("isPaused" in api) && api["isPaused"] is Function)
				{
					return Boolean(api["isPaused"]());
				};
				var sd:* = currentStageData();
				if (sd && ("GameRef" in sd) && sd["GameRef"] && ("Paused" in sd["GameRef"]))
				{
					return Boolean(sd["GameRef"]["Paused"]);
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		private function currentStageData():*
		{
			try
			{
				var ge:* = EngineRefs.ssf2("engine.GameEngine");
				if (ge && ("Instance" in ge) && ge["Instance"] && ("StageData" in ge["Instance"]))
				{
					return ge["Instance"]["StageData"];
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private function readStageId(ctx:Object):String
		{
			try
			{
				if (ctx && ctx["stageId"])
				{
					return String(ctx["stageId"]);
				};
				var sd:* = currentStageData();
				if (sd && ("LevelData" in sd) && sd["LevelData"] && ("stage" in sd["LevelData"]))
				{
					return String(sd["LevelData"]["stage"]);
				};
				if (sd && ("StageStats" in sd) && sd["StageStats"] && ("StatsName" in sd["StageStats"]))
				{
					return String(sd["StageStats"]["StatsName"]);
				};
			}
			catch (err:*)
			{
			};
			return "";
		}

		private function captureMatchSnapshot():String
		{
			var parts:Array = [];
			try
			{
				var api:* = EngineRefs.ssf2("api.SSF2API");
				if (!api)
				{
					return "";
				};
				if ("getPlayers" in api && api["getPlayers"] is Function)
				{
					var players:Array = api["getPlayers"]() as Array;
					if (players && players.length > 0)
					{
						var chars:Array = [];
						for (var i:int = 0; i < players.length; i++)
						{
							var p:* = players[i];
							if (!p)
							{
								continue;
							};
							var cname:String = "?";
							var st:String = "";
							var atk:String = "";
							try
							{
								if ("getMC" in p && p["getMC"] is Function)
								{
									var mc:* = p["getMC"]();
									if (mc && ("currentLabel" in mc) && mc["currentLabel"])
									{
										atk = String(mc["currentLabel"]);
									};
								};
								if ("getCharacterStat" in p && p["getCharacterStat"] is Function)
								{
									cname = String(p["getCharacterStat"]("statsName") || "?");
								};
								if ("getState" in p && p["getState"] is Function)
								{
									st = String(p["getState"]());
								};
							}
							catch (perr:*)
							{
							};
							chars.push(cname + (st.length > 0 ? ":" + st : "") + (atk.length > 0 ? ":" + atk : ""));
						};
						if (chars.length > 0)
						{
							parts.push("chars=[" + chars.join(",") + "]");
						};
					};
				};
				if ("getProjectiles" in api && api["getProjectiles"] is Function)
				{
					var projs:Array = api["getProjectiles"]() as Array;
					parts.push("proj=" + (projs ? projs.length : 0));
				};
				if ("getItems" in api && api["getItems"] is Function)
				{
					var items:Array = api["getItems"]() as Array;
					parts.push("items=" + (items ? items.length : 0));
				};
			}
			catch (err:*)
			{
			};
			return parts.join(" ");
		}

		private function flushBuffer():void
		{
			if (m_buffer.length == 0)
			{
				return;
			};
			var lines:Array = m_buffer;
			m_buffer = [];
			try
			{
				var f:File = File.applicationDirectory.resolvePath(LOG_REL_PATH);
				var target:File = new File(f.nativePath);
				if (target.parent && !target.parent.exists)
				{
					target.parent.createDirectory();
				};
				var mode:String = FileMode.APPEND;
				if (target.exists && target.size > MAX_LOG_BYTES)
				{
					mode = FileMode.WRITE;
				};
				var fs:FileStream = new FileStream();
				fs.open(target, mode);
				fs.writeUTFBytes(
					"--- match stage=" + (m_stageId || "unknown")
					+ " drops=" + m_dropCount
					+ " maxDt=" + m_maxDtMs + "ms ---\n"
					+ lines.join("\n") + "\n");
				fs.close();
			}
			catch (err:*)
			{
				trace("[framedrops] flush failed: " + err);
			};
		}

		private static function formatTimestamp():String
		{
			var d:Date = new Date();
			return d.fullYear
				+ "-" + pad2(d.month + 1)
				+ "-" + pad2(d.date)
				+ " " + pad2(d.hours)
				+ ":" + pad2(d.minutes)
				+ ":" + pad2(d.seconds);
		}

		private static function pad2(n:int):String
		{
			return n < 10 ? "0" + n : String(n);
		}
	}
}
