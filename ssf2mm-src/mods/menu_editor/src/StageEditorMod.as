package
{
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.InteractiveObject;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.display.Stage;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.filesystem.File;
	import flash.utils.describeType;
	import flash.utils.getQualifiedClassName;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Visual Stage Select grid editor. Persist normal/past rows via saveExt.
	 */
	public class StageEditorMod extends Sprite
	{
		internal static const MAX_PAGES:int = 99;
		internal static const ADD_TILE_W:int = 48;
		internal static const ADD_TILE_H:int = 28;
		internal static const MAX_COLS:int = 13;
		internal static const MAX_ROWS:int = 6;
		internal static const BTN_W:int = 118;
		internal static const MODE_SORT:int = 0;
		internal static const MODE_ADD:int = 1;
		internal static const MODE_REMOVE:int = 2;

		internal var m_bar:StageEditBar;
		internal var m_book:StagePages;
		internal var m_store:StageGridStore;
		internal var m_catalog:StageCatalog;
		internal var m_layout:StageGridLayout;
		internal var m_sxpUi:StageSxp;
		internal var m_input:StageEditInput;
		internal var m_addUi:StageAddPopup;
		internal var m_bgMediaUi:StageBgMediaPopup;
		internal var m_extra:StageExtraMatch;
		internal var m_host:*;
		internal var m_editing:Boolean;
		/** Opened from the Options mod menu. Back returns there; the Edit/Done button stays hidden. */
		internal var m_returnHub:Boolean;
		internal var m_menuBg:Boolean;
		internal var m_mode:int;
		internal var m_editBtn:Sprite;
		internal var m_backBtn:Sprite;
		internal var m_hubBack:Sprite;
		internal var m_pagePrev:Sprite;
		internal var m_pageNext:Sprite;
		internal var m_pageLabel:TextField;
		internal var m_bgBtn:Sprite;
		internal var m_uploadBtn:Sprite;
		internal var m_spaceBtn:Sprite;
		internal var m_mediaBtn:Sprite;
		internal var m_bgModePill:Sprite;
		internal var m_defaultBtn:Sprite;
		internal var m_bgPicking:Boolean;
		internal var m_sortBtn:Sprite;
		internal var m_removeBtn:Sprite;
		internal var m_restoreBtn:Sprite;
		internal var m_addBtn:Sprite;
		internal var m_pageBtn:Sprite;
		internal var m_confirmBtn:Sprite;
		internal var m_removeAllBtn:Sprite;
		internal var m_addPopup:Sprite;
		internal var m_addScroll:int;
		internal var m_removeIds:Object;
		internal var m_sortPickId:String;
		internal var m_dragId:String;
		internal var m_dragClip:DisplayObject;
		internal var m_dragFromBench:Boolean;
		internal var m_dragging:Boolean;
		private var m_editKeyFn:Function;
		internal var m_iconHooked:Boolean;
		internal var m_editPage:int;
		internal var m_livePage:int;
		internal var m_grid:Array;
		internal var m_defaultGrid:Array;
		internal var m_sxpClip:MovieClip;
		internal var m_sxpWrap:Sprite;
		internal var m_xpBtn:Sprite;
		internal var m_sxpSelectLetGo:Boolean;
		internal var m_handClip:DisplayObject;
		internal var m_cachedSss:*;
		internal var m_menusReady:Boolean;
		internal var m_matchGame:*;
		private var m_backBlocked:Boolean;
		private var m_backTries:int;
		private var m_leftHub:Boolean;
		internal var m_allowTraining:Boolean;
		internal var m_showExtraStages:Boolean;
		private var m_openWait:OpenWaiter;

		public function StageEditorMod()
		{
			super();
			m_bar = new StageEditBar(this);
			m_book = new StagePages(this);
			m_store = new StageGridStore(this);
			m_catalog = new StageCatalog(this);
			m_layout = new StageGridLayout(this);
			m_sxpUi = new StageSxp(this);
			m_input = new StageEditInput(this);
			m_addUi = new StageAddPopup(this);
			m_bgMediaUi = new StageBgMediaPopup(this);
			m_extra = new StageExtraMatch(this);
			m_editing = false;
			m_mode = MODE_SORT;
			m_addScroll = 0;
			m_removeIds = {};
			m_sortPickId = "";
			m_dragId = "";
			m_dragFromBench = false;
			m_dragging = false;
			m_iconHooked = false;
			m_bgBtn = null;
			m_bgPicking = false;
			m_editPage = 0;
			m_livePage = 0;
			m_grid = m_book.emptyGrid();
			m_defaultGrid = m_book.emptyGrid();
			m_sxpClip = null;
			m_sxpWrap = null;
			m_xpBtn = null;
			m_sxpSelectLetGo = true;
			m_handClip = null;
			m_cachedSss = null;
			m_menusReady = false;
			m_matchGame = null;
			m_allowTraining = false;
			m_showExtraStages = false;
			m_openWait = new OpenWaiter("sssedit", isStageSelectOnscreen, enterFromWait, log);
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			};
			try
			{
				host.setSessionFlag("stage_editor.paging", true);
			}
			catch (flagErr:*)
			{
			};
			try
			{
				host.addHook("AFTER_BOOT", onAfterBoot);
				host.addHook("BEFORE_INITIAL_MENU", onMenusReady);
				host.addHook("MENU_SHOW", onMenuShow);
				host.addHook("MENU_HIDE", onMenuHide);
				host.addHook("BEFORE_CHIP_UPDATE", onChipBack);
				host.addHook("STAGE_SELECT", m_book.onStageSelectHook);
				host.addHook("STAGE_SELECT_GESTURE", m_book.onPageGesture);
				host.addHook("MATCH_START", onMatchStartStageBg);
				host.addHook("MODE_END", onModeEndStageBg);
				host.addEventListener("mod_menu.ready", onMenuReady);
				host.addEventListener("stage_editor.open", onStageEditOpen);
				host.addEventListener("menu_background.hubPick", onMenuBgPick);
				registerMenu();
				log("boot");
			}
			catch (bootErr:*)
			{
				log("boot fail err=" + bootErr);
			};
		}

		public function onBootEnd():void
		{
			m_openWait.stop();
			exitLiveEdit(false);
			m_extra.closeExtraPicker();
			m_bar.detachEditButton();
			m_layout.stopCompact();
			m_sxpUi.unhookSxpInput();
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("AFTER_BOOT", onAfterBoot);
					m_host["removeHook"]("BEFORE_INITIAL_MENU", onMenusReady);
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
					m_host["removeHook"]("MENU_HIDE", onMenuHide);
					m_host["removeHook"]("STAGE_SELECT", m_book.onStageSelectHook);
					m_host["removeHook"]("STAGE_SELECT_GESTURE", m_book.onPageGesture);
					m_host["removeHook"]("MATCH_START", onMatchStartStageBg);
					m_host["removeHook"]("MODE_END", onModeEndStageBg);
					m_host["removeEventListener"]("mod_menu.ready", onMenuReady);
					m_host["removeEventListener"]("stage_editor.open", onStageEditOpen);
					m_host.emit("mod_menu.unregister", {"id": "stage_editor"});
					m_host.emit("mod_menu.unregister", {"id": "load_extra_stage"});
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
		}

		private function onMatchStartStageBg(ctx:Object):void
		{
			try
			{
				StageBackgroundPlayer.arm(ctx ? ctx.stageData : null);
			}
			catch (err:*)
			{
			};
		}

		private function onModeEndStageBg(ctx:Object):void
		{
			try
			{
				StageBackgroundPlayer.clear();
			}
			catch (err:*)
			{
			};
		}

		private function onAfterBoot(ctx:Object):void
		{
			try
			{
				if (m_host)
				{
					m_host.setSessionFlag("stage_editor.paging", true);
				};
			}
			catch (flagErr:*)
			{
			};
			m_store.captureDefaults();
			m_store.applySaved();
			registerMenu();
		}

		private function onMenuReady(e:*):void
		{
			registerMenu();
		}

		private function onMenusReady(ctx:Object):void
		{
			m_menusReady = true;
			/* Play stamp-only: defer stage grid applySaved off Disclaimer path. */
			try
			{
				var extractSt:File = File.applicationDirectory.resolvePath("expansions/state/extract.json");
				if (!(extractSt && extractSt.exists))
				{
					m_layout.startCompact();
					return;
				};
			}
			catch (stSkip:*)
			{
				m_layout.startCompact();
				return;
			};
			m_store.applySaved();
			m_layout.startCompact();
		}

		private function onMenuShow(ctx:Object):void
		{
			var menu:*;
			var name:String;
			try
			{
				if (!ctx)
				{
					return;
				};
				menu = ctx.menu;
				if (!menu)
				{
					return;
				};
				try
				{
					name = getQualifiedClassName(menu);
				}
				catch (err:*)
				{
					return;
				};
				try
				{
					if (menu.GameObj)
					{
						m_matchGame = menu.GameObj;
					};
				}
				catch (gameErr:*)
				{
				};
				if (name && name.indexOf("StageSelectMenu") >= 0)
				{
					m_cachedSss = menu;
					if (!m_matchGame)
					{
						m_matchGame = m_extra.readCssGame();
					};
					m_menusReady = true;
					if (!m_editing)
					{
						m_store.applySaved();
					}
					else
					{
						m_store.syncMissingExpansions();
					};
					m_layout.startCompact();
					m_bar.attachEditButton(menu);
					m_layout.compactFrame(null);
					log("Stage Select shown game=" + m_matchGame + " pages=" + m_book.pageCount() + " live=" + (m_livePage + 1));
					if (!m_matchGame)
					{
						blockHubBackClick();
					};
				};
			}
			catch (stepErr:*)
			{
				log("fail step=onMenuShow err=" + stepErr);
			};
		}

		/** Character-select chips keep ticking under Stage Select. Cancel before checkControls. */
		private function onChipBack(ctx:Object):void
		{
			if (!ctx || !stageSelectOnScreen())
			{
				return;
			};
			ctx["cancel"] = true;
		}

		internal function stageSelectOnScreen():Boolean
		{
			try
			{
				return (m_cachedSss && m_cachedSss["isOnscreen"] is Function && Boolean(m_cachedSss["isOnscreen"]()));
			}
			catch (err:*)
			{
			};
			return (false);
		}

		internal function leaveOnSpecial():void
		{
			var menu:*;
			if (m_menuBg)
			{
				return;
			};
			log("special back edit=" + (m_editing ? 1 : 0));
			m_returnHub = true;
			menu = m_cachedSss;
			parkStageHand(menu);
			if (menu && menu["removeSelf"] is Function)
			{
				menu["removeSelf"]();
			};
			/* removeSelf opens character select. That screen is blank when the editor was opened from the mod menu. */
			hideReturnedCss();
			try
			{
				if (m_host)
				{
					m_host.emit("mod_menu.open", {});
				};
			}
			catch (openErr:*)
			{
			};
		}

		/** Same exit as the mouse Back button: return to the mod menu. */
		internal function leaveLikeMouse():void
		{
			var menu:*;
			if (m_leftHub)
			{
				return;
			};
			m_leftHub = true;
			m_returnHub = true;
			menu = m_cachedSss;
			if (menu && menu["removeSelf"] is Function)
			{
				menu["removeSelf"]();
			};
		}

		/** Hub stage select has no GameObj. The hand's extra clip dispatches backCharSelect_CLICK. Point that clip at leaveLikeMouse. */
		internal function blockHubBackClick():void
		{
			var fn:Function;
			var n:int;
			if (m_backBlocked || m_matchGame || !m_cachedSss)
			{
				return;
			};
			fn = null;
			try
			{
				fn = m_cachedSss["backCharSelect_CLICK"];
			}
			catch (fnErr:*)
			{
				fn = null;
			};
			n = retargetHandBack(fn);
			if (n > 0 && m_backTries == 0)
			{
				m_backTries = 1;
				log("back stock off n=" + n);
			};
		}

		private function ourHandClip(clip:*):Boolean
		{
			return (clip == m_backBtn || clip == m_hubBack || clip == m_editBtn || clip == m_bgBtn
				|| clip == m_pagePrev || clip == m_pageNext || clip == m_spaceBtn || clip == m_mediaBtn
				|| clip == m_sortBtn || clip == m_removeBtn || clip == m_restoreBtn || clip == m_addBtn
				|| clip == m_pageBtn || clip == m_confirmBtn || clip == m_removeAllBtn
				|| clip == m_uploadBtn || clip == m_defaultBtn || clip == m_xpBtn);
		}

		private function onHubBackClick(e:MouseEvent):void
		{
			if (e)
			{
				e.stopImmediatePropagation();
			};
			leaveLikeMouse();
		}

		private function retargetHandBack(fn:Function):int
		{
			var hand:*;
			var names:Array;
			var lists:int;
			var arr:*;
			var i:int;
			var clip:*;
			var had:Boolean;
			var n:int;
			hand = null;
			try
			{
				hand = m_cachedSss["selectHand"];
			}
			catch (handErr:*)
			{
				hand = null;
			};
			if (!hand)
			{
				return (0);
			};
			try
			{
				hand["m_backFunc"] = onHubBackClick;
			}
			catch (funcErr:*)
			{
			};
			n = 0;
			names = ["m_clickEventClipsCheckBounds", "m_clickEventClipsHitTest"];
			lists = 0;
			while (lists < names.length)
			{
				arr = null;
				try
				{
					arr = hand[names[lists]];
				}
				catch (listErr:*)
				{
					arr = null;
				};
				if (arr)
				{
					i = int(arr.length) - 1;
					while (i >= 0)
					{
						clip = arr[i];
						if (clip && !ourHandClip(clip))
						{
							try
							{
								clip.mouseEnabled = false;
								clip.mouseChildren = false;
							}
							catch (hideErr:*)
							{
							};
							try
							{
								if (hand["removeClickEventClipCheckBounds"] is Function)
								{
									hand["removeClickEventClipCheckBounds"](clip);
								};
								if (hand["removeClickEventClipHitTest"] is Function)
								{
									hand["removeClickEventClipHitTest"](clip);
								};
								n++;
							}
							catch (clipErr:*)
							{
							};
						};
						i--;
					};
				};
				lists++;
			};
			return (n);
		}

		private var m_clickNames:String;

		private function handVarNames():String
		{
			var hand:*;
			var xml:XML;
			var v:XML;
			var s:String;
			hand = null;
			try
			{
				hand = m_cachedSss ? m_cachedSss["selectHand"] : null;
			}
			catch (handErr:*)
			{
				return ("none");
			};
			if (!hand)
			{
				return ("none");
			};
			s = "";
			try
			{
				xml = describeType(hand);
				for each (v in xml.variable)
				{
					s += String(v.@name) + ",";
					if (s.length > 160)
					{
						break;
					};
				};
			}
			catch (descErr:*)
			{
				return ("desc-fail");
			};
			return (s);
		}

		private function stripBackClick(node:DisplayObject, fn:Function):int
		{
			var box:DisplayObjectContainer;
			var i:int;
			var n:int;
			if (!node)
			{
				return (0);
			};
			n = 0;
			try
			{
				if (node.hasEventListener(MouseEvent.CLICK))
				{
					if (fn != null)
					{
						node.removeEventListener(MouseEvent.CLICK, fn);
					};
					if (m_clickNames.length < 180)
					{
						m_clickNames += (node.name ? node.name : "?") + ",";
					};
					n++;
				};
			}
			catch (stripErr:*)
			{
			};
			box = node as DisplayObjectContainer;
			if (!box)
			{
				return (n);
			};
			i = 0;
			while (i < box.numChildren)
			{
				n += stripBackClick(box.getChildAt(i), fn);
				i++;
			};
			return (n);
		}

		/** StageSelectHand.checkHit calls backCharSelect_CLICK. GameObj is null from the mod menu. */
		private function parkStageHand(menu:*):void
		{
			var hand:*;
			var clip:DisplayObject;
			hand = null;
			try
			{
				hand = menu ? menu["selectHand"] : null;
			}
			catch (handErr:*)
			{
				hand = null;
			};
			if (hand)
			{
				try
				{
					menu["selectHand"] = null;
				}
				catch (clearErr:*)
				{
				};
				clip = hand as DisplayObject;
				if (!clip && hand["Hand"])
				{
					clip = hand["Hand"] as DisplayObject;
				};
				try
				{
					if (clip && clip.parent)
					{
						clip.parent.removeChild(clip);
					};
				}
				catch (dropErr:*)
				{
				};
			};
			m_handClip = null;
		}

		private function hideReturnedCss():void
		{
			var MC:*;
			var menu:*;
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["CurrentCharacterSelectMenu"] : null;
				if (menu && menu["isOnscreen"] is Function && Boolean(menu["isOnscreen"]())
					&& menu["removeSelf"] is Function)
				{
					menu["removeSelf"]();
				};
			}
			catch (hideErr:*)
			{
			};
		}

		private function onMenuHide(ctx:Object):void
		{
			var menu:*;
			var backToHub:Boolean;
			if (!ctx)
			{
				return;
			};
			menu = ctx.menu;
			if (menu && menu == m_cachedSss)
			{
				backToHub = m_returnHub || m_menuBg;
				m_returnHub = false;
				m_menuBg = false;
				exitLiveEdit(false);
				m_bar.cancelBgPick();
				m_bar.detachEditButton();
				m_layout.detachFrame();
				m_cachedSss = null;
				m_backBlocked = false;
				m_backTries = 0;
				m_leftHub = false;
				m_sxpUi.unhookSxp();
				m_sxpUi.unhookSxpInput();
				if (m_xpBtn && m_xpBtn.parent)
				{
					m_xpBtn.parent.removeChild(m_xpBtn);
				};
				m_xpBtn = null;
				m_sxpClip = null;
				m_sxpWrap = null;
				m_handClip = null;
				if (backToHub && m_host)
				{
					try
					{
						if (EngineRefs.MenuController && EngineRefs.MenuController["optionsMenu"])
						{
							EngineRefs.MenuController["optionsMenu"]["show"]();
						};
					}
					catch (optErr:*)
					{
					};
					m_host.emit("mod_menu.open", {});
				};
			};
		}

		private function registerMenu():void
		{
			if (!m_host)
			{
				return;
			};
			try
			{
				m_host.emit("mod_menu.register", {
					"id": "stage_editor",
					"label": "Edit Stages",
					"section": "Roster",
					"onSelect": openEditor
				});
				m_host.emit("mod_menu.register", {
					"id": "load_extra_stage",
					"label": "Load extra stage",
					"section": "Roster",
					"visible": isStageSelectOnscreen,
					"onSelect": m_extra.openExtraPicker
				});
			}
			catch (err:*)
			{
			};
		}

		private function openEditor():void
		{
			try
			{
				if (m_editing)
				{
					exitLiveEdit(false);
					return;
				};
				if (!isStageSelectOnscreen())
				{
					return;
				};
				enterLiveEdit();
			}
			catch (stepErr:*)
			{
				log("fail step=openEditor err=" + stepErr);
			};
		}

		private function onMenuBgPick(e:*):void
		{
			m_menuBg = true;
			m_returnHub = true;
			m_bar.layoutBottomButtons();
		}

		private function onStageEditOpen(e:*):void
		{
			var data:Object;
			try
			{
				data = (e && e.data) ? e.data : null;
				m_returnHub = Boolean(data && data.hub);
				if (m_returnHub)
				{
					showStageSelect();
				};
				m_openWait.start(stageEditStage());
			}
			catch (stepErr:*)
			{
				log("fail step=onStageEditOpen err=" + stepErr);
			};
		}

		private function enterFromWait():void
		{
			if (!m_editing)
			{
				enterLiveEdit();
			};
		}

		private function stageEditStage():Stage
		{
			try
			{
				if (m_host && m_host.stage)
				{
					return (m_host.stage as Stage);
				};
			}
			catch (err:*)
			{
			};
			return (stage);
		}

		internal function enterLiveEdit():void
		{
			var st:Stage;
			try
			{
				if (m_editing || !m_host || !isStageSelectOnscreen())
				{
					return;
				};
				m_bar.cancelBgPick();
				m_editing = true;
				m_mode = MODE_SORT;
				m_editPage = m_livePage;
				m_dragId = "";
				m_dragging = false;
				m_sortPickId = "";
				m_removeIds = {};
				try
				{
					m_host.setSessionFlag("stage_editor.editing", true);
				}
				catch (flagErr:*)
				{
				};
				m_bar.updateEditButtonLabel();
				m_bar.updateModeLabel();
				m_bar.layoutBottomButtons();
				m_input.hookEditInput();
				st = m_host.stage as Stage;
				if (st)
				{
					st.addEventListener(MouseEvent.MOUSE_MOVE, m_input.onEditMouseMove, true, 80);
					st.addEventListener(MouseEvent.MOUSE_UP, m_input.onEditMouseUp, true, 80);
				};
				m_editKeyFn = onEditKey;
				try
				{
					m_host.addKeyListener(m_editKeyFn);
				}
				catch (keyErr:*)
				{
				};
			}
			catch (stepErr:*)
			{
				log("fail step=enterLiveEdit err=" + stepErr);
			};
		}

		internal function exitLiveEdit(viaF1:Boolean):void
		{
			var st:Stage;
			if (!m_editing)
			{
				return;
			};
			m_input.endDrag(false);
			m_addUi.closeAddPopup();
			m_store.applyGrid(true);
			m_input.unhookEditInput();
			m_editing = false;
			m_sortPickId = "";
			m_removeIds = {};
			m_bar.updateEditButtonLabel();
			m_bar.layoutBottomButtons();
			if (m_host)
			{
				st = m_host.stage as Stage;
				if (st)
				{
					st.removeEventListener(MouseEvent.MOUSE_MOVE, m_input.onEditMouseMove, true);
					st.removeEventListener(MouseEvent.MOUSE_UP, m_input.onEditMouseUp, true);
				};
				try
				{
					if (m_editKeyFn != null)
					{
						m_host["removeKeyListener"](m_editKeyFn);
					};
				}
				catch (err:*)
				{
				};
				m_editKeyFn = null;
				try
				{
					m_host.setSessionFlag("stage_editor.editing", false);
					if (viaF1)
					{
						m_host.setSessionFlag("mod_menu.skip_f1", true);
					};
				}
				catch (blockErr:*)
				{
				};
			};
		}

		private function onEditKey(e:KeyboardEvent):Boolean
		{
			if (!m_editing || !e)
			{
				return (false);
			};
			if (e.keyCode == 27)
			{
				if (m_mode == MODE_ADD)
				{
					m_bar.setEditMode(MODE_SORT);
				}
				else
				{
					exitLiveEdit(false);
				};
				return (true);
			};
			return (false);
		}

		internal function log(msg:String):void
		{
			var line:String;
			line = "[stage_editor] " + msg;
			trace(line);
			try
			{
				if (m_host && m_host["appendGameLog"])
				{
					m_host["appendGameLog"](line);
					return;
				};
			}
			catch (hostErr:*)
			{
			};
			EngineRefs.gameLog(line);
		}

		internal function pageCountsLog():String
		{
			var parts:Array;
			var i:int;
			parts = [];
			i = 0;
			while (i < m_book.pageCount())
			{
				parts.push("P" + (i + 1) + "=" + GridRows.flatten(m_book.pageRows(i)).length);
				i++;
			};
			return (parts.join(","));
		}

		private function showStageSelect():void
		{
			var MC:*;
			var menu:*;
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["stageSelectMenu"] : null;
				if (!menu)
				{
					menu = MC ? MC["vsStageMenu"] : null;
				};
				if (menu && menu["show"] is Function)
				{
					menu["show"]();
				};
				log(m_returnHub ? "screen=stage via=hub-row" : "opened stageSelectMenu");
			}
			catch (err:*)
			{
				log("fail step=showStageSelect err=" + err);
			};
		}


		internal function isStageSelectOnscreen():Boolean
		{
			try
			{
				if (m_cachedSss)
				{
					return (Boolean(m_cachedSss.isOnscreen()));
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		internal function notifyUser(msg:String):void
		{
			try
			{
				if (m_host)
				{
					m_host.notify(msg);
				};
			}
			catch (err:*)
			{
			};
		}
	}
}
