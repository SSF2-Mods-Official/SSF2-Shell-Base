package
{
	import flash.desktop.NativeApplication;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.ErrorEvent;
	import flash.events.Event;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.events.UncaughtErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Point;
	import flash.ui.Keyboard;
	import flash.geom.Rectangle;
	import flash.media.Sound;
	import flash.media.SoundChannel;
	import flash.media.SoundTransform;
	import flash.system.System;
	import flash.utils.getDefinitionByName;
	import flash.utils.getQualifiedClassName;
	import flash.utils.getTimer;
	import flash.utils.setTimeout;

	/**
	 * CSS boxes: PA behind fighter; random taunt with timeline API stubs (sounds/FX).
	 * DEBUG traces prefixed [css_sprite_preview].
	 */
	public class CssSpritePreviewMod extends Sprite
	{
		private static const TARGET_H:Number = 140;
		private static const TARGET_W:Number = 110;
		private static const MARK:String = "__cssSpritePreview";
		private static const PA_MARK:String = "__cssSpritePA";
		private static const API_MARK:String = "__cssSpriteAPI";
		private static const DEBUG:Boolean = false;

		private var m_host:*;
		private var m_slots:Object = {};
		private var m_pending:Object = {};
		/** Feature master switch (Mod Menu). */
		private var m_featureOn:Boolean = true;
		/** Menu from CSS_SELECT_CHARACTER. CurrentCharacterSelectMenu can be a different object after Back. */
		private var m_selectMenu:*;
		/** Manage Mods: click-and-drag / blastzone throw. Default on. */
		private var m_clickDrag:Boolean = true;
		private static const INFO_REL:String = "data/ssf2mm/css_sprite_preview/info.json";
		private var m_lastInfoStamp:String = "";
		private var m_pollAccum:int = 0;
		/** Resource id in-flight per port — sweep must not unload these mid-load. */
		private var m_pendingRes:Object = {};
		private var m_failed:Object = {};
		private var m_listening:Boolean = false;
		private var m_gen:int = 0;
		private var m_tickLog:int = 0;
		private var m_uncaughtArmed:Boolean = false;
		/** loaderInfo instances already armed for CSS preview uncaught swallow. */
		private var m_uncaughtArmedLis:Object = {};
		private var m_nativeUncaughtArmed:Boolean = false;
		/** Dedup identical UNCAUGHT logs (still always preventDefault). */
		private var m_uncaughtDedupMsg:String = "";
		private var m_uncaughtDedupMs:int = 0;
		/** Keep CSS taunt voice alive outside SoundQueue rotation. */
		private var m_tauntChannel:SoundChannel = null;
		/** Character resource ids loaded for CSS preview (for unload sweep). */
		private var m_cssLoaded:Object = {};
		private var m_cssLoadOrder:Array = [];
		/** Cached domain Sound export ids per statsName. */
		private var m_soundCache:Object = {};
		/** Max character SSFs to keep resident while on CSS (one per port). */
		private static const CSS_RES_LIMIT:int = 4;
		/** Fling speed (px/frame) below this = soft drop anim, but still KOs. */
		private static const FLING_MIN:Number = 8;
		/** Soft-drop fall speed (local px/frame) — snappy, not floaty. */
		private static const SOFT_DROP_YSPEED:Number = 16;
		/** Force blast KO after this many fling frames if still on-screen. */
		private static const FLING_MAX_AGE:int = 10;
		/** Hold TAUNT this many frames (~2s at 60fps) to enter playground. */
		private static const PLAYGROUND_HOLD_FRAMES:int = 120;
		/** Engine StageData.createMenuPreview host — one StageData per CSS port. */
		private var m_menuStages:Object = {};
		private var m_useCharacterHost:Boolean = true;
		/** External soft-stage session (arena / chip lock / PERFORMALL). */
		private var m_cssStage:CssStageSession = null;
		/** Escape key held (Back out of playground). */
		private var m_escapeDown:Boolean = false;
		private var m_escapeArmed:Boolean = false;
		/** Click-grab easter egg. */
		private var m_grabPort:int = 0;
		private var m_grabArmed:Boolean = false;
		private var m_grabLastX:Number = 0;
		private var m_grabLastY:Number = 0;
		private var m_grabVx:Number = 0;
		private var m_grabVy:Number = 0;
		/** Registration offset so visual center sticks under cursor. */
		private var m_grabOffX:Number = 0;
		private var m_grabOffY:Number = 0;
		/** Lift StageParent above CSS chrome while grabbing. */
		private var m_grabLift:Object = null;
		/** Fling went upward (for forced screen KO). */
		private var m_flingUp:Object = {};
		/** Frames spent in fling phase per port. */
		private var m_flingAge:Object = {};
		private var m_koTimers:Object = {};
		/** Live toy KO FX clips owned by the mod (not engine). */
		private var m_toyFx:Object = {};
		/**
		 * False after MENU_HIDE / match load — blocks queueSwap / watchdog from
		 * creating menu StageData that steals SSF2API mid-match.
		 */
		private var m_cssActive:Boolean = false;
		/** Replaces the palette menu's changePic pick while character select is up. */
		private var m_palettePick:Function;

		public function CssSpritePreviewMod()
		{
			super();
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			};
			loadFeatureFromInfo();
			loadClickDragSetting();
			if (!m_featureOn)
			{
				appendGameLog("disabled via=info");
			};
			m_cssStage = new CssStageSession(host);
			m_cssStage.attachHooks();
			m_palettePick = onPaletteCostumePick;
			host.addHook("CSS_SELECT_CHARACTER", onCssSelect);
			host.addHook("CSS_CHANGE_COSTUME_INDEX", onCostumeChange);
			host.addHook("CSS_TEAM_CHANGED", onTeamChanged);
			host.addHook("MENU_HIDE", onMenuHide);
			host.addHook("MENU_SHOW", onMenuShow);
			if (host.patch)
			{
				host.patch("cssPreviewPaint", onCssPreviewPaint);
			};
			try
			{
				host.addEventListener("ice_climbers.partner", onIcePartnerEvent, false, 0, true);
			}
			catch (iceErr:*)
			{
			};
			attachFrame();
			armUncaughtGuard();
			armEscapeListener();
			armGrabListener();
			ensureMenuPreviewApi();
			host.addEventListener("mod_menu.ready", onMenuReady);
			registerMenu();
			dbg("boot OK CssStageSession + doors DEBUG=" + DEBUG);
		}

		public function onBootEnd():void
		{
			detachFrame();
			detachEscapeListener();
			detachGrabListener();
			cancelGrabDrag();
			clearAll();
			disableMenuPreviewApi();
			disposeMenuPreviewStage();
			disarmUncaughtOnResources();
			if (m_cssStage)
			{
				m_cssStage.detachHooks();
				m_cssStage = null;
			};
			if (m_host)
			{
				try
				{
					m_host["removeEventListener"]("mod_menu.ready", onMenuReady);
					m_host.emit("mod_menu.unregister", {"id": "css_sprite_preview"});
					m_host["removeHook"]("CSS_SELECT_CHARACTER", onCssSelect);
					m_host["removeHook"]("CSS_CHANGE_COSTUME_INDEX", onCostumeChange);
					m_host["removeHook"]("CSS_TEAM_CHANGED", onTeamChanged);
					m_host["removeHook"]("MENU_HIDE", onMenuHide);
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
					m_host["unpatch"]("cssPreviewPaint");
					m_host["removeEventListener"]("ice_climbers.partner", onIcePartnerEvent);
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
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
					"id": "css_sprite_preview",
					"label": "CSS Sprite Preview: " + (m_featureOn ? "ON" : "OFF"),
					"section": "Display",
					"notes": "Animated fighter on CSS. Hold TAUNT for playground. Use Classic Clear Preview (JUMP2) for congrats / asset positioning. Off by default. Click-and-drag is a Manage Mods option.",
					"onSelect": toggleFeature
				});
			}
			catch (err:*)
			{
			};
		}

		private function toggleFeature():void
		{
			m_featureOn = !m_featureOn;
			if (!m_featureOn)
			{
				clearAll();
			};
			registerMenu();
		}

		/** info.json enabled:false → pack stays loaded but does nothing until F1 toggle. */
		private function loadFeatureFromInfo():void
		{
			var file:File;
			var stream:FileStream;
			var data:Object;
			m_featureOn = true;
			try
			{
				file = File.applicationDirectory.resolvePath(INFO_REL);
				if (!file || !file.exists)
				{
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				data = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
				stream.close();
				if (data && data["enabled"] === false)
				{
					m_featureOn = false;
				};
			}
			catch (err:*)
			{
				try
				{
					if (stream)
					{
						stream.close();
					};
				}
				catch (closeErr:*)
				{
				};
			};
		}

		private function loadClickDragSetting():void
		{
			var file:File;
			var stream:FileStream;
			var data:Object;
			var settings:Array;
			var i:int;
			var row:Object;
			var id:String;
			var raw:String;
			var next:Boolean;
			next = true;
			try
			{
				file = File.applicationDirectory.resolvePath(INFO_REL);
				if (!file || !file.exists)
				{
					applyClickDrag(next);
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				data = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
				stream.close();
				settings = data && data["settings"] is Array ? data["settings"] as Array : null;
				i = 0;
				while (settings && i < settings.length)
				{
					row = settings[i];
					i++;
					id = row ? String(row["id"] || "") : "";
					if (id != "clickDrag")
					{
						continue;
					};
					raw = String(row["value"] == null ? "true" : row["value"]).toLowerCase();
					next = (raw != "false" && raw != "0" && raw != "off");
					break;
				};
			}
			catch (err:*)
			{
				try
				{
					if (stream)
					{
						stream.close();
					};
				}
				catch (closeErr:*)
				{
				};
			};
			applyClickDrag(next);
		}

		private function applyClickDrag(next:Boolean):void
		{
			if (m_clickDrag == next)
			{
				return;
			};
			m_clickDrag = next;
			if (!m_clickDrag)
			{
				cancelGrabDrag();
			};
		}

		private function pollClickDragSetting():void
		{
			var file:File;
			var stamp:String;
			m_pollAccum++;
			if (m_pollAccum < 30)
			{
				return;
			};
			m_pollAccum = 0;
			try
			{
				file = File.applicationDirectory.resolvePath(INFO_REL);
				if (!file || !file.exists)
				{
					return;
				};
				stamp = String(file.modificationDate ? file.modificationDate.getTime() : 0) + ":" + file.size;
				if (stamp == m_lastInfoStamp)
				{
					return;
				};
				m_lastInfoStamp = stamp;
				loadClickDragSetting();
			}
			catch (err:*)
			{
			};
		}

		private function onIcePartnerEvent(e:*):void
		{
			var port:int;
			var menu:*;
			var data:Object;
			// Ice Climbers dual PA is owned by ice_climbers_mode — do not spawn a
			// second CSS sprite-preview fighter for the partner.
			try
			{
				data = (e && e.data != null) ? (e.data as Object) : (e as Object);
				port = int(data && data.port != null ? data.port : 0);
			}
			catch (err:*)
			{
				port = 0;
			};
			menu = findCssMenu();
			if (port >= 1 && menu)
			{
				clearIcePartnerVisuals(port, menu);
			};
		}

		private function iceClimbersModeOn():Boolean
		{
			var ModHostCls:*;
			try
			{
				if (m_host && m_host.getSessionFlag)
				{
					return Boolean(m_host.getSessionFlag("ice_climbers", false));
				};
				ModHostCls = getDefinitionByName("com.mcleodgaming.ssf2.modhost.ModHost");
				if (ModHostCls && ModHostCls["getSessionFlag"])
				{
					return Boolean(ModHostCls["getSessionFlag"]("ice_climbers", false));
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		private function dbg(msg:String, notifyToo:Boolean=false):void
		{
			if (!DEBUG)
			{
				return;
			};
			// Console only — never MultiplayerManager / on-screen notify.
			trace("[css_sprite_preview] " + msg);
		}

		/** A fighter is already showing, so this paint is a costume change, not a new select. */
		private function isLiveCostumeChange(port:int, character:String):Boolean
		{
			var slot:Object;
			if (port < 1 || !character || character == "random")
			{
				return (false);
			};
			slot = m_slots[port];
			if (!slot || !slot.sprite || !(slot.sprite[MARK]))
			{
				return (false);
			};
			if (slot.statsName && String(slot.statsName) != character && character != "xp")
			{
				return (false);
			};
			return (true);
		}

		/**
		 * While character select is up, the palette grid's click must recolor in place.
		 * The engine handler calls changePic, which stacks a new charselect clip.
		 */
		private function claimPaletteCostumePick():void
		{
			var MenuController:*;
			var display:*;
			if (!m_palettePick)
			{
				m_palettePick = onPaletteCostumePick;
			};
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				display = (MenuController ? MenuController.costumeSelectorDisplay : null);
				if (!display || !display.isOnscreen || !display.isOnscreen())
				{
					return;
				};
				if (display.onClickContainer == m_palettePick)
				{
					return;
				};
				display.onClickContainer = m_palettePick;
				appendGameLog("costume pick hooked");
			}
			catch (err:*)
			{
				dbg("costume pick hook: " + err, true);
			};
		}

		/** Palette grid confirm. Same path as costume cycling: set the index and recolor. */
		private function onPaletteCostumePick():void
		{
			var MenuController:*;
			var ModHostCls:*;
			var SoundQueue:*;
			var display:*;
			var menu:*;
			var settings:*;
			var pid:int;
			var costumeID:int;
			var character:String;
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				display = (MenuController ? MenuController.costumeSelectorDisplay : null);
				menu = findCssMenu();
				if (!display || !menu || !menu.GameObj || !menu.GameObj.PlayerSettings)
				{
					return;
				};
				pid = int(display.getPID());
				costumeID = int(display.getSelectedCostume());
				if (pid < 0 || pid >= menu.GameObj.PlayerSettings.length)
				{
					return;
				};
				settings = menu.GameObj.PlayerSettings[pid];
				if (!settings)
				{
					return;
				};
				settings.costume = costumeID;
				character = String(settings.character || "");
				if (menu.updateSeriesIconColors)
				{
					menu.updateSeriesIconColors();
				};
				ModHostCls = getDefinitionByName("com.mcleodgaming.ssf2.modhost.ModHost");
				ModHostCls.runHook("CSS_CHANGE_COSTUME_INDEX", {
					"port":(pid + 1),
					"costume":costumeID,
					"menu":menu
				});
				appendGameLog("costume pick port=" + (pid + 1) + " costume=" + costumeID + " char=" + character);
				try
				{
					SoundQueue = getDefinitionByName("com.mcleodgaming.ssf2.audio.SoundQueue");
					SoundQueue.instance.playSoundEffect("menu_select");
				}
				catch (sndErr:*)
				{
				};
			}
			catch (err:*)
			{
				dbg("costume pick: " + err, true);
			};
		}

		private function onCssPreviewPaint(charMC:MovieClip, team:int, character:String, costume:int, paFlag:Boolean=true, smooth:Boolean=true):void
		{
			var port:int;
			var menu:*;
			var pic:MovieClip;
			var fighter:DisplayObject;
			if (!m_featureOn)
			{
				return;
			};
			dbg("cssPreviewPaint char=" + character + " costume=" + costume + " team=" + team);
			menu = menuForClip(charMC);
			if (menu)
			{
				m_cssActive = true;
			};
			port = findPortForDisplayObject(charMC, menu);
			// A palette pick's changePic adds a fresh charselect on top. Recolor the one already there.
			if (isLiveCostumeChange(port, character) && menu && menu.CharSelectionBoxes)
			{
				try
				{
					pic = (menu.CharSelectionBoxes[(port - 1)].getChildByName("pic") as MovieClip);
					if (pic && charMC && charMC.parent == pic && !(charMC[MARK]))
					{
						fighter = pic.getChildByName("mc_pa");
						if (fighter && fighter != charMC)
						{
							pic.removeChild(charMC);
							charMC = (fighter as MovieClip);
							appendGameLog("costume drop extra port=" + port + " costume=" + costume);
						};
						if (charMC && charMC.totalFrames >= 10)
						{
							charMC.gotoAndStop(10);
						};
					};
				}
				catch (dropErr:*)
				{
					dbg("costume drop: " + dropErr, true);
				};
			};
			paintPortrait(charMC, team, character, costume);
			dbg("cssPreviewPaint port=" + port + " menu=" + Boolean(menu));
			if (port > 0 && menu && menu.CharSelectionBoxes)
			{
				try
				{
					pic = (menu.CharSelectionBoxes[(port - 1)].getChildByName("pic") as MovieClip);
					fighter = (pic ? pic.getChildByName("mc") : null);
					// changePic just added a fresh PA as "mc". If a fighter is already
					// marked, this paint target is the new PA — park it behind.
					if (pic && charMC && charMC.parent == pic)
					{
						if (fighter && fighter[MARK] && fighter != charMC)
						{
							keepPortraitBehind(charMC, pic, character);
						}
						else if (!(charMC[MARK]))
						{
							keepPortraitBehind(charMC, pic, character);
						};
						raiseFighterAboveName(port, menu);
					};
				}
				catch (paErr:*)
				{
					dbg("cssPreviewPaint PA sync: " + paErr);
				};
			};
			if (port > 0 && character && character != "random")
			{
				// changePic removes the child named mc. That child is the live fighter,
				// so a palette-menu pick detaches it. Put it back and recolor in place.
				if (m_slots[port] && m_slots[port].sprite && m_slots[port].sprite[MARK] && pic && !m_slots[port].sprite.parent)
				{
					try
					{
						pic.addChild(m_slots[port].sprite);
						m_slots[port].sprite.name = "mc";
						appendGameLog("costume reattach fighter port=" + port + " costume=" + costume);
					}
					catch (reattachErr:*)
					{
						dbg("costume reattach: " + reattachErr, true);
					};
				};
				if (m_slots[port] && m_slots[port].sprite && m_slots[port].sprite.parent && m_slots[port].sprite[MARK])
				{
					try
					{
						syncSlotTeamCostume(port, menu);
						applyBodyPalette((m_slots[port].sprite as MovieClip), port, menu);
						m_slots[port].costume = costume;
						appendGameLog("costume paint port=" + port + " costume=" + costume + " char=" + character);
					}
					catch (cosErr:*)
					{
						dbg("costume paint: " + cosErr, true);
					};
				};
			};
		}

		/** Color the portrait. A fresh clip plays its slide-in; frame 10 is the settled pose. */
		private function paintPortrait(mc:MovieClip, team:int, character:String, costume:int):void
		{
			if (!mc)
			{
				return;
			};
			if (mc.totalFrames >= 10 && mc.currentFrame < 10)
			{
				if (!mc.isPlaying)
				{
					try
					{
						mc.gotoAndPlay(1);
					}
					catch (playErr:*)
					{
					};
				};
				applyPortraitColors(mc, team, character, costume);
				armPortraitSlide(mc, team, character, costume);
				return;
			};
			if (mc.totalFrames >= 10)
			{
				try
				{
					mc.gotoAndStop(10);
				}
				catch (frameErr:*)
				{
				};
			};
			applyPortraitColors(mc, team, character, costume);
		}

		/** Deep costume paint. Frame 10 is already showing when this runs on a settled portrait. */
		private function applyPortraitColors(mc:MovieClip, team:int, character:String, costume:int):void
		{
			var Utils:*;
			var ModHost:*;
			var painted:*;
			painted = false;
			try
			{
				ModHost = getDefinitionByName("com.mcleodgaming.ssf2.modhost.ModHost");
				painted = ModHost.door("cssPortraitPaint", [mc, team, character, costume, true, true], false);
			}
			catch (doorErr:*)
			{
				painted = false;
			};
			if (painted === true)
			{
				return;
			};
			try
			{
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				Utils.setColorFilterCharacter(mc, team, character, costume, true, true);
			}
			catch (err:*)
			{
				dbg("PA paint error: " + err, true);
			};
		}

		/** Re-color once the slide reaches the settled pose. Costume changes update the stored id. */
		private function armPortraitSlide(mc:MovieClip, team:int, character:String, costume:int):void
		{
			var watcher:Function;
			mc[PA_MARK + "SlideTeam"] = team;
			mc[PA_MARK + "SlideChar"] = character;
			mc[PA_MARK + "SlideCostume"] = costume;
			if (mc[PA_MARK + "Slide"])
			{
				return;
			};
			mc[PA_MARK + "Slide"] = true;
			appendGameLog("portrait slide char=" + character);
			watcher = function(e:Event):void
			{
				var frame:int;
				if (!mc.parent)
				{
					mc.removeEventListener(Event.ENTER_FRAME, watcher);
					mc[PA_MARK + "Slide"] = false;
					return;
				};
				frame = mc.currentFrame;
				if (frame < 10 && !(mc.totalFrames > 1 && frame >= mc.totalFrames))
				{
					return;
				};
				mc.removeEventListener(Event.ENTER_FRAME, watcher);
				mc[PA_MARK + "Slide"] = false;
				try
				{
					if (mc.totalFrames >= 10)
					{
						mc.gotoAndStop(10);
					};
				}
				catch (stopErr:*)
				{
				};
				applyPortraitColors(mc, int(mc[PA_MARK + "SlideTeam"]), String(mc[PA_MARK + "SlideChar"] || ""), int(mc[PA_MARK + "SlideCostume"]));
				appendGameLog("portrait settle char=" + mc[PA_MARK + "SlideChar"] + " frame=" + mc.currentFrame);
			};
			mc.addEventListener(Event.ENTER_FRAME, watcher);
		}

		private function onMenuHide(ctx:Object):void
		{
			var css:*;
			var hiding:*;
			css = findCssMenu();
			hiding = (ctx ? ctx.menu : null);
			// Mirror onMenuShow: only tear down when the CSS menu itself hides.
			// Title/Main/Group/Vault MENU_HIDE must not clearAll or touch SSF2API.
			if (!css || !hiding || hiding != css)
			{
				if (css && hiding && hiding != css)
				{
					dbg("MENU_HIDE ignore overlay");
				};
				return;
			};
			dbg("MENU_HIDE clear");
			m_cssActive = false;
			clearAll();
			disposeMenuPreviewStage();
			disableMenuPreviewApi();
			disarmUncaughtOnResources();
		}

		/**
		 * Costume grid just opened. Records whether the frame loop can replace the click.
		 * claimPaletteCostumePick only runs from onEnterFrame while m_cssActive is set.
		 */
		private function logCostumeMenu(showing:*):void
		{
			var MenuController:*;
			var display:*;
			var qname:String;
			var onscreen:int;
			var click:int;
			qname = showing ? getQualifiedClassName(showing) : "";
			if (qname.indexOf("CostumeSelectorDisplay") < 0)
			{
				return;
			};
			onscreen = 0;
			click = -1;
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				display = (MenuController ? MenuController.costumeSelectorDisplay : null);
				if (display && display.isOnscreen && display.isOnscreen())
				{
					onscreen = 1;
				};
				if (display)
				{
					click = (display.onClickContainer != null ? 1 : 0);
				};
			}
			catch (err:*)
			{
			};
			appendGameLog("costume menu cssActive=" + (m_cssActive ? 1 : 0) + " listen=" + (m_listening ? 1 : 0) + " feature=" + (m_featureOn ? 1 : 0) + " onscreen=" + onscreen + " click=" + click + " css=" + (findCssMenu() != null ? 1 : 0));
		}

		/** Returning to CSS (e.g. from stage select) — rebuild live previews. */
		private function onMenuShow(ctx:Object):void
		{
			var css:*;
			var showing:*;
			logCostumeMenu(ctx ? ctx.menu : null);
			if (!m_featureOn)
			{
				return;
			};
			css = findCssMenu();
			showing = (ctx ? ctx.menu : null);
			if (!css || !showing || showing != css)
			{
				return;
			};
			m_cssActive = true;
			dbg("MENU_SHOW resync");
			// show() does not call updateDisplay — MENU_HIDE cleared fighters/PA, so
			// re-run engine changePic then rebuild live sprites.
			setTimeout(function():void
			{
				if (!m_cssActive)
				{
					return;
				};
				try
				{
					if (css.updateDisplay)
					{
						dbg("MENU_SHOW updateDisplay (restore PAs)", true);
						css.updateDisplay();
					};
				}
				catch (udErr:*)
				{
					dbg("MENU_SHOW updateDisplay: " + udErr, true);
				};
				resyncAllPortsFromSettings(css);
				restoreAllPortraits(css);
			}, 50);
			// Second pass — fighter settle / changePic can race the first ensure.
			setTimeout(function():void
			{
				if (!m_cssActive)
				{
					return;
				};
				restoreAllPortraits(css);
			}, 250);
			setTimeout(function():void
			{
				if (!m_cssActive)
				{
					return;
				};
				restoreAllPortraits(css);
			}, 600);
		}

		/** Rebuild mc_pa for every selected port (fixes blank PA on CSS return). */
		private function restoreAllPortraits(menu:*):void
		{
			var boxes:*;
			var port:int;
			var settings:*;
			var character:String;
			var costume:int;
			if (!menu)
			{
				menu = findCssMenu();
			};
			if (!menu || !menu.CharSelectionBoxes || !menu.GameObj || !menu.GameObj.PlayerSettings)
			{
				return;
			};
			boxes = menu.CharSelectionBoxes;
			for (port = 1; port <= boxes.length; port++)
			{
				try
				{
					settings = menu.GameObj.PlayerSettings[(port - 1)];
					character = String(settings.character || "");
					costume = int(settings.costume);
					if (!character || character == "random")
					{
						continue;
					};
					dbg("restore PA port=" + port + " char=" + character);
					ensurePortraitBehind(port, menu, character, costume);
				}
				catch (paErr:*)
				{
					dbg("restore PA fail port=" + port + ": " + paErr, true);
				};
			};
		}

		private function resyncAllPortsFromSettings(menu:*):void
		{
			var boxes:*;
			var port:int;
			var settings:*;
			var character:String;
			var expansion:Number;
			if (!m_cssActive)
			{
				return;
			};
			if (!menu)
			{
				menu = findCssMenu();
			};
			if (!menu || !menu.CharSelectionBoxes || !menu.GameObj || !menu.GameObj.PlayerSettings)
			{
				return;
			};
			boxes = menu.CharSelectionBoxes;
			for (port = 1; port <= boxes.length; port++)
			{
				try
				{
					settings = menu.GameObj.PlayerSettings[(port - 1)];
					character = String(settings.character || "");
					expansion = Number(settings.expansion);
					if (!character || character == "random")
					{
						continue;
					};
					// Always refresh PA even when fighter slot already exists.
					ensurePortraitBehind(port, menu, character, int(settings.costume));
					if (m_slots[port] && m_slots[port].sprite && m_slots[port].sprite.parent)
					{
						continue;
					};
					if (m_pending[port] != null)
					{
						continue;
					};
					dbg("MENU_SHOW queue port=" + port + " char=" + character);
					queueSwap(port, character, expansion, menu);
				}
				catch (err:*)
				{
					dbg("MENU_SHOW resync port=" + port + ": " + err);
				};
			};
		}

		private function onCssSelect(ctx:Object):void
		{
			var port:int;
			var character:String;
			var expansion:Number;
			if (!m_featureOn || !ctx)
			{
				return;
			};
			m_cssActive = true;
			if (ctx.menu)
			{
				m_selectMenu = ctx.menu;
			};
			port = int(ctx.port);
			character = String(ctx.character || "");
			expansion = ((ctx.expansion != null) ? Number(ctx.expansion) : -1);
			dbg("CSS_SELECT port=" + port + " char=" + character + " exp=" + expansion);
			delete m_failed[port];
			if (port < 1 || !character || character == "random")
			{
				appendGameLog("deselect port=" + port + " char=" + character + " before=" + picChildNames(ctx.menu, port));
				clearPort(port, ctx.menu);
				appendGameLog("deselect port=" + port + " after=" + picChildNames(ctx.menu, port));
				return;
			};
			queueSwap(port, character, expansion, ctx.menu);
		}

		private function onCostumeChange(ctx:Object):void
		{
			var port:int;
			var menu:*;
			var character:String;
			var expansion:Number;
			var Utils:*;
			var sprite:MovieClip;
			var costume:int;
			if (!ctx)
			{
				return;
			};
			port = int(ctx.port);
			menu = ctx.menu;
			if (!menu || !menu.GameObj || !menu.GameObj.PlayerSettings)
			{
				menu = findCssMenu();
			};
			costume = int(ctx.costume);
			m_cssActive = true;
			appendGameLog("costume hook port=" + port + " costume=" + costume + " menu=" + ((menu && menu.GameObj) ? 1 : 0));
			dbg("CSS_CHANGE_COSTUME port=" + port + " costume=" + costume);
			if (!menu || !menu.GameObj || !menu.GameObj.PlayerSettings)
			{
				return;
			};
			try
			{
				character = String(menu.GameObj.PlayerSettings[(port - 1)].character || "");
				expansion = Number(menu.GameObj.PlayerSettings[(port - 1)].expansion);
			}
			catch (err:*)
			{
				return;
			};
			if (!character || character == "random")
			{
				return;
			};
			// Always refresh mc_pa — same-char collision bumps costume during pending spawn.
			recolorPortraitBehind(port, menu, character, costume);
			// Same fighter already on the box — recolor in place (no rebuild / no full-SWF walk).
			if (m_slots[port] && m_slots[port].sprite && m_slots[port].sprite.parent && m_slots[port].sprite[MARK])
			{
				try
				{
					sprite = (m_slots[port].sprite as MovieClip);
					syncSlotTeamCostume(port, menu);
					applyBodyPalette(sprite, port, menu);
					m_slots[port].costume = costume;
					appendGameLog("costume in-place port=" + port + " costume=" + costume + " char=" + character);
					dbg("costume in-place recolor port=" + port + " costume=" + costume + " (no taunt replay)", true);
					return;
				}
				catch (inplaceErr:*)
				{
					dbg("costume in-place failed: " + inplaceErr);
				};
			};
			// In-flight swap for this port — reveal reads PlayerSettings.costume; don't thrash.
			if (m_pending[port] != null)
			{
				dbg("costume pending — PA updated, skip queueSwap port=" + port + " costume=" + costume);
				return;
			};
			queueSwap(port, character, expansion, menu);
		}

		private function onTeamChanged(ctx:Object):void
		{
			var menu:*;
			var port:int;
			var i:int;
			var boxes:*;
			var settings:*;
			var character:String;
			var costume:int;
			if (!m_cssActive)
			{
				return;
			};
			menu = ((ctx && ctx.menu) ? ctx.menu : findCssMenu());
			if (!menu || !menu.GameObj || !menu.GameObj.PlayerSettings)
			{
				return;
			};
			port = ((ctx && ctx.port != null) ? int(ctx.port) : -1);
			dbg("CSS_TEAM_CHANGED port=" + port);
			boxes = menu.CharSelectionBoxes;
			if (!boxes)
			{
				return;
			};
			i = 1;
			while (i <= boxes.length)
			{
				if (port > 0 && i != port)
				{
					i++;
					continue;
				};
				try
				{
					settings = menu.GameObj.PlayerSettings[(i - 1)];
					character = String(settings.character || "");
					costume = int(settings.costume);
					if (character && character != "random" && character != "xp")
					{
						bindPortStage(i);
						syncSlotTeamCostume(i, menu);
						if (m_slots[i] && m_slots[i].character && m_slots[i].character.MC)
						{
							applyBodyPalette((m_slots[i].character.MC as MovieClip), i, menu);
						}
						else if (m_slots[i] && m_slots[i].sprite)
						{
							applyBodyPalette((m_slots[i].sprite as MovieClip), i, menu);
						};
						// Force-rebuild PA — in-place recolor leaves team tint after Teams→FFA.
						forceRebuildPortraitBehind(i, menu, character, costume);
					}
					else if (character == "xp")
					{
						bindPortStage(i);
						syncSlotTeamCostume(i, menu);
						forceRebuildPortraitBehind(i, menu, character, costume);
					};
				}
				catch (teamErr:*)
				{
					dbg("onTeamChanged port=" + i + ": " + teamErr);
				};
				try
				{
					layoutIceClimbersPort(i, menu);
				}
				catch (iceErr:*)
				{
				};
				i++;
			};
		}

		/** Drop mc_pa and recreate from library so team→FFA / costume tint is fresh. */
		private function forceRebuildPortraitBehind(port:int, menu:*, character:String, costume:int):void
		{
			var pic:MovieClip;
			var Utils:*;
			try
			{
				if (!menu || !menu.CharSelectionBoxes || port < 1)
				{
					return;
				};
				pic = (menu.CharSelectionBoxes[(port - 1)].getChildByName("pic") as MovieClip);
				if (pic)
				{
					purgePortraitArt(pic);
					try
					{
						Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
						if (Utils && Utils.clearDeepPaletteCache)
						{
							Utils.clearDeepPaletteCache(pic);
						};
					}
					catch (cacheErr:*)
					{
					};
				};
				ensurePortraitBehind(port, menu, character, costume);
			}
			catch (err:*)
			{
				dbg("forceRebuildPortraitBehind: " + err, true);
			};
		}

		/** Refresh Character team/costume from live CSS PlayerSettings. */
		private function syncSlotTeamCostume(port:int, menu:*):void
		{
			var ch:*;
			var settings:*;
			var team:int;
			var costume:int;
			var ps:*;
			if (!m_slots[port] || !m_slots[port].character || !menu || !menu.GameObj)
			{
				return;
			};
			ch = m_slots[port].character;
			settings = menu.GameObj.PlayerSettings[(port - 1)];
			if (!settings)
			{
				return;
			};
			team = int(settings.team);
			costume = int(settings.costume);
			try
			{
				if (ch.getPlayerSettings)
				{
					ps = ch.getPlayerSettings();
					if (ps)
					{
						ps.team = team;
						ps.costume = costume;
					};
				};
				if (ch.syncMenuPreviewTeamFromSettings)
				{
					ch.syncMenuPreviewTeamFromSettings(team, costume);
				}
				else if (ch.setCostumeAPI)
				{
					ch.setCostumeAPI(costume, team);
				};
			}
			catch (err:*)
			{
				dbg("syncSlotTeamCostume: " + err);
			};
		}

		private function queueSwap(port:int, character:String, expansion:Number, menu:*):void
		{
			if (!m_cssActive)
			{
				dbg("queueSwap SKIP css inactive port=" + port);
				return;
			};
			var info:Object;
			var resId:String;
			var gen:int;
			var prevRes:String;
			if (!menu)
			{
				menu = findCssMenu();
			};
			info = resolveFighter(character, expansion);
			if (!info || !info.linkage)
			{
				dbg("queueSwap SKIP no linkage char=" + character + " exp=" + expansion, true);
				return;
			};
			// Drop previous port visuals + voice before loading another heavy SSF.
			prevRes = ((m_slots[port] && m_slots[port].resourceId) ? String(m_slots[port].resourceId) : null);
			// Clear pending BEFORE dispose so sweep can unload the prior SSF.
			clearPending(port);
			disposePortVisuals(port, false);
			stopTauntChannel();
			// Free prior SSF before a new URLLoader buffer lands (OOM after long CSS browse).
			if (prevRes)
			{
				sweepCssResources(null);
			};
			try
			{
				System.gc();
			}
			catch (gc0:*)
			{
			};
			m_gen++;
			gen = m_gen;
			resId = String(info.resourceId || info.statsName);
			m_pending[port] = gen;
			m_pendingRes[port] = resId;
			dbg("queueSwap port=" + port + " gen=" + gen + " linkage=" + info.linkage + " res=" + resId);
			if (m_host && m_host.ensureResourcesLoaded && resId)
			{
				m_host.ensureResourcesLoaded([resId], function():void
				{
					dbg("resource loaded " + resId + " pendingGen=" + m_pending[port] + " myGen=" + gen);
					if (!m_cssActive || int(m_pending[port]) != gen)
					{
						return;
					};
					noteCssResource(resId);
					armUncaughtOnResource(resId);
					hydrateStatsSounds(String(info.statsName));
					sweepCssResources(resId);
					prepareAndReveal(port, info, menu, gen);
				}, function():void
				{
					dbg("resource FAILED " + resId, true);
					m_failed[port] = resId;
					clearPending(port);
					sweepCssResources(null);
				});
			}
			else
			{
				noteCssResource(resId);
				armUncaughtOnResource(resId);
				hydrateStatsSounds(String(info.statsName));
				sweepCssResources(resId);
				prepareAndReveal(port, info, menu, gen);
			};
		}

		private function prepareAndReveal(port:int, info:Object, menu:*, gen:int):void
		{
			var ResourceManager:*;
			var Utils:*;
			var boxes:*;
			var display:MovieClip;
			var pic:MovieClip;
			var old:DisplayObject;
			if (!m_cssActive || int(m_pending[port]) != gen)
			{
				dbg("prepare stale/inactive port=" + port);
				return;
			};
			if (!info || !menu)
			{
				dbg("prepare missing info/menu", true);
				clearPending(port);
				return;
			};
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				boxes = menu.CharSelectionBoxes;
				if (!boxes || port < 1 || port > boxes.length)
				{
					dbg("prepare bad boxes port=" + port, true);
					clearPending(port);
					return;
				};
				display = (boxes[(port - 1)] as MovieClip);
				pic = (display ? (display.getChildByName("pic") as MovieClip) : null);
				if (!pic)
				{
					dbg("prepare no pic", true);
					clearPending(port);
					return;
				};
				old = pic.getChildByName("mc");
				if (old && old[MARK] && String(old[MARK + "Char"]) == String(info.statsName))
				{
					dbg("reuse existing sprite char=" + info.statsName);
					poseAndPaint(old as MovieClip, port, menu, Utils, true);
					clearPending(port);
					return;
				};
				delete m_failed[port];
				ensureMenuPreviewApi();
				// Character host only — no painted timeline fallback.
				if (!tryRevealWithCharacter(port, info, menu, gen, pic, ResourceManager, Utils))
				{
					dbg("Character host FAILED port=" + port + " char=" + info.statsName
						+ " — leaving PA (no painted fallback)", true);
					m_failed[port] = String(info.statsName);
					clearPending(port);
					ensureNamedMc(pic, ResourceManager);
				};
			}
			catch (err:*)
			{
				dbg("prepare error: " + err, true);
				clearPending(port);
			};
		}

		/** Engine Character host for CSS — returns true if reveal was scheduled. */
		private function tryRevealWithCharacter(port:int, info:Object, menu:*, gen:int, pic:MovieClip, ResourceManager:*, Utils:*):Boolean
		{
			var SSF2API:*;
			var character:*;
			var sprite:MovieClip;
			var costume:int;
			var expansion:Number;
			var settings:*;
			var stance:MovieClip;
			var libLinkage:String;
			var sd:*;
			if (!menu || !menu.GameObj || !pic || !info)
			{
				dbg("Character host skip — bad args", true);
				return (false);
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (!SSF2API || !SSF2API.createMenuPreviewStage)
				{
					dbg("Character host skipped — engine missing createMenuPreviewStage", true);
					return (false);
				};
				if (!ensureMenuPreviewStage(menu.GameObj, port))
				{
					dbg("Character host skip — ensureMenuPreviewStage failed port=" + port, true);
					return (false);
				};
				sd = menuStageForPort(port);
				if (!sd || !sd.spawnMenuPreviewCharacter)
				{
					dbg("Character host skip — no StageData.spawn for port=" + port, true);
					return (false);
				};
				bindPortStage(port);
				settings = menu.GameObj.PlayerSettings[(port - 1)];
				costume = ((settings) ? int(settings.costume) : -1);
				expansion = ((settings && settings.expansion != null) ? Number(settings.expansion) : -1);
				if (m_slots[port] && m_slots[port].character)
				{
					try
					{
						bindPortStage(port);
						safeDestroyMenuPreviewCharacter(m_slots[port].character);
						m_slots[port].character = null;
					}
					catch (killErr:*)
					{
					};
				};
				libLinkage = resolveLibraryLinkage(String(info.linkage), String(info.resourceId || info.statsName), ResourceManager);
				// Spawn on this port's StageData directly (bypass soft _api gate).
				character = sd.spawnMenuPreviewCharacter(String(info.statsName), costume, expansion, 1, libLinkage);
				if (!character || !character.MC)
				{
					dbg("spawnMenuPreviewCharacter null for " + info.statsName
						+ " linkage=" + libLinkage
						+ " sd=" + Boolean(sd)
						+ " apiBound=" + Boolean(SSF2API && SSF2API.isReady && SSF2API.isReady()), true);
					return (false);
				};
				sprite = (character.MC as MovieClip);
				if (sprite.parent)
				{
					sprite.parent.removeChild(sprite);
				};
				sprite.visible = false;
				sprite.name = "mc_pending";
				sprite.mouseEnabled = false;
				sprite.mouseChildren = false;
				sprite.x = -4000;
				sprite.y = -4000;
				pic.addChild(sprite);
				hideDebugParts(sprite);
				stance = (sprite["stance"] as MovieClip);
				dbg("Character host OK char=" + info.statsName + " lib=" + libLinkage
					+ " stanceLabels=" + labelNames(stance), true);
				dbg("initializing Character host port=" + port + " char=" + info.statsName
					+ " (soft StageData settle)…", true);
				setTimeout(function():void
				{
					var cur:DisplayObject;
					var pa:DisplayObject;
					if (!m_cssActive || int(m_pending[port]) != gen)
					{
						try
						{
							bindPortStage(port);
							safeDestroyMenuPreviewCharacter(character);
						}
						catch (e1:*)
						{
						};
						return;
					};
					try
					{
						bindPortStage(port);
						cur = pic.getChildByName("mc");
						if (cur && cur[MARK])
						{
							disposeDisplayTree(cur);
						}
						else if (cur && !(cur[MARK]))
						{
							keepPortraitBehind(cur, pic, String(info.statsName));
						};
						purgeStalePortraits(pic, String(info.statsName));
						pa = pic.getChildByName("mc_pa");
						if (pa && pa.parent == pic)
						{
							pic.setChildIndex(pa, 0);
						};
						sprite.name = "mc";
						sprite[MARK] = true;
						sprite[MARK + "Char"] = String(info.statsName);
						sprite[MARK + "Port"] = port;
						sprite.visible = false;
						hideDebugParts(sprite);
						// Keep FLA frame scripts for taunt SFX; inject stubs for match APIs.
						try
						{
							armTimelineApi(sprite, port);
							injectTimelineApiDeep(sprite, port);
						}
						catch (apiArmErr:*)
						{
						};
						try
						{
							if (sprite.loaderInfo)
							{
								armUncaughtGuard(sprite.loaderInfo);
							};
						}
						catch (guardErr:*)
						{
						};
						armUncaughtGuard();
						if (m_cssStage)
						{
							bindPortStage(port);
							if (!m_cssStage.prepareIdle(port, pic, character))
							{
								dbg("prepareIdle failed — fallback place on pic");
								if (sprite.parent != pic)
								{
									if (sprite.parent)
									{
										sprite.parent.removeChild(sprite);
									};
									pic.addChild(sprite);
								};
								fitSprite(sprite, pic, ResourceManager);
							};
						};
						try
						{
							if (character.syncMenuPreviewTeamFromSettings)
							{
								character.syncMenuPreviewTeamFromSettings(
									int(settings ? settings.team : -1),
									costume);
							}
							else if (((costume >= 0) && (character.setCostumeAPI)))
							{
								character.setCostumeAPI(costume, int(settings ? settings.team : -1));
							};
							// Prefer arm-only idle. Full settle walks blink frames whose FLA
							// scripts #1009 without a match StageData (Peach/Lloyd).
							try
							{
								if (character.armMenuPreviewIdle)
								{
									character.armMenuPreviewIdle();
								};
							}
							catch (armErr:*)
							{
								dbg("armMenuPreviewIdle: " + armErr);
							};
							if (character.updatePaletteSwap)
							{
								character.updatePaletteSwap();
							};
							if (character.setVisibility)
							{
								character.setVisibility(true);
							};
						}
						catch (paintErr:*)
						{
							dbg("reveal costume/settle: " + paintErr, true);
						};
						dbg("Character initialized port=" + port + " char=" + info.statsName, true);
						sprite.visible = true;
						if (character.setVisibility)
						{
							try
							{
								character.setVisibility(true);
							}
							catch (visErr:*)
							{
							};
						};
						if (pa && pa.parent == pic)
						{
							pic.setChildIndex(pa, 0);
						};
						ensurePortraitBehind(port, menu, String(info.statsName), costume);
						raiseFighterAboveName(port, menu);
						try
						{
							layoutIceClimbersPort(port, menu);
						}
						catch (iceLayErr:*)
						{
						};
						m_slots[port] = {
							"sprite": sprite,
							"stance": stance,
							"character": character,
							"phase": "intro_taunt",
							"rootLabel": "stand",
							"stanceLabel": "loop",
							"stanceEnd": 1,
							"stanceStart": 1,
							"age": 0,
							"menu": menu,
							"paint": slotPaint(port, menu),
							"costume": costume,
							"statsName": String(info.statsName),
							"resourceId": String(info.resourceId || info.statsName),
							"useCharacter": true,
							"tauntHeld": true,
							"tauntHoldFrames": 0,
							"startHeld": false,
							"escapeHeld": false,
							"playground": false,
							"jumpHeld": true,
							"assetMode": 0,
							"pic": pic
						};
						try
						{
							if (character.forceTaunt)
							{
								character.forceTaunt();
							};
						}
						catch (tauntErr:*)
						{
							dbg("intro forceTaunt: " + tauntErr, true);
							m_slots[port].phase = "idle";
							m_slots[port].tauntHeld = false;
						};
						// Re-inject after taunt timeline mounts (nested Taunts_* clips).
						try
						{
							injectTimelineApiDeep(sprite, port);
							if (stance)
							{
								armTimelineApi(stance, port);
								injectTimelineApiDeep(stance, port);
							};
						}
						catch (injErr:*)
						{
						};
						dbg("REVEALED Character port=" + port + " char=" + info.statsName
							+ " (intro taunt → idle; hold TAUNT = playground)", true);
						clearPending(port);
					}
					catch (err2:*)
					{
						dbg("Character reveal error: " + err2, true);
						clearPending(port);
					};
				}, 320);
				return (true);
			}
			catch (err:*)
			{
				dbg("tryRevealWithCharacter: " + err, true);
				return (false);
			};
			return (false);
		}

		/** First SymbolClass that instantiates as a fighter (ness → nessbase, etc.). */
		private function resolveLibraryLinkage(linkage:String, resId:String, ResourceManager:*):String
		{
			var tried:Array = [];
			var names:Array;
			var i:int;
			var name:String;
			var mc:MovieClip;
			var domain:*;
			var res:*;
			names = [];
			if (linkage)
			{
				names.push(linkage);
			};
			if (resId && resId != linkage)
			{
				names.push(resId);
			};
			names = names.concat(knownFighterAliases(linkage, resId));
			// Common Flash export: ClassName with capital first letter (sandbag → Sandbag).
			if (linkage && linkage.length > 1)
			{
				names.push(linkage.charAt(0).toUpperCase() + linkage.substr(1));
			};
			if (resId && resId.length > 1 && resId != linkage)
			{
				names.push(resId.charAt(0).toUpperCase() + resId.substr(1));
			};
			for (i = 0; i < names.length; i++)
			{
				name = String(names[i]);
				if (!name)
				{
					continue;
				};
				mc = tryLibraryFighter(ResourceManager, name, tried);
				if (mc)
				{
					return (name);
				};
			};
			// Domain scan last resort (same as makeFighterMC).
			try
			{
				res = ResourceManager.getResourceByID(resId || linkage);
				domain = ((res && res.MC && res.MC.loaderInfo) ? res.MC.loaderInfo.applicationDomain : null);
				mc = scanDomainForFighter(domain, resId || linkage);
				if (mc && mc["__cssLibName"])
				{
					return (String(mc["__cssLibName"]));
				};
			}
			catch (scanErr:*)
			{
			};
			return (linkage || resId);
		}

		/**
		 * Idle: hold TAUNT ~2s to enter full-moveset playground (chip locks).
		 * Short taunt (optionally + a direction) plays a regular CSS taunt.
		 * Playground: grab/shield still cycle costumes; START / Escape exits + unlocks Chip.
		 * (Folder PNG / clear-screen positioning is Classic Clear Preview on JUMP.)
		 */
		private function paletteBlocksCss():Boolean
		{
			var lookup:Function = getDefinitionByName;
			var MenuController:*;
			try
			{
				MenuController = lookup("com.mcleodgaming.ssf2.controllers.MenuController");
				return Boolean(MenuController && MenuController.paletteUiBlocksCss());
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function pollCssPlaygroundInput(port:int, slot:Object):void
		{
			var SaveData:*;
			var ctrl:*;
			var downStart:Boolean;
			var downEsc:Boolean;
			var downTaunt:Boolean;
			var downGrab:Boolean;
			var downShield:Boolean;
			var pic:MovieClip;
			if (!slot || !slot.character || paletteBlocksCss())
			{
				return;
			};
			try
			{
				SaveData = getDefinitionByName("com.mcleodgaming.ssf2.util.SaveData");
				if (!SaveData || !SaveData.Controllers || port < 1 || port > SaveData.Controllers.length)
				{
					return;
				};
				ctrl = SaveData.Controllers[(port - 1)];
				if (!ctrl)
				{
					return;
				};
				downStart = Boolean(ctrl.IsDown(ctrl._START));
				downEsc = Boolean(m_escapeDown);
				downTaunt = Boolean(ctrl.IsDown(ctrl._TAUNT));
				downGrab = Boolean((ctrl.IsDown(ctrl._GRAB) || ctrl.IsDown(ctrl._SHIELD2)));
				downShield = Boolean(ctrl.IsDown(ctrl._SHIELD));
				if (slot.playground)
				{
					slot.tauntHoldFrames = 0;
					cyclePlaygroundCostume(port, slot, downGrab, downShield);
					if (((downStart && !slot.startHeld) || (downEsc && !slot.escapeHeld)))
					{
						dbg("CSS SOFT-STAGE EXIT port=" + port, true);
						exitPlayground(port, slot);
					};
				}
				else if (String(slot.phase) == "intro_taunt")
				{
					slot.tauntHoldFrames = 0;
				}
				else if (downTaunt)
				{
					slot.tauntHoldFrames = int(slot.tauntHoldFrames) + 1;
					if (!iceClimbersModeOn() && int(slot.tauntHoldFrames) >= PLAYGROUND_HOLD_FRAMES)
					{
						pic = (slot.pic as MovieClip);
						if (m_cssStage && pic)
						{
							bindPortStage(port);
							if (m_cssStage.activatePlayground(port, pic, slot.character))
							{
								slot.playground = true;
								slot.phase = "live";
								slot.age = 0;
								slot.tauntHoldFrames = 0;
								slot.grabHeld = true;
								slot.shieldHeld = true;
								dbg("CSS PLAYGROUND ENTER port=" + port + " (held taunt)", true);
							};
						};
					};
				}
				else
				{
					if (int(slot.tauntHoldFrames) > 0)
					{
						playCssIdleTaunt(slot, ctrl);
					};
					slot.tauntHoldFrames = 0;
				};
				slot.startHeld = downStart;
				slot.escapeHeld = downEsc;
				slot.tauntHeld = downTaunt;
				slot.grabHeld = downGrab;
				slot.shieldHeld = downShield;
			}
			catch (err:*)
			{
				dbg("pollCssPlaygroundInput: " + err);
			};
		}

		/** Short CSS taunt: stick direction picks side/up-down, otherwise neutral/random. */
		private function playCssIdleTaunt(slot:Object, ctrl:*):void
		{
			var character:*;
			var Utils:*;
			var downUp:Boolean;
			var downDown:Boolean;
			var downLeft:Boolean;
			var downRight:Boolean;
			if (!slot || !slot.character)
			{
				return;
			};
			character = slot.character;
			try
			{
				downUp = Boolean(ctrl && ctrl.IsDown(ctrl._UP));
				downDown = Boolean(ctrl && ctrl.IsDown(ctrl._DOWN));
				downLeft = Boolean(ctrl && ctrl.IsDown(ctrl._LEFT));
				downRight = Boolean(ctrl && ctrl.IsDown(ctrl._RIGHT));
				if (character.forceTaunt)
				{
					character.forceTaunt();
				};
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				if (downUp || downDown)
				{
					if (Utils && Utils.hasLabel(character.Stance, "taunt_updown") && character.stancePlayFrame)
					{
						character.stancePlayFrame("taunt_updown");
					};
				}
				else if (downLeft || downRight)
				{
					if (Utils && Utils.hasLabel(character.Stance, "taunt_side") && character.stancePlayFrame)
					{
						character.stancePlayFrame("taunt_side");
					};
				}
				else if (Utils && Utils.hasLabel(character.Stance, "taunt_neutral") && character.stancePlayFrame)
				{
					character.stancePlayFrame("taunt_neutral");
				};
			}
			catch (err:*)
			{
				dbg("playCssIdleTaunt: " + err);
			};
		}

		/** Chip update is cancelled in playground; keep CSS grab/shield costume cycling. */
		private function cyclePlaygroundCostume(port:int, slot:Object, downGrab:Boolean, downShield:Boolean):void
		{
			var menu:*;
			var SoundQueue:*;
			if (!slot)
			{
				return;
			};
			menu = (slot.menu || findCssMenu());
			if (!menu)
			{
				return;
			};
			try
			{
				SoundQueue = getDefinitionByName("com.mcleodgaming.ssf2.audio.SoundQueue");
			}
			catch (sqErr:*)
			{
				SoundQueue = null;
			};
			if (downGrab && !slot.grabHeld)
			{
				if (SoundQueue && SoundQueue.instance)
				{
					SoundQueue.instance.playSoundEffect("menu_hover");
				};
				if (menu.prevCostume)
				{
					menu.prevCostume(port);
				};
			};
			if (downShield && !slot.shieldHeld)
			{
				if (SoundQueue && SoundQueue.instance)
				{
					SoundQueue.instance.playSoundEffect("menu_hover");
				};
				if (menu.nextCostume)
				{
					menu.nextCostume(port);
				};
			};
		}

		private function exitPlayground(port:int, slot:Object):void
		{
			var sprite:MovieClip;
			var pic:MovieClip;
			if (!slot || !slot.character)
			{
				return;
			};
			try
			{
				pic = (slot.pic as MovieClip);
				if (m_cssStage)
				{
					bindPortStage(port);
					// Single restore — avoid double ensureArena that used to re-read
					// inflated pic.height and drop the fighter again.
					m_cssStage.deactivatePort(port, slot.character, pic);
				};
				sprite = (slot.character.MC as MovieClip);
				if (sprite && pic)
				{
					try
					{
						if (slot.character.syncMenuPreviewTeamFromSettings)
						{
							slot.character.syncMenuPreviewTeamFromSettings();
						}
						else if (slot.character.setCostumeAPI)
						{
							slot.character.setCostumeAPI(int(slot.costume), -1);
						};
						if (slot.character.armMenuPreviewIdle)
						{
							slot.character.armMenuPreviewIdle();
						};
					}
					catch (idleErr:*)
					{
					};
				};
				slot.playground = false;
				slot.phase = "idle";
				slot.age = 0;
				slot.tauntHoldFrames = 0;
			}
			catch (err:*)
			{
				dbg("exitPlayground: " + err);
				slot.playground = false;
			};
		}

		private function pollCssTaunt(port:int, slot:Object):void
		{
			pollCssPlaygroundInput(port, slot);
		}

		private function armEscapeListener():void
		{
			var st:*;
			if (m_escapeArmed)
			{
				return;
			};
			st = rootStage();
			if (!st)
			{
				return;
			};
			try
			{
				st.addEventListener(KeyboardEvent.KEY_DOWN, onEscapeKeyDown, false, 0, true);
				st.addEventListener(KeyboardEvent.KEY_UP, onEscapeKeyUp, false, 0, true);
				m_escapeArmed = true;
			}
			catch (err:*)
			{
			};
		}

		private function detachEscapeListener():void
		{
			var st:* = rootStage();
			if (st && m_escapeArmed)
			{
				try
				{
					st.removeEventListener(KeyboardEvent.KEY_DOWN, onEscapeKeyDown);
					st.removeEventListener(KeyboardEvent.KEY_UP, onEscapeKeyUp);
				}
				catch (err:*)
				{
				};
			};
			m_escapeArmed = false;
			m_escapeDown = false;
		}

		private function onEscapeKeyDown(e:KeyboardEvent):void
		{
			if (e && (e.keyCode == Keyboard.ESCAPE || e.keyCode == 27))
			{
				m_escapeDown = true;
			};
		}

		private function onEscapeKeyUp(e:KeyboardEvent):void
		{
			if (e && (e.keyCode == Keyboard.ESCAPE || e.keyCode == 27))
			{
				m_escapeDown = false;
			};
		}

		private function armGrabListener():void
		{
			var st:* = rootStage();
			if (!st || m_grabArmed)
			{
				return;
			};
			try
			{
				st.addEventListener(MouseEvent.MOUSE_DOWN, onGrabMouseDown, true, 0, true);
				st.addEventListener(MouseEvent.MOUSE_MOVE, onGrabMouseMove, true, 0, true);
				st.addEventListener(MouseEvent.MOUSE_UP, onGrabMouseUp, true, 0, true);
				st.addEventListener(Event.MOUSE_LEAVE, onGrabMouseLeave, false, 0, true);
				m_grabArmed = true;
			}
			catch (err:*)
			{
			};
		}

		private function detachGrabListener():void
		{
			var st:* = rootStage();
			if (st && m_grabArmed)
			{
				try
				{
					st.removeEventListener(MouseEvent.MOUSE_DOWN, onGrabMouseDown, true);
					st.removeEventListener(MouseEvent.MOUSE_MOVE, onGrabMouseMove, true);
					st.removeEventListener(MouseEvent.MOUSE_UP, onGrabMouseUp, true);
					st.removeEventListener(Event.MOUSE_LEAVE, onGrabMouseLeave);
				}
				catch (err:*)
				{
				};
			};
			m_grabArmed = false;
		}

		private function cancelGrabDrag():void
		{
			var port:int;
			var slot:Object;
			var k:*;
			port = m_grabPort;
			m_grabPort = 0;
			m_grabVx = 0;
			m_grabVy = 0;
			restoreGrabLift();
			if (port > 0 && m_slots[port])
			{
				slot = m_slots[port];
				try
				{
					if (slot.character && slot.character.Uncapture)
					{
						slot.character.Uncapture();
					};
				}
				catch (uErr:*)
				{
				};
				if (m_cssStage)
				{
					m_cssStage.setToyPhase(port, "idle");
				};
			};
			for (k in m_koTimers)
			{
				delete m_koTimers[k];
			};
			for (k in m_flingUp)
			{
				delete m_flingUp[k];
			};
			for (k in m_flingAge)
			{
				delete m_flingAge[k];
			};
		}

		private function onGrabMouseDown(e:MouseEvent):void
		{
			var port:*;
			var slot:Object;
			var mc:MovieClip;
			var bounds:Rectangle;
			var hitPort:int;
			var local:Point;
			var MenuController:*;
			var root:*;
			var MainCls:*;
			if (!e || m_grabPort > 0 || !m_cssActive || !m_clickDrag)
			{
				return;
			};
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				if (MenuController && MenuController.costumeSelectorDisplay
					&& MenuController.costumeSelectorDisplay.isOnscreen
					&& MenuController.costumeSelectorDisplay.isOnscreen())
				{
					return;
				};
				if (MenuController && MenuController.controlsMenu
					&& MenuController.controlsMenu.isOnscreen
					&& MenuController.controlsMenu.isOnscreen())
				{
					return;
				};
			}
			catch (cosErr:*)
			{
			};
			// Block while nametag dropdown / manage / add popup is open.
			try
			{
				MainCls = getDefinitionByName("com.mcleodgaming.ssf2.Main");
				root = MainCls ? MainCls["Root"] : null;
				if (root)
				{
					if (root.getChildByName("__ssf2mm_profiles_list")
						|| root.getChildByName("__ssf2mm_profiles_manage")
						|| root.getChildByName("__ssf2mm_profiles_popup"))
					{
						return;
					};
				};
			}
			catch (markErr:*)
			{
			};
			hitPort = 0;
			for (port in m_slots)
			{
				slot = m_slots[port];
				if (!slot || !slot.character || !slot.useCharacter)
				{
					continue;
				};
				if (m_cssStage && m_cssStage.getToyPhase(int(port)) == "ko_wait")
				{
					continue;
				};
				try
				{
					mc = (slot.character.MC as MovieClip);
					if (!mc || !mc.stage || !mc.visible)
					{
						continue;
					};
					bounds = mc.getBounds(mc.stage);
					if (bounds && bounds.contains(e.stageX, e.stageY))
					{
						hitPort = int(port);
						break;
					};
				}
				catch (hitErr:*)
				{
				};
			};
			if (hitPort < 1)
			{
				return;
			};
			slot = m_slots[hitPort];
			try
			{
				e.stopPropagation();
				e.preventDefault();
			}
			catch (pe:*)
			{
			};
			m_grabPort = hitPort;
			m_grabLastX = e.stageX;
			m_grabLastY = e.stageY;
			m_grabVx = 0;
			m_grabVy = 0;
			m_grabOffX = 0;
			m_grabOffY = 0;
			if (m_cssStage)
			{
				bindPortStage(hitPort);
				m_cssStage.setToyPhase(hitPort, "grab");
			};
			try
			{
				mc = (slot.character.MC as MovieClip);
				if (mc && mc.parent)
				{
					// Stick visual center under cursor (registration is usually at feet).
					bounds = mc.getBounds(mc.parent);
					if (bounds)
					{
						m_grabOffX = (mc.x - (bounds.x + (bounds.width * 0.5)));
						m_grabOffY = (mc.y - (bounds.y + (bounds.height * 0.5)));
					};
					liftGrabAboveCss(hitPort, slot);
					local = mc.parent.globalToLocal(new Point(e.stageX, e.stageY));
					mc.x = (local.x + m_grabOffX);
					mc.y = (local.y + m_grabOffY);
				};
			}
			catch (offErr:*)
			{
			};
			try
			{
				if (slot.character.Capture)
				{
					slot.character.Capture(-1);
				}
				else if (slot.character.grabAPI)
				{
					slot.character.grabAPI(-1);
				};
			}
			catch (capErr:*)
			{
				dbg("Capture: " + capErr);
			};
			dbg("GRAB start port=" + hitPort);
		}

		/** Reparent StageParent to stage top so fighter draws above CSS chrome. */
		private function liftGrabAboveCss(port:int, slot:Object):void
		{
			var sd:*;
			var parentRef:DisplayObject;
			var st:*;
			var gp:Point;
			var lp:Point;
			restoreGrabLift();
			sd = menuStageForPort(port);
			parentRef = (sd ? (sd.StageParentRef as DisplayObject) : null);
			if (!parentRef || !parentRef.parent)
			{
				return;
			};
			st = rootStage();
			if (!st)
			{
				return;
			};
			try
			{
				m_grabLift = {
					"port": port,
					"display": parentRef,
					"homeParent": parentRef.parent,
					"homeIndex": parentRef.parent.getChildIndex(parentRef),
					"homeX": parentRef.x,
					"homeY": parentRef.y
				};
				gp = parentRef.parent.localToGlobal(new Point(parentRef.x, parentRef.y));
				lp = st.globalToLocal(gp);
				st.addChild(parentRef);
				parentRef.x = lp.x;
				parentRef.y = lp.y;
			}
			catch (liftErr:*)
			{
				m_grabLift = null;
				dbg("liftGrab: " + liftErr);
			};
		}

		private function restoreGrabLift():void
		{
			var parentRef:DisplayObject;
			var homeParent:DisplayObjectContainer;
			var idx:int;
			if (!m_grabLift)
			{
				return;
			};
			try
			{
				parentRef = (m_grabLift.display as DisplayObject);
				homeParent = (m_grabLift.homeParent as DisplayObjectContainer);
				if (parentRef && homeParent)
				{
					parentRef.x = Number(m_grabLift.homeX);
					parentRef.y = Number(m_grabLift.homeY);
					idx = int(m_grabLift.homeIndex);
					if (idx < 0)
					{
						idx = 0;
					};
					if (idx > homeParent.numChildren)
					{
						idx = homeParent.numChildren;
					};
					homeParent.addChildAt(parentRef, Math.min(idx, homeParent.numChildren));
				};
			}
			catch (restoreErr:*)
			{
			};
			m_grabLift = null;
		}

		private function onGrabMouseMove(e:MouseEvent):void
		{
			var slot:Object;
			var mc:MovieClip;
			var parent:DisplayObject;
			var local:Point;
			if (m_grabPort < 1 || !e)
			{
				return;
			};
			slot = m_slots[m_grabPort];
			if (!slot || !slot.character)
			{
				return;
			};
			m_grabVx = (e.stageX - m_grabLastX);
			m_grabVy = (e.stageY - m_grabLastY);
			m_grabLastX = e.stageX;
			m_grabLastY = e.stageY;
			try
			{
				mc = (slot.character.MC as MovieClip);
				if (!mc || !mc.parent)
				{
					return;
				};
				parent = mc.parent;
				local = parent.globalToLocal(new Point(e.stageX, e.stageY));
				mc.x = (local.x + m_grabOffX);
				mc.y = (local.y + m_grabOffY);
				slot.character.XSpeed = 0;
				slot.character.YSpeed = 0;
			}
			catch (dragErr:*)
			{
			};
		}

		private function onGrabMouseUp(e:MouseEvent):void
		{
			finishGrabRelease();
		}

		private function onGrabMouseLeave(e:Event):void
		{
			finishGrabRelease();
		}

		private function finishGrabRelease():void
		{
			var port:int;
			var slot:Object;
			var speed:Number;
			var angle:Number;
			var mc:MovieClip;
			var local:Point;
			port = m_grabPort;
			if (port < 1)
			{
				return;
			};
			m_grabPort = 0;
			// Keep StageParent lifted until KO/respawn so the toss stays above CSS.
			slot = m_slots[port];
			if (!slot || !slot.character)
			{
				if (m_cssStage)
				{
					m_cssStage.setToyPhase(port, "idle");
				};
				return;
			};
			try
			{
				if (slot.character.Uncapture)
				{
					slot.character.Uncapture();
				};
			}
			catch (uErr:*)
			{
			};
			// Pin at cursor so Uncapture / idle snap can't teleport to spawn/top.
			try
			{
				mc = (slot.character.MC as MovieClip);
				if (mc && mc.parent)
				{
					local = mc.parent.globalToLocal(new Point(m_grabLastX, m_grabLastY));
					mc.x = (local.x + m_grabOffX);
					mc.y = (local.y + m_grabOffY);
				};
			}
			catch (pinErr:*)
			{
			};
			speed = Math.sqrt((m_grabVx * m_grabVx) + (m_grabVy * m_grabVy));
			m_flingAge[port] = 0;
			if (m_cssStage)
			{
				bindPortStage(port);
				m_cssStage.setToyPhase(port, "fling");
			};
			if (speed < FLING_MIN)
			{
				// Soft drop still counts as a fling — blast after exit / FLING_MAX_AGE.
				try
				{
					slot.character.XSpeed = (m_grabVx * 0.5);
					slot.character.YSpeed = SOFT_DROP_YSPEED;
					if (slot.character.playMenuPreviewToss)
					{
						slot.character.playMenuPreviewToss("fall");
					};
				}
				catch (softErr:*)
				{
					dbg("soft drop: " + softErr);
				};
				dbg("GRAB soft drop → fling KO port=" + port);
				return;
			};
			angle = (Math.atan2(-(m_grabVy), m_grabVx) * (180 / Math.PI));
			try
			{
				slot.character.XSpeed = (m_grabVx * 1.8);
				slot.character.YSpeed = (m_grabVy * 1.8);
				if (slot.character.applyKnockbackSpeed)
				{
					slot.character.applyKnockbackSpeed(Math.min(speed * 2.2, 55), angle);
				};
				if (slot.character.playMenuPreviewToss)
				{
					slot.character.playMenuPreviewToss("thrown");
				};
			}
			catch (flingErr:*)
			{
				dbg("fling: " + flingErr);
			};
			dbg("FLING port=" + port + " speed=" + int(speed) + " angle=" + int(angle));
		}

		private function tickGrabFling(port:int, slot:Object):void
		{
			var phase:String;
			var side:String;
			var age:int;
			var vx:Number;
			var vy:Number;
			if (!slot || !slot.character || !m_cssStage)
			{
				return;
			};
			phase = m_cssStage.getToyPhase(port);
			if (phase == "ko_wait")
			{
				tickToyKoFx(port);
				return;
			};
			if (phase == "grab")
			{
				return;
			};
			if (phase != "fling")
			{
				return;
			};
			age = (int(m_flingAge[port]) + 1);
			m_flingAge[port] = age;
			try
			{
				vx = Number(slot.character.XSpeed);
				vy = Number(slot.character.YSpeed);
			}
			catch (vErr:*)
			{
				vx = 0;
				vy = 0;
			};
			side = m_cssStage.getKoExitSide(slot.character);
			if (!side && age >= FLING_MAX_AGE)
			{
				if (Math.abs(vx) >= Math.abs(vy) && Math.abs(vx) > 0.5)
				{
					side = ((vx < 0) ? "left" : "right");
				}
				else if (vy < -0.5)
				{
					side = "top";
				}
				else
				{
					side = "bottom";
				};
			};
			if (!side)
			{
				return;
			};
			m_cssStage.setToyPhase(port, "ko_wait");
			toyDbg("BLAST trigger port=" + port + " side=" + side
				+ " vx=" + int(vx) + " vy=" + int(vy) + " age=" + age);
			delete m_flingAge[port];
			delete m_flingUp[port];
			playToyKoFx(port, slot, side);
			m_koTimers[port] = "blast";
			setTimeout(function():void
			{
				var s:Object;
				delete m_koTimers[port];
				if (!m_cssActive)
				{
					return;
				};
				s = m_slots[port];
				clearToyKoFx(port);
				if (!s || !s.character || !m_cssStage)
				{
					return;
				};
				bindPortStage(port);
				m_cssStage.respawnIdle(port, s.character, (s.pic as MovieClip));
				restoreGrabLift();
				try
				{
					syncSlotTeamCostume(port, (s.menu || findCssMenu()));
					if (s.character.MC)
					{
						applyBodyPalette((s.character.MC as MovieClip), port, (s.menu || findCssMenu()));
					};
				}
				catch (reErr:*)
				{
				};
			}, 700);
		}

		/** Always-on toy KO traces (even if DEBUG flag changes). */
		private function toyDbg(msg:String):void
		{
			trace("[css_sprite_preview][toyKO] " + msg);
		}

		/**
		 * Blast fireworks only (screen KO scrapped). Parent to flash Stage; place
		 * deathMC just outside the CSS game rect so the inward burst (cool center)
		 * lands on-screen instead of clipping to red streaks at the edge.
		 */
		private function playToyKoFx(port:int, slot:Object, side:String):void
		{
			var ch:*;
			var layer:*;
			var menuSpace:*;
			var rect:Rectangle;
			var Utils:*;
			var ResourceManager:*;
			var MainCls:*;
			var death:MovieClip;
			var suffix:String;
			var edge:Point;
			var tryIds:Array;
			var i:int;
			var id:String;
			var gw:Number;
			var gh:Number;
			clearToyKoFx(port);
			if (!slot || !slot.character)
			{
				return;
			};
			ch = slot.character;
			try
			{
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				MainCls = getDefinitionByName("com.mcleodgaming.ssf2.Main");
			}
			catch (clsErr:*)
			{
				toyDbg("missing Utils/RM: " + clsErr);
				return;
			};
			gw = Number((MainCls && MainCls.Width) ? MainCls.Width : 640);
			gh = Number((MainCls && MainCls.Height) ? MainCls.Height : 360);
			layer = fxLayer();
			menuSpace = fxMenuSpace();
			rect = fxGameRect(layer, menuSpace, gw, gh);
			toyDbg("blast layer=" + layer + " rect=" + int(rect.x) + "," + int(rect.y)
				+ " " + int(rect.width) + "x" + int(rect.height) + " side=" + side);
			try
			{
				if (ch.beginMenuPreviewToyKO)
				{
					ch.beginMenuPreviewToyKO();
				}
				else if (ch.setVisibility)
				{
					ch.setVisibility(false);
				};
			}
			catch (hideErr:*)
			{
				toyDbg("beginToyKO: " + hideErr);
			};
			if (!layer)
			{
				toyDbg("NO fx layer — sound only");
				playToyKoSound(ch, "deathExplosion");
				return;
			};
			suffix = toyDeathSuffix(slot);
			tryIds = [("deathMC" + suffix), "deathMC_p1", "deathMC_p2", "deathMC_p3", "deathMC_p4", "deathMC"];
			death = null;
			for (i = 0; i < tryIds.length; i++)
			{
				id = String(tryIds[i]);
				try
				{
					death = (ResourceManager.getLibraryMC(id) as MovieClip);
				}
				catch (dErr:*)
				{
					death = null;
				};
				if (death)
				{
					toyDbg("deathMC id=" + id + " frames=" + death.totalFrames);
					break;
				};
			};
			if (!death)
			{
				toyDbg("NO deathMC — sound only");
				playToyKoSound(ch, "deathExplosion");
				return;
			};
			edge = toyKoEdgePoint(slot, side, layer, rect);
			death.x = edge.x;
			death.y = edge.y;
			death.rotation = 0;
			if (side == "left")
			{
				death.rotation = 90;
			}
			else if (side == "right")
			{
				death.rotation = 270;
			}
			else if (side == "top")
			{
				death.rotation = 180;
			};
			death.scaleX = 1.75;
			death.scaleY = 1.75;
			death.visible = true;
			death.alpha = 1;
			death.gotoAndStop(1);
			if (Utils.recursiveMovieClipPlay)
			{
				Utils.recursiveMovieClipPlay(death, false);
			};
			layer.addChild(death);
			m_toyFx[port] = {
				"kind": "blast",
				"holder": null,
				"star": null,
				"death": death,
				"frame": 0
			};
			toyDbg("BLAST side=" + side + " at " + int(death.x) + "," + int(death.y)
				+ " b=" + death.getBounds(layer));
			playToyKoSound(ch, "deathExplosion");
		}

		/** Same display list as grab-lifted StageParent (flash Stage). */
		private function fxLayer():*
		{
			return (rootStage());
		}

		/** CSS menu Container — 0..Width / 0..Height space for placement math. */
		private function fxMenuSpace():*
		{
			var menu:*;
			menu = findCssMenu();
			if (menu && menu.Container)
			{
				return (menu.Container);
			};
			if (menu && menu.SubMenu)
			{
				return (menu.SubMenu);
			};
			try
			{
				return (getDefinitionByName("com.mcleodgaming.ssf2.Main")["Root"]);
			}
			catch (err:*)
			{
			};
			return (null);
		}

		/** Visible game rect in fxLayer coordinates. */
		private function fxGameRect(layer:*, menuSpace:*, gw:Number, gh:Number):Rectangle
		{
			var tl:Point;
			var br:Point;
			if (layer && menuSpace)
			{
				try
				{
					tl = layer.globalToLocal(menuSpace.localToGlobal(new Point(0, 0)));
					br = layer.globalToLocal(menuSpace.localToGlobal(new Point(gw, gh)));
					return (new Rectangle(
						Math.min(tl.x, br.x),
						Math.min(tl.y, br.y),
						Math.abs(br.x - tl.x),
						Math.abs(br.y - tl.y)));
				}
				catch (err:*)
				{
					toyDbg("fxGameRect fail: " + err);
				};
			};
			return (new Rectangle(0, 0, gw, gh));
		}

		private function tickToyKoFx(port:int):void
		{
			var fx:Object;
			var Utils:*;
			var clip:MovieClip;
			fx = m_toyFx[port];
			if (!fx)
			{
				return;
			};
			fx.frame = (int(fx.frame) + 1);
			try
			{
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
			}
			catch (err:*)
			{
				return;
			};
			clip = (fx.death as MovieClip);
			if (clip && clip.parent)
			{
				try
				{
					if (clip.currentFrame < clip.totalFrames)
					{
						Utils.advanceFrame(clip);
					};
					if (Utils.recursiveMovieClipPlay)
					{
						Utils.recursiveMovieClipPlay(clip, true, false, false);
					};
				}
				catch (dErr:*)
				{
					toyDbg("tick blast: " + dErr);
				};
			};
		}

		private function clearToyKoFx(port:int):void
		{
			var fx:Object;
			var clip:MovieClip;
			fx = m_toyFx[port];
			delete m_toyFx[port];
			if (!fx)
			{
				return;
			};
			try
			{
				clip = (fx.star as MovieClip);
				if (clip && clip.parent)
				{
					clip.parent.removeChild(clip);
				};
			}
			catch (e1:*)
			{
			};
			try
			{
				clip = (fx.holder as MovieClip);
				if (clip)
				{
					clip.visible = false;
					clip.gotoAndStop(1);
					if (clip.parent)
					{
						clip.parent.removeChild(clip);
					};
				};
			}
			catch (e2:*)
			{
			};
			try
			{
				clip = (fx.death as MovieClip);
				if (clip && clip.parent)
				{
					clip.parent.removeChild(clip);
				};
			}
			catch (e3:*)
			{
			};
		}

		private function playToyKoSound(ch:*, id:String):void
		{
			var SoundQueue:*;
			toyDbg("sfx try id=" + id);
			try
			{
				if (ch && ch.playGlobalSound)
				{
					ch.playGlobalSound(id);
					toyDbg("sfx via Character " + id);
					return;
				};
			}
			catch (e1:*)
			{
				toyDbg("sfx Character fail: " + e1);
			};
			try
			{
				SoundQueue = getDefinitionByName("com.mcleodgaming.ssf2.util.SoundQueue");
				if (SoundQueue && SoundQueue.instance && SoundQueue.instance.playSoundEffect)
				{
					SoundQueue.instance.playSoundEffect(id, 1);
					toyDbg("sfx via SoundQueue " + id);
				};
			}
			catch (e2:*)
			{
				toyDbg("sfx SoundQueue FAIL: " + e2);
			};
		}

		private function toyDeathSuffix(slot:Object):String
		{
			var menu:*;
			var team:int;
			menu = (slot ? slot.menu : null);
			if (!menu)
			{
				menu = findCssMenu();
			};
			try
			{
				team = int(menu.GameObj.PlayerSettings[0].team);
			}
			catch (err:*)
			{
				team = -1;
			};
			if (team == 1)
			{
				return ("_p1");
			};
			if (team == 2)
			{
				return ("_p4");
			};
			if (team == 3)
			{
				return ("_p2");
			};
			return ("_p1");
		}

		private function toyKoEdgePoint(slot:Object, side:String, layer:*, rect:Rectangle):Point
		{
			var mc:MovieClip;
			var gp:Point;
			var lp:Point;
			var cx:Number;
			var cy:Number;
			var out:Number;
			var left:Number;
			var right:Number;
			var top:Number;
			var bottom:Number;
			if (!rect)
			{
				rect = new Rectangle(0, 0, 640, 360);
			};
			// Match-style: sit just outside the view so the inward burst (cool center)
			// fills the edge instead of clipping to streak tips.
			out = 70;
			left = (rect.x - out);
			right = ((rect.x + rect.width) + out);
			top = (rect.y - out);
			bottom = ((rect.y + rect.height) + out);
			cx = (rect.x + (rect.width * 0.5));
			cy = (rect.y + (rect.height * 0.55));
			try
			{
				mc = (slot.character.MC as MovieClip);
				if (mc && layer)
				{
					gp = mc.localToGlobal(new Point(0, 0));
					lp = layer.globalToLocal(gp);
					cx = lp.x;
					cy = lp.y;
				};
			}
			catch (err:*)
			{
			};
			if (cx < (rect.x + 40))
			{
				cx = (rect.x + 40);
			};
			if (cx > ((rect.x + rect.width) - 40))
			{
				cx = ((rect.x + rect.width) - 40);
			};
			if (cy < (rect.y + 40))
			{
				cy = (rect.y + 40);
			};
			if (cy > ((rect.y + rect.height) - 40))
			{
				cy = ((rect.y + rect.height) - 40);
			};
			if (side == "left")
			{
				return (new Point(left, cy));
			};
			if (side == "right")
			{
				return (new Point(right, cy));
			};
			if (side == "top")
			{
				return (new Point(cx, top));
			};
			return (new Point(cx, bottom));
		}

		private function ensureMenuPreviewStage(game:*, port:int=1):Boolean
		{
			var SSF2API:*;
			var sd:*;
			if (!m_cssActive)
			{
				return (false);
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (port < 1)
				{
					port = 1;
				};
				sd = m_menuStages[port];
				if (sd && sd.IsMenuPreview)
				{
					bindPortStage(port);
					return (true);
				};
				sd = SSF2API.createMenuPreviewStage(game);
				if (!sd)
				{
					dbg("createMenuPreviewStage returned null port=" + port, true);
					return (false);
				};
				m_menuStages[port] = sd;
				bindPortStage(port);
				dbg("menu StageData ready port=" + port);
				return (true);
			}
			catch (err:*)
			{
				dbg("ensureMenuPreviewStage: " + err, true);
				delete m_menuStages[port];
				return (false);
			};
			return (false);
		}

		private function menuStageForPort(port:int):*
		{
			return (m_menuStages[port]);
		}

		/** Point soft SSF2API + CssStageSession at this port's StageData. */
		private function bindPortStage(port:int):Boolean
		{
			var SSF2API:*;
			var sd:*;
			var GameController:*;
			if (!m_cssActive)
			{
				return (false);
			};
			sd = m_menuStages[port];
			if (!sd)
			{
				return (false);
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				// Skip only when a real match owns the API — menu-preview ActiveScripts
				// still report isReady(); allow rebinding between CSS ports.
				if (SSF2API.isReady && SSF2API.isReady()
					&& SSF2API.isMenuPreview && !SSF2API.isMenuPreview())
				{
					dbg("bindPortStage SKIP live match owns API port=" + port);
					return (false);
				};
				if (SSF2API.bindMenuPreviewStage)
				{
					SSF2API.bindMenuPreviewStage(sd);
				}
				else
				{
					SSF2API.init(sd);
				};
				// Taunt FLA scripts read GameController.stageData.GameRef.GameMode —
				// point it at the menu-preview StageData so CSS does not NPE.
				try
				{
					GameController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.GameController");
					if (GameController && sd && sd.IsMenuPreview)
					{
						GameController.stageData = sd;
					};
				}
				catch (gcErr:*)
				{
				};
			}
			catch (bindErr:*)
			{
			};
			if (m_cssStage)
			{
				m_cssStage.setStageData(sd);
			};
			return (true);
		}

		/**
		 * Tear down one menu-preview StageData without rebinding SSF2API onto it.
		 * Re-bind + dispose was stealing then deiniting a live match API mid-fight.
		 */
		private function disposeOneMenuPreviewStageData(SSF2API:*, sd:*):void
		{
			var GameController:*;
			if (!sd)
			{
				return;
			};
			try
			{
				GameController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.GameController");
				if (GameController && GameController.stageData == sd)
				{
					GameController.stageData = null;
				};
			}
			catch (gcErr:*)
			{
			};
			try
			{
				if (SSF2API && SSF2API.isMenuPreviewOwner && SSF2API.isMenuPreviewOwner(sd))
				{
					if (SSF2API.disposeMenuPreviewStage)
					{
						SSF2API.disposeMenuPreviewStage();
					}
					else if (sd.disposeMenuPreview)
					{
						sd.disposeMenuPreview();
					};
				}
				else if (sd.disposeMenuPreview)
				{
					sd.disposeMenuPreview();
				};
			}
			catch (oneErr:*)
			{
			};
		}

		private function disposeMenuPreviewStage():void
		{
			var SSF2API:*;
			var port:*;
			var sd:*;
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				for (port in m_menuStages)
				{
					sd = m_menuStages[port];
					disposeOneMenuPreviewStageData(SSF2API, sd);
				};
			}
			catch (err:*)
			{
			};
			m_menuStages = {};
		}

		/** Goto taunt frames then apply body costume palette. */
		private function poseAndPaint(sprite:MovieClip, port:int, menu:*, Utils:*, restartAnim:Boolean):void
		{
			var stance:MovieClip;
			var rootTaunt:String;
			armTimelineApi(sprite, port);
			injectTimelineApiDeep(sprite, port);
			stripFrameScriptsDeep(sprite);
			rootTaunt = firstLabel(sprite, ["stand", "idle", "loop"], Utils);
			if (!rootTaunt)
			{
				rootTaunt = firstLabel(sprite, ["taunt"], Utils);
			};
			dbg("pose root first -> " + rootTaunt);
			if (Utils && rootTaunt)
			{
				safeGotoStripped(sprite, rootTaunt, Utils);
			};
			stance = (sprite["stance"] as MovieClip);
			if (stance)
			{
				armTimelineApi(stance, port);
				injectTimelineApiDeep(stance, port);
				stripFrameScriptsDeep(stance);
			};
			hideDebugParts(sprite);
			applyBodyPalette(sprite, port, menu);
			if (restartAnim)
			{
				startTauntAnim(port, sprite, menu, Utils);
			};
		}

		private function paletteDebug(port:int, menu:*):String
		{
			var settings:*;
			var ResourceManager:*;
			var Utils:*;
			var colorObj:Object;
			var n:int;
			try
			{
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				settings = menu.GameObj.PlayerSettings[(port - 1)];
				colorObj = ResourceManager.getCostume(String(settings.character), Utils.getColorString(int(settings.team)), int(settings.costume));
				if (!colorObj)
				{
					return ("costume=null char=" + settings.character + " id=" + settings.costume);
				};
				n = 0;
				if (colorObj.paletteSwap)
				{
					try
					{
						n = int(colorObj.paletteSwap.length);
					}
					catch (err:*)
					{
						n = -1;
					};
				};
				return ("char=" + settings.character + " costume=" + settings.costume
					+ " team=" + settings.team + " swapLen=" + n
					+ " hasPA=" + Boolean(colorObj.paletteSwapPA));
			}
			catch (err2:*)
			{
				return ("paletteDebug err " + err2);
			};
			return ("");
		}

		/**
		 * Recolor like Character.updatePaletteSwap: team-aware setColorFilterCharacter.
		 * Never replacePaletteDeep the whole fighter — that freezes (full SWF bitmap walk).
		 */
		private function applyBodyPalette(sprite:MovieClip, port:int, menu:*):void
		{
			var Utils:*;
			var settings:*;
			var team:int;
			var costume:int;
			var statsName:String;
			if (!sprite || !menu)
			{
				dbg("applyBodyPalette skip null");
				return;
			};
			try
			{
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				settings = menu.GameObj.PlayerSettings[(port - 1)];
				team = int(settings.team);
				costume = int(settings.costume);
				statsName = String(settings.character);
				if (!statsName || statsName == "xp" || statsName == "random")
				{
					dbg("applyBodyPalette skip statsName=" + statsName);
					return;
				};
				Utils.setColorFilterCharacter(sprite, team, statsName, costume, false, true);
				dbg("setColorFilterCharacter OK char=" + statsName + " team=" + team + " costume=" + costume);
				if (m_slots[port])
				{
					m_slots[port].costume = costume;
				};
			}
			catch (err:*)
			{
				dbg("applyBodyPalette error: " + err, true);
			};
		}

		/** Engine-style: deep-walk stance bitmaps only (cacheOriginal restores between frames). */
		private function paintStance(sprite:MovieClip, paint:*, Utils:*):void
		{
			var stance:MovieClip;
			if (!sprite || !Utils)
			{
				return;
			};
			stance = (sprite["stance"] as MovieClip);
			if (!stance)
			{
				return;
			};
			if (!paint)
			{
				return;
			};
			if (!Utils || !("replacePaletteDeep" in Utils))
			{
				return;
			};
			// replacePaletteDeep walks the full stance SWF — stubbed in Shell; never call it here.
		}

		/**
		 * Painted fallback (no Character host, e.g. sandbag): stand/idle only.
		 * No taunt timeline — avoids item-holder / weird taunt poses on CSS.
		 */
		private function startIdleAnim(port:int, sprite:MovieClip, menu:*, Utils:*):void
		{
			var stance:MovieClip;
			var rootIdle:String;
			var stanceIdle:String;
			var end:int;
			var start:int;
			ensureMenuPreviewApi();
			sprite[MARK + "Port"] = port;
			armTimelineApi(sprite, port);
			injectTimelineApiDeep(sprite, port);
			stripFrameScriptsDeep(sprite);
			rootIdle = firstLabel(sprite, ["stand", "idle", "loop"], Utils);
			if (!rootIdle)
			{
				rootIdle = firstLabel(sprite, ["taunt"], Utils);
			};
			if (Utils && rootIdle)
			{
				safeGotoStripped(sprite, rootIdle, Utils);
			};
			stance = (sprite["stance"] as MovieClip);
			if (stance)
			{
				armTimelineApi(stance, port);
				injectTimelineApiDeep(stance, port);
				stripFrameScriptsDeep(stance);
			};
			stanceIdle = firstLabel(stance, ["wait", "wait1", "wait2", "idle", "loop", "stand", "blink"], Utils);
			if (!stanceIdle)
			{
				stanceIdle = pickRandomTauntLabel(stance, Utils);
			};
			// Prefer a longer idle segment when "loop" is a tiny clip (e.g. ganondorf).
			if (stance && stanceIdle == "loop")
			{
				end = labelEndFrame(stance, "loop");
				start = int(stance.currentFrame);
				if ((end - start) < 20)
				{
					stanceIdle = firstLabel(stance, ["wait", "wait1", "wait2", "idle", "resume"], Utils) || stanceIdle;
				};
			};
			if (Utils && stance && stanceIdle)
			{
				safeGotoStripped(stance, stanceIdle, Utils);
				injectTimelineApiDeep(stance, port);
			};
			hideDebugParts(sprite);
			applyBodyPalette(sprite, port, menu);
			start = (stance ? int(stance.currentFrame) : 1);
			end = labelEndFrame(stance, stanceIdle);
			m_slots[port] = {
				"sprite": sprite,
				"stance": stance,
				"phase": "idle",
				"rootLabel": rootIdle,
				"stanceLabel": stanceIdle,
				"stanceEnd": end,
				"stanceStart": start,
				"age": 0,
				"menu": menu,
				"paint": slotPaint(port, menu),
				"costume": ((menu && menu.GameObj) ? int(menu.GameObj.PlayerSettings[(port - 1)].costume) : -1),
				"statsName": ((menu && menu.GameObj) ? String(menu.GameObj.PlayerSettings[(port - 1)].character) : ""),
				"resourceId": ((menu && menu.GameObj)
					? String(menu.GameObj.PlayerSettings[(port - 1)].character)
					: ""),
				"useCharacter": false,
				"playground": false,
				"jumpHeld": false,
				"assetMode": 0
			};
			if (sprite && sprite[MARK + "Char"])
			{
				m_slots[port].statsName = String(sprite[MARK + "Char"]);
				m_slots[port].resourceId = String(sprite[MARK + "Char"]);
			};
			dbg("startIdle root=" + rootIdle + " stance=" + stanceIdle
				+ " startFrame=" + start + " endFrame=" + end
				+ " stanceLabels=" + labelNames(stance)
				+ " hasPaint=" + Boolean(m_slots[port].paint), true);
		}

		/**
		 * Random taunt + API stubs. Timeline AS is neutralized before advances
		 * (FLA scripts NPE without a Character host — debugger always prints those).
		 * Sounds play via Stats / stubs instead.
		 */
		private function startTauntAnim(port:int, sprite:MovieClip, menu:*, Utils:*):void
		{
			var stance:MovieClip;
			var rootTaunt:String;
			var stanceTaunt:String;
			var end:int;
			var start:int;
			ensureMenuPreviewApi();
			sprite[MARK + "Port"] = port;
			armTimelineApi(sprite, port);
			injectTimelineApiDeep(sprite, port);
			stripFrameScriptsDeep(sprite);
			rootTaunt = firstLabel(sprite, ["taunt"], Utils);
			if (!rootTaunt)
			{
				rootTaunt = firstLabel(sprite, ["stand", "idle"], Utils);
			};
			if (Utils && rootTaunt)
			{
				safeGotoStripped(sprite, rootTaunt, Utils);
			};
			stance = (sprite["stance"] as MovieClip);
			if (stance)
			{
				armTimelineApi(stance, port);
				injectTimelineApiDeep(stance, port);
				stripFrameScriptsDeep(stance);
			};
			stanceTaunt = pickRandomTauntLabel(stance, Utils);
			if (Utils && stance && stanceTaunt)
			{
				safeGotoStripped(stance, stanceTaunt, Utils);
				injectTimelineApiDeep(stance, port);
			};
			hideDebugParts(sprite);
			applyBodyPalette(sprite, port, menu);
			start = (stance ? int(stance.currentFrame) : 1);
			end = labelEndFrame(stance, stanceTaunt);
			m_slots[port] = {
				"sprite": sprite,
				"stance": stance,
				"phase": ((stanceTaunt && stanceTaunt.indexOf("taunt") == 0) ? "taunt" : "idle"),
				"rootLabel": rootTaunt,
				"stanceLabel": stanceTaunt,
				"stanceEnd": end,
				"stanceStart": start,
				"age": 0,
				"menu": menu,
				"paint": slotPaint(port, menu),
				"costume": ((menu && menu.GameObj) ? int(menu.GameObj.PlayerSettings[(port - 1)].costume) : -1),
				"statsName": ((menu && menu.GameObj) ? String(menu.GameObj.PlayerSettings[(port - 1)].character) : ""),
				"resourceId": ((menu && menu.GameObj)
					? String(menu.GameObj.PlayerSettings[(port - 1)].character)
					: "")
			};
			// Prefer resolve statsName/resource from sprite mark when available.
			if (sprite && sprite[MARK + "Char"])
			{
				m_slots[port].statsName = String(sprite[MARK + "Char"]);
				m_slots[port].resourceId = String(sprite[MARK + "Char"]);
			};
			playTauntSoundsForLabel(port, menu, stanceTaunt);
			dbg("startTaunt root=" + rootTaunt + " stance=" + stanceTaunt
				+ " startFrame=" + start + " endFrame=" + end
				+ " total=" + (stance ? stance.totalFrames : -1)
				+ " stanceLabels=" + labelNames(stance)
				+ " hasPaint=" + Boolean(m_slots[port].paint), true);
			if (m_slots[port].phase != "taunt")
			{
				dbg("no taunt stance label — idle/loop only");
				goIdle(m_slots[port], Utils);
			};
		}

		private function pickRandomTauntLabel(stance:MovieClip, Utils:*):String
		{
			var pool:Array;
			var i:int;
			var lab:String;
			var pick:String;
			pool = [];
			if (!stance || !Utils)
			{
				return (null);
			};
			for each (lab in ["taunt_neutral", "taunt_side", "taunt_updown", "taunt"])
			{
				try
				{
					if (Utils.hasLabel(stance, lab))
					{
						pool.push(lab);
					};
				}
				catch (err:*)
				{
				};
			};
			if (pool.length == 0)
			{
				return (firstLabel(stance, ["loop", "idle"], Utils));
			};
			try
			{
				i = int(getDefinitionByName("com.mcleodgaming.ssf2.util.Utils").randomInteger(0, (pool.length - 1)));
			}
			catch (randErr:*)
			{
				i = int((Math.random() * pool.length));
			};
			if (i < 0 || i >= pool.length)
			{
				i = 0;
			};
			pick = String(pool[i]);
			dbg("pickRandomTaunt " + pick + " from [" + pool.join(",") + "]");
			return (pick);
		}

		private function goIdle(slot:Object, Utils:*):void
		{
			var sprite:MovieClip;
			var stance:MovieClip;
			var rootIdle:String;
			var stanceIdle:String;
			var port:int;
			if (!slot)
			{
				return;
			};
			slot.phase = "idle";
			slot.age = 0;
			sprite = (slot.sprite as MovieClip);
			port = findPortFromSlot(slot);
			if (Utils && sprite)
			{
				rootIdle = firstLabel(sprite, ["stand", "idle"], Utils);
				if (rootIdle)
				{
					safeGotoStripped(sprite, rootIdle, Utils);
				};
			};
			stance = (sprite ? (sprite["stance"] as MovieClip) : null);
			slot.stance = stance;
			if (stance)
			{
				armTimelineApi(stance, port);
				injectTimelineApiDeep(stance, port);
				stripFrameScriptsDeep(stance);
			};
			stanceIdle = firstLabel(stance, ["loop", "idle", "blink", "stand"], Utils);
			if (Utils && stance && stanceIdle)
			{
				safeGotoStripped(stance, stanceIdle, Utils);
				injectTimelineApiDeep(stance, port);
			};
			slot.rootLabel = rootIdle;
			slot.stanceLabel = stanceIdle;
			slot.stanceStart = (stance ? int(stance.currentFrame) : 1);
			slot.stanceEnd = labelEndFrame(stance, stanceIdle);
			if (sprite && slot.menu)
			{
				applyBodyPalette(sprite, port, slot.menu);
			}
			else if (sprite && slot.paint && Utils)
			{
				paintStance(sprite, slot.paint, Utils);
			};
			dbg("goIdle root=" + rootIdle + " stance=" + stanceIdle
				+ " frame=" + (stance ? stance.currentFrame : -1) + " end=" + slot.stanceEnd);
		}

		private function slotPaint(port:int, menu:*):*
		{
			var Utils:*;
			var ResourceManager:*;
			var settings:*;
			var colorObj:Object;
			try
			{
				if (m_slots[port] && m_slots[port].paint)
				{
					return (m_slots[port].paint);
				};
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				settings = menu.GameObj.PlayerSettings[(port - 1)];
				colorObj = ResourceManager.getCostume(String(settings.character), Utils.getColorString(int(settings.team)), int(settings.costume));
				return (colorObj ? colorObj.paletteSwap : null);
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function findPortFromSlot(slot:Object):int
		{
			var port:*;
			for (port in m_slots)
			{
				if (m_slots[port] == slot)
				{
					return (int(port));
				};
			};
			return (1);
		}

		/** Soft-init SSF2API so timeline scripts can call getCamera/attachEffect on CSS. */
		private function ensureMenuPreviewApi():void
		{
			var SSF2API:*;
			var self:CssSpritePreviewMod = this;
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (!SSF2API.enableMenuPreview)
				{
					return;
				};
				SSF2API.enableMenuPreview({
					"attachEffect": function(id:*, options:Object=null):MovieClip
					{
						return (self.stubAttachEffect(self.previewPort(), null, id, options));
					},
					"attachEffectOverlay": function(id:*, options:Object=null):MovieClip
					{
						return (self.stubAttachEffect(self.previewPort(), null, id, options));
					}
				});
			}
			catch (err:*)
			{
				dbg("ensureMenuPreviewApi: " + err);
			};
		}

		private function disableMenuPreviewApi():void
		{
			var SSF2API:*;
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (SSF2API.disableMenuPreview)
				{
					SSF2API.disableMenuPreview();
				};
			}
			catch (err:*)
			{
			};
		}

		private function previewPort():int
		{
			var port:*;
			for (port in m_slots)
			{
				if (m_slots[port] && m_slots[port].phase == "taunt")
				{
					return (int(port));
				};
			};
			for (port in m_slots)
			{
				return (int(port));
			};
			return (1);
		}

		/**
		 * Timeline scripts call playCharacterSound / attachEffect on the clip (or parents).
		 * Inject no-crash stubs so they behave like a mini Character host.
		 * Capture-phase FRAME_CONSTRUCTED fires before frame scripts — inject APIs
		 * onto nested Taunts_* clips without stripping their SFX scripts.
		 */
		private function armTimelineApi(root:MovieClip, port:int):void
		{
			if (!root)
			{
				return;
			};
			root[MARK + "Port"] = port;
			if (root[MARK + "Guard"])
			{
				return;
			};
			root[MARK + "Guard"] = true;
			try
			{
				root.addEventListener(Event.FRAME_CONSTRUCTED, onFrameConstructedApi, true, 999, true);
			}
			catch (e0:*)
			{
				root.addEventListener(Event.FRAME_CONSTRUCTED, onFrameConstructedApi, false, 999, true);
			};
			try
			{
				root.addEventListener(Event.ADDED, onPreviewChildAdded, true, 999, true);
			}
			catch (e1:*)
			{
			};
		}

		private function onPreviewChildAdded(e:Event):void
		{
			var t:* = e.target;
			var port:int;
			var node:DisplayObject;
			if (!(t is MovieClip))
			{
				return;
			};
			port = 0;
			node = (t as DisplayObject);
			while (node)
			{
				if (node[MARK + "Port"] != null)
				{
					port = int(node[MARK + "Port"]);
					break;
				};
				node = node.parent;
			};
			if (port > 0)
			{
				injectTimelineApi(t as MovieClip, port);
			};
		}

		private function onFrameConstructedApi(e:Event):void
		{
			var t:* = e.target;
			var port:int;
			var node:DisplayObject;
			var mc:MovieClip;
			if (!(t is MovieClip))
			{
				return;
			};
			mc = (t as MovieClip);
			port = 0;
			node = (t as DisplayObject);
			while (node)
			{
				if (node[MARK + "Port"] != null)
				{
					port = int(node[MARK + "Port"]);
					break;
				};
				node = node.parent;
			};
			if (port > 0)
			{
				injectTimelineApi(mc, port);
			};
		}

		private function stopTauntChannel():void
		{
			if (m_tauntChannel)
			{
				try
				{
					m_tauntChannel.stop();
				}
				catch (e:*)
				{
				};
				m_tauntChannel = null;
			};
		}

		private function frameScriptNoop():void
		{
		}

		/** Strip timeline AS, goto label/frame, strip again (avoids FLA #1009). */
		private function safeGotoStripped(mc:MovieClip, labelOrFrame:*, Utils:*=null):void
		{
			if (!mc)
			{
				return;
			};
			stripFrameScriptsDeep(mc);
			try
			{
				if (Utils && (labelOrFrame is String))
				{
					Utils.safeGotoAndStop(mc, String(labelOrFrame));
				}
				else
				{
					mc.gotoAndStop(labelOrFrame);
					mc.stop();
				};
			}
			catch (err:*)
			{
				dbg("safeGotoStripped: " + err);
			};
			stripFrameScriptsDeep(mc);
		}

		/** Replace timeline AS with no-ops so gotoAndStop cannot throw #1009. */
		private function stripFrameScripts(mc:MovieClip):void
		{
			var i:int;
			var total:int;
			if (!mc)
			{
				return;
			};
			try
			{
				total = int(mc.totalFrames);
				for (i = 0; i < total; i++)
				{
					mc.addFrameScript(i, frameScriptNoop);
				};
			}
			catch (err:*)
			{
			};
		}

		private function stripFrameScriptsDeep(mc:MovieClip, depth:int=14):void
		{
			var i:int;
			var child:DisplayObject;
			if (!mc || depth < 0)
			{
				return;
			};
			stripFrameScripts(mc);
			try
			{
				for (i = 0; i < mc.numChildren; i++)
				{
					child = mc.getChildAt(i);
					if (child is MovieClip)
					{
						stripFrameScriptsDeep(child as MovieClip, (depth - 1));
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function injectTimelineApiDeep(mc:MovieClip, port:int, depth:int=12):void
		{
			var i:int;
			var child:DisplayObject;
			if (!mc || depth < 0)
			{
				return;
			};
			injectTimelineApi(mc, port);
			try
			{
				for (i = 0; i < mc.numChildren; i++)
				{
					child = mc.getChildAt(i);
					if (child is MovieClip)
					{
						injectTimelineApiDeep(child as MovieClip, port, (depth - 1));
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function injectTimelineApi(mc:MovieClip, port:int):void
		{
			var self:CssSpritePreviewMod = this;
			if (!mc || mc[API_MARK])
			{
				return;
			};
			mc[API_MARK] = true;
			mc[MARK + "Port"] = port;
			mc["playCharacterSound"] = function(soundID:String=""):int
			{
				return (self.stubPlayCharacterSound(port, soundID));
			};
			mc["playVoiceSound"] = function(soundID:*=-1):int
			{
				return (-1);
			};
			mc["playAttackSound"] = function(soundID:*=-1):int
			{
				return (-1);
			};
			mc["playSound"] = function(linkage:*=null, vfx:Boolean=false):int
			{
				return (self.stubPlayLinkage(port, linkage, vfx));
			};
			mc["playGlobalSound"] = function(soundID:String=""):int
			{
				return (self.stubPlayLinkage(port, soundID, false));
			};
			mc["attachEffect"] = function(id:*=null, options:Object=null):MovieClip
			{
				return (self.stubAttachEffect(port, mc, id, options));
			};
			mc["attachEffectOverlay"] = function(id:*=null, options:Object=null):MovieClip
			{
				return (self.stubAttachEffect(port, mc, id, options));
			};
			mc["toIdle"] = function(e:*=null):void
			{
			};
			mc["toLand"] = function(e:*=null):void
			{
			};
			mc["toHeavyLand"] = function(e:*=null):void
			{
			};
			mc["toHelpless"] = function(e:*=null):void
			{
			};
			mc["endAttack"] = function(a:*=null, b:*=null):void
			{
			};
			mc["forceEndAttack"] = function(e:*=null):void
			{
			};
			mc["faceLeft"] = function():void
			{
			};
			mc["faceRight"] = function():void
			{
			};
			mc["fireProjectile"] = function(...rest):*
			{
				return (null);
			};
			mc["createTimer"] = function(...rest):void
			{
			};
			mc["destroyTimer"] = function(...rest):void
			{
			};
		}

		private function stubPlayCharacterSound(port:int, soundID:String):int
		{
			var Stats:*;
			var SoundQueue:*;
			var ResourceManager:*;
			var stats:*;
			var sounds:*;
			var id:String;
			var statsName:String;
			try
			{
				if (!soundID)
				{
					return (-1);
				};
				statsName = slotStatsName(port);
				if (!statsName)
				{
					return (-1);
				};
				Stats = getDefinitionByName("com.mcleodgaming.ssf2.engine.Stats");
				SoundQueue = getDefinitionByName("com.mcleodgaming.ssf2.audio.SoundQueue");
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				stats = Stats.getStats(statsName, -1);
				sounds = (stats ? stats.Sounds : null);
				// Only play mapped Stats.Sounds entries — never treat the key as a linkage.
				if (!(sounds && sounds[soundID] != null && sounds[soundID] != undefined))
				{
					return (-1);
				};
				id = String(sounds[soundID]);
				if (sounds[(soundID + "2")] != null && Math.random() > 0.5)
				{
					id = String(sounds[(soundID + "2")]);
				};
				if (!id || !tryPlaySoundId(SoundQueue, ResourceManager, id))
				{
					return (-1);
				};
				dbg("stubPlayCharacterSound key=" + soundID + " -> " + id);
				return (1);
			}
			catch (err:*)
			{
				dbg("stubPlayCharacterSound err: " + err);
			};
			return (-1);
		}

		private function stubPlayLinkage(port:int, linkage:*, vfx:Boolean):int
		{
			var SoundQueue:*;
			var id:String;
			try
			{
				if (linkage is Array)
				{
					id = String(linkage[0]);
				}
				else
				{
					id = String(linkage || "");
				};
				if (!id)
				{
					return (-1);
				};
				SoundQueue = getDefinitionByName("com.mcleodgaming.ssf2.audio.SoundQueue");
				if (vfx)
				{
					return (int(SoundQueue.instance.playVoiceEffect(id)));
				};
				return (int(SoundQueue.instance.playSoundEffect(id)));
			}
			catch (err:*)
			{
			};
			return (-1);
		}

		private function stubAttachEffect(port:int, host:MovieClip, id:*, options:Object):MovieClip
		{
			var ResourceManager:*;
			var fx:MovieClip;
			var sprite:MovieClip;
			var ox:Number;
			var oy:Number;
			try
			{
				if (id == null)
				{
					return (new MovieClip());
				};
				// Skip crashy global sparks in menu preview.
				if ((id is String) && String(id).indexOf("global_spark") == 0)
				{
					return (new MovieClip());
				};
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				fx = (ResourceManager.getLibraryMC(String(id)) as MovieClip);
				if (!fx)
				{
					return (new MovieClip());
				};
				options = (options || {});
				ox = Number(((options.x !== undefined) ? options.x : 0));
				oy = Number(((options.y !== undefined) ? options.y : 0));
				sprite = ((m_slots[port] && m_slots[port].sprite) ? (m_slots[port].sprite as MovieClip) : host);
				fx.mouseEnabled = false;
				fx.mouseChildren = false;
				fx[MARK + "Fx"] = true;
				fx.x = ox;
				fx.y = oy;
				if (sprite)
				{
					sprite.addChild(fx);
				}
				else if (host)
				{
					host.addChild(fx);
				};
				injectTimelineApiDeep(fx, port);
				try
				{
					fx.gotoAndPlay(1);
				}
				catch (playErr:*)
				{
					try
					{
						fx.play();
					}
					catch (playErr2:*)
					{
					};
				};
				dbg("stubAttachEffect " + id);
				return (fx);
			}
			catch (err:*)
			{
				dbg("stubAttachEffect err: " + err);
			};
			return (new MovieClip());
		}

		private function slotStatsName(port:int):String
		{
			var menu:*;
			try
			{
				if (m_slots[port] && m_slots[port].statsName)
				{
					return (String(m_slots[port].statsName));
				};
				menu = (m_slots[port] ? m_slots[port].menu : findCssMenu());
				if (menu && menu.GameObj)
				{
					return (String(menu.GameObj.PlayerSettings[(port - 1)].character || ""));
				};
			}
			catch (err:*)
			{
			};
			return ("");
		}

		/**
		 * Advance one frame with scripts neutralized. Stop before the label's last
		 * frame when possible (cleanup scripts often live there).
		 */
		private function advanceInLabel(mc:MovieClip, label:String, end:int, port:int=0):Boolean
		{
			var next:int;
			var stopAt:int;
			if (!mc || !label)
			{
				return (false);
			};
			try
			{
				if (String(mc.currentLabel || "") != label)
				{
					return (false);
				};
				// Inclusive end from labelEndFrame — do not enter the final frame.
				stopAt = ((end > 1) ? (end - 1) : end);
				if (mc.currentFrame >= stopAt || mc.currentFrame >= end)
				{
					return (false);
				};
				next = (int(mc.currentFrame) + 1);
				if (next > stopAt)
				{
					return (false);
				};
				safeGotoStripped(mc, next);
				injectTimelineApiDeep(mc, port);
				return (String(mc.currentLabel || "") == label);
			}
			catch (err:*)
			{
				dbg("advanceInLabel err: " + err);
				try
				{
					mc.stop();
					stripFrameScriptsDeep(mc);
				}
				catch (err2:*)
				{
				};
			};
			return (false);
		}

		private function armUncaughtGuard(extraLi:*=null):void
		{
			var st:*;
			var li:*;
			var Main:*;
			try
			{
				armUncaughtOnLoaderInfo(extraLi);
			}
			catch (extraErr:*)
			{
			};
			st = rootStage();
			if (st)
			{
				try
				{
					li = st.loaderInfo;
					if (li && li.uncaughtErrorEvents && !m_uncaughtArmed)
					{
						armUncaughtOnLoaderInfo(li);
						m_uncaughtArmed = true;
						dbg("uncaught guard armed on stage loaderInfo");
					};
				}
				catch (err:*)
				{
				};
			};
			try
			{
				Main = getDefinitionByName("com.mcleodgaming.ssf2.Main");
				if (Main && Main.Root && Main.Root.loaderInfo)
				{
					armUncaughtOnLoaderInfo(Main.Root.loaderInfo);
				};
			}
			catch (mainErr:*)
			{
			};
			armNativeUncaught();
		}

		/** AIR debug dialog is owned by NativeApplication, not just LoaderInfo. */
		private function armNativeUncaught():void
		{
			var app:*;
			if (m_nativeUncaughtArmed)
			{
				return;
			};
			try
			{
				app = NativeApplication.nativeApplication;
				if (app && app.uncaughtErrorEvents)
				{
					app.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtPreview, false, int.MAX_VALUE, false);
					app.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtPreview, true, int.MAX_VALUE, false);
					m_nativeUncaughtArmed = true;
					dbg("uncaught guard armed on NativeApplication");
				};
			}
			catch (err:*)
			{
			};
		}

		/** Arm character SWF domain so nested Taunts_* frame #1009s are swallowable. */
		private function armUncaughtOnResource(resId:String):void
		{
			var ResourceManager:*;
			var res:*;
			var li:*;
			if (!resId)
			{
				return;
			};
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				res = ResourceManager.getResourceByID(resId);
				if (res && res.MC && res.MC.loaderInfo)
				{
					li = res.MC.loaderInfo;
					armUncaughtOnLoaderInfo(li);
					dbg("uncaught guard armed on resource " + resId);
				};
			}
			catch (err:*)
			{
			};
			armNativeUncaught();
		}

		private function armUncaughtOnLoaderInfo(li:*):void
		{
			var key:String;
			if (!li || !li.uncaughtErrorEvents)
			{
				return;
			};
			try
			{
				key = String(li.url || li);
				if (m_uncaughtArmedLis[key])
				{
					return;
				};
				li.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtPreview, false, int.MAX_VALUE, false);
				li.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtPreview, true, int.MAX_VALUE, false);
				m_uncaughtArmedLis[key] = li;
			}
			catch (err:*)
			{
			};
		}

		/** Drop CSS uncaught listeners so match bake errors only hit ssf2_stream. */
		private function disarmUncaughtOnResources():void
		{
			var key:*;
			var li:*;
			for (key in m_uncaughtArmedLis)
			{
				li = m_uncaughtArmedLis[key];
				try
				{
					if (li && li.uncaughtErrorEvents)
					{
						li.uncaughtErrorEvents.removeEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtPreview, false);
						li.uncaughtErrorEvents.removeEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtPreview, true);
					};
				}
				catch (rmErr:*)
				{
				};
				delete m_uncaughtArmedLis[key];
			};
			m_uncaughtArmedLis = {};
		}

		/**
		 * Dismiss AIR dialog for CSS preview timeline NPEs (hero taunts, etc.).
		 * Do not stopImmediatePropagation — ssf2_stream may also log.
		 * No-op outside CSS so match HitBoxManager errors are not attributed here.
		 */
		private function onUncaughtPreview(e:UncaughtErrorEvent):void
		{
			var err:*;
			var msg:String;
			var stack:String;
			var head:String;
			var now:int;
			if (!m_cssActive)
			{
				return;
			};
			try
			{
				try
				{
					e.preventDefault();
				}
				catch (pdErr:*)
				{
				};
				err = e ? e.error : null;
				msg = "";
				stack = "";
				if (err is Error)
				{
					msg = String((err as Error).message || err);
					try
					{
						stack = String((err as Error).getStackTrace() || "");
					}
					catch (stErr:*)
					{
					};
				}
				else if (err is ErrorEvent)
				{
					msg = String((err as ErrorEvent).text || err);
				}
				else
				{
					msg = String(err);
				};
				if (msg.length < 1)
				{
					msg = "(unknown error)";
				};
				head = msg.split("\n")[0];
				now = getTimer();
				if (head == m_uncaughtDedupMsg && (now - m_uncaughtDedupMs) < 2000)
				{
					return;
				};
				m_uncaughtDedupMsg = head;
				m_uncaughtDedupMs = now;
				appendGameLog("UNCAUGHT " + head);
				if (stack && stack.length > 0)
				{
					appendGameLog("UNCAUGHT stack:\n" + stack.split("\n").slice(0, 12).join("\n"));
				};
			}
			catch (handlerErr:*)
			{
				try
				{
					e.preventDefault();
				}
				catch (pe:*)
				{
				};
			};
		}

		/** Append to data/ssf2mm/game.log for Output → SSF2 Game. */
		private function appendGameLog(msg:String):void
		{
			var line:String;
			var file:File;
			var stream:FileStream;
			var MH:Class;
			var abs:String;
			line = "[css_sprite_preview] " + msg;
			trace(line);
			try
			{
				MH = getDefinitionByName("com.mcleodgaming.ssf2.modhost.ModHost") as Class;
				if (MH && MH["appendGameLog"])
				{
					MH["appendGameLog"](line);
					return;
				};
			}
			catch (hostErr:*)
			{
			};
			try
			{
				abs = "";
				try
				{
					MH = getDefinitionByName("com.mcleodgaming.ssf2.modhost.ModHost") as Class;
					if (MH && MH["getGameLogPath"])
					{
						abs = String(MH["getGameLogPath"]() || "");
					};
				}
				catch (mhErr:*)
				{
				};
				if (abs && abs.length > 0)
				{
					file = new File(abs);
				}
				else
				{
					file = File.applicationDirectory.resolvePath("data/ssf2mm/game.log");
				};
				file.parent.createDirectory();
				stream = new FileStream();
				stream.open(file, FileMode.APPEND);
				stream.writeUTFBytes(line + "\n");
				stream.close();
			}
			catch (logErr:*)
			{
			};
		}

		/** Keep CSS portrait under the fighter. Replaces any stale PA. */
		private function keepPortraitBehind(pa:DisplayObject, pic:MovieClip, statsName:String=null):void
		{
			try
			{
				PortraitBox.park(pa, pic, PA_MARK, statsName);
			}
			catch (err:*)
			{
				dbg("keepPortraitBehind: " + err);
			};
		}

		/** Current's boxes miss the clip after Back. The select hook still has the menu that owns it. */
		private function menuForClip(charMC:DisplayObject):*
		{
			var current:*;
			var which:String;
			current = findCssMenu();
			which = PortraitBox.pick(findPortForDisplayObject(charMC, current), findPortForDisplayObject(charMC, m_selectMenu));
			if (which == "select")
			{
				appendGameLog("costume paint menu=select");
				return m_selectMenu;
			};
			return current;
		}

		/** Remove portraits that don't match the current character. */
		private function purgeStalePortraits(pic:MovieClip, statsName:String):void
		{
			var i:int;
			var child:DisplayObject;
			var removeList:Array;
			if (!pic)
			{
				return;
			};
			removeList = [];
			try
			{
				for (i = 0; i < pic.numChildren; i++)
				{
					child = pic.getChildAt(i);
					if (!child || (!(child.name == "mc_pa") && !child[PA_MARK]))
					{
						continue;
					};
					if (statsName && String(child[PA_MARK + "Char"] || "") == statsName)
					{
						continue;
					};
					removeList.push(child);
				};
				for (i = 0; i < removeList.length; i++)
				{
					child = (removeList[i] as DisplayObject);
					if (child && child.parent)
					{
						child.parent.removeChild(child);
					};
				};
			}
			catch (err:*)
			{
			};
		}

		/** Costume L/R paints getChildByName("mc") (our fighter) — recolor mc_pa ourselves. */
		private function recolorPortraitBehind(port:int, menu:*, character:String, costume:int):void
		{
			ensurePortraitBehind(port, menu, character, costume);
		}

		/** Ensure mc_pa exists under pic (create from library if missing), then recolor. */
		private function ensurePortraitBehind(port:int, menu:*, character:String, costume:int):void
		{
			var ResourceManager:*;
			var pic:MovieClip;
			var pa:MovieClip;
			var team:int;
			var statsName:String;
			var expansion:Number;
			try
			{
				if (!menu || !menu.CharSelectionBoxes || port < 1 || !character || character == "random")
				{
					return;
				};
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				pic = (menu.CharSelectionBoxes[(port - 1)].getChildByName("pic") as MovieClip);
				if (!pic)
				{
					return;
				};
				statsName = character;
				expansion = Number(menu.GameObj.PlayerSettings[(port - 1)].expansion);
				team = int(menu.GameObj.PlayerSettings[(port - 1)].team);
				pa = (pic.getChildByName("mc_pa") as MovieClip);
				if (pa && statsName && String(pa[PA_MARK + "Char"] || "") != statsName)
				{
					try
					{
						if (pa.parent)
						{
							pa.parent.removeChild(pa);
						};
					}
					catch (rmErr:*)
					{
					};
					pa = null;
				};
				if (!pa)
				{
					pa = createPortraitMC(ResourceManager, statsName, expansion);
					dbg("ensurePortraitBehind create port=" + port + " char=" + statsName
						+ " ok=" + Boolean(pa), true);
					if (pa)
					{
						keepPortraitBehind(pa, pic, statsName);
					};
				};
				if (!pa)
				{
					dbg("ensurePortraitBehind MISSING PA port=" + port + " char=" + statsName, true);
					return;
				};
				paintPortrait(pa, team, statsName, costume);
				pa.alpha = 1;
				pa.visible = true;
				pa[PA_MARK] = true;
				pa[PA_MARK + "Char"] = statsName;
				if (pa.parent == pic)
				{
					pic.setChildIndex(pa, 0);
				};
			}
			catch (err:*)
			{
				dbg("ensurePortraitBehind: " + err, true);
			};
		}

		private function createPortraitMC(ResourceManager:*, statsName:String, expansion:Number):MovieClip
		{
			var pa:MovieClip;
			if (!ResourceManager || !statsName)
			{
				return (null);
			};
			try
			{
				/* Mapped packs use expansionNum < 0 — still prefer folder charselect over Mario. */
				if (ResourceManager.getExpansionCharSelectMC)
				{
					pa = (ResourceManager.getExpansionCharSelectMC(statsName) as MovieClip);
				};
				if (!pa)
				{
					pa = (ResourceManager.getLibraryMC((statsName + "_charselect")) as MovieClip);
				};
			}
			catch (err:*)
			{
			};
			return (pa);
		}

		/** Put StageParent (fighter) above playerTxt; keep pic/PA behind the name. */
		private function raiseFighterAboveName(port:int, menu:*):void
		{
			var box:MovieClip;
			var pic:MovieClip;
			var nameObj:DisplayObject;
			var stage:*;
			var parentRef:DisplayObject;
			var nameIdx:int;
			var picIdx:int;
			if (!menu || !menu.CharSelectionBoxes || port < 1)
			{
				return;
			};
			try
			{
				box = (menu.CharSelectionBoxes[(port - 1)] as MovieClip);
				if (!box)
				{
					return;
				};
				pic = (box.getChildByName("pic") as MovieClip);
				nameObj = (box.getChildByName("playerTxt") as DisplayObject);
				// PA lives in pic — keep pic behind the name plate.
				if (pic && nameObj && pic.parent == box && nameObj.parent == box)
				{
					picIdx = box.getChildIndex(pic);
					nameIdx = box.getChildIndex(nameObj);
					if (picIdx > nameIdx)
					{
						box.setChildIndex(pic, nameIdx);
					};
				};
				stage = menuStageForPort(port);
				parentRef = (stage ? (stage.StageParentRef as DisplayObject) : null);
				if (parentRef && parentRef.parent == box)
				{
					box.setChildIndex(parentRef, (box.numChildren - 1));
				}
				else if (parentRef && pic && parentRef.parent == pic)
				{
					// Fallback if arena still parented under pic.
					pic.setChildIndex(parentRef, (pic.numChildren - 1));
				};
			}
			catch (err:*)
			{
			};
		}

		private function clearPending(port:int):void
		{
			delete m_pending[port];
			delete m_pendingRes[port];
		}

		/** Ensure pic has a child named mc so CharacterSelectMenu.removePic cannot #2007. */
		private function ensureNamedMc(pic:MovieClip, ResourceManager:*):void
		{
			var blank:MovieClip;
			var cur:DisplayObject;
			if (!pic)
			{
				return;
			};
			try
			{
				cur = pic.getChildByName("mc");
				if (cur)
				{
					return;
				};
				if (ResourceManager)
				{
					blank = (ResourceManager.getLibraryMC("blankmc") as MovieClip);
				};
				if (!blank)
				{
					blank = new MovieClip();
				};
				blank.name = "mc";
				pic.addChild(blank);
			}
			catch (err:*)
			{
				dbg("ensureNamedMc: " + err);
			};
		}

		/**
		 * Same path as Character spawn: ResourceManager.getLibraryMC(LinkageID).
		 * Some packs export under a different SymbolClass (nessbase / dkong / sonicremastered).
		 */
		private function makeFighterMC(linkage:String, resId:String, ResourceManager:*):MovieClip
		{
			var names:Array;
			var i:int;
			var name:String;
			var mc:MovieClip;
			var res:*;
			var domain:*;
			var tried:Array;
			if (!linkage)
			{
				return (null);
			};
			tried = [];
			// Engine path — must run after character.ssf is loaded.
			mc = tryLibraryFighter(ResourceManager, linkage, tried);
			if (mc)
			{
				return (mc);
			};
			if (resId && resId != linkage)
			{
				mc = tryLibraryFighter(ResourceManager, resId, tried);
				if (mc)
				{
					return (mc);
				};
			};
			// Known SymbolClass aliases where export != StatsName/LinkageID.
			names = knownFighterAliases(linkage, resId);
			for (i = 0; i < names.length; i++)
			{
				mc = tryLibraryFighter(ResourceManager, String(names[i]), tried);
				if (mc)
				{
					return (mc);
				};
			};
			try
			{
				res = ResourceManager.getResourceByID(resId || linkage);
			}
			catch (resErr:*)
			{
				res = null;
			};
			if (res && res.MC && res.MC.loaderInfo && res.MC.loaderInfo.applicationDomain)
			{
				domain = res.MC.loaderInfo.applicationDomain;
				names = collectClassNameCandidates(linkage, resId, domain);
				mc = tryInstantiateFighter(domain, names, (resId || linkage));
				if (mc)
				{
					return (mc);
				};
				mc = scanDomainForFighter(domain, (resId || linkage));
				if (mc)
				{
					return (mc);
				};
			};
			names = collectClassNameCandidates(linkage, resId, null);
			for (i = 0; i < names.length; i++)
			{
				name = String(names[i]);
				if (!name)
				{
					continue;
				};
				mc = tryLibraryFighter(ResourceManager, name, tried);
				if (mc)
				{
					return (mc);
				};
			};
			dbg("makeFighterMC exhausted linkage=" + linkage + " res=" + resId
				+ " tried=[" + tried.join(",") + "]", true);
			return (null);
		}

		/** Export names that differ from roster/stats ids (from SymbolClass tags). */
		private function knownFighterAliases(linkage:String, resId:String):Array
		{
			var id:String = normalizeId(linkage || resId || "");
			var out:Array = [];
			if (id == "ness")
			{
				out.push("nessbase");
			};
			if (id == "sonic")
			{
				out.push("sonicremastered");
			};
			if (id == "donkeykong")
			{
				out.push("dkong");
				out.push("DonkeyKong");
			};
			if (id == "metaknight")
			{
				out.push("meta_knight");
			};
			if (id == "captainfalcon")
			{
				out.push("falcon");
			};
			if (id == "blackmage")
			{
				out.push("black_mage");
			};
			if (id == "gameandwatch")
			{
				out.push("game_and_watch");
			};
			if (id == "bandanadee")
			{
				out.push("bandana_dee");
			};
			if (id == "sandbag")
			{
				out.push("Sandbag");
			};
			return (out);
		}

		/**
		 * Last resort: instantiate every non-_fla SymbolClass and pick the first
		 * MovieClip that has a stance child (real fighter root).
		 */
		private function scanDomainForFighter(domain:*, resId:String):MovieClip
		{
			var q:*;
			var i:int;
			var qn:String;
			var shortName:String;
			var cls:Class;
			var obj:*;
			var mc:MovieClip;
			var best:MovieClip;
			var bestName:String;
			var bestScore:int;
			var score:int;
			if (!domain || !domain.getQualifiedDefinitionNames)
			{
				return (null);
			};
			best = null;
			bestName = null;
			bestScore = -1;
			try
			{
				q = domain.getQualifiedDefinitionNames();
				for (i = 0; i < q.length; i++)
				{
					qn = String(q[i]);
					if (qn.indexOf("_fla.") >= 0 || qn.indexOf("_fla::") >= 0)
					{
						continue;
					};
					shortName = ((qn.indexOf("::") >= 0) ? qn.split("::").pop() : qn);
					if (shortName.indexOf(".") >= 0)
					{
						shortName = shortName.split(".").pop();
					};
					// Skip frame sheets / HUD / FX exports.
					if (shortName.match(/_\d+$/) || shortName.toLowerCase().indexOf("hud") >= 0
						|| shortName.toLowerCase().indexOf("icon") >= 0
						|| shortName.toLowerCase().indexOf("head") >= 0
						|| shortName.toLowerCase().indexOf("effect") >= 0
						|| shortName.toLowerCase().indexOf("spark") >= 0)
					{
						continue;
					};
					if (!domain.hasDefinition(shortName) && !domain.hasDefinition(qn))
					{
						continue;
					};
					try
					{
						cls = (domain.hasDefinition(shortName)
							? (domain.getDefinition(shortName) as Class)
							: (domain.getDefinition(qn) as Class));
						obj = new cls();
						mc = (obj as MovieClip);
						if (!mc || !(mc["stance"] is MovieClip))
						{
							continue;
						};
						score = int(mc.totalFrames);
						if (normalizeId(shortName).indexOf(normalizeId(resId)) >= 0
							|| normalizeId(resId).indexOf(normalizeId(shortName)) >= 0)
						{
							score += 1000;
						};
						if (score > bestScore)
						{
							bestScore = score;
							best = mc;
							bestName = shortName;
							dbg("makeFighterMC domain scan candidate=" + shortName
								+ " frames=" + mc.totalFrames + " res=" + resId);
						};
					}
					catch (instErr:*)
					{
					};
				};
			}
			catch (err:*)
			{
				dbg("scanDomainForFighter: " + err);
			};
			if (best)
			{
				best["__cssLibName"] = bestName;
				dbg("makeFighterMC domain scan OK res=" + resId + " name=" + bestName);
			};
			return (best);
		}

		private function tryLibraryFighter(ResourceManager:*, name:String, tried:Array):MovieClip
		{
			var mc:MovieClip;
			var i:int;
			if (!name || !ResourceManager)
			{
				return (null);
			};
			if (tried)
			{
				for (i = 0; i < tried.length; i++)
				{
					if (String(tried[i]) == name)
					{
						return (null);
					};
				};
				tried.push(name);
			};
			try
			{
				mc = (ResourceManager.getLibraryMC(name) as MovieClip);
				if (mc && looksLikeFighter(mc))
				{
					dbg("makeFighterMC library OK name=" + name);
					return (mc);
				};
				if (mc && !looksLikeFighter(mc))
				{
					dbg("makeFighterMC library reject (not fighter) name=" + name
						+ " frames=" + mc.totalFrames);
				};
			}
			catch (libErr:*)
			{
				dbg("makeFighterMC library threw name=" + name + " " + libErr);
			};
			return (null);
		}

		private function tryInstantiateFighter(domain:*, names:Array, resId:String):MovieClip
		{
			var i:int;
			var name:String;
			var cls:Class;
			var obj:*;
			var mc:MovieClip;
			var fallback:MovieClip;
			fallback = null;
			for (i = 0; i < names.length; i++)
			{
				name = String(names[i]);
				if (!name || !domain.hasDefinition(name))
				{
					continue;
				};
				try
				{
					cls = (domain.getDefinition(name) as Class);
					obj = new cls();
					mc = (obj as MovieClip);
					if (!mc)
					{
						continue;
					};
					if (looksLikeFighter(mc))
					{
						dbg("makeFighterMC domain OK name=" + name + " res=" + resId);
						return (mc);
					};
					if (!fallback)
					{
						fallback = mc;
					};
				}
				catch (domErr:*)
				{
					dbg("makeFighterMC domain err name=" + name + " " + domErr);
				};
			};
			if (fallback)
			{
				dbg("makeFighterMC domain fallback (no stance) res=" + resId);
			};
			return (fallback);
		}

		private function looksLikeFighter(mc:MovieClip):Boolean
		{
			if (!mc)
			{
				return (false);
			};
			try
			{
				if (mc["stance"] is MovieClip)
				{
					return (true);
				};
				if (mc.totalFrames > 20)
				{
					return (true);
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function collectClassNameCandidates(linkage:String, resId:String, domain:*):Array
		{
			var out:Array = [];
			var seen:Object = {};
			var push:Function = function(n:String):void
			{
				if (n && !seen[n])
				{
					seen[n] = true;
					out.push(n);
				};
			};
			var i:int;
			var q:*;
			var qn:String;
			var shortName:String;
			var normLink:String;
			// Prefer CapCase / known aliases before raw lowercase linkage (avoids
			// non-fighter exports that share the id string).
			if (linkage.length > 0)
			{
				push(linkage.charAt(0).toUpperCase() + linkage.substring(1));
			};
			if (linkage == "donkeykong" || resId == "donkeykong")
			{
				push("DonkeyKong");
				push("dk");
				push("dkong");
			};
			if (linkage == "blackmage" || resId == "blackmage")
			{
				push("black_mage");
				push("BlackMage");
				push("Black_Mage");
			};
			if (linkage == "captainfalcon" || resId == "captainfalcon")
			{
				push("CaptainFalcon");
				push("falcon");
				push("Falcon");
			};
			if (linkage == "gameandwatch" || resId == "gameandwatch")
			{
				push("GameAndWatch");
				push("game_and_watch");
			};
			if (linkage == "metaknight" || resId == "metaknight")
			{
				push("MetaKnight");
				push("meta_knight");
			};
			if (linkage == "bandanadee" || resId == "bandanadee")
			{
				push("BandanaDee");
				push("bandana_dee");
			};
			if (linkage == "ness" || resId == "ness")
			{
				push("Ness");
				push("nessbase");
			};
			if (linkage == "sonic" || resId == "sonic")
			{
				push("Sonic");
				push("sonicremastered");
			};
			push(linkage);
			if (resId && resId != linkage)
			{
				push(resId);
			};
			if (domain && domain.getQualifiedDefinitionNames)
			{
				try
				{
					q = domain.getQualifiedDefinitionNames();
					normLink = normalizeId(linkage);
					for (i = 0; i < q.length; i++)
					{
						qn = String(q[i]);
						if (qn.indexOf("::") >= 0)
						{
							shortName = qn.split("::").pop();
						}
						else
						{
							if (qn.indexOf(".") >= 0)
							{
								shortName = qn.split(".").pop();
							}
							else
							{
								shortName = qn;
							};
						};
						if (normalizeId(shortName) == normLink)
						{
							push(shortName);
							push(qn);
						};
					};
				}
				catch (scanErr:*)
				{
					dbg("definition scan: " + scanErr);
				};
			};
			return (out);
		}

		private function normalizeId(s:String):String
		{
			if (!s)
			{
				return ("");
			};
			return (s.toLowerCase().split("_").join(""));
		}

		/** Play voice for the chosen taunt direction via Character sound keys + fallbacks. */
		private function playTauntSoundsForLabel(port:int, menu:*, stanceLabel:String):void
		{
			var keys:Array;
			var i:int;
			var low:String;
			var played:Boolean;
			var dir:String;
			dir = tauntDirection(stanceLabel);
			keys = soundsKeysForDirection(port, dir);
			if (DEBUG)
			{
				dbg("tauntSounds dir=" + dir + " statsKeys=[" + dumpTauntSoundKeys(port) + "] try=[" + keys.join(",") + "]");
			};
			played = false;
			for (i = 0; i < keys.length; i++)
			{
				if (stubPlayCharacterSound(port, String(keys[i])) >= 0)
				{
					played = true;
					break;
				};
			};
			if (!played)
			{
				playTauntSound(port, menu, stanceLabel);
			};
		}

		private function tauntDirection(stanceLabel:String):String
		{
			var low:String = String(stanceLabel || "").toLowerCase();
			if (low.indexOf("side") >= 0)
			{
				return ("side");
			};
			if (low.indexOf("updown") >= 0 || low.indexOf("up_down") >= 0)
			{
				return ("updown");
			};
			if (low.indexOf("neutral") >= 0)
			{
				return ("neutral");
			};
			return ("neutral");
		}

		private function soundsKeysForDirection(port:int, dir:String):Array
		{
			var defaults:Array;
			var out:Array;
			var sounds:*;
			var key:*;
			var low:String;
			var Stats:*;
			var stats:*;
			var statsName:String;
			if (dir == "side")
			{
				defaults = ["staunt", "taunt_side", "taunt2", "taunt"];
			}
			else if (dir == "updown")
			{
				defaults = ["utaunt", "dtaunt", "taunt_updown", "taunt3", "taunt"];
			}
			else
			{
				defaults = ["taunt", "taunt_neutral", "taunt1", "staunt"];
			};
			out = defaults.concat();
			try
			{
				statsName = slotStatsName(port);
				Stats = getDefinitionByName("com.mcleodgaming.ssf2.engine.Stats");
				stats = Stats.getStats(statsName, -1);
				sounds = (stats ? stats.Sounds : null);
				if (sounds)
				{
					for (key in sounds)
					{
						low = String(key).toLowerCase();
						if (low.indexOf("taunt") < 0)
						{
							continue;
						};
						if (dir == "side" && (low.indexOf("side") >= 0 || low.indexOf("staunt") >= 0 || low == "taunt2"))
						{
							out.unshift(String(key));
						}
						else if (dir == "updown" && (low.indexOf("up") >= 0 || low.indexOf("down") >= 0
							|| low.indexOf("utaunt") >= 0 || low.indexOf("dtaunt") >= 0))
						{
							out.unshift(String(key));
						}
						else if (dir == "neutral" && low.indexOf("side") < 0 && low.indexOf("up") < 0
							&& low.indexOf("down") < 0 && low.indexOf("staunt") < 0)
						{
							out.unshift(String(key));
						};
					};
				};
			}
			catch (err:*)
			{
			};
			return (out);
		}

		private function dumpTauntSoundKeys(port:int):String
		{
			var Stats:*;
			var stats:*;
			var sounds:*;
			var key:*;
			var parts:Array;
			try
			{
				Stats = getDefinitionByName("com.mcleodgaming.ssf2.engine.Stats");
				stats = Stats.getStats(slotStatsName(port), -1);
				sounds = (stats ? stats.Sounds : null);
				parts = [];
				if (sounds)
				{
					for (key in sounds)
					{
						if (String(key).toLowerCase().indexOf("taunt") >= 0
							|| String(sounds[key]).toLowerCase().indexOf("taunt") >= 0)
						{
							parts.push(String(key) + "=" + String(sounds[key]));
						};
					};
				};
				return (parts.join(","));
			}
			catch (err:*)
			{
			};
			return ("");
		}

		/** Play taunt VFX/SFX from Stats.Sounds, aliases, then domain Sound exports. */
		private function playTauntSound(port:int, menu:*, preferLabel:String=null):void
		{
			var SoundQueue:*;
			var ResourceManager:*;
			var Stats:*;
			var settings:*;
			var stats:*;
			var statsName:String;
			var sounds:*;
			var key:*;
			var candidates:Array;
			var i:int;
			var id:String;
			var res:*;
			var domain:*;
			var played:Boolean;
			try
			{
				if (!menu || !menu.GameObj)
				{
					return;
				};
				settings = menu.GameObj.PlayerSettings[(port - 1)];
				statsName = String(settings.character || "");
				if (!statsName || statsName == "random" || statsName == "xp")
				{
					return;
				};
				SoundQueue = getDefinitionByName("com.mcleodgaming.ssf2.audio.SoundQueue");
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				candidates = [];
				try
				{
					Stats = getDefinitionByName("com.mcleodgaming.ssf2.engine.Stats");
					stats = Stats.getStats(statsName, -1);
					sounds = (stats ? stats.Sounds : null);
					if (sounds)
					{
						for each (key in ["taunt", "taunt1", "taunt2", "taunt3", "taunt_neutral", "staunt", "utaunt", "dtaunt"])
						{
							if (sounds[key])
							{
								candidates.push(String(sounds[key]));
							};
						};
						for (key in sounds)
						{
							if (sounds[key] && (String(key).toLowerCase().indexOf("taunt") >= 0
								|| String(sounds[key]).toLowerCase().indexOf("taunt") >= 0))
							{
								candidates.push(String(sounds[key]));
							};
						};
					};
				}
				catch (statsErr:*)
				{
				};
				candidates = candidates.concat(guessTauntSoundIds(statsName));
				try
				{
					res = ResourceManager.getResourceByID(statsName);
					if (res && res.MC && res.MC.loaderInfo)
					{
						domain = res.MC.loaderInfo.applicationDomain;
						candidates = candidates.concat(scanDomainTauntSounds(domain, statsName));
					};
				}
				catch (domErr:*)
				{
				};
				candidates = prioritizeTauntSounds(candidates, preferLabel, statsName);
				played = false;
				for (i = 0; i < candidates.length; i++)
				{
					id = String(candidates[i]);
					if (!id || played)
					{
						continue;
					};
					if (tryPlaySoundId(SoundQueue, ResourceManager, id))
					{
						dbg("playTauntSound " + id);
						played = true;
					};
				};
				if (!played)
				{
					dbg("playTauntSound none for " + statsName
						+ " candidates=" + candidates.slice(0, 8).join(","));
				};
			}
			catch (err:*)
			{
				dbg("playTauntSound err: " + err);
			};
		}

		private function guessTauntSoundIds(statsName:String):Array
		{
			var ids:Array = [];
			var aliases:Array = [statsName];
			var a:String;
			var i:int;
			if (statsName == "blackmage")
			{
				aliases.push("bm", "black_mage");
			};
			if (statsName == "bomberman")
			{
				aliases.push("bman", "bomber");
			};
			if (statsName == "captainfalcon")
			{
				aliases.push("cfalcon", "falcon");
			};
			if (statsName == "donkeykong")
			{
				aliases.push("dk", "dkong");
			};
			if (statsName == "gameandwatch")
			{
				aliases.push("gnw", "gaw");
			};
			if (statsName == "metaknight")
			{
				aliases.push("mk", "meta_knight");
			};
			if (statsName == "ness")
			{
				aliases.push("nessbase");
			};
			for (i = 0; i < aliases.length; i++)
			{
				a = String(aliases[i]);
				ids.push(a + "_taunt");
				ids.push(a + "_taunt_neutral");
				ids.push(a + "_taunt1");
				ids.push(a + "_taunt2");
				ids.push(a + "_taunt3");
				ids.push(a + "_tauntSide");
				ids.push(a + "_staunt0");
				ids.push(a + "_taunts0");
				ids.push(a + "_utaunt");
				ids.push(a + "_dtaunt");
				ids.push("ssf2_snd_vfx_" + a + "_taunt01");
				ids.push("ssf2_snd_sfx_" + a + "_taunt01");
			};
			return (ids);
		}

		private function scanDomainTauntSounds(domain:*, statsName:String):Array
		{
			var out:Array = [];
			var q:*;
			var i:int;
			var qn:String;
			var shortName:String;
			var low:String;
			var cls:Class;
			var obj:*;
			var prefixes:Array;
			var pref:String;
			var okPrefix:Boolean;
			if (statsName && m_soundCache[statsName])
			{
				return ((m_soundCache[statsName] as Array).concat());
			};
			if (!domain || !domain.getQualifiedDefinitionNames)
			{
				return (out);
			};
			prefixes = soundPrefixesFor(statsName);
			try
			{
				q = domain.getQualifiedDefinitionNames();
				for (i = 0; i < q.length; i++)
				{
					qn = String(q[i]);
					shortName = ((qn.indexOf("::") >= 0) ? qn.split("::").pop() : qn);
					if (shortName.indexOf(".") >= 0)
					{
						shortName = shortName.split(".").pop();
					};
					low = shortName.toLowerCase();
					if (low.indexOf("taunt") < 0)
					{
						continue;
					};
					// Skip multi-frame sheet exports (taunt1_12, dtaunt15). Single
					// digit voices like ness_taunt2 / sonic_taunt1 must stay.
					if (low.match(/taunt\d+_\d+$/) || low.match(/[sdufb]?taunt\d{2,}$/))
					{
						continue;
					};
					okPrefix = (prefixes.length == 0);
					for each (pref in prefixes)
					{
						if (low.indexOf(String(pref).toLowerCase()) == 0
							|| low.indexOf(String(pref).toLowerCase() + "_") >= 0
							|| low.indexOf("_" + String(pref).toLowerCase()) >= 0)
						{
							okPrefix = true;
							break;
						};
					};
					// Also accept generic SSF2 voice naming.
					if (!okPrefix && low.indexOf("ssf2_snd") == 0)
					{
						okPrefix = true;
					};
					if (!okPrefix)
					{
						continue;
					};
					try
					{
						if (!domain.hasDefinition(shortName) && !domain.hasDefinition(qn))
						{
							continue;
						};
						cls = (domain.hasDefinition(shortName)
							? (domain.getDefinition(shortName) as Class)
							: (domain.getDefinition(qn) as Class));
						obj = new cls();
						if (obj is Sound)
						{
							out.push(shortName);
						};
					}
					catch (instErr:*)
					{
					};
				};
			}
			catch (err:*)
			{
			};
			if (statsName)
			{
				m_soundCache[statsName] = out.concat();
			};
			return (out);
		}

		private function soundPrefixesFor(statsName:String):Array
		{
			var out:Array = [statsName];
			var id:String = normalizeId(statsName);
			if (id == "captainfalcon")
			{
				out.push("cfalcon", "falcon");
			};
			if (id == "donkeykong")
			{
				out.push("dk", "dkong");
			};
			if (id == "metaknight")
			{
				out.push("mk", "meta");
			};
			if (id == "blackmage")
			{
				out.push("bm", "black_mage");
			};
			if (id == "gameandwatch")
			{
				out.push("gnw", "gaw");
			};
			if (id == "ness")
			{
				out.push("nessbase");
			};
			return (out);
		}

		private function prioritizeTauntSounds(ids:Array, preferLabel:String=null, statsName:String=null):Array
		{
			var scored:Array = [];
			var seen:Object = {};
			var i:int;
			var id:String;
			var low:String;
			var dir:String;
			var score:int;
			var prefixes:Array;
			var pref:String;
			var hasOwn:Boolean;
			dir = tauntDirection(preferLabel);
			prefixes = soundPrefixesFor(statsName || "");
			for (i = 0; i < ids.length; i++)
			{
				id = String(ids[i]);
				if (!id || seen[id])
				{
					continue;
				};
				seen[id] = true;
				low = id.toLowerCase();
				score = 40;
				hasOwn = false;
				for each (pref in prefixes)
				{
					if (pref && low.indexOf(String(pref).toLowerCase()) >= 0)
					{
						hasOwn = true;
						score += 40;
						break;
					};
				};
				// Reject other characters' voices bundled in the same SWF (e.g. luigi_* in waluigi).
				if (!hasOwn && prefixes.length > 0
					&& (low.indexOf("luigi_") == 0 || low.indexOf("mario_") == 0
						|| low.indexOf("peach_") == 0 || low.indexOf("wario_") == 0)
					&& id != "MarioDTauntSpin")
				{
					score -= 80;
				};
				if (dir == "side")
				{
					if (low.indexOf("side") >= 0 || low.indexOf("staunt") >= 0)
					{
						score += 70;
					};
					if (low.indexOf("taunt2") >= 0 && low.indexOf("side") < 0)
					{
						score += 20;
					};
					if (low.indexOf("neutral") >= 0 || low.indexOf("spin") >= 0
						|| low.indexOf("utaunt") >= 0 || low.indexOf("dtaunt") >= 0
						|| low.indexOf("updown") >= 0 || low.indexOf("bounce") >= 0)
					{
						score -= 55;
					};
				}
				else if (dir == "updown")
				{
					if (low.indexOf("updown") >= 0 || low.indexOf("utaunt") >= 0
						|| low.indexOf("dtaunt") >= 0 || low.indexOf("dtaunt") >= 0
						|| low.indexOf("spin") >= 0
						|| ((low.indexOf("up") >= 0 || low.indexOf("down") >= 0) && low.indexOf("side") < 0))
					{
						score += 70;
					};
					if (low.indexOf("taunt3") >= 0 || low.indexOf("taunt2") >= 0)
					{
						score += 25;
					};
					if (low.indexOf("side") >= 0 || low.indexOf("staunt") >= 0
						|| low.indexOf("neutral") >= 0)
					{
						score -= 45;
					};
				}
				else
				{
					// neutral — prefer plain taunt / taunt1 / neutral
					if (low.indexOf("neutral") >= 0 || low.match(/_taunt1$/) || low.match(/_taunt$/))
					{
						score += 70;
					};
					if (low.match(/_taunt\d*$/) && low.indexOf("side") < 0
						&& low.indexOf("spin") < 0 && low.indexOf("bounce") < 0)
					{
						score += 30;
					};
					if (low.indexOf("side") >= 0 || low.indexOf("staunt") >= 0
						|| low.indexOf("taunts") >= 0)
					{
						score -= 55;
					};
					if (low.indexOf("updown") >= 0 || low.indexOf("utaunt") >= 0
						|| low.indexOf("dtaunt") >= 0 || low.indexOf("spin") >= 0
						|| low.indexOf("bounce") >= 0
						|| low.indexOf("tauntu") >= 0 || low.indexOf("tauntd") >= 0)
					{
						score -= 60;
					};
				};
				if (low.indexOf("metal") >= 0 || low.indexOf("evil") >= 0)
				{
					score -= 40;
				};
				if (low.indexOf("vc") >= 0)
				{
					score += 15;
				};
				scored.push({"id": id, "score": score});
			};
			scored.sortOn("score", (Array.NUMERIC | Array.DESCENDING));
			ids = [];
			for (i = 0; i < scored.length; i++)
			{
				// Keep best matches even if all scores are <= 0 (better than silence).
				if (int(scored[i].score) > 0 || ids.length < 3)
				{
					ids.push(String(scored[i].id));
				};
			};
			return (ids);
		}

		private function tryPlaySoundId(SoundQueue:*, ResourceManager:*, id:String):Boolean
		{
			var snd:Sound;
			var st:SoundTransform;
			var SaveData:*;
			try
			{
				snd = (ResourceManager.getLibrarySound(id) as Sound);
				if (!snd)
				{
					return (false);
				};
				stopTauntChannel();
				// Play the full clip on our own channel so SoundQueue rotation / CSS
				// SFX churn cannot cut the voice short mid-line.
				try
				{
					st = new SoundTransform(1);
					try
					{
						SaveData = getDefinitionByName("com.mcleodgaming.ssf2.util.SaveData");
						if (SaveData && !isNaN(Number(SaveData.VAVolumeLevel)))
						{
							st.volume = Number(SaveData.VAVolumeLevel);
						};
					}
					catch (volErr:*)
					{
					};
					m_tauntChannel = snd.play(0, 0, st);
					if (m_tauntChannel)
					{
						return (true);
					};
				}
				catch (playErr:*)
				{
				};
				try
				{
					SoundQueue.instance.playVoiceEffect(id);
					return (true);
				}
				catch (vErr:*)
				{
					SoundQueue.instance.playSoundEffect(id);
					return (true);
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function resolveFighter(character:String, expansion:Number):Object
		{
			var Stats:*;
			var stats:*;
			var statsName:String;
			var linkage:String;
			try
			{
				if (character == "xp")
				{
					dbg("resolve skip xp");
					return (null);
				};
				Stats = getDefinitionByName("com.mcleodgaming.ssf2.engine.Stats");
				stats = Stats.getStats(character, -1);
				if (!stats)
				{
					return (null);
				};
				statsName = String(stats.StatsName || character);
				linkage = String(stats.LinkageID || statsName);
				return ({
					"statsName": statsName,
					"linkage": linkage,
					"resourceId": statsName,
					"character": character
				});
			}
			catch (err:*)
			{
				dbg("resolve err: " + err);
			};
			return (null);
		}

		private function firstLabel(mc:MovieClip, labels:Array, Utils:*):String
		{
			var i:int;
			var lab:String;
			if (!mc || !Utils || !Utils.hasLabel)
			{
				return (null);
			};
			for (i = 0; i < labels.length; i++)
			{
				lab = String(labels[i]);
				try
				{
					if (Utils.hasLabel(mc, lab))
					{
						return (lab);
					};
				}
				catch (err:*)
				{
				};
			};
			return (null);
		}

		private function labelNames(mc:MovieClip):String
		{
			var labels:Array;
			var i:int;
			var out:Array;
			if (!mc)
			{
				return ("(null)");
			};
			out = [];
			try
			{
				labels = (mc.currentLabels as Array);
				for (i = 0; i < labels.length && i < 12; i++)
				{
					out.push(String(labels[i].name) + "@" + labels[i].frame);
				};
			}
			catch (err:*)
			{
				return ("(err)");
			};
			return (out.join(","));
		}

		private function labelEndFrame(mc:MovieClip, label:String):int
		{
			var labels:Array;
			var i:int;
			var start:int;
			var next:int;
			if (!mc || !label)
			{
				return (mc ? int(mc.totalFrames) : 1);
			};
			start = -1;
			next = int(mc.totalFrames) + 1;
			try
			{
				labels = (mc.currentLabels as Array);
				for (i = 0; i < labels.length; i++)
				{
					if (String(labels[i].name) == label)
					{
						start = int(labels[i].frame);
					}
					else
					{
						if (start > 0 && int(labels[i].frame) > start && int(labels[i].frame) < next)
						{
							next = int(labels[i].frame);
						};
					};
				};
			}
			catch (err:*)
			{
				return (int(mc.totalFrames));
			};
			if (start < 0)
			{
				return (int(mc.totalFrames));
			};
			return (next - 1);
		}

		private function fitSprite(sprite:MovieClip, pic:MovieClip, ResourceManager:*):void
		{
			var ref:MovieClip;
			var tw:Number = TARGET_W;
			var th:Number = TARGET_H;
			var b:Rectangle;
			var scale:Number;
			try
			{
				ref = (ResourceManager.getLibraryMC("mario_charselect") as MovieClip);
				if (ref && ref.width > 0)
				{
					tw = ref.width;
					th = ((ref.height > 0) ? ref.height : th);
				};
			}
			catch (err:*)
			{
			};
			sprite.scaleX = 1;
			sprite.scaleY = 1;
			b = sprite.getBounds(sprite);
			if (b.width < 1 || b.height < 1)
			{
				sprite.x = 0;
				sprite.y = 0;
				return;
			};
			scale = Math.min((tw / b.width), (th / b.height), 1.15);
			sprite.scaleX = scale;
			sprite.scaleY = scale;
			sprite.x = (-((b.x + (b.width * 0.5))) * scale);
			sprite.y = (-((b.y + b.height)) * scale) + (th * 0.15);
		}

		private function hideDebugParts(sprite:MovieClip):void
		{
			// Match HitBoxAnimation.HIT_BOX_MAP names — these are designer placeholders
			// normally only read for collision data, not shown in-match.
			var names:Array = [
				"hitBox", "hurtBox", "range", "grabber", "shadow",
				"attackBox", "grabBox", "touchBox", "hand", "absorbBox",
				"counterBox", "shieldBox", "shieldAttackBox", "shieldProjectileBox",
				"reverseBox", "catchBox", "ledgeBox", "camBox", "homing",
				"pLockBox", "hatBox", "itemBox", "eggBox", "freezeBox",
				"starBox", "customBox", "item", "holding", "itemHolder",
				"itemholder", "holder", "hold", "weapon"
			];
			hideNamedPartsDeep(sprite, names, 10);
		}

		private function hideNamedPartsDeep(mc:MovieClip, names:Array, depth:int):void
		{
			var i:int;
			var j:int;
			var child:DisplayObject;
			var nm:String;
			var low:String;
			if (!mc || depth < 0)
			{
				return;
			};
			try
			{
				for (i = 0; i < names.length; i++)
				{
					nm = String(names[i]);
					child = mc.getChildByName(nm);
					if (child)
					{
						child.visible = false;
					};
					// also itemBox1, hitBox2, etc.
					for (j = 1; j <= 8; j++)
					{
						child = mc.getChildByName(nm + j);
						if (child)
						{
							child.visible = false;
						};
					};
				};
				for (i = 0; i < mc.numChildren; i++)
				{
					child = mc.getChildAt(i);
					low = String(child.name || "").toLowerCase();
					if (low.indexOf("itembox") == 0 || low.indexOf("hatbox") == 0
						|| low.indexOf("hitbox") == 0 || low.indexOf("attackbox") == 0
						|| low.indexOf("hurtbox") == 0 || low.indexOf("grabbox") == 0
						|| low.indexOf("egghox") == 0 || low.indexOf("eggbox") == 0
						|| low.indexOf("freezebox") == 0 || low.indexOf("starbox") == 0
						|| low.indexOf("plockbox") == 0 || low.indexOf("custombox") == 0
						|| low.indexOf("itemholder") >= 0 || low.indexOf("holding") >= 0
						|| low == "item" || low == "holder" || low == "hold")
					{
						child.visible = false;
					};
					if (child is MovieClip)
					{
						hideNamedPartsDeep(child as MovieClip, names, (depth - 1));
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function attachFrame():void
		{
			var st:*;
			if (m_listening)
			{
				return;
			};
			st = rootStage();
			if (st)
			{
				st.addEventListener(Event.ENTER_FRAME, onEnterFrame, false, 0, true);
				m_listening = true;
			};
		}

		private function detachFrame():void
		{
			var st:* = rootStage();
			if (st && m_listening)
			{
				st.removeEventListener(Event.ENTER_FRAME, onEnterFrame);
			};
			m_listening = false;
		}

		private function onEnterFrame(e:Event):void
		{
			var port:*;
			var slot:Object;
			var stance:MovieClip;
			var Utils:*;
			var still:Boolean;
			var menu:*;
			var boxes:*;
			var pic:MovieClip;
			var mc:DisplayObject;
			var settings:*;
			var character:String;
			var minAge:int;
			pollClickDragSetting();
			if (!m_cssActive)
			{
				return;
			};
			claimPaletteCostumePick();
			try
			{
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
			}
			catch (err:*)
			{
			};
			menu = findCssMenu();
			if (menu && menu.CharSelectionBoxes && menu.GameObj && menu.GameObj.PlayerSettings)
			{
				boxes = menu.CharSelectionBoxes;
				for (port = 1; port <= boxes.length; port++)
				{
					try
					{
						settings = menu.GameObj.PlayerSettings[(port - 1)];
						character = String(settings.character || "");
						if (!character || character == "random" || character == "xp")
						{
							continue;
						};
						if (m_failed[port] != null)
						{
							continue;
						};
						pic = (boxes[(port - 1)].getChildByName("pic") as MovieClip);
						mc = (pic ? pic.getChildByName("mc") : null);
						if (mc && !mc[MARK] && m_pending[port] == null)
						{
							dbg("watchdog PA detected port=" + port + " requeue");
							queueSwap(int(port), character, Number(settings.expansion), menu);
						};
					}
					catch (watchErr:*)
					{
					};
				};
			};
			for (port in m_slots)
			{
				slot = m_slots[port];
				if (!slot || !slot.sprite || !slot.sprite.parent || !slot.sprite.visible)
				{
					continue;
				};
				stance = (slot.stance as MovieClip);
				slot.age = int(slot.age) + 1;
				if (slot.useCharacter && slot.character)
					{
						try
						{
							bindPortStage(int(port));
							if (m_cssStage && m_cssStage.getToyPhase(int(port)) == "ko_wait")
							{
								tickToyKoFx(int(port));
								hideDebugParts(slot.sprite as MovieClip);
								continue;
							};
							if (m_grabPort == int(port))
							{
								hideDebugParts(slot.sprite as MovieClip);
								continue;
							};
							tickGrabFling(int(port), slot);
							if (m_cssStage && m_cssStage.getToyPhase(int(port)) == "grab")
							{
								hideDebugParts(slot.sprite as MovieClip);
								continue;
							};
							if (paletteBlocksCss())
							{
								if (m_cssStage)
								{
									m_cssStage.holdKeys();
								};
								hideDebugParts(slot.sprite as MovieClip);
								continue;
							};
							pollCssPlaygroundInput(int(port), slot);
							if (slot.playground && m_cssStage)
							{
								m_cssStage.tickPort(int(port), slot.character);
								slot.phase = "live";
							}
							else if (m_cssStage)
							{
								m_cssStage.tickIdle(int(port), slot.character);
								raiseFighterAboveName(int(port), (slot.menu || menu));
								if (slot.phase == "intro_taunt")
								{
									// Let intro taunt play ~2s before locking idle.
									if (int(slot.age) >= 90)
									{
										try
										{
											if (slot.character.armMenuPreviewIdle)
											{
												slot.character.armMenuPreviewIdle();
											};
										}
										catch (armErr:*)
										{
										};
										slot.phase = "idle";
										slot.tauntHeld = false;
									};
								};
							};
							hideDebugParts(slot.sprite as MovieClip);
						}
						catch (charTickErr:*)
						{
						};
						continue;
					};
				if (slot.phase == "taunt")
				{
					still = true;
					if (stance && slot.stanceLabel && slot.stanceLabel != "idle")
					{
						still = advanceInLabel(stance, String(slot.stanceLabel), int(slot.stanceEnd), int(port));
						if (still)
						{
							paintStance(slot.sprite as MovieClip, slot.paint, Utils);
						};
					}
					else
					{
						still = false;
					};
					minAge = Math.max(8, int(slot.stanceEnd) - int(slot.stanceStart));
					if (DEBUG && (int(slot.age) % 15 == 1))
					{
						dbg("tick taunt age=" + slot.age
							+ " frame=" + (stance ? stance.currentFrame : -1)
							+ "/" + slot.stanceEnd
							+ " label=" + (stance ? stance.currentLabel : "?")
							+ " still=" + still
							+ " paint=" + Boolean(slot.paint));
					};
					if (((!still) && int(slot.age) >= 8) || int(slot.age) >= Math.max(minAge + 10, 160))
					{
						dbg("taunt done age=" + slot.age + " still=" + still);
						goIdle(slot, Utils);
					};
				}
				else
				{
					if (slot.phase == "idle" && stance && slot.stanceLabel)
					{
						still = advanceInLabel(stance, String(slot.stanceLabel), int(slot.stanceEnd), int(port));
						if (!still)
						{
							if (Utils && Utils.hasLabel(stance, String(slot.stanceLabel)))
							{
								safeGotoStripped(stance, String(slot.stanceLabel), Utils);
								injectTimelineApiDeep(stance, int(port));
								slot.stanceStart = int(stance.currentFrame);
								slot.stanceEnd = labelEndFrame(stance, String(slot.stanceLabel));
							};
						};
						paintStance(slot.sprite as MovieClip, slot.paint, Utils);
					};
				};
			};
		}

		private function findPortForDisplayObject(obj:DisplayObject, menu:*):int
		{
			var boxes:*;
			var i:int;
			var pic:MovieClip;
			var node:DisplayObject;
			if (!obj || !menu || !menu.CharSelectionBoxes)
			{
				return (0);
			};
			boxes = menu.CharSelectionBoxes;
			for (i = 0; i < boxes.length; i++)
			{
				pic = (boxes[i].getChildByName("pic") as MovieClip);
				node = obj;
				while (node)
				{
					if (node == pic || node == boxes[i])
					{
						return (i + 1);
					};
					node = node.parent;
				};
			};
			return (0);
		}

		private function clearPort(port:int, menu:* = null):void
		{
			if (m_grabPort == port)
			{
				cancelGrabDrag();
			};
			// Clear pending first so sweep can unload this port's SSF.
			clearPending(port);
			disposePortVisuals(port, true, menu);
			stopTauntChannel();
			delete m_slots[port];
			sweepCssResources(null);
			try
			{
				System.gc();
			}
			catch (gcErr:*)
			{
			};
		}

		private function clearAll():void
		{
			var k:*;
			m_cssActive = false;
			m_gen++;
			stopTauntChannel();
			cancelGrabDrag();
			for (k in m_toyFx)
			{
				clearToyKoFx(int(k));
			};
			m_pendingRes = {};
			for (k in m_pending)
			{
				delete m_pending[k];
			};
			for (k in m_slots)
			{
				// Keep mc_pa — CSS show() skips updateDisplay; wiping PAs caused blank return.
				disposePortVisuals(int(k), false);
				delete m_slots[k];
			};
			for (k in m_failed)
			{
				delete m_failed[k];
			};
			// Leaving CSS (often into a match): dispose hosts only — do NOT unload
			// character SSFs. Force-unload raced match loads (RTF #2015 / missing fighter).
			m_cssLoadOrder = [];
			m_cssLoaded = {};
			m_soundCache = {};
			disposeMenuPreviewStage();
			disableMenuPreviewApi();
			disarmUncaughtOnResources();
			try
			{
				System.gc();
			}
			catch (gcErr:*)
			{
			};
		}

		/**
		 * Remove fighter MC from the box and drop listener refs so GC can reclaim
		 * the huge timeline graphs.
		 * @param clearPA true on deselect (remove portrait); false on character swap.
		 */
		/**
		 * Tear down a menu-preview Character without letting STATE_CHANGE / idle
		 * frame scripts (e.g. Falco Idle_12/uncrouch → setGlobalVariable) #1009.
		 * Strip EventManager + timeline scripts before destroy's setState(DEAD).
		 */
		private function safeDestroyMenuPreviewCharacter(character:*):void
		{
			var mc:MovieClip;
			var stance:MovieClip;
			var em:*;
			var SSF2API:*;
			var sd:*;
			if (!character)
			{
				return;
			};
			try
			{
				em = character.EventManagerObj;
				if (em && em.removeAllEvents)
				{
					em.removeAllEvents();
				};
			}
			catch (emErr:*)
			{
			};
			try
			{
				mc = (character.MC as MovieClip);
				if (mc)
				{
					stripFrameScriptsDeep(mc);
					mc.stop();
					stance = (mc["stance"] as MovieClip);
					if (stance)
					{
						stripFrameScriptsDeep(stance);
						stance.stop();
					};
				};
			}
			catch (stripErr:*)
			{
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (SSF2API && SSF2API.destroyMenuPreviewCharacter)
				{
					SSF2API.destroyMenuPreviewCharacter(character);
					return;
				};
			}
			catch (apiErr:*)
			{
			};
			try
			{
				sd = character.STAGEDATA;
				if (sd && sd.destroyMenuPreviewCharacter)
				{
					sd.destroyMenuPreviewCharacter(character);
				};
			}
			catch (sdErr:*)
			{
			};
		}

		private function picChildNames(menu:*, port:int):String
		{
			var pic:MovieClip;
			var i:int;
			var names:Array;
			var child:DisplayObject;
			pic = picForPort(menu, port);
			if (!pic)
			{
				return ("pic=0");
			};
			names = [];
			try
			{
				for (i = 0; i < pic.numChildren; i++)
				{
					child = pic.getChildAt(i);
					names.push(child ? String(child.name) : "?");
				};
			}
			catch (err:*)
			{
			};
			return ("picKids=" + pic.numChildren + " names=" + names.join(","));
		}

		private function picForPort(menu:*, port:int):MovieClip
		{
			var boxes:*;
			if (!menu)
			{
				menu = findCssMenu();
			};
			boxes = (menu ? menu.CharSelectionBoxes : null);
			if (!boxes || port < 1 || port > boxes.length)
			{
				return (null);
			};
			return (boxes[(port - 1)].getChildByName("pic") as MovieClip);
		}

		private function disposePortVisuals(port:int, clearPA:Boolean=false, menu:* = null):void
		{
			var slot:Object;
			var sprite:DisplayObject;
			var menu:*;
			var boxes:*;
			var box:MovieClip;
			var pic:MovieClip;
			var cur:DisplayObject;
			var sd:*;
			var resId:String;
			slot = m_slots[port];
			resId = ((slot && slot.resourceId) ? String(slot.resourceId) : null);
			if (slot && m_cssStage)
			{
				try
				{
					m_cssStage.clearPort(int(port));
				}
				catch (clrErr:*)
				{
				};
			};
			if (slot && m_cssStage && slot.playground)
			{
				try
				{
					m_cssStage.deactivatePort(int(port), null, null);
				}
				catch (deactErr:*)
				{
				};
			};
			sd = m_menuStages[port];
			if (slot && slot.character)
			{
				try
				{
					bindPortStage(int(port));
					safeDestroyMenuPreviewCharacter(slot.character);
				}
				catch (charErr:*)
				{
				};
				slot.character = null;
			};
			if (sd)
			{
				disposeMenuPreviewStagePort(port);
			};
			if (slot && slot.sprite)
			{
				sprite = (slot.sprite as DisplayObject);
				try
				{
					if (sprite is MovieClip)
					{
						stripFrameScriptsDeep(sprite as MovieClip);
						(sprite as MovieClip).stop();
					};
				}
				catch (stopErr:*)
				{
				};
				disposeDisplayTree(sprite);
				slot.sprite = null;
				slot.stance = null;
				slot.paint = null;
			};
			delete m_slots[port];
			disposeMenuPreviewStagePort(int(port));
			try
			{
				if (!menu)
				{
					menu = findCssMenu();
				};
				boxes = (menu ? menu.CharSelectionBoxes : null);
				if (boxes && port >= 1 && port <= boxes.length)
				{
					box = (boxes[(port - 1)] as MovieClip);
					pic = (box ? (box.getChildByName("pic") as MovieClip) : null);
					if (pic)
					{
						if (clearPA)
						{
							purgePortraitArt(pic);
						};
						cur = pic.getChildByName("mc");
						if (cur && (clearPA || cur[MARK]))
						{
							disposeDisplayTree(cur);
						};
						cur = pic.getChildByName("mc_pending");
						if (cur)
						{
							disposeDisplayTree(cur);
						};
						if (clearPA)
						{
							ensureNamedMc(pic, null);
						};
					};
					if (box)
					{
						purgeOrphanStageParents(box);
					};
				};
			}
			catch (err:*)
			{
			};
			stopTauntChannel();
			// Do not unload while leaving CSS into a match (clearAll sets m_cssActive=false
			// first). Sweeping here raced startMatch and wiped expansion SSFs mid-load
			// (invisible fighter + blank PA — "[Character] missing library MC").
			if (resId && m_cssActive)
			{
				sweepCssResources(null);
			};
			try
			{
				System.gc();
			}
			catch (gcErr:*)
			{
			};
		}

		/** Remove mc_pa / marked portraits so deselect doesn't leave the PA behind. */
		private function purgePortraitArt(pic:MovieClip):void
		{
			var i:int;
			var child:DisplayObject;
			var removeList:Array;
			if (!pic)
			{
				return;
			};
			removeList = [];
			try
			{
				for (i = 0; i < pic.numChildren; i++)
				{
					child = pic.getChildAt(i);
					if (child && (child.name == "mc_pa" || child[PA_MARK]))
					{
						removeList.push(child);
					};
				};
				for (i = 0; i < removeList.length; i++)
				{
					disposeDisplayTree(removeList[i] as DisplayObject);
				};
			}
			catch (err:*)
			{
			};
		}

		/** StageParent may sit on the box above playerTxt — strip orphans. */
		private function purgeOrphanStageParents(box:MovieClip):void
		{
			var i:int;
			var child:DisplayObject;
			var removeList:Array;
			var port:*;
			var sd:*;
			var live:Object;
			if (!box)
			{
				return;
			};
			live = {};
			for (port in m_menuStages)
			{
				sd = m_menuStages[port];
				if (sd && sd.StageParentRef)
				{
					live[sd.StageParentRef] = true;
				};
			};
			removeList = [];
			try
			{
				for (i = 0; i < box.numChildren; i++)
				{
					child = box.getChildAt(i);
					if (!child || child.name == "pic" || child.name == "playerTxt"
						|| child.name == "nameDisplay" || child.name == "icon"
						|| child.name == "flag" || child.name == "controlType"
						|| child.name == "nextExp" || child.name == "charPortrait"
						|| child.name == "levelDisplay")
					{
						continue;
					};
					if ((child is MovieClip) && !live[child] && looksLikeStageParent(child as MovieClip))
					{
						removeList.push(child);
					};
				};
				for (i = 0; i < removeList.length; i++)
				{
					disposeDisplayTree(removeList[i] as DisplayObject);
				};
			}
			catch (err:*)
			{
			};
		}

		private function looksLikeStageParent(mc:MovieClip):Boolean
		{
			var i:int;
			var child:DisplayObject;
			if (!mc)
			{
				return (false);
			};
			try
			{
				if (mc.numChildren <= 0)
				{
					return (false);
				};
				for (i = 0; i < mc.numChildren; i++)
				{
					child = mc.getChildAt(i);
					if (child && child[MARK])
					{
						return (true);
					};
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		/** Dispose one port's soft StageData (and detach StageParent). */
		private function disposeMenuPreviewStagePort(port:int):void
		{
			var SSF2API:*;
			var sd:*;
			var parentRef:DisplayObject;
			sd = m_menuStages[port];
			if (!sd)
			{
				return;
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				try
				{
					if (sd.clearMenuPreviewEffects)
					{
						sd.clearMenuPreviewEffects();
					};
				}
				catch (fxErr:*)
				{
				};
				try
				{
					parentRef = (sd.StageParentRef as DisplayObject);
					if (parentRef && parentRef.parent)
					{
						parentRef.parent.removeChild(parentRef);
					};
				}
				catch (prErr:*)
				{
				};
				disposeOneMenuPreviewStageData(SSF2API, sd);
			}
			catch (err:*)
			{
				dbg("disposeMenuPreviewStagePort: " + err);
			};
			delete m_menuStages[port];
			if (m_cssStage)
			{
				try
				{
					m_cssStage.clearPort(port);
					if (m_cssStage.stageData == sd)
					{
						m_cssStage.setStageData(null);
					};
				}
				catch (clrErr:*)
				{
				};
			};
		}

		private function disposeDisplayTree(obj:DisplayObject):void
		{
			var mc:MovieClip;
			var i:int;
			var child:DisplayObject;
			if (!obj)
			{
				return;
			};
			try
			{
				if (obj is MovieClip)
				{
					mc = (obj as MovieClip);
					try
					{
						mc.removeEventListener(Event.FRAME_CONSTRUCTED, onFrameConstructedApi, true);
						mc.removeEventListener(Event.FRAME_CONSTRUCTED, onFrameConstructedApi, false);
						mc.removeEventListener(Event.ADDED, onPreviewChildAdded, true);
					}
					catch (e0:*)
					{
					};
					try
					{
						mc.stop();
					}
					catch (e1:*)
					{
					};
					// Detach children bottom-up so nested timelines release sooner.
					try
					{
						while (mc.numChildren > 0)
						{
							child = mc.getChildAt((mc.numChildren - 1));
							mc.removeChild(child);
						};
					}
					catch (e2:*)
					{
					};
				};
				if (obj.parent)
				{
					obj.parent.removeChild(obj);
				};
			}
			catch (err:*)
			{
				dbg("disposeDisplayTree: " + err);
			};
		}

		private function noteCssResource(resId:String):void
		{
			var i:int;
			if (!resId)
			{
				return;
			};
			if (!m_cssLoaded[resId])
			{
				m_cssLoaded[resId] = true;
				m_cssLoadOrder.push(resId);
			}
			else
			{
				// Move to end (most recently used).
				i = m_cssLoadOrder.indexOf(resId);
				if (i >= 0)
				{
					m_cssLoadOrder.splice(i, 1);
				};
				m_cssLoadOrder.push(resId);
			};
		}

		/**
		 * Unload CSS-loaded character SSFs that no port needs.
		 * keepId — resource currently being shown (optional).
		 * forceAll — unload everything (leave CSS).
		 */
		private function sweepCssResources(keepId:String=null, forceAll:Boolean=false):void
		{
			var ResourceManager:*;
			var drop:Array;
			var id:String;
			var i:int;
			var count:int;
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
			}
			catch (rmErr:*)
			{
				return;
			};
			// First: drop anything no port is showing.
			drop = CssPreviewSwap.unheld(m_cssLoadOrder, forceAll ? null : m_slots, forceAll ? null : m_pending, forceAll ? null : m_pendingRes, forceAll ? null : keepId);
			i = 0;
			while (i < drop.length)
			{
				id = String(drop[i]);
				disposePortsUsingResource(id);
				unloadCssCharacter(ResourceManager, id);
				count = m_cssLoadOrder.indexOf(id);
				if (count >= 0)
				{
					m_cssLoadOrder.splice(count, 1);
				};
				delete m_cssLoaded[id];
				delete m_soundCache[id];
				i++;
			};
			// Second: if still over limit, unload oldest held-except-keep.
			if (!forceAll)
			{
				count = m_cssLoadOrder.length;
				while (count > CSS_RES_LIMIT)
				{
					id = String(m_cssLoadOrder[0]);
					if (keepId && id == keepId)
					{
						// Rotate keep to end and try next.
						m_cssLoadOrder.shift();
						m_cssLoadOrder.push(id);
						if (m_cssLoadOrder.length <= 1)
						{
							break;
						};
						id = String(m_cssLoadOrder[0]);
						if (id == keepId)
						{
							break;
						};
					};
					disposePortsUsingResource(id);
					unloadCssCharacter(ResourceManager, id);
					m_cssLoadOrder.shift();
					delete m_cssLoaded[id];
					delete m_soundCache[id];
					count = m_cssLoadOrder.length;
				};
			};
			try
			{
				System.gc();
			}
			catch (gcErr:*)
			{
			};
			dbg("sweepCssResources keep=" + keepId + " held=[" + m_cssLoadOrder.join(",") + "] force=" + forceAll);
		}

		/** Destroy any live CSS Character hosts that still reference resId before unload. */
		private function disposePortsUsingResource(resId:String):void
		{
			var port:*;
			var slot:Object;
			var ports:Array;
			var i:int;
			if (!resId)
			{
				return;
			};
			ports = [];
			for (port in m_slots)
			{
				slot = m_slots[port];
				if (slot && String(slot.resourceId) == resId)
				{
					ports.push(int(port));
				};
			};
			i = 0;
			while (i < ports.length)
			{
				disposePortVisuals(ports[i]);
				i++;
			};
		}

		private function unloadCssCharacter(ResourceManager:*, resId:String):void
		{
			var res:*;
			var q:*;
			var GC:Class;
			if (!resId || !ResourceManager)
			{
				return;
			};
			try
			{
				// Match (or anything) still queuing this id — never unload mid-load.
				q = ResourceManager.queueHash;
				if (q && q[resId])
				{
					dbg("skip unload (queued) " + resId);
					return;
				};
				// Match already armed (isStarted before RM.load finishes) — CSS MENU_HIDE
				// must not yank the fighter SWF the match is about to spawn from.
				try
				{
					GC = getDefinitionByName("com.mcleodgaming.ssf2.controllers.GameController") as Class;
					if (GC && Boolean(GC["isStarted"]))
					{
						dbg("skip unload (match started) " + resId);
						return;
					};
				}
				catch (gcErr:*)
				{
				};
				res = ResourceManager.getResourceByID(resId, false);
				if (res && res.Loaded)
				{
					dbg("unload character resource " + resId, true);
					ResourceManager.unloadResource(res);
				};
			}
			catch (err:*)
			{
				dbg("unloadCssCharacter " + resId + ": " + err);
			};
			try
			{
				System.gc();
			}
			catch (gcErr:*)
			{
			};
		}

		/**
		 * Pull Sounds from the loaded character SWF (ClassAPI / characters prop).
		 * Match Character spawn does this via getOwnStats; CSS Stats cache is bare.
		 */
		private function hydrateStatsSounds(statsName:String):void
		{
			var Stats:*;
			var stats:*;
			var ResourceManager:*;
			var res:*;
			var chars:*;
			var cData:Object;
			var own:Object;
			var cls:Class;
			var ext:*;
			var sounds:*;
			var key:*;
			var n:int;
			if (!statsName)
			{
				return;
			};
			try
			{
				Stats = getDefinitionByName("com.mcleodgaming.ssf2.engine.Stats");
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				stats = Stats.getStats(statsName, -1);
				if (!stats)
				{
					return;
				};
				sounds = stats.Sounds;
				n = 0;
				if (sounds)
				{
					for (key in sounds)
					{
						n++;
					};
				};
				if (n > 0)
				{
					return;
				};
				res = ResourceManager.getResourceByID(statsName, true);
				if (res)
				{
					chars = res.getProp("characters");
					if (chars && chars.length > 0 && chars[0] && chars[0].cData)
					{
						cData = chars[0].cData;
						if (cData.sounds)
						{
							stats.importData({"sounds": cData.sounds});
							dbg("hydrateSounds from characters prop " + statsName);
							return;
						};
					};
				};
				cls = (stats.ClassAPI as Class);
				if (cls)
				{
					try
					{
						ext = new cls(null);
						if (ext && ("getOwnStats" in ext))
						{
							own = ext.getOwnStats();
							if (own && own.sounds)
							{
								stats.importData({"sounds": own.sounds});
								dbg("hydrateSounds from ClassAPI " + statsName);
							};
						};
					}
					catch (apiErr:*)
					{
						dbg("hydrateSounds ClassAPI: " + apiErr);
					};
				};
			}
			catch (err:*)
			{
				dbg("hydrateStatsSounds: " + err);
			};
		}

		private function findCssMenu():*
		{
			try
			{
				return (getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController")["CurrentCharacterSelectMenu"]);
			}
			catch (err:*)
			{
			};
			return (null);
		}

		/** Ice Climbers partner CSS fighter disabled — dual PA lives in ice_climbers_mode. */
		private function layoutIceClimbersPort(port:int, menu:*):void
		{
			clearIcePartnerVisuals(port, menu);
		}

		private function clearIcePartnerVisuals(port:int, menu:*):void
		{
			var boxes:*;
			var pic:MovieClip;
			var child:DisplayObject;
			var sd:*;
			try
			{
				boxes = menu && menu.CharSelectionBoxes ? menu.CharSelectionBoxes : null;
				pic = (boxes && port >= 1 && port <= boxes.length)
					? (boxes[(port - 1)].getChildByName("pic") as MovieClip)
					: null;
				if (pic)
				{
					// Do NOT remove ice_partner_mc — that PA is owned by ice_climbers_mode.
					child = pic.getChildByName("mc_ice");
					if (child && child.parent)
					{
						pic.removeChild(child);
					};
				};
				sd = menuStageForPort(port);
				if (m_slots[port] && m_slots[port].icePartner)
				{
					try
					{
						if (sd)
						{
							bindPortStage(int(port));
						};
						safeDestroyMenuPreviewCharacter(m_slots[port].icePartner);
					}
					catch (iceErr:*)
					{
					};
					delete m_slots[port].icePartner;
					delete m_slots[port].iceSprite;
				};
			}
			catch (err:*)
			{
			};
		}

		private function rootStage():*
		{
			if (m_host && m_host.stage)
			{
				return (m_host.stage);
			};
			try
			{
				return (getDefinitionByName("com.mcleodgaming.ssf2.Main")["Root"].stage);
			}
			catch (err:*)
			{
			};
			return (null);
		}
	}
}
