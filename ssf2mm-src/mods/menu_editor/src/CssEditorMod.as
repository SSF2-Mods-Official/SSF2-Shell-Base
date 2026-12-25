package
{
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.display.Stage;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.utils.getQualifiedClassName;
	import flash.utils.getTimer;
	import flash.utils.setTimeout;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Visual Character Select grid editor. Persist rows via saveExt; apply in-memory mappings.
	 */
	public class CssEditorMod extends Sprite
	{
		internal static const PAGE_PREV:String = "css_prev_page";
		internal static const PAGE_NEXT:String = "css_next_page";
		internal static const MAX_PAGES:int = 99;
		internal static const MODE_SORT:int = 0;
		internal static const MODE_ADD:int = 1;
		internal static const MODE_REMOVE:int = 2;
		internal static const BTN_H:int = 26;
		internal static const EDIT_W:int = 72;
		internal static const MAX_ROWS:int = 21;

		internal var m_roster:CssRosterStore;
		internal var m_paging:CssPaging;
		internal var m_layout:CssGridLayout;
		internal var m_chrome:CssEditChrome;
		internal var m_hands:CssHands;
		internal var m_input:CssEditInput;
		internal var m_addUi:CssAddPopup;
		internal var m_host:*;
		internal var m_editing:Boolean;
		/** Opened from the Options mod menu. Done returns there. */
		internal var m_returnHub:Boolean;
		private var m_pendingHubEdit:Boolean = false;
		internal var m_mode:int;
		internal var m_defaults:Array;
		internal var m_defaultPos:Object;
		private var m_menusReady:Boolean;
		private var m_compactOn:Boolean;
		internal var m_editBtn:Sprite;
		internal var m_sortBtn:Sprite;
		internal var m_addBtn:Sprite;
		internal var m_removeBtn:Sprite;
		internal var m_restoreBtn:Sprite;
		internal var m_confirmBtn:Sprite;
		internal var m_removeAllBtn:Sprite;
		internal var m_addPopup:Sprite;
		internal var m_removeIds:Object;
		internal var m_dragId:String;
		internal var m_dragging:Boolean;
		internal var m_cell:Number;
		internal var m_originX:Number;
		internal var m_originY:Number;
		internal var m_maxCols:int;
		private var m_inputHooked:Boolean;
		internal var m_icons:DisplayObjectContainer;
		internal var m_menu:*;
		internal var m_gamepadDrag:Boolean;
		private var m_compactTries:int;
		internal var m_addTray:Sprite;
		internal var m_loggedGrid:Boolean;
		private var m_inLayout:Boolean;
		private var m_offFrames:int;
		private var m_menuCtl:Class;
		internal var m_pages:Array;
		internal var m_page:int;
		internal var m_pageClips:Object;
		/** True after applySaved has pushed the current page into mappings this session. */
		internal var m_rosterLive:Boolean;
		/** True after CSS_LOAD_BAKE built VS/Training menus during the load bar. */
		internal var m_loadBaked:Boolean;
		internal var m_hasCustomLayout:Boolean;
		/** EXIT_FRAME retries left while shown CSS hash is still short of need (async select PNG). */
		private var m_rosterRetries:int;
		/** Skip frames between roster retries so updateIcons is not every EXIT_FRAME. */
		private var m_rosterSkip:int;
		/** Consecutive retries with no new drawn icons. */
		private var m_rosterStall:int;
		/** Own listener — compact detach must not cancel incomplete-roster fill. */
		private var m_rosterArmed:Boolean;
		/** First roster appearance has already used the match loading mask. */
		private var m_rosterLoadUsed:Boolean;
		/** loadingMask instance on the first roster show. */
		private var m_rosterMask:*;
		/** Black screen under that mask. */
		private var m_rosterFill:*;
		private var m_openWait:OpenWaiter;
		private var m_layoutErr:String = "";

		public function CssEditorMod()
		{
			super();
			m_roster = new CssRosterStore(this);
			m_paging = new CssPaging(this);
			m_layout = new CssGridLayout(this);
			m_chrome = new CssEditChrome(this);
			m_hands = new CssHands(this);
			m_input = new CssEditInput(this);
			m_addUi = new CssAddPopup(this);
			m_editing = false;
			m_mode = MODE_SORT;
			m_menusReady = false;
			m_compactOn = false;
			m_removeIds = {};
			m_dragId = "";
			m_dragging = false;
			m_cell = 42;
			m_maxCols = 1;
			m_inputHooked = false;
			m_gamepadDrag = false;
			m_pageClips = {};
			m_pages = null;
			m_page = 0;
			m_rosterLive = false;
			m_loadBaked = false;
			m_rosterRetries = 0;
			m_rosterSkip = 0;
			m_rosterArmed = false;
			m_rosterLoadUsed = false;
			m_compactTries = 0;
			m_offFrames = 0;
			m_openWait = new OpenWaiter("cssedit", m_chrome.isCssOnscreen, enterFromWait, cssLog);
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			cssLog("boot");
			if (!host)
			{
				return;
			};
			host.addHook("AFTER_BOOT", onAfterBoot);
			host.addHook("BEFORE_INITIAL_MENU", onBeforeMenu);
			host.addHook("CSS_LOAD_BAKE", onCssLoadBake);
			host.addHook("MENU_SHOW", onCssMenuShow);
			host.addHook("MENU_HIDE", onCssMenuHide);
			host.patch("css.prepareLoadRoster", function ():Boolean
			{
				return prepareLoadRoster();
			});
			host.patch("css.awaitLoadBake", function (onDone:Function):Boolean
			{
				return awaitLoadBake(onDone);
			});
			host.addEventListener("mod_menu.ready", onMenuReady);
			host.addEventListener("css_editor.open", onCssEditOpen);
			registerMenu();
		}

		/**
		 * Load bar: write saved CSS rows into mappings before select warm + bake.
		 * Returns true when applySaved ran (door always continues either way).
		 */
		private function prepareLoadRoster():Boolean
		{
			var maps:Object;
			var liveIds:int;
			var savedIds:int;
			try
			{
				if (!m_defaults)
				{
					m_roster.captureDefaults();
				};
				m_roster.applySaved();
				maps = EditorEngine.mappings();
				liveIds = 0;
				savedIds = 0;
				if (maps && maps.character_select_screen && maps.character_select_screen.rows)
				{
					liveIds = GridRows.flatten(maps.character_select_screen.rows as Array).length;
				};
				if (m_pages && m_pages.length > 0 && m_page >= 0 && m_page < m_pages.length)
				{
					savedIds = GridRows.flatten(m_pages[m_page] as Array).length;
				};
				cssLog("css load prepare savedIds=" + savedIds + " liveIds=" + liveIds
					+ " live=" + (m_rosterLive ? 1 : 0));
			}
			catch (prepErr:*)
			{
				cssLog("css load prepare err=" + prepErr);
			};
			return true;
		}

		/**
		 * After bake: keep the load bar until parked CharMCHash reaches need (or ~1s).
		 * Quiet retries — logging every tick sync-hitches Disclaimer.
		 */
		private function awaitLoadBake(onDone:Function):Boolean
		{
			var tries:int = 64;
			var finished:Boolean = false;
			var probed:Boolean = false;

			function finish(hashN:int, need:int):void
			{
				if (finished)
				{
					return;
				};
				finished = true;
				m_loadBaked = hashN > 0 && m_rosterLive && (need < 1 || hashN >= need);
				cssLog("css load await hash=" + hashN + " need=" + need
					+ " live=" + (m_rosterLive ? 1 : 0) + " baked=" + (m_loadBaked ? 1 : 0));
				if (onDone != null)
				{
					onDone();
				};
			}

			function parkedHash():int
			{
				var n:int;
				n = 0;
				try
				{
					n = cssHashCount((EngineRefs.MenuController as Class)["vsMenu"]);
				}
				catch (vsErr:*)
				{
					n = 0;
				};
				if (n < 1)
				{
					try
					{
						n = cssHashCount((EngineRefs.MenuController as Class)["trainingMenu"]);
					}
					catch (trErr:*)
					{
					};
				};
				return n;
			}

			function quietRefresh():void
			{
				var MC:Class;
				var vs:*;
				var train:*;
				MC = EngineRefs.MenuController as Class;
				if (!MC)
				{
					return;
				};
				try
				{
					vs = MC["vsMenu"];
				}
				catch (vsErr:*)
				{
					vs = null;
				};
				try
				{
					train = MC["trainingMenu"];
				}
				catch (trErr:*)
				{
					train = null;
				};
				refreshMenuCssIcons(vs);
				refreshMenuCssIcons(train);
			}

			function probeMiss():void
			{
				var maps:Object;
				var flat:Array;
				var i:int;
				var id:String;
				var hash:Object;
				var mc:*;
				var RM:*;
				if (probed)
				{
					return;
				};
				probed = true;
				try
				{
					maps = EditorEngine.mappings();
					hash = (EngineRefs.MenuController as Class)["vsMenu"].CharMCHash as Object;
					flat = GridRows.flatten(maps.character_select_screen.rows as Array);
					RM = EngineRefs.ResourceManager;
					i = 0;
					while (i < flat.length)
					{
						id = String(flat[i]);
						if (id && id != "random" && id != "cxp" && id != "xp" && !(hash && hash[id]))
						{
							mc = null;
							try
							{
								mc = RM ? RM["getLibraryMC"](id + "_select") : null;
							}
							catch (mcErr:*)
							{
								mc = null;
							};
							cssLog("css load await miss id=" + id + " mc=" + (mc ? 1 : 0));
							return;
						};
						i++;
					};
				}
				catch (probeErr:*)
				{
					cssLog("css load await probe err=" + probeErr);
				};
			}

			function tick():void
			{
				var hashN:int;
				var need:int;
				if (finished)
				{
					return;
				};
				/* No quietRefresh/updateIcons loop — that was the boot Not Responding stall. */
				hashN = parkedHash();
				need = savedRosterIdCount();
				if (!probed && hashN > 0 && need > hashN)
				{
					probeMiss();
				};
				/* Accept partial hash quickly so Disclaimer paints; CSS show fills the rest. */
				if (tries <= 56 || need < 1 || hashN >= need)
				{
					finish(hashN, need);
					return;
				};
				tries--;
				setTimeout(tick, 16);
			}

			tick();
			return true;
		}

		internal function cssLog(msg:String):void
		{
			var line:String;
			line = "[css_editor] " + msg;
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

		private function onCssMenuShow(ctx:Object):void
		{
			var menu:*;
			var q:String;
			try
			{
				menu = ctx ? ctx["menu"] : null;
				if (!menu)
				{
					return;
				};
				q = "";
				try
				{
					q = getQualifiedClassName(menu);
				}
				catch (nameErr:*)
				{
				};
				if (m_editing && !CssShow.accepts(q) && q.indexOf("ModMenu") < 0 && q.indexOf("Jukebox") < 0)
				{
					exitLiveEdit(false);
				};
				if (!CssShow.accepts(q))
				{
					return;
				};
				if (!m_editing && m_host)
				{
					try
					{
						if (m_host["setInputBlocked"] is Function) m_host["setInputBlocked"](false);
						if (m_host["setSessionFlag"] is Function) m_host["setSessionFlag"]("css.blockLevel", false);
					}
					catch (blkErr:*)
					{
					};
				};
				m_menu = menu;
				m_menusReady = true;
				m_compactTries = 0;
				m_rosterRetries = 0;
				m_rosterStall = 0;
				m_loggedGrid = false;
				cssLog("show " + q);
				timeCssShowWork(menu);
				if (m_pendingHubEdit)
				{
					m_pendingHubEdit = false;
					if (!m_editing)
					{
						enterLiveEdit();
					};
				};
			}
			catch (stepErr:*)
			{
				cssLog("fail step=onCssMenuShow err=" + stepErr);
			};
		}

		private function onCssMenuHide(ctx:Object):void
		{
			var menu:*;
			try
			{
				menu = ctx ? ctx["menu"] : null;
				if (menu && m_menu && menu != m_menu && menuOnScreen(m_menu))
				{
					return;
				};
				if (m_rosterArmed || m_rosterMask || m_rosterFill || m_rosterLoadUsed)
				{
					m_rosterRetries = 0;
					stopRosterRetry();
					hideRosterLoad(cssHashCount(m_menu), savedRosterIdCount());
					m_rosterLoadUsed = false;
				};
			}
			catch (hideErr:*)
			{
			};
		}

		/**
		 * During load (after MenuController.init, before preloader 100%):
		 * apply save, bake fit into mappings, construct VS+Training so CharMCHash exists.
		 */
		private function onCssLoadBake(ctx:Object):void
		{
			var t0:int;
			var maps:Object;
			var rows:Array;
			var fit:Object;
			var MC:Class;
			var vs:*;
			var train:*;
			var hashN:int;
			t0 = getTimer();
			try
			{
				if (!m_defaults)
				{
					m_roster.captureDefaults();
				};
				/* Play stamp-only: skip applySaved during boot bake — ~160 ids Not Responds
				 * before Disclaimer. Soft extract (extract.json) still applies; CSS show applies. */
				try
				{
					var extractBoot:File = File.applicationDirectory.resolvePath("expansions/state/extract.json");
					if (extractBoot && extractBoot.exists)
					{
						m_roster.applySaved();
					}
					else
					{
						cssLog("load bake skip-apply via=play-stamp-only");
					};
				}
				catch (playSkipErr:*)
				{
					m_roster.applySaved();
				};
				/* Play stamp-only: do not touch vsMenu/trainingMenu — getters construct CSS
				 * and updateIcons every chip (multi-second Not Responding). Soft extract still bakes. */
				var playStampOnly:Boolean = true;
				try
				{
					var extractChk:File = File.applicationDirectory.resolvePath("expansions/state/extract.json");
					playStampOnly = !(extractChk && extractChk.exists);
				}
				catch (chkErr:*)
				{
					playStampOnly = true;
				};
				if (playStampOnly)
				{
					m_loadBaked = false;
					m_menusReady = false;
					cssLog("load bake ms=" + (getTimer() - t0) + " via=play-stamp-only-skip-menus");
					return;
				};
				maps = EditorEngine.mappings();
				if (maps && maps.character_select_screen)
				{
					rows = maps.character_select_screen.rows as Array;
					fit = m_layout.bakeFitIntoMappings(maps, rows);
				};
				/* Do not updateIcons the full saved roster here — that sync-loads every
				 * select MC and leaves the AIR window Not Responding for tens of seconds.
				 * Expansions CSS_LOAD_BAKE warm kicks openAsync chips; CSS show refills hash. */
				MC = EngineRefs.MenuController as Class;
				if (MC)
				{
					try
					{
						vs = MC["vsMenu"];
					}
					catch (vsErr:*)
					{
						vs = null;
					};
					try
					{
						train = MC["trainingMenu"];
					}
					catch (trErr:*)
					{
						train = null;
					};
				};
				hashN = cssHashCount(vs);
				if (hashN < 1)
				{
					hashN = cssHashCount(train);
				};
				/* Roster rows are live; icon hash fills on first CSS open / async warm. */
				m_loadBaked = m_rosterLive;
				m_menusReady = true;
				cssLog("load bake ms=" + (getTimer() - t0)
					+ " hash=" + hashN
					+ " cell=" + (fit ? int(fit.cell) : -1)
					+ " vs=" + (vs ? 1 : 0)
					+ " train=" + (train ? 1 : 0)
					+ " live=" + (m_rosterLive ? 1 : 0)
					+ " need=" + savedRosterIdCount()
					+ " via=no-sync-icons");
			}
			catch (bakeErr:*)
			{
				cssLog("fail step=loadBake err=" + bakeErr);
			};
		}

		/** Refill CharMCHash on a menu (Classic / VS / …) after applySaved catches up. */
		private function refreshMenuCssIcons(menu:*):int
		{
			var hashN:int;
			if (!menu)
			{
				return (0);
			};
			try
			{
				menu["updateIcons"]();
			}
			catch (upErr:*)
			{
			};
			hashN = cssHashCount(menu);
			return (hashN);
		}

		/** Refill parked VS/Training CharMCHash after applySaved catches up to the saved roster. */
		private function refreshParkedCssIcons():void
		{
			var MC:Class;
			var vs:*;
			var train:*;
			var hashN:int;
			var need:int;
			MC = EngineRefs.MenuController as Class;
			if (!MC)
			{
				return;
			};
			try
			{
				vs = MC["vsMenu"];
			}
			catch (vsErr:*)
			{
				vs = null;
			};
			try
			{
				train = MC["trainingMenu"];
			}
			catch (trErr:*)
			{
				train = null;
			};
			hashN = refreshMenuCssIcons(vs);
			if (hashN < 1)
			{
				hashN = refreshMenuCssIcons(train);
			}
			else
			{
				refreshMenuCssIcons(train);
			};
			need = savedRosterIdCount();
			m_loadBaked = hashN > 0 && m_rosterLive && (need < 1 || hashN >= need);
			cssLog("park refresh hash=" + hashN + " need=" + need + " live=" + (m_rosterLive ? 1 : 0)
				+ " baked=" + (m_loadBaked ? 1 : 0));
		}

		private function savedRosterIdCount():int
		{
			var savedN:int;
			var maps:Object;
			var liveN:int;
			savedN = 0;
			if (m_pages && m_pages.length > 0 && m_page >= 0 && m_page < m_pages.length)
			{
				savedN = GridRows.flatten(m_pages[m_page] as Array).length;
			};
			if (m_rosterLive)
			{
				maps = EditorEngine.mappings();
				if (maps && maps.character_select_screen && (maps.character_select_screen.rows is Array))
				{
					liveN = GridRows.flatten(maps.character_select_screen.rows as Array).length;
					if (liveN > 0 && (savedN < 1 || liveN < savedN))
					{
						return (liveN);
					};
				};
			};
			return (savedN);
		}

		private function showRosterLoad(menu:*, hashN:int, need:int):void
		{
			var RM:*;
			var MainC:*;
			var mask:*;
			var fill:Sprite;
			var root:*;
			var w:Number;
			var h:Number;
			if (m_rosterMask || m_rosterFill)
			{
				hideRosterLoad(hashN, need);
			};
			m_rosterLoadUsed = true;
			try
			{
				RM = EngineRefs.ssf2("util.ResourceManager");
				MainC = EngineRefs.ssf2("Main");
				mask = RM ? RM["getLibraryMC"]("loadingMask") : null;
				if (!mask || !MainC)
				{
					cssLog("roster load miss via=no-mask");
					return;
				};
				w = Number(MainC["Width"]);
				h = Number(MainC["Height"]);
				mask.x = w / 2;
				mask.y = h / 2;
				mask.mouseEnabled = false;
				mask.mouseChildren = false;
				root = MainC["Root"];
				fill = new Sprite();
				fill.mouseEnabled = false;
				fill.mouseChildren = false;
				fill.graphics.beginFill(0x000000);
				fill.graphics.drawRect(0, 0, w, h);
				fill.graphics.endFill();
				if (root)
				{
					root.addChild(fill);
					root.addChild(mask);
				};
				m_rosterFill = fill;
				m_rosterMask = mask;
				setTimeout(function ():void
				{
					if (m_rosterMask == mask || m_rosterFill == fill)
					{
						hideRosterLoad(-1, -1);
					};
				}, 4000);
			}
			catch (showErr:*)
			{
				cssLog("roster load err " + showErr);
				return;
			};
			cssLog("roster load show via=loadingMask+fill hash=" + hashN + " need=" + need);
		}

		private function hideRosterLoad(hashN:int, need:int):void
		{
			var mask:*;
			var fill:*;
			mask = m_rosterMask;
			fill = m_rosterFill;
			m_rosterMask = null;
			m_rosterFill = null;
			try
			{
				if (mask && mask.parent)
				{
					mask.parent.removeChild(mask);
				};
				if (fill && fill.parent)
				{
					fill.parent.removeChild(fill);
				};
			}
			catch (hideErr:*)
			{
			};
			if (!mask && !fill)
			{
				return;
			};
			m_rosterLoadUsed = false;
			cssLog("roster load hide hash=" + hashN + " need=" + need);
		}

		/** Times apply/layout/chrome so the next CSS enter log names the lag. */
		private function timeCssShowWork(menu:*):void
		{
			var t0:int;
			var applyMs:int;
			var layoutMs:int;
			var chromeMs:int;
			var hashN:int;
			var need:int;
			t0 = getTimer();
			if (!m_editing && m_pages && m_pages.length > 1 && m_page != 0)
			{
				m_page = 0;
				m_rosterLive = false;
			};
			need = savedRosterIdCount();
			hashN = cssHashCount(menu);
			if (!m_editing && (!m_rosterLive || !m_loadBaked || (need > 0 && hashN < need)))
			{
				m_roster.applySaved();
				/* Roster-scale: never sync updateIcons the full page here — that Not Responds.
				 * FolderUi warm + roster retry fill CharMCHash under the 8ms budget. */
				if (RosterScaleSave.enabled())
				{
					hashN = cssHashCount(menu);
					need = savedRosterIdCount();
					cssLog("show defer-icons via=roster-scale hash=" + hashN + " need=" + need);
				}
				else
				{
					/* Classic / All-Star / Online own CharMCHash — VS park refresh alone leaves them at stock. */
					hashN = refreshMenuCssIcons(menu);
					refreshParkedCssIcons();
					if (hashN < 1)
					{
						hashN = cssHashCount(menu);
					};
					need = savedRosterIdCount();
					if (need > 0 && hashN >= need && m_rosterLive)
					{
						m_loadBaked = true;
					};
				};
			};
			if (!m_rosterLoadUsed && need > 0 && hashN >= 0 && hashN < need)
			{
				m_rosterLoadUsed = true;
				showRosterLoad(menu, hashN, need);
			};
			applyMs = getTimer() - t0;
			layoutMs = 0;
			t0 = getTimer();
			/* Always place from fitted cell. Skipping left engine pitch at 42 while icon_size was ~23,
			 * so extra rows sat in the player boxes (grid split). applySaved skip still covers the lag. */
			layoutSavedOnce(menu);
			layoutMs = getTimer() - t0;
			t0 = getTimer();
			armCompact();
			m_chrome.ensureEditChrome();
			chromeMs = getTimer() - t0;
			hashN = cssHashCount(menu);
			if ((applyMs + layoutMs + chromeMs) > 20)
			{
				cssLog("show ms apply=" + applyMs + " layout=" + layoutMs + " chrome=" + chromeMs
					+ " hash=" + hashN + " need=" + need + " edit=" + (m_editing ? 1 : 0)
					+ " via=" + (m_loadBaked && hashN > 0 && need > 0 && hashN >= need && !m_editing ? "park" : "live"));
			};
			/* select.png decode is async — keep retrying updateIcons until hash catches need. */
			if (!m_editing && need > 0 && hashN >= 0 && hashN < need)
			{
				/* Async PNG decode can outlast ~1.5s; keep polling until hash catches need. */
				m_rosterRetries = 400;
				m_rosterStall = 0;
				armRosterRetry();
			}
			else
			{
				m_rosterRetries = 0;
				stopRosterRetry();
				snapActiveChipsToIcons(menu);
				/* Layout can finish the last icon in this same call. Retry never runs, so the mask stays. */
				hideRosterLoad(hashN, need);
			};
		}

		/** Keep active player chips parked on their icons after deferred icon fill / layout. */
		private function snapActiveChipsToIcons(menu:*):void
		{
			var chips:*;
			var settings:*;
			var hash:Object;
			var i:int;
			var charId:String;
			var chip:*;
			var icon:*;
			if (!menu)
			{
				return;
			};
			try
			{
				chips = menu["PlayerChips"];
				settings = menu["GameObj"] ? menu["GameObj"]["PlayerSettings"] : null;
				hash = menu["CharMCHash"] as Object;
				if (!chips || !settings || !hash)
				{
					return;
				};
				i = 0;
				while (i < settings["length"] && i < chips["length"])
				{
					if (settings[i] && settings[i]["exist"])
					{
						charId = String(settings[i]["character"] || "");
						chip = chips[i];
						icon = charId.length > 0 ? (hash[charId] || hash["c" + charId]) : null;
						if (chip && chip["MC"] && icon)
						{
							chip["LastHit"] = charId;
							chip["MC"].x = icon.x;
							chip["MC"].y = icon.y;
						};
					};
					i++;
				};
			}
			catch (snapErr:*)
			{
			};
		}

		/** Separate from compact — VS often detaches compact while PNG decode is still cold. */
		private function armRosterRetry():void
		{
			var st:Stage;
			if (m_rosterArmed || m_rosterRetries < 1)
			{
				return;
			};
			st = rosterStage();
			if (!st)
			{
				setTimeout(armRosterRetry, 100);
				return;
			};
			m_rosterArmed = true;
			m_rosterSkip = 0;
			st.addEventListener(Event.EXIT_FRAME, rosterRetryFrame);
		}

		private function stopRosterRetry():void
		{
			var st:Stage;
			if (!m_rosterArmed)
			{
				return;
			};
			m_rosterArmed = false;
			try
			{
				st = rosterStage();
				if (st)
				{
					st.removeEventListener(Event.EXIT_FRAME, rosterRetryFrame);
				};
			}
			catch (stopErr:*)
			{
			};
		}

		private function rosterStage():Stage
		{
			try
			{
				if (m_host && m_host.stage)
				{
					return (m_host.stage as Stage);
				};
			}
			catch (hostErr:*)
			{
			};
			return (stage);
		}

		private function rosterRetryFrame(e:Event):void
		{
			var menu:*;
			if (m_rosterRetries < 1 || (m_editing && !m_rosterMask))
			{
				stopRosterRetry();
				return;
			};
			try
			{
				if (!m_menuCtl)
				{
					m_menuCtl = EngineRefs.MenuController as Class;
				};
				menu = m_menuCtl["CurrentCharacterSelectMenu"];
			}
			catch (ctlErr:*)
			{
				menu = null;
			};
			if (!menu)
			{
				menu = m_menu;
			};
			if (!menu || !menuOnScreen(menu))
			{
				if (m_rosterMask || m_rosterFill || m_rosterLoadUsed)
				{
					m_rosterRetries = 0;
					hideRosterLoad(-1, -1);
					m_rosterLoadUsed = false;
					stopRosterRetry();
				};
				return;
			};
			retryIncompleteRoster(menu);
			if (m_rosterRetries < 1)
			{
				stopRosterRetry();
			};
		}

		/** While shown CSS is short of the saved roster, re-run updateIcons as select PNGs land. */
		private function retryIncompleteRoster(menu:*):void
		{
			var hashN:int;
			var need:int;
			var prev:int;
			if (m_rosterRetries < 1 || !menu || (m_editing && !m_rosterMask))
			{
				return;
			};
			if (m_rosterSkip > 0)
			{
				m_rosterSkip--;
				return;
			};
			/* Roster-scale: space updateIcons so each retry stays under the UI budget. */
			m_rosterSkip = RosterScaleSave.enabled() ? 8 : 2;
			need = savedRosterIdCount();
			prev = cssHashCount(menu);
			if (need < 1 || prev < 0 || prev >= need)
			{
				if (need > 0 && prev >= need)
				{
					layoutSavedOnce(menu);
					snapActiveChipsToIcons(menu);
					if (m_rosterLive)
					{
						m_loadBaked = true;
					};
				};
				hideRosterLoad(prev, need);
				m_rosterRetries = 0;
				return;
			};
			m_rosterRetries--;
			hashN = refreshMenuCssIcons(menu);
			hashN = fillRosterSlice(menu, hashN, need);
			layoutSavedOnce(menu);
			m_rosterStall = RosterPump.nextStall(prev, hashN, m_rosterStall);
			/* Roster-scale: always log so chip fill is visible in game.log. */
			if (RosterScaleSave.enabled() || hashN != prev || m_rosterRetries < 1 || hashN >= need)
			{
				cssLog("roster retry hash=" + hashN + " need=" + need + " left=" + m_rosterRetries
					+ (RosterScaleSave.enabled() ? " via=roster-scale" : ""));
			};
			if (need > 0 && hashN >= need && m_rosterLive)
			{
				m_loadBaked = true;
				m_rosterRetries = 0;
			}
			else if (RosterPump.isStalled(m_rosterStall))
			{
				m_rosterRetries = 0;
				cssLog("roster retry stalled hash=" + hashN + " need=" + need + " stall=" + m_rosterStall);
				hideRosterLoad(hashN, need);
				return;
			};
			if (m_rosterRetries < 1 || (need > 0 && hashN >= need))
			{
				snapActiveChipsToIcons(menu);
				hideRosterLoad(hashN, need);
			};
		}

		/** Do not insert blank clips. The drawn count is the only number that can hide the mask. */
		private function fillRosterSlice(menu:*, hashN:int, need:int):int
		{
			return (cssHashCount(menu));
		}

		private function cssHashCount(menu:*):int
		{
			var hash:Object;
			try
			{
				hash = menu ? menu.CharMCHash as Object : null;
			}
			catch (hashErr:*)
			{
				return (-1);
			};
			if (!hash)
			{
				return (0);
			};
			return (IconCount.count(hash));
		}

		internal function layoutVersusPage():void
		{
			var menu:*;
			var n:int;
			var q:String;
			if (m_editing)
			{
				return;
			};
			menu = m_menu;
			if (!menu)
			{
				return;
			};
			/* Training and Classic keep their own CharMCHash. Laying out vsMenu leaves that grid on page 1. */
			refreshMenuCssIcons(menu);
			layoutSavedOnce(menu);
			n = 0;
			if (m_pages && m_page >= 0 && m_page < m_pages.length)
			{
				n = GridRows.flatten(m_pages[m_page] as Array).length;
			};
			q = "";
			try
			{
				q = getQualifiedClassName(menu);
			}
			catch (nameErr:*)
			{
			};
			cssLog("css page=" + (m_page + 1) + " ids=" + n + " menu=" + q);
		}

		private function layoutSavedOnce(menu:*):void
		{
			var maps:Object;
			try
			{
				maps = EditorEngine.mappings();
				if (maps && maps.character_select_screen)
				{
					m_layout.layoutLiveCss(menu, maps, maps.character_select_screen.rows as Array);
				};
			}
			catch (onceLayoutErr:*)
			{
			};
		}

		private function onCssEditOpen(e:*):void
		{
			var data:Object;
			try
			{
				data = (e && e.data) ? e.data : null;
				m_returnHub = Boolean(data && data.hub);
				m_pendingHubEdit = m_returnHub;
				if (m_returnHub)
				{
					showCharacterSelect();
				};
				m_openWait.start(cssEditStage());
			}
			catch (stepErr:*)
			{
				cssLog("fail step=onCssEditOpen err=" + stepErr);
			};
		}

		private function enterFromWait():void
		{
			if (!m_editing)
			{
				enterLiveEdit();
			};
		}

		private function showCharacterSelect():void
		{
			var MC:*;
			var menu:*;
			var names:Array;
			var i:int;
			names = ["vsMenu", "characterSelectMenu", "versusCharacterSelectMenu", "vsCharacterSelectMenu"];
			try
			{
				MC = EngineRefs.MenuController;
				i = 0;
				while (MC && i < names.length)
				{
					menu = MC[names[i]];
					i++;
					if (menu && menu["show"] is Function)
					{
						if (menu["reset"] is Function)
						{
							menu["reset"]();
						};
						menu["show"]();
						cssLog("screen=css via=hub-row menu=" + names[i - 1]);
						return;
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function cssEditStage():Stage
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

		public function onBootEnd():void
		{
			m_openWait.stop();
			exitLiveEdit(false);
			stopCompact();
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("AFTER_BOOT", onAfterBoot);
					m_host["removeHook"]("BEFORE_INITIAL_MENU", onBeforeMenu);
					m_host["removeHook"]("CSS_LOAD_BAKE", onCssLoadBake);
					m_host["removeHook"]("MENU_SHOW", onCssMenuShow);
					m_host["removeEventListener"]("mod_menu.ready", onMenuReady);
					m_host["removeEventListener"]("css_editor.open", onCssEditOpen);
					m_host.emit("mod_menu.unregister", {"id": "css_editor"});
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
		}

		private function onAfterBoot(ctx:Object):void
		{
			/* Defaults only — full apply + menu construct wait for CSS_LOAD_BAKE (chars ready). */
			m_roster.captureDefaults();
			registerMenu();
		}

		private function onBeforeMenu(ctx:Object):void
		{
			m_menusReady = true;
			/* Play stamp-only: never applySaved here — ~160 ids Not Responds before Disclaimer.
			 * Soft extract may still apply when load-bake did not; CSS MENU_SHOW applies on Play. */
			var playStamp:Boolean = true;
			try
			{
				var extractBefore:File = File.applicationDirectory.resolvePath("expansions/state/extract.json");
				playStamp = !(extractBefore && extractBefore.exists);
			}
			catch (beforeChk:*)
			{
				playStamp = true;
			};
			if (playStamp)
			{
				cssLog("before menu skip-apply via=play-stamp-only");
			}
			else if (!m_rosterLive || !m_loadBaked)
			{
				m_roster.applySaved();
				/* Do not refreshParkedCssIcons here — updateIcons of ~160 roster ids
				 * sync-loads select MCs and Not Responds before Disclaimer. CSS show fills. */
				cssLog("before menu skip park refresh live=" + (m_rosterLive ? 1 : 0)
					+ " baked=" + (m_loadBaked ? 1 : 0));
			};
			armCompact();
		}

		private function onMenuReady(e:*):void
		{
			registerMenu();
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
					"id": "css_editor",
					"label": "Edit Character Select",
					"section": "Roster",
					"onSelect": openEditor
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
				if (!m_chrome.isCssOnscreen())
				{
					try
					{
						if (m_host)
						{
							m_host.notify("Open Character Select, then edit the roster.");
						};
					}
					catch (err:*)
					{
					};
					return;
				};
				if (m_editing)
				{
					exitLiveEdit(true);
				}
				else
				{
					enterLiveEdit();
				};
			}
			catch (stepErr:*)
			{
				cssLog("fail step=openEditor err=" + stepErr);
			};
		}

		private function armCompact():void
		{
			if (!m_host || m_compactOn)
			{
				return;
			};
			startCompact();
			if (m_compactOn)
			{
				m_compactTries = 0;
				return;
			};
			m_compactTries++;
			if (m_compactTries < 50)
			{
				setTimeout(armCompact, 200);
			};
		}

		private function startCompact():void
		{
			var st:Stage;
			if (m_compactOn || !m_host)
			{
				return;
			};
			st = m_host.stage as Stage;
			if (!st && stage)
			{
				st = stage;
			};
			if (!st)
			{
				return;
			};
			m_compactOn = true;
			m_offFrames = 0;
			st.addEventListener(Event.EXIT_FRAME, compactFrame);
		}

		private function stopCompact():void
		{
			var st:Stage;
			if (!m_compactOn)
			{
				return;
			};
			m_compactOn = false;
			m_hands.seatAllHands();
			m_hands.unhookHands();
			m_hands.restoreParkedHand();
			try
			{
				st = m_host ? (m_host.stage as Stage) : null;
				if (st)
				{
					st.removeEventListener(Event.EXIT_FRAME, compactFrame);
				};
				if (stage && stage != st)
				{
					stage.removeEventListener(Event.EXIT_FRAME, compactFrame);
				};
			}
			catch (err:*)
			{
			};
		}

		private function menuOnScreen(menu:*):Boolean
		{
			try
			{
				return (menu && menu.isOnscreen());
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function compactFrame(e:Event):void
		{
			var menu:*;
			var mappings:Object;
			var rows:Array;
			if (m_inLayout || !m_menusReady)
			{
				return;
			};
			try
			{
				if (!m_menuCtl)
				{
					m_menuCtl = EngineRefs.MenuController as Class;
				};
				menu = m_menuCtl["CurrentCharacterSelectMenu"];
			}
			catch (err:*)
			{
				return;
			};
			if (!menu)
			{
				menu = m_chrome.liveCssMenu();
			};
			if (menu && !menuOnScreen(menu) && menuOnScreen(m_menu))
			{
				menu = m_menu;
			};
			if (!menu || !menuOnScreen(menu))
			{
				if (m_editing)
				{
					exitLiveEdit(false);
					m_chrome.restoreEditVisibility();
					m_chrome.hideEditChrome();
					m_offFrames++;
					if (m_offFrames >= 30)
					{
						stopCompact();
					};
					return;
				};
				/* Play CSS: detach on first off-screen frame — 30-frame wait lagged exit ~500ms. */
				m_chrome.hideEditChrome();
				stopCompact();
				/* Keep roster retry while Current may flicker; stop only when retries done. */
				return;
			};
			m_offFrames = 0;
			m_menu = menu;
			/* Play CSS: do not fit/place every EXIT_FRAME — that lagged enter/exit vs vanilla.
			 * Roster fill uses armRosterRetry (survives compact detach). */
			if (!m_editing)
			{
				/* Attack on the next-page tile. The edit loop is the only other poll. */
				m_input.pollGamepadEdit();
				return;
			};
			mappings = EditorEngine.mappings();
			if (!mappings || !mappings.character_select_screen)
			{
				return;
			};
			rows = mappings.character_select_screen.rows as Array;
			if (!rows)
			{
				return;
			};
			m_inLayout = true;
			try
			{
				try
				{
					m_layout.layoutLiveCss(menu, mappings, rows);
				}
				catch (layoutErr:*)
				{
					if (String(layoutErr) != m_layoutErr)
					{
						m_layoutErr = String(layoutErr);
						cssLog("fail step=layoutLiveCss err=" + layoutErr);
					};
				};
				m_chrome.refreshEditSlot(menu);
				m_chrome.ensureEditChrome();
				m_chrome.applyEditVisibility(menu);
				m_chrome.raiseEditChrome();
				m_hands.raisePrimaryHand(menu);
				m_hands.liftHandsOverChrome(menu);
				m_input.pollGamepadEdit();
			}
			finally
			{
				m_inLayout = false;
			};
		}

		internal function enterLiveEdit():void
		{
			var st:Stage;
			var currentOn:int;
			var menuOn:int;
			var MC:*;
			var liveCur:*;
			try
			{
				m_pendingHubEdit = false;
				try
				{
					MC = EngineRefs.MenuController;
					liveCur = MC ? MC["CurrentCharacterSelectMenu"] : null;
					if (liveCur && menuOnScreen(liveCur))
					{
						m_menu = liveCur;
					};
				}
				catch (curErr:*)
				{
				};
				currentOn = m_chrome.isCssOnscreen() ? 1 : 0;
				menuOn = menuOnScreen(m_menu) ? 1 : 0;
				cssLog("edit enter host=" + (m_host ? 1 : 0) + " currentOn=" + currentOn + " menuOn=" + menuOn);
				if (m_editing || !m_host || (currentOn == 0 && menuOn == 0))
				{
					return;
				};
				m_editing = true;
				m_mode = MODE_SORT;
				m_removeIds = {};
				m_dragId = "";
				m_dragging = false;
				try
				{
					m_host.setSessionFlag("css_editor.editing", true);
					m_host.setSessionFlag("css.blockLevel", false);
				}
				catch (flagErr:*)
				{
				};
				st = m_host.stage as Stage;
				if (st && !m_inputHooked)
				{
					m_inputHooked = true;
					st.addEventListener(MouseEvent.MOUSE_DOWN, m_input.onEditMouseDown, true, 80);
					st.addEventListener(MouseEvent.MOUSE_MOVE, m_input.onEditMouseMove, true, 80);
					st.addEventListener(MouseEvent.MOUSE_UP, m_input.onEditMouseUp, true, 80);
				};
				armCompact();
				m_chrome.refreshEditSlot(m_menu);
				m_chrome.ensureEditChrome();
				m_chrome.applyEditVisibility(m_menu);
				m_chrome.raiseEditChrome();
				m_chrome.layoutBar();
				m_hands.raisePrimaryHand(m_menu);
				m_hands.liftHandsOverChrome(m_menu);
			}
			catch (stepErr:*)
			{
				cssLog("fail step=enterLiveEdit err=" + stepErr);
			};
		}

		internal function exitLiveEdit(viaF1:Boolean):void
		{
			var st:Stage;
			if (!m_editing)
			{
				return;
			};
			m_dragging = false;
			m_dragId = "";
			m_editing = false;
			m_removeIds = {};
			m_gamepadDrag = false;
			m_addUi.closeAddPopup();
			m_chrome.restoreEditVisibility();
			try
			{
				m_host.setSessionFlag("css_editor.editing", false);
				m_host.setSessionFlag("css.blockLevel", false);
				if (viaF1)
				{
					m_host.setSessionFlag("mod_menu.skip_f1", true);
				};
			}
			catch (flagErr:*)
			{
			};
			st = m_host ? (m_host.stage as Stage) : null;
			if (st && m_inputHooked)
			{
				m_inputHooked = false;
				st.removeEventListener(MouseEvent.MOUSE_DOWN, m_input.onEditMouseDown, true);
				st.removeEventListener(MouseEvent.MOUSE_MOVE, m_input.onEditMouseMove, true);
				st.removeEventListener(MouseEvent.MOUSE_UP, m_input.onEditMouseUp, true);
			};
			m_chrome.layoutBar();
			if (m_returnHub)
			{
				m_returnHub = false;
				returnToModMenu();
			};
		}

		/** Special leaves this screen. Chip.checkControls is not used when GameObj is missing. */
		internal function leaveOnSpecial(menu:*):void
		{
			var game:*;
			var hub:Boolean;
			cssLog("special back edit=" + (m_editing ? 1 : 0));
			hub = m_returnHub;
			if (m_editing)
			{
				exitLiveEdit(false);
			};
			if (hub)
			{
				return;
			};
			game = null;
			try
			{
				game = menu ? menu["GameObj"] : null;
			}
			catch (gameErr:*)
			{
				game = null;
			};
			if (game && menu && menu["backMain_CLICK"] is Function)
			{
				try
				{
					menu["backMain_CLICK"](null);
					return;
				}
				catch (backErr:*)
				{
					cssLog("special back err=" + backErr);
				};
			};
			try
			{
				if (menu && menu["removeSelf"] is Function)
				{
					menu["removeSelf"]();
				};
			}
			catch (hideErr:*)
			{
			};
			if (m_returnHub)
			{
				m_returnHub = false;
				returnToModMenu();
			};
		}

		private function returnToModMenu():void
		{
			var MC:*;
			var menu:*;
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["CurrentCharacterSelectMenu"] : null;
				if (!menu)
				{
					menu = MC ? MC["characterSelectMenu"] : null;
				};
				if (menu && menu["removeSelf"] is Function)
				{
					menu["removeSelf"]();
				};
			}
			catch (hideErr:*)
			{
			};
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
	}
}
