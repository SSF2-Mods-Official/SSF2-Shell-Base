package
{
	import ssf2mm.shared.EngineRefs;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.display.NativeWindow;
	import flash.display.PixelSnapping;
	import flash.display.Screen;
	import flash.display.Sprite;
	import flash.display.Stage;
	import flash.display.StageDisplayState;
	import flash.display.StageQuality;
	import flash.events.Event;
	import flash.events.FullScreenEvent;
	import flash.events.KeyboardEvent;
	import flash.geom.ColorTransform;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
	import flash.utils.getQualifiedClassName;
	import flash.utils.setTimeout;

	/**
	 * Public-release Performance & GPU Fullscreen Upscaler mod:
	 *  - Adds "GPU 1x (Speed)" (640x360 -> D3D11 RCAS) and "GPU 2x (Quality)" (1280x720 -> D3D11 RCAS)
	 *    to SSF2's native Quality Menu -> Fullscreen Quality dropdown.
	 *  - Saves the user's exact windowed bounds before entering GPU fullscreen and restores them on exit.
	 *  - Ctrl+F / Maximize enters GPU fullscreen; ESC / Ctrl+F exits cleanly back to Windowed.
	 *  - Leaves Hardware (Speed) and Software (Quality) 100% clean vanilla AIR fullscreen.
	 *  - Always-on under-the-hood match optimizations (Windowed & Fullscreen):
	 *      1. Crisp in-match rendering (StageQuality.LOW in-match, StageQuality.HIGH in menus).
	 *      2. Cached zero-allocation fighter shadows.
	 *      3. cacheAsBitmap on static pan-only VcamBG stage layers.
	 */
	public class PerfBoostMod extends Sprite
	{
		private static const SAVE_GPU_DEFAULT_KEY:String = "perf_boost.gpu2xDefaultApplied";
		private static const FS_MODE_GPU_1X:int = 2;
		private static const FS_MODE_GPU_2X:int = 3;
		private static const SHADER_RCAS:int = 2;
		private static const MAX_CACHE_ENTRIES:int = 1200;

		private var m_host:*;
		private var m_stage:Stage;
		private var m_inMatch:Boolean;
		private var m_stageData:*;

		// Shadow optimization state
		private var m_savedShadowsSetting:Boolean;
		private var m_shadowsSuppressed:Boolean;
		private var m_shadowCache:Object;     // key -> { bmp:BitmapData, bx:Number, by:Number, bh:Number }
		private var m_shadowCacheKeys:Array;
		private var m_shadowBitmaps:Object;   // uid -> Bitmap
		private var m_shadowColor:ColorTransform;
		private var m_drawMat:Matrix;
		private var m_skewMat:Matrix;

		// Cached static VcamBG clips
		private var m_cachedBGs:Array;

		// Native D3D11 + WGC GPU Upscaler ANE
		private var m_upscalerCls:*;
		private var m_upscalerSupported:Boolean;
		private var m_upscalerActive:Boolean;
		private var m_activeGpuMode:int;
		private var m_startSeq:int;
		private var m_savedWinBounds:Rectangle;
		private var m_winBoundsSaved:Boolean;
		private var m_qualityHooked:Boolean;
		private var m_fsCb:*;

		public function PerfBoostMod()
		{
			super();
			m_inMatch = false;
			m_stageData = null;
			m_savedShadowsSetting = false;
			m_shadowsSuppressed = false;
			m_shadowCache = {};
			m_shadowCacheKeys = [];
			m_shadowBitmaps = {};
			m_shadowColor = new ColorTransform(0, 0, 0, 1.0, 0, 0, 0, 0);
			m_drawMat = new Matrix();
			m_skewMat = new Matrix();
			m_cachedBGs = [];
			m_upscalerCls = null;
			m_upscalerSupported = false;
			m_upscalerActive = false;
			m_activeGpuMode = -1;
			m_startSeq = 0;
			m_savedWinBounds = null;
			m_winBoundsSaved = false;
			m_qualityHooked = false;
			m_fsCb = null;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host) return;

			host.addHook("MATCH_START", onMatchStart);
			host.addHook("MATCH_END", onMatchEnd);
			host.addHook("MODE_END", onMatchEnd);
			host.addHook("MENU_SHOW", onMenuShow);

			try
			{
				var mainCls:* = EngineRefs.Main;
				if (mainCls && mainCls.Root && mainCls.Root.stage)
				{
					m_stage = mainCls.Root.stage;
					// Capture-phase + bubble-phase at max priority so ESC & Ctrl+F ALWAYS reach us before menus/controls
					m_stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, true, 9999, false);
					m_stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, false, 9999, false);
					m_stage.addEventListener(FullScreenEvent.FULL_SCREEN, onFullScreen, false, 1000, false);
					m_stage.addEventListener(Event.ENTER_FRAME, onEnterFrame, false, -500, false);

					try
					{
						var upCls:* = EngineRefs.cls("com.masterwex.ane.upscaler.Upscaler");
						if (upCls)
						{
							m_upscalerCls = upCls;
							upCls.warmup();
							m_upscalerSupported = Boolean(upCls.isSupported());
							EngineRefs.gameLog("[perf_boost] Upscaler supported=" + m_upscalerSupported);
							applyOneTimeGpuDefault();
							if (isGpuFullscreenSelected() && ("setFullScreenMode" in mainCls))
							{
								mainCls.setFullScreenMode(getFullscreenQualityMode());
							}
						}
					}
					catch (eUp:*) { EngineRefs.gameLog("[perf_boost] Upscaler init err: " + eUp); }
				}
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[perf_boost] boot err: " + err);
			}
		}

		public function onBootEnd():void
		{
			stopGpuUpscaler(true);
			m_upscalerCls = null;
			exitMatch();
			if (m_fsCb)
			{
				try { m_fsCb.removeEventListener(Event.CHANGE, onQualityDropdownChange); } catch (e1:*) {}
				m_fsCb = null;
			}
			m_qualityHooked = false;
			if (m_stage)
			{
				m_stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, true);
				m_stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, false);
				m_stage.removeEventListener(FullScreenEvent.FULL_SCREEN, onFullScreen);
				m_stage.removeEventListener(Event.ENTER_FRAME, onEnterFrame);
			}
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeHook"]("MODE_END", onMatchEnd);
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
				}
				catch (err:*) {}
			}
			m_host = null;
		}

		private function getSaveQuality():Object
		{
			try
			{
				var sdCls:* = EngineRefs.cls("com.mcleodgaming.ssf2.util.SaveData");
				if (sdCls && sdCls.Quality) return sdCls.Quality;
			}
			catch (err:*) {}
			return null;
		}

		private function getFullscreenQualityMode():int
		{
			var q:Object = getSaveQuality();
			return q ? int(q.fullscreen_quality) : 0;
		}

		private function applyOneTimeGpuDefault():void
		{
			if (!m_upscalerSupported || !m_host) return;
			try
			{
				var already:* = m_host.saveExtGet(SAVE_GPU_DEFAULT_KEY, false);
				if (already === true || already === "true" || already === 1) return;
				var q:Object = getSaveQuality();
				if (q)
				{
					var isLowGpu:Boolean = false;
					try
					{
						var dcCls:* = EngineRefs.cls("com.masterwex.ane.dxgicomp.DxgiCompositor");
						if (dcCls && dcCls.isLowPowerGpu()) isLowGpu = true;
					}
					catch (eLg:*) {}
					q.fullscreen_quality = isLowGpu ? FS_MODE_GPU_1X : FS_MODE_GPU_2X;
					m_host.saveExtSet(SAVE_GPU_DEFAULT_KEY, true);
					EngineRefs.gameLog("[perf_boost] defaulted Fullscreen Quality -> " + (isLowGpu ? "GPU 1x (low-power iGPU)" : "GPU 2x"));
				}
			}
			catch (err:*) {}
		}

		private function isDxgiCompositorOwningFullscreen():Boolean
		{
			try
			{
				var mhCls:* = EngineRefs.ModHost;
				return Boolean(mhCls && ("dxgiCompositorActive" in mhCls) && mhCls["dxgiCompositorActive"]);
			}
			catch (e:*) {}
			return false;
		}

		private function isGpuFullscreenSelected():Boolean
		{
			if (isDxgiCompositorOwningFullscreen()) return false;
			if (!m_upscalerSupported) return false;
			var m:int = getFullscreenQualityMode();
			return (m == FS_MODE_GPU_1X || m == FS_MODE_GPU_2X);
		}

		private function onMenuShow(args:*):void
		{
			var menuObj:* = (args && ("menu" in args)) ? args.menu : args;
			if (!menuObj) return;
			var clsName:String = "";
			try { clsName = getQualifiedClassName(menuObj); } catch (e0:*) {}
			if (clsName.indexOf("QualityMenu") < 0) return;

			try
			{
				// Remove "Crisp (Pixel Art)" from Display Quality dropdown (silently always-on in-match!)
				var dispCb:* = ("DisplayQualityComboBox" in menuObj) ? menuObj.DisplayQualityComboBox : null;
				if (dispCb && int(dispCb.length) >= 5)
				{
					var lastItem:Object = dispCb.getItemAt(int(dispCb.length) - 1);
					if (lastItem && lastItem.label && String(lastItem.label).indexOf("Crisp") >= 0)
					{
						dispCb.removeItemAt(int(dispCb.length) - 1);
					}
					var dq:Object = getSaveQuality();
					if (dq && String(dq.display_quality) == "crisp")
					{
						dq.display_quality = StageQuality.HIGH;
						dispCb.selectedIndex = 2;
					}
				}

				if (!m_upscalerSupported) return;
				var fsCb:* = ("FullScreenQualityComboBox" in menuObj) ? menuObj.FullScreenQualityComboBox : null;
				if (fsCb)
				{
					// Ensure items 2 & 3 are GPU 1x (Speed) and GPU 2x (Quality)
					while (int(fsCb.length) > 2)
					{
						fsCb.removeItemAt(int(fsCb.length) - 1);
					}
					fsCb.addItem({"label": "GPU 1x (Speed)"});
					fsCb.addItem({"label": "GPU 2x (Quality)"});

					var curMode:int = getFullscreenQualityMode();
					if (curMode >= 0 && curMode < int(fsCb.length))
					{
						fsCb.selectedIndex = curMode;
					}
					if (m_fsCb !== fsCb)
					{
						if (m_fsCb)
						{
							try { m_fsCb.removeEventListener(Event.CHANGE, onQualityDropdownChange); } catch (eRm:*) {}
						}
						m_fsCb = fsCb;
						m_fsCb.addEventListener(Event.CHANGE, onQualityDropdownChange, false, -10, true);
						m_qualityHooked = true;
					}
				}
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[perf_boost] QualityMenu hook err: " + err);
			}
		}

		private function isAirFullscreen():Boolean
		{
			if (!m_stage) return false;
			return m_stage.displayState == StageDisplayState.FULL_SCREEN ||
				m_stage.displayState == StageDisplayState.FULL_SCREEN_INTERACTIVE;
		}

		private function onQualityDropdownChange(e:Event):void
		{
			if (!m_upscalerCls) return;
			var curMode:int = (m_fsCb && int(m_fsCb.selectedIndex) >= 0) ? int(m_fsCb.selectedIndex) : getFullscreenQualityMode();
			var q:Object = getSaveQuality();
			if (q) q.fullscreen_quality = curMode;
			var wantGpu:Boolean = (curMode == FS_MODE_GPU_1X || curMode == FS_MODE_GPU_2X);
			var airFs:Boolean = isAirFullscreen();
			EngineRefs.gameLog("[perf_boost] quality change mode=" + curMode + " upscalerActive=" + m_upscalerActive + " activeGpuMode=" + m_activeGpuMode + " airFs=" + airFs);

			if (m_upscalerActive)
			{
				if (!wantGpu)
				{
					// Switching away from GPU while in fullscreen -> restore window & enter AIR fullscreen
					stopGpuUpscaler(true);
					setTimeout(function():void {
						try
						{
							if (m_stage && !isGpuFullscreenSelected())
							{
								m_stage.displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE;
							}
						}
						catch (eFs:*) {}
					}, 120);
				}
				else if (curMode != m_activeGpuMode)
				{
					// Switching live between GPU 1x <-> GPU 2x: cleanly stop WGC, wait for teardown, then restart at new size
					stopGpuUpscaler(false);
					var switchSeq:int = m_startSeq;
					setTimeout(function():void {
						if (m_startSeq != switchSeq) return;
						if (isGpuFullscreenSelected()) startGpuUpscaler();
					}, 160);
				}
			}
			else if (wantGpu && airFs)
			{
				// Switching from Software/Hardware -> GPU while ALREADY in AIR fullscreen -> exit AIR fullscreen & engage GPU upscaler!
				try
				{
					if (m_stage)
					{
						m_stage.displayState = StageDisplayState.NORMAL;
					}
					var enterSeq:int = ++m_startSeq;
					setTimeout(function():void {
						if (m_startSeq != enterSeq) return;
						if (isGpuFullscreenSelected()) startGpuUpscaler();
					}, 180);
				}
				catch (eSw:*) {}
			}
		}

		private function onKeyDown(e:KeyboardEvent):void
		{
			// ESC exits GPU fullscreen just like native AIR fullscreen!
			if (m_upscalerActive && e.keyCode == 27)
			{
				stopGpuUpscaler(true);
				e.preventDefault();
				e.stopImmediatePropagation();
				return;
			}

			// Intercept SSF2's native Ctrl+F fullscreen toggle directly when Fullscreen Quality == GPU 1x / 2x
			if (e.ctrlKey && e.keyCode == 70 && !e.shiftKey && !e.altKey)
			{
				if (m_upscalerActive)
				{
					stopGpuUpscaler(true);
					e.stopImmediatePropagation();
				}
				else if (isGpuFullscreenSelected() && m_upscalerCls)
				{
					startGpuUpscaler();
					e.stopImmediatePropagation();
				}
			}
		}

		private function onFullScreen(e:FullScreenEvent):void
		{
			if (!e.fullScreen) return;
			if (!isGpuFullscreenSelected() || !m_upscalerCls) return;

			// Intercept Maximize / AIR fullscreen and switch to Native D3D11 GPU Upscaler
			try
			{
				if (m_stage)
				{
					m_stage.displayState = StageDisplayState.NORMAL;
				}
				setTimeout(function():void {
					if (isGpuFullscreenSelected()) startGpuUpscaler();
				}, 100);
			}
			catch (err:*) {}
		}

		private function getNativeWindow():NativeWindow
		{
			try
			{
				if (m_stage && ("nativeWindow" in m_stage)) return m_stage.nativeWindow;
			}
			catch (err:*) {}
			return null;
		}

		private function applyGpuWindowSize(gpuMode:int):void
		{
			var nw:NativeWindow = getNativeWindow();
			if (!nw || !m_stage) return;
			try
			{
				// Save user's original windowed bounds once before any GPU 1x/2x resize
				if (!m_winBoundsSaved)
				{
					m_savedWinBounds = nw.bounds.clone();
					m_winBoundsSaved = true;
				}

				var chromeW:Number = nw.width - m_stage.stageWidth;
				var chromeH:Number = nw.height - m_stage.stageHeight;
				if (chromeW < 0 || chromeW > 120) chromeW = 16;
				if (chromeH < 0 || chromeH > 120) chromeH = 39;

				var mainCls:* = EngineRefs.Main;
				var baseW:Number = (mainCls && Number(mainCls.Width) > 0) ? Number(mainCls.Width) : 640;
				var baseH:Number = (mainCls && Number(mainCls.Height) > 0) ? Number(mainCls.Height) : 360;
				var scale:Number = (gpuMode == FS_MODE_GPU_2X) ? 2.0 : 1.0;

				var targetCW:Number = Math.round(baseW * scale);
				var targetCH:Number = Math.round(baseH * scale);

				// Clamp cleanly to screen visible bounds if monitor is smaller than 1280x720
				var vis:Rectangle = null;
				try
				{
					var screens:Array = Screen.getScreensForRectangle(nw.bounds);
					var scr:Screen = (screens && screens.length > 0) ? (screens[0] as Screen) : Screen.mainScreen;
					if (scr) vis = scr.visibleBounds;
				}
				catch (eScr:*) {}

				if (vis)
				{
					var maxCW:Number = vis.width - chromeW;
					var maxCH:Number = vis.height - chromeH;
					if (targetCW > maxCW || targetCH > maxCH)
					{
						var clampRatio:Number = Math.min(maxCW / targetCW, maxCH / targetCH);
						targetCW = Math.max(baseW, Math.floor(targetCW * clampRatio));
						targetCH = Math.max(baseH, Math.floor(targetCH * clampRatio));
					}
				}

				var newW:Number = targetCW + chromeW;
				var newH:Number = targetCH + chromeH;
				var newX:Number = nw.x;
				var newY:Number = nw.y;
				if (vis)
				{
					if (newX + newW > vis.right) newX = vis.right - newW;
					if (newY + newH > vis.bottom) newY = vis.bottom - newH;
					if (newX < vis.left) newX = vis.left;
					if (newY < vis.top) newY = vis.top;
				}

				nw.bounds = new Rectangle(Math.round(newX), Math.round(newY), Math.round(newW), Math.round(newH));
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[perf_boost] applyGpuWindowSize err: " + err);
			}
		}

		private function restoreWindowBounds():void
		{
			if (!m_winBoundsSaved || !m_savedWinBounds) return;
			var nw:NativeWindow = getNativeWindow();
			if (nw)
			{
				try
				{
					nw.bounds = m_savedWinBounds.clone();
				}
				catch (err:*) {}
			}
			m_winBoundsSaved = false;
			m_savedWinBounds = null;
		}

		private function startGpuUpscaler():void
		{
			if (!m_upscalerCls || !m_upscalerSupported) return;
			var gpuMode:int = getFullscreenQualityMode();
			if (gpuMode != FS_MODE_GPU_1X && gpuMode != FS_MODE_GPU_2X) return;

			var seq:int = ++m_startSeq;
			applyGpuWindowSize(gpuMode);

			// Give AIR ~50ms to finish resizing its client area to exact 640x360 or 1280x720 before WGC starts
			setTimeout(function():void {
				if (m_startSeq != seq) return;
				try
				{
					var ok:Boolean = Boolean(m_upscalerCls.start(SHADER_RCAS));
					m_upscalerActive = ok;
					m_activeGpuMode = ok ? gpuMode : -1;
					if (!ok)
					{
						EngineRefs.gameLog("[perf_boost] GPU upscaler start failed: " + m_upscalerCls.getLastError());
						restoreWindowBounds();
					}
					else
					{
						EngineRefs.gameLog("[perf_boost] GPU upscaler ON (" + (gpuMode == FS_MODE_GPU_2X ? "2x 720p" : "1x 360p") + " RCAS)");
						setTimeout(function():void {
							try
							{
								if (m_upscalerCls && m_upscalerActive)
								{
									EngineRefs.gameLog("[perf_boost] GPU upscaler status active=" + m_upscalerCls.isActive() + " info=" + m_upscalerCls.getLastError());
								}
							}
							catch (eSt:*) {}
						}, 350);
					}
				}
				catch (err:*)
				{
					EngineRefs.gameLog("[perf_boost] GPU upscaler start err: " + err);
					restoreWindowBounds();
				}
			}, 50);
		}

		private function stopGpuUpscaler(restoreWindow:Boolean = true):void
		{
			m_startSeq++;
			if (m_upscalerCls)
			{
				try { m_upscalerCls.stop(); } catch (err:*) {}
			}
			m_upscalerActive = false;
			m_activeGpuMode = -1;
			if (restoreWindow)
			{
				restoreWindowBounds();
			}
		}

		private function getStageData():*
		{
			try
			{
				var gc:* = EngineRefs.GameController;
				return gc ? gc.stageData : null;
			}
			catch (err:*) {}
			return null;
		}

		private function onMatchStart(args:*):void
		{
			exitMatch();
			m_inMatch = true;
			m_stageData = getStageData();
			if (m_stageData)
			{
				applyMatchOptimizations(m_stageData);
			}
		}

		private function onMatchEnd(args:*):void
		{
			exitMatch();
		}

		private function exitMatch():void
		{
			restoreMatchOptimizations();
			clearShadowCache();
			m_inMatch = false;
			m_stageData = null;
		}

		private function applyMatchOptimizations(sd:*):void
		{
			if (!sd) return;
			try
			{
				// 0. Always-on crisp pixel-art rendering in-match (StageQuality.LOW = faster CPU + sharper pixels; menus stay HIGH)
				if (m_stage)
				{
					m_stage.quality = StageQuality.LOW;
				}

				// 1. Suppress InteractiveSprite's per-frame BitmapData.draw() in checkShadow/checkReflection
				if (!m_shadowsSuppressed && ("getQualitySettings" in sd))
				{
					var qs:Object = sd.getQualitySettings();
					if (qs != null)
					{
						m_savedShadowsSetting = Boolean(qs.shadows);
						qs.shadows = false;
						m_shadowsSuppressed = true;
					}
				}

				var shRef:DisplayObjectContainer = sd.ShadowsRef as DisplayObjectContainer;
				if (shRef)
				{
					while (shRef.numChildren > 0)
					{
						shRef.removeChildAt(0);
					}
				}

				// 2. Enable cacheAsBitmap on static pan-only VcamBG layers
				var cam:* = sd.CamRef;
				if (cam && cam.BGs)
				{
					var bgs:* = cam.BGs;
					for (var i:int = 0; i < bgs.length; i++)
					{
						var bg:* = bgs[i];
						if (!bg || !bg.sprite) continue;
						var sp:MovieClip = bg.sprite as MovieClip;
						if (sp && isStaticClip(sp, 3))
						{
							if (!sp.cacheAsBitmap)
							{
								sp.cacheAsBitmap = true;
								m_cachedBGs.push(sp);
							}
						}
					}
				}
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[perf_boost] apply err: " + err);
			}
		}

		private function restoreMatchOptimizations():void
		{
			for (var uid:String in m_shadowBitmaps)
			{
				var bmp:Bitmap = m_shadowBitmaps[uid] as Bitmap;
				if (bmp && bmp.parent) bmp.parent.removeChild(bmp);
			}
			m_shadowBitmaps = {};

			if (m_shadowsSuppressed && m_stageData)
			{
				try
				{
					var qs:Object = m_stageData.getQualitySettings();
					if (qs != null) qs.shadows = m_savedShadowsSetting;
				}
				catch (err:*) {}
			}
			m_shadowsSuppressed = false;

			for (var i:int = 0; i < m_cachedBGs.length; i++)
			{
				try { (m_cachedBGs[i] as DisplayObject).cacheAsBitmap = false; } catch (e2:*) {}
			}
			m_cachedBGs.length = 0;

			// Restore crisp vector StageQuality.HIGH for menus
			if (m_stage)
			{
				try { m_stage.quality = StageQuality.HIGH; } catch (eQ:*) {}
			}
		}

		private function isStaticClip(mc:MovieClip, depth:int):Boolean
		{
			if (!mc) return true;
			if (mc.totalFrames > 1) return false;
			if (depth <= 0) return true;
			for (var i:int = 0; i < mc.numChildren; i++)
			{
				var ch:MovieClip = mc.getChildAt(i) as MovieClip;
				if (ch && !isStaticClip(ch, depth - 1)) return false;
			}
			return true;
		}

		private function onEnterFrame(e:Event):void
		{
			// Keep m_upscalerActive synced if overlay exited externally, and restore user's window bounds
			if (m_upscalerActive && m_upscalerCls)
			{
				try
				{
					if (!m_upscalerCls.isActive())
					{
						m_upscalerActive = false;
						m_activeGpuMode = -1;
						restoreWindowBounds();
					}
				}
				catch (eAct:*) {}
			}

			var sd:* = getStageData();
			if (!sd)
			{
				if (m_inMatch) exitMatch();
				return;
			}
			if (!m_inMatch || sd != m_stageData)
			{
				onMatchStart(null);
			}

			if (m_savedShadowsSetting)
			{
				updateCachedShadows(sd);
			}
		}

		private function updateCachedShadows(sd:*):void
		{
			var shRef:DisplayObjectContainer = sd.ShadowsRef as DisplayObjectContainer;
			var light:DisplayObject = sd.LightSource as DisplayObject;
			var chars:* = sd.Characters;
			if (!shRef || !light || !chars) return;

			for (var i:int = 0; i < chars.length; i++)
			{
				var ch:* = chars[i];
				if (!ch) continue;
				var uid:String = String(i);
				try { uid = String(ch.UID); } catch (e0:*) {}

				var bmp:Bitmap = m_shadowBitmaps[uid] as Bitmap;
				var mc:MovieClip = ch.MC as MovieClip;
				var grounded:Boolean = false;
				try { grounded = Boolean(ch.OnTerrain || ch.OnPlatform); } catch (e1:*) {}

				if (!mc || !mc.visible || !mc.parent || mc.alpha <= 0.01 || !grounded)
				{
					if (bmp) bmp.visible = false;
					continue;
				}

				var anim:String = "";
				var frameNum:int = 1;
				try { anim = String(ch.CurrentFrame || mc.currentLabel || mc.currentFrame); } catch (e2:*) {}
				try { frameNum = int(ch.CurrentFrameNum); } catch (e3:*) {}

				var key:String = uid + "|" + anim + "|" + frameNum;
				var cached:Object = getOrBakeShadowFrame(key, mc);
				if (!cached || !cached.bmp)
				{
					if (bmp) bmp.visible = false;
					continue;
				}

				if (!bmp)
				{
					bmp = new Bitmap(cached.bmp, PixelSnapping.AUTO, false);
					bmp.transform.colorTransform = m_shadowColor;
					m_shadowBitmaps[uid] = bmp;
					shRef.addChild(bmp);
				}
				else
				{
					if (bmp.bitmapData != cached.bmp) bmp.bitmapData = cached.bmp;
					if (bmp.parent != shRef) shRef.addChild(bmp);
				}

				var dx:Number = mc.x - light.x;
				var skew:Number = dx * 0.002;
				if (skew > 0.75) skew = 0.75;
				if (skew < -0.75) skew = -0.75;

				var flipX:Number = (mc.scaleX < 0) ? -1.0 : 1.0;
				var sx:Number = Math.abs(mc.scaleX);
				var sy:Number = Math.abs(mc.scaleY);

				m_skewMat.identity();
				m_skewMat.translate(cached.bx, cached.by);
				m_skewMat.scale(flipX * sx, sy);
				var a:Number = m_skewMat.a;
				var c:Number = m_skewMat.c;
				var d:Number = m_skewMat.d;
				var tx:Number = m_skewMat.tx;
				var ty:Number = m_skewMat.ty;
				m_skewMat.setTo(
					a,
					0,
					c + skew * d,
					-0.25 * d,
					tx + skew * ty + mc.x,
					-0.25 * ty + mc.y
				);

				bmp.transform.matrix = m_skewMat;
				bmp.alpha = 0.25 * mc.alpha;
				bmp.visible = true;
			}
		}

		private function getOrBakeShadowFrame(key:String, mc:MovieClip):Object
		{
			var entry:Object = m_shadowCache[key];
			if (entry != null) return entry;

			var bounds:Rectangle = mc.getBounds(mc);
			if (!bounds || bounds.width < 1 || bounds.height < 1 || bounds.width > 1000 || bounds.height > 1000 || bounds.y >= 0)
			{
				entry = { bmp: null };
				m_shadowCache[key] = entry;
				return entry;
			}

			var h:Number = bounds.height;
			if (bounds.y + h > 0) h = -bounds.y;
			if (h < 1)
			{
				entry = { bmp: null };
				m_shadowCache[key] = entry;
				return entry;
			}

			var bw:int = Math.ceil(bounds.width);
			var bh:int = Math.ceil(h);
			if (bw < 1 || bh < 1) return null;

			try
			{
				if (m_shadowCacheKeys.length >= MAX_CACHE_ENTRIES)
				{
					var oldKey:String = m_shadowCacheKeys.shift();
					var old:Object = m_shadowCache[oldKey];
					if (old && old.bmp) (old.bmp as BitmapData).dispose();
					delete m_shadowCache[oldKey];
				}

				var bd:BitmapData = new BitmapData(bw, bh, true, 0);
				m_drawMat.identity();
				m_drawMat.translate(-bounds.x, -bounds.y);
				if ("drawWithQuality" in bd)
				{
					bd.drawWithQuality(mc, m_drawMat, null, null, null, false, StageQuality.LOW);
				}
				else
				{
					bd.draw(mc, m_drawMat, null, null, null, false);
				}

				entry = { bmp: bd, bx: bounds.x, by: bounds.y, bh: bh };
				m_shadowCache[key] = entry;
				m_shadowCacheKeys.push(key);
				return entry;
			}
			catch (err:*) {}
			return null;
		}

		private function clearShadowCache():void
		{
			for (var i:int = 0; i < m_shadowCacheKeys.length; i++)
			{
				var e:Object = m_shadowCache[m_shadowCacheKeys[i]];
				if (e && e.bmp)
				{
					try { (e.bmp as BitmapData).dispose(); } catch (err:*) {}
				}
			}
			m_shadowCache = {};
			m_shadowCacheKeys.length = 0;
		}
	}
}
