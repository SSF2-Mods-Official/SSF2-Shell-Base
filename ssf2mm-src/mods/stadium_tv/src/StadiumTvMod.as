package
{
	import ssf2mm.shared.EngineRefs;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Graphics;
	import flash.display.MovieClip;
	import flash.display.PixelSnapping;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.display.StageQuality;
	import flash.geom.ColorTransform;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.text.TextField;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import flash.utils.getTimer;

	/**
	 * Stadium TV — Ultra-fast Smash Ultimate-style jumbotron for SSF2's Pokemon Colosseum.
	 *
	 * Zero-stutter architecture for low-end PCs:
	 *  - Draws StageParentRef (STAGEPARENT: terrain, platforms, fighters, items, projectiles,
	 *    effects) directly instead of Main.Root — NEVER toggles .visible on HUD, tags, or
	 *    stadiumScreen (eliminates DisplayList dirty-rect thrashing) and NEVER re-rasterizes
	 *    the 832x619 animated stadium background twice per frame.
	 *  - Pre-bakes a static 128x70 stadium backdrop once at match start (copyPixels < 0.01ms).
	 *  - Zero DisplayObject .mask pass — uses an exact static top-center notch cap over
	 *    the glass instead of a software alpha-mask composite every frame.
	 *  - StageQuality.LOW off-screen draw + PixelSnapping.ALWAYS + smoothing=false + normal-blend
	 *    scanlines + zero per-frame allocations + automatic frame-time back-off if > 5ms.
	 *  - Blank-screen Smash Ultimate "3  2  1  GO!" countdown and Ultimate broadcast cycle:
	 *    Built-in stage display -> Leader close-up -> Smooth zoom-out -> Wide hold -> repeat.
	 */
	public class StadiumTvMod extends Sprite
	{
		private static const MOD_ID:String = "stadium_tv";
		private static const SAVE_MODE_KEY:String = "stadium_tv.mode";

		private static const MODE_AUTO:String = "auto";
		private static const MODE_BROADCAST:String = "broadcast";
		private static const MODE_PLAYERCAM:String = "playercam";
		private static const MODE_OFF:String = "off";

		private static const PHASE_STAGE_DISPLAY:int = 0;
		private static const PHASE_LEADER_ZOOM:int = 1;
		private static const PHASE_ZOOM_OUT:int = 2;
		private static const PHASE_WIDE_HOLD:int = 3;

		/** Exact inner glass rect inside Shape 7's silver bezel (local stadiumScreen coords). */
		private static const GLASS_X:Number = -26;
		private static const GLASS_Y:Number = -11;
		private static const GLASS_W:Number = 292;
		private static const GLASS_H:Number = 158;

		/** Low-res 128x70 buffer (~1.83:1 matching 292x158). */
		private static const BUF_W:int = 128;
		private static const BUF_H:int = 70;

		/** Phase durations in frames (30 FPS). */
		private static const DISPLAY_FRAMES:int = 150;     // 5.0s built-in display
		private static const LEADER_FRAMES:int = 135;      // 4.5s leader close-up
		private static const ZOOM_OUT_FRAMES:int = 45;     // 1.5s smooth zoom-out
		private static const WIDE_HOLD_FRAMES:int = 90;    // 3.0s wide view hold
		private static const TARGET_SWITCH_FRAMES:int = 150;
		private static const CUT_FLASH_FRAMES:int = 4;

		private static const PLAYERCAM_BASE_ZOOM:Number = 3.2;
		private static const PLAYERCAM_MIN_ZOOM:Number = 2.4;
		private static const PLAYERCAM_MAX_ZOOM:Number = 4.2;
		private static const PLAYERCAM_LERP:Number = 0.30;

		/** Auto-throttle threshold: if a single draw takes > 5ms, back off to 15 FPS for 1s. */
		private static const SLOW_DRAW_MS:int = 5;
		private static const THROTTLE_HOLD_FRAMES:int = 30;

		private var m_host:*;
		private var m_mode:String;

		// Cached per-match engine references
		private var m_stageData:*;
		private var m_stageParent:DisplayObject;
		private var m_stageTerrain:DisplayObject;
		private var m_mainW:Number;
		private var m_mainH:Number;
		private var m_screen:MovieClip;

		// Visual layers inside stadiumScreen (NO DisplayObject .mask!)
		private var m_feedLayer:Sprite;
		private var m_bmp:Bitmap;
		private var m_bmpData:BitmapData;
		private var m_staticBgData:BitmapData;
		private var m_staticBgBaked:Boolean;
		private var m_scanlines:Bitmap;
		private var m_scanlinesData:BitmapData;
		private var m_cutFlash:Shape;
		private var m_cutFlashFrames:int;

		// Blank-screen "3  2  1  GO!" countdown layer
		private var m_cdLayer:Sprite;
		private var m_cdBg:Shape;
		private var m_cdShadow:TextField;
		private var m_cdText:TextField;
		private var m_cdActive:Boolean;
		private var m_cdSawZeroPlayable:Boolean;
		private var m_cdStartFrame:int;
		private var m_cdLastStep:int;
		private var m_cdStepAge:int;
		private var m_cdGoFramesLeft:int;

		// Reusable math / drawing objects (zero per-frame allocations)
		private var m_bmpRect:Rectangle;
		private var m_zeroPt:Point;
		private var m_matrix:Matrix;
		private var m_screenTint:ColorTransform;

		// Director / camera / adaptive perf state
		private var m_frameCount:int;
		private var m_throttleFrames:int;
		private var m_phase:int;
		private var m_phaseTimer:int;
		private var m_zoomOutStartZoom:Number;
		private var m_targetIndex:int;
		private var m_targetTimer:int;
		private var m_camX:Number;
		private var m_camY:Number;
		private var m_camInit:Boolean;
		private var m_wasLogo:Boolean;

		public function StadiumTvMod()
		{
			super();
			m_host = null;
			m_mode = MODE_AUTO;
			m_stageData = null;
			m_stageParent = null;
			m_stageTerrain = null;
			m_mainW = 640;
			m_mainH = 360;
			m_screen = null;

			m_bmpRect = new Rectangle(0, 0, BUF_W, BUF_H);
			m_zeroPt = new Point(0, 0);
			m_matrix = new Matrix();
			// Darkened broadcast tint (~68-74% brightness) so foreground fighters stay crisp and readable.
			m_screenTint = new ColorTransform(0.66, 0.70, 0.76, 1.0, 0, 2, 5, 0);

			resetMatchState();
		}

		private function resetMatchState():void
		{
			m_frameCount = 0;
			m_throttleFrames = 0;
			m_phase = (m_mode == MODE_AUTO) ? PHASE_STAGE_DISPLAY : PHASE_WIDE_HOLD;
			m_phaseTimer = DISPLAY_FRAMES;
			m_zoomOutStartZoom = PLAYERCAM_BASE_ZOOM;
			m_targetIndex = 0;
			m_targetTimer = TARGET_SWITCH_FRAMES;
			m_camX = 320;
			m_camY = 180;
			m_camInit = false;
			m_cutFlashFrames = 0;
			m_wasLogo = false;
			m_staticBgBaked = false;

			m_cdActive = false;
			m_cdSawZeroPlayable = false;
			m_cdStartFrame = -1;
			m_cdLastStep = -1;
			m_cdStepAge = 0;
			m_cdGoFramesLeft = 0;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			}
			loadMode();
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("CAMERA_UPDATE", onCameraUpdate);
			host.addHook("MATCH_END", onMatchEnd);
			host.addEventListener("mod_menu.ready", onMenuReady);
			registerMenu();
		}

		public function onBootEnd():void
		{
			teardownScreen();
			clearCachedRefs();
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("CAMERA_UPDATE", onCameraUpdate);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeEventListener"]("mod_menu.ready", onMenuReady);
					m_host.emit("mod_menu.unregister", {"id": MOD_ID});
				}
				catch (err:*)
				{
					trace("[stadium_tv] onBootEnd failed: " + err);
				}
			}
			m_host = null;
		}

		private function clearCachedRefs():void
		{
			m_stageData = null;
			m_stageParent = null;
			m_stageTerrain = null;
		}

		private function cacheMatchRefs():void
		{
			try
			{
				var M:* = EngineRefs.Main;
				if (M)
				{
					if (M.Width > 0) m_mainW = Number(M.Width);
					if (M.Height > 0) m_mainH = Number(M.Height);
				}
			}
			catch (eM:*) {}
			try
			{
				if (m_stageData)
				{
					if (!m_stageParent && m_stageData.StageParentRef is DisplayObject)
					{
						m_stageParent = DisplayObject(m_stageData.StageParentRef);
					}
					if (!m_stageTerrain && m_stageData.StageRef is DisplayObject)
					{
						m_stageTerrain = DisplayObject(m_stageData.StageRef);
					}
				}
			}
			catch (eS:*) {}
		}

		// =====================================================================
		// Settings & Mod Menu
		// =====================================================================

		private function loadMode():void
		{
			var saved:String;
			m_mode = MODE_AUTO;
			if (!m_host) return;
			try
			{
				saved = m_host.saveExtGet(SAVE_MODE_KEY, MODE_AUTO) as String;
				if (saved == MODE_AUTO || saved == MODE_BROADCAST || saved == MODE_PLAYERCAM || saved == MODE_OFF)
				{
					m_mode = saved;
				}
			}
			catch (err:*) {}
		}

		private function saveMode():void
		{
			if (!m_host) return;
			try { m_host.saveExtSet(SAVE_MODE_KEY, m_mode); } catch (err:*) {}
		}

		private function modeLabel():String
		{
			if (m_mode == MODE_BROADCAST) return "Live Broadcast";
			if (m_mode == MODE_PLAYERCAM) return "Leader Cam";
			if (m_mode == MODE_OFF) return "Off";
			return "Auto (Ultimate Cycle)";
		}

		private function onMenuReady(e:*):void
		{
			registerMenu();
		}

		private function registerMenu():void
		{
			if (!m_host) return;
			try
			{
				m_host.emit("mod_menu.register", {
					"id": MOD_ID,
					"label": "Stadium TV: " + modeLabel(),
					"section": "Extras",
					"notes": "Cycles Pokemon Colosseum jumbotron: Auto (Ultimate Cycle), Live Broadcast, Leader Cam, or Off.",
					"onSelect": cycleMode
				});
			}
			catch (err:*) {}
		}

		private function cycleMode():void
		{
			if (m_mode == MODE_AUTO) m_mode = MODE_BROADCAST;
			else if (m_mode == MODE_BROADCAST) m_mode = MODE_PLAYERCAM;
			else if (m_mode == MODE_PLAYERCAM) m_mode = MODE_OFF;
			else m_mode = MODE_AUTO;

			saveMode();
			registerMenu();
			if (m_mode == MODE_OFF && m_feedLayer)
			{
				m_feedLayer.visible = false;
			}
			else
			{
				m_camInit = false;
				m_phase = (m_mode == MODE_AUTO) ? PHASE_LEADER_ZOOM : PHASE_WIDE_HOLD;
				m_phaseTimer = LEADER_FRAMES;
				triggerCutFlash();
			}
			try
			{
				if (m_host) m_host.emit("mod_menu.toast", {"text": "Stadium TV: " + modeLabel()});
			}
			catch (err:*) {}
		}

		// =====================================================================
		// Match Lifecycle Hooks
		// =====================================================================

		private function onMatchStart(args:*):void
		{
			teardownScreen();
			m_stageData = args ? args["stageData"] : null;
			cacheMatchRefs();
			resetMatchState();
			tryAttachScreen();
		}

		private function onMatchEnd(args:*):void
		{
			teardownScreen();
			clearCachedRefs();
		}

		private function onCameraUpdate(args:*):void
		{
			var label:String;
			var isLogo:Boolean;
			if (!m_stageData || m_mode == MODE_OFF)
			{
				if (m_feedLayer && m_feedLayer.visible) m_feedLayer.visible = false;
				return;
			}
			if (!m_screen || !m_screen.stage || !m_feedLayer || m_feedLayer.parent != m_screen)
			{
				if (!tryAttachScreen()) return;
			}
			if (!m_screen.visible || m_stageData.Paused)
			{
				return;
			}

			// Keep m_feedLayer above timeline TextFields when screenDisplay_69 loops.
			var topIdx:int = m_screen.numChildren - 1;
			if (m_screen.getChildIndex(m_feedLayer) != topIdx)
			{
				m_screen.setChildIndex(m_feedLayer, topIdx);
			}

			// Step aside while elemental transformation warning logos play.
			label = m_screen.currentLabel;
			isLogo = (label != null && label.indexOf("_logo") >= 0);
			if (isLogo)
			{
				if (m_feedLayer.visible) m_feedLayer.visible = false;
				m_wasLogo = true;
				return;
			}
			if (m_wasLogo)
			{
				m_wasLogo = false;
				m_phase = PHASE_STAGE_DISPLAY;
				m_phaseTimer = DISPLAY_FRAMES;
			}

			// 1. Blank-screen "3  2  1  GO!" countdown.
			if (m_cdActive || m_cdGoFramesLeft > 0 || m_stageData.ElapsedPlayableFrames == 0)
			{
				updateCountdownOverlay();
				if (m_cdActive || m_cdGoFramesLeft > 0)
				{
					m_feedLayer.visible = true;
					m_bmp.visible = false;
					m_cdLayer.visible = true;
					if (m_cutFlashFrames > 0) updateCutFlash();
					return;
				}
			}
			if (m_cdLayer.visible)
			{
				m_cdLayer.visible = false;
			}

			// 2. Advance Ultimate broadcast cycle.
			advanceCycle();
			if (m_cutFlashFrames > 0) updateCutFlash();

			// During PHASE_STAGE_DISPLAY (Auto mode), hide our overlay so SSF2's built-in screen shows (0 CPU!).
			if (m_mode == MODE_AUTO && m_phase == PHASE_STAGE_DISPLAY)
			{
				if (m_feedLayer.visible) m_feedLayer.visible = false;
				return;
			}

			if (!m_feedLayer.visible) m_feedLayer.visible = true;
			if (!m_bmp.visible) m_bmp.visible = true;

			// Bake static stadium backdrop once (first live frame) so we NEVER re-draw the 832x619 BG again.
			if (!m_staticBgBaked)
			{
				bakeStaticBackdrop();
			}

			// 3. Full 30 FPS by default; auto-backs off to 15 FPS only if a draw exceeded SLOW_DRAW_MS.
			m_frameCount++;
			if (m_throttleFrames > 0)
			{
				m_throttleFrames--;
				if ((m_frameCount & 1) != 0)
				{
					return;
				}
			}

			if (m_mode == MODE_BROADCAST)
			{
				captureWide();
			}
			else if (m_mode == MODE_PLAYERCAM)
			{
				captureZoomedOnLeader(computeAdaptiveZoom());
			}
			else
			{
				if (m_phase == PHASE_LEADER_ZOOM)
				{
					m_zoomOutStartZoom = computeAdaptiveZoom();
					captureZoomedOnLeader(m_zoomOutStartZoom);
				}
				else if (m_phase == PHASE_ZOOM_OUT)
				{
					var progress:Number = 1.0 - (m_phaseTimer / Number(ZOOM_OUT_FRAMES));
					var eased:Number = progress * progress * (3.0 - 2.0 * progress);
					captureZoomedOnLeader(m_zoomOutStartZoom + (1.0 - m_zoomOutStartZoom) * eased);
				}
				else
				{
					captureWide();
				}
			}
		}

		// =====================================================================
		// Ultimate Broadcast Cycle
		// =====================================================================

		private function advanceCycle():void
		{
			if (m_mode == MODE_AUTO)
			{
				m_phaseTimer--;
				if (m_phaseTimer <= 0)
				{
					if (m_phase == PHASE_STAGE_DISPLAY)
					{
						m_phase = PHASE_LEADER_ZOOM;
						m_phaseTimer = LEADER_FRAMES;
						m_camInit = false;
						triggerCutFlash();
					}
					else if (m_phase == PHASE_LEADER_ZOOM)
					{
						m_phase = PHASE_ZOOM_OUT;
						m_phaseTimer = ZOOM_OUT_FRAMES;
					}
					else if (m_phase == PHASE_ZOOM_OUT)
					{
						m_phase = PHASE_WIDE_HOLD;
						m_phaseTimer = WIDE_HOLD_FRAMES;
					}
					else
					{
						m_phase = PHASE_STAGE_DISPLAY;
						m_phaseTimer = DISPLAY_FRAMES;
					}
				}
			}
			else if (m_mode == MODE_PLAYERCAM)
			{
				m_targetTimer--;
				if (m_targetTimer <= 0)
				{
					m_targetIndex++;
					m_targetTimer = TARGET_SWITCH_FRAMES;
					triggerCutFlash();
				}
			}
		}

		private function triggerCutFlash():void
		{
			m_cutFlashFrames = CUT_FLASH_FRAMES;
			if (m_cutFlash)
			{
				m_cutFlash.visible = true;
				m_cutFlash.alpha = 0.38;
			}
		}

		private function updateCutFlash():void
		{
			m_cutFlashFrames--;
			if (m_cutFlash)
			{
				if (m_cutFlashFrames <= 0) m_cutFlash.visible = false;
				else m_cutFlash.alpha = (m_cutFlashFrames / Number(CUT_FLASH_FRAMES)) * 0.38;
			}
		}

		// =====================================================================
		// Blank-Screen "3  2  1  GO!" Countdown
		// =====================================================================

		private function updateCountdownOverlay():void
		{
			var elapsed:int = int(m_stageData.ElapsedFrames);
			var playable:int = int(m_stageData.ElapsedPlayableFrames);
			var dt:int;
			var step:int;

			if (!m_cdLayer) return;

			if (playable == 0)
			{
				m_cdSawZeroPlayable = true;
				if (m_cdStartFrame < 0)
				{
					m_cdStartFrame = elapsed;
				}
				dt = elapsed - m_cdStartFrame;
				if (dt < 24) step = 3;
				else if (dt < 48) step = 2;
				else step = 1;
				m_cdActive = true;
				renderCountdownStep(step);
				return;
			}

			if (m_cdSawZeroPlayable && m_cdLastStep != 0 && m_cdGoFramesLeft == 0 && playable <= 4)
			{
				m_cdLastStep = 0;
				m_cdStepAge = 0;
				m_cdGoFramesLeft = 28;
				m_cdActive = false;
			}

			if (m_cdGoFramesLeft > 0)
			{
				m_cdGoFramesLeft--;
				m_cdStepAge++;
				renderCountdownStep(0);
				if (m_cdGoFramesLeft <= 0)
				{
					m_phase = PHASE_STAGE_DISPLAY;
					m_phaseTimer = DISPLAY_FRAMES;
				}
				return;
			}

			m_cdActive = false;
		}

		private function renderCountdownStep(step:int):void
		{
			if (step != m_cdLastStep)
			{
				m_cdLastStep = step;
				m_cdStepAge = 0;
			}
			else
			{
				m_cdStepAge++;
			}

			if (step == 3) renderCountdownText("3", 0x38BDF8, 86);
			else if (step == 2) renderCountdownText("2", 0xFACC15, 86);
			else if (step == 1) renderCountdownText("1", 0xFF5A5F, 86);
			else if (step == 0) renderCountdownText("GO!", 0xFFE066, 72);
		}

		private function renderCountdownText(txt:String, color:uint, fontSize:int):void
		{
			var t:Number = m_cdStepAge < 6 ? (m_cdStepAge / 6.0) : 1.0;
			var scale:Number = 1.4 - 0.4 * (1.0 - (1.0 - t) * (1.0 - t));
			var fade:Number = (m_cdLastStep == 0 && m_cdGoFramesLeft < 7) ? (m_cdGoFramesLeft / 7.0) : 1.0;
			m_cdLayer.alpha = fade;

			if (m_cdText.text != txt)
			{
				var fmt:TextFormat = new TextFormat("_sans", fontSize, color, true);
				fmt.align = TextFormatAlign.CENTER;
				m_cdText.defaultTextFormat = fmt;
				m_cdText.text = txt;

				var sFmt:TextFormat = new TextFormat("_sans", fontSize, 0x050810, true);
				sFmt.align = TextFormatAlign.CENTER;
				m_cdShadow.defaultTextFormat = sFmt;
				m_cdShadow.text = txt;

				var g:Graphics = m_cdBg.graphics;
				g.clear();
				g.beginFill(0x0A0F1A, 1.0);
				g.drawRect(0, 0, GLASS_W, GLASS_H);
				g.endFill();
				g.beginFill(color, 0.16);
				g.drawRect(0, GLASS_H * 0.5 - 38, GLASS_W, 76);
				g.endFill();
			}

			m_cdText.scaleX = m_cdText.scaleY = scale;
			m_cdShadow.scaleX = m_cdShadow.scaleY = scale;

			var w:Number = GLASS_W * scale;
			var h:Number = (fontSize + 20) * scale;
			m_cdText.x = (GLASS_W - w) * 0.5;
			m_cdText.y = (GLASS_H - h) * 0.5 + 2;
			m_cdShadow.x = m_cdText.x + 3;
			m_cdShadow.y = m_cdText.y + 3;
		}

		// =====================================================================
		// Screen Discovery, Mask-Free Setup & Static Backdrop Baking
		// =====================================================================

		private function findStadiumScreen():MovieClip
		{
			try
			{
				var cam:* = m_stageData ? m_stageData.CamRef : null;
				var bgs:* = cam ? cam.BGs : null;
				if (!bgs) return null;
				var i:int;
				for (i = 0; i < bgs.length; i++)
				{
					var spr:* = bgs[i] ? bgs[i].sprite : null;
					if (spr && ("stadiumScreen" in spr) && spr["stadiumScreen"] is MovieClip)
					{
						return MovieClip(spr["stadiumScreen"]);
					}
				}
			}
			catch (err:*) {}
			return null;
		}

		private function tryAttachScreen():Boolean
		{
			var scr:MovieClip = findStadiumScreen();
			if (!scr) return false;
			if (m_screen == scr && m_feedLayer && m_feedLayer.parent == scr && m_bmpData) return true;

			teardownScreen();
			m_screen = scr;

			// Non-transparent RGB BitmapData + PixelSnapping.ALWAYS + smoothing=false for fastest CPU blitting.
			m_bmpData = new BitmapData(BUF_W, BUF_H, false, 0x0D1526);
			m_staticBgData = buildGradientBackdrop(BUF_W, BUF_H);
			m_staticBgBaked = false;

			m_bmp = new Bitmap(m_bmpData, PixelSnapping.ALWAYS, false);
			m_bmp.width = GLASS_W;
			m_bmp.height = GLASS_H;

			// Normal-blend scanlines + top-center notch cap (replaces expensive DisplayObject .mask!).
			m_scanlinesData = buildScanlinesAndNotchCap(int(GLASS_W), int(GLASS_H));
			m_scanlines = new Bitmap(m_scanlinesData, PixelSnapping.ALWAYS, false);

			m_cutFlash = new Shape();
			m_cutFlash.graphics.beginFill(0xD8ECFF, 1.0);
			m_cutFlash.graphics.drawRect(0, 0, GLASS_W, GLASS_H);
			m_cutFlash.graphics.endFill();
			m_cutFlash.visible = false;

			buildCountdownLayer();

			m_feedLayer = new Sprite();
			m_feedLayer.x = GLASS_X;
			m_feedLayer.y = GLASS_Y;
			m_feedLayer.mouseEnabled = false;
			m_feedLayer.mouseChildren = false;
			m_feedLayer.addChild(m_bmp);
			m_feedLayer.addChild(m_cdLayer);
			m_feedLayer.addChild(m_scanlines);
			m_feedLayer.addChild(m_cutFlash);

			m_screen.addChild(m_feedLayer);
			m_feedLayer.visible = false;
			return true;
		}

		private function buildCountdownLayer():void
		{
			m_cdLayer = new Sprite();
			m_cdLayer.visible = false;

			m_cdBg = new Shape();
			m_cdBg.graphics.beginFill(0x0A0F1A, 1.0);
			m_cdBg.graphics.drawRect(0, 0, GLASS_W, GLASS_H);
			m_cdBg.graphics.endFill();
			m_cdLayer.addChild(m_cdBg);

			m_cdShadow = new TextField();
			m_cdShadow.selectable = false;
			m_cdShadow.mouseEnabled = false;
			m_cdShadow.multiline = true;
			m_cdShadow.width = GLASS_W;
			m_cdShadow.height = GLASS_H;
			m_cdLayer.addChild(m_cdShadow);

			m_cdText = new TextField();
			m_cdText.selectable = false;
			m_cdText.mouseEnabled = false;
			m_cdText.multiline = true;
			m_cdText.width = GLASS_W;
			m_cdText.height = GLASS_H;
			m_cdLayer.addChild(m_cdText);
		}

		private function teardownScreen():void
		{
			if (m_feedLayer)
			{
				if (m_feedLayer.parent) m_feedLayer.parent.removeChild(m_feedLayer);
				m_feedLayer = null;
			}
			m_bmp = null;
			m_scanlines = null;
			m_cutFlash = null;
			m_cdLayer = null;
			m_cdBg = null;
			m_cdShadow = null;
			m_cdText = null;

			if (m_bmpData) { try { m_bmpData.dispose(); } catch (e1:*) {} m_bmpData = null; }
			if (m_staticBgData) { try { m_staticBgData.dispose(); } catch (e2:*) {} m_staticBgData = null; }
			if (m_scanlinesData) { try { m_scanlinesData.dispose(); } catch (e3:*) {} m_scanlinesData = null; }
			m_staticBgBaked = false;
			m_screen = null;
		}

		/** Fallback dark stadium gradient backdrop (overwritten by 1-shot grandstand capture when available). */
		private function buildGradientBackdrop(w:int, h:int):BitmapData
		{
			var bd:BitmapData = new BitmapData(w, h, false, 0x0D1526);
			var row:Rectangle = new Rectangle(0, 0, w, 1);
			var y:int;
			for (y = 0; y < h; y++)
			{
				var t:Number = y / Number(h);
				var r:int = int(14 + t * 18);
				var g:int = int(20 + t * 24);
				var b:int = int(38 + t * 34);
				row.y = y;
				bd.fillRect(row, (r << 16) | (g << 8) | b);
			}
			return bd;
		}

		/** Captures the stadium background ONCE into m_staticBgData (zero per-frame BG rasterization!). */
		private function bakeStaticBackdrop():void
		{
			m_staticBgBaked = true;
			if (!m_staticBgData || !m_stageData) return;
			try
			{
				var cam:* = m_stageData.CamRef;
				var bgs:* = cam ? cam.BGs : null;
				if (!bgs || bgs.length == 0) return;
				var bgSpr:DisplayObject = bgs[0] ? (bgs[0].sprite as DisplayObject) : null;
				if (!bgSpr) return;

				var prevVis:Boolean = m_screen ? m_screen.visible : true;
				if (m_screen) m_screen.visible = false;
				try
				{
					var mat:Matrix = bgSpr.transform.matrix.clone();
					mat.scale(BUF_W / m_mainW, BUF_H / m_mainH);
					m_staticBgData.drawWithQuality(bgSpr, mat, m_screenTint, null, m_bmpRect, false, StageQuality.LOW);
				}
				finally
				{
					if (m_screen) m_screen.visible = prevVis;
				}
			}
			catch (err:*) {}
		}

		/** Normal-blend scanlines + recessed inner edge + opaque top-center bezel notch cap (no .mask needed!). */
		private function buildScanlinesAndNotchCap(w:int, h:int):BitmapData
		{
			var bd:BitmapData = new BitmapData(w, h, true, 0x00000000);
			var rowRect:Rectangle = new Rectangle(0, 0, w, 1);
			var y:int;
			for (y = 0; y < h; y += 3)
			{
				rowRect.y = y;
				bd.fillRect(rowRect, 0x2C000000);
			}
			// Subtle recessed inner bezel shadow along all 4 edges.
			bd.fillRect(new Rectangle(0, 0, w, 2), 0x66000000);
			bd.fillRect(new Rectangle(0, h - 2, w, 2), 0x66000000);
			bd.fillRect(new Rectangle(0, 0, 2, h), 0x66000000);
			bd.fillRect(new Rectangle(w - 2, 0, 2, h), 0x66000000);

			// Paint a crisp metallic trapezoid cap over the 7px top-center notch area so it matches Shape 7 without using a DisplayObject mask.
			var notch:Shape = new Shape();
			var ng:Graphics = notch.graphics;
			ng.beginFill(0x2B303A, 1.0);
			ng.moveTo(106, 0);
			ng.lineTo(186, 0);
			ng.lineTo(179, 7);
			ng.lineTo(113, 7);
			ng.lineTo(106, 0);
			ng.endFill();
			ng.beginFill(0xC8CED8, 1.0);
			ng.moveTo(109, 0);
			ng.lineTo(183, 0);
			ng.lineTo(177, 5);
			ng.lineTo(115, 5);
			ng.lineTo(109, 0);
			ng.endFill();
			// Tiny orange gem accent at center
			ng.beginFill(0xE86A17, 1.0);
			ng.drawRect(142, 0, 8, 4);
			ng.endFill();
			ng.beginFill(0xFFD060, 1.0);
			ng.drawRect(144, 1, 4, 2);
			ng.endFill();
			bd.draw(notch);
			return bd;
		}

		// =====================================================================
		// Live Capture — Draws ONLY StageParentRef (Zero HUD/BG/Tags Dirtying!)
		// =====================================================================

		private function captureWide():void
		{
			if (!m_stageParent) cacheMatchRefs();
			if (!m_stageParent) return;

			// Compose m_stageParent's current Vcam matrix directly into 128x70 (zero allocations!).
			var pm:Matrix = m_stageParent.transform.matrix;
			var scale:Number = BUF_W / m_mainW;
			var offsetY:Number = (BUF_H - m_mainH * scale) * 0.5;

			m_matrix.a = pm.a * scale;
			m_matrix.b = pm.b * scale;
			m_matrix.c = pm.c * scale;
			m_matrix.d = pm.d * scale;
			m_matrix.tx = pm.tx * scale;
			m_matrix.ty = pm.ty * scale + offsetY;
			drawStageParentWithMatrix(m_matrix);
		}

		private function captureZoomedOnLeader(zoom:Number):void
		{
			if (!m_stageParent) cacheMatchRefs();
			var targetMC:DisplayObject = pickLeaderMC();
			var z:Number = zoom > 1.0 ? zoom : 1.0;

			if (!m_stageParent || !targetMC || z <= 1.02)
			{
				captureWide();
				return;
			}

			// Compute targetMC's screen-space position via direct matrix math (ZERO Point allocations!).
			var pm:Matrix = m_stageParent.transform.matrix;
			var lx:Number = targetMC.x;
			var ly:Number = targetMC.y - 24;
			if (m_stageTerrain)
			{
				lx += m_stageTerrain.x;
				ly += m_stageTerrain.y;
			}
			var screenX:Number = lx * pm.a + ly * pm.c + pm.tx;
			var screenY:Number = lx * pm.b + ly * pm.d + pm.ty;

			if (!m_camInit)
			{
				m_camX = screenX;
				m_camY = screenY;
				m_camInit = true;
			}
			else
			{
				m_camX += (screenX - m_camX) * PLAYERCAM_LERP;
				m_camY += (screenY - m_camY) * PLAYERCAM_LERP;
			}

			var viewW:Number = m_mainW / z;
			var viewH:Number = viewW * (BUF_H / Number(BUF_W));
			if (viewH > m_mainH)
			{
				viewH = m_mainH;
				viewW = viewH * (BUF_W / Number(BUF_H));
			}

			var cx:Number = clamp(m_camX, viewW * 0.5, m_mainW - viewW * 0.5);
			var cy:Number = clamp(m_camY, viewH * 0.5, m_mainH - viewH * 0.5);
			var sx:Number = BUF_W / viewW;
			var sy:Number = BUF_H / viewH;
			var offX:Number = -(cx - viewW * 0.5) * sx;
			var offY:Number = -(cy - viewH * 0.5) * sy;

			// Combine STAGEPARENT's transform with the zoom viewport transform.
			m_matrix.a = pm.a * sx;
			m_matrix.b = pm.b * sy;
			m_matrix.c = pm.c * sx;
			m_matrix.d = pm.d * sy;
			m_matrix.tx = pm.tx * sx + offX;
			m_matrix.ty = pm.ty * sy + offY;
			drawStageParentWithMatrix(m_matrix);
		}

		private function computeAdaptiveZoom():Number
		{
			var camScale:Number = 1.0;
			try
			{
				var camW:Number = m_stageData.CamRef ? Number(m_stageData.CamRef.Width) : 0;
				if (camW > 0) camScale = m_mainW / camW;
			}
			catch (err:*) {}
			return clamp(PLAYERCAM_BASE_ZOOM / (camScale > 0.50 ? camScale : 0.50), PLAYERCAM_MIN_ZOOM, PLAYERCAM_MAX_ZOOM);
		}

		/** Zero-allocation linear scan for 1st-place leader (or indexed target in Leader Cam mode). */
		private function pickLeaderMC():DisplayObject
		{
			var players:* = m_stageData ? m_stageData.Players : null;
			if (!players) return null;
			var len:int = players.length;
			var i:int;
			var p:*;
			var mc:DisplayObject;

			if (m_mode == MODE_PLAYERCAM)
			{
				var activeCount:int = 0;
				for (i = 0; i < len; i++)
				{
					p = players[i];
					if (p && !p.StandBy && p.MC is DisplayObject && DisplayObject(p.MC).visible) activeCount++;
				}
				if (activeCount == 0) return null;
				var want:int = m_targetIndex % activeCount;
				var seen:int = 0;
				for (i = 0; i < len; i++)
				{
					p = players[i];
					if (p && !p.StandBy && p.MC is DisplayObject && DisplayObject(p.MC).visible)
					{
						if (seen == want) return DisplayObject(p.MC);
						seen++;
					}
				}
				return null;
			}

			var bestMC:DisplayObject = null;
			var bestLives:int = -1;
			var bestKos:int = -1;
			var bestDmg:int = 999999;

			for (i = 0; i < len; i++)
			{
				p = players[i];
				if (!p || p.StandBy || !(p.MC is DisplayObject)) continue;
				mc = DisplayObject(p.MC);
				if (!mc.visible || mc.stage == null) continue;

				var lives:int = (p.getLives is Function) ? int(p.getLives()) : 0;
				var dmg:int = (p.getDamage is Function) ? int(p.getDamage()) : 0;
				var kos:int = 0;
				if (p.getMatchResults is Function)
				{
					var mr:* = p.getMatchResults();
					if (mr && ("KOs" in mr)) kos = int(mr.KOs);
				}

				if (!bestMC
					|| lives > bestLives
					|| (lives == bestLives && kos > bestKos)
					|| (lives == bestLives && kos == bestKos && dmg < bestDmg))
				{
					bestMC = mc;
					bestLives = lives;
					bestKos = kos;
					bestDmg = dmg;
				}
			}
			return bestMC;
		}

		private function drawStageParentWithMatrix(mat:Matrix):void
		{
			if (!m_stageParent || !m_bmpData) return;

			var t0:int = getTimer();
			try
			{
				m_bmpData.lock();
				// Instant <0.01ms static backdrop copy (no re-rasterizing the 832x619 stadium BG!).
				if (m_staticBgData)
				{
					m_bmpData.copyPixels(m_staticBgData, m_bmpRect, m_zeroPt);
				}
				else
				{
					m_bmpData.fillRect(m_bmpRect, 0xFF0D1526);
				}
				// Draw ONLY STAGEPARENT (terrain, fighters, items, effects) — zero HUD/tags/BG visibility toggling!
				m_bmpData.drawWithQuality(m_stageParent, mat, m_screenTint, null, m_bmpRect, false, StageQuality.LOW);
				m_bmpData.unlock();
			}
			catch (drawErr:*) {}

			// Auto-throttle safety net: if draw ever exceeds 5ms on a slow PC, drop to 15 FPS for 1s.
			if ((getTimer() - t0) > SLOW_DRAW_MS)
			{
				m_throttleFrames = THROTTLE_HOLD_FRAMES;
			}
		}

		private static function clamp(val:Number, lo:Number, hi:Number):Number
		{
			if (val < lo) return lo;
			if (val > hi) return hi;
			return val;
		}
	}
}
