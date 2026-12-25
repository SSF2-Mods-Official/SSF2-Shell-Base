package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Loader;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.events.NetStatusEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
	import flash.media.SoundTransform;
	import flash.media.Video;
	import flash.net.FileFilter;
	import flash.net.NetConnection;
	import flash.net.NetStream;
	import flash.net.URLRequest;
	import flash.utils.ByteArray;
	import flash.utils.getTimer;
	import flash.text.TextField;
	import flash.text.TextFormat;
	import flash.utils.getQualifiedClassName;
	import flash.utils.setTimeout;

	import ssf2mm.shared.EngineRefs;
	import ssf2mm.shared.JsonFile;
	import ssf2mm.shared.StageBackgroundGif;

	/**
	 * Use a stage's camera backgrounds as the menu backdrop.
	 * Manage Mods dropdown + Save and Apply (polls the stageId on index.json live).
	 * Stage Select TAUNT+SHIELD picks the hovered stage (like Camera BG's Shield).
	 *
	 * PSB-style: live stage-library clips are tracked and disposed before a match
	 * (MenuStageStub.dispose / setMenuStageStub(null)), then re-painted when menus return.
	 */
	public class MenuBackgroundMod extends Sprite
	{
		private static const INFO_REL:String = "data/ssf2mm/index.json";
		private static const SAVE_KEY:String = "menu_background_stage_id";
		private static const SAVE_FILE_KEY:String = "menu_background_file";
		private static const SAVE_FULL_KEY:String = "menu_background_full_stage";
		/** index.json stamp the saved pick was made against; a newer index (Manager edit) wins. */
		private static const SAVE_STAMP_KEY:String = "menu_background_info_stamp";
		/** ResourceManager flush / STAGE_LIMIT must not drop this stage between menus. */
		private static const PIN_FLAG:String = "menuBackgroundPin";
		private var m_host:*;
		private var m_stageId:String;
		private var m_fullStage:Boolean;
		/** Temporary SSS backdrop while a camera BG is queued — not written to SAVE_KEY. */
		private var m_previewId:String;
		private var m_lastInfoStamp:String;
		private var m_pollAccum:int;
		private var m_armed:Boolean;
		private var m_pendingContainer:*;
		private var m_pendingMenu:*;
		/** Live camera BG clips currently parented under menus (PSB _cameraBackgrounds). */
		private var m_liveClips:Array;
		/** Last stage id successfully painted into a live BackgroundContainer. */
		private var m_paintedId:String;
		private var m_clipCache:Object;
		/** True while a match is loading/running — do not re-instantiate stage library clips. */
		private var m_matchSuspended:Boolean;
		/** PSB-style stage class host (initialize/update for hearts/clouds/etc). */
		private var m_stub:MenuBgStageStub;
		/** Mod Menu pick flow: Attack locks menu BG; B returns. */
		private var m_awaitingPick:Boolean;
		/** Options hub pick: click previews, Confirm writes the stage or file. */
		private var m_hubPick:Boolean;
		private var m_backUp:Boolean;
		private var m_filePath:String;
		/** Decoded picture, moved between menus so a switch does not reload and flash. */
		private var m_fileBitmap:Bitmap;
		private var m_fileBitmapPath:String;
		private var m_gifBitmap:Bitmap;
		private var m_gifFrames:Array;
		private var m_gifIndex:int;
		private var m_gifWait:int;
		private var m_mediaRoot:*;
		private var m_net:NetStream;
		private var m_netConn:NetConnection;
		private var m_pickBar:Sprite;
		/** Last unknown backdrop id already written to the log. */
		private var m_skipLogged:String;
		/** One delayed paint after a stage file loads before its clips exist. */
		private var m_paintRetry:Function;
		/** True after preload ensure was kicked (or stage already Loaded). */
		private var m_preloadKicked:Boolean;

		public function MenuBackgroundMod()
		{
			super();
			m_stageId = null;
			m_previewId = null;
			m_lastInfoStamp = "";
			m_pollAccum = 0;
			m_armed = false;
			m_liveClips = [];
			m_paintedId = null;
			m_clipCache = {};
			m_matchSuspended = false;
			m_stub = null;
			m_awaitingPick = false;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", false);
				}
				catch (flagErr:*)
				{
				};
			};
			m_hubPick = false;
			m_filePath = null;
			m_skipLogged = "";
			m_preloadKicked = false;
		}

		private function pinMenuBackgroundStage(stageId:String):void
		{
			try
			{
				if (m_host && m_host["setSessionFlag"] is Function)
				{
					m_host["setSessionFlag"](PIN_FLAG, stageId && stageId.length > 0 ? stageId : null);
				};
			}
			catch (pinErr:*)
			{
			};
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			};
			loadSettings();
			pinMenuBackgroundStage(m_stageId);
			host.addHook("STAGE_SELECT_GESTURE", onGesture);
			host.addHook("BEFORE_CHIP_UPDATE", onChipBack);
			host.addHook("STAGE_SELECT", onStageSelectPick);
			host.addHook("MENU_SHOW", onMenuShow);
			host.addHook("MENU_HIDE", onMenuHide);
			host.addHook("ATTRACT_MEDIA", onAttractMedia);
			host.addHook("QUEUE_MATCH_RESOURCES", onQueueMatchResources);
			host.addHook("MODE_START", onModeStart);
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("MATCH_END", onMatchEnd);
			host.addHook("MODE_END", onMatchEnd);
			host.patch("applyMenuBackground", onApplyMenuBackground);
			host.addEventListener("mod_menu.ready", onMenuReady);
			host.addEventListener("menu_background.preview", onPreviewEvent);
			host.addEventListener("menu_background.clearPreview", onClearPreviewEvent);
			host.addEventListener("menu_background.hubPick", onHubPick);
			host.addEventListener("menu_background.upload", onPickUpload);
			host.addEventListener("menu_background.useDefault", onPickDefault);
			host.addEventListener("menu_background.stage", onStageEvent);
			host.addEventListener("menu_background.setFullStage", onSetFullStage);
			host.addEventListener("camera_background.setFullStage", onCamFullStagePreview);
			try
			{
				m_fullStage = Boolean(host.getSaveData(SAVE_FULL_KEY));
				if (host.setSessionFlag is Function)
					host.setSessionFlag("menu_background.fullStage", m_fullStage);
			}
			catch (fsErr:*)
			{
				m_fullStage = false;
			};
			armStage();
			registerMenu();
			/* A resource load while another mod's loadBytes is in flight never finishes that mod. */
			try
			{
				if (EngineRefs.ModHost && EngineRefs.ModHost.whenBootModsReady is Function)
				{
					EngineRefs.ModHost.whenBootModsReady(preloadMenuBackgroundStage);
				};
			}
			catch (preloadErr:*)
			{
			};
		}

		public function onBootEnd():void
		{
			disposeLiveClips();
			cancelPaintRetry();
			disarmStage();
			disarmPickPoll();
			m_awaitingPick = false;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", false);
				}
				catch (flagErr:*)
				{
				};
			};
			m_previewId = null;
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("STAGE_SELECT_GESTURE", onGesture);
					m_host["removeHook"]("STAGE_SELECT", onStageSelectPick);
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
					m_host["removeHook"]("MENU_HIDE", onMenuHide);
					m_host["removeHook"]("ATTRACT_MEDIA", onAttractMedia);
					m_host["removeHook"]("QUEUE_MATCH_RESOURCES", onQueueMatchResources);
					m_host["removeHook"]("MODE_START", onModeStart);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeHook"]("MODE_END", onMatchEnd);
					m_host["unpatch"]("applyMenuBackground");
					m_host["removeEventListener"]("mod_menu.ready", onMenuReady);
					m_host["removeEventListener"]("menu_background.preview", onPreviewEvent);
					m_host["removeEventListener"]("menu_background.clearPreview", onClearPreviewEvent);
					m_host.emit("mod_menu.unregister", {"id": "menu_background"});
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
		}

		/**
		 * Earliest match teardown — resources are about to load for StageData.
		 * Mirrors PSB disposing MenuStageStub before the match stage is built.
		 * If the match stage is the same SWF we used for menu BG, unload+requeue it
		 * so StageData gets a clean ApplicationDomain (avoids MovingPlatform #1009).
		 */
		private function onQueueMatchResources(ctx:Object):void
		{
			var matchStage:String;
			var RM:*;
			var res:*;
			suspendForMatch();
			matchStage = resolveMatchStageId(ctx);
			if (!matchStage)
			{
				return;
			};
			// Always force a clean stage SWF when it was already Loaded (menu BG,
			// jukebox preview, etc.). multimode Resource.load() no-ops when
			// Loaded=true and skips validateResource → MovingPlatform #1009.
			// Stage is already in the match queue — only unload (do not requeue).
			try
			{
				RM = EngineRefs.ResourceManager;
				res = RM.getResourceByID(matchStage);
				if (!res || !res.Loaded)
				{
					return;
				};
				if (RM.unloadResource is Function)
				{
					RM.unloadResource(res);
				};
				// unloadResource only works if the stage is in resources[]; force otherwise.
				if (res.Loaded && res.unload is Function)
				{
					res.unload();
				};
			}
			catch (err:*)
			{
				trace("[menu_background] match stage unload failed: " + err);
			};
		}

		/** Same-frame as startMatch after stage MC create; StageData is next frame. */
		private function onModeStart(ctx:Object):void
		{
			suspendForMatch();
		}

		private function resolveMatchStageId(ctx:Object):String
		{
			var id:String;
			var game:*;
			if (!ctx)
			{
				return null;
			};
			id = ctx["stageId"] as String;
			if (id && id != "random")
			{
				return id;
			};
			try
			{
				game = ctx["game"];
				if (game && game["LevelData"] && game["LevelData"]["stage"])
				{
					return String(game["LevelData"]["stage"]);
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private function onMatchEnd(ctx:Object):void
		{
			var hadPreview:Boolean;
			hadPreview = Boolean(m_previewId);
			m_previewId = null;
			armStage();
			if (!m_matchSuspended)
			{
				if (hadPreview)
				{
					reapplyLiveMenus();
				};
				return;
			};
			m_matchSuspended = false;
			// Menus are usually recreated after match; MENU_SHOW will paint. Nudge any survivors.
			if (m_stageId || hadPreview)
			{
				reapplyLiveMenus();
			};
		}

		/** Attract demo / How to Play / intro — fully drop menu stage BG, restore after. */
		private function onAttractMedia(ctx:Object):void
		{
			var active:Boolean;
			if (!ctx)
			{
				return;
			};
			active = Boolean(ctx["active"]);
			if (active)
			{
				suspendForMatch();
				return;
			};
			m_matchSuspended = false;
			armStage();
			if (m_stageId)
			{
				reapplyLiveMenus();
			};
		}

		private function suspendForMatch():void
		{
			m_matchSuspended = true;
			disarmStage();
			disposeLiveClips();
			m_pendingContainer = null;
			m_pendingMenu = null;
		}

		/**
		 * PSB MenuStageStub.dispose: stop timelines, detach clips, drop refs.
		 * Keeps the stage SWF loaded; only releases live library instances held by menus.
		 */
		private function containerHasLiveClips(container:*):Boolean
		{
			var i:int;
			var clip:MovieClip;
			if (!container || !m_liveClips || m_liveClips.length < 1)
			{
				return false;
			};
			i = 0;
			while (i < m_liveClips.length)
			{
				clip = m_liveClips[i] as MovieClip;
				if (clip && clip.parent == container)
				{
					return true;
				};
				i++;
			};
			return false;
		}

		/** Move the already-built stage clips onto this menu. */
		private function reparentLiveClips(container:*):Boolean
		{
			var i:int;
			var clip:MovieClip;
			var moved:int;
			if (!container || !m_liveClips || m_liveClips.length < 1)
			{
				return false;
			};
			i = 0;
			moved = 0;
			while (i < m_liveClips.length)
			{
				clip = m_liveClips[i] as MovieClip;
				i++;
				if (!clip)
				{
					return false;
				};
				try
				{
					if (clip.parent != container)
					{
						if (clip.parent)
						{
							clip.parent.removeChild(clip);
						};
						container.addChild(clip);
					};
					moved++;
				}
				catch (moveErr:*)
				{
					return false;
				};
			};
			return moved > 0;
		}

		private function parkLiveClips():void
		{
			var previous:Array;
			previous = collectStageEntries();
			stopListedClips(previous, "");
			m_liveClips = [];
			m_clipCache = {};
			m_paintedId = null;
			scheduleDrop(MenuBgRelease.release(previous, ""));
		}

		private function collectStageEntries():Array
		{
			var entries:Array;
			var id:String;
			var i:int;
			var list:Array;
			entries = [];
			if (m_paintedId && m_liveClips)
			{
				i = 0;
				while (i < m_liveClips.length)
				{
					entries.push({"id": m_paintedId, "clip": m_liveClips[i]});
					i++;
				};
			};
			if (m_clipCache)
			{
				for (id in m_clipCache)
				{
					list = m_clipCache[id] as Array;
					i = 0;
					while (list && i < list.length)
					{
						entries.push({"id": id, "clip": list[i]});
						i++;
					};
				};
			};
			return (entries);
		}

		private function stopListedClips(entries:Array, nextId:String):void
		{
			var Utils:*;
			var i:int;
			var clip:MovieClip;
			var id:String;
			try
			{
				Utils = EngineRefs.Utils;
			}
			catch (uErr:*)
			{
				Utils = null;
			};
			i = 0;
			while (entries && i < entries.length)
			{
				id = entries[i].id ? String(entries[i].id) : "";
				clip = entries[i].clip as MovieClip;
				i++;
				if (!clip || id == nextId)
				{
					continue;
				};
				try
				{
					if (Utils)
					{
						Utils.recursiveMovieClipPlay(clip, false, false);
					};
				}
				catch (stopErr:*)
				{
				};
				try
				{
					clip.stop();
				}
				catch (stop2:*)
				{
				};
				try
				{
					if (clip.parent)
					{
						clip.parent.removeChild(clip);
					};
				}
				catch (remErr:*)
				{
				};
			};
		}

		/** Unload and flush after the new background is already on screen. */
		private function scheduleDrop(dropped:Array):void
		{
			if (!dropped || dropped.length < 1)
			{
				EngineRefs.gameLog("[menu_background] drop ids= ms=0");
				return;
			};
			setTimeout(function ():void
			{
				var RM:*;
				var res:*;
				var i:int;
				var id:String;
				var t0:int;
				t0 = getTimer();
				try
				{
					RM = EngineRefs.ResourceManager;
				}
				catch (rmErr:*)
				{
					RM = null;
				};
				i = 0;
				while (RM && i < dropped.length)
				{
					id = String(dropped[i]);
					i++;
					try
					{
						res = RM.getResourceByID(id, false);
						if (res && RM.unloadResource is Function)
						{
							RM.unloadResource(res);
						};
						if (res && res.Loaded && res.unload is Function)
						{
							res.unload();
						};
					}
					catch (dropErr:*)
					{
					};
				};
				try
				{
					if (RM && RM.flushUnusedResources is Function)
					{
						RM.flushUnusedResources();
					};
				}
				catch (flushErr:*)
				{
				};
				EngineRefs.gameLog("[menu_background] drop ids=" + dropped.join(",") + " ms=" + (getTimer() - t0));
			}, 1);
		}

		private function afterPaint(stageId:String, previous:Array, t0:int):void
		{
			var dropped:Array;
			EngineRefs.gameLog("[menu_background] paint id=" + stageId + " ms=" + (getTimer() - t0));
			dropped = MenuBgRelease.release(previous, stageId);
			stopListedClips(previous, stageId);
			m_clipCache = {};
			pinMenuBackgroundStage(stageId);
			scheduleDrop(dropped);
		}


		private function showCached(stageId:String, container:*):Boolean
		{
			var clips:Array;
			var i:int;
			var clip:MovieClip;
			var t0:int;
			var Utils:*;
			var previous:Array;
			if (!m_clipCache || !m_clipCache[stageId] || !container)
			{
				return (false);
			};
			t0 = getTimer();
			clips = m_clipCache[stageId] as Array;
			previous = collectStageEntries();
			i = 0;
			while (i < clips.length)
			{
				clip = clips[i] as MovieClip;
				i++;
				if (!clip)
				{
					continue;
				};
				container.addChild(clip);
				clip.visible = true;
				try
				{
					Utils = EngineRefs.Utils;
					if (Utils)
					{
						Utils.recursiveMovieClipPlay(clip, true, true);
					};
				}
				catch (playErr:*)
				{
				};
			};
			m_liveClips = clips;
			m_paintedId = stageId;
			afterPaint(stageId, previous, t0);
			return (true);
		}

		private function disposeLiveClips():void
		{
			m_paintedId = null;
			var Utils:*;
			var i:int;
			var clip:MovieClip;
			if (m_stub)
			{
				try
				{
					m_stub.dispose();
				}
				catch (stubErr:*)
				{
				};
				m_stub = null;
			};
			try
			{
				Utils = EngineRefs.Utils;
			}
			catch (uErr:*)
			{
				Utils = null;
			};
			i = 0;
			while (m_liveClips && i < m_liveClips.length)
			{
				clip = m_liveClips[i] as MovieClip;
				i++;
				if (!clip)
				{
					continue;
				};
				try
				{
					if (Utils)
					{
						Utils.recursiveMovieClipPlay(clip, false, false);
					};
				}
				catch (stopErr:*)
				{
				};
				try
				{
					if (clip.parent)
					{
						clip.parent.removeChild(clip);
					};
				}
				catch (remErr:*)
				{
				};
			};
			m_liveClips = [];
			// Also scrub any BackgroundContainers we still know about (orphaned after disposeAllMenus).
			clearPendingContainer(Utils);
			scrubKnownMenuContainers(Utils);
		}

		private function clearPendingContainer(Utils:*):void
		{
			var child:*;
			if (!m_pendingContainer)
			{
				return;
			};
			try
			{
				while (m_pendingContainer.numChildren > 0)
				{
					child = m_pendingContainer.getChildAt(0);
					if (Utils && child is MovieClip)
					{
						try
						{
							Utils.recursiveMovieClipPlay(child as MovieClip, false, false);
						}
						catch (e:*)
						{
						};
					};
					m_pendingContainer.removeChildAt(0);
				};
			}
			catch (err:*)
			{
			};
			m_pendingContainer = null;
		}

		private function scrubKnownMenuContainers(Utils:*):void
		{
			var MC:*;
			var names:Array;
			var i:int;
			var menu:*;
			var container:*;
			var child:*;
			var MH:*;
			try
			{
				MH = EngineRefs.ModHost;
				if (MH && MH["getSessionFlag"] is Function
					&& Boolean(MH["getSessionFlag"]("music_player.overlay", false)))
				{
					return;
				};
			}
			catch (overlayErr:*)
			{
			};
			try
			{
				MC = EngineRefs.MenuController;
			}
			catch (err:*)
			{
				return;
			};
			if (!MC)
			{
				return;
			};
			// Clear any leftover stage clips from every menu container.
			names = ["mainMenu", "titleMenu", "vsMenu", "soloMenu", "optionsMenu", "stageSelectMenu", "vaultMenu", "onlineMenu", "groupMenu", "rulesMenu"];
			i = 0;
			while (i < names.length)
			{
				try
				{
					menu = MC[names[i]];
				}
				catch (nameErr:*)
				{
					menu = null;
				};
				i++;
				if (!menu)
				{
					continue;
				};
				container = null;
				try
				{
					container = menu["BackgroundContainer"];
				}
				catch (pubErr:*)
				{
					container = null;
				};
				if (!container && m_host && m_host.safeReadProp)
				{
					container = m_host.safeReadProp(menu, ["BackgroundContainer", "m_backgroundContainer"]);
				};
				if (!container)
				{
					continue;
				};
				try
				{
					while (container.numChildren > 0)
					{
						child = container.getChildAt(0);
						if (Utils && child is MovieClip)
						{
							try
							{
								Utils.recursiveMovieClipPlay(child as MovieClip, false, false);
							}
							catch (stopErr:*)
							{
							};
						};
						container.removeChildAt(0);
					};
				}
				catch (clearErr:*)
				{
				};
			};
		}

		/** Skip stage BG during disclaimer / intro movies — paint once real menus show. */
		private function isIntroOrDisclaimer(menu:*):Boolean
		{
			var name:String;
			if (!menu)
			{
				return (true);
			};
			try
			{
				name = getQualifiedClassName(menu);
			}
			catch (err:*)
			{
				name = "";
			};
			if (!name)
			{
				return (true);
			};
			return (name.indexOf("Disclaimer") >= 0
				|| name.indexOf("IntroMenu") >= 0
				|| name.indexOf("Intro2Menu") >= 0
				|| name.indexOf("Intro3Menu") >= 0);
		}

		/**
		 * Kick stage SWF load without paint so Title does not wait on ensureResourcesLoaded.
		 * Safe during Disclaimer/Intro; no-ops when already kicked or id unknown yet.
		 */
		private function preloadMenuBackgroundStage():void
		{
			var stageId:String;
			var RM:*;
			var known:Boolean;
			var loaded:Boolean;
			if (m_preloadKicked || m_matchSuspended || !m_stageId || !m_host || !m_host.ensureResourcesLoaded)
			{
				return;
			};
			stageId = trimKnownStageId(m_stageId);
			if (!stageId)
			{
				return;
			};
			known = false;
			loaded = false;
			try
			{
				RM = EngineRefs.ResourceManager;
				if (RM)
				{
					if (RM.getResourceByID(stageId, true))
					{
						known = true;
						loaded = true;
					}
					else if (RM.getResourceByID(stageId, false))
					{
						known = true;
					};
				};
			}
			catch (knownErr:*)
			{
				return;
			};
			if (!known)
			{
				return;
			};
			pinMenuBackgroundStage(stageId);
			if (loaded)
			{
				m_preloadKicked = true;
				return;
			};
			m_preloadKicked = true;
			EngineRefs.gameLog("[menu_background] preload id=" + stageId);
			m_host.ensureResourcesLoaded([stageId], function():void
			{
				if (!m_matchSuspended)
				{
					reapplyLiveMenus();
				};
			}, function():void
			{
				m_preloadKicked = false;
			});
		}

		private function isStageSelectOnscreen():Boolean
		{
			var MC:*;
			var menu:*;
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["stageSelectMenu"] : null;
				return Boolean(menu && menu["isOnscreen"] is Function && menu["isOnscreen"]());
			}
			catch (err:*)
			{
			};
			return false;
		}

		private function clearPickState():void
		{
			m_awaitingPick = false;
			m_hubPick = false;
			m_previewId = null;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", false);
				}
				catch (flagErr:*)
				{
				};
			};
			disarmPickPoll();
			hidePickBar();
		}

		/** Re-paint underlying onscreen menu when an overlay menu (ControlsMenu, RulesMenu) hides. */
		private function onMenuHide(ctx:Object):void
		{
			var menu:*;
			var q:String;
			if (!ctx || m_matchSuspended)
			{
				return;
			};
			menu = ctx["menu"];
			if (m_awaitingPick && menu)
			{
				q = "";
				try
				{
					q = getQualifiedClassName(menu);
				}
				catch (qErr:*)
				{
					q = "";
				};
				if ((EngineRefs.MenuController && menu == EngineRefs.MenuController["stageSelectMenu"])
					|| q.indexOf("StageSelect") >= 0)
				{
					clearPickState();
				};
			};
			if (menu && m_pendingMenu === menu)
			{
				m_pendingMenu = null;
				reapplyLiveMenus();
			};
		}

		/** Re-paint when a real menu shows (not during boot intros). */
		private function onMenuShow(ctx:Object):void
		{
			var menu:*;
			var container:*;
			var paintId:String;
			var q:String;
			if (!ctx || m_matchSuspended)
			{
				return;
			};
			armStage();
			menu = ctx["menu"];
			if (m_awaitingPick && menu)
			{
				q = "";
				try
				{
					q = getQualifiedClassName(menu);
				}
				catch (qErr:*)
				{
					q = "";
				};
				if (q.indexOf("StageSelect") < 0 && q.indexOf("ModMenu") < 0)
				{
					clearPickState();
				};
			};
			if (m_pendingMenu === menu)
			{
				return;
			};
			paintId = paintIdFor(menu);
			if (!paintId || isIntroOrDisclaimer(menu))
			{
				preloadMenuBackgroundStage();
				return;
			};
			container = null;
			try
			{
				container = menu["BackgroundContainer"];
			}
			catch (err:*)
			{
				container = null;
			};
			if (!container && m_host && m_host.safeReadProp)
			{
				container = m_host.safeReadProp(menu, ["BackgroundContainer", "m_backgroundContainer"]);
			};
			if (container)
			{
				if (m_filePath && !m_previewId)
				{
					paintFile(container);
				}
				else
				{
					ensureAndPaint(paintId, container, "space");
				};
			};
		}

		/** Picker sits on top of character select. Special must not enter Chip.checkControls. */
		private function onChipBack(ctx:Object):void
		{
			if (!ctx || !m_awaitingPick)
			{
				return;
			};
			if (!isStageSelectOnscreen())
			{
				clearPickState();
				return;
			};
			ctx["cancel"] = true;
		}

		private function onGesture(ctx:Object):void
		{
			var chords:Array;
			var stageId:String;
			if (!ctx)
			{
				return;
			};
			chords = (ctx.chords as Array) || [];
			/* Temporarily disabled: Special on gamepad to cancel menu background picker.
			if (m_awaitingPick && chordHas(chords, "SPECIAL")
				&& !chordHas(chords, "GRAB") && !chordHas(chords, "SHIELD") && !chordHas(chords, "TAUNT"))
			{
				ctx.cancel = true;
				ctx.consume = true;
				cancelMenuPick();
				return;
			};
			*/
			if (!chordHas(chords, "TAUNT") || !chordHas(chords, "SHIELD"))
			{
				return;
			};
			stageId = resolveStageId(ctx);
			if (!stageId || stageId == "random")
			{
				return;
			};
			ctx.cancel = true;
			ctx.consume = true;
			setStageId(stageId, true);
			notify("Menu BG: " + stageDisplayName(stageId));
			playSfx("menu_selectstage");
			registerMenu();
		}

		private function onStageSelectPick(ctx:Object):void
		{
			var stageId:String;
			if (!ctx || !m_awaitingPick)
			{
				return;
			};
			if (!isStageSelectOnscreen())
			{
				clearPickState();
				return;
			};
			stageId = resolveStageId(ctx);
			if (!stageId && ctx["stageId"])
			{
				stageId = String(ctx["stageId"]);
			};
			if (!stageId || stageId == "random")
			{
				return;
			};
			if (m_hubPick)
			{
				ctx.cancel = true;
				ctx.consume = true;
				saveMenuStage(stageId);
				return;
			};
			m_awaitingPick = false;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", false);
				}
				catch (flagErr:*)
				{
				};
			};
			setStageId(stageId, true);
			notify("Menu BG: " + stageDisplayName(stageId));
			playSfx("menu_selectstage");
			registerMenu();
			ctx.cancel = true;
			ctx.consume = true;
			leaveStageSelectToModMenu();
		}

		private function onMenuReady(e:*):void
		{
			registerMenu();
		}

		private function registerMenu():void
		{
			var label:String;
			if (!m_host)
			{
				return;
			};
			label = m_stageId
				? ("Menu BG: " + stageDisplayName(m_stageId))
				: "Menu Background";
			try
			{
				m_host.emit("mod_menu.register", {
					"id": "menu_background",
					"label": label,
					"section": "Essentials",
					"notes": "Select to open Stage Select. Attack locks that stage as the menu backdrop; B returns to Mod Menu. TAUNT+SHIELD also works on Stage Select.",
					"onSelect": beginMenuPick
				});
			}
			catch (err:*)
			{
			};
		}

		private function beginMenuPick():void
		{
			var MC:*;
			var menu:*;
			m_awaitingPick = true;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", true);
				}
				catch (flagErr:*)
				{
				};
			};
			notify("Pick a stage to use as background");
			try
			{
				var MM:* = EngineRefs.MultiplayerManager;
				if (MM && MM["notify"])
				{
					MM["notify"]("Pick a stage to use as background");
				};
			}
			catch (nErr:*)
			{
			};
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["stageSelectMenu"] : null;
				if (menu && menu["show"] is Function)
				{
					menu["show"]();
				};
			}
			catch (err:*)
			{
			};
			armPickPoll();
		}

		private function cancelMenuPick():void
		{
			if (!m_awaitingPick)
			{
				return;
			};
			m_awaitingPick = false;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", false);
				}
				catch (flagErr:*)
				{
				};
			};
			disarmPickPoll();
			EngineRefs.gameLog("[menu_background] special back");
			playSfx("menu_back");
			leaveStageSelectToModMenu();
		}

		private function leaveStageSelectToModMenu():void
		{
			var MC:*;
			var menu:*;
			disarmPickPoll();
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["stageSelectMenu"] : null;
				if (menu && menu["isOnscreen"] is Function && menu["isOnscreen"]()
					&& menu["removeSelf"] is Function)
				{
					menu["removeSelf"]();
				};
			}
			catch (err:*)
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

		private function armPickPoll():void
		{
			var st:*;
			disarmPickPoll();
			st = gameStage();
			if (!st)
			{
				return;
			};
			st.addEventListener(Event.ENTER_FRAME, onPickPoll, false, 0, true);
		}

		private function disarmPickPoll():void
		{
			var st:*;
			st = gameStage();
			if (st)
			{
				try
				{
					st.removeEventListener(Event.ENTER_FRAME, onPickPoll);
				}
				catch (err:*)
				{
				};
			};
		}

		private function onPickPoll(e:Event):void
		{
			var SD:Class;
			var list:*;
			var i:int;
			var c:*;
			if (!m_awaitingPick)
			{
				disarmPickPoll();
				return;
			};
			try
			{
				SD = EngineRefs.SaveData as Class;
				list = SD ? SD["Controllers"] : null;
				if (!list)
				{
					return;
				};
				i = 0;
				while (i < list.length)
				{
					c = list[i];
					i++;
					if (!c || !(c["IsDown"] is Function))
					{
						continue;
					};
					if (!Boolean(c["IsDown"](c["_BUTTON1"])))
					{
						m_backUp = true;
					};
					/* Temporarily disabled: Special on gamepad to cancel menu background picker.
					if (m_backUp && Boolean(c["IsDown"](c["_BUTTON1"]))
						&& !Boolean(c["IsDown"](c["_BUTTON2"]))
						&& !Boolean(c["IsDown"](c["_GRAB"]))
						&& !Boolean(c["IsDown"](c["_SHIELD"])))
					{
						cancelMenuPick();
						return;
					};
					*/
				};
			}
			catch (err:*)
			{
			};
		}

		private function onApplyMenuBackground(menu:*, id:*, container:*):void
		{
			var paintId:String;
			if (m_matchSuspended || isIntroOrDisclaimer(menu))
			{
				defaultMenuBg(id, container);
				return;
			};
			if (m_filePath)
			{
				m_pendingMenu = menu;
				m_pendingContainer = container;
				paintFile(container);
				return;
			};
			paintId = paintIdFor(menu);
			if (!paintId || paintId == "default" || !container)
			{
				defaultMenuBg(id || "space", container);
				return;
			};
			m_pendingMenu = menu;
			m_pendingContainer = container;
			ensureAndPaint(paintId, container, id);
		}

		private function ensureAndPaint(stageId:String, container:*, fallbackId:*):void
		{
			var RM:*;
			var known:Boolean;
			var mustLoad:Boolean;
			if (m_matchSuspended)
			{
				defaultMenuBg(fallbackId, container);
				return;
			};
			stageId = trimKnownStageId(stageId);
			known = false;
			try
			{
				RM = EngineRefs.ResourceManager;
				if (RM && RM.getResourceByID(stageId, true))
				{
					known = true;
				}
				else if (RM && RM.getResourceByID(stageId, false))
				{
					known = true;
				};
			}
			catch (knownErr:*)
			{
				known = true;
			};
			if (!known)
			{
				if (m_skipLogged != stageId)
				{
					m_skipLogged = stageId;
					EngineRefs.gameLog("[menu_background] skip unknown stage " + stageId);
				};
				if (m_stageId == stageId)
				{
					m_stageId = null;
					if (m_host)
					{
						try
						{
							m_host.saveExtSet(SAVE_KEY, null);
						}
						catch (clearErr:*)
						{
						};
					};
				};
				defaultMenuBg(fallbackId, container);
				return;
			};
			if (!m_host || !m_host.ensureResourcesLoaded)
			{
				defaultMenuBg(fallbackId, container);
				return;
			};
			pinMenuBackgroundStage(stageId);
			if (showCached(stageId, container))
			{
				return;
			};
			mustLoad = true;
			try
			{
				RM = EngineRefs.ResourceManager;
				mustLoad = !RM || !RM.getResourceByID(stageId, true);
			}
			catch (loadedErr:*)
			{
				mustLoad = true;
			};
			// Already in memory — paint without another ensure pass (MENU_SHOW was
			// re-queuing the same stage dozens of times per session).
			if (!mustLoad)
			{
				/* Same stage already on screen — move the clip, do not load or rebuild. */
				if (m_paintedId == stageId && containerHasLiveClips(container))
				{
					return;
				};
				if (m_paintedId == stageId && reparentLiveClips(container))
				{
					m_pendingContainer = container;
					return;
				};
				finishPaint(stageId, container, fallbackId, false);
				return;
			};
			m_host.ensureResourcesLoaded([stageId], function():void
			{
				finishPaint(stageId, container, fallbackId, mustLoad);
			}, function():void
			{
				if (!m_matchSuspended)
				{
					defaultMenuBg(fallbackId, container);
				};
			});
		}

		/** battlefield22 is battlefield2. Extra trailing digits are not a different stage. */
		private function trimKnownStageId(stageId:String):String
		{
			var RM:*;
			var cut:String;
			var ch:String;
			if (!stageId || stageId.length == 0)
			{
				return stageId;
			};
			try
			{
				RM = EngineRefs.ResourceManager;
			}
			catch (rmErr:*)
			{
				return stageId;
			};
			if (stageResourceKnown(RM, stageId))
			{
				return stageId;
			};
			cut = stageId;
			while (cut.length > 1)
			{
				ch = cut.charAt(cut.length - 1);
				if (ch < "0" || ch > "9")
				{
					break;
				};
				cut = cut.substr(0, cut.length - 1);
				if (!stageResourceKnown(RM, cut))
				{
					continue;
				};
				EngineRefs.gameLog("[menu_background] stage id " + stageId + " -> " + cut);
				if (m_stageId == stageId)
				{
					m_stageId = cut;
					if (m_host)
					{
						try
						{
							m_host.saveExtSet(SAVE_KEY, cut);
						}
						catch (saveErr:*)
						{
						};
					};
				};
				return cut;
			};
			return stageId;
		}

		private function stageResourceKnown(RM:*, stageId:String):Boolean
		{
			if (!RM || !stageId)
			{
				return false;
			};
			try
			{
				if (RM.getResourceByID(stageId, true))
				{
					return true;
				};
				if (RM.getResourceByID(stageId, false))
				{
					return true;
				};
			}
			catch (err:*)
			{
				return true;
			};
			return false;
		}

		/** A stage file can finish loading a frame before its camera clips exist. */
		private function finishPaint(stageId:String, container:*, fallbackId:*, allowRetry:Boolean):void
		{
			var painted:Boolean;
			if (m_matchSuspended)
			{
				return;
			};
			painted = paintStageBackgrounds(stageId, container);
			if (painted)
			{
				EngineRefs.gameLog("[menu_background] paint id=" + stageId + " via=live");
			};
			if (allowRetry)
			{
				schedulePaintRetry(stageId, container, fallbackId);
				return;
			};
			if (!painted)
			{
				defaultMenuBg(fallbackId, container);
				return;
			};
			m_paintedId = stageId;
		}

		private function schedulePaintRetry(stageId:String, container:*, fallbackId:*):void
		{
			var root:*;
			cancelPaintRetry();
			root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			if (!root)
			{
				defaultMenuBg(fallbackId, container);
				return;
			};
			m_paintRetry = function(e:Event):void
			{
				cancelPaintRetry();
				EngineRefs.gameLog("[menu_background] repaint id=" + stageId);
				finishPaint(stageId, container, fallbackId, false);
			};
			root.addEventListener(Event.ENTER_FRAME, m_paintRetry, false, 0, true);
		}

		private function cancelPaintRetry():void
		{
			var root:*;
			if (m_paintRetry == null)
			{
				return;
			};
			root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			if (root)
			{
				root.removeEventListener(Event.ENTER_FRAME, m_paintRetry);
			};
			m_paintRetry = null;
		}

		private function paintStageBackgrounds(stageId:String, container:*):Boolean
		{
			var RM:*;
			var Utils:*;
			var res:*;
			var cam:Object;
			var arr:Array;
			var i:int;
			var entry:Object;
			var linkage:String;
			var clip:MovieClip;
			var child:*;
			var previous:Array;
			var t0:int;
			if (!container || m_matchSuspended)
			{
				return false;
			};
			try
			{
				Utils = EngineRefs.Utils;
			}
			catch (uErr:*)
			{
				Utils = null;
			};
			previous = collectStageEntries();
			t0 = getTimer();
			try
			{
				RM = EngineRefs.ResourceManager;
				res = RM.getResourceByID(stageId, true);
				if (!res)
				{
					return false;
				};
				cam = res.getProp("camera") as Object;
				arr = cam && cam.backgrounds is Array ? cam.backgrounds as Array : null;
				var useFull:Boolean = effectiveFullStage();
				if (arr && arr.length > 0)
				{
					m_liveClips = [];
					i = 0;
					while (i < arr.length)
					{
						entry = arr[i];
						i++;
						if (!entry)
						{
							continue;
						};
						linkage = String(entry.linkage_id || entry.linkage || "");
						if (!linkage)
						{
							continue;
						};
						clip = RM.getLibraryMC(linkage) as MovieClip;
						if (!clip)
						{
							continue;
						};
						// PSB: foreground camera layers stay hidden on menus in Camera BG mode;
						// Full Stage mode shows all layers (including foreground + world stage movieclips).
						if (entry.foreground && !useFull)
						{
							clip.visible = false;
						};
						container.addChild(clip);
						m_liveClips.push(clip);
						if (Utils)
						{
							try
							{
								Utils.recursiveMovieClipPlay(clip, true, true);
							}
							catch (playErr:*)
							{
							};
						};
					};
					if (useFull)
					{
						mountFullStageLayers(stageId, RM, container, Utils);
					};
					m_pendingContainer = container;
					if (m_liveClips.length < 1)
					{
						return false;
					};
					bootStageStub(stageId, res, container);
					EngineRefs.gameLog("[menu_background] stage id " + stageId + (useFull ? " mode=full" : ""));
					afterPaint(stageId, previous, t0);
					return true;
				};
				if (useFull)
				{
					m_liveClips = [];
					mountFullStageLayers(stageId, RM, container, Utils);
					if (m_liveClips.length > 0)
					{
						m_pendingContainer = container;
						bootStageStub(stageId, res, container);
						EngineRefs.gameLog("[menu_background] stage id " + stageId + " mode=full-only");
						afterPaint(stageId, previous, t0);
						return true;
					};
				};
				// 0.9b: no beta camera.backgrounds — clips live on the stage MC.
				if (paintNineBBackgrounds(stageId, res, container, Utils))
				{
					afterPaint(stageId, previous, t0);
					return true;
				};
				return false;
			}
			catch (err:*)
			{
				trace("[menu_background] paint failed: " + err);
			};
			return false;
		}

		/**
		 * 0.9b menu / SHIELD preview: stage file cameraParameters → clips.
		 * Do not boot MenuBgStageStub (match overlay path can #1010 on 9b).
		 */
		private function paintNineBBackgrounds(
			stageId:String, res:*, container:*, Utils:*):Boolean
		{
			var MH:*;
			var clips:*;
			var i:int;
			var clip:MovieClip;
			if (!res || !res.MC || !container)
			{
				return false;
			};
			try
			{
				MH = EngineRefs.ModHost;
			}
			catch (mhErr:*)
			{
				MH = null;
			};
			if (!MH || !(MH.door is Function))
			{
				return false;
			};
			clips = MH.door("v09b.backgroundClips", [res.MC], null);
			if (!(clips is Array) || (clips as Array).length < 1)
			{
				return false;
			};
			m_liveClips = [];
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
					clip.mouseEnabled = false;
					clip.mouseChildren = false;
					container.addChild(clip);
					m_liveClips.push(clip);
					if (Utils)
					{
						try
						{
							Utils.recursiveMovieClipPlay(clip, true, true);
						}
						catch (playErr:*)
						{
						};
					};
				}
				catch (placeErr:*)
				{
					EngineRefs.gameLog(
						"[menu_background] v09b place err=" + placeErr);
				};
			};
			m_pendingContainer = container;
			if (m_liveClips.length < 1)
			{
				return false;
			};
			EngineRefs.gameLog(
				"[menu_background] stage id " + stageId
				+ " via=v09b n=" + m_liveClips.length);
			return true;
		}

		/**
		 * PSB: after camera BG clips are on the menu, run the stage class so scripted
		 * layers (hearts/clouds/weather) attach to getCameraBackgrounds()[0].mc.
		 */
		private function bootStageStub(stageId:String, res:*, container:*):void
		{
			var stageClass:Class;
			var bgList:Array;
			var i:int;
			var weather:MovieClip;
			if (!res || m_matchSuspended)
			{
				return;
			};
			try
			{
				stageClass = res.getProp("stage") as Class;
			}
			catch (propErr:*)
			{
				stageClass = null;
			};
			if (!stageClass)
			{
				return;
			};
			bgList = [];
			i = 0;
			while (i < m_liveClips.length)
			{
				bgList.push({"mc": m_liveClips[i]});
				i++;
			};
			try
			{
				if (m_stub)
				{
					m_stub.dispose();
					m_stub = null;
				};
				m_stub = new MenuBgStageStub();
				m_stub.setCameraBackgrounds(bgList);
				m_stub.initStageClass(stageClass, stageId);
				weather = m_stub.getWeatherMC();
				if (weather && container)
				{
					layoutMenuWeather(weather, container);
					container.addChild(weather);
					if (m_liveClips.indexOf(weather) < 0)
					{
						m_liveClips.push(weather);
					};
				};
			}
			catch (stubErr:*)
			{
				trace("[menu_background] stage stub failed: " + stubErr);
				try
				{
					if (m_stub)
					{
						m_stub.dispose();
					};
				}
				catch (e:*)
				{
				};
				m_stub = null;
			};
		}

		/**
		 * Menu submenu origin is screen-center; RainWeather spawns in stage space (0..W).
		 * Offset weather so rain covers the full viewport instead of only the right half.
		 */
		private function layoutMenuWeather(weather:MovieClip, container:*):void
		{
			var MainCls:*;
			var w:Number;
			var h:Number;
			if (!weather)
			{
				return;
			};
			w = 853;
			h = 480;
			try
			{
				MainCls = EngineRefs.Main;
				if (MainCls)
				{
					w = Number(MainCls["Width"]) || w;
					h = Number(MainCls["Height"]) || h;
				};
			}
			catch (err:*)
			{
			};
			weather.x = -w * 0.5;
			weather.y = -h * 0.5;
			weather.visible = true;
		}

		private function defaultMenuBg(id:*, container:*):void
		{
			var RM:*;
			var clip:*;
			if (!container || !id)
			{
				return;
			};
			stopMedia();
			try
			{
				while (container.numChildren > 0)
				{
					container.removeChildAt(0);
				};
			}
			catch (clearErr:*)
			{
			};
			try
			{
				RM = EngineRefs.ResourceManager;
				clip = RM.getLibraryMC("menu_bg_" + id);
				if (clip)
				{
					container.addChild(clip);
				}
				else
				{
					EngineRefs.gameLog("[menu_background] space fail id=" + id);
				};
			}
			catch (err:*)
			{
			};
		}

		private function setStageId(stageId:String, persist:Boolean):void
		{
			m_stageId = stageId && stageId.length > 0 ? stageId : null;
			m_preloadKicked = false;
			pinMenuBackgroundStage(m_stageId);
			preloadMenuBackgroundStage();
			if (persist && m_host)
			{
				try
				{
					m_host.saveExtSet(SAVE_KEY, m_stageId);
				}
				catch (err:*)
				{
				};
			};
			reapplyLiveMenus();
		}

		private function onPreviewEvent(e:*):void
		{
			var data:Object;
			var id:String;
			data = (e && e.data) ? e.data : e;
			id = (data && data.stageId) ? String(data.stageId) : null;
			if (id == "null")
			{
				id = null;
			};
			m_previewId = id && id.length > 0 ? id : null;
			reapplyLiveMenus();
		}

		private function onClearPreviewEvent(e:*):void
		{
			if (!m_previewId)
			{
				return;
			};
			m_previewId = null;
			reapplyLiveMenus();
		}

		private function isStageSelectMenu(menu:*):Boolean
		{
			var name:String;
			var MC:*;
			if (!menu)
			{
				return (false);
			};
			try
			{
				MC = EngineRefs.MenuController;
				if (MC && MC["stageSelectMenu"] == menu)
				{
					return (true);
				};
			}
			catch (mcErr:*)
			{
			};
			try
			{
				name = getQualifiedClassName(menu);
				if (name && name.indexOf("StageSelectMenu") >= 0)
				{
					return (true);
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function paintIdFor(menu:*):String
		{
			if (m_previewId && isStageSelectMenu(menu))
			{
				return (m_previewId);
			};
			return (m_stageId);
		}

		private function reapplyLiveMenus():void
		{
			var MC:*;
			var names:Array;
			var i:int;
			var menu:*;
			var container:*;
			var MH:*;
			var paintId:String;
			if (m_matchSuspended)
			{
				return;
			};
			try
			{
				MH = EngineRefs.ModHost;
				if (MH && MH["getSessionFlag"] is Function
					&& Boolean(MH["getSessionFlag"]("music_player.overlay", false)))
				{
					return;
				};
			}
			catch (overlayErr:*)
			{
			};
			try
			{
				MC = EngineRefs.MenuController;
				if (!MC)
				{
					return;
				};
				// Paint onscreen menus only (title / main / vault / solo / …) — not intros.
				names = ["mainMenu", "titleMenu", "CurrentCharacterSelectMenu", "vsMenu", "soloMenu", "optionsMenu", "stageSelectMenu", "vaultMenu", "onlineMenu", "groupMenu", "rulesMenu", "dataMenu"];
				i = 0;
				while (i < names.length)
				{
					try
					{
						menu = MC[names[i]];
					}
					catch (nameErr:*)
					{
						menu = null;
					};
					i++;
					if (!menu || isIntroOrDisclaimer(menu))
					{
						continue;
					};
					try
					{
						if (menu["isOnscreen"] is Function && !menu["isOnscreen"]())
						{
							continue;
						};
					}
					catch (screenErr:*)
					{
					};
					container = null;
					try
					{
						container = menu["BackgroundContainer"];
					}
					catch (pubErr:*)
					{
						container = null;
					};
					if (!container && m_host && m_host.safeReadProp)
					{
						container = m_host.safeReadProp(menu, ["BackgroundContainer", "m_backgroundContainer"]);
					};
					if (!container)
					{
						continue;
					};
					if (m_filePath && !m_previewId)
					{
						paintFile(container);
					}
					else
					{
						paintId = paintIdFor(menu);
						if (paintId)
						{
							ensureAndPaint(paintId, container, "space");
						}
					else
					{
						try
						{
							while (container.numChildren > 0)
							{
								container.removeChildAt(0);
							};
						}
						catch (e:*)
						{
						};
						defaultMenuBg("space", container);
						};
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function loadSettings():void
		{
			var fromInfo:String;
			var saved:String;
			var savedStamp:String;
			fromInfo = readInfoStageId();
			if (m_host)
			{
				try
				{
					saved = m_host.saveExtGet(SAVE_KEY, null) as String;
					savedStamp = m_host.saveExtGet(SAVE_STAMP_KEY, null) as String;
				}
				catch (err:*)
				{
				};
			};
			if (saved == "default")
			{
				m_stageId = null;
			}
			else if (saved && savedStamp == m_lastInfoStamp)
			{
				m_stageId = saved;
			}
			else if (saved)
			{
				m_stageId = saved;
			}
			else
			{
				m_stageId = fromInfo;
				saveInfoStamp();
			};
			trace("[menu_background] loadSettings stage=" + m_stageId + " info=" + fromInfo + " saved=" + saved + " stampMatch=" + (savedStamp == m_lastInfoStamp));
			try
			{
				m_filePath = m_host ? (m_host.saveExtGet(SAVE_FILE_KEY, null) as String) : null;
				if (!m_filePath || m_filePath.length == 0)
				{
					m_filePath = null;
				};
			}
			catch (fileErr:*)
			{
				m_filePath = null;
			};
		}

		private function onHubPick(e:*):void
		{
			var MC:*;
			var menu:*;
			m_hubPick = true;
			m_awaitingPick = true;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", true);
				}
				catch (flagErr:*)
				{
				};
			};
			m_backUp = false;
			m_previewId = m_stageId;
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["stageSelectMenu"] : null;
				if (menu && menu["show"] is Function)
				{
					menu["show"]();
					EngineRefs.gameLog("[menu_background] screen=stage via=hub-row");
				}
				else
				{
					EngineRefs.gameLog("[menu_background] screen=stage via=hub-row fail=no-menu");
				};
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[menu_background] screen=stage via=hub-row fail=" + err);
			};
			EngineRefs.gameLog("[menu_background] chrome=stage-bar");
		}

		private function saveMenuStage(stageId:String):void
		{
			dropUploadedFile();
			m_filePath = null;
			m_previewId = null;
			m_stageId = stageId && stageId.length > 0 ? stageId : null;
			pinMenuBackgroundStage(m_stageId);
			if (m_host)
			{
				try
				{
					m_host.saveExtSet(SAVE_FILE_KEY, "");
					m_host.saveExtSet(SAVE_KEY, m_stageId ? m_stageId : "default");
				}
				catch (err:*)
				{
					EngineRefs.gameLog("[menu_background] pick fail=save " + err);
					return;
				};
			};
			EngineRefs.gameLog("[menu_background] pick id=" + (m_stageId ? m_stageId : "default") + " persist=1");
			if (!m_stageId)
			{
				reapplyLiveMenus();
				return;
			};
			paintStageSelect();
		}

		private function onStageEvent(e:*):void
		{
			var data:Object;
			var id:String;
			data = e && e.data ? e.data : null;
			id = data && data.stageId ? String(data.stageId) : "";
			if (!id)
			{
				return;
			};
			saveMenuStage(id);
		}

		private function dropUploadedFile():void
		{
			var file:File;
			stopMedia();
			if (!m_filePath || m_filePath.toLowerCase().indexOf("menu-bg") < 0)
			{
				return;
			};
			try
			{
				file = new File(m_filePath);
				if (file.exists)
				{
					file.deleteFile();
				};
			}
			catch (err:*)
			{
			};
			m_filePath = null;
		}

		private function paintStageSelect():void
		{
			var MC:*;
			var menu:*;
			var container:*;
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["stageSelectMenu"] : null;
				container = menu ? menu["BackgroundContainer"] : null;
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[menu_background] pick fail=paint " + err);
				return;
			};
			if (!container)
			{
				EngineRefs.gameLog("[menu_background] pick fail=no-container");
				return;
			};
			if (m_filePath)
			{
				m_pendingMenu = menu;
				m_pendingContainer = container;
				paintFile(container);
				return;
			};
			if (m_stageId)
			{
				ensureAndPaint(m_stageId, container, "space");
				return;
			};
			defaultMenuBg("space", container);
		}

		private function effectiveFullStage():Boolean
		{
			if (m_previewId && m_host && m_host.getSessionFlag is Function)
			{
				try
				{
					return Boolean(m_host.getSessionFlag("camera_background.fullStage", false));
				}
				catch (e:*) {}
			};
			return m_fullStage;
		}

		private function onCamFullStagePreview(e:*):void
		{
			if (m_previewId && m_pendingContainer)
			{
				m_paintedId = null;
				ensureAndPaint(m_previewId, m_pendingContainer, "space");
			};
		}

		private function onSetFullStage(e:*):void
		{
			var data:Object = (e && e.data) ? e.data : null;
			var next:Boolean = Boolean(data && data.full);
			m_fullStage = next;
			try
			{
				if (m_host)
				{
					m_host.setSaveData(SAVE_FULL_KEY, m_fullStage);
					if (m_host.setSessionFlag is Function)
						m_host.setSessionFlag("menu_background.fullStage", m_fullStage);
				};
			}
			catch (err:*)
			{
			};
			EngineRefs.gameLog("[menu_background] setFullStage=" + m_fullStage);
			// Re-paint the live menu background immediately so the user sees the change
			m_paintedId = null;
			var targetId:String = m_previewId || m_stageId;
			if (targetId && m_pendingContainer)
			{
				ensureAndPaint(targetId, m_pendingContainer, "space");
			};
		}

		private function mountFullStageLayers(stageId:String, RM:*, container:*, Utils:*):void
		{
			var stageMc:MovieClip;
			var i:int;
			var child:*;
			var cname:String;
			try
			{
				stageMc = RM.getLibraryMC("stage_" + stageId) as MovieClip;
			}
			catch (e:*)
			{
				stageMc = null;
			};
			if (!stageMc)
			{
				return;
			};
			stageMc.mouseEnabled = false;
			stageMc.mouseChildren = false;
			// Hide collision/boundary/spawn/ledge/camera guide layers inside stage MC
			try
			{
				for (i = 0; i < stageMc.numChildren; i++)
				{
					child = stageMc.getChildAt(i);
					if (!child) continue;
					cname = String(child.name || "").toLowerCase();
					if (cname.indexOf("collision") >= 0 || cname.indexOf("boundary") >= 0
						|| cname.indexOf("bounds") >= 0 || cname.indexOf("mask") >= 0
						|| cname.indexOf("ledge") >= 0 || cname.indexOf("spawn") >= 0
						|| cname.indexOf("death") >= 0 || cname.indexOf("blast") >= 0
						|| cname.indexOf("kill") >= 0 || cname.indexOf("hitbox") >= 0
						|| cname.indexOf("hurtbox") >= 0 || cname.indexOf("trigger") >= 0
						|| cname.indexOf("sensor") >= 0 || cname.indexOf("cam") == 0
						|| cname.indexOf("plat") == 0 || cname.indexOf("wall") >= 0
						|| cname.indexOf("floor") >= 0 || cname.indexOf("ceiling") >= 0
						|| cname.indexOf("terrain") >= 0 || cname.indexOf("respawn") >= 0
						|| cname.indexOf("guide") >= 0 || cname == "p1" || cname == "p2"
						|| cname == "p3" || cname == "p4")
					{
						child.visible = false;
					};
				};
			}
			catch (cErr:*) {}
			// Compute tight opaque visual bounds (ignores alpha==0 guides & empty clips)
			try
			{
				var minX:Number = 1e9;
				var minY:Number = 1e9;
				var maxX:Number = -1e9;
				var maxY:Number = -1e9;
				var hasBounds:Boolean = false;
				for (i = 0; i < stageMc.numChildren; i++)
				{
					child = stageMc.getChildAt(i);
					if (!child || !child.visible || child.alpha < 0.05) continue;
					var cb:Rectangle = child.getBounds(stageMc);
					if (!cb || cb.width < 2 || cb.height < 2) continue;
					if (cb.x < minX) minX = cb.x;
					if (cb.y < minY) minY = cb.y;
					if (cb.x + cb.width > maxX) maxX = cb.x + cb.width;
					if (cb.y + cb.height > maxY) maxY = cb.y + cb.height;
					hasBounds = true;
				};
				if (hasBounds)
				{
					var rect:Rectangle = new Rectangle(minX, minY, maxX - minX, maxY - minY);
					if (rect.width > 10 && rect.height > 10)
					{
						try
						{
							var bmd:BitmapData = new BitmapData(256, 256, true, 0x00000000);
							var bs:Number = Math.min(254 / rect.width, 254 / rect.height);
							var mat:Matrix = new Matrix();
							mat.translate(-rect.x, -rect.y);
							mat.scale(bs, bs);
							mat.translate(1, 1);
							bmd.draw(stageMc, mat, null, null, null, false);
							var px:Rectangle = bmd.getColorBoundsRect(0xFF000000, 0x00000000, false);
							bmd.dispose();
							if (px && px.width > 4 && px.height > 4)
							{
								rect = new Rectangle(
									rect.x + (px.x - 1) / bs,
									rect.y + (px.y - 1) / bs,
									px.width / bs,
									px.height / bs
								);
							};
						}
						catch (bmdErr:*) {}
						// Fill / cover the full 853x480 menu viewport cleanly with overscan
						var sc:Number = Math.max(880 / rect.width, 500 / rect.height);
						if (sc > 5.0) sc = 5.0;
						if (sc < 0.25) sc = 0.25;
						stageMc.scaleX = sc;
						stageMc.scaleY = sc;
						stageMc.x = -(rect.x + rect.width * 0.5) * sc;
						stageMc.y = -(rect.y + rect.height * 0.5) * sc;
					};
				};
			}
			catch (bErr:*) {}
			container.addChild(stageMc);
			m_liveClips.push(stageMc);
			if (Utils)
			{
				try { Utils.recursiveMovieClipPlay(stageMc, true, true); } catch (pErr:*) {}
			};
		}

		private function showPickBar():void
		{
			var st:*;
			hidePickBar();
			st = gameStage();
			if (!st)
			{
				return;
			};
			m_pickBar = new Sprite();
			addPickButton("Confirm", 80, onPickConfirm);
			addPickButton("Cancel", 220, onPickCancel);
			addPickButton("Default", 360, onPickDefault);
			addPickButton("Upload", 500, onPickUpload);
			m_pickBar.y = 430;
			st.addChild(m_pickBar);
		}

		private function addPickButton(label:String, x:int, click:Function):void
		{
			var btn:Sprite;
			var tf:TextField;
			btn = new Sprite();
			btn.graphics.beginFill(0x3A3A48);
			btn.graphics.drawRoundRect(0, 0, 120, 28, 8);
			btn.graphics.endFill();
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 14, 0xFFFFFF, true);
			tf.text = label;
			tf.x = 8;
			tf.y = 4;
			tf.width = 104;
			tf.height = 22;
			tf.mouseEnabled = false;
			btn.addChild(tf);
			btn.x = x;
			btn.buttonMode = true;
			btn.addEventListener(MouseEvent.CLICK, click);
			m_pickBar.addChild(btn);
		}

		private function hidePickBar():void
		{
			if (m_pickBar && m_pickBar.parent)
			{
				m_pickBar.parent.removeChild(m_pickBar);
			};
			m_pickBar = null;
		}

		private function finishHubPick():void
		{
			m_hubPick = false;
			m_awaitingPick = false;
			if (m_host && m_host.setSessionFlag is Function)
			{
				try
				{
					m_host.setSessionFlag("menu_background.blockSpecialBack", false);
				}
				catch (flagErr:*)
				{
				};
			};
			m_previewId = null;
			hidePickBar();
			leaveStageSelectToModMenu();
		}

		private function onPickConfirm(e:MouseEvent):void
		{
			if (m_previewId)
			{
				m_filePath = null;
				if (m_host)
				{
					m_host.saveExtSet(SAVE_FILE_KEY, null);
				};
				setStageId(m_previewId, true);
			};
			finishHubPick();
		}

		private function onPickCancel(e:MouseEvent):void
		{
			m_previewId = null;
			reapplyLiveMenus();
			finishHubPick();
		}

		private function onPickDefault(e:* = null):void
		{
			saveMenuStage(null);
		}

		private function onPickUpload(e:* = null):void
		{
			var picked:File;
			picked = new File();
			picked.addEventListener(Event.SELECT, function (ev:Event):void
			{
				var src:File = ev.target as File;
				var dest:File;
				if (!src)
				{
					return;
				};
				dest = File.applicationStorageDirectory.resolvePath("menu-bg/" + src.name);
				try
				{
					dest.parent.createDirectory();
					src.copyTo(dest, true);
				}
				catch (copyErr:*)
				{
					return;
				};
				m_filePath = dest.nativePath;
				m_previewId = null;
				m_stageId = null;
				if (m_host)
				{
					m_host.saveExtSet(SAVE_FILE_KEY, m_filePath);
					m_host.saveExtSet(SAVE_KEY, "default");
				};
				pinMenuBackgroundStage(null);
				paintStageSelect();
				EngineRefs.gameLog("[menu_background] pick file=1 persist=1");
			});
			picked.browseForOpen("Menu background", [new FileFilter("Image or video", "*.png;*.jpg;*.jpeg;*.gif;*.mp4;*.flv")]);
		}

		private function stopMedia():void
		{
			if (m_mediaRoot)
			{
				try
				{
					m_mediaRoot.removeEventListener(Event.ENTER_FRAME, onGifFrame);
				}
				catch (err:*)
				{
				};
			};
			m_mediaRoot = null;
			m_gifFrames = null;
			m_gifBitmap = null;
			if (m_net)
			{
				try
				{
					m_net.removeEventListener(NetStatusEvent.NET_STATUS, onNetLoop);
					m_net.close();
				}
				catch (netErr:*)
				{
				};
			};
			m_net = null;
			if (m_netConn)
			{
				try
				{
					m_netConn.close();
				}
				catch (connErr:*)
				{
				};
			};
			m_netConn = null;
		}

		private function paintFile(container:*):void
		{
			var file:File;
			var lower:String;
			var loader:Loader;
			var video:Video;
			var stream:FileStream;
			var bytes:ByteArray;
			var frames:Array;
			var bitmap:Bitmap;
			if (!m_filePath)
			{
				return;
			};
			file = new File(m_filePath);
			if (!file.exists)
			{
				return;
			};
			lower = m_filePath.toLowerCase();
			if (m_fileBitmap && m_fileBitmap.bitmapData && m_fileBitmapPath == m_filePath
				&& lower.indexOf(".mp4") < 0 && lower.indexOf(".flv") < 0 && lower.indexOf(".gif") < 0)
			{
				attachFileBitmap(container);
				EngineRefs.gameLog("[menu_background] picture reuse");
				return;
			};
			stopMedia();
			try
			{
				while (container.numChildren > 0)
				{
					container.removeChildAt(0);
				};
			}
			catch (clearErr:*)
			{
			};
			if (lower.indexOf(".mp4") >= 0 || lower.indexOf(".flv") >= 0)
			{
				video = new Video(853, 480);
				video.x = -426;
				video.y = -240;
				m_netConn = new NetConnection();
				m_netConn.connect(null);
				m_net = new NetStream(m_netConn);
				m_net.soundTransform = new SoundTransform(0);
				m_net.client = {"onMetaData": function (info:Object):void { }, "onCuePoint": function (info:Object):void { }};
				m_net.addEventListener(NetStatusEvent.NET_STATUS, onNetLoop);
				video.attachNetStream(m_net);
				m_net.play(file.url);
				container.addChild(video);
				return;
			};
			if (lower.indexOf(".gif") >= 0)
			{
				stream = new FileStream();
				bytes = new ByteArray();
				stream.open(file, FileMode.READ);
				stream.readBytes(bytes);
				stream.close();
				frames = StageBackgroundGif.frames(bytes);
				if (frames && frames.length > 0)
				{
					m_gifFrames = frames;
					m_gifIndex = 0;
					m_gifWait = 0;
					bitmap = new Bitmap(frames[0].image);
					bitmap.smoothing = true;
					bitmap.width = 853;
					bitmap.height = 480;
					bitmap.x = -426;
					bitmap.y = -240;
					m_gifBitmap = bitmap;
					container.addChild(bitmap);
					m_mediaRoot = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
					if (m_mediaRoot && frames.length > 1)
					{
						m_mediaRoot.addEventListener(Event.ENTER_FRAME, onGifFrame);
					};
					return;
				};
			};
			loader = new Loader();
			loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function (ev:Event):void
			{
				var bmp:Bitmap = loader.content as Bitmap;
				var copy:Bitmap;
				if (!bmp || !bmp.bitmapData)
				{
					return;
				};
				copy = new Bitmap(bmp.bitmapData.clone());
				copy.smoothing = true;
				copy.width = 853;
				copy.height = 480;
				copy.x = -426;
				copy.y = -240;
				m_fileBitmap = copy;
				m_fileBitmapPath = m_filePath;
				if (loader.parent)
				{
					loader.parent.removeChild(loader);
				};
				attachFileBitmap(container);
				EngineRefs.gameLog("[menu_background] picture load");
			});
			loader.load(new URLRequest(file.url));
			container.addChild(loader);
		}

		private function attachFileBitmap(container:*):void
		{
			if (!m_fileBitmap || !container)
			{
				return;
			};
			try
			{
				while (container.numChildren > 0)
				{
					container.removeChildAt(0);
				};
			}
			catch (clearErr:*)
			{
			};
			if (m_fileBitmap.parent)
			{
				m_fileBitmap.parent.removeChild(m_fileBitmap);
			};
			container.addChild(m_fileBitmap);
		}

		private function onGifFrame(e:Event):void
		{
			var item:Object;
			var delay:int;
			if (!m_gifFrames || m_gifFrames.length < 2 || !m_gifBitmap)
			{
				return;
			};
			item = m_gifFrames[m_gifIndex];
			delay = item && item.delay ? int(item.delay) : 100;
			m_gifWait += 16;
			if (m_gifWait < delay)
			{
				return;
			};
			m_gifWait = 0;
			m_gifIndex = (m_gifIndex + 1) % m_gifFrames.length;
			item = m_gifFrames[m_gifIndex];
			if (item && item.image)
			{
				m_gifBitmap.bitmapData = item.image;
			};
		}

		private function onNetLoop(e:NetStatusEvent):void
		{
			if (e.info && e.info.code == "NetStream.Play.Stop" && m_net)
			{
				try
				{
					m_net.seek(0);
					m_net.resume();
				}
				catch (err:*)
				{
				};
			};
		}

		private function saveInfoStamp():void
		{
			if (!m_host || !m_lastInfoStamp)
			{
				return;
			};
			try
			{
				m_host.saveExtSet(SAVE_STAMP_KEY, m_lastInfoStamp);
			}
			catch (err:*)
			{
			};
		}

		private function menuBackgroundRecord(index:Object):Object
		{
			var mods:Array;
			var i:int;
			var row:Object;
			mods = index && index["Mods"] is Array ? index["Mods"] as Array : null;
			i = 0;
			while (mods && i < mods.length)
			{
				row = mods[i];
				i++;
				if (row && String(row["id"] || "") == "menu_background")
				{
					return (row);
				};
			};
			return (null);
		}

		private function readInfoStageId():String
		{
			var file:File;
			var data:Object;
			var settings:Array;
			var i:int;
			var row:Object;
			var stamp:String;
			try
			{
				file = File.applicationDirectory.resolvePath(INFO_REL);
				if (!file || !file.exists)
				{
					return null;
				};
				stamp = String(file.modificationDate ? file.modificationDate.getTime() : 0) + ":" + file.size;
				m_lastInfoStamp = stamp;
				data = menuBackgroundRecord(JsonFile.read(file));
				settings = data && data["settings"] is Array ? data["settings"] as Array : null;
				i = 0;
				while (settings && i < settings.length)
				{
					row = settings[i];
					i++;
					if (!row || String(row["id"] || "") != "stageId")
					{
						continue;
					};
					return String(row["value"] || "") || null;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private function pollInfo():void
		{
			var file:File;
			var stamp:String;
			var next:String;
			try
			{
				file = File.applicationDirectory.resolvePath(INFO_REL);
				if (!file || !file.exists)
				{
					return;
				};
				stamp = String(file.modificationDate ? file.modificationDate.getTime() : 0) + ":" + file.size;
				if (stamp == m_lastInfoStamp || m_filePath || m_stageId == null)
				{
					return;
				};
				next = readInfoStageId();
				saveInfoStamp();
				if (next != m_stageId)
				{
					m_stageId = next;
					if (m_host)
					{
						try
						{
							m_host.saveExtSet(SAVE_KEY, m_stageId);
						}
						catch (saveErr:*)
						{
						};
					};
					reapplyLiveMenus();
				};
			}
			catch (err:*)
			{
			};
		}

		private function onMatchStart(ctx:Object = null):void
		{
			disarmStage();
		}

		private function armStage():void
		{
			var st:*;
			if (m_armed)
			{
				return;
			};
			st = gameStage();
			if (!st)
			{
				return;
			};
			st.addEventListener(Event.ENTER_FRAME, onFrame, false, 0, true);
			m_armed = true;
		}

		private function disarmStage():void
		{
			var st:*;
			if (!m_armed)
			{
				return;
			};
			st = gameStage();
			if (st)
			{
				try
				{
					st.removeEventListener(Event.ENTER_FRAME, onFrame);
				}
				catch (err:*)
				{
				};
			};
			m_armed = false;
		}

		private function onFrame(e:Event):void
		{
			m_pollAccum++;
			if (m_pollAccum < 90)
			{
				return;
			};
			m_pollAccum = 0;
			pollInfo();
		}

		private function gameStage():*
		{
			var MainCls:Class;
			var root:*;
			try
			{
				MainCls = EngineRefs.Main as Class;
				root = MainCls ? (MainCls["Root"] || MainCls["root"]) : null;
				if (root && root.stage)
				{
					return root.stage;
				};
			}
			catch (err:*)
			{
			};
			return this.stage;
		}

		private function resolveStageId(ctx:Object):String
		{
			var stageId:String;
			stageId = ctx.stageId as String;
			if (!stageId && ctx.hoverTarget && m_host && m_host.safeReadProp)
			{
				stageId = m_host.safeReadProp(ctx.hoverTarget, ["StageID", "stageID", "m_stageID", "id"]) as String;
			};
			if (!stageId && ctx.hoverTarget)
			{
				try
				{
					stageId = String(ctx.hoverTarget.StageID);
				}
				catch (err:*)
				{
				};
			};
			return stageId;
		}

		private function stageDisplayName(stageId:String):String
		{
			var RM:*;
			var mappings:*;
			var meta:Object;
			var stageMap:Object;
			try
			{
				RM = EngineRefs.ResourceManager;
				mappings = RM.getResourceByID("mappings");
				meta = mappings && mappings.getProp("metadata") ? mappings.getProp("metadata") : null;
				stageMap = meta && meta.stage ? meta.stage : null;
				if (stageMap && stageMap[stageId] && stageMap[stageId].name)
				{
					return String(stageMap[stageId].name);
				};
			}
			catch (err:*)
			{
			};
			return stageId;
		}

		private function chordHas(chords:Array, name:String):Boolean
		{
			return chords && chords.indexOf(name) >= 0;
		}

		private function notify(msg:String):void
		{
			var menu:*;
			try
			{
				var MC:* = EngineRefs.MenuController;
				menu = MC && MC.stageSelectMenu ? MC.stageSelectMenu.SubMenu : null;
				if (menu && menu.stage_sample && menu.stage_sample.stage_txt)
				{
					menu.stage_sample.stage_txt.text = msg || "";
				};
			}
			catch (err:*)
			{
			};
		}

		private function playSfx(id:String):void
		{
			try
			{
				var SQ:* = EngineRefs.SoundQueue;
				if (SQ && SQ.instance && SQ.instance.playSoundEffect)
				{
					SQ.instance.playSoundEffect(id);
				};
			}
			catch (err:*)
			{
			};
		}
	}
}
