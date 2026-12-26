package com.mcleodgaming.ssf2.util
{
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
	import flash.media.SoundMixer;
	import flash.media.SoundTransform;
	import flash.utils.ByteArray;
	import flash.utils.getTimer;
	import ssf2mm.shared.EngineRefs;

	/**
	 * First boot: expansion stages missing stagepreview.png boot a silent 4P
	 * match (invisible sandbags), screenshot the live camera, then endMatch.
	 * Stock stages never queue.
	 */
	public class ExpansionStagePreviewCapture
	{
		private static const OUT_W:int = 440;
		private static const OUT_H:int = 280;
		private static const SETTLE_FRAMES:int = 24;
		/** After sandbag is hot, stage swaps need less settle time. */
		private static const SETTLE_FRAMES_REUSE:int = 10;
		/** Wall-clock ms to wait for RM.load oncomplete (frame counts stall when Flash is blocked). */
		private static const LOAD_TIMEOUT_MS:int = 8000;
		/** Whole capture (load + settle + stuck match) — abort and continue. */
		private static const CAPTURE_TIMEOUT_MS:int = 40000;
		/** Queue waiting on GameController.isStarted with no active capture. */
		private static const MATCH_STUCK_MS:int = 15000;
		private static var s_settleBudget:int = SETTLE_FRAMES;
		private static const CHAR_ID:String = "sandbag";
		private static var s_host:*;
		private static var s_queue:Array;
		private static var s_busy:Boolean;
		private static var s_rootListening:Boolean;
		private static var s_cover:Sprite;
		private static var s_settleLeft:int;
		private static var s_loadWait:int;
		/** getTimer() when current RM.load started. */
		private static var s_busyAt:int;
		/** getTimer() when queue blocked on canStartMatch. */
		private static var s_idleWaitAt:int;
		private static var s_captureId:String;
		private static var s_captureOut:File;
		private static var s_bootWait:int;
		/** Sandbag stayed loaded after the last capture — next shot only queues the stage. */
		private static var s_sandbagHot:Boolean;
		/** Global mixer muted for the whole preview queue (restored on disarm). */
		private static var s_audioMuted:Boolean;
		/** Blank-frame retry counter for slow-initializing stages. */
		private static var s_blankRetries:int;

		public static function start(host:*):void
		{
			s_sandbagHot = false;
			queueFromList(host, null, "boot");
		}

		/** Soft extract: only the listed stage ids missing stagepreview.png. */
		public static function startExtract(host:*, ids:Array):void
		{
			s_sandbagHot = false;
			queueFromList(host, ids, "extract");
		}

		private static function sandbagLoaded():Boolean
		{
			var RM:*;
			var res:*;
			try
			{
				RM = EngineRefs.ResourceManager;
				res = RM.getResourceByID(CHAR_ID, true);
				return Boolean(res && res.Loaded);
			}
			catch (e0:*)
			{
			};
			return false;
		}

		private static function queueFromList(host:*, onlyIds:Array, via:String):void
		{
			var list:Array;
			var i:int;
			var entry:Object;
			var preview:File;
			var id:String;
			var allow:Object;
			if (s_busy)
			{
				return;
			};
			s_host = host;
			s_queue = [];
			// Soft extract already waited through boot — keep a few frames only.
			s_bootWait = via == "extract" ? 3 : 60;
			allow = null;
			if (onlyIds && onlyIds.length > 0)
			{
				allow = {};
				i = 0;
				while (i < onlyIds.length)
				{
					id = String(onlyIds[i] || "");
					i++;
					if (id)
					{
						allow[id] = true;
						allow[id.toLowerCase()] = true;
					};
				};
			}
			else if (onlyIds)
			{
				// Explicit empty extract list — nothing to capture.
				capLog("queue n=0 via=" + via);
				if (via == "extract")
				{
					ExpansionSoftExtract.noteStagesDone();
				};
				return;
			};
			try
			{
				list = ExpansionStageResources.getStageExpansions();
			}
			catch (listErr:*)
			{
				list = null;
			};
			if (!list || list.length < 1)
			{
				capLog("queue n=0 via=" + via);
				if (via == "extract")
				{
					ExpansionSoftExtract.noteStagesDone();
				};
				return;
			};
			i = 0;
			while (i < list.length)
			{
				entry = list[i];
				i++;
				if (!entry || !entry.id)
				{
					continue;
				};
				id = String(entry.id);
				if (allow && !extractAllowMatch(allow, entry))
				{
					continue;
				};
				preview = entry.preview as File;
				// Manager stall / capture-timeout wrote this — do not re-hang.
				if (stageSkipFile(id))
				{
					capLog("skip id=" + id + " reason=skip-file");
					continue;
				};
				// Boot: skip when PNG already exists. Soft extract: still queue and overwrite
				// on success — do not delete first (abort would leave SSS blank + via=boot).
				if (via != "extract" && preview && preview.exists)
				{
					continue;
				};
				s_queue.push(id);
			};
			capLog("queue n=" + s_queue.length + (via ? " via=" + via : ""));
			if (via == "extract")
			{
				try
				{
					ExpansionSoftExtract.noteStageQueue(s_queue.length);
				}
				catch (qProgErr:*)
				{
				};
			};
			if (s_queue.length < 1)
			{
				if (via == "extract")
				{
					ExpansionSoftExtract.noteStagesDone();
				};
				return;
			};
			muteAudioSession(true);
			armPump();
		}

		private static function armPump():void
		{
			var root:*;
			if (s_rootListening)
			{
				return;
			};
			root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			if (!root)
			{
				return;
			};
			root.addEventListener(Event.ENTER_FRAME, onPump, false, 0, true);
			s_rootListening = true;
		}

		private static function disarmPump():void
		{
			var root:*;
			if (!s_rootListening)
			{
				return;
			};
			root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			if (root)
			{
				root.removeEventListener(Event.ENTER_FRAME, onPump);
			};
			s_rootListening = false;
			muteAudioSession(false);
		}

		private static function onPump(e:Event):void
		{
			muteSounds();
			// Whole-capture wall — covers settle and hung matches when frames still run.
			if ((s_busy || s_settleLeft > 0) && s_busyAt > 0
				&& (getTimer() - s_busyAt) >= CAPTURE_TIMEOUT_MS)
			{
				abortBusyCapture("capture-timeout");
				return;
			};
			if (s_settleLeft > 0)
			{
				// Mid-settle: park once fighters exist, keep ghosting HUD/alpha.
				if (s_settleLeft == Math.max(1, s_settleBudget - 6))
				{
					parkFightersOnCam();
					ensureCamBgs(s_captureId);
				};
				scrubMatchVisuals();
				s_settleLeft--;
				if (s_settleLeft == 0)
				{
					finishMatchShot();
				};
				return;
			};
			if (s_busy)
			{
				// Waiting for RM.load — SoftFail/drop of the stage id never fires oncomplete.
				if (s_settleLeft <= 0)
				{
					s_loadWait++;
					if (captureResourceDead(s_captureId))
					{
						abortBusyCapture("soft-fail");
						return;
					};
					if ((getTimer() - s_busyAt) >= LOAD_TIMEOUT_MS)
					{
						abortBusyCapture("load-timeout");
					};
				};
				return;
			};
			if (!s_queue || s_queue.length < 1)
			{
				removeCover();
				disarmPump();
				if (ExpansionSoftExtract.active)
				{
					ExpansionSoftExtract.noteStagesDone();
				};
				return;
			};
			if (s_bootWait > 0)
			{
				s_bootWait--;
				return;
			};
			if (!canStartMatch())
			{
				if (s_idleWaitAt <= 0)
				{
					s_idleWaitAt = getTimer();
				}
				else if ((getTimer() - s_idleWaitAt) >= MATCH_STUCK_MS)
				{
					capLog("fail id=" + (s_captureId || "?") + " reason=match-stuck");
					try
					{
						teardownMatch(false);
					}
					catch (stuckTd:*)
					{
					};
					s_idleWaitAt = 0;
					s_bootWait = 12;
				};
				return;
			};
			s_idleWaitAt = 0;
			captureOne(String(s_queue.shift()));
		}

		private static function canStartMatch():Boolean
		{
			var GC:*;
			try
			{
				GC = EngineRefs.GameController;
			}
			catch (e0:*)
			{
				return false;
			};
			if (!GC)
			{
				return false;
			};
			try
			{
				if (GC["isStarted"])
				{
					return false;
				};
			}
			catch (e1:*)
			{
				return false;
			};
			return EngineRefs.Main && EngineRefs.Main["Root"];
		}

		private static function captureOne(id:String):void
		{
			var folder:File;
			var out:File;
			var GameCls:Class;
			var ModeCls:Class;
			var GC:Class;
			var RM:Class;
			var MainCls:Class;
			var UtilsCls:Class;
			var game:*;
			var playerSettings:*;
			var i:int;
			if (!id)
			{
				return;
			};
			s_blankRetries = 0;
			folder = stageFolder(id);
			if (!folder)
			{
				capLog("skip id=" + id + " reason=no-folder");
				return;
			};
			out = ExpansionCssSidecars.writableFile(folder.resolvePath("stagepreview.png"));
			if (out && out.exists && !ExpansionSoftExtract.active)
			{
				ExpansionStageResources.setStagePreviewFile(id, out);
				capLog("skip id=" + id + " reason=preview-exists");
				return;
			};
			if (out && out.exists && ExpansionSoftExtract.active)
			{
				capLog("recapture id=" + id + " via=extract");
			};
			s_busy = true;
			s_loadWait = 0;
			s_busyAt = getTimer();
			s_captureId = id;
			s_captureOut = out;
			try
			{
				if (ExpansionSoftExtract.active)
				{
					ExpansionSoftExtract.noteStageItem(id);
				};
			}
			catch (stageProgErr:*)
			{
			};
			try
			{
				GameCls = EngineRefs.cls("com.mcleodgaming.ssf2.controllers.Game") as Class;
				ModeCls = EngineRefs.cls("com.mcleodgaming.ssf2.enums.Mode") as Class;
				GC = EngineRefs.GameController as Class;
				RM = EngineRefs.ResourceManager as Class;
				MainCls = EngineRefs.Main as Class;
				UtilsCls = EngineRefs.cls("com.mcleodgaming.ssf2.util.Utils") as Class;
			}
			catch (clsErr:*)
			{
				s_busy = false;
				capLog("fail id=" + id + " reason=classes");
				return;
			};
			if (!GameCls || !ModeCls || !GC || !RM || !MainCls)
			{
				s_busy = false;
				capLog("fail id=" + id + " reason=classes");
				return;
			};
			ensureCover();
			try
			{
				// Preview capture must not queue stage BGM — bad PassKeys hang RM.load.
				try
				{
					RM["DISABLE_MUSIC_AUTO_LOAD"] = true;
				}
				catch (musOff:*)
				{
				};
				game = new GameCls(4, ModeCls["VS"]);
				game["LevelData"]["stage"] = id;
				try
				{
					game["LevelData"]["randSeed"] = 1;
					if (UtilsCls && UtilsCls["setRandSeed"] is Function)
					{
						UtilsCls["setRandSeed"](1);
					};
					game["LevelData"]["time"] = 2;
					game["LevelData"]["usingTime"] = true;
					game["LevelData"]["usingLives"] = false;
					game["LevelData"]["showEntrances"] = false;
					game["LevelData"]["showCountdown"] = false;
					game["LevelData"]["musicOverride"] = "";
					game["LevelData"]["music"] = [];
				}
				catch (ldErr:*)
				{
				};
				playerSettings = game["PlayerSettings"];
				i = 0;
				while (i < 4 && i < playerSettings["length"])
				{
					playerSettings[i]["exist"] = true;
					playerSettings[i]["character"] = CHAR_ID;
					playerSettings[i]["human"] = false;
					playerSettings[i]["level"] = 1;
					i++;
				};
				try
				{
					if (MainCls["prepRandomCharacters"] is Function)
					{
						MainCls["prepRandomCharacters"](playerSettings["length"]);
					};
				}
				catch (prepErr:*)
				{
				};
				GC["isStarted"] = true;
				if (!(s_sandbagHot && sandbagLoaded()))
				{
					i = 0;
					while (i < playerSettings["length"])
					{
						if (playerSettings[i]["exist"])
						{
							RM["queuePlayerCharacterResource"](playerSettings[i], i);
						};
						i++;
					};
					s_sandbagHot = false;
				}
				else
				{
					capLog("sandbag hot id=" + id);
				};
				RM["queueResources"]([id]);
				RM["load"]({"oncomplete": function (e:* = null):void
				{
					onMatchLoaded(GC, RM, game, id, out);
				}});
			}
			catch (setupErr:*)
			{
				try { GC["isStarted"] = false; } catch (e2:*) {}
				s_busy = false;
				capLog("fail id=" + id + " reason=setup err=" + setupErr);
			};
		}

		private static function onMatchLoaded(GC:Class, RM:Class, game:*, id:String, out:File):void
		{
			var MC:Class;
			// Timed out while loading — ignore late callback.
			if (!s_busy || s_captureId != id)
			{
				return;
			};
			s_loadWait = 0;
			try
			{
				MC = EngineRefs.MenuController as Class;
				if (MC && MC["disposeAllMenus"] is Function)
				{
					MC["disposeAllMenus"]();
				};
			}
			catch (menuErr:*)
			{
			};
			try
			{
				GC["startMatch"](game);
			}
			catch (startErr:*)
			{
				teardownMatch(false);
				s_busy = false;
				s_captureId = null;
				s_captureOut = null;
				capLog("fail id=" + id + " reason=start err=" + startErr);
				return;
			};
			scrubMatchVisuals();
			muteSounds();
			ensureRootVisible();
			s_settleBudget = s_sandbagHot ? SETTLE_FRAMES_REUSE : SETTLE_FRAMES;
			s_settleLeft = s_settleBudget;
			capLog("settle id=" + id + " frames=" + s_settleBudget + " hot=" + (s_sandbagHot ? 1 : 0));
		}

		/** Stage SoftFailed/dropped while s_busy — RM.load oncomplete will never run. */
		private static function captureResourceDead(id:String):Boolean
		{
			var RM:*;
			var res:*;
			if (!id)
			{
				return false;
			};
			try
			{
				RM = EngineRefs.ResourceManager;
				res = RM.getResourceByID(id, false);
				if (!res)
				{
					return true;
				};
				if (res.SoftFailed)
				{
					return true;
				};
				// Dropped from the pool after SoftFail unload.
				if (!res.Loaded && s_loadWait > 30 && !(res.Loading))
				{
					return true;
				};
			}
			catch (e0:*)
			{
			};
			return false;
		}

		/** Drop a hung capture so the queue can continue (soft extract + boot). */
		private static function abortBusyCapture(reason:String):void
		{
			var id:String;
			id = s_captureId || "?";
			capLog("fail id=" + id + " reason=" + reason);
			try
			{
				teardownMatch(false);
			}
			catch (tdErr:*)
			{
			};
			try
			{
				resetRmLoad(id);
			}
			catch (rmErr:*)
			{
				capLog("abort rm-reset err=" + rmErr);
			};
			try
			{
				if (id && id != "?")
				{
					unloadIds([id]);
				};
			}
			catch (ulErr:*)
			{
			};
			// Soft extract: mark so manager incomplete retry / next boot do not re-hang.
			if ((reason == "capture-timeout" || reason == "load-timeout" || reason == "soft-fail")
				&& ExpansionSoftExtract.active && id && id != "?")
			{
				writeStageSkip(id);
			};
			s_busy = false;
			s_settleLeft = 0;
			s_loadWait = 0;
			s_idleWaitAt = 0;
			s_captureId = null;
			s_captureOut = null;
			s_sandbagHot = sandbagLoaded();
			// Let GC / RM settle before the next queue entry (avoids cascade timeouts).
			s_bootWait = 12;
			capLog("abort resume id=" + id + " reason=" + reason + " bootWait=12");
		}

		private static function stageSkipFile(id:String):Boolean
		{
			var folder:File;
			var skip:File;
			folder = stageFolder(id);
			if (!folder)
			{
				return false;
			};
			try
			{
				skip = ExpansionCssSidecars.writableFile(folder.resolvePath("stagepreview.skip"));
				return Boolean(skip && skip.exists);
			}
			catch (e0:*)
			{
			};
			return false;
		}

		private static function writeStageSkip(id:String):void
		{
			var folder:File;
			var skip:File;
			var stream:FileStream;
			folder = stageFolder(id);
			if (!folder)
			{
				return;
			};
			try
			{
				skip = ExpansionCssSidecars.writableFile(folder.resolvePath("stagepreview.skip"));
				if (!skip)
				{
					return;
				};
				stream = new FileStream();
				stream.open(skip, FileMode.WRITE);
				stream.writeUTFBytes("capture-timeout\n");
				stream.close();
				capLog("skip id=" + id + " reason=capture-timeout");
			}
			catch (e0:*)
			{
				capLog("skip id=" + id + " err=" + e0);
			};
		}

		/**
		 * After load-timeout, RM.queue still holds the hung Resource and
		 * _isFinishedInterval never fires oncomplete — every later capture
		 * times out too. Flush the queue and clear the poll interval.
		 */
		private static function resetRmLoad(stageId:String):void
		{
			var RM:*;
			var res:*;
			var iv:*;
			try
			{
				RM = EngineRefs.ResourceManager;
			}
			catch (e0:*)
			{
				return;
			};
			if (!RM)
			{
				return;
			};
			try
			{
				iv = RM["_isFinishedInterval"];
				if (iv)
				{
					flash.utils.clearInterval(uint(iv));
					RM["_isFinishedInterval"] = 0;
				};
			}
			catch (ivErr:*)
			{
			};
			try
			{
				RM["_loadOptions"] = {};
				RM["_loadIndex"] = 0;
			}
			catch (optErr:*)
			{
			};
			if (stageId && stageId != "?")
			{
				res = null;
				try
				{
					res = RM.getResourceByID(stageId, true);
				}
				catch (g1:*)
				{
				};
				if (!res)
				{
					try
					{
						res = RM.getResourceByID(stageId, false);
					}
					catch (g2:*)
					{
					};
				};
				if (res)
				{
					try
					{
						res.SoftFail = true;
					}
					catch (sfErr:*)
					{
					};
					try
					{
						if (res.unload is Function)
						{
							res.unload(true);
						};
					}
					catch (uErr:*)
					{
					};
				};
			};
			try
			{
				if (RM.flushLoadQueue is Function)
				{
					RM.flushLoadQueue();
				};
			}
			catch (fqErr:*)
			{
			};
			capLog("abort rm-flush id=" + (stageId || "?"));
		}

		private static function finishMatchShot():void
		{
			var id:String;
			var out:File;
			var bd:BitmapData;
			var ok:Boolean;
			var hudClip:DisplayObject;
			var hudParent:Sprite;
			var hudIndex:int;
			var bgN:int;
			id = s_captureId;
			out = s_captureOut;
			parkFightersOnCam();
			bgN = ensureCamBgs(id);
			scrubMatchVisuals();
			ensureRootVisible();
			hudClip = hudContainerClip();
			hudParent = null;
			hudIndex = -1;
			if (hudClip && hudClip.parent)
			{
				hudParent = hudClip.parent as Sprite;
				try
				{
					hudIndex = hudClip.parent.getChildIndex(hudClip);
					hudClip.parent.removeChild(hudClip);
				}
				catch (detachErr:*)
				{
					hudParent = null;
				};
			};
			if (s_cover)
			{
				s_cover.visible = false;
			};
			try
			{
				ExpansionSoftExtract.hideForCapture();
			}
			catch (hideHudErr:*)
			{
			};
			bd = rasterRoot();
			try
			{
				ExpansionSoftExtract.showAfterCapture();
			}
			catch (showHudErr:*)
			{
			};
			if (s_cover)
			{
				s_cover.visible = true;
			};
			if (hudClip && hudParent)
			{
				try
				{
					if (hudIndex >= 0 && hudIndex <= hudParent.numChildren)
					{
						hudParent.addChildAt(hudClip, hudIndex);
					}
					else
					{
						hudParent.addChild(hudClip);
					};
				}
				catch (reattachErr:*)
				{
				};
			};
			if (bd && isBlankFrame(bd))
			{
				try { bd.dispose(); } catch (dBlank:*) {}
				if (s_blankRetries < 2)
				{
					s_blankRetries++;
					s_settleLeft = SETTLE_FRAMES;
					capLog("blank-retry id=" + id + " try=" + s_blankRetries);
					return;
				};
				capLog("blank-skip id=" + id + " retries=" + s_blankRetries);
				bd = null;
			};
			ok = bd ? writePng(out, bd) : false;
			if (bd)
			{
				try { bd.dispose(); } catch (d0:*) {}
			};
			var more:Boolean = Boolean(s_queue && s_queue.length > 0);
			teardownMatch(!more);
			if (more)
			{
				// Keep sandbag in memory; only drop the stage just shot.
				unloadIds([id]);
				s_sandbagHot = sandbagLoaded();
			}
			else
			{
				unloadIds([id, CHAR_ID]);
				s_sandbagHot = false;
			};
			s_busy = false;
			s_captureId = null;
			s_captureOut = null;
			if (!ok)
			{
				capLog("fail id=" + id + " reason=write");
				return;
			};
			ExpansionStageResources.setStagePreviewFile(id, out);
			capLog(
				"capture id=" + id
				+ " via=match park=1 bg=" + bgN
				+ " w=" + OUT_W + " h=" + OUT_H
				+ " reuse=" + (more && s_sandbagHot ? 1 : 0));
		}

		/** Put sandbags on the cam rect so Vcam frames the stage (not off-map 0,0). */
		private static function parkFightersOnCam():void
		{
			var sd:*;
			var stageMc:MovieClip;
			var terrain:MovieClip;
			var cam:DisplayObject;
			var bounds:Rectangle;
			var i:int;
			var player:*;
			var cx:Number;
			var cy:Number;
			var spread:Number;
			var vcam:*;
			sd = stageData();
			if (!sd)
			{
				return;
			};
			try
			{
				stageMc = sd["StageParentRef"] as MovieClip;
			}
			catch (e0:*)
			{
				stageMc = null;
			};
			if (!stageMc)
			{
				return;
			};
			try
			{
				terrain = stageMc["terrain"] as MovieClip;
			}
			catch (e1:*)
			{
				terrain = null;
			};
			cam = null;
			try
			{
				if (terrain)
				{
					cam = terrain["camBoundary"] as DisplayObject;
				};
				if (!cam)
				{
					cam = stageMc["camBoundary"] as DisplayObject;
				};
			}
			catch (e2:*)
			{
			};
			if (!cam || !terrain)
			{
				capLog("park miss cam=" + (cam ? 1 : 0) + " terrain=" + (terrain ? 1 : 0));
				return;
			};
			try
			{
				bounds = cam.getBounds(terrain);
			}
			catch (e3:*)
			{
				return;
			};
			if (!bounds || bounds.width < 2 || bounds.height < 2)
			{
				return;
			};
			cx = bounds.x + bounds.width * 0.5;
			cy = bounds.y + bounds.height * 0.62;
			spread = bounds.width * 0.12;
			i = 1;
			while (i <= 4)
			{
				try
				{
					player = sd["getPlayerByID"](i);
					if (!player)
					{
						i++;
						continue;
					};
					player["X"] = cx + (i - 2.5) * spread;
					player["Y"] = cy;
					try
					{
						if (player["forceOnGround"] is Function)
						{
							player["forceOnGround"]();
						};
					}
					catch (fgErr:*)
					{
					};
					try
					{
						if (player["setVisibility"] is Function)
						{
							player["setVisibility"](true);
						};
					}
					catch (visErr:*)
					{
					};
				}
				catch (pErr:*)
				{
				};
				i++;
			};
			try
			{
				vcam = matchCam();
				if (vcam)
				{
					if (vcam["removeAllZoomFocus"] is Function)
					{
						vcam["removeAllZoomFocus"]();
					};
					if (vcam["maxZoomOut"] is Function)
					{
						vcam["maxZoomOut"]();
					};
					if (vcam["forceTarget"] is Function)
					{
						vcam["forceTarget"]();
					};
				};
			}
			catch (camErr:*)
			{
			};
			capLog("park cam=1 x=" + int(cx) + " y=" + int(cy));
		}

		/** Show engine BGs; for 0.9b also place domain clips (getLibraryMC often blank). */
		private static function ensureCamBgs(stageId:String):int
		{
			var cam:*;
			var list:*;
			var i:int;
			var bg:*;
			var spr:DisplayObject;
			var injected:int;
			cam = matchCam();
			if (!cam)
			{
				return 0;
			};
			try
			{
				if (cam["showBGs"] is Function)
				{
					cam["showBGs"]();
				};
			}
			catch (e0:*)
			{
			};
			try
			{
				if (cam["playBG"] is Function)
				{
					cam["playBG"]();
				};
			}
			catch (e1:*)
			{
			};
			try
			{
				if (cam["fixBG"] is Function)
				{
					cam["fixBG"]();
				};
			}
			catch (e2:*)
			{
			};
			try
			{
				list = cam["BGs"];
				if (list)
				{
					i = 0;
					while (i < int(list["length"]))
					{
						bg = list[i];
						i++;
						try
						{
							spr = bg && bg["sprite"] ? bg["sprite"] as DisplayObject : null;
							if (spr)
							{
								spr.visible = true;
								spr.alpha = 1;
							};
						}
						catch (bgErr:*)
						{
						};
					};
				};
			}
			catch (e3:*)
			{
			};
			injected = injectStageBgClips(stageId, cam);
			return injected > 0 ? injected : countCamBgs();
		}

		/**
		 * Parent 0.9b domain clips on GameController.background and play timelines.
		 */
		private static function injectStageBgClips(stageId:String, cam:*):int
		{
			var RM:*;
			var MH:*;
			var GC:*;
			var MainCls:*;
			var Utils:*;
			var res:*;
			var clips:*;
			var parent:MovieClip;
			var i:int;
			var clip:MovieClip;
			var n:int;
			var w:Number;
			var h:Number;
			var ch:DisplayObject;
			if (!stageId)
			{
				return 0;
			};
			try
			{
				RM = EngineRefs.ResourceManager;
				MH = EngineRefs.ModHost;
				GC = EngineRefs.GameController;
				MainCls = EngineRefs.Main;
				Utils = EngineRefs.cls("com.mcleodgaming.ssf2.util.Utils");
				res = RM.getResourceByID(stageId, true);
			}
			catch (e0:*)
			{
				return 0;
			};
			if (!MH || !(MH.door is Function) || !res || !res.MC)
			{
				return 0;
			};
			clips = MH.door("v09b.backgroundClips", [res.MC], null);
			if (!(clips is Array) || (clips as Array).length < 1)
			{
				return 0;
			};
			parent = null;
			try
			{
				parent = GC && GC["background"] ? GC["background"] as MovieClip : null;
			}
			catch (e1:*)
			{
				parent = null;
			};
			if (!parent)
			{
				try
				{
					parent = MainCls && MainCls["Root"] ? MainCls["Root"] as MovieClip : null;
				}
				catch (e2:*)
				{
					parent = null;
				};
			};
			if (!parent)
			{
				return 0;
			};
			try
			{
				i = parent.numChildren - 1;
				while (i >= 0)
				{
					ch = parent.getChildAt(i);
					if (ch && ch.name && String(ch.name).indexOf("sp_bg_") == 0)
					{
						parent.removeChildAt(i);
					};
					i--;
				};
			}
			catch (clrErr:*)
			{
			};
			w = MainCls ? Number(MainCls["Width"]) || 853 : 853;
			h = MainCls ? Number(MainCls["Height"]) || 480 : 480;
			n = 0;
			i = 0;
			while (i < (clips as Array).length)
			{
				clip = clips[i] as MovieClip;
				i++;
				if (!clip)
				{
					continue;
				};
				try
				{
					clip.name = "sp_bg_" + n;
					clip.x = w * 0.5;
					clip.y = h * 0.5;
					clip.visible = true;
					clip.alpha = 1;
					clip.mouseEnabled = false;
					clip.mouseChildren = false;
					parent.addChild(clip);
					if (Utils && Utils["recursiveMovieClipPlay"] is Function)
					{
						Utils["recursiveMovieClipPlay"](clip, true, true);
					};
					n++;
				}
				catch (placeErr:*)
				{
				};
			};
			if (n > 0)
			{
				capLog("inject bgclips n=" + n + " via=gc.background");
			};
			return n;
		}

		/**
		 * HudMenu is not a DisplayObject — only its Container sits on Main.Root.
		 * Fighters stay on-stage at alpha 0 so Vcam still frames spawns and camera BGs.
		 */
		private static function scrubMatchVisuals():void
		{
			var sd:*;
			var hud:*;
			var clip:DisplayObject;
			var timer:*;
			var timeMc:DisplayObject;
			var fg:DisplayObject;
			sd = stageData();
			if (!sd)
			{
				return;
			};
			clip = hudContainerClip();
			if (clip)
			{
				clip.visible = false;
				clip.alpha = 0;
			};
			try
			{
				hud = sd["HudRef"];
				if (hud && hud["toggleMainDisplay"] is Function)
				{
					hud["toggleMainDisplay"](false);
				};
				if (hud && hud["SubMenu"])
				{
					hud["SubMenu"].visible = false;
					hud["SubMenu"].alpha = 0;
				};
			}
			catch (hudErr:*)
			{
			};
			try
			{
				timer = sd["TimerRef"];
				timeMc = timer ? timer["TimeMC"] as DisplayObject : null;
				if (timeMc)
				{
					timeMc.visible = false;
					timeMc.alpha = 0;
				};
			}
			catch (tmErr:*)
			{
			};
			try
			{
				fg = sd["HudForegroundRef"] as DisplayObject;
				if (fg)
				{
					fg.visible = false;
				};
			}
			catch (fgErr:*)
			{
			};
			try
			{
				fg = sd["HudOverlayRef"] as DisplayObject;
				if (fg)
				{
					fg.visible = false;
				};
			}
			catch (ovErr:*)
			{
			};
			ghostFighters();
		}

		/** On-stage, alpha 0 — camera targets stay so BG layers keep framing. */
		private static function ghostFighters():void
		{
			var sd:*;
			var i:int;
			var player:*;
			var mc:MovieClip;
			sd = stageData();
			if (!sd || !(sd["getPlayerByID"] is Function))
			{
				return;
			};
			i = 1;
			while (i <= 4)
			{
				try
				{
					player = sd["getPlayerByID"](i);
					if (!player)
					{
						i++;
						continue;
					};
					try
					{
						if (player["setVisibility"] is Function)
						{
							player["setVisibility"](true);
						};
					}
					catch (visErr:*)
					{
					};
					mc = player["MC"] as MovieClip;
					if (mc)
					{
						mc.visible = true;
						mc.alpha = 0;
					};
					try
					{
						if (player["Shadow"])
						{
							player["Shadow"].alpha = 0;
						};
					}
					catch (shErr:*)
					{
					};
					try
					{
						if (player["PidHolder"])
						{
							player["PidHolder"].alpha = 0;
						};
					}
					catch (pidErr:*)
					{
					};
				}
				catch (pErr:*)
				{
				};
				i++;
			};
		}

		private static function ensureRootVisible():void
		{
			var MainCls:*;
			var root:*;
			try
			{
				MainCls = EngineRefs.Main;
				root = MainCls ? MainCls["Root"] : null;
				if (root)
				{
					root.visible = true;
				};
			}
			catch (e0:*)
			{
			};
		}

		private static function countCamBgs():int
		{
			var cam:*;
			var list:*;
			cam = matchCam();
			if (!cam)
			{
				return 0;
			};
			try
			{
				list = cam["BGs"];
				if (list && list["length"] != null)
				{
					return int(list["length"]);
				};
			}
			catch (e0:*)
			{
			};
			return 0;
		}

		private static function matchCam():*
		{
			var sd:*;
			sd = stageData();
			if (!sd)
			{
				return null;
			};
			try
			{
				if (sd["CamRef"])
				{
					return sd["CamRef"];
				};
			}
			catch (e1:*)
			{
			};
			try
			{
				if (sd["CAM"])
				{
					return sd["CAM"];
				};
			}
			catch (e2:*)
			{
			};
			return null;
		}

		private static function hudContainerClip():DisplayObject
		{
			var sd:*;
			var hud:*;
			sd = stageData();
			if (!sd)
			{
				return null;
			};
			try
			{
				hud = sd["HudRef"];
				if (hud && hud["Container"])
				{
					return hud["Container"] as DisplayObject;
				};
			}
			catch (e0:*)
			{
			};
			return null;
		}

		private static function stageData():*
		{
			var GC:*;
			try
			{
				GC = EngineRefs.GameController;
				return GC ? GC["stageData"] : null;
			}
			catch (e0:*)
			{
			};
			return null;
		}

		private static function rasterRoot():BitmapData
		{
			var MainCls:*;
			var root:*;
			var srcW:Number;
			var srcH:Number;
			var bd:BitmapData;
			var m:Matrix;
			MainCls = EngineRefs.Main;
			if (!MainCls)
			{
				return null;
			};
			root = MainCls["Root"];
			if (!root)
			{
				return null;
			};
			srcW = Number(MainCls["Width"]) || 853;
			srcH = Number(MainCls["Height"]) || 480;
			if (srcW < 2 || srcH < 2)
			{
				return null;
			};
			bd = new BitmapData(OUT_W, OUT_H, false, 0);
			m = new Matrix();
			m.scale(OUT_W / srcW, OUT_H / srcH);
			try
			{
				bd.draw(root, m, null, null, new Rectangle(0, 0, OUT_W, OUT_H), true);
			}
			catch (drawErr:*)
			{
				try { bd.dispose(); } catch (d1:*) {}
				return null;
			};
			return bd;
		}

		private static function teardownMatch(goTitle:Boolean):void
		{
			var GC:Class;
			var MC:Class;
			try
			{
				GC = EngineRefs.GameController as Class;
				MC = EngineRefs.MenuController as Class;
			}
			catch (e0:*)
			{
				return;
			};
			muteSounds();
			if (GC)
			{
				try
				{
					if (GC["stageData"] && GC["stageData"]["CamRef"]
						&& GC["stageData"]["CamRef"]["removeAllZoomFocus"])
					{
						GC["stageData"]["CamRef"]["removeAllZoomFocus"]();
					};
				}
				catch (camErr:*)
				{
				};
				try
				{
					if (GC["stageData"] && GC["stageData"]["deactivateCharacters"])
					{
						GC["stageData"]["deactivateCharacters"]();
					};
				}
				catch (deErr:*)
				{
				};
				try
				{
					GC["matchStarted"] = true;
					if (GC["endMatch"] is Function)
					{
						GC["endMatch"]();
					};
				}
				catch (emErr:*)
				{
					capLog("endMatch err=" + emErr);
				};
				try
				{
					if (GC["destroyStageData"] is Function)
					{
						GC["destroyStageData"]();
					};
				}
				catch (dsErr:*)
				{
				};
				try
				{
					GC["isStarted"] = false;
					GC["matchStarted"] = false;
					GC["currentGame"] = null;
				}
				catch (stErr:*)
				{
				};
			};
			if (MC)
			{
				try
				{
					if (MC["matchResultsMenu"])
					{
						MC["matchResultsMenu"]["removeSelf"]();
						MC["matchResultsMenu"] = null;
					};
				}
				catch (mrErr:*)
				{
				};
				try
				{
					if (MC["removeAllMenus"] is Function)
					{
						MC["removeAllMenus"]();
					};
				}
				catch (rmErr:*)
				{
				};
			};
			if (goTitle)
			{
				tryShowTitle();
			};
		}

		private static function tryShowTitle():void
		{
			var MC:Class;
			removeCover();
			try
			{
				MC = EngineRefs.MenuController as Class;
				if (MC && MC["titleMenu"] && MC["titleMenu"]["show"])
				{
					MC["titleMenu"]["show"]();
				};
			}
			catch (e0:*)
			{
			};
		}

		private static function unloadIds(ids:Array):void
		{
			var RM:*;
			var i:int;
			var id:String;
			var res:*;
			try
			{
				RM = EngineRefs.ResourceManager;
			}
			catch (e0:*)
			{
				return;
			};
			if (!RM || !ids)
			{
				return;
			};
			i = 0;
			while (i < ids.length)
			{
				id = String(ids[i]);
				i++;
				if (!id)
				{
					continue;
				};
				res = null;
				try
				{
					res = RM.getResourceByID(id, true);
				}
				catch (gErr:*)
				{
				};
				if (!res)
				{
					continue;
				};
				try
				{
					if (RM.unloadResource is Function)
					{
						RM.unloadResource(res);
					};
				}
				catch (urErr:*)
				{
				};
				try
				{
					if (res.Loaded && res.unload is Function)
					{
						res.unload();
					};
				}
				catch (uErr:*)
				{
				};
				capLog("unload id=" + id);
			};
		}

		/** Master mute for the whole stage-preview queue; restores volume when false. */
		private static function muteAudioSession(on:Boolean):void
		{
			try
			{
				if (on)
				{
					SoundMixer.soundTransform = new SoundTransform(0);
					s_audioMuted = true;
					muteSounds();
					capLog("audio mute=1");
				}
				else if (s_audioMuted)
				{
					SoundMixer.soundTransform = new SoundTransform(1);
					s_audioMuted = false;
					capLog("audio mute=0");
				};
			}
			catch (e0:*)
			{
			};
		}

		private static function muteSounds():void
		{
			var SQ:*;
			try
			{
				SoundMixer.stopAll();
				if (s_audioMuted)
				{
					SoundMixer.soundTransform = new SoundTransform(0);
				};
			}
			catch (mixErr:*)
			{
			};
			try
			{
				SQ = EngineRefs.SoundQueue;
				if (SQ && SQ.instance)
				{
					SQ.instance.stopMusic();
					if (SQ.instance.stopAllSounds is Function)
					{
						SQ.instance.stopAllSounds();
					};
				};
			}
			catch (e0:*)
			{
			};
		}

		private static function ensureCover():void
		{
			var MainCls:*;
			var root:*;
			var w:Number;
			var h:Number;
			MainCls = EngineRefs.Main;
			root = MainCls ? MainCls["Root"] : null;
			if (!root)
			{
				return;
			};
			w = Number(MainCls["Width"]) || 853;
			h = Number(MainCls["Height"]) || 480;
			if (!s_cover)
			{
				s_cover = new Sprite();
				s_cover.mouseEnabled = true;
				s_cover.mouseChildren = false;
				s_cover.graphics.beginFill(0, 1);
				s_cover.graphics.drawRect(0, 0, w, h);
				s_cover.graphics.endFill();
			};
			s_cover.visible = true;
			if (s_cover.parent != root)
			{
				root.addChild(s_cover);
			}
			else
			{
				root.setChildIndex(s_cover, root.numChildren - 1);
			};
		}

		private static function removeCover():void
		{
			if (!s_cover)
			{
				return;
			};
			try
			{
				if (s_cover.parent)
				{
					s_cover.parent.removeChild(s_cover);
				};
			}
			catch (e0:*)
			{
			};
			s_cover = null;
		}

		private static function isBlankFrame(bd:BitmapData):Boolean
		{
			var w:int;
			var h:int;
			var minR:int = 255;
			var maxR:int = 0;
			var minG:int = 255;
			var maxG:int = 0;
			var minB:int = 255;
			var maxB:int = 0;
			var gx:int;
			var gy:int;
			var px:int;
			var py:int;
			var c:uint;
			var r:int;
			var g:int;
			var b:int;
			if (!bd || bd.width < 4 || bd.height < 4)
			{
				return true;
			};
			w = bd.width;
			h = bd.height;
			gy = 1;
			while (gy <= 5)
			{
				py = int((h * gy) / 6);
				gx = 1;
				while (gx <= 7)
				{
					px = int((w * gx) / 8);
					c = bd.getPixel(px, py);
					r = (c >> 16) & 0xFF;
					g = (c >> 8) & 0xFF;
					b = c & 0xFF;
					if (r < minR) minR = r;
					if (r > maxR) maxR = r;
					if (g < minG) minG = g;
					if (g > maxG) maxG = g;
					if (b < minB) minB = b;
					if (b > maxB) maxB = b;
					gx++;
				};
				gy++;
			};
			return (maxR - minR) < 8 && (maxG - minG) < 8 && (maxB - minB) < 8;
		}

		private static function writePng(file:File, bd:BitmapData):Boolean
		{
			var bytes:ByteArray;
			var stream:FileStream;
			var enc:Class;
			if (!file || !bd)
			{
				return false;
			};
			try
			{
				enc = EngineRefs.cls("com.adobe.images.PNGEncoder") as Class;
				if (!enc)
				{
					return false;
				};
				bytes = enc["encode"](bd) as ByteArray;
				if (!bytes)
				{
					return false;
				};
				if (file.parent && !file.parent.exists)
				{
					file.parent.createDirectory();
				};
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeBytes(bytes);
				stream.close();
				return true;
			}
			catch (err:*)
			{
				capLog("write err=" + err);
			};
			return false;
		}

		/**
		 * Soft extract job lists folder leaf and/or info id. Discovery id may differ
		 * when another claim forced a bump — still match the expansions/stages/<folder>/ path.
		 */
		private static function extractAllowMatch(allow:Object, entry:Object):Boolean
		{
			var id:String;
			var filePath:String;
			var parts:Array;
			var folder:String;
			if (!allow || !entry)
			{
				return !allow;
			};
			id = String(entry.id || "");
			if (id && (allow[id] || allow[id.toLowerCase()]))
			{
				return true;
			};
			filePath = entry.file ? String(entry.file) : "";
			parts = filePath.split("/");
			if (parts.length >= 3)
			{
				folder = String(parts[2] || "");
				if (folder && (allow[folder] || allow[folder.toLowerCase()]))
				{
					return true;
				};
			};
			return false;
		}

		private static function stageFolder(id:String):File
		{
			var entry:Object;
			var preview:File;
			var filePath:String;
			var parts:Array;
			try
			{
				entry = ExpansionStageResources.stageEntry(id);
			}
			catch (e0:*)
			{
				entry = null;
			};
			if (entry)
			{
				preview = entry.preview as File;
				if (preview && preview.parent)
				{
					return preview.parent;
				};
				filePath = entry.file ? String(entry.file) : null;
				if (filePath)
				{
					parts = filePath.split("/");
					if (parts.length >= 3)
					{
						return File.applicationDirectory.resolvePath(
							parts[0] + "/" + parts[1] + "/" + parts[2]);
					};
				};
			};
			return null;
		}

		private static function capLog(msg:String):void
		{
			EngineRefs.gameLog("[stage_preview] " + msg);
		}
	}
}
