package
{
	import ssf2mm.shared.EngineRefs;
	import flash.display.Sprite;
	import flash.display.Stage;
	import flash.events.KeyboardEvent;
	import flash.filesystem.File;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.utils.getQualifiedClassName;
	import flash.utils.setTimeout;

	/**
	 * Auto-records SSF2 matches (including the Match Results screen!) to MP4 (H.264 High + AAC)
	 * via Windows.Graphics.Capture + Media Foundation in com.masterwex.ane.upscaler.
	 *
	 * - Saves to Documents/SSF2 Recordings/ using SSF2's friendly replay naming format.
	 * - Keeps the last 10 auto-recorded matches automatically.
	 * - Zero on-screen overlay during auto-recording so videos stay completely clean.
	 * - Ctrl+Shift+Q cycles quality: Discord (<10MB) -> High (720p) -> Max (Native 6Mbps).
	 * - Ctrl+Shift+R starts/stops a manual recording anytime.
	 */
	public class MatchRecorderMod extends Sprite
	{
		private static const MOD_ID:String = "match_recorder";
		private static const SAVE_AUTO_KEY:String = "match_recorder.autoEnabled";
		private static const SAVE_QUAL_KEY:String = "match_recorder.qualityMode";
		private static const SAVE_MAX_KEY:String = "match_recorder.maxRecordings";

		private static const QUAL_DISCORD:int = 0; // 640x360 @ 700kbps + 96k AAC (~5.8 MB/min)
		private static const QUAL_HIGH:int    = 1; // <=720p  @ 2400kbps + 192k AAC (~18 MB/min)
		private static const QUAL_MAX:int     = 2; // Native  @ 6000kbps + 192k AAC (~46 MB/min)

		private var m_host:*;
		private var m_stage:Stage;
		private var m_autoEnabled:Boolean;
		private var m_qualMode:int;
		private var m_maxRecordings:int;
		private var m_recording:Boolean;
		private var m_isAutoRec:Boolean;
		private var m_waitingResultsExit:Boolean;
		private var m_pendingSeq:int;
		private var m_currentPath:String;
		private var m_thumbPath:String;
		private var m_thumbTargetPath:String;
		private var m_cachedPortraits:Array;
		private var m_banner:TextField;
		private var m_bannerSeq:int;

		public function MatchRecorderMod()
		{
			super();
			m_autoEnabled = true;
			m_qualMode = QUAL_DISCORD;
			m_maxRecordings = 10;
			m_recording = false;
			m_isAutoRec = false;
			m_waitingResultsExit = false;
			m_pendingSeq = 0;
			m_currentPath = "";
			m_thumbPath = "";
			m_thumbTargetPath = "";
			m_cachedPortraits = null;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host) return;
			loadSettings();

			host.addHook("QUEUE_MATCH_RESOURCES", onQueueResources);
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("MATCH_END", onMatchEnd);
			host.addHook("MODE_END", onModeEnd);
			host.addHook("MENU_SHOW", onMenuShow);
			host.addEventListener("match_recorder.settingsChanged", onSettingsChanged);

			try
			{
				var mainCls:* = EngineRefs.Main;
				if (mainCls && mainCls.Root && mainCls.Root.stage)
				{
					m_stage = mainCls.Root.stage;
					m_stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, false, 0, true);
				}
			}
			catch (err:*) {}
		}

		public function onBootEnd():void
		{
			m_pendingSeq++;
			stopRec(false);
			if (m_stage) m_stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
			if (m_banner && m_banner.parent) m_banner.parent.removeChild(m_banner);
			m_banner = null;
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("QUEUE_MATCH_RESOURCES", onQueueResources);
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeHook"]("MODE_END", onModeEnd);
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
					m_host["removeEventListener"]("match_recorder.settingsChanged", onSettingsChanged);
				}
				catch (err:*) {}
			}
			m_host = null;
		}

		private function onSettingsChanged(e:*):void
		{
			loadSettings();
		}

		private function loadSettings():void
		{
			m_autoEnabled = true;
			m_qualMode = QUAL_DISCORD;
			m_maxRecordings = 10;
			if (!m_host) return;
			try
			{
				var a:* = m_host.saveExtGet(SAVE_AUTO_KEY, true);
				m_autoEnabled = (a !== false && a !== "false" && a !== 0);
				var q:int = int(m_host.saveExtGet(SAVE_QUAL_KEY, QUAL_DISCORD));
				if (q >= 0 && q <= 2) m_qualMode = q;
				var mx:int = int(m_host.saveExtGet(SAVE_MAX_KEY, 10));
				if (mx >= 0) m_maxRecordings = mx;
			}
			catch (err:*) {}
		}

		private function saveSettings():void
		{
			if (!m_host) return;
			try { m_host.saveExtSet(SAVE_QUAL_KEY, m_qualMode); } catch (err:*) {}
		}

		private function qualityLabel():String
		{
			if (m_qualMode == QUAL_HIGH) return "High (720p, 2.4 Mbps)";
			if (m_qualMode == QUAL_MAX)  return "Max (Native, 6 Mbps)";
			return "Discord (360p, 700 kbps)";
		}

		private function qualityBitrate():int
		{
			if (m_qualMode == QUAL_HIGH) return 2400;
			if (m_qualMode == QUAL_MAX)  return 6000;
			return 700;
		}

		private function onKeyDown(e:KeyboardEvent):void
		{
			if (!e.ctrlKey || !e.shiftKey) return;
			// Ctrl + Shift + R toggles manual recording
			if (e.keyCode == 82)
			{
				if (m_recording) stopRec(true);
				else startRec(false);
			}
			// Ctrl + Shift + Q cycles recording quality (Discord -> High -> Max)
			else if (e.keyCode == 81)
			{
				m_qualMode = (m_qualMode + 1) % 3;
				saveSettings();
				showBanner("Recording Quality: " + qualityLabel());
			}
		}

		private function onQueueResources(args:*):void
		{
			// Grab full-body CSS PA portraits (<StatsName>_charselect) right before CSS unloads!
			try
			{
				var gameObj:* = (args && ("game" in args)) ? args.game : null;
				if (!gameObj)
				{
					var mc:* = EngineRefs.MenuController;
					if (mc && mc.characterSelectMenu && ("GameObj" in mc.characterSelectMenu))
					{
						gameObj = mc.characterSelectMenu.GameObj;
					}
				}
				if (gameObj)
				{
					MatchThumbBuilder.disposePortraits(m_cachedPortraits);
					m_cachedPortraits = MatchThumbBuilder.captureCssPortraits(gameObj);
				}
			}
			catch (err:*) {}
		}

		private function isTrainingMode():Boolean
		{
			try
			{
				var gc:* = EngineRefs.GameController;
				var sd:* = gc ? gc.stageData : null;
				var game:* = (sd && ("GameRef" in sd)) ? sd.GameRef : (gc ? gc.currentGame : null);
				if (!game) return false;
				var gm:* = game.GameMode;
				var modeCls:* = EngineRefs.ssf2("enums.Mode");
				if (modeCls && ("TRAINING" in modeCls) && gm == modeCls.TRAINING)
				{
					return true;
				}
				if (gm is String && String(gm).toLowerCase().indexOf("training") >= 0)
				{
					return true;
				}
			}
			catch (err:*) {}
			return false;
		}

		private function isAttractMode():Boolean
		{
			try
			{
				if (m_host && ("getSessionFlag" in m_host))
				{
					return Boolean(m_host.getSessionFlag("attractActive", false));
				}
			}
			catch (err:*) {}
			return false;
		}

		private function onMatchStart(args:*):void
		{
			// Never interrupt an active manual recording when a match begins
			if (m_recording && !m_isAutoRec)
			{
				return;
			}
			// If previous match was still recording on results screen, finalize it first
			if (m_recording && m_isAutoRec)
			{
				stopRec(false);
			}
			m_waitingResultsExit = false;
			if (!m_autoEnabled || isTrainingMode() || isAttractMode()) return;

			var seq:int = ++m_pendingSeq;
			setTimeout(function():void {
				if (m_pendingSeq != seq) return;
				if (m_recording && !m_isAutoRec) return;
				if (isTrainingMode() || isAttractMode()) return;
				startRec(true);
			}, 300);
		}

		private function onMatchEnd(args:*):void
		{
			m_pendingSeq++;
			if (m_recording && m_isAutoRec)
			{
				// Render the final match thumbnail NOW while StageData has finalized Winner + VcamBG!
				try
				{
					var gc:* = EngineRefs.GameController;
					var sd:* = gc ? gc.stageData : null;
					if (sd && m_thumbTargetPath && MatchThumbBuilder.buildToJpeg(sd, m_thumbTargetPath, m_cachedPortraits))
					{
						m_thumbPath = m_thumbTargetPath;
						EngineRefs.gameLog("[match_recorder] final thumbnail saved -> " + m_thumbPath);
					}
				}
				catch (tErr:*) {}
				MatchThumbBuilder.disposePortraits(m_cachedPortraits);
				m_cachedPortraits = null;

				// Keep recording through the Match Results screen until the player exits Results!
				m_waitingResultsExit = true;
				var seq:int = m_pendingSeq;
				// Safety cap: auto-stop if player leaves Results sitting idle for 45 seconds
				setTimeout(function():void {
					if (m_pendingSeq == seq && m_recording && m_isAutoRec && m_waitingResultsExit)
					{
						stopRec(false);
					}
				}, 45000);
			}
		}

		private function onModeEnd(args:*):void
		{
			m_pendingSeq++;
			if (m_recording && m_isAutoRec)
			{
				stopRec(false);
			}
		}

		private function onMenuShow(args:*):void
		{
			var menuName:String = "";
			var menuObj:* = null;
			try
			{
				menuObj = (args && ("menu" in args)) ? args.menu : args;
				if (menuObj != null) menuName = getQualifiedClassName(menuObj);
			}
			catch (err:*) {}

			if (!m_recording || !m_isAutoRec || !m_waitingResultsExit) return;
			if (menuName.indexOf("MatchResults") >= 0 || menuName.indexOf("Results") >= 0)
			{
				return;
			}
			m_waitingResultsExit = false;
			stopRec(false);
		}

		private function getRecordingsDir():File
		{
			var dir:File = File.documentsDirectory.resolvePath("SSF2 Recordings");
			if (!dir.exists) dir.createDirectory();
			return dir;
		}

		private function getThumbnailsDir(recDir:File):File
		{
			var dir:File = recDir.resolvePath("Thumbnails");
			if (!dir.exists) dir.createDirectory();
			return dir;
		}

		private function pruneOldRecordings(dir:File):void
		{
			if (m_maxRecordings <= 0) return; // Unlimited
			try
			{
				var thumbDir:File = getThumbnailsDir(dir);
				var files:Array = dir.getDirectoryListing();
				var mp4s:Array = [];
				for (var i:int = 0; i < files.length; i++)
				{
					var f:File = files[i] as File;
					if (f && !f.isDirectory && f.extension && f.extension.toLowerCase() == "mp4" && f.name.indexOf("Manual ") != 0)
					{
						mp4s.push({ file: f, mtime: f.modificationDate ? f.modificationDate.time : 0 });
					}
				}
				mp4s.sortOn("mtime", Array.NUMERIC);
				while (mp4s.length >= m_maxRecordings)
				{
					var oldest:File = mp4s.shift().file as File;
					try
					{
						oldest.deleteFile();
						EngineRefs.gameLog("[match_recorder] pruned old recording: " + oldest.name);
						// Also prune its matching thumbnail in Thumbnails/
						var baseName:String = oldest.name.substr(0, oldest.name.length - 4);
						var oldThumb:File = thumbDir.resolvePath(baseName + ".jpg");
						if (oldThumb.exists) oldThumb.deleteFile();
					}
					catch (delErr:*) {}
				}
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[match_recorder] prune err: " + err);
			}
		}

		private static function pad2(n:int):String
		{
			return (n < 10) ? ("0" + n) : String(n);
		}

		private function buildFriendlyFilename(isMatch:Boolean, dir:File):String
		{
			var base:String = "";
			if (isMatch)
			{
				try
				{
					var gc:* = EngineRefs.GameController;
					var sd:* = gc ? gc.stageData : null;
					var utils:* = EngineRefs.Utils;
					if (sd && utils && ("generateReplaySaveFileName" in utils))
					{
						base = String(utils.generateReplaySaveFileName(sd));
					}
				}
				catch (err:*) {}
			}

			if (!base)
			{
				var d:Date = new Date();
				var h12:int = d.hours % 12;
				if (h12 == 0) h12 = 12;
				var ampm:String = (d.hours < 12) ? "AM" : "PM";
				base = (isMatch ? "" : "Manual ") +
					d.fullYear + "-" + pad2(d.month + 1) + "-" + pad2(d.date) + " " +
					h12 + "." + pad2(d.minutes) + "." + pad2(d.seconds) + " " + ampm;
			}

			base = base.replace(/[\\\/:\*\?"<>\|]/g, "").replace(/\s+/g, " ");
			if (base.length > 140)
			{
				base = base.substr(0, 140);
				while (base.length > 0 && base.charAt(base.length - 1) == " ")
				{
					base = base.substr(0, base.length - 1);
				}
			}

			var candidate:String = base + ".mp4";
			var idx:int = 2;
			while (dir.resolvePath(candidate).exists && idx < 99)
			{
				candidate = base + " (" + idx + ").mp4";
				idx++;
			}
			return candidate;
		}

		private function startRec(isMatch:Boolean):void
		{
			var upCls:* = EngineRefs.cls("com.masterwex.ane.upscaler.Upscaler");
			if (!upCls)
			{
				EngineRefs.gameLog("[match_recorder] Upscaler ANE class not found");
				return;
			}
			try
			{
				if (isMatch && m_recording && !m_isAutoRec) return;
				if (m_recording) stopRec(false);
				var dir:File = getRecordingsDir();
				if (isMatch) pruneOldRecordings(dir);

				var fname:String = buildFriendlyFilename(isMatch, dir);
				var outFile:File = dir.resolvePath(fname);
				m_currentPath = outFile.nativePath;
				var ok:Boolean = Boolean(upCls.startRecording(m_currentPath, 30, qualityBitrate(), false));
				m_recording = ok;
				m_isAutoRec = isMatch;
				m_waitingResultsExit = false;

				if (ok)
				{
					EngineRefs.gameLog("[match_recorder] recording started (" + qualityLabel() + ") -> " + m_currentPath);
					if (!isMatch) showBanner("Manual recording started (" + qualityLabel() + ")");
					if (isMatch)
					{
						var thumbDir:File = getThumbnailsDir(dir);
						var thumbBase:String = fname.substr(0, fname.length - 4);
						m_thumbTargetPath = thumbDir.resolvePath(thumbBase + ".jpg").nativePath;
						m_thumbPath = "";
						// Fill any missing portraits from live HUD charHead at 1x pixel-perfect (keeps CSS full-body PAs if captured!)
						var snapRecPath:String = m_currentPath;
						setTimeout(function():void {
							if (!m_recording || m_currentPath != snapRecPath) return;
							try
							{
								var gc:* = EngineRefs.GameController;
								var sd:* = gc ? gc.stageData : null;
								if (sd) m_cachedPortraits = MatchThumbBuilder.fillLivePortraits(sd, m_cachedPortraits);
							}
							catch (pErr:*) {}
						}, 2000);
					}
				}
				else
				{
					EngineRefs.gameLog("[match_recorder] startRecording failed: " + upCls.getRecordInfo());
				}
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[match_recorder] startRec err: " + err);
			}
		}

		private function stopRec(showMsg:Boolean):void
		{
			var upCls:* = EngineRefs.cls("com.masterwex.ane.upscaler.Upscaler");
			var mp4Path:String = m_currentPath;
			var thumbPath:String = m_thumbPath;
			m_thumbPath = "";
			if (upCls)
			{
				try
				{
					var info:String = String(upCls.getRecordInfo());
					upCls.stopRecording();
					EngineRefs.gameLog("[match_recorder] stopped -> " + mp4Path + " | " + info);
					if (thumbPath && mp4Path)
					{
						var embedded:Boolean = Boolean(upCls.embedCoverArt(mp4Path, thumbPath));
						EngineRefs.gameLog("[match_recorder] embedCoverArt ok=" + embedded + " thumb=" + thumbPath);
					}
				}
				catch (err:*) {}
			}
			m_recording = false;
			m_isAutoRec = false;
			m_waitingResultsExit = false;
			MatchThumbBuilder.disposePortraits(m_cachedPortraits);
			m_cachedPortraits = null;
			if (showMsg) showBanner("Recording saved!");
		}

		private function showBanner(msg:String):void
		{
			if (!m_stage) return;
			try
			{
				if (!m_banner)
				{
					m_banner = new TextField();
					m_banner.autoSize = TextFieldAutoSize.LEFT;
					m_banner.selectable = false;
					m_banner.mouseEnabled = false;
					m_banner.background = true;
					m_banner.backgroundColor = 0x000000;
					m_banner.alpha = 0.85;
					m_banner.defaultTextFormat = new TextFormat("_typewriter", 12, 0x55FFAA, true);
					m_banner.x = 6;
					m_banner.y = 54;
					m_stage.addChild(m_banner);
				}
				m_banner.text = "[REC] " + msg;
				m_banner.visible = true;
				if (m_banner.parent == m_stage)
				{
					m_stage.setChildIndex(m_banner, m_stage.numChildren - 1);
				}
				var seq:int = ++m_bannerSeq;
				setTimeout(function():void {
					if (m_banner && m_bannerSeq == seq) m_banner.visible = false;
				}, 2800);
			}
			catch (err:*) {}
		}
	}
}
