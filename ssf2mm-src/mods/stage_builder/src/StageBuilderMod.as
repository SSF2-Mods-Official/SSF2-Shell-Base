package
{
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFormat;
	import ssf2mm.shared.EngineRefs;

	/**
	 * SSF2 3D & 2D Stage Builder — Options menu button right next to Mod Menu & My Jukebox!
	 */
	public class StageBuilderMod extends Sprite
	{
		private var m_host:* = null;
		private var m_optionsMenu:* = null;
		private var m_optionsBtn:Sprite = null;
		private var m_ui:StageBuilderUi = null;
		private var m_inTestMatch:Boolean = false;
		private var m_testSawStage:Boolean = false;
		private var m_lastStageId:String = "";
		private var m_pauseExitBtn:Sprite = null;
		private var m_pickingBgm:Boolean = false;
		private var m_prevStudioSong:String = "";
		private var m_pickingBg:Boolean = false;
		private var m_prevBgFlag:String = "";
		private var m_autoStockBgApplied:Boolean = false;
		private var m_savedBgBeforeMatch:String = "";
		private var m_targetAssetPreloaded:Boolean = false;

		public function StageBuilderMod()
		{
			super();
		}

		public function onBoot(host:*) : void
		{
			m_host = host;
			if (!m_host) return;
			m_host.addHook("RESOURCE_POOL_READY", onResourcePoolReady);
			m_host.addHook("MENU_SHOW", onMenuShow);
			m_host.addHook("MENU_HIDE", onMenuHide);
			m_host.addHook("STAGE_SELECT", onStageSelectDuringPick);
			m_host.addHook("QUEUE_MATCH_RESOURCES", onQueueMatchResources);
			m_host.addHook("MATCH_PAUSE", onMatchPause);
			m_host.addHook("MATCH_RESUME", onMatchResume);
			m_host.addHook("MATCH_END", onMatchEnd);
			EngineRefs.gameLog("[StageBuilder] booted");
			syncTargetTestStages();
		}

		private function onResourcePoolReady(ctx:Object = null) : void
		{
			syncTargetTestStages();
		}

		public function syncTargetTestStages() : void
		{
			try
			{
				var RM:* = EngineRefs.ResourceManager;
				var ResCls:Class = EngineRefs.ssf2("util.Resource") as Class;
				if (!RM) return;
				var tm:* = RM["getResourceByID"]("targets_mode");
				var list:Array = (tm && tm["getProp"] is Function) ? (tm["getProp"]("targetStageList") as Array) : null;
				var saved:Array = StageBuilderExporter.listSavedStages();
				for (var i:int = 0; i < saved.length; i++)
				{
					var item:Object = saved[i];
					var doc:Object = item ? item.doc : null;
					if (!doc) continue;
					var sid:String = String(item.id);
					var relSwf:String = "expansions/stages/" + sid + "/" + sid + ".swf";
					if (ResCls && !RM["getResourceByID"](sid))
					{
						var res:* = new ResCls(sid, relSwf, relSwf, "", ResCls["STAGE_EXPANSION"]);
						res["SoftFail"] = true;
						res["UrlOverride"] = relSwf;
						RM["addResource"](res);
						if (RM["manifestJSONData"])
						{
							if (!RM["manifestJSONData"]["stage"]) RM["manifestJSONData"]["stage"] = {};
							RM["manifestJSONData"]["stage"][sid] = { "id": sid, "name": String(doc.name || sid), "file": relSwf, "file_pub": relSwf };
						}
					}
					if (!doc.targetTest) continue;
					if (list)
					{
						var ttId:String = "sbtt_" + sid;
						var found:Boolean = false;
						for (var li:int = 0; li < list.length; li++)
						{
							if (list[li] && String(list[li].id) == ttId)
							{
								list[li].name = String(doc.name || sid);
								list[li].bgm = String(doc.bgm || "bgm_breakthetargets");
								list[li].stockBg = String(doc.stockBg || "");
								list[li].targetStyle = String(doc.targetStyle || "targettest");
								found = true;
								break;
							}
						}
						if (!found)
						{
							list.push({
								id: ttId,
								name: String(doc.name || sid),
								stageBuilderId: sid,
								bgm: String(doc.bgm || "bgm_breakthetargets"),
								stockBg: String(doc.stockBg || ""),
								targetStyle: String(doc.targetStyle || "targettest"),
								isStageBuilderTargetTest: true
							});
						}
					}
				}
			}
			catch (eTt:*) { EngineRefs.gameLog("[StageBuilder] syncTargetTest err: " + eTt); }
		}

		private function onQueueMatchResources(ctx:Object = null) : void
		{
			try
			{
				if (!ctx || !m_host) return;
				var game:* = ctx["game"];
				var stId:String = (game && game["LevelData"] && game["LevelData"]["stage"]) ? String(game["LevelData"]["stage"]) : "";
				if (!stId) return;
				var saved:Array = StageBuilderExporter.listSavedStages();
				for (var i:int = 0; i < saved.length; i++)
				{
					if (String(saved[i].id) == stId && saved[i].doc)
					{
						var sbg:String = String(saved[i].doc.stockBg || "");
						if (Boolean(saved[i].doc.targetTest) && ctx["queue"] is Function)
						{
							ctx["queue"]("targettest");
							var qStyle:String = String(saved[i].doc.targetStyle || "targettest");
							if (qStyle && qStyle != "targettest") ctx["queue"](qStyle);
						}
						if (sbg && sbg != "None")
						{
							var curBg:String = String(m_host.getSessionFlag("backgroundStage", "") || "");
							if (!curBg || curBg.length == 0)
							{
								m_savedBgBeforeMatch = curBg;
								m_autoStockBgApplied = true;
								m_host.setSessionFlag("backgroundStage", sbg);
								if (ctx["queue"] is Function) ctx["queue"](sbg);
							}
						}
						break;
					}
				}
			}
			catch (eQ:*) {}
		}

		public function onBootEnd() : void
		{
			closeUi(false);
			detachOptionsButton();
		}

		private function onMenuShow(ctx:Object) : void
		{
			var menu:* = ctx ? ctx["menu"] : null;
			var MC:* = EngineRefs.MenuController;
			if (!m_targetAssetPreloaded)
			{
				m_targetAssetPreloaded = true;
				try
				{
					var RM0:* = EngineRefs.ResourceManager;
					var ttr:* = RM0 ? RM0["getResourceByID"]("targettest") : null;
					if (ttr && !Boolean(ttr["Loaded"]) && !Boolean(RM0["isLoading"]))
					{
						RM0["queueResources"](["targettest"]);
						RM0["load"]({});
					}
				}
				catch (ePre:*) {}
			}
			if (MC && menu == MC["optionsMenu"])
			{
				attachOptionsButton(menu);
			}
			if (MC && menu == MC["targetTestMenu"])
			{
				syncTargetTestStages();
			}
		}

		private function onMenuHide(ctx:Object) : void
		{
			var menu:* = ctx ? ctx["menu"] : null;
			if (menu && menu == m_optionsMenu)
			{
				detachOptionsButton();
			}
		}

		private function attachOptionsButton(menu:*) : void
		{
			var sub:DisplayObjectContainer = null;
			try { sub = menu["SubMenu"] as DisplayObjectContainer; } catch (e1:*) {}
			if (!sub && menu is DisplayObjectContainer) sub = menu as DisplayObjectContainer;
			m_optionsMenu = menu;
			if (!sub) return;

			if (!m_optionsBtn)
			{
				m_optionsBtn = makeOptionsPill(140, 36);
				m_optionsBtn.name = "stage_builder";
				// Mod Menu is at x=-306, My Jukebox at x=-158 -> Stage Builder sits right next to them at x=-10!
				m_optionsBtn.x = -306 + 140 + 8 + 140 + 8;
				m_optionsBtn.y = 93;
				m_optionsBtn.addEventListener(MouseEvent.CLICK, onOptionsPress);
				m_optionsBtn.addEventListener(MouseEvent.MOUSE_OVER, onOptionsOver);
				m_optionsBtn.addEventListener(MouseEvent.MOUSE_OUT, onOptionsOut);
			}
			if (m_host)
			{
				m_host.emit("options_pad.join", {
					"menu": menu,
					"clip": m_optionsBtn,
					"over": onOptionsOver,
					"out": onOptionsOut,
					"press": onOptionsPress
				});
			}
			try
			{
				if (m_optionsBtn.parent != sub) sub.addChild(m_optionsBtn);
			}
			catch (eAdd:*) {}
		}

		private function detachOptionsButton() : void
		{
			if (m_optionsBtn && m_optionsBtn.parent)
			{
				try { m_optionsBtn.parent.removeChild(m_optionsBtn); } catch (e:*) {}
			}
			m_optionsMenu = null;
		}

		private function makeOptionsPill(w:Number, h:Number) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.buttonMode = true;
			paintOptionsPill(sp, w, h, false);
			var tf:TextField = new TextField();
			var fmt:TextFormat = new TextFormat("_sans", 12, 0xF8FAFC, true);
			fmt.align = "center";
			tf.defaultTextFormat = fmt;
			tf.selectable = false; tf.mouseEnabled = false;
			tf.width = w; tf.height = 20; tf.y = 9;
			tf.text = "STAGE BUILDER";
			sp.addChild(tf);
			return sp;
		}

		private function paintOptionsPill(sp:Sprite, w:Number, h:Number, hover:Boolean) : void
		{
			sp.graphics.clear();
			sp.graphics.beginFill(hover ? 0x1D4ED8 : 0x121A2E, 0.94);
			sp.graphics.lineStyle(2, hover ? 0x93C5FD : 0x3B82F6, 0.95);
			sp.graphics.drawRoundRect(0, 0, w, h, 8, 8);
			sp.graphics.endFill();
		}

		private function onOptionsOver(e:* = null) : void
		{
			if (m_optionsBtn) paintOptionsPill(m_optionsBtn, 140, 36, true);
			try
			{
				var SQ:* = EngineRefs.SoundQueue;
				if (SQ && SQ.instance) SQ.instance.playSoundEffect("menu_hover");
				if (m_optionsMenu && m_optionsMenu["SubMenu"] && m_optionsMenu["SubMenu"]["desc_txt"])
				{
					m_optionsMenu["SubMenu"]["desc_txt"].text = "Build custom 2D & 3D stages with textures, ledges, and AS3 hazards.";
				}
			}
			catch (err:*) {}
		}

		private function onOptionsOut(e:* = null) : void
		{
			if (m_optionsBtn) paintOptionsPill(m_optionsBtn, 140, 36, false);
			try
			{
				if (m_optionsMenu && m_optionsMenu["SubMenu"] && m_optionsMenu["SubMenu"]["desc_txt"])
				{
					m_optionsMenu["SubMenu"]["desc_txt"].text = "";
				}
			}
			catch (err:*) {}
		}

		private function onOptionsPress(e:* = null) : void
		{
			if (e && e.stopPropagation is Function) e.stopPropagation();
			try
			{
				var SQ:* = EngineRefs.SoundQueue;
				if (SQ && SQ.instance) SQ.instance.playSoundEffect("menu_select");
			}
			catch (err:*) {}
			openUi();
		}

		private function openUi() : void
		{
			var Main:* = EngineRefs.Main;
			var root:DisplayObjectContainer = (Main && Main.Root) ? (Main.Root as DisplayObjectContainer) : null;
			if (!root) return;
			try { if (m_optionsMenu && m_optionsMenu.removeSelf is Function) m_optionsMenu.removeSelf(); } catch (e0:*) {}
			closeUi(false);
			m_ui = new StageBuilderUi(function():void { closeUi(true); }, onTestStage, onPickBgmViaJukebox, onPickBgViaStageSelect, syncTargetTestStages);
			root.addChild(m_ui);
		}

		private function onPickBgmViaJukebox() : void
		{
			try
			{
				if (!m_host || !(m_host["applyPatch"] is Function)) return;
				var curSong:* = m_host["applyPatch"]("studioSongId", [], null);
				m_prevStudioSong = curSong ? String(curSong) : "";
				m_pickingBgm = true;
				var MainCls:* = EngineRefs.Main;
				if (MainCls && MainCls["Root"])
				{
					MainCls["Root"].addEventListener(Event.ENTER_FRAME, onPickWatchFrame);
				}
				m_host["applyPatch"]("openMatchJukebox", [null], null);
			}
			catch (e:*) { EngineRefs.gameLog("[StageBuilder] openJukebox err: " + e); }
		}

		private function onPickBgViaStageSelect() : void
		{
			try
			{
				var MC:* = EngineRefs.MenuController;
				if (!MC || !MC["stageSelectMenu"]) return;
				m_prevBgFlag = m_host ? String(m_host.getSessionFlag("backgroundStage", "") || "") : "";
				m_pickingBg = true;
				if (m_ui) m_ui.visible = false;
				var MainCls:* = EngineRefs.Main;
				if (MainCls && MainCls["Root"])
				{
					MainCls["Root"].addEventListener(Event.ENTER_FRAME, onPickWatchFrame);
				}
				MC["stageSelectMenu"]["show"]();
				if (m_host) m_host.emit("camera_background.beginPick", {});
			}
			catch (e:*)
			{
				m_pickingBg = false;
				if (m_ui) m_ui.visible = true;
				EngineRefs.gameLog("[StageBuilder] openStageBg err: " + e);
			}
		}

		private function onStageSelectDuringPick(ctx:Object = null) : void
		{
			if (!m_pickingBg) return;
			try
			{
				var picked:String = "";
				if (ctx && ctx["stage"]) picked = String(ctx["stage"]);
				if (!picked && m_host) picked = String(m_host.getSessionFlag("backgroundStage", "") || "");
				finishBgPick(picked);
				if (ctx) ctx["cancel"] = true;
			}
			catch (e:*) {}
		}

		private function finishBgPick(picked:String) : void
		{
			m_pickingBg = false;
			try
			{
				var MC:* = EngineRefs.MenuController;
				if (MC && MC["stageSelectMenu"] && MC["stageSelectMenu"]["removeSelf"] is Function)
				{
					MC["stageSelectMenu"]["removeSelf"]();
				}
			}
			catch (e0:*) {}
			if (m_ui)
			{
				m_ui.visible = true;
				if (picked && picked.length > 0) m_ui.setPickedStageBg(picked);
			}
		}

		private function onPickWatchFrame(ev:Event) : void
		{
			if (!m_pickingBgm && !m_pickingBg)
			{
				try
				{
					var MainCls0:* = EngineRefs.Main;
					if (MainCls0 && MainCls0["Root"]) MainCls0["Root"].removeEventListener(Event.ENTER_FRAME, onPickWatchFrame);
				}
				catch (e0:*) {}
				return;
			}
			if (m_pickingBgm)
			{
				try
				{
					var curObj:* = (m_host && m_host["applyPatch"] is Function) ? m_host["applyPatch"]("studioSongId", [], null) : null;
					var cur:String = curObj ? String(curObj) : "";
					if (cur && cur != m_prevStudioSong)
					{
						m_prevStudioSong = cur;
						if (m_ui) m_ui.setPickedBgm(cur);
					}
				}
				catch (e1:*) {}
			}
			if (m_pickingBg)
			{
				try
				{
					var curBg:String = m_host ? String(m_host.getSessionFlag("backgroundStage", "") || "") : "";
					if (curBg && curBg != m_prevBgFlag)
					{
						finishBgPick(curBg);
					}
				}
				catch (e2:*) {}
			}
		}

		private function closeUi(returnToOptions:Boolean) : void
		{
			if (m_ui)
			{
				m_ui.dispose();
				if (m_ui.parent) m_ui.parent.removeChild(m_ui);
				m_ui = null;
			}
			if (returnToOptions)
			{
				try
				{
					var MC:* = EngineRefs.MenuController;
					if (MC && MC["optionsMenu"]) MC["optionsMenu"]["show"]();
				}
				catch (e:*) {}
			}
		}

		private function onMatchPause(ctx:Object = null) : void
		{
			if (!m_inTestMatch) return;
			showPauseExitBtn();
		}

		private function onMatchResume(ctx:Object = null) : void
		{
			hidePauseExitBtn();
		}

		private function showPauseExitBtn() : void
		{
			hidePauseExitBtn();
			try
			{
				var MainCls:* = EngineRefs.Main;
				var root:DisplayObjectContainer = (MainCls && MainCls["Root"]) ? (MainCls["Root"] as DisplayObjectContainer) : null;
				if (!root) return;
				var btn:Sprite = new Sprite();
				btn.x = 220; btn.y = 8;
				btn.buttonMode = true;
				btn.graphics.beginFill(0x1D4ED8, 0.96);
				btn.graphics.lineStyle(2, 0x93C5FD, 1);
				btn.graphics.drawRoundRect(0, 0, 200, 28, 7, 7);
				btn.graphics.endFill();
				var tf:TextField = new TextField();
				var fmt:TextFormat = new TextFormat("_sans", 11, 0xFFFFFF, true);
				fmt.align = "center";
				tf.defaultTextFormat = fmt;
				tf.selectable = false; tf.mouseEnabled = false;
				tf.width = 200; tf.height = 20; tf.y = 5;
				tf.text = "< Back to Stage Builder";
				btn.addChild(tf);
				btn.addEventListener(MouseEvent.CLICK, onExitTestClick);
				root.addChild(btn);
				m_pauseExitBtn = btn;
			}
			catch (e:*) {}
		}

		private function hidePauseExitBtn() : void
		{
			if (m_pauseExitBtn)
			{
				try
				{
					m_pauseExitBtn.removeEventListener(MouseEvent.CLICK, onExitTestClick);
					if (m_pauseExitBtn.parent) m_pauseExitBtn.parent.removeChild(m_pauseExitBtn);
				}
				catch (e:*) {}
				m_pauseExitBtn = null;
			}
		}

		private function onExitTestClick(e:MouseEvent) : void
		{
			e.stopPropagation();
			hidePauseExitBtn();
			try
			{
				var GC:* = EngineRefs.GameController;
				if (GC && GC["endMatch"] is Function) GC["endMatch"]();
			}
			catch (err:*)
			{
				onMatchEnd();
			}
		}

		private function onMatchEnd(ctx:Object = null) : void
		{
			hidePauseExitBtn();
			if (m_autoStockBgApplied && m_host)
			{
				m_autoStockBgApplied = false;
				m_host.setSessionFlag("backgroundStage", m_savedBgBeforeMatch ? m_savedBgBeforeMatch : null);
				m_savedBgBeforeMatch = "";
			}
		}

		private function startTestWatcher() : void
		{
			stopTestWatcher();
			try
			{
				var MainCls:* = EngineRefs.Main;
				if (MainCls && MainCls["Root"])
				{
					m_testSawStage = false;
					MainCls["Root"].addEventListener(Event.ENTER_FRAME, onTestWatchFrame);
				}
			}
			catch (e:*) {}
		}

		private function stopTestWatcher() : void
		{
			try
			{
				var MainCls:* = EngineRefs.Main;
				if (MainCls && MainCls["Root"])
				{
					MainCls["Root"].removeEventListener(Event.ENTER_FRAME, onTestWatchFrame);
				}
			}
			catch (e:*) {}
		}

		private function onTestWatchFrame(ev:Event) : void
		{
			if (!m_inTestMatch) { stopTestWatcher(); return; }
			var GC:* = EngineRefs.GameController;
			var sd:* = GC ? GC["stageData"] : null;
			if (sd)
			{
				m_testSawStage = true;
				return;
			}
			if (m_testSawStage)
			{
				stopTestWatcher();
				hidePauseExitBtn();
				m_inTestMatch = false;
				m_testSawStage = false;
				try
				{
					var MC:* = EngineRefs.MenuController;
					if (MC && MC["disposeAllMenus"] is Function) MC["disposeAllMenus"]();
					openUi();
					if (m_ui && m_lastStageId) m_ui.loadStageById(m_lastStageId);
				}
				catch (eRet:*) {}
			}
		}

		private function onTestStage(stageId:String, doc:Object = null) : void
		{
			m_lastStageId = stageId;
			m_pickingBgm = false;
			m_pickingBg = false;
			closeUi(false);
			try
			{
				var GameCls:Class = EngineRefs.ssf2("controllers.Game") as Class;
				var ModeCls:Class = EngineRefs.ssf2("enums.Mode") as Class;
				var ResCls:Class = EngineRefs.ssf2("util.Resource") as Class;
				var GC:* = EngineRefs.GameController;
				var RM:* = EngineRefs.ResourceManager;
				var MainCls:* = EngineRefs.Main;
				var UtilsCls:* = EngineRefs.Utils;
				var MC:* = EngineRefs.MenuController;

				if (!GameCls || !ModeCls || !GC || !RM || Boolean(GC["isStarted"]))
				{
					EngineRefs.gameLog("[StageBuilder] test blocked: GC/RM unavailable or match active");
					openUi();
					return;
				}

				// Register newly saved stage live in ResourceManager (zero restart needed!)
				var relSwf:String = "expansions/stages/" + stageId + "/" + stageId + ".swf";
				if (ResCls && !RM["getResourceByID"](stageId))
				{
					var res:* = new ResCls(stageId, relSwf, relSwf, "", ResCls["STAGE_EXPANSION"]);
					res["SoftFail"] = true;
					res["UrlOverride"] = relSwf;
					RM["addResource"](res);
					if (RM["manifestJSONData"])
					{
						if (!RM["manifestJSONData"]["stage"]) RM["manifestJSONData"]["stage"] = {};
						RM["manifestJSONData"]["stage"][stageId] = {
							"id": stageId, "name": stageId, "file": relSwf, "file_pub": relSwf
						};
					}
				}

				// Apply picked Stage BG via CameraBackgroundMod session flag!
				var stockBg:String = (doc && doc.stockBg && String(doc.stockBg) != "None") ? String(doc.stockBg) : "";
				if (m_host)
				{
					m_host.setSessionFlag("backgroundStage", stockBg ? stockBg : null);
				}

				// Apply picked BGM safely (only queue if ResourceManager knows it; My Jukebox handles custom tracks!)
				var bgmId:String = (doc && doc.bgm) ? String(doc.bgm) : "bgm_battlefield";
				if (m_host && m_host["applyPatch"] is Function && bgmId)
				{
					m_host["applyPatch"]("applyStudioSong", [bgmId], null);
				}

				// If testing a Target Test stage, launch through real Mode.TARGET_TEST (READY? GO!, vanilla HUD, COMPLETE!/FAILURE!, Retry/Back!)
				var isTtTest:Boolean = Boolean(doc && doc.targetTest);
				if (isTtTest && m_host && m_host["startStageBuilderTargetTest"] is Function)
				{
					var ttGame:* = new GameCls(1, ModeCls["TARGET_TEST"]);
					if (UtilsCls)
					{
						ttGame["LevelData"]["randSeed"] = UtilsCls["randomInteger"](1, 1000);
						UtilsCls["setRandSeed"](ttGame["LevelData"]["randSeed"]);
						UtilsCls["shuffleRandom"]();
					}
					if (ttGame["PlayerSettings"] && ttGame["PlayerSettings"]["length"] >= 1)
					{
						ttGame["PlayerSettings"][0]["exist"] = true;
						ttGame["PlayerSettings"][0]["character"] = "mario";
						ttGame["PlayerSettings"][0]["costume"] = -1;
						ttGame["PlayerSettings"][0]["human"] = true;
						ttGame["PlayerSettings"][0]["lives"] = 1;
						ttGame["PlayerSettings"][0]["team"] = 1;
					}
					var ttEntry:Object = {
						id: "sbtt_" + stageId,
						name: String((doc && doc.name) ? doc.name : stageId),
						stageBuilderId: stageId,
						bgm: bgmId ? bgmId : "bgm_breakthetargets",
						stockBg: stockBg,
						targetStyle: String((doc && doc.targetStyle) ? doc.targetStyle : "targettest"),
						isStageBuilderTargetTest: true
					};
					m_inTestMatch = false;
					EngineRefs.gameLog("[StageBuilder] launching real TargetTest test stage=" + stageId);
					m_host["startStageBuilderTargetTest"](ttGame, ttEntry, null, function():void {
						try
						{
							if (MC && MC["disposeAllMenus"] is Function) MC["disposeAllMenus"]();
							openUi();
							if (m_ui && m_lastStageId) m_ui.loadStageById(m_lastStageId);
						}
						catch (eRetTt:*) {}
					});
					return;
				}
				var game:* = new GameCls(isTtTest ? 1 : 2, ModeCls["TRAINING"]);
				game["LevelData"]["stage"] = stageId;
				game["LevelData"]["musicOverride"] = (bgmId && RM["getResourceByID"](bgmId)) ? bgmId : "";
				game["UsingLives"] = false;
				game["UsingTime"] = isTtTest;
				game["CountDown"] = false;
				game["UsingStamina"] = false;
				game["DamageRatio"] = 1;
				game["StartDamage"] = 0;
				game["ScoreDisplay"] = false;
				game["HudDisplay"] = true;
				game["PauseEnabled"] = true;
				game["LevelData"]["pauseEnabled"] = true;
				game["LevelData"]["showEntrances"] = false;
				game["LevelData"]["showCountdown"] = false;
				game["LevelData"]["hazards"] = true;
				game["ItemFrequency"] = 0;
				game["FinalSmashMeter"] = false;
				if (UtilsCls)
				{
					game["LevelData"]["randSeed"] = UtilsCls["randomInteger"](1, 1000);
					UtilsCls["setRandSeed"](game["LevelData"]["randSeed"]);
					UtilsCls["shuffleRandom"]();
				}

				var ps:* = game["PlayerSettings"];
				if (ps && ps["length"] >= 1)
				{
					ps[0]["exist"] = true;
					ps[0]["character"] = "mario";
					ps[0]["costume"] = -1;
					ps[0]["human"] = true;
					ps[0]["lives"] = 1;
					ps[0]["team"] = 1;
					RM["queuePlayerCharacterResource"](ps[0], 0);
					if (!isTtTest && ps["length"] >= 2)
					{
						ps[1]["exist"] = true;
						ps[1]["character"] = "sandbag";
						ps[1]["costume"] = -1;
						ps[1]["human"] = false;
						ps[1]["team"] = 2;
						RM["queuePlayerCharacterResource"](ps[1], 1);
					}
				}

				var toLoad:Array = [stageId];
				if (isTtTest && RM["getResourceByID"]("targettest")) toLoad.push("targettest");
				if (bgmId && RM["getResourceByID"](bgmId)) toLoad.push(bgmId);
				if (stockBg && RM["getResourceByID"](stockBg)) toLoad.push(stockBg);
				RM["queueResources"](toLoad);

				var loadingMask:* = null;
				try
				{
					loadingMask = RM["getLibraryMC"]("loadingMask");
					if (loadingMask && MainCls && MainCls["Root"])
					{
						loadingMask.x = Number(MainCls["Width"]) / 2;
						loadingMask.y = Number(MainCls["Height"]) / 2;
						MainCls["Root"].addChild(loadingMask);
					}
				}
				catch (eMask:*) {}

				GC["isStarted"] = true;
				m_inTestMatch = true;
				EngineRefs.gameLog("[StageBuilder] launching Training test stage=" + stageId);

				RM["load"]({
					"oncomplete": function(e:* = null):void
					{
						try
						{
							if (loadingMask && loadingMask.parent) loadingMask.parent.removeChild(loadingMask);
							if (MC && MC["disposeAllMenus"] is Function) MC["disposeAllMenus"]();
							startTestWatcher();
							GC["startMatch"](game);
						}
						catch (eStart:*)
						{
							GC["isStarted"] = false;
							m_inTestMatch = false;
							stopTestWatcher();
							EngineRefs.gameLog("[StageBuilder] test startMatch err: " + eStart);
							openUi();
							if (m_ui && m_lastStageId) m_ui.loadStageById(m_lastStageId);
						}
					}
				});
			}
			catch (e:*)
			{
				m_inTestMatch = false;
				stopTestWatcher();
				EngineRefs.gameLog("[StageBuilder] onTestStage err: " + e);
				openUi();
			}
		}
	}
}
