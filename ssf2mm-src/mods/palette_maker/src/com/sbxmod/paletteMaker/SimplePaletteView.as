package com.sbxmod.paletteMaker
{
	import flash.desktop.Clipboard;
	import flash.desktop.ClipboardFormats;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.GradientType;
	import flash.display.Loader;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.FocusEvent;
	import flash.events.IOErrorEvent;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.filters.GlowFilter;
	import flash.geom.ColorTransform;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.net.FileFilter;
	import flash.net.URLRequest;
	import flash.net.navigateToURL;
	import flash.system.LoaderContext;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFieldType;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import flash.ui.Keyboard;
	import flash.utils.ByteArray;
	import flash.utils.Dictionary;
	import flash.utils.clearTimeout;
	import flash.utils.getTimer;
	import flash.utils.setTimeout;
	import __AS3__.vec.Vector;
	import com.mcleodgaming.ssf2.util.TextureMaskRuntime;
	import ssf2mm.shared.HsvWheel;

	/**
	 * Custom Colors (Simple Mode) editor.
	 * Animated space background, customizable UI theme (default Vault Green),
	 * PA + Unique Sprites, 7-row Groups / Palette Mode + New Group,
	 * RGB/HSV/Alpha sliders, Color Wheel, Screen Eyedropper, Profile, and Training Mode Test.
	 */
	public class SimplePaletteView extends Sprite
	{
		private static const VISIBLE_GROUP_ROWS:int = 7;
		private static const GROUP_ROW_H:Number = 24;
		private static const GROUP_ROW_GAP:Number = 5;
		private static const WHEEL_SV_SIZE:int = 168;

		private var m_w:Number;
		private var m_h:Number;
		private var m_statsName:String;
		private var m_onExit:Function;
		private var m_theme:Object;

		private var m_groups:Array;
		private var m_states:Array;
		private var m_hiddenIds:Object = {};
		private var m_editingCustomGroupId:String = null;
		private var m_editSeq:int = 1;
		private var m_selectedIdx:int = 0;
		private var m_multiGroupMode:Boolean = false;
		private var m_selectedGroups:Dictionary = new Dictionary(); // groupIdx -> true
		private var m_scrollOffset:int = 0;
		private static var s_lastSliderMode:String = "rgb"; // persists RGB/HSV across linked character tab switches
		private var m_sliderMode:String = s_lastSliderMode; // "rgb" | "hsv"
		private var m_checkerOn:Boolean = false;
		private var m_flashIdx:int = -1;
		private var m_flashRgbSet:Dictionary = null;
		private var m_flashTimer:uint = 0;
		private var m_baseTemplate:Object = null;
		private var m_loadedFilterProps:Object = null;
		private var m_textureMasks:Array = [];
		private var m_imageMaskPopup:Sprite = null;
		private var m_wheelBorderTarget:Object = null;

		// Palette Mode & New Group state
		private var m_paletteMode:Boolean = false;
		private var m_allPaletteColors:Array = []; // Array of base RGB uints
		private var m_selectedSwatches:Dictionary = new Dictionary(); // baseRgb -> true
		private var m_selectedSwatchOrder:Array = []; // ordered list of selected baseRgb uints (first = initial primary)
		private var m_paletteSelectionTinted:Boolean = false; // true once user picks a color for the active selection
		private var m_paletteAppliedTarget:Object = null; // { r, g, b, a }
		private var m_sameColorMode:Boolean = false; // Palette Mode: treat every selected swatch individually (no primary ramp)
		private var m_sameAutoOn:Boolean = false; // true when m_sameColorMode was auto-enabled by group's sameDefault
		private var m_isolateOn:Boolean = false;
		private var m_swatchOverrides:Dictionary = new Dictionary(); // baseRgb -> ARGB uint
		private var m_paletteScrollRow:int = 0;
		private var m_paletteSearchQuery:String = "";
		private var m_paletteSearchInput:TextField = null;
		private var m_paletteSearchPh:TextField = null;
		private var m_expectedSongId:String = "";
		private var m_paletteFocusRgb:int = -1;
		private var m_hoverPaletteSwatchRgb:int = -1;
		private var m_lastPaletteClickIdx:int = -1;
		private var m_swatchDragMode:int = 0; // 0=none, 1=selecting, -1=deselecting

		public static const SIMPLE_VERSION:String = "v0.9.76";

		// Undo / Redo history (retained per character during current session; fresh game launch starts empty)
		private static const MAX_HISTORY:int = 40;
		private static var s_sessionHistory:Object = {}; // statsName -> { undo:Array, redo:Array }
		private var m_undoStack:Array = [];
		private var m_redoStack:Array = [];
		private var m_undoBtn:Sprite = null;
		private var m_redoBtn:Sprite = null;
		private var m_dragSnapshotPushed:Boolean = false;

		// Gamepad navigation state
		private var m_padSliderIdx:int = 0;
		private var m_padWheelHueMode:Boolean = false;
		private var m_padUsingGamepad:Boolean = false;
		private var m_padUpHold:int = 0;
		private var m_padDownHold:int = 0;
		private var m_padLeftHold:int = 0;
		private var m_padRightHold:int = 0;
		private var m_padALetGo:Boolean = true;
		private var m_padBLetGo:Boolean = true;
		private var m_padShieldLetGo:Boolean = true;
		private var m_padGrabLetGo:Boolean = true;
		private var m_padTauntLetGo:Boolean = true;
		private var m_padStartLetGo:Boolean = true;

		// Interactive ? Help Tooltip overlay
		private var m_helpMode:Boolean = false;
		private var m_helpBtn:Sprite = null;
		private var m_helpTooltip:Sprite = null;

		// Eyedropper state
		private var m_eyedropperActive:Boolean = false;
		private var m_eyedropperJustCancelledAt:int = -1000;
		private var m_eyedropperBtn:Sprite = null;
		private var m_eyedropperBanner:Sprite = null;
		private var m_eyedropperSnap:BitmapData = null;
		private var m_eyedropperOrigState:Object = null;
		private var m_eyedropperOrigOverrides:Dictionary = null;

		[Embed(source="color_sheet_template.png")]
		private static var ColorSheetTemplateAsset:Class;

		// Source & working bitmaps
		private var m_sheetLoader:Loader = null;
		private var m_srcSheet:BitmapData = null;
		private var m_srcPixels:Vector.<uint> = null;
		private var m_outSheet:BitmapData = null;
		private var m_paSrcBd:BitmapData = null;
		private var m_paCrop:Object = null;
		private var m_paBitmap:Bitmap = null;
		private var m_paOverlayBitmap:Bitmap = null;
		private var m_paOverlayBd:BitmapData = null;
		private var m_paBd:BitmapData = null;
		private var m_charDropdown:Sprite = null;
		private var m_stageArea:Sprite = null;
		private var m_uniqueLayer:Sprite = null;
		private var m_devLinkTip:TextField = null;
		private var m_devLinkShown:String = "";
		private var m_uniqueMask:Shape = null;
		private var m_uniqueScrollTrack:Sprite = null;
		private var m_uniqueScrollThumb:Shape = null;
		private var m_uniqueScrollRow:int = 0;
		private var m_uniqueTotalRows:int = 0;
		private var m_soloUniqueIdx:int = -1;
		private var m_soloColorSetIdx:int = -1;
		private var m_soloColorSet:Dictionary = null;
		private var m_viewPickMode:Boolean = false;
		private var m_viewBtn:Sprite = null;
		private var m_exitSoloBtn:Sprite = null;
		private static const UNIQUE_COLS:int = 4;
		private static const UNIQUE_VIS_ROWS:int = 3;
		private var m_scanBadge:Sprite = null;
		private var m_scanStepFn:Function = null;
		private var m_liveUniqueRaw:Array = []; // [{ srcBd, hidden, label }]
		private var m_uniqueBitmaps:Array = [];
		private var m_fxPreviewCache:Object = {}; // linkage -> BitmapData or false
		private var m_fxPreviewBitmaps:Array = []; // active Bitmap previews when an FX group is selected
		private var m_showingFxPreviewIdx:int = -1;
		private static var s_uniqueSpriteCache:Object = {}; // statsName -> Array of { bd:BitmapData, label:String, hidden:Boolean, extra:Boolean, big:Boolean, wide:Boolean }
		private static var s_paSrcCache:Object = {}; // statsName -> { paBd:BitmapData, overlayBd:BitmapData }

		// Layers
		private var m_bgLayer:Sprite;
		private var m_uiLayer:Sprite;
		private var m_popupLayer:Sprite;
		private var m_spaceBg:DisplayObject = null;

		// UI references rebuilt on theme change
		private var m_savedNameText:String = "Default Mario";
		private var m_nameInput:TextField;
		private var m_previewBg:Shape;
		private var m_groupListLayer:Sprite;
		private var m_groupScrollTrack:Sprite;
		private var m_groupScrollThumb:Shape;
		private var m_draggingGroupScroll:Boolean = false;
		private var m_draggingUniqueScroll:Boolean = false;
		private var m_paletteModeBtn:Sprite;
		private var m_newGroupBtn:Sprite;
		private var m_multiGroupBtn:Sprite;
		private var m_modePill:Sprite;
		private var m_liveSwatchBtn:Sprite;
		private var m_liveSwatch:Shape;
		private var m_liveHexTf:TextField;
		private var m_activeSwatchStrip:Sprite;

		// 4 Sliders
		private var m_sliderLabels:Array = [];
		private var m_sliderTracks:Array = [];
		private var m_sliderThumbs:Array = [];
		private var m_sliderVals:Array = [];
		private var m_editingSliderValIdx:int = -1;
		private var m_sliderHitAreas:Array = [];
		private var m_dragSliderIdx:int = -1;
		private var m_sliderTrackX:Number = 192;
		private var m_sliderTrackW:Number = 372;

		// Popups
		private var m_colorWheelPopup:Sprite = null;
		private var m_wheelSvBd:BitmapData = null;
		private var m_wheelHueBd:BitmapData = null;
		private var m_wheelSvCross:Shape = null;
		private var m_wheelHueBar:Shape = null;
		private var m_wheelDragMode:String = ""; // "sv" | "hue"
		private var m_wheelHue:Number = 0;
		private var m_wheelSat:Number = 1;
		private var m_wheelVal:Number = 1;
		private var m_wheelSvHit:Sprite = null;
		private var m_wheelHueHit:Sprite = null;
		private var m_wheelHexInput:TextField = null;
		private var m_wheelForTheme:Boolean = false;

		private var m_profilePopup:Sprite = null;
		private var m_sharePopup:Sprite = null;
		private var m_newGroupPopup:Sprite = null;

		// Stage background & music + Jukebox / Stage picker return hooks
		private var m_stageBgContainer:Sprite = null;
		private var m_stageBgClips:Array = [];
		private var m_stageLoadGen:int = 0;
		private var m_jukeboxWatch:Function = null;
		private var m_jukeboxSawOpen:Boolean = false;
		private var m_jukeboxWaitFrames:int = 0;
		private var m_suspendedForOverlay:Boolean = false;
		private static var s_pickingStageView:SimplePaletteView = null;
		private var m_stagePickBackBtn:* = null;
		private var m_stagePickBack:Function = null;

		// Hover Magnifier Loupe
		private var m_magSprite:Sprite = null;
		private var m_magFrame:Shape = null;
		private var m_magGrid:Shape = null;
		private var m_magReticle:Shape = null;
		private var m_magZoom:int = 11;
		private var m_magBoxH:Number = 176;
		private var m_magAnchorX:Number = 0;
		private var m_magAnchorY:Number = 0;
		private var m_magPixelMarker:Sprite = null;
		private var m_magBd:BitmapData = null;
		private var m_magBmp:Bitmap = null;
		private var m_magLabel:TextField = null;
		private var m_magLink:TextField = null;
		private var m_magSwatch:Shape = null;
		private var m_magHit:Object = null;
		private var m_magControlDriven:Boolean = false;
		private var m_magLastMouseX:Number = -9999;
		private var m_magLastMouseY:Number = -9999;
		private var m_magPadDirHold:int = 0;
		private var m_hoverBaseRgb:int = -1;
		private var m_lastCycleRgb:int = -1;
		private var m_lastCyclePos:int = -1;

		// Training Mode Test state (static watcher survives disposeAllMenus when Training exits)
		private static var s_testActive:Boolean = false;
		public static function isTestActive():Boolean { return s_testActive; }
		private static var s_testSawStage:Boolean = false;
		private static var s_testDefaultsApplied:Boolean = false;
		private static var s_testDefaultsLogged:Boolean = false;
		private static var s_testCamLockFrames:int = 0;
		private static var s_testPayload:Object = null;
		private static var s_testPartnerName:String = null;
		private static var s_testPartnerPayload:Object = null;
		private static var s_testApplied:Boolean = false;
		private static var s_testLastPlayerForm:String = "";
		private static var s_testStatsName:String = null;
		private static var s_testCostumeName:String = "";
		private static var s_testWasPaused:Boolean = false;
		private static var s_testPauseToys:PauseScreenshotToys = null;
		private static var s_testHudHidden:Boolean = false;
		private static var s_testGigaFinal:Boolean = false;
		private static var s_testGigaDelay:int = 0;
		private static var s_testGigaPrevRevival:Boolean = false;
		private static var s_testGigaGame:* = null;
		private static var s_testTellyInit:Boolean = false;

		private var m_disposed:Boolean = false;
		private var m_restoredFromDraft:Boolean = false;

		public function SimplePaletteView(statsName:String, onExit:Function)
		{
			super();
			m_w = Ssf2.Main.Width;
			m_h = Ssf2.Main.Height;
			m_statsName = SimplePaletteData.canonicalStatsName(statsName);
			SimplePaletteData.lastCharacter = m_statsName;
			m_onExit = onExit;
			m_theme = SimplePaletteData.getCurrentTheme(m_statsName);
			m_savedNameText = "Default " + capitalize(m_statsName);

			m_groups = SimplePaletteData.getGroupsForCharacter(m_statsName);
			for (var gi:int = 0; gi < m_groups.length; gi++)
			{
				m_groups[gi].origBasePrim = uint(m_groups[gi].basePrim) & 0x00FFFFFF;
			};
			ensureAttackFxGroup();
			m_hiddenIds = SimplePaletteData.getHiddenGroupIds(m_statsName);
			m_allPaletteColors = SimplePaletteData.getAllPaletteColors(m_groups);
			initDefaultStates();
			if (SimplePaletteData.pendingTestResume && SimplePaletteData.pendingTestResume.statsName == m_statsName)
			{
				restoreDraftObject(SimplePaletteData.pendingTestResume);
				SimplePaletteData.pendingTestResume = null;
				m_restoredFromDraft = true;
			}
			else
			{
				var tempDraft:Object = SimplePaletteData.loadTempDraft(m_statsName);
				if (tempDraft && int(tempDraft.draftVersion) >= 3)
				{
					restoreDraftObject(tempDraft);
					m_restoredFromDraft = true;
				};
			};
			if (s_sessionHistory.hasOwnProperty(m_statsName) && s_sessionHistory[m_statsName])
			{
				var sh:Object = s_sessionHistory[m_statsName];
				m_undoStack = (sh.undo is Array) ? (sh.undo as Array).concat() : [];
				m_redoStack = (sh.redo is Array) ? (sh.redo as Array).concat() : [];
			};
			loadBaseTemplate();
			applySameDefaultForSelected();

			m_bgLayer = new Sprite();
			m_uiLayer = new Sprite();
			m_popupLayer = new Sprite();
			addChild(m_bgLayer);
			addChild(m_uiLayer);
			addChild(m_popupLayer);

			drawBackground();
			buildUi();
			loadFighterAndStageResources(true);
			syncSlidersFromSelected();
			refreshRightPanel();

			addEventListener(Event.ADDED_TO_STAGE, onAddedToStage);
		}

		private function onAddedToStage(e:Event):void
		{
			removeEventListener(Event.ADDED_TO_STAGE, onAddedToStage);
			if (stage)
			{
				stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, true, 100, true);
				stage.addEventListener(MouseEvent.MOUSE_WHEEL, onMagWheel, true, 100, true);
				stage.addEventListener(MouseEvent.MOUSE_MOVE, onStageMouseMove, false, 0, true);
				stage.addEventListener(MouseEvent.MOUSE_UP, onStageMouseUp, false, 0, true);
				stage.addEventListener(MouseEvent.MOUSE_DOWN, onStageSpriteClick, false, 0, true);
			};
			this.addEventListener(Event.ENTER_FRAME, onGamepadPollTick, false, 0, true);
			if (SimplePaletteData.needsFirstTimeCreatorPrompt)
			{
				openProfilePopup(true);
			};
		}

		public function dispose():void
		{
			if (m_disposed) return;
			saveCurrentAsTempDraft();
			m_disposed = true;
			stopEyedropper();
			if (m_flashTimer != 0)
			{
				clearTimeout(m_flashTimer);
				m_flashTimer = 0;
			};
			if (stage)
			{
				stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, true);
				stage.removeEventListener(MouseEvent.MOUSE_WHEEL, onMagWheel, true);
				stage.removeEventListener(MouseEvent.MOUSE_MOVE, onStageMouseMove);
				stage.removeEventListener(MouseEvent.MOUSE_UP, onStageMouseUp);
				stage.removeEventListener(MouseEvent.MOUSE_DOWN, onStageSpriteClick);
			};
			this.removeEventListener(Event.ENTER_FRAME, onGamepadPollTick);
			if (m_magBd) { m_magBd.dispose(); m_magBd = null; };
			if (m_sheetLoader)
			{
				try { m_sheetLoader.unload(); } catch (err:*) {};
				m_sheetLoader = null;
			};
			stopJukeboxWatch();
			stopLiveUniqueScan();
			detachStagePickBack();
			if (s_pickingStageView == this) s_pickingStageView = null;
			clearStageBgClips();
			if (m_spaceBg)
			{
				try { Ssf2.Utils.recursiveMovieClipPlay(m_spaceBg, false, false); } catch (bgErr:*) {};
				m_spaceBg = null;
			};
			if (m_wheelSvBd) { m_wheelSvBd.dispose(); m_wheelSvBd = null; };
			if (m_wheelHueBd) { m_wheelHueBd.dispose(); m_wheelHueBd = null; };
			disposeBitmaps();
		}

		private function disposeBitmaps():void
		{
			if (m_srcSheet) { m_srcSheet.dispose(); m_srcSheet = null; };
			if (m_outSheet) { m_outSheet.dispose(); m_outSheet = null; };
			if (m_paSrcBd) { m_paSrcBd.dispose(); m_paSrcBd = null; };
			if (m_paBd) { m_paBd.dispose(); m_paBd = null; };
			m_srcPixels = null;
			for (var k:int = 0; k < m_liveUniqueRaw.length; k++)
			{
				if (m_liveUniqueRaw[k] && m_liveUniqueRaw[k].srcBd)
				{
					m_liveUniqueRaw[k].srcBd.dispose();
				};
			};
			m_liveUniqueRaw = [];
			for (var i:int = 0; i < m_uniqueBitmaps.length; i++)
			{
				if (m_uniqueBitmaps[i].bd)
				{
					m_uniqueBitmaps[i].bd.dispose();
				};
			};
			m_uniqueBitmaps = [];
			for (var fxk:String in m_fxPreviewCache)
			{
				if (m_fxPreviewCache[fxk] is BitmapData)
				{
					(m_fxPreviewCache[fxk] as BitmapData).dispose();
				};
			};
			m_fxPreviewCache = {};
			m_fxPreviewBitmaps = [];
			m_showingFxPreviewIdx = -1;
		}

		private function initDefaultStates():void
		{
			m_states = [];
			m_swatchOverrides = new Dictionary();
			m_editSeq = 1;
			for (var i:int = 0; i < m_groups.length; i++)
			{
				var defRgb:uint = uint(m_groups[i].defTarget);
				m_states.push({
					r: (defRgb >> 16) & 0xFF,
					g: (defRgb >> 8) & 0xFF,
					b: defRgb & 0xFF,
					a: 100,
					editOrder: 0
				});
			};
		}

		private function loadBaseTemplate():void
		{
			try
			{
				var rm:Object = FormPair.baseCostume(m_statsName);
				if (!rm) rm = Ssf2.ResourceManager.getCostume(m_statsName, null, -1);
				if (!rm) rm = Ssf2.ResourceManager.getCostume(m_statsName, null);
				if (!rm && m_statsName == "gigabowser")
				{
					rm = Ssf2.ResourceManager.getCostume("bowser", null, -1);
					if (!rm) rm = Ssf2.ResourceManager.getCostume("bowser", null);
				};
				if (rm) m_baseTemplate = Ssf2.Utils.cloneObject(rm);
			}
			catch (err:*)
			{
				m_baseTemplate = null;
			};
		}

		/** Rebuild themed chrome cleanly when the user picks a new UI theme or hidden-sprites toggle in Settings. */
		private function rebuildThemedUi():void
		{
			if (m_nameInput) m_savedNameText = m_nameInput.text;
			while (m_uiLayer.numChildren > 0)
			{
				m_uiLayer.removeChildAt(0);
			};
			buildUi();
			if (m_paSrcBd)
			{
				mountLivePaBitmap();
				composeLiveSheetFromBitmaps();
				rebuildUniqueDisplayBitmaps();
				renderRecoloredSprites();
			};
			syncSlidersFromSelected();
			refreshRightPanel();
		}

		// =========================================================
		// BACKGROUND & UI CONSTRUCTION
		// =========================================================

		private function drawBackground():void
		{
			var bg:Shape = new Shape();
			bg.graphics.beginFill(0x050812, 1);
			bg.graphics.drawRect(0, 0, m_w, m_h);
			bg.graphics.endFill();
			m_bgLayer.addChild(bg);

			try
			{
				var spaceClip:DisplayObject = Ssf2.ResourceManager.getLibraryMC("menu_bg_space");
				if (spaceClip)
				{
					spaceClip.x = m_w * 0.5;
					spaceClip.y = m_h * 0.5;
					m_bgLayer.addChild(spaceClip);
					m_spaceBg = spaceClip;
				};
			}
			catch (err:*)
			{
			};

			m_stageBgContainer = new Sprite();
			m_stageBgContainer.scrollRect = new Rectangle(0, 0, m_w, m_h);
			m_stageBgContainer.mouseEnabled = false;
			m_stageBgContainer.mouseChildren = false;
			m_bgLayer.addChild(m_stageBgContainer);

			var scrim:Shape = new Shape();
			scrim.graphics.beginFill(0x000000, 0.28);
			scrim.graphics.drawRect(0, 0, m_w, m_h);
			scrim.graphics.endFill();
			m_bgLayer.addChild(scrim);
		}

		private function clearStageBgClips():void
		{
			for (var i:int = 0; i < m_stageBgClips.length; i++)
			{
				var clip:MovieClip = m_stageBgClips[i] as MovieClip;
				if (clip)
				{
					try { Ssf2.Utils.recursiveMovieClipPlay(clip, false, false); } catch (stopErr:*) {};
					if (clip.parent) clip.parent.removeChild(clip);
				};
			};
			m_stageBgClips = [];
			if (m_stageBgContainer)
			{
				while (m_stageBgContainer.numChildren > 0)
				{
					m_stageBgContainer.removeChildAt(0);
				};
			};
			if (m_spaceBg) m_spaceBg.visible = true;
		}

		private function loadStageBackgroundAndMusic(playMusic:Boolean):void
		{
			var stageId:String = SimplePaletteData.getStageForCharacter(m_statsName);
			if (!stageId || stageId.length == 0) stageId = "waitingroom";
			m_stageLoadGen++;
			var gen:int = m_stageLoadGen;

			var res:* = null;
			try
			{
				res = Ssf2.ResourceManager.getResourceByID(stageId, true);
			}
			catch (rErr:*)
			{
				res = null;
			};

			if (res && hasLoadedStageCamera(res))
			{
				renderStageBackgroundFromResource(stageId, res, true);
				if (playMusic) playStageOrSavedMusic(stageId, res);
				return;
			};

			try
			{
				Ssf2.ResourceManager.queueResources([stageId]);
				Ssf2.ResourceManager.load({
					"oncomplete": function(ev:* = null):void
					{
						if (m_disposed || gen != m_stageLoadGen) return;
						var loadedRes:* = null;
						try { loadedRes = Ssf2.ResourceManager.getResourceByID(stageId, true); } catch (lrErr:*) {};
						if (loadedRes)
						{
							renderStageBackgroundFromResource(stageId, loadedRes, true);
							if (playMusic) playStageOrSavedMusic(stageId, loadedRes);
						};
					},
					"flushUnused": false
				});
			}
			catch (loadErr:*)
			{
			};
		}

		private function hasLoadedStageCamera(res:*):Boolean
		{
			try
			{
				var cam:Object = res ? (res.getProp("camera") as Object) : null;
				if (cam && cam.backgrounds is Array && (cam.backgrounds as Array).length > 0)
				{
					var first:Object = cam.backgrounds[0];
					var linkage:String = first ? String(first.linkage_id || first.linkage || "") : "";
					if (linkage && Ssf2.ResourceManager.getLibraryMC(linkage)) return true;
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		private function renderStageBackgroundFromResource(stageId:String, res:*, allowRetry:Boolean):void
		{
			if (m_disposed || !m_stageBgContainer || !res) return;
			clearStageBgClips();
			var painted:Boolean = false;
			try
			{
				var cam:Object = res.getProp("camera") as Object;
				var arr:Array = (cam && cam.backgrounds is Array) ? (cam.backgrounds as Array) : null;
				if (arr && arr.length > 0)
				{
					for (var i:int = 0; i < arr.length; i++)
					{
						var entry:Object = arr[i];
						if (!entry) continue;
						var linkage:String = String(entry.linkage_id || entry.linkage || "");
						if (!linkage) continue;
						var clip:MovieClip = Ssf2.ResourceManager.getLibraryMC(linkage) as MovieClip;
						if (!clip) continue;
						if (entry.foreground)
						{
							clip.visible = false;
						};
						clip.x = m_w * 0.5;
						clip.y = m_h * 0.5;
						m_stageBgContainer.addChild(clip);
						m_stageBgClips.push(clip);
						try { Ssf2.Utils.recursiveMovieClipPlay(clip, true, true); } catch (pErr:*) {};
						painted = true;
					};
				};
			}
			catch (err:*)
			{
				painted = false;
			};

			if (painted)
			{
				if (m_spaceBg) m_spaceBg.visible = false;
			}
			else if (allowRetry)
			{
				var retryGen:int = m_stageLoadGen;
				setTimeout(function():void
				{
					if (m_disposed || retryGen != m_stageLoadGen) return;
					renderStageBackgroundFromResource(stageId, res, false);
				}, 60);
			};
		}

		private function forcePlayStageSong(songId:String, gen:int):void
		{
			if (!songId || songId.length == 0) return;
			m_expectedSongId = songId;
			try { Ssf2.SoundQueue.instance.playMusic(songId, 0); } catch (playErr:*) {};
			var ensurePlaying:Function = function():void
			{
				if (m_disposed || gen != m_stageLoadGen || m_expectedSongId != songId) return;
				try
				{
					var sq:* = Ssf2.SoundQueue.instance;
					if (!sq) return;
					var curId:String = "";
					try { curId = String(sq.CurrentSongID || sq.currentSongID || ""); } catch (idErr:*) {};
					if (curId != songId)
					{
						try { sq.stopMusic(); } catch (stErr:*) {};
						sq.playMusic(songId, 0);
					};
				}
				catch (gErr:*) {};
			};
			setTimeout(ensurePlaying, 250);
			setTimeout(ensurePlaying, 750);
		}

		private function playStageOrSavedMusic(stageId:String, stageRes:*):void
		{
			var songId:String = SimplePaletteData.getSongForCharacter(m_statsName);
			if (!songId || songId.length == 0)
			{
				songId = StudioHomeStages.homeSongFor(m_statsName);
			};
			if (!songId || songId.length == 0)
			{
				songId = extractFirstStageSongId(stageRes);
			};
			if (!songId || songId.length == 0) return;
			var gen:int = m_stageLoadGen;

			var needsLoad:Boolean = false;
			try
			{
				needsLoad = (Ssf2.ResourceManager.getLibrarySound(songId) == null);
			}
			catch (chkErr:*)
			{
				needsLoad = true;
			};

			if (needsLoad)
			{
				try
				{
					Ssf2.ResourceManager.queueResources([songId]);
					Ssf2.ResourceManager.load({
						"oncomplete": function(ev:* = null):void
						{
							if (m_disposed || gen != m_stageLoadGen) return;
							forcePlayStageSong(songId, gen);
						},
						"flushUnused": false
					});
				}
				catch (qErr:*)
				{
				};
				return;
			};

			forcePlayStageSong(songId, gen);
		}

		private function extractFirstStageSongId(res:*):String
		{
			if (!res) return "";
			try
			{
				var music:* = res.getProp("music");
				if (music is String) return String(music);
				if (music is Array)
				{
					var arr:Array = music as Array;
					for (var i:int = 0; i < arr.length; i++)
					{
						var entry:* = arr[i];
						if (entry is String && String(entry).length > 0) return String(entry);
						if (entry is Object)
						{
							if (entry.id && String(entry.id).length > 0) return String(entry.id);
							if (entry.music && String(entry.music).length > 0) return String(entry.music);
							if (entry.linkage && String(entry.linkage).length > 0) return String(entry.linkage);
						};
					};
				};
			}
			catch (err:*)
			{
			};
			return "";
		}

		private function formatStageName(stageId:String):String
		{
			if (!stageId) return "Rest Area";
			try
			{
				var mappings:* = Ssf2.ResourceManager.getResourceByID("mappings");
				var meta:Object = (mappings && mappings.getProp("metadata")) ? mappings.getProp("metadata") : null;
				var stageMap:Object = (meta && meta.stage) ? meta.stage : null;
				if (stageMap && stageMap[stageId] && stageMap[stageId].name)
				{
					return String(stageMap[stageId].name);
				};
				var res:* = Ssf2.ResourceManager.getResourceByID(stageId, false);
				if (res)
				{
					var nm:* = res.getProp("name");
					if (nm && String(nm).length > 0) return String(nm);
				};
			}
			catch (err:*)
			{
			};
			return stageId;
		}

		private function buildUi():void
		{
			buildTopBar();
			buildLeftPreview();
			buildRightPanel();
			buildBottomDock();
		}

		private function buildTopBar():void
		{
			var bar:Sprite = new Sprite();
			var m:Matrix = new Matrix();
			m.createGradientBox(m_w, 30, Math.PI * 0.5, 0, 0);
			bar.graphics.beginGradientFill(GradientType.LINEAR, [m_theme.barTop, m_theme.barBot], [1, 1], [0, 255], m);
			bar.graphics.drawRect(0, 0, m_w, 30);
			bar.graphics.endFill();
			bar.graphics.beginFill(0x000000, 1);
			bar.graphics.drawRect(0, 29, m_w, 2);
			bar.graphics.endFill();
			bar.graphics.beginFill(m_theme.accent, 1);
			bar.graphics.drawRect(0, 31, m_w, 1.5);
			bar.graphics.endFill();
			m_uiLayer.addChild(bar);

			// Slanted trapezoid title badge: CUSTOM COLORS
			var badge:Shape = new Shape();
			badge.graphics.beginFill(m_theme.accent, 1);
			badge.graphics.lineStyle(1.5, 0x000000, 1);
			badge.graphics.moveTo(10, 4);
			badge.graphics.lineTo(112, 4);
			badge.graphics.lineTo(104, 25);
			badge.graphics.lineTo(2, 25);
			badge.graphics.lineTo(10, 4);
			badge.graphics.endFill();
			bar.addChild(badge);

			var badgeTf:TextField = makeText("CUSTOM COLORS", 9, 0xFFFFFF, true, true);
			badgeTf.x = 12;
			badgeTf.y = 8;
			bar.addChild(badgeTf);

			// "COSTUME NAME:" label + Text field + SAVE button right next to it
			var nameLbl:TextField = makeText("COSTUME NAME:", 10, 0xFFFFFF, true, true);
			nameLbl.x = 114;
			nameLbl.y = 6;
			bar.addChild(nameLbl);

			var nameBg:Shape = new Shape();
			nameBg.graphics.beginFill(0x061408, 0.92);
			nameBg.graphics.lineStyle(1, m_theme.border, 0.9);
			nameBg.graphics.drawRoundRect(208, 5, 100, 20, 4, 4);
			nameBg.graphics.endFill();
			bar.addChild(nameBg);

			m_nameInput = new TextField();
			m_nameInput.type = TextFieldType.INPUT;
			m_nameInput.defaultTextFormat = new TextFormat("_sans", 10, 0xFFFFFF, true);
			m_nameInput.filters = [makeOutlineFilter()];
			m_nameInput.text = m_savedNameText;
			m_nameInput.x = 212;
			m_nameInput.y = 7;
			m_nameInput.width = 92;
			m_nameInput.height = 17;
			m_nameInput.maxChars = 28;
			m_nameInput.addEventListener(Event.CHANGE, onCostumeNameChange);
			bar.addChild(m_nameInput);

			var btnSave:Sprite = makeButton("SAVE", 42, 20, m_theme.boxSel, 0xFFFFFF, m_theme.accent, onSaveClick);
			btnSave.x = 312;
			btnSave.y = 5;
			bar.addChild(btnSave);

			// Right-aligned buttons: COSTUMES, SHARE, SETTINGS, BACK
			var bx:Number = m_w - 8;
			var btnBack:Sprite = makeButton("BACK", 44, 20, m_theme.dark, 0xFFFFFF, m_theme.accent, onBackClick);
			bx -= 44; btnBack.x = bx; btnBack.y = 5; bar.addChild(btnBack);

			var btnSettings:Sprite = makeButton("SETTINGS", 62, 20, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void { openProfilePopup(false); });
			bx -= 66; btnSettings.x = bx; btnSettings.y = 5; bar.addChild(btnSettings);

			var btnShare:Sprite = makeButton("SHARE", 48, 20, m_theme.dark, 0xFFFFFF, m_theme.border, openSharePopup);
			bx -= 52; btnShare.x = bx; btnShare.y = 5; bar.addChild(btnShare);

			var btnCostumes:Sprite = makeButton("COSTUMES", 68, 20, m_theme.box, 0xFFFFFF, m_theme.accent, onManageCostumesClick);
			bx -= 72; btnCostumes.x = bx; btnCostumes.y = 5; bar.addChild(btnCostumes);

			m_helpBtn = makeButton("?", 20, 20, m_helpMode ? 0xD97706 : m_theme.dark, 0xFFFFFF, m_helpMode ? 0xFFFFFF : m_theme.accent, onToggleHelpMode);
			bx -= 24; m_helpBtn.x = bx; m_helpBtn.y = 5; bar.addChild(m_helpBtn);
		}

		private function buildLeftPreview():void
		{
			// Fighter Name Switcher Bar: crisp vector arrows + Series Symbol + Fighter Name
			var charBar:Sprite = new Sprite();
			charBar.x = 8;
			charBar.y = 38;
			charBar.graphics.beginFill(m_theme.box, 0.92);
			charBar.graphics.lineStyle(1.5, 0x000000, 1);
			charBar.graphics.drawRoundRect(0, 0, 358, 24, 5, 5);
			charBar.graphics.endFill();
			charBar.graphics.lineStyle(1, m_theme.accent, 0.75);
			charBar.graphics.drawRoundRect(1, 1, 356, 22, 4, 4);
			m_uiLayer.addChild(charBar);

			var btnLeft:Sprite = makeArrowButton(true, function(e:MouseEvent):void { switchToAdjacentFighter(-1); });
			btnLeft.x = 4; btnLeft.y = 3; charBar.addChild(btnLeft);

			var btnRight:Sprite = makeArrowButton(false, function(e:MouseEvent):void { switchToAdjacentFighter(1); });
			btnRight.x = 358 - 32; btnRight.y = 3; charBar.addChild(btnRight);

			// Linked-form quick-switch pill (e.g. Zelda <-> Sheik, Bowser <-> Giga Bowser)
			var linkedPartner:String = PaletteMakerUtils.isLinkedFormPair(m_statsName)
				? PaletteMakerUtils.getLinkedFormPartner(m_statsName) : "";
			if (linkedPartner && linkedPartner.length > 0 && SimplePaletteData.isSupported(linkedPartner))
			{
				var pLabel:String = linkedPartner == "gigabowser" ? "GIGA" : linkedPartner.toUpperCase();
				var linkBtn:Sprite = makeButton(pLabel, 48, 18, m_theme.boxSel, 0xFFFFFF, 0xFFCC00, function(e:MouseEvent):void
				{
					switchToFighter(linkedPartner);
				});
				linkBtn.x = 358 - 84;
				linkBtn.y = 3;
				charBar.addChild(linkBtn);
			};

			// Center: Series Symbol Logo + Fighter Name
			var titleGroup:Sprite = new Sprite();
			var nameX:Number = 0;
			try
			{
				var seriesIcon:MovieClip = PaletteMakerUtils.getSeriesIcon(m_statsName);
				if (seriesIcon)
				{
					seriesIcon.gotoAndStop(1);
					var sb:Rectangle = seriesIcon.getBounds(seriesIcon);
					var targetH:Number = 18;
					if (sb.height > 0)
					{
						var sc:Number = targetH / sb.height;
						seriesIcon.scaleX = sc;
						seriesIcon.scaleY = sc;
						seriesIcon.x = -sb.x * sc;
						seriesIcon.y = -sb.y * sc + Math.round((20 - targetH) * 0.5);
						// Apply white ColorTransform on inner icon, black outline GlowFilter on outer wrapper
						// (otherwise Flash applies ColorTransform AFTER filters and turns the black outline white!)
						seriesIcon.transform.colorTransform = new ColorTransform(0, 0, 0, 1, 255, 255, 255, 0);
						var iconWrap:Sprite = new Sprite();
						iconWrap.addChild(seriesIcon);
						iconWrap.filters = [makeOutlineFilter()];
						titleGroup.addChild(iconWrap);
						nameX = sb.width * sc + 6;
					};
				};
			}
			catch (iconErr:*)
			{
			};

			var dispFighter:String = PaletteMakerUtils.displayNameFor(m_statsName);
			if (!dispFighter || dispFighter.length == 0) dispFighter = m_statsName;
			var charTitleTf:TextField = makeText(dispFighter.toUpperCase(), 12, 0xFFFFFF, true, true);
			charTitleTf.x = nameX;
			charTitleTf.y = 2;
			titleGroup.addChild(charTitleTf);

			// Tiny crisp downward triangle caret to indicate clickable fighter dropdown
			var caret:Shape = new Shape();
			var caretX:Number = nameX + charTitleTf.width + 5;
			caret.graphics.beginFill(0xFFFFFF, 0.92);
			caret.graphics.lineStyle(1, 0x000000, 0.9);
			caret.graphics.moveTo(caretX, 8);
			caret.graphics.lineTo(caretX + 7, 8);
			caret.graphics.lineTo(caretX + 3.5, 13);
			caret.graphics.lineTo(caretX, 8);
			caret.graphics.endFill();
			titleGroup.addChild(caret);

			var centerW:Number = (linkedPartner && linkedPartner.length > 0) ? 276 : 358;
			titleGroup.x = Math.round((centerW - titleGroup.width) * 0.5);
			titleGroup.y = 2;
			titleGroup.buttonMode = true;
			titleGroup.useHandCursor = true;
			titleGroup.mouseChildren = false;
			titleGroup.graphics.beginFill(0x000000, 0.001);
			titleGroup.graphics.drawRect(-6, -1, titleGroup.width + 12, 22);
			titleGroup.graphics.endFill();
			titleGroup.addEventListener(MouseEvent.CLICK, onToggleCharDropdown);
			charBar.addChild(titleGroup);

			// PA + Unique Sprites showcase area
			m_stageArea = new Sprite();
			m_stageArea.x = 8;
			m_stageArea.y = 66;
			m_uiLayer.addChild(m_stageArea);
			var stageArea:Sprite = m_stageArea;

			m_previewBg = new Shape();
			stageArea.addChild(m_previewBg);
			redrawPreviewBg();

			// Undo / Redo buttons (top-left of preview area)
			m_undoBtn = makeHistoryIconBtn("UD", onUndoClick);
			m_undoBtn.x = 6;
			m_undoBtn.y = 4;
			stageArea.addChild(m_undoBtn);

			m_redoBtn = makeHistoryIconBtn("RD", onRedoClick);
			m_redoBtn.x = 30;
			m_redoBtn.y = 4;
			stageArea.addChild(m_redoBtn);
			refreshUndoRedoBtns();

			// TEST (Training Mode), FLASH, VIEW (Solo Pick), RESET (base costume) cleanly aligned top-right
			var testBtn:Sprite = makeButton("TEST", 42, 15, m_theme.boxSel, 0xFFFFFF, m_theme.accent, onTestTrainingClick);
			testBtn.x = 172;
			testBtn.y = 4;
			stageArea.addChild(testBtn);

			var flashBtn:Sprite = makeButton("FLASH", 44, 15, m_theme.dark, 0xFFFFFF, m_theme.accent, onFlashGroupClick);
			flashBtn.x = 218;
			flashBtn.y = 4;
			stageArea.addChild(flashBtn);

			m_viewBtn = new Sprite();
			m_viewBtn.x = 266;
			m_viewBtn.y = 4;
			m_viewBtn.buttonMode = true;
			m_viewBtn.useHandCursor = true;
			m_viewBtn.addEventListener(MouseEvent.CLICK, onToggleViewSoloMode);
			paintViewBtn();
			stageArea.addChild(m_viewBtn);

			var resetBaseBtn:Sprite = makeButton("RESET", 44, 15, m_theme.dark, 0xFFFFFF, m_theme.border, onResetCostumeBaseClick);
			resetBaseBtn.x = 310;
			resetBaseBtn.y = 4;
			stageArea.addChild(resetBaseBtn);

			m_paBitmap = new Bitmap(null, "auto", false);
			m_paBitmap.x = 12;
			m_paBitmap.y = 14;
			stageArea.addChild(m_paBitmap);

			m_paOverlayBitmap = new Bitmap(null, "auto", false);
			m_paOverlayBitmap.x = 12;
			m_paOverlayBitmap.y = 14;
			stageArea.addChild(m_paOverlayBitmap);

			m_uniqueLayer = new Sprite();
			stageArea.addChild(m_uniqueLayer);
			m_uniqueMask = new Shape();
			m_uniqueMask.graphics.beginFill(0xFFFFFF, 1);
			m_uniqueMask.graphics.drawRect(160, 22, 186, 160);
			m_uniqueMask.graphics.endFill();
			stageArea.addChild(m_uniqueMask);
			m_uniqueLayer.mask = m_uniqueMask;

			m_devLinkTip = makeText("", 10, 0xFFFFFF, true, true);
			m_devLinkTip.x = 164;
			m_devLinkTip.y = 26;
			m_devLinkTip.visible = false;
			m_devLinkTip.mouseEnabled = false;
			stageArea.addChild(m_devLinkTip);

			m_uniqueScrollTrack = new Sprite();
			m_uniqueScrollTrack.x = 348;
			m_uniqueScrollTrack.y = 24;
			m_uniqueScrollTrack.visible = false;
			m_uniqueScrollTrack.buttonMode = true;
			m_uniqueScrollTrack.useHandCursor = true;
			m_uniqueScrollTrack.graphics.beginFill(m_theme.dark, 0.85);
			m_uniqueScrollTrack.graphics.lineStyle(1, m_theme.border, 0.7);
			m_uniqueScrollTrack.graphics.drawRoundRect(0, 0, 7, 156, 3, 3);
			m_uniqueScrollTrack.graphics.endFill();
			m_uniqueScrollThumb = new Shape();
			m_uniqueScrollTrack.addChild(m_uniqueScrollThumb);
			m_uniqueScrollTrack.addEventListener(MouseEvent.MOUSE_DOWN, onUniqueScrollMouseDown);
			stageArea.addChild(m_uniqueScrollTrack);
			stageArea.graphics.beginFill(0x000000, 0.001);
			stageArea.graphics.drawRect(0, 0, 358, 183);
			stageArea.graphics.endFill();
			stageArea.addEventListener(MouseEvent.MOUSE_WHEEL, onUniqueGridWheel);

			m_exitSoloBtn = makeButton("ALL SPRITES", 68, 15, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				ev.stopPropagation();
				m_soloUniqueIdx = -1;
				m_soloColorSetIdx = -1;
				m_soloColorSet = null;
				m_viewPickMode = false;
				paintViewBtn();
				rebuildUniqueDisplayBitmaps();
				renderRecoloredSprites();
				m_scrollOffset = 0;
				syncSlidersFromSelected();
				refreshRightPanel();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (e:*) {};
			});
			m_exitSoloBtn.x = 286;
			m_exitSoloBtn.y = 166;
			m_exitSoloBtn.visible = false;
			stageArea.addChild(m_exitSoloBtn);
			m_uniqueBitmaps = [];

			// Active group member swatches + SAME + SWITCH PRIMARY strip right above the bottom slider box
			m_activeSwatchStrip = new Sprite();
			m_activeSwatchStrip.x = 8;
			m_activeSwatchStrip.y = 251;
			m_uiLayer.addChild(m_activeSwatchStrip);
		}

		private function makeArrowButton(isLeft:Boolean, onClick:Function):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.useHandCursor = true;
			drawBtnBg(btn, 28, 18, m_theme.dark, m_theme.accent, false);

			var ico:Shape = new Shape();
			ico.graphics.lineStyle(2.2, 0xFFFFFF, 1, false, "normal", "round", "round");
			if (isLeft)
			{
				ico.graphics.moveTo(16, 4);
				ico.graphics.lineTo(11, 9);
				ico.graphics.lineTo(16, 14);
			}
			else
			{
				ico.graphics.moveTo(12, 4);
				ico.graphics.lineTo(17, 9);
				ico.graphics.lineTo(12, 14);
			};
			ico.filters = [makeOutlineFilter()];
			btn.addChild(ico);

			btn.addEventListener(MouseEvent.ROLL_OVER, function(e:MouseEvent):void
			{
				drawBtnBg(btn, 28, 18, m_theme.boxHover, 0xFFFFFF, true);
			});
			btn.addEventListener(MouseEvent.ROLL_OUT, function(e:MouseEvent):void
			{
				drawBtnBg(btn, 28, 18, m_theme.dark, m_theme.accent, false);
			});
			if (onClick != null) btn.addEventListener(MouseEvent.CLICK, onClick);
			return btn;
		}

		private function redrawPreviewBg():void
		{
			var g:* = m_previewBg.graphics;
			var pw:Number = 358;
			var ph:Number = 183;
			var mode:String = SimplePaletteData.artBgMode;
			g.clear();
			if (mode == "none") return;
			if (mode == "semi")
			{
				g.beginFill(0x0A1014, 0.58);
				g.lineStyle(1, m_theme.border, 0.5);
				g.drawRoundRect(0, 0, pw, ph, 6, 6);
				g.endFill();
				return;
			};
			if (mode == "checker" || mode == "checker_light")
			{
				var cA:uint = (mode == "checker") ? 0x0E1612 : 0xD4D8DF;
				var cB:uint = (mode == "checker") ? 0x1E2D24 : 0xF2F4F8;
				g.beginFill(cA, 0.92);
				g.drawRoundRect(0, 0, pw, ph, 6, 6);
				g.endFill();
				var sz:int = 10;
				g.beginFill(cB, 0.92);
				for (var y:int = 0; y < ph; y += sz)
				{
					for (var x:int = ((y / sz) % 2 == 0 ? 0 : sz); x < pw; x += sz * 2)
					{
						g.drawRect(x, y, Math.min(sz, pw - x), Math.min(sz, ph - y));
					};
				};
				g.endFill();
				g.lineStyle(1, m_theme.border, 0.5);
				g.drawRoundRect(0, 0, pw, ph, 6, 6);
			}
			else if (mode == "dark" || mode == "light" || mode == "chroma")
			{
				var fillCol:uint = (mode == "dark") ? 0x0B0E14 : ((mode == "light") ? 0xDCE1EA : 0x00B140);
				g.beginFill(fillCol, 0.94);
				g.lineStyle(1, m_theme.border, 0.5);
				g.drawRoundRect(0, 0, pw, ph, 6, 6);
				g.endFill();
			};
		}

		private function buildRightPanel():void
		{
			var panel:Sprite = new Sprite();
			panel.x = 374;
			panel.y = 38;
			panel.graphics.beginFill(0x000000, 0.001);
			panel.graphics.drawRect(0, 0, 258, 232);
			panel.graphics.endFill();
			m_uiLayer.addChild(panel);

			m_groupListLayer = new Sprite();
			panel.addChild(m_groupListLayer);

			// Scrollbar beside 7 groups (height 198) - draggable Sprite
			m_groupScrollTrack = new Sprite();
			m_groupScrollTrack.x = 250;
			m_groupScrollTrack.y = 0;
			m_groupScrollTrack.buttonMode = true;
			m_groupScrollTrack.useHandCursor = true;
			// Slightly wider transparent hit zone for easy grabbing
			m_groupScrollTrack.graphics.beginFill(0x000000, 0.001);
			m_groupScrollTrack.graphics.drawRect(-2, 0, 12, 198);
			m_groupScrollTrack.graphics.endFill();
			m_groupScrollTrack.graphics.beginFill(0x07140A, 0.85);
			m_groupScrollTrack.graphics.lineStyle(1, 0x000000, 0.9);
			m_groupScrollTrack.graphics.drawRoundRect(1, 0, 6, 198, 3, 3);
			m_groupScrollTrack.graphics.endFill();
			m_groupScrollTrack.addEventListener(MouseEvent.MOUSE_DOWN, onGroupScrollMouseDown);
			panel.addChild(m_groupScrollTrack);

			m_groupScrollThumb = new Shape();
			m_groupScrollThumb.x = 1;
			m_groupScrollThumb.y = 0;
			m_groupScrollTrack.addChild(m_groupScrollThumb);

			// Three buttons right under the 7th group: PALETTE, NEW GROUP, MULTI
			m_paletteModeBtn = makeButton(m_paletteMode ? "GROUPS" : "PALETTE", 84, 22, m_theme.box, 0xFFFFFF, m_theme.accent, onTogglePaletteMode);
			m_paletteModeBtn.x = 0;
			m_paletteModeBtn.y = 205;
			panel.addChild(m_paletteModeBtn);

			m_newGroupBtn = makeButton("NEW GROUP", 84, 22, m_theme.dark, 0xFFFFFF, m_theme.border, onNewGroupClick);
			m_newGroupBtn.x = 88;
			m_newGroupBtn.y = 205;
			panel.addChild(m_newGroupBtn);

			m_multiGroupBtn = makeButton("MULTI", 70, 22, m_multiGroupMode ? m_theme.boxSel : m_theme.dark, 0xFFFFFF, m_multiGroupMode ? 0xFFFFFF : m_theme.border, onToggleMultiGroupMode);
			m_multiGroupBtn.x = 176;
			m_multiGroupBtn.y = 205;
			panel.addChild(m_multiGroupBtn);
			refreshMultiGroupBtn();

			panel.addEventListener(MouseEvent.MOUSE_WHEEL, onRightPanelWheel);
		}

		private function buildBottomDock():void
		{
			var dock:Sprite = new Sprite();
			dock.x = 8;
			dock.y = 276;
			dock.graphics.beginFill(m_theme.barBot, 0.94);
			dock.graphics.lineStyle(1.5, 0x000000, 1);
			dock.graphics.drawRoundRect(0, 0, 624, 78, 6, 6);
			dock.graphics.endFill();
			dock.graphics.lineStyle(1, m_theme.accent, 0.75);
			dock.graphics.drawRoundRect(1, 1, 622, 76, 5, 5);
			m_uiLayer.addChild(dock);

			// Left: RGB|HSV Pill + RESET + Eyedropper under RESET + Clickable Swatch (opens Color Wheel!)
			m_modePill = new Sprite();
			m_modePill.x = 10;
			m_modePill.y = 12;
			m_modePill.buttonMode = true;
			m_modePill.useHandCursor = true;
			m_modePill.addEventListener(MouseEvent.CLICK, onToggleSliderMode);
			dock.addChild(m_modePill);
			paintSliderModePill();

			var resetBtn:Sprite = makeButton("RESET", 48, 20, m_theme.dark, 0xFFFFFF, m_theme.border, onResetGroupClick);
			resetBtn.x = 96;
			resetBtn.y = 12;
			dock.addChild(resetBtn);

			// Eyedropper (Color Picker) tool right under RESET
			m_eyedropperBtn = new Sprite();
			m_eyedropperBtn.x = 96;
			m_eyedropperBtn.y = 40;
			m_eyedropperBtn.buttonMode = true;
			m_eyedropperBtn.useHandCursor = true;
			paintEyedropperBtn();
			m_eyedropperBtn.addEventListener(MouseEvent.CLICK, onToggleEyedropper);
			dock.addChild(m_eyedropperBtn);

			// Clickable live color swatch -> opens Color Wheel!
			m_liveSwatchBtn = new Sprite();
			m_liveSwatchBtn.x = 10;
			m_liveSwatchBtn.y = 41;
			m_liveSwatchBtn.buttonMode = true;
			m_liveSwatchBtn.useHandCursor = true;
			m_liveSwatchBtn.addEventListener(MouseEvent.CLICK, onOpenColorWheel);
			dock.addChild(m_liveSwatchBtn);

			m_liveSwatch = new Shape();
			m_liveSwatchBtn.addChild(m_liveSwatch);

			// Clickable/editable hex code input right next to the live swatch
			var hexBg:Shape = new Shape();
			hexBg.graphics.beginFill(0x061408, 0.9);
			hexBg.graphics.lineStyle(1, m_theme.border, 0.85);
			hexBg.graphics.drawRoundRect(39, 41, 53, 20, 3, 3);
			hexBg.graphics.endFill();
			dock.addChild(hexBg);

			m_liveHexTf = new TextField();
			m_liveHexTf.type = TextFieldType.INPUT;
			m_liveHexTf.defaultTextFormat = new TextFormat("_sans", 9, 0xFFFFFF, true);
			m_liveHexTf.filters = [makeOutlineFilter()];
			m_liveHexTf.text = "#EA2123";
			m_liveHexTf.maxChars = 7;
			m_liveHexTf.restrict = "#0-9A-Fa-f";
			m_liveHexTf.x = 41;
			m_liveHexTf.y = 44;
			m_liveHexTf.width = 49;
			m_liveHexTf.height = 16;
			m_liveHexTf.addEventListener(Event.CHANGE, onDockHexChange);
			m_liveHexTf.addEventListener(FocusEvent.FOCUS_OUT, onDockHexCommit);
			dock.addChild(m_liveHexTf);

			// Right: 4 Sliders
			m_sliderLabels = [];
			m_sliderTracks = [];
			m_sliderThumbs = [];
			m_sliderVals = [];
			m_sliderHitAreas = [];

			var defaultLabels:Array = ["RED", "GRN", "BLU", "ALPHA"];
			for (var i:int = 0; i < 4; i++)
			{
				var sy:Number = 9 + i * 16;

				var lbl:TextField = makeText(defaultLabels[i], 9, 0xFFFFFF, true, true);
				lbl.autoSize = TextFieldAutoSize.NONE;
				lbl.width = 36;
				lbl.height = 14;
				var fmt:TextFormat = lbl.defaultTextFormat;
				fmt.align = TextFormatAlign.RIGHT;
				lbl.defaultTextFormat = fmt;
				lbl.setTextFormat(fmt);
				lbl.x = 152;
				lbl.y = sy - 1;
				dock.addChild(lbl);
				m_sliderLabels.push(lbl);

				var track:Shape = new Shape();
				track.x = m_sliderTrackX;
				track.y = sy + 2;
				dock.addChild(track);
				m_sliderTracks.push(track);

				var thumb:Shape = new Shape();
				thumb.graphics.beginFill(0xFFFFFF, 1);
				thumb.graphics.lineStyle(1.5, 0x000000, 1);
				thumb.graphics.drawRoundRect(-4, -2, 8, 13, 2, 2);
				thumb.graphics.endFill();
				thumb.x = m_sliderTrackX;
				thumb.y = sy + 2;
				dock.addChild(thumb);
				m_sliderThumbs.push(thumb);

				var hit:Sprite = new Sprite();
				hit.graphics.beginFill(0x000000, 0.001);
				hit.graphics.drawRect(0, -3, m_sliderTrackW, 16);
				hit.graphics.endFill();
				hit.x = m_sliderTrackX;
				hit.y = sy + 2;
				hit.buttonMode = true;
				hit.useHandCursor = true;
				bindSliderHit(hit, i);
				dock.addChild(hit);
				m_sliderHitAreas.push(hit);

				var valBg:Shape = new Shape();
				valBg.graphics.beginFill(0x061408, 0.88);
				valBg.graphics.lineStyle(1, m_theme.border, 0.75);
				valBg.graphics.drawRoundRect(m_sliderTrackX + m_sliderTrackW + 10, sy - 1, 38, 14, 3, 3);
				valBg.graphics.endFill();
				dock.addChild(valBg);

				var valTf:TextField = new TextField();
				valTf.type = TextFieldType.INPUT;
				valTf.selectable = true;
				valTf.mouseEnabled = true;
				valTf.multiline = false;
				valTf.wordWrap = false;
				valTf.maxChars = 4;
				valTf.restrict = "0-9";
				var vfmt:TextFormat = new TextFormat("_sans", 9, 0xFFFFFF, true);
				vfmt.align = TextFormatAlign.RIGHT;
				valTf.defaultTextFormat = vfmt;
				valTf.setTextFormat(vfmt);
				valTf.filters = [makeOutlineFilter()];
				valTf.text = "255";
				valTf.width = 35;
				valTf.height = 14;
				valTf.x = m_sliderTrackX + m_sliderTrackW + 11;
				valTf.y = sy - 1;
				bindSliderValInput(valTf, i);
				dock.addChild(valTf);
				m_sliderVals.push(valTf);
			};
		}

		private function paintEyedropperBtn():void
		{
			if (!m_eyedropperBtn) return;
			while (m_eyedropperBtn.numChildren > 0) m_eyedropperBtn.removeChildAt(0);
			drawBtnBg(m_eyedropperBtn, 48, 22, m_eyedropperActive ? 0x7A1B1B : m_theme.dark, m_eyedropperActive ? 0xFFFFFF : m_theme.accent, m_eyedropperActive);

			if (m_eyedropperActive)
			{
				var ctf:TextField = makeText("CANCEL", 8, 0xFFFFFF, true, true);
				ctf.x = Math.round((48 - ctf.width) * 0.5);
				ctf.y = 5;
				m_eyedropperBtn.addChild(ctf);
			}
			else
			{
				var ico:Shape = new Shape();
				ico.x = 4;
				ico.y = 3;
				try
				{
					LucideIconRenderer.drawEmbeddedSvg(ico.graphics, LucideIconRenderer.PAUSE_PIPETTE, 15, 0xFFFFFF, 1);
				}
				catch (err:*)
				{
				};
				ico.filters = [makeOutlineFilter()];
				m_eyedropperBtn.addChild(ico);

				var tf:TextField = makeText("PICK", 8, 0xFFFFFF, true, true);
				tf.x = 20;
				tf.y = 5;
				m_eyedropperBtn.addChild(tf);
			};
		}

		private function bindSliderHit(hit:Sprite, idx:int):void
		{
			hit.addEventListener(MouseEvent.MOUSE_DOWN, function(e:MouseEvent):void
			{
				pushUndoSnapshot();
				m_dragSnapshotPushed = true;
				m_dragSliderIdx = idx;
				applySliderRatio(idx, hit.mouseX / m_sliderTrackW);
			});
		}

		private function makeHistoryIconBtn(toolId:String, onClick:Function):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.useHandCursor = true;
			drawBtnBg(btn, 21, 15, m_theme.dark, m_theme.border, false);
			var ico:Shape = new Shape();
			ico.x = 4;
			ico.y = 1;
			try
			{
				LucideIconRenderer.drawToolIcon(ico.graphics, toolId, 13, 0xFFFFFF);
			}
			catch (err:*)
			{
			};
			ico.filters = [makeOutlineFilter()];
			btn.addChild(ico);
			btn.addEventListener(MouseEvent.ROLL_OVER, function(e:MouseEvent):void
			{
				if (btn.alpha > 0.6) drawBtnBg(btn, 21, 15, m_theme.boxHover, 0xFFFFFF, true);
			});
			btn.addEventListener(MouseEvent.ROLL_OUT, function(e:MouseEvent):void
			{
				drawBtnBg(btn, 21, 15, m_theme.dark, m_theme.border, false);
			});
			btn.addEventListener(MouseEvent.CLICK, onClick);
			return btn;
		}

		private function syncSessionHistory():void
		{
			if (!m_statsName) return;
			s_sessionHistory[m_statsName] = {
				undo: m_undoStack.concat(),
				redo: m_redoStack.concat()
			};
		}

		private function pushUndoSnapshot():void
		{
			m_undoStack.push(buildTempDraftObject());
			if (m_undoStack.length > MAX_HISTORY)
			{
				m_undoStack.shift();
			};
			m_redoStack = [];
			syncSessionHistory();
			refreshUndoRedoBtns();
		}

		private function refreshUndoRedoBtns():void
		{
			if (m_undoBtn)
			{
				var canU:Boolean = m_undoStack.length > 0;
				m_undoBtn.alpha = canU ? 1.0 : 0.42;
				m_undoBtn.useHandCursor = canU;
			};
			if (m_redoBtn)
			{
				var canR:Boolean = m_redoStack.length > 0;
				m_redoBtn.alpha = canR ? 1.0 : 0.42;
				m_redoBtn.useHandCursor = canR;
			};
		}

		private function onUndoClick(e:MouseEvent = null):void
		{
			if (m_undoStack.length == 0) return;
			m_redoStack.push(buildTempDraftObject());
			if (m_redoStack.length > MAX_HISTORY) m_redoStack.shift();
			var snap:Object = m_undoStack.pop();
			restoreDraftObject(snap);
			if (m_nameInput) m_nameInput.text = m_savedNameText;
			syncSlidersFromSelected();
			refreshRightPanel();
			renderRecoloredSprites();
			saveCurrentAsTempDraft();
			syncSessionHistory();
			refreshUndoRedoBtns();
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function onRedoClick(e:MouseEvent = null):void
		{
			if (m_redoStack.length == 0) return;
			m_undoStack.push(buildTempDraftObject());
			if (m_undoStack.length > MAX_HISTORY) m_undoStack.shift();
			var snap:Object = m_redoStack.pop();
			restoreDraftObject(snap);
			if (m_nameInput) m_nameInput.text = m_savedNameText;
			syncSlidersFromSelected();
			refreshRightPanel();
			renderRecoloredSprites();
			saveCurrentAsTempDraft();
			syncSessionHistory();
			refreshUndoRedoBtns();
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		// =========================================================
		// LIVE SWF SPRITE LOADING, ACTIVE-MOVE SCANNING & RECOLORING
		// =========================================================

		/** Load BOTH the fighter SWF and stage SWF in a single ResourceManager.load call so callbacks never clobber each other. */
		private function loadFighterAndStageResources(playMusic:Boolean):void
		{
			var stageId:String = SimplePaletteData.getStageForCharacter(m_statsName);
			if (!stageId || stageId.length == 0) stageId = "waitingroom";
			m_stageLoadGen++;
			var gen:int = m_stageLoadGen;

			var toLoad:Array = [];
			var swfOwner:String = PaletteMakerUtils.getUniqueSpriteScanStatsName(m_statsName);
			if (!swfOwner || swfOwner.length == 0) swfOwner = m_statsName;
			var charIds:Array = PaletteMakerUtils.toCharacterResourceIds([swfOwner]);
			var hasSessionCache:Boolean = Boolean(s_paSrcCache[m_statsName] && (s_uniqueSpriteCache[m_statsName] is Array));
			var needChar:Boolean = false;
			if (!hasSessionCache)
			{
				try
				{
					var cRes:* = PaletteMakerUtils.getCharacterResource(swfOwner, true);
					if (!cRes) needChar = true;
				}
				catch (cErr:*)
				{
					needChar = true;
				};
			};
			if (needChar && charIds)
			{
				for (var ci:int = 0; ci < charIds.length; ci++) toLoad.push(charIds[ci]);
			};

			var sRes:* = null;
			try { sRes = Ssf2.ResourceManager.getResourceByID(stageId, true); } catch (sErr:*) { sRes = null; };
			var needStage:Boolean = (!sRes || !hasLoadedStageCamera(sRes));
			if (needStage) toLoad.push(stageId);

			if (toLoad.length == 0)
			{
				if (sRes)
				{
					renderStageBackgroundFromResource(stageId, sRes, true);
					if (playMusic) playStageOrSavedMusic(stageId, sRes);
				};
				captureLivePaAndScanUniques();
				return;
			};

			showScanBadge("Loading " + PaletteMakerUtils.displayNameFor(m_statsName).toUpperCase() + "...");
			try
			{
				Ssf2.ResourceManager.queueResources(toLoad);
				Ssf2.ResourceManager.load({
					"oncomplete": function(ev:* = null):void
					{
						if (m_disposed || gen != m_stageLoadGen) return;
						var loadedStage:* = null;
						try { loadedStage = Ssf2.ResourceManager.getResourceByID(stageId, true); } catch (lsErr:*) {};
						if (loadedStage)
						{
							renderStageBackgroundFromResource(stageId, loadedStage, true);
							if (playMusic) playStageOrSavedMusic(stageId, loadedStage);
						};
						captureLivePaAndScanUniques();
					},
					"flushUnused": false
				});
			}
			catch (loadErr:*)
			{
				captureLivePaAndScanUniques();
			};
		}

		private function showScanBadge(msg:String):void
		{
			hideScanBadge();
			if (!m_stageArea) return;
			m_scanBadge = new Sprite();
			var tf:TextField = makeText(msg, 9, 0xFFFFFF, true, true);
			var bw:Number = tf.width + 14;
			var bh:Number = 18;
			m_scanBadge.graphics.beginFill(m_theme.dark, 0.92);
			m_scanBadge.graphics.lineStyle(1, m_theme.accent, 0.9);
			m_scanBadge.graphics.drawRoundRect(0, 0, bw, bh, 4, 4);
			m_scanBadge.graphics.endFill();
			tf.x = 7; tf.y = 2;
			m_scanBadge.addChild(tf);
			m_scanBadge.x = 172 + Math.round((180 - bw) * 0.5);
			m_scanBadge.y = 86;
			m_stageArea.addChild(m_scanBadge);
		}

		private function hideScanBadge():void
		{
			if (m_scanBadge && m_scanBadge.parent)
			{
				m_scanBadge.parent.removeChild(m_scanBadge);
			};
			m_scanBadge = null;
		}

		private function stopLiveUniqueScan():void
		{
			if (m_scanStepFn != null && Ssf2.Main.Root)
			{
				Ssf2.Main.Root.removeEventListener(Event.ENTER_FRAME, m_scanStepFn);
			};
			m_scanStepFn = null;
			hideScanBadge();
		}

		private function captureLivePaAndScanUniques():void
		{
			try { PaletteMakerUtils.showPaletteMakerLoadingScreen(m_statsName, false); } catch (lsErr:*) {};
			if (m_disposed) return;
			loadBaseTemplate();
			applySameDefaultForSelected();
			ensureLiveColorsInGroups();

			// 1. Grab live Portrait / PA (from session cache first, otherwise from the loaded SWF)
			var cachedPa:Object = s_paSrcCache[m_statsName];
			if (cachedPa && cachedPa.paBd is BitmapData)
			{
				if (m_paOverlayBd) { m_paOverlayBd.dispose(); m_paOverlayBd = null; };
				if (m_paSrcBd) { m_paSrcBd.dispose(); m_paSrcBd = null; };
				m_paSrcBd = (cachedPa.paBd as BitmapData).clone();
				if (cachedPa.overlayBd is BitmapData) m_paOverlayBd = (cachedPa.overlayBd as BitmapData).clone();
			}
			else
			{
			var paMc:DisplayObject = null;
			if (m_statsName == "gigabowser")
			{
				try { paMc = Ssf2.ResourceManager.getLibraryMC("gbow_jab4"); } catch (eg0:*) {};
				if (!paMc) { try { paMc = Ssf2.ResourceManager.getLibraryMC("giga_bowser_classic_trophy"); } catch (eg1:*) {}; };
				if (!paMc) { try { paMc = Ssf2.ResourceManager.getLibraryMC("gigabowser_classic_trophy"); } catch (eg2:*) {}; };
				if (!paMc) { try { paMc = Ssf2.ResourceManager.getLibraryMC("giga_bowser"); } catch (eg3:*) {}; };
			};
			var paFromExpansion:Boolean = false;
			if (!paMc)
			{
				try { paMc = Ssf2.ResourceManager.getExpansionPortraitMC(m_statsName, Ssf2.ResourceManager.ALIGN_BOTTOM); } catch (e0:*) {};
				if (paMc) paFromExpansion = true;
			};
			if (!paMc)
			{
				try { paMc = Ssf2.ResourceManager.getLibraryMC(m_statsName + "_classic_trophy"); } catch (e1:*) {};
			};
			if (!paMc)
			{
				try { paMc = Ssf2.ResourceManager.getLibraryMC(m_statsName + "_charselect"); } catch (e2:*) {};
			};
			if (paMc)
			{
				if (paMc is MovieClip)
				{
					try
					{
						Ssf2.Utils.removeActionScriptDeep(paMc as MovieClip, 12);
						(paMc as MovieClip).stop();
						(paMc as MovieClip).gotoAndStop(1);
					}
					catch (mcErr:*)
					{
					};
				};
				if (m_paOverlayBd) { m_paOverlayBd.dispose(); m_paOverlayBd = null; };
				if (m_paSrcBd) { m_paSrcBd.dispose(); m_paSrcBd = null; };
				// For Lucario, prefer the raw lucario_pa BitmapData via rasterizeLiveLibrarySymbol so the translucent aura flame never contaminates paw pixels!
				if (m_statsName == "lucario")
				{
					m_paSrcBd = rasterizeLiveLibrarySymbol("lucario_pa", 1);
				};
				if (!m_paSrcBd && m_statsName == "lucario" && paMc is DisplayObjectContainer)
				{
					var cont:DisplayObjectContainer = paMc as DisplayObjectContainer;
					var overlayChildren:Array = [];
					for (var ci:int = 0; ci < cont.numChildren; ci++)
					{
						var chObj:DisplayObject = cont.getChildAt(ci);
						var chName:String = chObj ? String(chObj.name || "").toLowerCase() : "";
						if (chObj && (chObj.alpha < 0.99 || (chObj.blendMode && chObj.blendMode != "normal") || chName.indexOf("aura") >= 0 || chName.indexOf("effect") >= 0 || chName.indexOf("glow") >= 0))
						{
							overlayChildren.push(chObj);
						};
					};
					if (overlayChildren.length > 0 && overlayChildren.length < cont.numChildren)
					{
						for (var oi:int = 0; oi < overlayChildren.length; oi++) (overlayChildren[oi] as DisplayObject).visible = false;
						m_paSrcBd = rasterizeDisplayObjectTight(paMc);
						var baseBnd:Rectangle = paMc.getBounds(paMc);
						for (var oi2:int = 0; oi2 < cont.numChildren; oi2++)
						{
							var co2:DisplayObject = cont.getChildAt(oi2);
							co2.visible = (overlayChildren.indexOf(co2) >= 0);
						};
						if (m_paSrcBd && baseBnd.width > 0 && baseBnd.height > 0)
						{
							m_paOverlayBd = new BitmapData(m_paSrcBd.width, m_paSrcBd.height, true, 0x00000000);
							var om:Matrix = new Matrix();
							om.translate(-Math.floor(baseBnd.x), -Math.floor(baseBnd.y));
							m_paOverlayBd.draw(paMc, om, null, null, null, false);
						};
						for (var oi3:int = 0; oi3 < cont.numChildren; oi3++) cont.getChildAt(oi3).visible = true;
					}
					else
					{
						m_paSrcBd = rasterizeDisplayObjectTight(paMc);
					};
				}
				else if (!m_paSrcBd)
				{
					// For expansion portraits (wrapped charselect.png Bitmap scaled to CSS box), extract the unscaled BitmapData directly so fractional scaling never corrupts palette RGBs!
					if (paFromExpansion)
					{
						var rawExpBd:BitmapData = extractSingleBitmapData(paMc);
						if (rawExpBd)
						{
							m_paSrcBd = ColorSheetIO.cropOpaque(rawExpBd);
							if (m_paSrcBd === rawExpBd) m_paSrcBd = rawExpBd.clone();
						};
					};
					if (!m_paSrcBd)
					{
						m_paSrcBd = rasterizeDisplayObjectTight(paMc);
					};
				};
			};
			if (m_paSrcBd)
			{
				s_paSrcCache[m_statsName] = {
					paBd: m_paSrcBd.clone(),
					overlayBd: (m_paOverlayBd ? m_paOverlayBd.clone() : null)
				};
			};
			};

			if (m_paSrcBd)
			{
				mountLivePaBitmap();
			};

			// 2. Session cache first (0ms instant on every revisit for both vanilla & expansion fighters!)
			if (s_uniqueSpriteCache[m_statsName] is Array)
			{
				hideScanBadge();
				applyCachedUniqueSprites(s_uniqueSpriteCache[m_statsName] as Array);
				return;
			};

			// 3. Curated live-SWF sprite manifest (0ms instant, 100% live from SWF, zero scanning!)
			var curatedSpecs:Array = SimplePaletteData.getCuratedSpritesForCharacter(m_statsName);
			if (curatedSpecs && curatedSpecs.length > 0)
			{
				hideScanBadge();
				loadCuratedLiveSprites(curatedSpecs);
				return;
			};

			// 4. Async fallback: render PA immediately while direct Character-MC scan runs
			if (m_paSrcBd)
			{
				composeLiveSheetFromBitmaps();
				renderRecoloredSprites();
			};
			startDirectCharacterMcScan();
		}

		/** Instantiate curated { id, frame, hidden, always } sprites directly from the live loaded SWF in 0ms, skipping PA-only duplicates. */
		private function loadCuratedLiveSprites(specs:Array):void
		{
			for (var k:int = 0; k < m_liveUniqueRaw.length; k++)
			{
				if (m_liveUniqueRaw[k] && m_liveUniqueRaw[k].srcBd) m_liveUniqueRaw[k].srcBd.dispose();
			};
			m_liveUniqueRaw = [];

			// Build PA color set + palette set so we only keep sprites that actually introduce non-PA colors (unless marked always:true)
			var palSet:Dictionary = new Dictionary();
			for (var pi:int = 0; pi < m_allPaletteColors.length; pi++)
			{
				palSet[uint(m_allPaletteColors[pi]) & 0x00FFFFFF] = true;
			};
			var paColors:Dictionary = new Dictionary();
			if (m_paSrcBd)
			{
				var paVec:Vector.<uint> = m_paSrcBd.getVector(m_paSrcBd.rect);
				for (var pv:int = 0; pv < paVec.length; pv++)
				{
					var px:uint = paVec[pv];
					if ((px >>> 24) > 0) paColors[px & 0x00FFFFFF] = true;
				};
			};

			for (var i:int = 0; i < specs.length; i++)
			{
				var sp:Object = specs[i];
				if (!sp || !sp.id) continue;
				var lid:String = String(sp.id);
				var frm:int = sp.hasOwnProperty("frame") ? Math.max(1, int(sp.frame)) : 1;
				var bd:BitmapData = null;
				if (lid == "__STOCK__")
				{
					try
					{
						var stkMc:MovieClip = PaletteMakerUtils.getStockIcon(m_statsName, false);
						if (stkMc)
						{
							try { Ssf2.Utils.removeActionScriptDeep(stkMc, 6); stkMc.stop(); stkMc.gotoAndStop(1); } catch (stkErr:*) {};
							var rawStkBd:BitmapData = extractSingleBitmapData(stkMc);
							if (rawStkBd)
							{
								bd = ColorSheetIO.cropOpaque(rawStkBd);
								if (bd === rawStkBd) bd = rawStkBd.clone();
							}
							else
							{
								bd = rasterizeDisplayObjectTight(stkMc);
							};
						};
					}
					catch (stkE:*)
					{
						bd = null;
					};
				}
				else
				{
					bd = rasterizeLiveLibrarySymbol(lid, frm);
				};
				if (!bd || bd.width < 2 || bd.height < 2)
				{
					if (bd) bd.dispose();
					continue;
				};
				if (sp.always != true && m_paSrcBd)
				{
					var hasNonPa:Boolean = false;
					var sv:Vector.<uint> = bd.getVector(bd.rect);
					for (var si:int = 0; si < sv.length; si++)
					{
						var c:uint = sv[si];
						if ((c >>> 24) == 0) continue;
						var rgb:uint = c & 0x00FFFFFF;
						if (palSet[rgb] && !paColors[rgb])
						{
							hasNonPa = true;
							break;
						};
					};
					if (!hasNonPa)
					{
						bd.dispose();
						continue;
					};
				};
				m_liveUniqueRaw.push({
					srcBd: bd,
					hidden: (sp.hidden == true),
					extra: (sp.extra == true),
					big: (sp.big == true),
					wide: (sp.wide == true),
					label: lid
				});
			};

			if (m_liveUniqueRaw.length > 0)
			{
				var curatedCache:Array = [];
				for (var ck:int = 0; ck < m_liveUniqueRaw.length; ck++)
				{
					var ce:Object = m_liveUniqueRaw[ck];
					if (ce && ce.srcBd is BitmapData)
					{
						curatedCache.push({
							bd: (ce.srcBd as BitmapData).clone(),
							hidden: Boolean(ce.hidden),
							extra: Boolean(ce.extra),
							big: Boolean(ce.big),
							wide: Boolean(ce.wide),
							label: String(ce.label || "")
						});
					};
				};
				if (curatedCache.length > 0) s_uniqueSpriteCache[m_statsName] = curatedCache;
			};
			composeLiveSheetFromBitmaps();
			rebuildUniqueDisplayBitmaps();
			renderRecoloredSprites();
			Ssf2.gameLog("[SimplePaletteView] curated live sprites stats=" + m_statsName
				+ " specs=" + specs.length + " loaded=" + m_liveUniqueRaw.length + " shown=" + m_uniqueBitmaps.length);
		}

		/** Load either a BitmapData export or a MovieClip/DisplayObject export directly from ResourceManager. */
		private function rasterizeLiveLibrarySymbol(lid:String, frame:int = 1):BitmapData
		{
			try
			{
				var cls:Class = Ssf2.ResourceManager.getLibraryClass(lid);
				if (cls)
				{
					var inst:* = new cls();
					if (inst is BitmapData)
					{
						var tightBd:BitmapData = ColorSheetIO.cropOpaque(inst as BitmapData);
						if (tightBd != inst) (inst as BitmapData).dispose();
						return tightBd;
					};
					if (inst is DisplayObject)
					{
						if (inst is MovieClip)
						{
							try
							{
								Ssf2.Utils.removeActionScriptDeep(inst as MovieClip, 12);
								(inst as MovieClip).stop();
								(inst as MovieClip).gotoAndStop(Math.min(frame, Math.max(1, (inst as MovieClip).totalFrames)));
							}
							catch (mErr:*)
							{
							};
						};
						return rasterizeDisplayObjectTight(inst as DisplayObject);
					};
				};
			}
			catch (clsErr:*)
			{
			};
			try
			{
				var mc:MovieClip = Ssf2.ResourceManager.getLibraryMC(lid) as MovieClip;
				if (mc)
				{
					try
					{
						Ssf2.Utils.removeActionScriptDeep(mc, 12);
						mc.stop();
						mc.gotoAndStop(Math.min(frame, Math.max(1, mc.totalFrames)));
					}
					catch (mErr2:*)
					{
					};
					var rawMcBd:BitmapData = extractSingleBitmapData(mc);
					if (rawMcBd)
					{
						var tightMcBd:BitmapData = ColorSheetIO.cropOpaque(rawMcBd);
						return (tightMcBd === rawMcBd) ? rawMcBd.clone() : tightMcBd;
					};
					return rasterizeDisplayObjectTight(mc);
				};
			}
			catch (mcErr:*)
			{
			};
			return null;
		}

		private function applyCachedUniqueSprites(cached:Array):void
		{
			for (var k:int = 0; k < m_liveUniqueRaw.length; k++)
			{
				if (m_liveUniqueRaw[k] && m_liveUniqueRaw[k].srcBd) m_liveUniqueRaw[k].srcBd.dispose();
			};
			m_liveUniqueRaw = [];
			for (var i:int = 0; i < cached.length; i++)
			{
				var item:Object = cached[i];
				if (item && item.bd is BitmapData)
				{
					m_liveUniqueRaw.push({
						srcBd: (item.bd as BitmapData).clone(),
						hidden: Boolean(item.hidden),
						extra: Boolean(item.extra),
						big: Boolean(item.big),
						wide: Boolean(item.wide),
						label: String(item.label || ("SPRITE " + (i + 1)))
					});
				};
			};
			composeLiveSheetFromBitmaps();
			rebuildUniqueDisplayBitmaps();
			renderRecoloredSprites();
		}

		private function startDirectCharacterMcScan():void
		{
			stopLiveUniqueScan();

			// Build target palette set (24-bit RGB) and PA color set (already visible on PA)
			var hasPalFilter:Boolean = (m_allPaletteColors.length > 0);
			var palSet:Dictionary = new Dictionary();
			for (var pi:int = 0; pi < m_allPaletteColors.length; pi++)
			{
				palSet[uint(m_allPaletteColors[pi]) & 0x00FFFFFF] = true;
			};
			var paColors:Dictionary = new Dictionary();
			if (m_paSrcBd)
			{
				var paVec:Vector.<uint> = m_paSrcBd.getVector(m_paSrcBd.rect);
				for (var pv:int = 0; pv < paVec.length; pv++)
				{
					var px:uint = paVec[pv];
					if ((px >>> 24) > 0) paColors[px & 0x00FFFFFF] = true;
				};
			};

			// Resolve the fighter's main character MovieClip (e.g. charStats.LinkageID == "Mario") + stock icon + projectiles
			var rootMcs:Array = [];
			var seenLink:Object = {};
			var tryAddMc:Function = function(lid:String):void
			{
				if (!lid || lid.length == 0 || seenLink[lid]) return;
				seenLink[lid] = true;
				try
				{
					var mc:MovieClip = Ssf2.ResourceManager.getLibraryMC(lid) as MovieClip;
					if (mc)
					{
						try { Ssf2.Utils.removeActionScriptDeep(mc, 12); mc.stop(); } catch (sErr:*) {};
						rootMcs.push({ mc: mc, lid: lid, frame: 1, total: Math.max(1, mc.totalFrames) });
					};
				}
				catch (e:*)
				{
				};
			};

			try
			{
				var charStats:* = Ssf2.Stats.getStats(m_statsName);
				if (charStats)
				{
					if (charStats.LinkageID) tryAddMc(String(charStats.LinkageID));
					var extraIds:Array = LinkedFormPaint.safeLinkageIds(charStats);
					if (extraIds)
					{
						for (var ei:int = 0; ei < extraIds.length; ei++) tryAddMc(String(extraIds[ei]));
					};
					// Active projectiles & spawned props (Peach's Turnip, Waluigi's Piranha Plant, Mario's Pipe/Luma, Yoshi's Egg, DK's Barrel, etc.)
					if (charStats.Attacks && charStats.Attacks.ProjectilesArray)
					{
						for (var pk:* in charStats.Attacks.ProjectilesArray)
						{
							var proj:* = charStats.Attacks.ProjectilesArray[pk];
							if (proj is String)
							{
								tryAddMc(String(proj));
							}
							else if (proj)
							{
								if (proj.LinkageID) tryAddMc(String(proj.LinkageID));
								if (proj.linkage_id) tryAddMc(String(proj.linkage_id));
								if (proj.linkage) tryAddMc(String(proj.linkage));
							};
							if (pk is String) tryAddMc(String(pk));
						};
					};
					if (charStats.Projectiles is Array)
					{
						for (var pr:int = 0; pr < charStats.Projectiles.length; pr++)
						{
							var po:* = charStats.Projectiles[pr];
							if (po && po.LinkageID) tryAddMc(String(po.LinkageID));
						};
					};
				};
			}
			catch (stErr:*)
			{
			};
			tryAddMc(m_statsName);
			tryAddMc(capitalize(m_statsName));
			tryAddMc(m_statsName + "_stock");
			if (m_statsName == "donkeykong") tryAddMc("DonkeyKong");
			if (m_statsName == "captainfalcon") tryAddMc("CaptainFalcon");
			if (m_statsName == "metaknight") tryAddMc("MetaKnight");
			if (m_statsName == "bandanadee") tryAddMc("BandanaDee");
			if (m_statsName == "gameandwatch") tryAddMc("GameAndWatch");
			if (m_statsName == "chibirobo") tryAddMc("ChibiRobo");
			if (m_statsName == "blackmage") tryAddMc("BlackMage");

			// Track which non-PA palette colors still need to be found (enables fast early-exit in Phase 2!)
			var neededColors:Dictionary = new Dictionary();
			var neededCount:int = 0;
			for (pi = 0; pi < m_allPaletteColors.length; pi++)
			{
				var prgb:uint = uint(m_allPaletteColors[pi]) & 0x00FFFFFF;
				if (!paColors[prgb] && !neededColors[prgb])
				{
					neededColors[prgb] = true;
					neededCount++;
				};
			};
			var foundInScan:Dictionary = new Dictionary();
			var foundCount:int = 0;

			// Phase 2 queue: remaining resObj.movieclips (ONLY scanned if Phase 1 still left uncovered palette colors!)
			var phase2Linkages:Array = [];
			try
			{
				var cRes:* = PaletteMakerUtils.getCharacterResource(m_statsName, true);
				var resObj:Object = cRes ? (cRes.getProp("resources") as Object) : null;
				if (resObj && resObj.movieclips is Array)
				{
					var mcs:Array = resObj.movieclips as Array;
					for (var mi:int = 0; mi < mcs.length; mi++)
					{
						var ml:String = String(mcs[mi]);
						if (seenLink[ml]) continue;
						var low:String = ml.toLowerCase();
						if (low.indexOf("charselect") >= 0 || low.indexOf("classic_trophy") >= 0
							|| low.indexOf("portrait") >= 0 || low.indexOf("hud") >= 0)
						{
							continue;
						};
						phase2Linkages.push(ml);
					};
				};
			}
			catch (rErr:*)
			{
			};

			if (rootMcs.length == 0 && phase2Linkages.length == 0)
			{
				hideScanBadge();
				Ssf2.gameLog("[SimplePaletteView] direct mc scan: 0 rootMcs for " + m_statsName);
				return;
			};

			showScanBadge("Scanning active sprites...");
			var seenBds:Dictionary = new Dictionary(true);
			var candidates:Array = [];
			var rootIdx:int = 0;
			var p2Idx:int = 0;

			var inspectContainerBitmaps:Function = function(cont:DisplayObjectContainer, tag:String):void
			{
				var bmps:Array = [];
				try { PaletteColorAnalysis.collectBitmaps(cont, bmps, 8); } catch (bErr:*) { return; };
				for (var bi:int = 0; bi < bmps.length; bi++)
				{
					var bmp:Bitmap = bmps[bi] as Bitmap;
					if (!bmp || !bmp.bitmapData || seenBds[bmp.bitmapData]) continue;
					seenBds[bmp.bitmapData] = true;
					var bd:BitmapData = bmp.bitmapData;
					if (bd.width < 2 || bd.height < 2 || bd.width > 420 || bd.height > 420) continue;
					var vec:Vector.<uint> = bd.getVector(bd.rect);
					var nonPa:Array = [];
					var nonPaSeen:Dictionary = new Dictionary();
					for (var vi:int = 0; vi < vec.length; vi++)
					{
						var p:uint = vec[vi];
						if ((p >>> 24) == 0) continue;
						var rgb:uint = p & 0x00FFFFFF;
						if (hasPalFilter)
						{
							if (palSet[rgb] && !paColors[rgb] && !nonPaSeen[rgb])
							{
								nonPaSeen[rgb] = true;
								nonPa.push(rgb);
								if (neededColors[rgb] && !foundInScan[rgb])
								{
									foundInScan[rgb] = true;
									foundCount++;
								};
							};
						}
						else
						{
							if (!nonPaSeen[rgb])
							{
								nonPaSeen[rgb] = true;
								nonPa.push(rgb);
								if (nonPa.length > 96) break;
							};
						};
					};
					if (nonPa.length > 0 && (hasPalFilter || nonPa.length <= 96))
					{
						candidates.push({
							bd: bd,
							nonPa: nonPa,
							label: tag,
							area: bd.width * bd.height
						});
					};
				};
			};

			if (!Ssf2.Main.Root) return;
			m_scanStepFn = function(e:Event):void
			{
				if (m_disposed)
				{
					stopLiveUniqueScan();
					return;
				};
				var t0:int = getTimer();
				// Phase 1: main character MC + ProjectilesArray + stock icon
				while (rootIdx < rootMcs.length && (getTimer() - t0) < 25)
				{
					var rm:Object = rootMcs[rootIdx];
					var mc:MovieClip = rm.mc as MovieClip;
					while (rm.frame <= rm.total && (getTimer() - t0) < 25)
					{
						try { mc.gotoAndStop(rm.frame); } catch (gErr:*) {};
						inspectContainerBitmaps(mc, rm.lid);
						for (var ci:int = 0; ci < mc.numChildren; ci++)
						{
							var ch:MovieClip = mc.getChildAt(ci) as MovieClip;
							if (ch && ch.totalFrames > 1)
							{
								var maxSub:int = Math.min(ch.totalFrames, 100);
								for (var sf:int = 1; sf <= maxSub; sf++)
								{
									try { ch.gotoAndStop(sf); } catch (sgErr:*) {};
									inspectContainerBitmaps(ch, rm.lid);
								};
							};
						};
						rm.frame++;
					};
					if (rm.frame > rm.total) rootIdx++;
				};

				// Phase 2: only if uncovered palette colors still remain, check remaining manifest movieclips (with instant early-exit!)
				if (rootIdx >= rootMcs.length && foundCount < neededCount)
				{
					while (p2Idx < phase2Linkages.length && foundCount < neededCount && (getTimer() - t0) < 25)
					{
						var lid2:String = String(phase2Linkages[p2Idx]);
						p2Idx++;
						try
						{
							var mc2:MovieClip = Ssf2.ResourceManager.getLibraryMC(lid2) as MovieClip;
							if (mc2)
							{
								try { Ssf2.Utils.removeActionScriptDeep(mc2, 10); mc2.stop(); } catch (s2Err:*) {};
								var tf2:int = Math.min(Math.max(1, mc2.totalFrames), 12);
								for (var f2:int = 1; f2 <= tf2; f2++)
								{
									try { mc2.gotoAndStop(f2); } catch (g2Err:*) {};
									inspectContainerBitmaps(mc2, lid2);
								};
							};
						}
						catch (e2:*)
						{
						};
					};
				};

				if (rootIdx >= rootMcs.length && (foundCount >= neededCount || p2Idx >= phase2Linkages.length))
				{
					stopLiveUniqueScan();
					finishDirectCharacterMcScan(candidates);
				};
			};
			Ssf2.Main.Root.addEventListener(Event.ENTER_FRAME, m_scanStepFn, false, 0, true);
		}

		private function finishDirectCharacterMcScan(candidates:Array):void
		{
			if (m_disposed) return;
			// Greedy set cover: pick minimal sprites covering all non-PA palette colors
			var covered:Dictionary = new Dictionary();
			var selected:Array = [];
			var maxSprites:int = 24;
			while (selected.length < maxSprites)
			{
				var bestIdx:int = -1;
				var bestGain:int = 0;
				var bestArea:int = 99999999;
				for (var i:int = 0; i < candidates.length; i++)
				{
					var cand:Object = candidates[i];
					if (cand.used) continue;
					var gain:int = 0;
					var arr:Array = cand.nonPa as Array;
					for (var j:int = 0; j < arr.length; j++)
					{
						if (!covered[uint(arr[j])]) gain++;
					};
					if (gain > bestGain || (gain == bestGain && gain > 0 && int(cand.area) < bestArea))
					{
						bestGain = gain;
						bestIdx = i;
						bestArea = int(cand.area);
					};
				};
				if (bestIdx < 0 || bestGain <= 0) break;
				var pick:Object = candidates[bestIdx];
				pick.used = true;
				var pArr:Array = pick.nonPa as Array;
				for (j = 0; j < pArr.length; j++) covered[uint(pArr[j])] = true;

				var tight:BitmapData = ColorSheetIO.cropOpaque(pick.bd as BitmapData);
				if (tight && tight.width >= 2 && tight.height >= 2)
				{
					selected.push({
						bd: tight,
						label: String(pick.label),
						hidden: (tight.height <= 9 || tight.width <= 9)
					});
				};
			};

			// Cache permanently for this session so revisiting this character is 0ms instant!
			var cacheCopy:Array = [];
			for (i = 0; i < selected.length; i++)
			{
				cacheCopy.push({
					bd: (selected[i].bd as BitmapData).clone(),
					label: selected[i].label,
					hidden: selected[i].hidden
				});
			};
			s_uniqueSpriteCache[m_statsName] = cacheCopy;
			if (SimplePaletteData.isExpansionCharacter(m_statsName) && selected.length > 0)
			{
				var persistedSpecs:Array = [];
				var seenPersisted:Object = {};
				for (var psi:int = 0; psi < selected.length; psi++)
				{
					var pLid:String = String(selected[psi].label || "");
					if (!pLid || seenPersisted[pLid]) continue;
					seenPersisted[pLid] = true;
					persistedSpecs.push({ id: pLid, always: true, hidden: Boolean(selected[psi].hidden) });
				};
				if (persistedSpecs.length > 0)
				{
					SimplePaletteData.saveExpansionScannedSprites(m_statsName, persistedSpecs);
				};
			};

			applyCachedUniqueSprites(cacheCopy);
			ensureLiveColorsInGroups();
			Ssf2.gameLog("[SimplePaletteView] direct mc scan stats=" + m_statsName
				+ " cands=" + candidates.length
				+ " selected=" + selected.length
				+ " shown=" + m_uniqueBitmaps.length);
		}

		private function extractSingleBitmapData(node:DisplayObject, depth:int = 4):BitmapData
		{
			if (!node || depth < 0) return null;
			if (node is Bitmap)
			{
				var bd:BitmapData = (node as Bitmap).bitmapData;
				return (bd && bd.width > 1 && bd.height > 1) ? bd : null;
			};
			var doc:DisplayObjectContainer = node as DisplayObjectContainer;
			if (!doc || doc.numChildren != 1) return null;
			return extractSingleBitmapData(doc.getChildAt(0), depth - 1);
		}

		private function rasterizeDisplayObjectTight(obj:DisplayObject):BitmapData
		{
			if (!obj) return null;
			try
			{
				var bounds:Rectangle = obj.getBounds(obj);
				if (!bounds || bounds.width < 1 || bounds.height < 1) return null;
				// Snap to whole pixels so odd-sized art (e.g. Ganondorf PA) is not resampled by a half-pixel shift.
				var bx0:int = Math.floor(bounds.x);
				var by0:int = Math.floor(bounds.y);
				var bw:int = Math.min(512, Math.max(1, Math.ceil(bounds.right) - bx0));
				var bh:int = Math.min(512, Math.max(1, Math.ceil(bounds.bottom) - by0));
				var raw:BitmapData = new BitmapData(bw, bh, true, 0x00000000);
				var mat:Matrix = new Matrix();
				mat.translate(-bx0, -by0);
				raw.draw(obj, mat, null, null, null, false);
				var tight:BitmapData = ColorSheetIO.cropOpaque(raw);
				if (tight != raw) raw.dispose();
				return tight;
			}
			catch (err:*)
			{
			};
			return null;
		}

		private function mountLivePaBitmap():void
		{
			if (!m_paSrcBd || !m_paBitmap) return;
			if (m_paBd) m_paBd.dispose();
			m_paBd = new BitmapData(m_paSrcBd.width, m_paSrcBd.height, true, 0x00000000);
			m_paBitmap.bitmapData = m_paBd;
			m_paBitmap.smoothing = false;
			var paScale:Number = Math.min(144.0 / m_paSrcBd.width, 162.0 / m_paSrcBd.height);
			if (paScale > 2.0) paScale = 2.0;
			m_paBitmap.scaleX = paScale;
			m_paBitmap.scaleY = paScale;
			m_paBitmap.x = 10 + Math.round((150 - m_paSrcBd.width * paScale) * 0.5);
			m_paBitmap.y = 18 + Math.round((164 - m_paSrcBd.height * paScale) * 0.5);
			if (m_paOverlayBitmap)
			{
				m_paOverlayBitmap.bitmapData = m_paOverlayBd;
				m_paOverlayBitmap.smoothing = false;
				m_paOverlayBitmap.scaleX = paScale;
				m_paOverlayBitmap.scaleY = paScale;
				m_paOverlayBitmap.x = m_paBitmap.x;
				m_paOverlayBitmap.y = m_paBitmap.y;
				m_paOverlayBitmap.visible = (m_paOverlayBd != null);
			};
		}

		private function finalizeLiveUniqueSprites(cover:Array):void
		{
			if (m_disposed) return;
			for (var k:int = 0; k < m_liveUniqueRaw.length; k++)
			{
				if (m_liveUniqueRaw[k] && m_liveUniqueRaw[k].srcBd) m_liveUniqueRaw[k].srcBd.dispose();
			};
			m_liveUniqueRaw = [];

			if (cover && cover.length > 0)
			{
				for (var i:int = 0; i < cover.length; i++)
				{
					var cand:Object = cover[i];
					if (!cand) continue;
					var bd:BitmapData = null;
					if (cand.bitmapData is BitmapData)
					{
						bd = ColorSheetIO.cropOpaque(cand.bitmapData as BitmapData);
					}
					else if (cand.linkage)
					{
						try
						{
							var mc:MovieClip = Ssf2.ResourceManager.getLibraryMC(String(cand.linkage));
							if (mc)
							{
								try { Ssf2.Utils.removeActionScriptDeep(mc, 12); mc.stop(); mc.gotoAndStop(1); } catch (mErr:*) {};
								bd = rasterizeDisplayObjectTight(mc);
							};
						}
						catch (lErr:*)
						{
						};
					};
					if (!bd || bd.width < 2 || bd.height < 2)
					{
						if (bd) bd.dispose();
						continue;
					};
					var isHidden:Boolean = (bd.height <= 9 || bd.width <= 9);
					m_liveUniqueRaw.push({
						srcBd: bd,
						hidden: isHidden,
						label: cand.linkage ? String(cand.linkage) : ("SPRITE " + (i + 1))
					});
				};
			};

			if (m_liveUniqueRaw.length > 0)
			{
				var curatedCache:Array = [];
				for (var ck:int = 0; ck < m_liveUniqueRaw.length; ck++)
				{
					var ce:Object = m_liveUniqueRaw[ck];
					if (ce && ce.srcBd is BitmapData)
					{
						curatedCache.push({
							bd: (ce.srcBd as BitmapData).clone(),
							hidden: Boolean(ce.hidden),
							extra: Boolean(ce.extra),
							big: Boolean(ce.big),
							wide: Boolean(ce.wide),
							label: String(ce.label || "")
						});
					};
				};
				if (curatedCache.length > 0) s_uniqueSpriteCache[m_statsName] = curatedCache;
			};
			composeLiveSheetFromBitmaps();
			rebuildUniqueDisplayBitmaps();
			renderRecoloredSprites();
			Ssf2.gameLog("[SimplePaletteView] unique sprites ready stats=" + m_statsName
				+ " cover=" + (cover ? cover.length : 0)
				+ " raw=" + m_liveUniqueRaw.length
				+ " shown=" + m_uniqueBitmaps.length);
		}

		/** Pack live PA + visible unique sprites + bottom palette strip into m_srcSheet & m_outSheet. */
		private function composeLiveSheetFromBitmaps():void
		{
			if (!m_paSrcBd) return;
			var visibleRaw:Array = [];
			for (var i:int = 0; i < m_liveUniqueRaw.length; i++)
			{
				if (m_liveUniqueRaw[i].extra == true && SimplePaletteData.hideExtraSprites) continue;
				if (!m_liveUniqueRaw[i].hidden || SimplePaletteData.showHiddenColorSprites)
				{
					visibleRaw.push(m_liveUniqueRaw[i]);
				};
			};

			var gap:int = 4;
			var paW:int = m_paSrcBd.width;
			var paH:int = m_paSrcBd.height;
			var curX:int = paW + gap;
			var curY:int = 0;
			var rowH:int = 0;
			var maxW:int = Math.max(paW, m_allPaletteColors.length);
			var maxRowRight:int = paW + gap + 260;

			m_paCrop = { x: 0, y: 0, w: paW, h: paH };
			var uCrops:Array = [];
			for (i = 0; i < visibleRaw.length; i++)
			{
				var ub:BitmapData = visibleRaw[i].srcBd as BitmapData;
				if (curX > paW + gap && curX + ub.width > maxRowRight)
				{
					curX = paW + gap;
					curY += rowH + gap;
					rowH = 0;
				};
				uCrops.push({ x: curX, y: curY, w: ub.width, h: ub.height, srcBd: ub, label: visibleRaw[i].label, extra: (visibleRaw[i].extra == true) });
				curX += ub.width + gap;
				if (ub.height > rowH) rowH = ub.height;
				if (curX > maxW) maxW = curX;
			};

			var artH:int = Math.max(paH, curY + rowH);
			var sheetW:int = Math.max(1, Math.max(maxW, m_allPaletteColors.length));
			var sheetH:int = Math.max(2, artH + 1);

			if (m_srcSheet) m_srcSheet.dispose();
			if (m_outSheet) m_outSheet.dispose();
			m_srcSheet = new BitmapData(sheetW, sheetH, true, 0x00000000);
			m_srcSheet.copyPixels(m_paSrcBd, m_paSrcBd.rect, new Point(0, 0));
			for (i = 0; i < uCrops.length; i++)
			{
				var uc:Object = uCrops[i];
				m_srcSheet.copyPixels(uc.srcBd as BitmapData, (uc.srcBd as BitmapData).rect, new Point(uc.x, uc.y));
			};
			// Write canonical base palette colors on the bottom row (ColorSheetIO standard)
			for (i = 0; i < m_allPaletteColors.length; i++)
			{
				m_srcSheet.setPixel32(i, artH, 0xFF000000 | (uint(m_allPaletteColors[i]) & 0x00FFFFFF));
			};

			m_outSheet = new BitmapData(sheetW, sheetH, true, 0x00000000);
			m_srcPixels = m_srcSheet.getVector(m_srcSheet.rect);
			ensureSheetPixelsGrouped();

			// Store crop metadata for rebuildUniqueDisplayBitmaps
			for (i = 0; i < m_uniqueBitmaps.length; i++)
			{
				if (m_uniqueBitmaps[i].bd) m_uniqueBitmaps[i].bd.dispose();
			};
			m_uniqueBitmaps = [];
			for (i = 0; i < uCrops.length; i++)
			{
				m_uniqueBitmaps.push({ bmp: null, bd: null, crop: uCrops[i] });
			};
		}

		private function isSelectedGroupFx():Boolean
		{
			return !m_paletteMode
				&& m_selectedIdx >= 0
				&& m_selectedIdx < m_groups.length
				&& m_groups[m_selectedIdx] != null
				&& m_groups[m_selectedIdx].isFxGroup == true;
		}

		private function getOrRasterizeFxPreview(lid:String):BitmapData
		{
			if (!lid) return null;
			var key:String = lid.toLowerCase();
			if (m_fxPreviewCache.hasOwnProperty(key))
			{
				return (m_fxPreviewCache[key] is BitmapData) ? (m_fxPreviewCache[key] as BitmapData) : null;
			};
			var bd:BitmapData = null;
			try
			{
				var mc:MovieClip = Ssf2.ResourceManager.getLibraryMC(lid) as MovieClip;
				if (mc)
				{
					var tf:int = Math.max(1, mc.totalFrames);
					var tryFrames:Array = [Math.max(1, Math.round(tf * 0.4)), 1, Math.min(tf, 2), Math.min(tf, 4), Math.max(1, Math.round(tf * 0.7))];
					for (var ti:int = 0; ti < tryFrames.length; ti++)
					{
						var cand:BitmapData = rasterizeLiveLibrarySymbol(lid, int(tryFrames[ti]));
						if (cand && cand.width >= 3 && cand.height >= 3)
						{
							bd = cand;
							break;
						};
						if (cand) cand.dispose();
					};
				}
				else
				{
					var direct:BitmapData = rasterizeLiveLibrarySymbol(lid, 1);
					if (direct && direct.width >= 3 && direct.height >= 3)
					{
						bd = direct;
					}
					else if (direct)
					{
						direct.dispose();
					};
				};
			}
			catch (err:*)
			{
				bd = null;
			};
			m_fxPreviewCache[key] = bd ? bd : false;
			return bd;
		}

		private function updateFxPreviewFilters():void
		{
			if (m_fxPreviewBitmaps.length == 0 || !isSelectedGroupFx()) return;
			var st:Object = m_states[m_selectedIdx];
			var fxObj:Object = null;
			if (st && int(st.editOrder) > 0 && int(st.a) > 0)
			{
				var rgb:uint = ((uint(st.r) & 0xFF) << 16) | ((uint(st.g) & 0xFF) << 8) | (uint(st.b) & 0xFF);
				if (rgb == 0) rgb = 0x010101;
				fxObj = {
					id: "preview",
					color: 0xFF000000 | rgb,
					hue: 0,
					saturation: 0,
					brightness: 0,
					contrast: 0,
					strength: Math.max(0.05, Math.min(1.0, Number(st.a) / 100.0))
				};
			};
			for (var i:int = 0; i < m_fxPreviewBitmaps.length; i++)
			{
				var bmp:Bitmap = m_fxPreviewBitmaps[i] as Bitmap;
				if (!bmp) continue;
				if (fxObj)
				{
					FxRecolorUtils.applyFxGroupFilters(bmp, fxObj);
				}
				else
				{
					FxRecolorUtils.clearFxDisplayAdjust(bmp);
				};
			};
		}

		private function rebuildUniqueDisplayBitmaps():void
		{
			if (!m_uniqueLayer) return;
			while (m_uniqueLayer.numChildren > 0) m_uniqueLayer.removeChildAt(0);
			m_fxPreviewBitmaps = [];

			if (isSelectedGroupFx())
			{
				m_showingFxPreviewIdx = m_selectedIdx;
				m_soloUniqueIdx = -1;
				m_uniqueTotalRows = 0;
				m_uniqueLayer.y = 0;
				if (m_uniqueScrollTrack) m_uniqueScrollTrack.visible = false;
				if (m_exitSoloBtn) m_exitSoloBtn.visible = false;

				var fxGrp:Object = m_groups[m_selectedIdx];
				var links:Array = (fxGrp && fxGrp.fxLinkages is Array) ? (fxGrp.fxLinkages as Array) : [];
				var samples:Array = [];
				var seenDims:Object = {};
				for (var li:int = 0; li < links.length && samples.length < 12; li++)
				{
					var lid:String = String(links[li] || "");
					if (!lid) continue;
					var sbd:BitmapData = getOrRasterizeFxPreview(lid);
					if (sbd)
					{
						samples.push({ bd: sbd, label: lid });
					};
				};

				var fxAreaX:Number = 162;
				var fxAreaY:Number = 24;
				var fxAreaW:Number = 184;
				var fxAreaH:Number = 156;
				if (samples.length == 0)
				{
					var emptyMsg:String = (links.length == 0)
						? "ALL OTHER ATTACK FX\n(PREVIEW IN TEST MODE)"
						: "NO FX PREVIEW AVAILABLE";
					var emptyTf:TextField = makeText(emptyMsg, 9, 0xCBD5E1, true, true);
					emptyTf.x = fxAreaX + Math.round((fxAreaW - emptyTf.width) * 0.5);
					emptyTf.y = fxAreaY + Math.round((fxAreaH - emptyTf.height) * 0.5);
					m_uniqueLayer.addChild(emptyTf);
					return;
				};

				var fxGrid:Object = IsolateFilter.grid(samples.length, fxAreaW, fxAreaH, UNIQUE_COLS, UNIQUE_VIS_ROWS);
				var fxCols:int = int(fxGrid.cols);
				var fxCellW:Number = Number(fxGrid.cellW);
				var fxCellH:Number = Number(fxGrid.cellH);
				for (var si:int = 0; si < samples.length; si++)
				{
					var smp:Object = samples[si];
					var srcBd:BitmapData = smp.bd as BitmapData;
					var fxCol:int = si % fxCols;
					var fxRow:int = int(si / fxCols);
					var fxcx:Number = fxAreaX + fxCol * fxCellW;
					var fxcy:Number = fxAreaY + fxRow * fxCellH;
					var fxBmp:Bitmap = new Bitmap(srcBd, "auto", true);
					var fxSc:Number = Math.min((fxCellW - 8) / srcBd.width, (fxCellH - 8) / srcBd.height);
					if (fxSc > 3.0) fxSc = 3.0;
					fxBmp.scaleX = fxSc;
					fxBmp.scaleY = fxSc;
					fxBmp.x = fxcx + Math.round((fxCellW - srcBd.width * fxSc) * 0.5);
					fxBmp.y = fxcy + Math.round((fxCellH - srcBd.height * fxSc) * 0.5);
					m_uniqueLayer.addChild(fxBmp);
					m_fxPreviewBitmaps.push(fxBmp);
				};
				updateFxPreviewFilters();
				return;
			};

			m_showingFxPreviewIdx = -1;
			var count:int = m_uniqueBitmaps.length;
			if (count == 0)
			{
				m_soloUniqueIdx = -1;
				m_uniqueTotalRows = 0;
				if (m_uniqueScrollTrack) m_uniqueScrollTrack.visible = false;
				if (m_exitSoloBtn) m_exitSoloBtn.visible = false;
				return;
			};

			var isolateKeep:Object = null;
			var isolateKept:int = count;
			if (m_isolateOn)
			{
				var isolateSprites:Array = [];
				for (var ii:int = 0; ii < count; ii++)
				{
					isolateSprites.push({ id: String(ii), colors: paletteColorsOnCrop(m_uniqueBitmaps[ii].crop) });
				};
				var isolateIds:Array = IsolateFilter.keep(isolateSprites, activeMemberRgbs(), true, m_paletteMode ? "palette" : "group");
				isolateKeep = {};
				for (var ik:int = 0; ik < isolateIds.length; ik++) isolateKeep[String(isolateIds[ik])] = true;
				isolateKept = isolateIds.length;
				Ssf2.gameLog("[SimplePaletteView] isolate kept=" + isolateKept + " mode=" + (m_paletteMode ? "palette" : "group"));
			};
			var isolateShows:Function = function(idx:int):Boolean
			{
				return !isolateKeep || isolateKeep[String(idx)] == true;
			};

			// Solo mode: temporarily show ONLY the selected single sprite, zoomed cleanly to fill the viewport!
			if (m_soloUniqueIdx >= 0 && m_soloUniqueIdx < count && isolateShows(m_soloUniqueIdx))
			{
				for (var cl:int = 0; cl < count; cl++)
				{
					m_uniqueBitmaps[cl].bmp = null;
				};
				var sEntry:Object = m_uniqueBitmaps[m_soloUniqueIdx];
				var scCrop:Object = sEntry.crop;
				sEntry.bd = new BitmapData(scCrop.w, scCrop.h, true, 0x00000000);
				var sBmp:Bitmap = new Bitmap(sEntry.bd, "auto", false);
				sBmp.smoothing = false;
				var soloSc:Number = Math.min(180 / scCrop.w, 138 / scCrop.h);
				if (soloSc > 4.0) soloSc = 4.0;
				sBmp.scaleX = soloSc;
				sBmp.scaleY = soloSc;
				sBmp.x = 162 + Math.round((188 - scCrop.w * soloSc) * 0.5);
				sBmp.y = 24 + Math.round((142 - scCrop.h * soloSc) * 0.5);
				sEntry.bmp = sBmp;
				sEntry.placedRow = 0;
				sEntry.rowSpan = 1;
				m_uniqueLayer.addChild(sBmp);
				m_uniqueLayer.y = 0;
				m_uniqueTotalRows = 1;
				if (m_uniqueScrollTrack) m_uniqueScrollTrack.visible = false;
				if (m_exitSoloBtn) m_exitSoloBtn.visible = true;
				if (m_outSheet) renderRecoloredSprites();
				return;
			};
			m_soloUniqueIdx = -1;
			if (m_exitSoloBtn) m_exitSoloBtn.visible = false;

			var areaX:Number = 162;
			var areaY:Number = 24;
			var cellW:Number = 46; // 4 cols * 46 = 184px (leaves room for scrollbar at x=348)
			var cellH:Number = 52; // 3 rows * 52 = 156px
			var areaW:Number = cellW * UNIQUE_COLS;
			var areaH:Number = cellH * UNIQUE_VIS_ROWS;

			if (m_isolateOn && isolateKept > 0 && isolateKept <= UNIQUE_COLS * UNIQUE_VIS_ROWS)
			{
				var fit:Object = IsolateFilter.grid(isolateKept, areaW, areaH, UNIQUE_COLS, UNIQUE_VIS_ROWS);
				var fitCols:int = int(fit.cols);
				var fitCellW:Number = Number(fit.cellW);
				var fitCellH:Number = Number(fit.cellH);
				var slot:int = 0;
				for (var fi:int = 0; fi < count; fi++)
				{
					var fEntry:Object = m_uniqueBitmaps[fi];
					if (!isolateShows(fi))
					{
						fEntry.bmp = null;
						continue;
					};
					var fc:Object = fEntry.crop;
					var fCol:int = slot % fitCols;
					var fRow:int = int(slot / fitCols);
					slot++;
					var fBoxW:Number = fitCellW;
					var fBoxH:Number = fitCellH;
					var fcx:Number = areaX + fCol * fitCellW;
					var fcy:Number = areaY + fRow * fitCellH;
					fEntry.bd = new BitmapData(fc.w, fc.h, true, 0x00000000);
					var fBmp:Bitmap = new Bitmap(fEntry.bd, "auto", false);
					fBmp.smoothing = false;
					var fSc:Number = Math.min((fBoxW - 4) / fc.w, (fBoxH - 4) / fc.h);
					fBmp.scaleX = fSc;
					fBmp.scaleY = fSc;
					fBmp.x = fcx + Math.round((fBoxW - fc.w * fSc) * 0.5);
					fBmp.y = fcy + Math.round((fBoxH - fc.h * fSc) * 0.5);
					fEntry.bmp = fBmp;
					fEntry.cellX = fcx;
					fEntry.cellY = fcy;
					fEntry.placedRow = fRow;
					fEntry.rowSpan = 1;
					m_uniqueLayer.addChild(fBmp);
				};
				m_uniqueTotalRows = int(fit.rows);
				m_uniqueScrollRow = 0;
				applyUniqueScroll();
				if (m_outSheet) renderRecoloredSprites();
				return;
			};

			// Dynamic 4-col grid packing:
			// - Very wide sprites (w/h >= 2.1) span all 4 cols (1 full row)
			// - Big sprites (w >= 95 or h >= 95) span 2 cols x 2 rows (or 4 cols x 2 rows if also wide!)
			var occ:Array = []; // occ[row][col] = Boolean
			var isFree:Function = function(r:int, c:int, cs:int, rs:int):Boolean
			{
				if (c + cs > UNIQUE_COLS) return false;
				for (var rr:int = r; rr < r + rs; rr++)
				{
					if (!occ[rr]) continue;
					for (var cc:int = c; cc < c + cs; cc++)
					{
						if (occ[rr][cc]) return false;
					};
				};
				return true;
			};
			var markOcc:Function = function(r:int, c:int, cs:int, rs:int):void
			{
				for (var rr:int = r; rr < r + rs; rr++)
				{
					if (!occ[rr]) occ[rr] = [];
					for (var cc:int = c; cc < c + cs; cc++) occ[rr][cc] = true;
				};
			};

			var maxRowUsed:int = 0;
			for (var i:int = 0; i < count; i++)
			{
				var entry:Object = m_uniqueBitmaps[i];
				if (!isolateShows(i))
				{
					entry.bmp = null;
					continue;
				};
				var c:Object = entry.crop;
				var isWide:Boolean = (c.w / Math.max(1, c.h) >= 2.1);
				var isBig:Boolean = (c.w >= 95 || c.h >= 95);
				var colSpan:int = isWide ? UNIQUE_COLS : (isBig ? 2 : 1);
				var rowSpan:int = isBig ? 2 : 1;

				var placedR:int = 0;
				var placedC:int = 0;
				var foundSlot:Boolean = false;
				for (var rScan:int = 0; rScan < 200 && !foundSlot; rScan++)
				{
					for (var cScan:int = 0; cScan <= UNIQUE_COLS - colSpan; cScan++)
					{
						if (isFree(rScan, cScan, colSpan, rowSpan))
						{
							placedR = rScan;
							placedC = cScan;
							foundSlot = true;
							break;
						};
					};
				};
				markOcc(placedR, placedC, colSpan, rowSpan);
				if (placedR + rowSpan > maxRowUsed) maxRowUsed = placedR + rowSpan;

				var boxW:Number = colSpan * cellW;
				var boxH:Number = rowSpan * cellH;
				var cx:Number = areaX + placedC * cellW;
				var cy:Number = areaY + placedR * cellH;

				entry.bd = new BitmapData(c.w, c.h, true, 0x00000000);
				var bmp:Bitmap = new Bitmap(entry.bd, "auto", false);
				bmp.smoothing = false;
				var sc:Number = Math.min((boxW - 4) / c.w, (boxH - 4) / c.h);
				if (sc > 2.5) sc = 2.5;
				bmp.scaleX = sc;
				bmp.scaleY = sc;
				bmp.x = cx + Math.round((boxW - c.w * sc) * 0.5);
				bmp.y = cy + Math.round((boxH - c.h * sc) * 0.5);
				entry.bmp = bmp;
				entry.cellX = cx;
				entry.cellY = cy;
				entry.placedRow = placedR;
				entry.rowSpan = rowSpan;
				m_uniqueLayer.addChild(bmp);
			};

			m_uniqueTotalRows = maxRowUsed;
			var maxScroll:int = Math.max(0, m_uniqueTotalRows - UNIQUE_VIS_ROWS);
			if (m_uniqueScrollRow > maxScroll) m_uniqueScrollRow = maxScroll;
			if (m_uniqueScrollRow < 0) m_uniqueScrollRow = 0;
			applyUniqueScroll();
			if (m_outSheet) renderRecoloredSprites();
		}

		private function applyUniqueScroll():void
		{
			var maxScroll:int = Math.max(0, m_uniqueTotalRows - UNIQUE_VIS_ROWS);
			if (m_uniqueScrollRow < 0) m_uniqueScrollRow = 0;
			if (m_uniqueScrollRow > maxScroll) m_uniqueScrollRow = maxScroll;
			if (m_uniqueLayer)
			{
				m_uniqueLayer.y = -m_uniqueScrollRow * 52;
			};
			if (m_uniqueScrollTrack && m_uniqueScrollThumb)
			{
				m_uniqueScrollTrack.visible = (maxScroll > 0);
				m_uniqueScrollThumb.graphics.clear();
				if (maxScroll > 0)
				{
					var trackH:Number = 156;
					var thumbH:Number = Math.max(22, Math.round(trackH * (UNIQUE_VIS_ROWS / m_uniqueTotalRows)));
					var thumbY:Number = Math.round((trackH - thumbH) * (m_uniqueScrollRow / maxScroll));
					m_uniqueScrollThumb.graphics.beginFill(m_theme.accent, 0.95);
					m_uniqueScrollThumb.graphics.drawRoundRect(1, thumbY, 5, thumbH, 2, 2);
					m_uniqueScrollThumb.graphics.endFill();
				};
			};
		}

		private function onUniqueGridWheel(e:MouseEvent):void
		{
			if (m_uniqueTotalRows <= UNIQUE_VIS_ROWS) return;
			if (m_stageArea && m_stageArea.mouseX >= 158)
			{
				var step:int = (e.delta > 0) ? -1 : 1;
				m_uniqueScrollRow += step;
				applyUniqueScroll();
				e.stopPropagation();
			};
		}

		private function onUniqueScrollMouseDown(e:MouseEvent):void
		{
			e.stopPropagation();
			m_draggingUniqueScroll = true;
			updateUniqueScrollFromMouse();
			if (stage)
			{
				stage.addEventListener(MouseEvent.MOUSE_MOVE, onUniqueScrollDragMove);
				stage.addEventListener(MouseEvent.MOUSE_UP, onUniqueScrollDragUp);
			};
		}

		private function onUniqueScrollDragMove(e:MouseEvent):void
		{
			if (!m_draggingUniqueScroll) return;
			updateUniqueScrollFromMouse();
		}

		private function onUniqueScrollDragUp(e:MouseEvent):void
		{
			m_draggingUniqueScroll = false;
			if (stage)
			{
				stage.removeEventListener(MouseEvent.MOUSE_MOVE, onUniqueScrollDragMove);
				stage.removeEventListener(MouseEvent.MOUSE_UP, onUniqueScrollDragUp);
			};
		}

		private function updateUniqueScrollFromMouse():void
		{
			var maxScroll:int = Math.max(0, m_uniqueTotalRows - UNIQUE_VIS_ROWS);
			if (maxScroll <= 0 || !m_uniqueScrollTrack) return;
			var ratio:Number = Math.max(0, Math.min(1, m_uniqueScrollTrack.mouseY / 156));
			var nextRow:int = Math.round(ratio * maxScroll);
			if (nextRow != m_uniqueScrollRow)
			{
				m_uniqueScrollRow = nextRow;
				applyUniqueScroll();
			};
		}

		private function onGroupScrollMouseDown(e:MouseEvent):void
		{
			e.stopPropagation();
			m_draggingGroupScroll = true;
			updateGroupScrollFromMouse();
			if (stage)
			{
				stage.addEventListener(MouseEvent.MOUSE_MOVE, onGroupScrollDragMove);
				stage.addEventListener(MouseEvent.MOUSE_UP, onGroupScrollDragUp);
			};
		}

		private function onGroupScrollDragMove(e:MouseEvent):void
		{
			if (!m_draggingGroupScroll) return;
			updateGroupScrollFromMouse();
		}

		private function onGroupScrollDragUp(e:MouseEvent):void
		{
			m_draggingGroupScroll = false;
			if (stage)
			{
				stage.removeEventListener(MouseEvent.MOUSE_MOVE, onGroupScrollDragMove);
				stage.removeEventListener(MouseEvent.MOUSE_UP, onGroupScrollDragUp);
			};
		}

		private function updateGroupScrollFromMouse():void
		{
			if (!m_groupScrollTrack) return;
			var ratio:Number = Math.max(0, Math.min(1, m_groupScrollTrack.mouseY / 198));
			if (m_paletteMode)
			{
				var totalSw:int = getAllBaseColors().length;
				var totalRows:int = Math.ceil(totalSw / 10);
				var visRows:int = 7;
				var maxPal:int = Math.max(0, totalRows - visRows);
				var nextPal:int = Math.round(ratio * maxPal);
				if (nextPal != m_paletteScrollRow)
				{
					m_paletteScrollRow = nextPal;
					refreshRightPanel();
				};
			}
			else
			{
				var visN:int = getVisibleGroupIndices().length;
				var maxGrp:int = Math.max(0, visN - VISIBLE_GROUP_ROWS);
				var nextGrp:int = Math.round(ratio * maxGrp);
				if (nextGrp != m_scrollOffset)
				{
					m_scrollOffset = nextGrp;
					refreshRightPanel();
				};
			};
		}

		private function paintViewBtn():void
		{
			if (!m_viewBtn) return;
			while (m_viewBtn.numChildren > 0) m_viewBtn.removeChildAt(0);
			var active:Boolean = (m_viewPickMode || m_soloUniqueIdx >= 0);
			drawBtnBg(m_viewBtn, 40, 15, active ? m_theme.boxSel : m_theme.dark, active ? 0xFFFFFF : m_theme.accent, active);
			var tf:TextField = makeText(m_soloUniqueIdx >= 0 ? "ALL" : "VIEW", 8, 0xFFFFFF, true, true);
			tf.x = Math.round((40 - tf.width) * 0.5);
			tf.y = Math.round((15 - tf.height) * 0.5);
			m_viewBtn.addChild(tf);
		}

		private function onToggleViewSoloMode(e:MouseEvent):void
		{
			if (e) e.stopPropagation();
			if (m_soloUniqueIdx >= 0)
			{
				m_soloUniqueIdx = -1;
				m_soloColorSetIdx = -1;
				m_soloColorSet = null;
				m_viewPickMode = false;
				paintViewBtn();
				rebuildUniqueDisplayBitmaps();
				renderRecoloredSprites();
				m_scrollOffset = 0;
				syncSlidersFromSelected();
				refreshRightPanel();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (e1:*) {};
				return;
			};
			m_viewPickMode = !m_viewPickMode;
			paintViewBtn();
			if (m_viewPickMode)
			{
				Ssf2.MultiplayerManager.notify("VIEW MODE: Click any unique sprite to zoom it solo");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (e2:*) {};
			}
			else
			{
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (e3:*) {};
			};
		}

		private function findUniqueSpriteIndexUnderMouse():int
		{
			if (!m_stageArea || !m_uniqueLayer) return -1;
			if (m_stageArea.mouseX < 156 || m_stageArea.mouseX > 350 || m_stageArea.mouseY < 20 || m_stageArea.mouseY > 184) return -1;
			var lx:Number = m_uniqueLayer.mouseX;
			var ly:Number = m_uniqueLayer.mouseY;
			var bestIdx:int = -1;
			var bestDist:Number = 999999;
			for (var i:int = 0; i < m_uniqueBitmaps.length; i++)
			{
				var bmp:Bitmap = m_uniqueBitmaps[i].bmp as Bitmap;
				if (!bmp) continue;
				if (lx >= bmp.x - 6 && lx <= bmp.x + bmp.width + 6 && ly >= bmp.y - 6 && ly <= bmp.y + bmp.height + 6)
				{
					return i;
				};
				var cx:Number = bmp.x + bmp.width * 0.5;
				var cy:Number = bmp.y + bmp.height * 0.5;
				var dist:Number = Math.sqrt((lx - cx) * (lx - cx) + (ly - cy) * (ly - cy));
				if (dist < bestDist && dist <= 28)
				{
					bestDist = dist;
					bestIdx = i;
				};
			};
			return bestIdx;
		}

		private function toggleSoloUniqueUnderMouse():Boolean
		{
			if (m_soloUniqueIdx >= 0)
			{
				if (m_stageArea && m_stageArea.mouseX >= 156 && m_stageArea.mouseX <= 350 && m_stageArea.mouseY >= 20 && m_stageArea.mouseY <= 184)
				{
					m_soloUniqueIdx = -1;
					m_soloColorSetIdx = -1;
					m_soloColorSet = null;
					m_viewPickMode = false;
					paintViewBtn();
					rebuildUniqueDisplayBitmaps();
					renderRecoloredSprites();
					m_scrollOffset = 0;
					syncSlidersFromSelected();
					refreshRightPanel();
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (e1:*) {};
					return true;
				};
				return false;
			};
			var hitIdx:int = findUniqueSpriteIndexUnderMouse();
			if (hitIdx >= 0)
			{
				m_soloUniqueIdx = hitIdx;
				m_soloColorSetIdx = -1;
				m_soloColorSet = null;
				m_viewPickMode = false;
				paintViewBtn();
				rebuildUniqueDisplayBitmaps();
				renderRecoloredSprites();
				m_scrollOffset = 0;
				var visSolo:Array = getVisibleGroupIndices();
				if (visSolo.length > 0 && visSolo.indexOf(m_selectedIdx) == -1)
				{
					m_selectedIdx = int(visSolo[0]);
					m_selectedGroups = new Dictionary();
					m_selectedGroups[m_selectedIdx] = true;
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				Ssf2.MultiplayerManager.notify("Solo sprite view (click ALL or B to exit)");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (e2:*) {};
				return true;
			};
			return false;
		}

		/** Fold any stray PA/Stock/Unique sprite pixel not yet in m_groups into its closest visible group (100% coverage). */
		private function ensureSheetPixelsGrouped():void
		{
			if (!m_srcPixels || !m_groups || m_groups.length == 0) return;
			var covered:Dictionary = new Dictionary();
			var visGroups:Array = [];
			var gi:int;
			var mi:int;
			for (gi = 0; gi < m_groups.length; gi++)
			{
				var mems:Array = m_groups[gi].members as Array;
				for (mi = 0; mi < mems.length; mi++)
				{
					covered[uint(mems[mi]) & 0x00FFFFFF] = true;
				};
				if (m_groups[gi].hiddenOnly != true) visGroups.push(m_groups[gi]);
			};
			if (visGroups.length == 0) visGroups = m_groups;

			var addedAny:Boolean = false;
			var len:int = m_srcPixels.length;
			for (var p:int = 0; p < len; p++)
			{
				var c32:uint = m_srcPixels[p];
				if (((c32 >>> 24) & 0xFF) == 0) continue;
				var rgb:uint = c32 & 0x00FFFFFF;
				if (covered[rgb]) continue;
				covered[rgb] = true;

				var r1:int = (rgb >> 16) & 0xFF;
				var g1:int = (rgb >> 8) & 0xFF;
				var b1:int = rgb & 0xFF;
				var bestG:Object = null;
				var bestD:Number = 1e12;
				for (gi = 0; gi < visGroups.length; gi++)
				{
					var vm:Array = visGroups[gi].members as Array;
					for (mi = 0; mi < vm.length; mi++)
					{
						var mrgb:uint = uint(vm[mi]) & 0x00FFFFFF;
						var dr:int = r1 - ((mrgb >> 16) & 0xFF);
						var dg:int = g1 - ((mrgb >> 8) & 0xFF);
						var db:int = b1 - (mrgb & 0xFF);
						var d:Number = 2 * dr * dr + 4 * dg * dg + 3 * db * db;
						if (d < bestD)
						{
							bestD = d;
							bestG = visGroups[gi];
						};
					};
				};
				if (bestG)
				{
					(bestG.members as Array).push(rgb);
					if (m_swatchOverrides && m_swatchOverrides[rgb] === undefined)
					{
						m_swatchOverrides[rgb] = 0xFF000000 | rgb;
					};
					addedAny = true;
				};
			};
			if (addedAny)
			{
				m_allPaletteColors = SimplePaletteData.getAllPaletteColors(m_groups);
				refreshRightPanel();
			};
		}

		/** Ensure all live SWF base colors exist in m_groups & m_allPaletteColors (handles Marth, Giga Bowser, & SWF updates). */
		private function ensureLiveColorsInGroups():void
		{
			var liveColors:Array = [];
			var liveSeen:Dictionary = new Dictionary();
			var defMap:Dictionary = new Dictionary();
			var blocks:Array = [];
			if (m_baseTemplate)
			{
				if (m_baseTemplate.paletteSwap) blocks.push(m_baseTemplate.paletteSwap);
				if (m_baseTemplate.paletteSwapPA) blocks.push(m_baseTemplate.paletteSwapPA);
			};
			// Also check any costume in ResourceManager that has paletteSwap data (e.g. expansions whose slot 0 is filter-only)
			if (blocks.length == 0)
			{
				try
				{
					var allCostumes:Array = Ssf2.ResourceManager.getAllCostumes(m_statsName, null, true) as Array;
					if (allCostumes)
					{
						for (var ac:int = 0; ac < allCostumes.length; ac++)
						{
							var co:Object = allCostumes[ac];
							if (!co) continue;
							if (co.paletteSwap && co.paletteSwap.colors is Array && (co.paletteSwap.colors as Array).length > 0)
							{
								blocks.push(co.paletteSwap);
								if (co.paletteSwapPA && co.paletteSwapPA.colors is Array) blocks.push(co.paletteSwapPA);
								break;
							};
						};
					};
				}
				catch (acErr:*)
				{
				};
			};
			for (var b:int = 0; b < blocks.length; b++)
			{
				var blk:Object = blocks[b];
				if (!blk || !(blk.colors is Array)) continue;
				var cols:Array = blk.colors as Array;
				var reps:Array = (blk.replacements is Array) ? (blk.replacements as Array) : null;
				for (var i:int = 0; i < cols.length; i++)
				{
					var rgb:uint = uint(cols[i]) & 0x00FFFFFF;
					if (!liveSeen[rgb])
					{
						liveSeen[rgb] = true;
						liveColors.push(rgb);
					};
					if (reps && i < reps.length && defMap[rgb] === undefined)
					{
						defMap[rgb] = uint(reps[i]) & 0x00FFFFFF;
					};
				};
			};
			// Fallback for filter-only / no-paletteSwap characters (e.g. Command Bag, Milk Bag):
			// extract unique opaque RGB colors directly from the character's live scanned sprites (and pixel-art PA if <= 96 colors).
			if (liveColors.length == 0)
			{
				var collectFromBd:Function = function(srcBd:BitmapData, maxUnique:int):void
				{
					if (!srcBd || srcBd.width < 2 || srcBd.height < 2) return;
					var v:Vector.<uint> = srcBd.getVector(srcBd.rect);
					var localColors:Array = [];
					var localSeen:Dictionary = new Dictionary();
					for (var vi:int = 0; vi < v.length; vi++)
					{
						var p:uint = v[vi];
						if (((p >>> 24) & 0xFF) < 128) continue;
						var c:uint = p & 0x00FFFFFF;
						if (!localSeen[c])
						{
							localSeen[c] = true;
							localColors.push(c);
							if (localColors.length > maxUnique) return;
						};
					};
					for (var li:int = 0; li < localColors.length; li++)
					{
						var lc:uint = uint(localColors[li]);
						if (!liveSeen[lc])
						{
							liveSeen[lc] = true;
							liveColors.push(lc);
							defMap[lc] = lc;
						};
					};
				};
				for (var ui:int = 0; ui < m_liveUniqueRaw.length; ui++)
				{
					if (m_liveUniqueRaw[ui] && m_liveUniqueRaw[ui].srcBd is BitmapData)
					{
						collectFromBd(m_liveUniqueRaw[ui].srcBd as BitmapData, 96);
					};
				};
				if (m_paSrcBd)
				{
					collectFromBd(m_paSrcBd, 96);
				};
			};
			if (liveColors.length == 0) return;

			// Sync every group's defTarget to the live SWF's true Base / In-Game costume (never false-color or custom JSON!)
			for (var di:int = 0; di < m_groups.length; di++)
			{
				var gPrim:uint = uint(m_groups[di].basePrim) & 0x00FFFFFF;
				if (defMap[gPrim] !== undefined)
				{
					var trueDef:uint = uint(defMap[gPrim]) & 0x00FFFFFF;
					m_groups[di].defTarget = trueDef;
					if (!m_restoredFromDraft && di < m_states.length && m_states[di])
					{
						m_states[di].r = (trueDef >> 16) & 0xFF;
						m_states[di].g = (trueDef >> 8) & 0xFF;
						m_states[di].b = trueDef & 0xFF;
						m_states[di].a = 100;
					};
				};
			};
			if (!m_restoredFromDraft && m_baseTemplate)
			{
				// Seed exact base swatches for EVERY palette color (unmapped colors stay exact SWF RGB so Pokeball/Bow never shift!)
				m_swatchOverrides = SimplePaletteData.extractExactSwatchMap(m_baseTemplate);
				for (var si:int = 0; si < m_allPaletteColors.length; si++)
				{
					var srgb:uint = uint(m_allPaletteColors[si]) & 0x00FFFFFF;
					if (m_swatchOverrides[srgb] === undefined)
					{
						m_swatchOverrides[srgb] = 0xFF000000 | srgb;
					};
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				renderRecoloredSprites();
			};

			// Find any live colors not yet covered by curated groups
			var covered:Dictionary = new Dictionary();
			for (var gi:int = 0; gi < m_groups.length; gi++)
			{
				var mems:Array = m_groups[gi].members as Array;
				for (var mi:int = 0; mi < mems.length; mi++)
				{
					covered[uint(mems[mi]) & 0x00FFFFFF] = true;
				};
			};
			var missing:Array = [];
			for (i = 0; i < liveColors.length; i++)
			{
				if (!covered[uint(liveColors[i])]) missing.push(uint(liveColors[i]));
			};

			// Only auto-bucket missing live colors if the fighter has NO curated color groups yet
			// (prevents phantom "Extra ..." groups for linked-form / unused SWF palette entries like Giga Bowser colors on Bowser)
			var hasCuratedColorGroup:Boolean = false;
			for (var hgi:int = 0; hgi < m_groups.length; hgi++)
			{
				if (m_groups[hgi] && !m_groups[hgi].isFxGroup && !m_groups[hgi].isAttackFx && m_groups[hgi].members is Array && (m_groups[hgi].members as Array).length > 0)
				{
					hasCuratedColorGroup = true;
					break;
				};
			};
			if (missing.length > 0 && !hasCuratedColorGroup)
			{
				// Auto-bucket missing colors by HSV family so even fighters without prebuilt JSON (Marth, Giga Bowser) get clean groups
				var buckets:Object = {};
				var bucketOrder:Array = [];
				for (i = 0; i < missing.length; i++)
				{
					var mc:uint = uint(missing[i]);
					var dc:uint = (defMap[mc] !== undefined) ? uint(defMap[mc]) : mc;
					var hsv:Object = SimplePaletteData.rgbToHsv((dc >> 16) & 0xFF, (dc >> 8) & 0xFF, dc & 0xFF);
					var bName:String = "Other";
					if (hsv.v < 16) bName = "Black / Outline";
					else if (hsv.s < 16) bName = (hsv.v > 75) ? "White" : "Gray";
					else if (hsv.h < 18 || hsv.h >= 342) bName = "Red";
					else if (hsv.h < 42) bName = (hsv.s < 52 && hsv.v > 62) ? "Skin / Tan" : "Orange / Brown";
					else if (hsv.h < 70) bName = "Yellow / Gold";
					else if (hsv.h < 165) bName = "Green";
					else if (hsv.h < 205) bName = "Cyan";
					else if (hsv.h < 258) bName = "Blue";
					else if (hsv.h < 300) bName = "Purple";
					else bName = "Pink";
					if (!buckets[bName])
					{
						buckets[bName] = [];
						bucketOrder.push(bName);
					};
					(buckets[bName] as Array).push(mc);
				};
				for (var bi:int = 0; bi < bucketOrder.length; bi++)
				{
					var bn:String = String(bucketOrder[bi]);
					var bArr:Array = buckets[bn] as Array;
					var prim:uint = uint(bArr[0]);
					var defT:uint = (defMap[prim] !== undefined) ? uint(defMap[prim]) : prim;
					m_groups.push({
						id: "auto_" + bi,
						name: (m_groups.length > 0 && missing.length < liveColors.length) ? ("Extra " + bn) : bn,
						basePrim: prim,
						origBasePrim: prim,
						defTarget: defT,
						members: bArr
					});
					m_states.push({
						r: (defT >> 16) & 0xFF,
						g: (defT >> 8) & 0xFF,
						b: defT & 0xFF,
						a: 100,
						editOrder: 0
					});
				};
				// Keep Attack FX group(s) at the very bottom after auto-bucketed color groups
				var colorGroups:Array = [];
				var colorStates:Array = [];
				var fxGroups:Array = [];
				var fxStates:Array = [];
				for (var fi:int = 0; fi < m_groups.length; fi++)
				{
					if (m_groups[fi] && m_groups[fi].isFxGroup == true)
					{
						fxGroups.push(m_groups[fi]);
						fxStates.push(fi < m_states.length ? m_states[fi] : { r: 255, g: 255, b: 255, a: 100, editOrder: 0 });
					}
					else
					{
						colorGroups.push(m_groups[fi]);
						colorStates.push(fi < m_states.length ? m_states[fi] : { r: 255, g: 255, b: 255, a: 100, editOrder: 0 });
					};
				};
				if (fxGroups.length > 0 && colorGroups.length > 0)
				{
					m_groups = colorGroups.concat(fxGroups);
					m_states = colorStates.concat(fxStates);
					m_selectedIdx = 0;
				};
				m_allPaletteColors = SimplePaletteData.getAllPaletteColors(m_groups);
				if (!m_swatchOverrides) m_swatchOverrides = new Dictionary();
				for (var oi:int = 0; oi < m_allPaletteColors.length; oi++)
				{
					var orgb:uint = uint(m_allPaletteColors[oi]) & 0x00FFFFFF;
					if (m_swatchOverrides[orgb] === undefined)
					{
						var odef:uint = (defMap[orgb] !== undefined) ? uint(defMap[orgb]) : orgb;
						m_swatchOverrides[orgb] = 0xFF000000 | odef;
					};
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				renderRecoloredSprites();
			};
		}

		private function renderRecoloredSprites():void
		{
			if (!m_srcSheet || !m_outSheet || !m_srcPixels) return;
			var effFlashSet:Dictionary = m_flashRgbSet;
			if (m_paletteMode && m_hoverPaletteSwatchRgb >= 0)
			{
				effFlashSet = new Dictionary();
				if (m_flashRgbSet)
				{
					for (var fk:* in m_flashRgbSet) effFlashSet[fk] = m_flashRgbSet[fk];
				};
				effFlashSet[uint(m_hoverPaletteSwatchRgb)] = true;
			};
			var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, m_flashIdx, m_swatchOverrides, effFlashSet);
			var len:int = m_srcPixels.length;
			var outVec:Vector.<uint> = new Vector.<uint>(len, true);
			var i:int;
			var px:uint;
			var rgb:uint;
			var mapped:*;

			for (i = 0; i < len; i++)
			{
				px = m_srcPixels[i];
				var srcA:uint = px >>> 24;
				if (srcA == 0) { outVec[i] = 0; continue; };
				rgb = px & 0x00FFFFFF;
				mapped = lut[rgb];
				if (mapped !== undefined)
				{
					var mA:uint = uint(mapped) >>> 24;
					var outA:uint = (srcA == 255) ? mA : uint((srcA * mA) / 255);
					outVec[i] = (outA << 24) | (uint(mapped) & 0x00FFFFFF);
				}
				else
				{
					outVec[i] = px;
				};
			};

			m_outSheet.lock();
			m_outSheet.setVector(m_outSheet.rect, outVec);
			m_outSheet.unlock();

			var zero:Point = new Point(0, 0);
			if (m_paBd && m_paCrop)
			{
				m_paBd.fillRect(m_paBd.rect, 0x00000000);
				m_paBd.copyPixels(m_outSheet, new Rectangle(m_paCrop.x, m_paCrop.y, m_paCrop.w, m_paCrop.h), zero);
			};
			for (i = 0; i < m_uniqueBitmaps.length; i++)
			{
				var entry:Object = m_uniqueBitmaps[i];
				if (entry.bd && entry.crop)
				{
					var c:Object = entry.crop;
					entry.bd.fillRect(entry.bd.rect, 0x00000000);
					entry.bd.copyPixels(m_outSheet, new Rectangle(c.x, c.y, c.w, c.h), zero);
				};
			};
			if (m_textureMasks && m_textureMasks.length > 0)
			{
				var tmPal:Object = { "textureMasks": m_textureMasks };
				if (m_paBd && m_paCrop)
				{
					var paSrc:BitmapData = new BitmapData(m_paCrop.w, m_paCrop.h, true, 0);
					paSrc.copyPixels(m_srcSheet, new Rectangle(m_paCrop.x, m_paCrop.y, m_paCrop.w, m_paCrop.h), zero);
					TextureMaskRuntime.applyToBitmapData(m_paBd, tmPal, paSrc);
					paSrc.dispose();
				};
				for (i = 0; i < m_uniqueBitmaps.length; i++)
				{
					var uEntry:Object = m_uniqueBitmaps[i];
					if (uEntry.bd && uEntry.crop)
					{
						var uc:Object = uEntry.crop;
						var uSrc:BitmapData = new BitmapData(uc.w, uc.h, true, 0);
						uSrc.copyPixels(m_srcSheet, new Rectangle(uc.x, uc.y, uc.w, uc.h), zero);
						TextureMaskRuntime.applyToBitmapData(uEntry.bd, tmPal, uSrc);
						uSrc.dispose();
					};
				};
			};
			if (m_fxPreviewBitmaps.length > 0) updateFxPreviewFilters();
		}

		// =========================================================
		// RIGHT PANEL: 7-GROUP LIST OR PALETTE MODE SWATCH GRID
		// =========================================================

		private function refreshRightPanel():void
		{
			if (m_paletteMode)
			{
				refreshPaletteGrid();
			}
			else
			{
				refreshGroupRows();
			};
			refreshActiveSwatchStrip();
			var fxIdx:int = isSelectedGroupFx() ? m_selectedIdx : -1;
			if (m_isolateOn || fxIdx != m_showingFxPreviewIdx) rebuildUniqueDisplayBitmaps();
		}

		private function refreshActiveSwatchStrip():void
		{
			if (!m_activeSwatchStrip) return;
			while (m_activeSwatchStrip.numChildren > 0) m_activeSwatchStrip.removeChildAt(0);

			// Subtle themed bar right above the bottom slider dock (w:358, h:22)
			var bar:Shape = new Shape();
			bar.graphics.beginFill(m_theme.barBot, 0.90);
			bar.graphics.lineStyle(1, 0x000000, 1);
			bar.graphics.drawRoundRect(0, 0, 358, 22, 4, 4);
			bar.graphics.endFill();
			bar.graphics.lineStyle(1, m_theme.border, 0.65);
			bar.graphics.drawRoundRect(1, 1, 356, 20, 3, 3);
			m_activeSwatchStrip.addChild(bar);

			var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
			var members:Array = [];
			var primRgb:uint = 0;
			if (m_paletteMode)
			{
				members = m_selectedSwatchOrder.concat();
				if (members.length == 0 && m_paletteFocusRgb >= 0)
				{
					members.push(uint(m_paletteFocusRgb) & 0x00FFFFFF);
				};
				primRgb = (m_paletteFocusRgb >= 0 && m_selectedSwatches[uint(m_paletteFocusRgb)])
					? (uint(m_paletteFocusRgb) & 0x00FFFFFF)
					: (members.length > 0 ? uint(members[0]) : 0);
			}
			else
			{
				var g:Object = m_groups[m_selectedIdx];
				members = getSelectedGroupsMembers();
				primRgb = g ? (uint(g.basePrim) & 0x00FFFFFF) : 0;
			};

			var maxSwatches:int = Math.min(members.length, 12);
			var swSize:Number = 14;
			var gap:Number = 3;
			for (var i:int = 0; i < maxSwatches; i++)
			{
				var mRgb:uint = uint(members[i]) & 0x00FFFFFF;
				var dispArgb:uint = (lut[mRgb] !== undefined) ? uint(lut[mRgb]) : (0xFF000000 | mRgb);
				var dispRgb:uint = dispArgb & 0x00FFFFFF;
				var dispAlpha:Number = ((dispArgb >>> 24) & 0xFF) / 255.0;
				var isPrim:Boolean = (!m_sameColorMode && mRgb == primRgb);

				var sw:Sprite = new Sprite();
				sw.x = 6 + i * (swSize + gap);
				sw.y = 4;
				sw.buttonMode = true;
				sw.useHandCursor = true;
				sw.graphics.beginFill(0x161E29, 1);
				sw.graphics.drawRoundRect(0, 0, swSize, swSize, 2, 2);
				sw.graphics.endFill();
				sw.graphics.beginFill(dispRgb, dispAlpha);
				sw.graphics.lineStyle(isPrim ? 2 : 1, isPrim ? 0xFFFFFF : 0x000000, 1);
				sw.graphics.drawRoundRect(0, 0, swSize, swSize, 2, 2);
				sw.graphics.endFill();
				if (isPrim)
				{
					sw.graphics.lineStyle(1, 0xFFCC00, 1);
					sw.graphics.drawRoundRect(-1, -1, swSize + 2, swSize + 2, 3, 3);
				};
				bindPrimarySwatchClick(sw, mRgb);
				m_activeSwatchStrip.addChild(sw);
			};

			if (members.length > 1)
			{
				var isSingleHidden:Boolean = (!m_paletteMode && m_groups[m_selectedIdx] && String(m_groups[m_selectedIdx].id) == "hidden_colors");
				if (isSingleHidden)
				{
					addIsolateButton();
					var swActiveBtn:Sprite = makeButton("SWITCH ACTIVE COLOR", 116, 16, m_theme.box, 0xFFFFFF, m_theme.accent, onSwitchPrimaryClick);
					swActiveBtn.x = 358 - 120;
					swActiveBtn.y = 3;
					m_activeSwatchStrip.addChild(swActiveBtn);
				}
				else
				{
					addIsolateButton();
					var sameBtn:Sprite = makeButton("SAME", 40, 16, m_sameColorMode ? m_theme.boxSel : m_theme.dark, 0xFFFFFF, m_sameColorMode ? 0xFFFFFF : m_theme.border, onToggleSameColorMode);
					sameBtn.x = IsolateFilter.SAME_X;
					sameBtn.y = 3;
					m_activeSwatchStrip.addChild(sameBtn);

					var switchBtn:Sprite = makeButton("SWITCH PRIMARY", 88, 16, m_theme.box, 0xFFFFFF, m_theme.accent, onSwitchPrimaryClick);
					switchBtn.x = 358 - 92;
					switchBtn.y = 3;
					m_activeSwatchStrip.addChild(switchBtn);
				};
			}
			else if (IsolateFilter.showsButton(members.length))
			{
				addIsolateButton();
			};
		}

		private function addIsolateButton():void
		{
			if (!isSelectedGroupFx())
			{
				var activeMask:Object = findTextureMaskForActiveColors();
				var maskLabel:String = activeMask ? "MASK*" : "MASK";
				var maskBtn:Sprite = makeButton(maskLabel, 48, 16, activeMask ? m_theme.boxSel : m_theme.dark, 0xFFFFFF, activeMask ? 0xFFFFFF : m_theme.border, onTextureMaskClick);
				maskBtn.x = IsolateFilter.BUTTON_X - 54;
				maskBtn.y = 3;
				m_activeSwatchStrip.addChild(maskBtn);
			};
			var isolateBtn:Sprite = makeButton(IsolateFilter.LABEL, IsolateFilter.BUTTON_W, 16, m_isolateOn ? m_theme.boxSel : m_theme.dark, 0xFFFFFF, m_isolateOn ? 0xFFFFFF : m_theme.border, onToggleIsolate);
			isolateBtn.x = IsolateFilter.BUTTON_X;
			isolateBtn.y = 3;
			m_activeSwatchStrip.addChild(isolateBtn);
		}

		private function findTextureMaskIndexForRgbs(rgbs:Array):int
		{
			if (!m_textureMasks || m_textureMasks.length == 0) return -1;
			if (!rgbs || rgbs.length == 0) return -1;
			var activeSet:Object = {};
			for (var i:int = 0; i < rgbs.length; i++)
			{
				activeSet[uint(rgbs[i]) & 0xFFFFFF] = true;
			};
			for (var mi:int = 0; mi < m_textureMasks.length; mi++)
			{
				var m:Object = m_textureMasks[mi];
				if (!m || !(m.colors is Array)) continue;
				var cols:Array = m.colors as Array;
				for (var ci:int = 0; ci < cols.length; ci++)
				{
					var c24:uint = PaletteMakerUtils.coerceColorValue(cols[ci]) & 0xFFFFFF;
					if (activeSet[c24]) return mi;
				};
			};
			return -1;
		}

		private function findTextureMaskIndexForActiveColors():int
		{
			return findTextureMaskIndexForRgbs(activeMemberRgbs());
		}

		private function findTextureMaskForActiveColors():Object
		{
			var idx:int = findTextureMaskIndexForActiveColors();
			return (idx >= 0 && m_textureMasks) ? m_textureMasks[idx] : null;
		}

		private function onTextureMaskClick(e:MouseEvent):void
		{
			var rgbs:Array = activeMemberRgbs();
			if (!rgbs || rgbs.length == 0) return;
			openImageMaskPopup(rgbs);
		}

		private function openImageMaskPopup(rgbs:Array):void
		{
			closeAllPopups();
			// Clear (non-dimming) click-catcher so the sprite preview on the left stays 100% bright & unobstructed
			var pop:Sprite = new Sprite();
			var bg:Sprite = new Sprite();
			bg.graphics.beginFill(0x000000, 0.001);
			bg.graphics.drawRect(0, 0, m_w, m_h);
			bg.graphics.endFill();
			bg.addEventListener(MouseEvent.MOUSE_DOWN, function(ev:MouseEvent):void { ev.stopPropagation(); });
			bg.addEventListener(MouseEvent.CLICK, function(ev:MouseEvent):void { closeAllPopups(); });
			pop.addChild(bg);

			var box:Sprite = createModalPanel(262, 236);
			box.x = 372;
			box.y = 36;
			box.addEventListener(MouseEvent.MOUSE_DOWN, function(ev:MouseEvent):void { ev.stopPropagation(); });
			box.addEventListener(MouseEvent.CLICK, function(ev:MouseEvent):void { ev.stopPropagation(); });
			pop.addChild(box);
			m_imageMaskPopup = pop;

			var maskIdx:int = findTextureMaskIndexForRgbs(rgbs);
			var mask:Object = (maskIdx >= 0 && m_textureMasks) ? m_textureMasks[maskIdx] : null;

			var title:TextField = makeText("IMAGE MASK (" + rgbs.length + " COLORS)", 10, 0xFFFFFF, true, true);
			title.x = 10; title.y = 8; box.addChild(title);

			if (mask)
			{
				var isOn:Boolean = (mask.enabled !== false);
				var btnToggleOn:Sprite = makeButton(isOn ? "ON" : "OFF", 36, 16, isOn ? 0x1E5E36 : 0x3A3F4B, 0xFFFFFF, isOn ? 0x6EE7A0 : m_theme.border, function(e:MouseEvent):void
				{
					pushUndoSnapshot();
					mask.enabled = !(mask.enabled !== false);
					refreshRightPanel();
					renderRecoloredSprites();
					saveCurrentAsTempDraft();
					openImageMaskPopup(rgbs);
				});
				btnToggleOn.x = 216; btnToggleOn.y = 6; box.addChild(btnToggleOn);
			};

			// Interactive draggable thumbnail frame (drag to pan image position on sprite!)
			var thumbHit:Sprite = new Sprite();
			thumbHit.x = 10; thumbHit.y = 28;
			thumbHit.graphics.beginFill(0x0B0E14, 0.95);
			thumbHit.graphics.lineStyle(1, m_theme.border, 0.9);
			thumbHit.graphics.drawRoundRect(0, 0, 44, 44, 4, 4);
			thumbHit.graphics.endFill();
			box.addChild(thumbHit);

			if (mask && mask.image)
			{
				var tEntry:Object = TextureMaskRuntime.getTextureEntry(String(mask.image));
				if (tEntry && tEntry.bd)
				{
					var tBmp:Bitmap = new Bitmap(tEntry.bd as BitmapData);
					var ts:Number = Math.min(40.0 / tBmp.width, 40.0 / tBmp.height);
					tBmp.scaleX = ts;
					tBmp.scaleY = ts;
					tBmp.x = Math.round((44 - tBmp.width) * 0.5);
					tBmp.y = Math.round((44 - tBmp.height) * 0.5);
					thumbHit.addChild(tBmp);
				};

				// Pan crosshair dot showing current focal point
				var panDot:Shape = new Shape();
				var drawPanDot:Function = function():void
				{
					var bx:Number = (mask.hasOwnProperty("cropBiasX") && !isNaN(Number(mask.cropBiasX))) ? Number(mask.cropBiasX) : 0.5;
					var by:Number = (mask.hasOwnProperty("cropBiasY") && !isNaN(Number(mask.cropBiasY))) ? Number(mask.cropBiasY) : 0.5;
					var dx:Number = Math.max(4, Math.min(40, bx * 44));
					var dy:Number = Math.max(4, Math.min(40, by * 44));
					panDot.graphics.clear();
					panDot.graphics.lineStyle(1, 0x000000, 0.9);
					panDot.graphics.beginFill(0xFFDD44, 0.95);
					panDot.graphics.drawCircle(dx, dy, 3);
					panDot.graphics.endFill();
				};
				drawPanDot();
				thumbHit.addChild(panDot);

				thumbHit.buttonMode = true;
				thumbHit.useHandCursor = true;
				thumbHit.addEventListener(MouseEvent.MOUSE_DOWN, function(de:MouseEvent):void
				{
					de.stopPropagation();
					if (!stage) return;
					var stRef:* = stage;
					var startX:Number = stRef.mouseX;
					var startY:Number = stRef.mouseY;
					var initBx:Number = (mask.hasOwnProperty("cropBiasX") && !isNaN(Number(mask.cropBiasX))) ? Number(mask.cropBiasX) : 0.5;
					var initBy:Number = (mask.hasOwnProperty("cropBiasY") && !isNaN(Number(mask.cropBiasY))) ? Number(mask.cropBiasY) : 0.5;
					var onMove:Function = function(me:MouseEvent):void
					{
						var nbx:Number = initBx - (stRef.mouseX - startX) / 44.0;
						var nby:Number = initBy - (stRef.mouseY - startY) / 44.0;
						mask.cropBiasX = Math.max(0.0, Math.min(1.0, Math.round(nbx * 100) / 100));
						mask.cropBiasY = Math.max(0.0, Math.min(1.0, Math.round(nby * 100) / 100));
						drawPanDot();
						renderRecoloredSprites();
					};
					var onUp:Function = function(ue:MouseEvent):void
					{
						stRef.removeEventListener(MouseEvent.MOUSE_MOVE, onMove);
						stRef.removeEventListener(MouseEvent.MOUSE_UP, onUp);
					};
					stRef.addEventListener(MouseEvent.MOUSE_MOVE, onMove);
					stRef.addEventListener(MouseEvent.MOUSE_UP, onUp);
				});
			}
			else
			{
				var noImgTf:TextField = makeText("NONE", 8, 0x8892A4, true, false);
				noImgTf.x = 9; noImgTf.y = 15; thumbHit.addChild(noImgTf);
			};

			var imgNameStr:String = (mask && mask.image) ? String(mask.image) : "No image selected";
			if (imgNameStr.length > 24) imgNameStr = imgNameStr.substr(0, 21) + "...";
			var imgLabel:TextField = makeText(imgNameStr, 9, 0xCBD5E1, false, false);
			imgLabel.x = 60; imgLabel.y = 29; box.addChild(imgLabel);

			var btnChoose:Sprite = makeButton("CHOOSE IMAGE", 96, 20, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				browseTextureMaskImage(rgbs);
			});
			btnChoose.x = 60; btnChoose.y = 50; box.addChild(btnChoose);

			if (mask)
			{
				var btnRemove:Sprite = makeButton("REMOVE", 58, 20, 0x5C1F24, 0xFFFFFF, 0xE05A66, function(e:MouseEvent):void
				{
					pushUndoSnapshot();
					var rIdx:int = findTextureMaskIndexForRgbs(rgbs);
					if (rIdx >= 0) m_textureMasks.splice(rIdx, 1);
					refreshRightPanel();
					renderRecoloredSprites();
					saveCurrentAsTempDraft();
					openImageMaskPopup(rgbs);
				});
				btnRemove.x = 162; btnRemove.y = 50; box.addChild(btnRemove);
			};

			// Helper for 2-option toggle rows
			var addToggleRow:Function = function(yPos:Number, label:String, optA:String, valA:String, optB:String, valB:String, curVal:String, onPick:Function):void
			{
				var lbl:TextField = makeText(label, 9, 0xCBD5E1, true, false);
				lbl.x = 12; lbl.y = yPos + 3; box.addChild(lbl);

				var activeA:Boolean = (curVal == valA);
				var bA:Sprite = makeButton(optA, 74, 19, activeA ? m_theme.boxSel : m_theme.dark, 0xFFFFFF, activeA ? 0xFFFFFF : m_theme.border, function(e:MouseEvent):void
				{
					if (!mask) return;
					onPick(valA);
					renderRecoloredSprites();
					openImageMaskPopup(rgbs);
				});
				bA.x = 94; bA.y = yPos;
				bA.alpha = mask ? 1.0 : 0.4;
				box.addChild(bA);

				var bB:Sprite = makeButton(optB, 74, 19, !activeA ? m_theme.boxSel : m_theme.dark, 0xFFFFFF, !activeA ? 0xFFFFFF : m_theme.border, function(e:MouseEvent):void
				{
					if (!mask) return;
					onPick(valB);
					renderRecoloredSprites();
					openImageMaskPopup(rgbs);
				});
				bB.x = 174; bB.y = yPos;
				bB.alpha = mask ? 1.0 : 0.4;
				box.addChild(bB);
			};

			var curMode:String = mask ? String(mask.mode || "shaded").toLowerCase() : "shaded";
			var curMotion:String = mask ? String(mask.motion || "sprite").toLowerCase() : "sprite";
			var curFit:String = mask ? String(mask.fit || "cover").toLowerCase() : "cover";
			var curBorder:String = mask ? String(mask.border || "none").toLowerCase() : "none";
			var curScale:Number = (mask && mask.hasOwnProperty("scale") && Number(mask.scale) > 0) ? Number(mask.scale) : 1.0;

			addToggleRow(84,  "SHADING", "SHADED", "shaded", "FLAT",    "flat",    curMode,   function(v:String):void { mask.mode = v; });
			addToggleRow(108, "MOTION",  "SPRITE", "sprite", "CHOWDER", "chowder", curMotion, function(v:String):void { mask.motion = v; });
			addToggleRow(132, "FIT",     "COVER",  "cover",  "TILE",    "tile",    curFit,    function(v:String):void { mask.fit = v; });

			// Border row (OFF / BLK / WHT / custom COLOR picker)
			var bLbl:TextField = makeText("BORDER", 9, 0xCBD5E1, true, false);
			bLbl.x = 12; bLbl.y = 159; box.addChild(bLbl);
			var isCustomBorder:Boolean = (curBorder != "none" && curBorder != "off" && curBorder != "" && curBorder != "black" && curBorder != "white");
			var borderOpts:Array = [
				{ label: "OFF", val: "none",  x: 94,  w: 34 },
				{ label: "BLK", val: "black", x: 131, w: 34 },
				{ label: "WHT", val: "white", x: 168, w: 36 }
			];
			for (var bi:int = 0; bi < borderOpts.length; bi++)
			{
				(function(opt:Object):void
				{
					var isAct:Boolean = (curBorder == String(opt.val));
					var bb:Sprite = makeButton(String(opt.label), Number(opt.w), 19, isAct ? m_theme.boxSel : m_theme.dark, 0xFFFFFF, isAct ? 0xFFFFFF : m_theme.border, function(e:MouseEvent):void
					{
						if (!mask) return;
						mask.border = String(opt.val);
						renderRecoloredSprites();
						openImageMaskPopup(rgbs);
					});
					bb.x = Number(opt.x); bb.y = 156;
					bb.alpha = mask ? 1.0 : 0.4;
					box.addChild(bb);
				})(borderOpts[bi]);
			};
			var customBorderRgb:uint = isCustomBorder ? (PaletteMakerUtils.coerceColorValue(curBorder.replace("#", "0x")) & 0xFFFFFF) : 0xFFCC00;
			var btnBorderColor:Sprite = makeButton("COL", 40, 19, isCustomBorder ? customBorderRgb : m_theme.dark, 0xFFFFFF, isCustomBorder ? 0xFFFFFF : m_theme.border, function(e:MouseEvent):void
			{
				if (!mask) return;
				openColorWheelPopup(false, { mask: mask, rgbs: rgbs });
			});
			btnBorderColor.x = 208; btnBorderColor.y = 156;
			btnBorderColor.alpha = mask ? 1.0 : 0.4;
			box.addChild(btnBorderColor);

			// Zoom row
			var zLbl:TextField = makeText("ZOOM", 9, 0xCBD5E1, true, false);
			zLbl.x = 12; zLbl.y = 183; box.addChild(zLbl);

			var btnZMinus:Sprite = makeButton("-", 24, 19, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void
			{
				if (!mask) return;
				var ns:Number = Math.max(0.5, Math.round((curScale - 0.25) * 100) / 100);
				mask.scale = ns;
				renderRecoloredSprites();
				openImageMaskPopup(rgbs);
			});
			btnZMinus.x = 94; btnZMinus.y = 180; btnZMinus.alpha = mask ? 1.0 : 0.4; box.addChild(btnZMinus);

			var zVal:TextField = makeText(curScale.toFixed(2) + "x", 9, 0xFFFFFF, true, false);
			zVal.x = 126; zVal.y = 183; zVal.alpha = mask ? 1.0 : 0.4; box.addChild(zVal);

			var btnZPlus:Sprite = makeButton("+", 24, 19, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void
			{
				if (!mask) return;
				var ns:Number = Math.min(3.0, Math.round((curScale + 0.25) * 100) / 100);
				mask.scale = ns;
				renderRecoloredSprites();
				openImageMaskPopup(rgbs);
			});
			btnZPlus.x = 164; btnZPlus.y = 180; btnZPlus.alpha = mask ? 1.0 : 0.4; box.addChild(btnZPlus);

			var btnDone:Sprite = makeButton("DONE", 68, 20, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				closeAllPopups();
				refreshRightPanel();
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
			});
			btnDone.x = 182; btnDone.y = 206; box.addChild(btnDone);
			m_popupLayer.addChild(pop);
		}

		private function exitFullscreenForPicker():void
		{
			try
			{
				var upCls:* = Ssf2.cls("com.masterwex.ane.upscaler.Upscaler");
				if (upCls && upCls.isActive())
				{
					upCls.stop();
				}
			}
			catch (eUp:*) {}
			try
			{
				if (stage && stage.displayState != "normal")
				{
					stage.displayState = "normal";
				}
			}
			catch (eFs:*) {}
		}

		private function browseTextureMaskImage(rgbs:Array):void
		{
			try
			{
				exitFullscreenForPicker();
				var picker:File = new File();
				picker.addEventListener(Event.SELECT, function(ev:Event):void
				{
					try
					{
						var srcFile:File = ev.target as File;
						if (!srcFile || !srcFile.exists) return;
						var texDir:File = TextureMaskRuntime.ensureTexturesFolder();
						var safeName:String = String(srcFile.name || "mask.png").replace(/[^A-Za-z0-9._-]/g, "_");
						var dstFile:File = texDir.resolvePath(safeName);
						var copiedNew:Boolean = false;
						if (srcFile.nativePath.toLowerCase() != dstFile.nativePath.toLowerCase())
						{
							srcFile.copyTo(dstFile, true);
							copiedNew = true;
						};
						if (copiedNew)
						{
							TextureMaskRuntime.invalidateTexture(safeName);
						};
						var hexCols:Array = [];
						for (var i:int = 0; i < rgbs.length; i++)
						{
							var c24:uint = uint(rgbs[i]) & 0xFFFFFF;
							var hStr:String = c24.toString(16).toUpperCase();
							while (hStr.length < 6) hStr = "0" + hStr;
							hexCols.push("0xFF" + hStr);
						};
						var idxNow:int = findTextureMaskIndexForRgbs(rgbs);
						var existing:Object = (idxNow >= 0) ? m_textureMasks[idxNow] : null;
						var newMask:Object = {
							"image": safeName,
							"colors": hexCols,
							"mode": existing ? String(existing.mode || "shaded") : "shaded",
							"detail": existing ? String(existing.detail || "pixel") : "pixel",
							"motion": existing ? String(existing.motion || "sprite") : "sprite",
							"fit": existing ? String(existing.fit || "cover") : "cover",
							"scale": (existing && existing.hasOwnProperty("scale")) ? Number(existing.scale) : 1.0
						};
						pushUndoSnapshot();
						if (idxNow >= 0) m_textureMasks[idxNow] = newMask;
						else m_textureMasks.push(newMask);
						TextureMaskRuntime.ensureLoaded(safeName, function(ok:Boolean):void
						{
							refreshRightPanel();
							renderRecoloredSprites();
							saveCurrentAsTempDraft();
							openImageMaskPopup(rgbs);
							if (ok) Ssf2.MultiplayerManager.notify("Image Mask loaded: " + safeName);
							else Ssf2.MultiplayerManager.notify("Could not decode image: " + safeName);
						});
					}
					catch (selErr:*)
					{
						Ssf2.MultiplayerManager.notify("Mask import failed: " + selErr);
					};
				});
				picker.browseForOpen("Select PNG/JPG/WebP Costume Mask", [new FileFilter("Images (*.png, *.jpg, *.webp)", "*.png;*.jpg;*.jpeg;*.webp")]);
			}
			catch (brErr:*)
			{
				Ssf2.MultiplayerManager.notify("File picker unavailable: " + brErr);
			};
		}

		private function onToggleIsolate(e:MouseEvent):void
		{
			m_isolateOn = !m_isolateOn;
			refreshActiveSwatchStrip();
			rebuildUniqueDisplayBitmaps();
			Ssf2.gameLog("[SimplePaletteView] isolate on=" + (m_isolateOn ? 1 : 0) + " mode=" + (m_paletteMode ? "palette" : "group"));
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function activeMemberRgbs():Array
		{
			if (m_paletteMode)
			{
				var members:Array = m_selectedSwatchOrder.concat();
				if (members.length == 0 && m_paletteFocusRgb >= 0)
				{
					members.push(uint(m_paletteFocusRgb) & 0x00FFFFFF);
				};
				return members;
			};
			return getSelectedGroupsMembers();
		}

		private function paletteColorsOnCrop(crop:Object):Array
		{
			if (!crop) return [];
			if (crop.paletteColors is Array) return crop.paletteColors as Array;
			var out:Array = [];
			var bd:BitmapData = crop.srcBd as BitmapData;
			if (!bd || !m_allPaletteColors) 
			{
				crop.paletteColors = out;
				return out;
			};
			var allow:Object = {};
			var p:int;
			for (p = 0; p < m_allPaletteColors.length; p++) allow[uint(m_allPaletteColors[p]) & 0x00FFFFFF] = true;
			var pix:Vector.<uint> = bd.getVector(bd.rect);
			var seen:Object = {};
			for (p = 0; p < pix.length; p++)
			{
				if (((pix[p] >>> 24) & 0xFF) == 0) continue;
				var rgb:uint = pix[p] & 0x00FFFFFF;
				if (allow[rgb] != true || seen[rgb] == true) continue;
				seen[rgb] = true;
				out.push(rgb);
			};
			crop.paletteColors = out;
			return out;
		}

		private function onToggleSameColorMode(e:MouseEvent):void
		{
			m_sameColorMode = !m_sameColorMode;
			m_sameAutoOn = false;
			refreshRightPanel();
			Ssf2.MultiplayerManager.notify(m_sameColorMode
				? "Same Color Mode ON (edits each color individually)"
				: "Same Color Mode OFF (shading relative to primary)");
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function bindPrimarySwatchClick(sw:Sprite, targetPrimRgb:uint):void
		{
			sw.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				if (m_paletteMode)
				{
					setPalettePrimaryColor(targetPrimRgb);
					return;
				};
				setGroupPrimaryColor(targetPrimRgb);
			});
		}

		private function onSwitchPrimaryClick(e:MouseEvent):void
		{
			if (m_paletteMode)
			{
				if (m_selectedSwatchOrder.length <= 1) return;
				var pPos:int = m_selectedSwatchOrder.indexOf(uint(m_paletteFocusRgb) & 0x00FFFFFF);
				var pNext:int = (pPos + 1) % m_selectedSwatchOrder.length;
				setPalettePrimaryColor(uint(m_selectedSwatchOrder[pNext]) & 0x00FFFFFF);
				return;
			};
			var g:Object = m_groups[m_selectedIdx];
			if (!g || !(g.members is Array) || g.members.length <= 1) return;
			var members:Array = g.members as Array;
			var curPrim:uint = uint(g.basePrim) & 0x00FFFFFF;
			var curIdx:int = -1;
			for (var i:int = 0; i < members.length; i++)
			{
				if ((uint(members[i]) & 0x00FFFFFF) == curPrim)
				{
					curIdx = i;
					break;
				};
			};
			var nextIdx:int = (curIdx + 1) % members.length;
			setGroupPrimaryColor(uint(members[nextIdx]) & 0x00FFFFFF);
		}

		private function setPalettePrimaryColor(newPrimRgb:uint):void
		{
			m_paletteFocusRgb = int(newPrimRgb & 0x00FFFFFF);
			if (!m_sameColorMode && m_paletteSelectionTinted && m_paletteAppliedTarget)
			{
				applyActiveColor(m_paletteAppliedTarget.r, m_paletteAppliedTarget.g, m_paletteAppliedTarget.b, m_paletteAppliedTarget.a);
			}
			else
			{
				syncSlidersFromSelected();
				refreshActiveSwatchStrip();
			};
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function addPaletteSwatchToSelection(baseRgb:uint):void
		{
			var rgb:uint = baseRgb & 0x00FFFFFF;
			if (m_selectedSwatches[rgb]) return;
			var wasEmpty:Boolean = (m_selectedSwatchOrder.length == 0);
			m_selectedSwatches[rgb] = true;
			m_selectedSwatchOrder.push(rgb);
			// First selected swatch becomes primary automatically
			if (wasEmpty || m_paletteFocusRgb < 0)
			{
				m_paletteFocusRgb = int(rgb);
			};
			// Only recolor newly added swatch right away if the active selection already had a color picked!
			if (!m_sameColorMode && m_paletteSelectionTinted && m_paletteAppliedTarget)
			{
				var aByte:uint = uint(Math.round((m_paletteAppliedTarget.a / 100.0) * 255));
				var prim:uint = (m_paletteFocusRgb >= 0) ? (uint(m_paletteFocusRgb) & 0x00FFFFFF) : rgb;
				var outRgb:uint = SimplePaletteData.transformRampColor(rgb, prim, m_paletteAppliedTarget.r, m_paletteAppliedTarget.g, m_paletteAppliedTarget.b);
				m_swatchOverrides[rgb] = (aByte << 24) | outRgb;
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
			};
		}

		private function removePaletteSwatchFromSelection(baseRgb:uint):void
		{
			var rgb:uint = baseRgb & 0x00FFFFFF;
			if (!m_selectedSwatches[rgb]) return;
			delete m_selectedSwatches[rgb];
			var idx:int = m_selectedSwatchOrder.indexOf(rgb);
			if (idx >= 0) m_selectedSwatchOrder.splice(idx, 1);
			if (m_selectedSwatchOrder.length == 0)
			{
				m_paletteFocusRgb = -1;
				m_paletteSelectionTinted = false;
				m_paletteAppliedTarget = null;
			}
			else if (m_paletteFocusRgb == int(rgb))
			{
				m_paletteFocusRgb = int(m_selectedSwatchOrder[0]);
			};
		}

		private function clearPaletteSelection():void
		{
			m_selectedSwatches = new Dictionary();
			m_selectedSwatchOrder = [];
			m_paletteFocusRgb = -1;
			m_paletteSelectionTinted = false;
			m_paletteAppliedTarget = null;
			m_lastPaletteClickIdx = -1;
		}

		private function setGroupPrimaryColor(newPrimRgb:uint):void
		{
			var g:Object = m_groups[m_selectedIdx];
			if (!g) return;
			if (String(g.id) == "hidden_colors")
			{
				// Single-color editing mode: just switch which hidden color is active without affecting other colors!
				g.basePrim = newPrimRgb;
				var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
				var curArgb:uint = (lut[newPrimRgb] !== undefined) ? uint(lut[newPrimRgb]) : (0xFF000000 | newPrimRgb);
				var hSt:Object = m_states[m_selectedIdx];
				hSt.r = (curArgb >> 16) & 0xFF;
				hSt.g = (curArgb >> 8) & 0xFF;
				hSt.b = curArgb & 0xFF;
				hSt.a = Math.round((((curArgb >>> 24) & 0xFF) / 255.0) * 100);
				syncSlidersFromSelected();
				refreshRightPanel();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (hErr:*) {};
				return;
			};
			pushUndoSnapshot();
			// Keep the group's active target color (st.r/g/b) and re-anchor it onto the new primary shade
			// so the entire shading ramp shifts relative to whichever swatch is now primary!
			g.basePrim = newPrimRgb;
			var st:Object = m_states[m_selectedIdx];
			st.editOrder = ++m_editSeq;
			var members:Array = g.members as Array;
			for (var i:int = 0; i < members.length; i++)
			{
				delete m_swatchOverrides[uint(members[i]) & 0x00FFFFFF];
			};
			syncSlidersFromSelected();
			refreshRightPanel();
			renderRecoloredSprites();
			saveCurrentAsTempDraft();
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function getSoloSpriteColorSet():Dictionary
		{
			if (m_soloUniqueIdx < 0 || !m_srcSheet || !m_uniqueBitmaps || m_soloUniqueIdx >= m_uniqueBitmaps.length)
			{
				return null;
			};
			if (m_soloColorSet && m_soloColorSetIdx == m_soloUniqueIdx)
			{
				return m_soloColorSet;
			};
			var entry:Object = m_uniqueBitmaps[m_soloUniqueIdx];
			var c:Object = entry ? entry.crop : null;
			if (!c) return null;
			var setDict:Dictionary = new Dictionary();
			var x0:int = Math.max(0, int(c.x));
			var y0:int = Math.max(0, int(c.y));
			var x1:int = Math.min(m_srcSheet.width, x0 + int(c.w));
			var y1:int = Math.min(m_srcSheet.height, y0 + int(c.h));
			for (var sy:int = y0; sy < y1; sy++)
			{
				for (var sx:int = x0; sx < x1; sx++)
				{
					var px:uint = m_srcSheet.getPixel32(sx, sy);
					if (((px >>> 24) & 0xFF) > 0)
					{
						setDict[px & 0x00FFFFFF] = true;
					};
				};
			};
			m_soloColorSetIdx = m_soloUniqueIdx;
			m_soloColorSet = setDict;
			return setDict;
		}

		private function getVisibleGroupIndices():Array
		{
			var showHidSprites:Boolean = SimplePaletteData.showHiddenColorSprites;
			var soloColors:Dictionary = getSoloSpriteColorSet();
			var vis:Array = [];
			var devOn:Boolean = SimplePaletteData.devMode;
			for (var i:int = 0; i < m_groups.length; i++)
			{
				if (!CustomColorsDev.includeGroup(devOn, m_hiddenIds[String(m_groups[i].id)] == true, m_groups[i].hiddenOnly == true, showHidSprites)) continue;
				if (!devOn && soloColors)
				{
					var members:Array = m_groups[i].members as Array;
					var hasAny:Boolean = false;
					for (var m:int = 0; m < members.length; m++)
					{
						if (soloColors[uint(members[m]) & 0x00FFFFFF])
						{
							hasAny = true;
							break;
						};
					};
					if (!hasAny) continue;
				};
				vis.push(i);
			};
			return vis;
		}

		private function countHiddenGroups():int
		{
			var n:int = 0;
			for (var i:int = 0; i < m_groups.length; i++)
			{
				if (m_hiddenIds[String(m_groups[i].id)]) n++;
			};
			return n;
		}

		private function refreshGroupRows():void
		{
			while (m_groupListLayer.numChildren > 0) m_groupListLayer.removeChildAt(0);

			var visIndices:Array = getVisibleGroupIndices();
			if (visIndices.length > 0 && visIndices.indexOf(m_selectedIdx) == -1)
			{
				m_selectedIdx = int(visIndices[0]);
			};

			var maskCount:int = m_textureMasks ? m_textureMasks.length : 0;
			var totalRows:int = visIndices.length + maskCount;
			var maxScroll:int = Math.max(0, totalRows - VISIBLE_GROUP_ROWS);
			if (m_scrollOffset < 0) m_scrollOffset = 0;
			if (m_scrollOffset > maxScroll) m_scrollOffset = maxScroll;

			for (var vis:int = 0; vis < VISIBLE_GROUP_ROWS; vis++)
			{
				var vPos:int = m_scrollOffset + vis;
				if (vPos >= totalRows) break;
				if (vPos >= visIndices.length)
				{
					var mIdx:int = vPos - visIndices.length;
					var mRow:Sprite = buildMaskGroupRow(mIdx, vis * (GROUP_ROW_H + GROUP_ROW_GAP));
					if (mRow) m_groupListLayer.addChild(mRow);
					continue;
				};
				var idx:int = int(visIndices[vPos]);
				var g:Object = m_groups[idx];
				var st:Object = m_states[idx];
				var isSel:Boolean = isGroupSelected(idx);
				var isCustom:Boolean = (g.custom == true);
				var swCol:uint = ((st.r & 0xFF) << 16) | ((st.g & 0xFF) << 8) | (st.b & 0xFF);
				var swAlpha:Number = st.a / 100.0;

				var row:Sprite = new Sprite();
				row.y = vis * (GROUP_ROW_H + GROUP_ROW_GAP);
				row.buttonMode = true;
				row.useHandCursor = true;

				var boxBg:Shape = new Shape();
				drawGroupBox(boxBg, isSel ? m_theme.boxSel : m_theme.box, isSel);
				row.addChild(boxBg);

				var dispGrpName:String = String(g.name).toUpperCase() + (g.hiddenOnly == true ? " *" : "");
				var nameTf:TextField = makeText(dispGrpName, 9, 0xFFFFFF, true, true);
				if (nameTf.width > 122)
				{
					nameTf = makeText(dispGrpName, 8, 0xFFFFFF, true, true);
				};
				if (nameTf.width > 122)
				{
					nameTf.scaleX = 122 / nameTf.width;
				};
				nameTf.x = 8;
				nameTf.y = Math.round((GROUP_ROW_H - nameTf.height) * 0.5);
				row.addChild(nameTf);

				var isFxRow:Boolean = (g.isFxGroup == true);
				var fxActive:Boolean = isFxRow && (int(st.editOrder) > 0) && (int(st.a) > 0);
				var dispSwCol:uint = (isFxRow && !fxActive) ? 0x263244 : swCol;
				var dispSwAlpha:Number = (isFxRow && !fxActive) ? 1.0 : swAlpha;

				// Right 1: Color swatch box
				var swBox:Shape = new Shape();
				swBox.graphics.beginFill(0x161E29, 1);
				swBox.graphics.drawRoundRect(134, 3, 18, 18, 2, 2);
				swBox.graphics.endFill();
				swBox.graphics.beginFill(dispSwCol, dispSwAlpha);
				swBox.graphics.lineStyle(1.5, 0x000000, 1);
				swBox.graphics.drawRoundRect(134, 3, 18, 18, 2, 2);
				swBox.graphics.endFill();
				row.addChild(swBox);

				// Right 2: Matching color box with white outlined numbers
				var numBox:Shape = new Shape();
				numBox.graphics.beginFill(0x161E29, 1);
				numBox.graphics.drawRoundRect(156, 3, 86, 18, 3, 3);
				numBox.graphics.endFill();
				numBox.graphics.beginFill(dispSwCol, dispSwAlpha);
				numBox.graphics.lineStyle(1.5, 0x000000, 1);
				numBox.graphics.drawRoundRect(156, 3, 86, 18, 3, 3);
				numBox.graphics.endFill();
				row.addChild(numBox);

				var readout:String;
				if (isFxRow && !fxActive)
				{
					readout = "DEFAULT";
				}
				else if (m_sliderMode == "rgb")
				{
					readout = st.r + ", " + st.g + ", " + st.b;
					if (st.a < 100) readout += " " + st.a + "%";
				}
				else
				{
					var hsv:Object = SimplePaletteData.rgbToHsv(st.r, st.g, st.b);
					readout = hsv.h + "°, " + hsv.s + "%, " + hsv.v + "%";
					if (st.a < 100) readout += " " + st.a + "%";
				};

				var valTf:TextField = makeText(readout, 8, 0xFFFFFF, true, true);
				valTf.x = 156 + Math.round((86 - valTf.width) * 0.5);
				valTf.y = 5;
				row.addChild(valTf);

				// Hover actions overlay: Custom groups get EDIT / HIDE / DEL; Default & Attack FX groups cannot be hidden
				var hoverBar:Sprite = new Sprite();
				hoverBar.visible = false;
				if (!isFxRow && CustomColorsDev.canEditGroup(SimplePaletteData.devMode, isCustom))
				{
					var hx:Number = 132;
					var eBtn:Sprite = makeMiniActionBtn("EDIT", 34, 0x1E3A5F, idx, onEditCustomGroupRow);
					eBtn.x = hx; eBtn.y = 4; hoverBar.addChild(eBtn);
					if (isCustom || SimplePaletteData.devMode)
					{
						var hBtnC:Sprite = makeMiniActionBtn("HIDE", 34, 0x3A3A1E, idx, onHideGroupRow);
						hBtnC.x = hx + 36; hBtnC.y = 4; hoverBar.addChild(hBtnC);
					};
					if (isCustom)
					{
						var dBtn:Sprite = makeMiniActionBtn("DEL", 34, 0x6B1C1C, idx, onDeleteCustomGroupRow);
						dBtn.x = hx + 72; dBtn.y = 4; hoverBar.addChild(dBtn);
					};
				};
				row.addChild(hoverBar);

				bindGroupRowEvents(row, boxBg, hoverBar, idx, isSel);
				m_groupListLayer.addChild(row);
			};

			updateScrollThumb(m_scrollOffset, maxScroll, VISIBLE_GROUP_ROWS, totalRows);
		}

		private function buildMaskGroupRow(maskIdx:int, rowY:Number):Sprite
		{
			if (!m_textureMasks || maskIdx < 0 || maskIdx >= m_textureMasks.length) return null;
			var mask:Object = m_textureMasks[maskIdx];
			if (!mask) return null;

			var row:Sprite = new Sprite();
			row.y = rowY;
			row.buttonMode = true;
			row.useHandCursor = true;

			var boxBg:Shape = new Shape();
			drawGroupBox(boxBg, m_theme.box, false);
			row.addChild(boxBg);

			var rawName:String = String(mask.image || "mask").replace(/\.[^.]+$/, "");
			var dispName:String = "MASK: " + rawName.toUpperCase();
			var nameTf:TextField = makeText(dispName, 9, 0xFFE680, true, true);
			if (nameTf.width > 122)
			{
				nameTf = makeText(dispName, 8, 0xFFE680, true, true);
			};
			if (nameTf.width > 122)
			{
				nameTf.scaleX = 122 / nameTf.width;
			};
			nameTf.x = 8;
			nameTf.y = Math.round((GROUP_ROW_H - nameTf.height) * 0.5);
			row.addChild(nameTf);

			// Mini 18x18 thumbnail in the swatch slot
			var thumbBg:Shape = new Shape();
			thumbBg.graphics.beginFill(0x0B0E14, 1);
			thumbBg.graphics.lineStyle(1.5, 0x000000, 1);
			thumbBg.graphics.drawRoundRect(134, 3, 18, 18, 2, 2);
			thumbBg.graphics.endFill();
			row.addChild(thumbBg);

			var tEntry:Object = mask.image ? TextureMaskRuntime.getTextureEntry(String(mask.image)) : null;
			if (tEntry && tEntry.bd)
			{
				var tBmp:Bitmap = new Bitmap(tEntry.bd as BitmapData);
				var ts:Number = Math.min(16.0 / tBmp.width, 16.0 / tBmp.height);
				tBmp.scaleX = ts;
				tBmp.scaleY = ts;
				tBmp.x = 135 + Math.round((16 - tBmp.width) * 0.5);
				tBmp.y = 4 + Math.round((16 - tBmp.height) * 0.5);
				row.addChild(tBmp);
			};

			// Status pill (mode + color count)
			var numBox:Shape = new Shape();
			numBox.graphics.beginFill(0x1E293B, 0.95);
			numBox.graphics.lineStyle(1.5, 0x000000, 1);
			numBox.graphics.drawRoundRect(156, 3, 86, 18, 3, 3);
			numBox.graphics.endFill();
			row.addChild(numBox);

			var isEnabled:Boolean = (mask.enabled !== false);
			var colCount:int = (mask.colors is Array) ? (mask.colors as Array).length : 0;
			var tag:String = !isEnabled ? "OFF" : ((String(mask.motion || "sprite") == "chowder") ? "CHOWDER" : String(mask.mode || "shaded").toUpperCase());
			var valTf:TextField = makeText(tag + " (" + colCount + ")", 8, isEnabled ? 0xFFFFFF : 0x94A3B8, true, true);
			valTf.x = 156 + Math.round((86 - valTf.width) * 0.5);
			valTf.y = 5;
			row.addChild(valTf);
			if (!isEnabled)
			{
				nameTf.alpha = 0.55;
			};

			// Hover actions: ON/OFF + EDIT + DEL
			var hoverBar:Sprite = new Sprite();
			hoverBar.visible = false;
			var tBtn:Sprite = makeMiniActionBtn(isEnabled ? "OFF" : "ON", 30, isEnabled ? 0x3A3F4B : 0x1E5E36, maskIdx, onToggleMaskRow);
			tBtn.x = 132; tBtn.y = 4; hoverBar.addChild(tBtn);
			var eBtn:Sprite = makeMiniActionBtn("EDIT", 38, 0x1E3A5F, maskIdx, onEditMaskRow);
			eBtn.x = 164; eBtn.y = 4; hoverBar.addChild(eBtn);
			var dBtn:Sprite = makeMiniActionBtn("DEL", 36, 0x6B1C1C, maskIdx, onDeleteMaskRow);
			dBtn.x = 204; dBtn.y = 4; hoverBar.addChild(dBtn);
			row.addChild(hoverBar);

			row.addEventListener(MouseEvent.ROLL_OVER, function(ev:MouseEvent):void
			{
				drawGroupBox(boxBg, m_theme.boxHover, false);
				hoverBar.visible = true;
			});
			row.addEventListener(MouseEvent.ROLL_OUT, function(ev:MouseEvent):void
			{
				drawGroupBox(boxBg, m_theme.box, false);
				hoverBar.visible = false;
			});
			row.addEventListener(MouseEvent.CLICK, function(ev:MouseEvent):void
			{
				onEditMaskRow(maskIdx);
			});
			return row;
		}

		private function onToggleMaskRow(maskIdx:int):void
		{
			if (!m_textureMasks || maskIdx < 0 || maskIdx >= m_textureMasks.length) return;
			var mask:Object = m_textureMasks[maskIdx];
			if (!mask) return;
			pushUndoSnapshot();
			mask.enabled = !(mask.enabled !== false);
			refreshRightPanel();
			renderRecoloredSprites();
			saveCurrentAsTempDraft();
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function onEditMaskRow(maskIdx:int):void
		{
			if (!m_textureMasks || maskIdx < 0 || maskIdx >= m_textureMasks.length) return;
			var mask:Object = m_textureMasks[maskIdx];
			if (!mask || !(mask.colors is Array)) return;
			var rgbs:Array = [];
			var cols:Array = mask.colors as Array;
			for (var i:int = 0; i < cols.length; i++)
			{
				rgbs.push(PaletteMakerUtils.coerceColorValue(cols[i]) & 0xFFFFFF);
			};
			if (rgbs.length > 0)
			{
				openImageMaskPopup(rgbs);
			};
		}

		private function onDeleteMaskRow(maskIdx:int):void
		{
			if (!m_textureMasks || maskIdx < 0 || maskIdx >= m_textureMasks.length) return;
			pushUndoSnapshot();
			m_textureMasks.splice(maskIdx, 1);
			refreshRightPanel();
			renderRecoloredSprites();
			saveCurrentAsTempDraft();
			Ssf2.MultiplayerManager.notify("Image Mask removed");
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (err:*) {};
		}

		private function removeMasksForRgbs(rgbs:Array):void
		{
			if (!m_textureMasks || m_textureMasks.length == 0 || !rgbs || rgbs.length == 0) return;
			var activeSet:Object = {};
			for (var i:int = 0; i < rgbs.length; i++)
			{
				activeSet[uint(rgbs[i]) & 0xFFFFFF] = true;
			};
			var mi:int = m_textureMasks.length - 1;
			while (mi >= 0)
			{
				var m:Object = m_textureMasks[mi];
				var hit:Boolean = false;
				if (m && m.colors is Array)
				{
					var cols:Array = m.colors as Array;
					for (var ci:int = 0; ci < cols.length; ci++)
					{
						if (activeSet[PaletteMakerUtils.coerceColorValue(cols[ci]) & 0xFFFFFF])
						{
							hit = true;
							break;
						};
					};
				};
				if (hit) m_textureMasks.splice(mi, 1);
				mi--;
			};
		}

		private function makeMiniActionBtn(label:String, w:Number, bg:uint, groupIdx:int, handler:Function):Sprite
		{
			var b:Sprite = new Sprite();
			b.buttonMode = true;
			b.useHandCursor = true;
			b.graphics.beginFill(bg, 0.96);
			b.graphics.lineStyle(1, 0x000000, 1);
			b.graphics.drawRoundRect(0, 0, w, 16, 3, 3);
			b.graphics.endFill();
			b.graphics.lineStyle(1, 0xFFFFFF, 0.55);
			b.graphics.drawRoundRect(1, 1, w - 2, 14, 2, 2);
			var tf:TextField = makeText(label, 8, 0xFFFFFF, true, true);
			tf.x = Math.round((w - tf.width) * 0.5);
			tf.y = 1;
			b.addChild(tf);
			b.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				handler(groupIdx);
			});
			return b;
		}

		private function onHideGroupRow(idx:int):void
		{
			if (idx < 0 || idx >= m_groups.length) return;
			var g:Object = m_groups[idx];
			var gid:String = String(g.id);
			m_hiddenIds[gid] = true;
			SimplePaletteData.setGroupHidden(m_statsName, gid, true);
			refreshRightPanel();
			Ssf2.MultiplayerManager.notify("Hid \"" + g.name + "\" (restore anytime in PROFILE)");
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (err:*) {};
		}

		private function onDeleteCustomGroupRow(idx:int):void
		{
			if (idx < 0 || idx >= m_groups.length) return;
			var g:Object = m_groups[idx];
			if (g.custom != true) return;
			var gName:String = String(g.name);
			closeAllPopups();
			var pop:Sprite = createModalBackdrop();
			var box:Sprite = createModalPanel(276, 108);
			pop.addChild(box);

			var title:TextField = makeText("DELETE CUSTOM GROUP", 10, 0xFF8A8A, true, true);
			title.x = 12; title.y = 8; box.addChild(title);

			var msg:TextField = makeText("Delete \"" + gName + "\"? Are you sure?", 9, 0xFFFFFF, true, true);
			msg.x = 12; msg.y = 38; box.addChild(msg);

			var delBtn:Sprite = makeButton("DELETE", 96, 22, 0x8F1D1D, 0xFFFFFF, 0xFF8A8A, function(e:MouseEvent):void
			{
				closeAllPopups();
				confirmDeleteCustomGroup(idx);
			});
			delBtn.x = 12; delBtn.y = 74; box.addChild(delBtn);

			var cancelBtn:Sprite = makeButton("CANCEL", 84, 22, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void
			{
				closeAllPopups();
			});
			cancelBtn.x = 180; cancelBtn.y = 74; box.addChild(cancelBtn);

			m_profilePopup = pop;
			m_popupLayer.addChild(pop);
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function confirmDeleteCustomGroup(idx:int):void
		{
			if (idx < 0 || idx >= m_groups.length) return;
			var g:Object = m_groups[idx];
			if (g.custom != true) return;
			var gid:String = String(g.id);
			var gName:String = String(g.name);
			SimplePaletteData.deleteCustomGroup(m_statsName, gid);
			delete m_hiddenIds[gid];
			m_groups.splice(idx, 1);
			autosaveExpansionGroups();
			m_states.splice(idx, 1);
			if (m_selectedIdx >= m_groups.length) m_selectedIdx = Math.max(0, m_groups.length - 1);
			m_selectedGroups = new Dictionary();
			m_selectedGroups[m_selectedIdx] = true;
			syncSlidersFromSelected();
			refreshRightPanel();
			renderRecoloredSprites();
			saveCurrentAsTempDraft();
			Ssf2.MultiplayerManager.notify("Deleted custom group \"" + gName + "\"");
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (err:*) {};
		}

		private function onEditCustomGroupRow(idx:int):void
		{
			if (idx < 0 || idx >= m_groups.length) return;
			var g:Object = m_groups[idx];
			if (!CustomColorsDev.canEditGroup(SimplePaletteData.devMode, g.custom == true)) return;
			openEditCustomGroupPopup(idx);
		}

		private function openEditCustomGroupPopup(idx:int):void
		{
			closeAllPopups();
			var g:Object = m_groups[idx];
			var pop:Sprite = createModalBackdrop();
			var box:Sprite = createModalPanel(276, 124);
			pop.addChild(box);

			var title:TextField = makeText(g.custom == true ? "EDIT CUSTOM GROUP" : "EDIT GROUP", 10, 0xFFFFFF, true, true);
			title.x = 12; title.y = 10; box.addChild(title);

			var inpBg:Shape = new Shape();
			inpBg.graphics.beginFill(0x061408, 0.95);
			inpBg.graphics.lineStyle(1, m_theme.accent, 0.9);
			inpBg.graphics.drawRoundRect(12, 34, 252, 24, 4, 4);
			inpBg.graphics.endFill();
			box.addChild(inpBg);

			var inp:TextField = new TextField();
			inp.type = TextFieldType.INPUT;
			inp.defaultTextFormat = new TextFormat("_sans", 11, 0xFFFFFF, true);
			inp.filters = [makeOutlineFilter()];
			inp.text = String(g.name);
			inp.x = 18; inp.y = 38; inp.width = 240; inp.height = 18; inp.maxChars = 22;
			box.addChild(inp);

			var swBtn:Sprite = makeButton("EDIT SWATCHES", 96, 22, m_theme.box, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				var trimmed:String = PaletteMakerUtils.trimString(inp.text);
				if (trimmed && trimmed.length > 0)
				{
					g.name = trimmed;
					persistGroupEdit(g, trimmed, null);
				};
				m_editingCustomGroupId = String(g.id);
				m_selectedSwatches = new Dictionary();
				var members:Array = g.members as Array;
				for (var m:int = 0; m < members.length; m++)
				{
					m_selectedSwatches[uint(members[m]) & 0x00FFFFFF] = true;
				};
				closeAllPopups();
				m_paletteMode = true;
				var tf:TextField = m_paletteModeBtn.getChildByName("lbl") as TextField;
				if (tf) { tf.text = "GROUPS"; tf.x = Math.round((84 - tf.width) * 0.5); };
				var ngTf:TextField = m_newGroupBtn.getChildByName("lbl") as TextField;
				if (ngTf) { ngTf.text = "SAVE GROUP"; ngTf.x = Math.round((84 - ngTf.width) * 0.5); };
				refreshRightPanel();
				Ssf2.MultiplayerManager.notify("Adjust swatches, then click SAVE GROUP!");
			});
			swBtn.x = 12; swBtn.y = 88; box.addChild(swBtn);

			var saveBtn:Sprite = makeButton("RENAME", 74, 22, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				var trimmed:String = PaletteMakerUtils.trimString(inp.text);
				if (trimmed && trimmed.length > 0)
				{
					g.name = trimmed;
					persistGroupEdit(g, trimmed, null);
					refreshRightPanel();
					Ssf2.MultiplayerManager.notify("Renamed group to \"" + trimmed + "\"");
				};
				closeAllPopups();
			});
			saveBtn.x = 190; saveBtn.y = 88; box.addChild(saveBtn);

			var cancelBtn:Sprite = makeButton("CANCEL", 66, 22, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void { closeAllPopups(); });
			cancelBtn.x = 118; cancelBtn.y = 88; box.addChild(cancelBtn);

			m_newGroupPopup = pop;
			m_popupLayer.addChild(pop);
			if (stage) stage.focus = inp;
		}

		/** Return m_allPaletteColors sorted cleanly in rainbow order (Red -> Orange -> Yellow -> Green -> Cyan -> Blue -> Purple -> Pink -> White/Gray/Black). */
		private function getColorSortedPalette():Array
		{
			var baseMap:Dictionary = m_baseTemplate ? SimplePaletteData.extractExactSwatchMap(m_baseTemplate) : null;
			var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
			var items:Array = [];
			for (var i:int = 0; i < m_allPaletteColors.length; i++)
			{
				var baseRgb:uint = uint(m_allPaletteColors[i]) & 0x00FFFFFF;
				var dispRgb:uint = baseRgb;
				if (baseMap && baseMap[baseRgb] !== undefined)
				{
					dispRgb = uint(baseMap[baseRgb]) & 0x00FFFFFF;
				}
				else if (lut && lut[baseRgb] !== undefined)
				{
					dispRgb = uint(lut[baseRgb]) & 0x00FFFFFF;
				};
				var hsv:Object = SimplePaletteData.rgbToHsv((dispRgb >> 16) & 0xFF, (dispRgb >> 8) & 0xFF, dispRgb & 0xFF);
				var isNeutral:Boolean = (hsv.s < 14 || hsv.v < 14);
				var hBand:int = isNeutral ? 999 : int(((hsv.h + 10) % 360) / 15); // 24 tight 15-deg rainbow bands
				items.push({ rgb: baseRgb, neutral: isNeutral ? 1 : 0, band: hBand, h: hsv.h, s: hsv.s, v: hsv.v });
			};
			items.sort(function(a:Object, b:Object):int
			{
				if (a.neutral != b.neutral) return (a.neutral < b.neutral) ? -1 : 1;
				if (a.neutral == 1)
				{
					// White -> Light Gray -> Dark Gray -> Black
					if (a.v != b.v) return (a.v > b.v) ? -1 : 1;
					return 0;
				};
				if (a.band != b.band) return (a.band < b.band) ? -1 : 1;
				if (a.v != b.v) return (a.v > b.v) ? -1 : 1;
				if (a.s != b.s) return (a.s > b.s) ? -1 : 1;
				return (a.h < b.h) ? -1 : 1;
			});
			var out:Array = [];
			for (i = 0; i < items.length; i++) out.push(uint(items[i].rgb));
			return out;
		}

		private function refreshPaletteGrid():void
		{
			var keepSearch:TextField = (m_paletteSearchInput && m_paletteSearchInput.parent == m_groupListLayer) ? m_paletteSearchInput : null;
			for (var rm:int = m_groupListLayer.numChildren - 1; rm >= 0; rm--)
			{
				var ch:DisplayObject = m_groupListLayer.getChildAt(rm);
				if (ch != keepSearch) m_groupListLayer.removeChildAt(rm);
			};

			// Container card behind swatches
			var bg:Shape = new Shape();
			bg.graphics.beginFill(m_theme.barBot, 0.92);
			bg.graphics.lineStyle(1.5, 0x000000, 1);
			bg.graphics.drawRoundRect(0, 0, 246, 198, 5, 5);
			bg.graphics.endFill();
			bg.graphics.lineStyle(1, m_theme.accent, 0.65);
			bg.graphics.drawRoundRect(1, 1, 244, 196, 4, 4);
			m_groupListLayer.addChild(bg);

			var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
			var baseOrigMap:Dictionary = m_baseTemplate ? SimplePaletteData.extractExactSwatchMap(m_baseTemplate) : null;
			var fullDispList:Array = getColorSortedPalette();
			var dispList:Array = fullDispList;
			var searchNorm:String = m_paletteSearchQuery ? m_paletteSearchQuery.replace(/[^0-9A-Fa-f]/g, "").toUpperCase() : "";
			if (searchNorm.length > 0)
			{
				dispList = [];
				for (var fi:int = 0; fi < fullDispList.length; fi++)
				{
					var fBase:uint = uint(fullDispList[fi]) & 0x00FFFFFF;
					var fOrig:uint = (baseOrigMap && baseOrigMap[fBase] !== undefined) ? (uint(baseOrigMap[fBase]) & 0x00FFFFFF) : fBase;
					var fDisp:uint = (lut[fBase] !== undefined) ? (uint(lut[fBase]) & 0x00FFFFFF) : fBase;
					var hBase:String = HsvWheel.formatHex(fBase).substr(1).toUpperCase();
					var hOrig:String = HsvWheel.formatHex(fOrig).substr(1).toUpperCase();
					var hDisp:String = HsvWheel.formatHex(fDisp).substr(1).toUpperCase();
					if (hBase.indexOf(searchNorm) >= 0 || hOrig.indexOf(searchNorm) >= 0 || hDisp.indexOf(searchNorm) >= 0)
					{
						dispList.push(fBase);
					};
				};
			};
			var cols:int = 10;
			var visRows:int = 7;
			var totalRows:int = Math.ceil(dispList.length / cols);
			var maxScroll:int = Math.max(0, totalRows - visRows);
			if (m_paletteScrollRow < 0) m_paletteScrollRow = 0;
			if (m_paletteScrollRow > maxScroll) m_paletteScrollRow = maxScroll;

			var selCount:int = countSelectedSwatches();
			var hint:TextField = makeText("PAL (" + selCount + ")", 8, 0xFFFFFF, true, true);
			hint.x = 6;
			hint.y = 4;
			m_groupListLayer.addChild(hint);

			var hadSearchFocus:Boolean = (stage != null && m_paletteSearchInput != null && stage.focus == m_paletteSearchInput);
			var sBg:Shape = new Shape();
			sBg.graphics.beginFill(0x0B1018, 0.95);
			sBg.graphics.lineStyle(1, (hadSearchFocus || searchNorm.length > 0) ? m_theme.accent : m_theme.border, 0.9);
			sBg.graphics.drawRoundRect(74, 3, 66, 14, 3, 3);
			sBg.graphics.endFill();
			m_groupListLayer.addChild(sBg);

			var sPh:TextField = makeText("#HEX", 8, 0x6B7280, true, false);
			sPh.x = 78;
			sPh.y = 3;
			sPh.mouseEnabled = false;
			sPh.visible = (m_paletteSearchQuery.length == 0 && !hadSearchFocus);
			m_paletteSearchPh = sPh;
			m_groupListLayer.addChild(sPh);

			if (!keepSearch)
			{
				var sInp:TextField = new TextField();
				sInp.type = TextFieldType.INPUT;
				sInp.selectable = true;
				sInp.x = 77;
				sInp.y = 2;
				sInp.width = 60;
				sInp.height = 15;
				sInp.maxChars = 7;
				sInp.restrict = "#0-9A-Fa-f";
				var sFmt:TextFormat = new TextFormat("Arial", 8.5, 0xFFFFFF, true);
				sInp.defaultTextFormat = sFmt;
				sInp.text = m_paletteSearchQuery;
				sInp.addEventListener(Event.CHANGE, function(ce:Event):void
				{
					m_paletteSearchQuery = sInp.text;
					m_paletteScrollRow = 0;
					if (m_paletteSearchPh) m_paletteSearchPh.visible = false;
					refreshPaletteGrid();
				});
				sInp.addEventListener(FocusEvent.FOCUS_IN, function(fe:FocusEvent):void
				{
					if (m_paletteSearchPh) m_paletteSearchPh.visible = false;
				});
				sInp.addEventListener(FocusEvent.FOCUS_OUT, function(fe:FocusEvent):void
				{
					if (m_paletteSearchPh) m_paletteSearchPh.visible = (m_paletteSearchQuery.length == 0);
				});
				m_paletteSearchInput = sInp;
				m_groupListLayer.addChild(sInp);
			}
			else
			{
				if (keepSearch.text != m_paletteSearchQuery) keepSearch.text = m_paletteSearchQuery;
				m_groupListLayer.setChildIndex(keepSearch, m_groupListLayer.numChildren - 1);
			};

			var allBtn:Sprite = makeButton("ALL", 26, 14, m_theme.dark, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				for (var ai:int = 0; ai < dispList.length; ai++)
				{
					addPaletteSwatchToSelection(uint(dispList[ai]));
				};
				syncSlidersFromSelected();
				refreshRightPanel();
			});
			allBtn.x = 144; allBtn.y = 3;
			m_groupListLayer.addChild(allBtn);

			var noneBtn:Sprite = makeButton("NONE", 34, 14, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void
			{
				clearPaletteSelection();
				syncSlidersFromSelected();
				refreshRightPanel();
			});
			noneBtn.x = 172; noneBtn.y = 3;
			m_groupListLayer.addChild(noneBtn);

			var invBtn:Sprite = makeButton("INV", 32, 14, m_theme.dark, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				var prevSel:Dictionary = m_selectedSwatches;
				clearPaletteSelection();
				for (var ii:int = 0; ii < dispList.length; ii++)
				{
					var cRgb:uint = uint(dispList[ii]) & 0x00FFFFFF;
					if (!prevSel[cRgb])
					{
						addPaletteSwatchToSelection(cRgb);
					};
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});
			invBtn.x = 208; invBtn.y = 3;
			m_groupListLayer.addChild(invBtn);

			var cellSz:Number = 20;
			var gap:Number = 3;
			for (var r:int = 0; r < visRows; r++)
			{
				var rowIdx:int = m_paletteScrollRow + r;
				for (var c:int = 0; c < cols; c++)
				{
					var i:int = rowIdx * cols + c;
					if (i >= dispList.length) break;
					var baseRgb:uint = uint(dispList[i]);
					var origArgb:uint = (baseOrigMap && baseOrigMap[baseRgb] !== undefined) ? uint(baseOrigMap[baseRgb]) : (0xFF000000 | baseRgb);
					var origRgb:uint = origArgb & 0x00FFFFFF;
					var origAlpha:Number = ((origArgb >>> 24) & 0xFF) / 255.0;
					var dispArgb:uint = (lut[baseRgb] !== undefined) ? uint(lut[baseRgb]) : (0xFF000000 | baseRgb);
					var dispRgb:uint = dispArgb & 0x00FFFFFF;
					var dispAlpha:Number = ((dispArgb >>> 24) & 0xFF) / 255.0;
					var isChanged:Boolean = (dispArgb != origArgb);
					var isSel:Boolean = m_selectedSwatches[baseRgb] == true;
					var isSpriteHover:Boolean = (m_hoverBaseRgb >= 0 && uint(m_hoverBaseRgb) == baseRgb);

					var sw:Sprite = new Sprite();
					sw.x = 8 + c * (cellSz + gap);
					sw.y = 20 + r * (cellSz + gap);
					sw.buttonMode = true;
					sw.useHandCursor = true;
					sw.graphics.beginFill(0x161E29, 1);
					sw.graphics.drawRoundRect(0, 0, cellSz, cellSz, 3, 3);
					sw.graphics.endFill();
					if (isChanged)
					{
						// Before (left half) -> After (right half) split for changed colors!
						var halfW:Number = cellSz * 0.5;
						sw.graphics.beginFill(origRgb, origAlpha);
						sw.graphics.drawRect(1, 1, halfW - 1, cellSz - 2);
						sw.graphics.endFill();
						sw.graphics.beginFill(dispRgb, dispAlpha);
						sw.graphics.drawRect(halfW, 1, halfW - 1, cellSz - 2);
						sw.graphics.endFill();
						sw.graphics.lineStyle(1, 0x000000, 0.55);
						sw.graphics.moveTo(halfW, 1);
						sw.graphics.lineTo(halfW, cellSz - 1);
						sw.graphics.lineStyle(isSpriteHover ? 2 : (isSel ? 2 : 1), isSpriteHover ? 0xFFCC00 : (isSel ? 0xFFFFFF : 0x000000), 1);
						sw.graphics.drawRoundRect(0, 0, cellSz, cellSz, 3, 3);
					}
					else
					{
						sw.graphics.beginFill(dispRgb, dispAlpha);
						sw.graphics.lineStyle(isSpriteHover ? 2 : (isSel ? 2 : 1), isSpriteHover ? 0xFFCC00 : (isSel ? 0xFFFFFF : 0x000000), 1);
						sw.graphics.drawRoundRect(0, 0, cellSz, cellSz, 3, 3);
						sw.graphics.endFill();
					};
					if (isSpriteHover)
					{
						sw.graphics.lineStyle(1.5, 0xFFFFFF, 1);
						sw.graphics.drawRoundRect(-1.5, -1.5, cellSz + 3, cellSz + 3, 4, 4);
					}
					else if (isSel)
					{
						sw.graphics.lineStyle(1, m_theme.accent, 1);
						sw.graphics.drawRoundRect(-1, -1, cellSz + 2, cellSz + 2, 3, 3);
					};
					bindSwatchEvents(sw, baseRgb, i);
					m_groupListLayer.addChild(sw);
				};
			};

			updateScrollThumb(m_paletteScrollRow, maxScroll, visRows, totalRows);
		}

		private function bindSwatchEvents(sw:Sprite, baseRgb:uint, idx:int):void
		{
			sw.addEventListener(MouseEvent.MOUSE_DOWN, function(e:MouseEvent):void
			{
				if (e.shiftKey && m_lastPaletteClickIdx >= 0)
				{
					var dispListRef:Array = getColorSortedPalette();
					var a:int = Math.min(m_lastPaletteClickIdx, idx);
					var b:int = Math.max(m_lastPaletteClickIdx, idx);
					for (var k:int = a; k <= b; k++)
					{
						if (k >= 0 && k < dispListRef.length) addPaletteSwatchToSelection(uint(dispListRef[k]));
					};
					m_swatchDragMode = 1;
				}
				else if (m_selectedSwatches[baseRgb])
				{
					removePaletteSwatchFromSelection(baseRgb);
					m_swatchDragMode = -1;
				}
				else
				{
					addPaletteSwatchToSelection(baseRgb);
					m_swatchDragMode = 1;
				};
				m_lastPaletteClickIdx = idx;
				syncSlidersFromSelected();
				refreshRightPanel();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});
			sw.addEventListener(MouseEvent.ROLL_OVER, function(e:MouseEvent):void
			{
				m_hoverPaletteSwatchRgb = int(baseRgb);
				renderRecoloredSprites();
				if (m_swatchDragMode == 0 || !e.buttonDown) return;
				if (m_swatchDragMode == 1)
				{
					if (!m_selectedSwatches[baseRgb])
					{
						addPaletteSwatchToSelection(baseRgb);
						syncSlidersFromSelected();
						refreshRightPanel();
					};
				}
				else if (m_swatchDragMode == -1)
				{
					if (m_selectedSwatches[baseRgb])
					{
						removePaletteSwatchFromSelection(baseRgb);
						syncSlidersFromSelected();
						refreshRightPanel();
					};
				};
			});
			sw.addEventListener(MouseEvent.ROLL_OUT, function(e:MouseEvent):void
			{
				if (m_hoverPaletteSwatchRgb == int(baseRgb))
				{
					m_hoverPaletteSwatchRgb = -1;
					renderRecoloredSprites();
				};
			});
		}

		private function countSelectedSwatches():int
		{
			var n:int = 0;
			for (var k:* in m_selectedSwatches) { if (m_selectedSwatches[k]) n++; };
			return n;
		}

		private function updateScrollThumb(offset:int, maxScroll:int, visible:int, total:int):void
		{
			m_groupScrollThumb.graphics.clear();
			var trackH:Number = 198;
			var thumbH:Number = Math.max(24, trackH * (visible / Math.max(1, total)));
			var thumbY:Number = (maxScroll > 0) ? ((offset / maxScroll) * (trackH - thumbH)) : 0;
			m_groupScrollThumb.graphics.beginFill(m_theme.accent, 1);
			m_groupScrollThumb.graphics.drawRoundRect(1, thumbY, 4, thumbH, 2, 2);
			m_groupScrollThumb.graphics.endFill();
		}

		private function drawGroupBox(sh:Shape, fillCol:uint, selected:Boolean):void
		{
			var g:* = sh.graphics;
			g.clear();
			g.beginFill(fillCol, 0.96);
			g.lineStyle(1.5, 0x000000, 1);
			g.drawRoundRect(0, 0, 246, GROUP_ROW_H, 4, 4);
			g.endFill();
			g.lineStyle(1, selected ? 0xFFFFFF : m_theme.accent, selected ? 0.95 : 0.65);
			g.drawRoundRect(1, 1, 244, GROUP_ROW_H - 2, 3, 3);
		}

		private function bindGroupRowEvents(row:Sprite, boxBg:Shape, hoverBar:Sprite, idx:int, isSel:Boolean):void
		{
			row.addEventListener(MouseEvent.ROLL_OVER, function(e:MouseEvent):void
			{
				drawGroupBox(boxBg, isSel ? m_theme.boxSel : m_theme.boxHover, true);
				if (hoverBar && !m_eyedropperActive) hoverBar.visible = true;
			});
			row.addEventListener(MouseEvent.ROLL_OUT, function(e:MouseEvent):void
			{
				drawGroupBox(boxBg, isSel ? m_theme.boxSel : m_theme.box, isSel);
				if (hoverBar) hoverBar.visible = false;
			});
			row.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				onGroupRowClick(idx, e);
			});
		}

		private function isGroupSelected(idx:int):Boolean
		{
			if (idx == m_selectedIdx) return true;
			return m_selectedGroups[idx] == true;
		}

		private function getSelectedGroupIndices():Array
		{
			var out:Array = [];
			var seen:Dictionary = new Dictionary();
			for (var i:int = 0; i < m_groups.length; i++)
			{
				if (m_selectedGroups[i] == true || i == m_selectedIdx)
				{
					if (!seen[i])
					{
						seen[i] = true;
						out.push(i);
					};
				};
			};
			if (out.length == 0 && m_groups.length > 0)
			{
				out.push(Math.max(0, Math.min(m_groups.length - 1, m_selectedIdx)));
			};
			return out;
		}

		private function getSelectedGroupsMembers():Array
		{
			var indices:Array = getSelectedGroupIndices();
			var out:Array = [];
			var seen:Dictionary = new Dictionary();
			for (var i:int = 0; i < indices.length; i++)
			{
				var g:Object = m_groups[int(indices[i])];
				if (!g || !(g.members is Array)) continue;
				var mems:Array = g.members as Array;
				for (var j:int = 0; j < mems.length; j++)
				{
					var rgb:uint = uint(mems[j]) & 0x00FFFFFF;
					if (!seen[rgb])
					{
						seen[rgb] = true;
						out.push(rgb);
					};
				};
			};
			return out;
		}

		private function refreshMultiGroupBtn():void
		{
			if (!m_multiGroupBtn) return;
			var cnt:int = getSelectedGroupIndices().length;
			var active:Boolean = m_multiGroupMode || cnt > 1;
			var tf:TextField = m_multiGroupBtn.getChildByName("lbl") as TextField;
			if (tf)
			{
				tf.text = (cnt > 1) ? ("MULTI (" + cnt + ")") : "MULTI";
				tf.x = Math.round((70 - tf.width) * 0.5);
			};
			drawBtnBg(m_multiGroupBtn, 70, 22, active ? m_theme.boxSel : m_theme.dark, active ? 0xFFFFFF : m_theme.border, active);
		}

		private function onToggleMultiGroupMode(e:MouseEvent):void
		{
			m_multiGroupMode = !m_multiGroupMode;
			if (!m_multiGroupMode)
			{
				m_selectedGroups = new Dictionary();
				m_selectedGroups[m_selectedIdx] = true;
			}
			else
			{
				m_selectedGroups[m_selectedIdx] = true;
			};
			if (m_paletteMode)
			{
				onTogglePaletteMode(null);
			};
			refreshMultiGroupBtn();
			refreshRightPanel();
			Ssf2.MultiplayerManager.notify(m_multiGroupMode
				? "Multi-Select ON (click groups to select multiple)"
				: "Multi-Select OFF");
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function onGroupRowClick(idx:int, e:MouseEvent):void
		{
			if (idx < 0 || idx >= m_groups.length) return;
			if (e && e.shiftKey)
			{
				var vis:Array = getVisibleGroupIndices();
				var aPos:int = vis.indexOf(m_selectedIdx);
				var bPos:int = vis.indexOf(idx);
				if (aPos >= 0 && bPos >= 0)
				{
					var lo:int = Math.min(aPos, bPos);
					var hi:int = Math.max(aPos, bPos);
					for (var p:int = lo; p <= hi; p++)
					{
						m_selectedGroups[int(vis[p])] = true;
					};
					m_selectedIdx = idx;
				};
			}
			else if (m_multiGroupMode || (e && e.ctrlKey))
			{
				m_selectedGroups[m_selectedIdx] = true;
				if (m_selectedGroups[idx])
				{
					var selList:Array = getSelectedGroupIndices();
					if (selList.length > 1)
					{
						delete m_selectedGroups[idx];
						if (m_selectedIdx == idx)
						{
							var rem:Array = getSelectedGroupIndices();
							m_selectedIdx = rem.length > 0 ? int(rem[0]) : 0;
						};
					};
				}
				else
				{
					m_selectedGroups[idx] = true;
					m_selectedIdx = idx;
				};
			}
			else
			{
				m_selectedGroups = new Dictionary();
				m_selectedGroups[idx] = true;
				m_selectedIdx = idx;
			};
			refreshMultiGroupBtn();
			applySameDefaultForSelected();
			syncSlidersFromSelected();
			refreshRightPanel();
			onFlashGroupClick(null);
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function applySameDefaultForSelected():void
		{
			var g:Object = (m_selectedIdx >= 0 && m_selectedIdx < m_groups.length) ? m_groups[m_selectedIdx] : null;
			if (g && g.sameDefault == true)
			{
				m_sameColorMode = true;
				m_sameAutoOn = true;
			}
			else if (m_sameAutoOn)
			{
				m_sameColorMode = false;
				m_sameAutoOn = false;
			};
		}

		private function selectGroup(idx:int):void
		{
			if (idx < 0 || idx >= m_groups.length) return;
			m_selectedIdx = idx;
			if (!m_multiGroupMode)
			{
				m_selectedGroups = new Dictionary();
			};
			m_selectedGroups[idx] = true;
			var visList:Array = getVisibleGroupIndices();
			var visPos:int = visList.indexOf(m_selectedIdx);
			if (visPos >= 0)
			{
				if (visPos < m_scrollOffset) m_scrollOffset = visPos;
				if (visPos >= m_scrollOffset + VISIBLE_GROUP_ROWS) m_scrollOffset = visPos - VISIBLE_GROUP_ROWS + 1;
			};
			refreshMultiGroupBtn();
			applySameDefaultForSelected();
			syncSlidersFromSelected();
			refreshRightPanel();
			onFlashGroupClick(null);
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		// =========================================================
		// ACTIVE COLOR STATE & SLIDERS (WORKS IN GROUPS + PALETTE MODE)
		// =========================================================

		private function getActiveColorState():Object
		{
			if (m_paletteMode && m_paletteFocusRgb >= 0)
			{
				var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
				var argb:uint = (lut[uint(m_paletteFocusRgb)] !== undefined) ? uint(lut[uint(m_paletteFocusRgb)]) : (0xFF000000 | uint(m_paletteFocusRgb));
				return {
					r: (argb >> 16) & 0xFF,
					g: (argb >> 8) & 0xFF,
					b: argb & 0xFF,
					a: Math.round((((argb >>> 24) & 0xFF) / 255.0) * 100)
				};
			};
			return m_states[m_selectedIdx];
		}

		private function applyActiveColor(r:int, g:int, b:int, aPct:int):void
		{
			r = Math.max(0, Math.min(255, r));
			g = Math.max(0, Math.min(255, g));
			b = Math.max(0, Math.min(255, b));
			aPct = Math.max(0, Math.min(100, aPct));

			if (m_paletteMode)
			{
				var aByte:uint = uint(Math.round((aPct / 100.0) * 255));
				var primRgb:uint = (m_paletteFocusRgb >= 0) ? (uint(m_paletteFocusRgb) & 0x00FFFFFF) : (m_selectedSwatchOrder.length > 0 ? uint(m_selectedSwatchOrder[0]) : 0);
				if (m_selectedSwatchOrder.length > 0)
				{
					var directArgb:uint = (aByte << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF);
					for (var si:int = 0; si < m_selectedSwatchOrder.length; si++)
					{
						var sRgb:uint = uint(m_selectedSwatchOrder[si]) & 0x00FFFFFF;
						if (m_sameColorMode)
						{
							m_swatchOverrides[sRgb] = directArgb;
						}
						else
						{
							var outRgb:uint = SimplePaletteData.transformRampColor(sRgb, primRgb, r, g, b);
							m_swatchOverrides[sRgb] = (aByte << 24) | outRgb;
						};
					};
					m_paletteSelectionTinted = true;
					m_paletteAppliedTarget = { r: r, g: g, b: b, a: aPct };
				}
				else if (m_paletteFocusRgb >= 0)
				{
					m_swatchOverrides[uint(m_paletteFocusRgb)] = (aByte << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF);
				};
			}
			else
			{
				var selGroups:Array = getSelectedGroupIndices();
				var grpA:uint = uint(Math.round((aPct / 100.0) * 255));
				var grpDirectArgb:uint = (grpA << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF);
				for (var gi:int = 0; gi < selGroups.length; gi++)
				{
					var gIdx:int = int(selGroups[gi]);
					var gObj:Object = m_groups[gIdx];
					var st:Object = m_states[gIdx];
					st.r = r; st.g = g; st.b = b; st.a = aPct;
					st.editOrder = ++m_editSeq;
					if (String(gObj.id) == "hidden_colors")
					{
						// Only edit the active hidden color, never touch the other unrelated hidden colors!
						m_swatchOverrides[uint(gObj.basePrim) & 0x00FFFFFF] = grpDirectArgb;
					}
					else
					{
						var members:Array = gObj.members as Array;
						for (var i:int = 0; i < members.length; i++)
						{
							var mKey:uint = uint(members[i]) & 0x00FFFFFF;
							if (m_sameColorMode)
							{
								m_swatchOverrides[mKey] = grpDirectArgb;
							}
							else
							{
								// Clear per-swatch overrides for members of this group so the group slider takes over cleanly
								delete m_swatchOverrides[mKey];
							};
						};
					};
				};
			};
			syncSlidersFromSelected();
			refreshRightPanel();
			renderRecoloredSprites();
			if (!m_eyedropperActive)
			{
				saveCurrentAsTempDraft();
			};
		}

		private function onCostumeNameChange(e:Event):void
		{
			if (m_nameInput) m_savedNameText = m_nameInput.text;
			saveCurrentAsTempDraft();
		}

		private function buildTempDraftObject():Object
		{
			var statesCopy:Array = [];
			var prims:Object = {};
			for (var i:int = 0; i < m_groups.length; i++)
			{
				var st:Object = m_states[i];
				statesCopy.push({
					r: int(st.r),
					g: int(st.g),
					b: int(st.b),
					a: int(st.a),
					editOrder: st.hasOwnProperty("editOrder") ? int(st.editOrder) : 0
				});
				prims[String(m_groups[i].id)] = uint(m_groups[i].basePrim) & 0x00FFFFFF;
			};
			var ovObj:Object = {};
			for (var k:* in m_swatchOverrides)
			{
				ovObj[String(uint(k))] = uint(m_swatchOverrides[k]);
			};
			return {
				draftVersion: 3,
				statsName: m_statsName,
				nameText: m_nameInput ? m_nameInput.text : m_savedNameText,
				states: statesCopy,
				groupPrimaries: prims,
				swatchOverridesObj: ovObj,
				textureMasks: TextureMaskRuntime.cloneMasks(m_textureMasks),
				paletteMode: m_paletteMode,
				selectedIdx: m_selectedIdx,
				scrollOffset: m_scrollOffset,
				editSeq: m_editSeq
			};
		}

		private function saveCurrentAsTempDraft():void
		{
			SimplePaletteData.saveTempDraft(m_statsName, buildTempDraftObject());
		}

		private function restoreDraftObject(draft:Object):void
		{
			if (!draft) return;
			if (draft.states is Array)
			{
				var count:int = Math.min(m_groups.length, (draft.states as Array).length);
				for (var i:int = 0; i < count; i++)
				{
					var ds:Object = draft.states[i];
					if (ds)
					{
						m_states[i] = {
							r: int(ds.r),
							g: int(ds.g),
							b: int(ds.b),
							a: ds.hasOwnProperty("a") ? int(ds.a) : 100,
							editOrder: ds.hasOwnProperty("editOrder") ? int(ds.editOrder) : 0
						};
					};
				};
			};
			if (draft.groupPrimaries)
			{
				for (var j:int = 0; j < m_groups.length; j++)
				{
					var gid:String = String(m_groups[j].id);
					if (draft.groupPrimaries.hasOwnProperty(gid))
					{
						m_groups[j].basePrim = uint(draft.groupPrimaries[gid]) & 0x00FFFFFF;
					};
				};
			};
			m_swatchOverrides = new Dictionary();
			if (draft.swatchOverrides is Dictionary)
			{
				for (var dk:* in draft.swatchOverrides)
				{
					m_swatchOverrides[uint(dk)] = uint(draft.swatchOverrides[dk]);
				};
			}
			else if (draft.swatchOverridesObj)
			{
				for (var ok:String in draft.swatchOverridesObj)
				{
					m_swatchOverrides[uint(ok)] = uint(draft.swatchOverridesObj[ok]);
				};
			};
			if (draft.nameText) m_savedNameText = String(draft.nameText);
			m_textureMasks = [];
			if (draft.textureMasks is Array)
			{
				var restoredMasks:Array = TextureMaskRuntime.cloneMasks(draft.textureMasks as Array);
				if (restoredMasks)
				{
					m_textureMasks = restoredMasks;
					for (var rmi:int = 0; rmi < m_textureMasks.length; rmi++)
					{
						if (m_textureMasks[rmi] && m_textureMasks[rmi].image)
						{
							TextureMaskRuntime.ensureLoaded(String(m_textureMasks[rmi].image), function(ok:Boolean):void
							{
								if (ok) renderRecoloredSprites();
							});
						};
					};
				};
			};
			if (draft.hasOwnProperty("editSeq") && int(draft.editSeq) > m_editSeq) m_editSeq = int(draft.editSeq);
			m_paletteMode = draft.paletteMode == true;
			m_selectedIdx = Math.max(0, Math.min(m_groups.length - 1, int(draft.selectedIdx)));
			m_scrollOffset = int(draft.scrollOffset);
		}

		private function bindSliderValInput(tf:TextField, idx:int):void
		{
			tf.addEventListener(FocusEvent.FOCUS_IN, function(e:FocusEvent):void
			{
				pushUndoSnapshot();
				var digits:String = tf.text.replace(/[^0-9]/g, "");
				tf.text = digits;
				tf.setSelection(0, tf.length);
			});
			tf.addEventListener(Event.CHANGE, function(e:Event):void
			{
				var digits:String = tf.text.replace(/[^0-9]/g, "");
				if (digits.length == 0) return;
				var num:Number = Number(digits);
				if (isNaN(num)) return;
				var maxVal:Number = (idx == 3) ? 100 : ((m_sliderMode == "rgb") ? 255 : ((idx == 0) ? 360 : 100));
				if (num < 0) num = 0;
				if (num > maxVal) num = maxVal;
				m_editingSliderValIdx = idx;
				applySliderRatio(idx, num / maxVal);
				m_editingSliderValIdx = -1;
			});
			tf.addEventListener(FocusEvent.FOCUS_OUT, function(e:FocusEvent):void
			{
				m_editingSliderValIdx = -1;
				syncSlidersFromSelected();
			});
			tf.addEventListener(KeyboardEvent.KEY_DOWN, function(e:KeyboardEvent):void
			{
				if (e.keyCode == Keyboard.ENTER || e.keyCode == Keyboard.ESCAPE)
				{
					e.stopImmediatePropagation();
					if (stage) stage.focus = null;
				};
			});
		}

		private function syncSlidersFromSelected():void
		{
			var st:Object = getActiveColorState();
			var r1:Number, r2:Number, r3:Number;
			if (m_sliderMode == "rgb")
			{
				m_sliderLabels[0].text = "RED";
				m_sliderLabels[1].text = "GRN";
				m_sliderLabels[2].text = "BLU";
				r1 = st.r / 255.0;
				r2 = st.g / 255.0;
				r3 = st.b / 255.0;
				if (m_editingSliderValIdx != 0) m_sliderVals[0].text = String(st.r);
				if (m_editingSliderValIdx != 1) m_sliderVals[1].text = String(st.g);
				if (m_editingSliderValIdx != 2) m_sliderVals[2].text = String(st.b);
			}
			else
			{
				var hsv:Object = SimplePaletteData.rgbToHsv(st.r, st.g, st.b);
				m_sliderLabels[0].text = "HUE";
				m_sliderLabels[1].text = "SAT";
				m_sliderLabels[2].text = "VAL";
				r1 = hsv.h / 360.0;
				r2 = hsv.s / 100.0;
				r3 = hsv.v / 100.0;
				if (m_editingSliderValIdx != 0) m_sliderVals[0].text = hsv.h + "°";
				if (m_editingSliderValIdx != 1) m_sliderVals[1].text = hsv.s + "%";
				if (m_editingSliderValIdx != 2) m_sliderVals[2].text = hsv.v + "%";
			};
			var r4:Number = st.a / 100.0;
			if (m_editingSliderValIdx != 3) m_sliderVals[3].text = st.a + "%";

			var ratios:Array = [r1, r2, r3, r4];
			for (var i:int = 0; i < 4; i++)
			{
				m_sliderThumbs[i].x = m_sliderTrackX + ratios[i] * m_sliderTrackW;
			};
			redrawSliderTracks();
			redrawLiveSwatch();
		}

		private function redrawSliderTracks():void
		{
			var st:Object = getActiveColorState();
			var cRgb:uint = ((st.r & 0xFF) << 16) | ((st.g & 0xFF) << 8) | (st.b & 0xFF);
			var m:Matrix = new Matrix();
			m.createGradientBox(m_sliderTrackW, 9, 0, 0, 0);

			if (m_sliderMode == "rgb")
			{
				drawLinearTrack(m_sliderTracks[0], [((0 << 16) | (st.g << 8) | st.b), ((255 << 16) | (st.g << 8) | st.b)], [1, 1], [0, 255], m);
				drawLinearTrack(m_sliderTracks[1], [((st.r << 16) | (0 << 8) | st.b), ((st.r << 16) | (255 << 8) | st.b)], [1, 1], [0, 255], m);
				drawLinearTrack(m_sliderTracks[2], [((st.r << 16) | (st.g << 8) | 0), ((st.r << 16) | (st.g << 8) | 255)], [1, 1], [0, 255], m);
			}
			else
			{
				var hsv:Object = SimplePaletteData.rgbToHsv(st.r, st.g, st.b);
				drawLinearTrack(m_sliderTracks[0], [0xFF0000, 0xFFFF00, 0x00FF00, 0x00FFFF, 0x0000FF, 0xFF00FF, 0xFF0000], [1, 1, 1, 1, 1, 1, 1], [0, 42, 85, 128, 170, 212, 255], m);
				var sLow:Object = SimplePaletteData.hsvToRgb(hsv.h, 0, hsv.v);
				var sHigh:Object = SimplePaletteData.hsvToRgb(hsv.h, 100, hsv.v);
				var vHigh:Object = SimplePaletteData.hsvToRgb(hsv.h, hsv.s, 100);
				drawLinearTrack(m_sliderTracks[1], [((sLow.r << 16) | (sLow.g << 8) | sLow.b), ((sHigh.r << 16) | (sHigh.g << 8) | sHigh.b)], [1, 1], [0, 255], m);
				drawLinearTrack(m_sliderTracks[2], [0x000000, ((vHigh.r << 16) | (vHigh.g << 8) | vHigh.b)], [1, 1], [0, 255], m);
			};
			var ag:* = m_sliderTracks[3].graphics;
			ag.clear();
			ag.beginFill(0x162419, 1);
			ag.drawRoundRect(0, 0, m_sliderTrackW, 9, 3, 3);
			ag.endFill();
			ag.beginGradientFill(GradientType.LINEAR, [cRgb, cRgb], [0, 1], [0, 255], m);
			ag.lineStyle(1, 0x000000, 0.9);
			ag.drawRoundRect(0, 0, m_sliderTrackW, 9, 3, 3);
			ag.endFill();
		}

		private function drawLinearTrack(sh:Shape, colors:Array, alphas:Array, ratios:Array, mat:Matrix):void
		{
			var g:* = sh.graphics;
			g.clear();
			g.beginGradientFill(GradientType.LINEAR, colors, alphas, ratios, mat);
			g.lineStyle(1, 0x000000, 0.9);
			g.drawRoundRect(0, 0, m_sliderTrackW, 9, 3, 3);
			g.endFill();
		}

		private function redrawLiveSwatch():void
		{
			var st:Object = getActiveColorState();
			var col:uint = ((st.r & 0xFF) << 16) | ((st.g & 0xFF) << 8) | (st.b & 0xFF);
			var g:* = m_liveSwatch.graphics;
			g.clear();
			g.beginFill(0x162419, 1);
			g.drawRoundRect(0, 0, 26, 20, 3, 3);
			g.endFill();
			g.beginFill(col, st.a / 100.0);
			g.lineStyle(1.5, 0x000000, 1);
			g.drawRoundRect(0, 0, 26, 20, 3, 3);
			g.endFill();

			var hex:String = SimplePaletteData.toRgbHex(st.r, st.g, st.b);
			if (!stage || stage.focus != m_liveHexTf)
			{
				m_liveHexTf.text = hex;
			};
		}

		private function onDockHexChange(e:Event):void
		{
			var parsed:int = HsvWheel.parseHex(m_liveHexTf.text);
			if (parsed >= 0)
			{
				var st:Object = getActiveColorState();
				applyActiveColor((parsed >> 16) & 0xFF, (parsed >> 8) & 0xFF, parsed & 0xFF, st.a);
			};
		}

		private function onDockHexCommit(e:FocusEvent):void
		{
			var st:Object = getActiveColorState();
			m_liveHexTf.text = SimplePaletteData.toRgbHex(st.r, st.g, st.b);
		}

		private function paintSliderModePill():void
		{
			var rgbOn:Boolean = (m_sliderMode == "rgb");
			var w:Number = 80;
			var h:Number = 20;
			m_modePill.graphics.clear();
			m_modePill.graphics.beginFill(0x000000, 1);
			m_modePill.graphics.lineStyle(1, m_theme.border, 0.85);
			m_modePill.graphics.drawRoundRect(0, 0, w, h, h, h);
			m_modePill.graphics.endFill();
			m_modePill.graphics.beginFill(m_theme.box, 1);
			m_modePill.graphics.lineStyle(0, 0, 0);
			m_modePill.graphics.drawRoundRect(rgbOn ? 2 : w * 0.5, 2, w * 0.5 - 2, h - 4, h, h);
			m_modePill.graphics.endFill();
			placePillWord(m_modePill, "pRgb", "RGB", 0, w, h, rgbOn);
			placePillWord(m_modePill, "pHsv", "HSV", w * 0.5, w, h, !rgbOn);
		}

		private function placePillWord(btn:Sprite, name:String, text:String, sideX:Number, w:Number, h:Number, on:Boolean):void
		{
			var tf:TextField = btn.getChildByName(name) as TextField;
			if (!tf)
			{
				tf = new TextField();
				tf.name = name;
				tf.autoSize = TextFieldAutoSize.LEFT;
				tf.selectable = false;
				tf.mouseEnabled = false;
				btn.addChild(tf);
			};
			tf.defaultTextFormat = new TextFormat("_sans", 9, on ? 0xFFFFFF : 0x7A8A7C, true);
			tf.filters = on ? [makeOutlineFilter()] : [];
			tf.text = text;
			tf.setTextFormat(tf.defaultTextFormat);
			tf.x = sideX + (w * 0.5 - tf.width) * 0.5;
			tf.y = int((h - tf.height) * 0.5);
		}

		// =========================================================
		// INTERACTION HANDLERS
		// =========================================================

		private function onStageMouseMove(e:MouseEvent):void
		{
			if (m_helpMode)
			{
				hideMagnifier();
				updateHelpTooltip(this.mouseX, this.mouseY);
				return;
			};
			if (m_eyedropperActive && m_eyedropperSnap)
			{
				hideMagnifier();
				var lx:int = Math.max(0, Math.min(m_eyedropperSnap.width - 1, int(this.mouseX)));
				var ly:int = Math.max(0, Math.min(m_eyedropperSnap.height - 1, int(this.mouseY)));
				var px:uint = m_eyedropperSnap.getPixel(lx, ly);
				var st:Object = getActiveColorState();
				applyActiveColor((px >> 16) & 0xFF, (px >> 8) & 0xFF, px & 0xFF, st.a);
				return;
			};
			if (m_dragSliderIdx >= 0)
			{
				hideMagnifier();
				var hit:Sprite = m_sliderHitAreas[m_dragSliderIdx];
				if (hit) applySliderRatio(m_dragSliderIdx, hit.mouseX / m_sliderTrackW);
			}
			else if (m_wheelDragMode == "sv" && m_wheelSvHit)
			{
				hideMagnifier();
				updateWheelSv(m_wheelSvHit.mouseX, m_wheelSvHit.mouseY);
			}
			else if (m_wheelDragMode == "hue" && m_wheelHueHit)
			{
				hideMagnifier();
				updateWheelHue(m_wheelHueHit.mouseY);
			}
			else
			{
				updateHoverMagnifier();
			};
		}

		private function persistGroupEdit(g:Object, newName:String, newMembers:Array):void
		{
			if (!g) return;
			if (g.custom == true)
			{
				SimplePaletteData.updateCustomGroup(m_statsName, String(g.id), newName, newMembers);
			}
			else if (SimplePaletteData.devMode || SimplePaletteData.isExpansionCharacter(m_statsName))
			{
				SimplePaletteData.saveEditedGroup(m_statsName, String(g.id), newName, newMembers);
			};
			autosaveExpansionGroups();
		}

		private function autosaveExpansionGroups():void
		{
			if (!SimplePaletteData.isExpansionCharacter(m_statsName)) return;
			var curSp:Array = SimplePaletteData.getCuratedSpritesForCharacter(m_statsName);
			SimplePaletteData.saveExpansionColorGroups(m_statsName, m_groups, curSp);
		}

		private function sampleSpriteUnderMouse():Object
		{
			if (!m_srcSheet || !m_outSheet || !this.visible) return null;
			if (m_eyedropperActive || m_colorWheelPopup || m_profilePopup || m_sharePopup || m_newGroupPopup || m_charDropdown || s_testActive) return null;

			// Check PA bitmap
			if (m_paBitmap && m_paBd && m_paCrop)
			{
				var px:int = int(Math.floor(m_paBitmap.mouseX));
				var py:int = int(Math.floor(m_paBitmap.mouseY));
				if (px >= 0 && py >= 0 && px < m_paBd.width && py < m_paBd.height)
				{
					var sx:int = m_paCrop.x + px;
					var sy:int = m_paCrop.y + py;
					if (((m_srcSheet.getPixel32(sx, sy) >>> 24) & 0xFF) > 0)
					{
						return { bmp: m_paBitmap, bd: m_paBd, crop: m_paCrop, lx: px, ly: py, sx: sx, sy: sy, baseRgb: m_srcSheet.getPixel(sx, sy), outRgb: m_outSheet.getPixel(sx, sy) };
					};
				};
			};
			// Check Unique Sprites (only inside the visible 3x4 masked viewport!)
			if (m_stageArea && m_stageArea.mouseX >= 160 && m_stageArea.mouseX <= 346 && m_stageArea.mouseY >= 22 && m_stageArea.mouseY <= 182)
			{
				for (var i:int = 0; i < m_uniqueBitmaps.length; i++)
				{
					var entry:Object = m_uniqueBitmaps[i];
					var bmp:Bitmap = entry.bmp as Bitmap;
					var bd:BitmapData = entry.bd as BitmapData;
					if (bmp && bd)
					{
						var ux:int = int(Math.floor(bmp.mouseX));
						var uy:int = int(Math.floor(bmp.mouseY));
						if (ux >= 0 && uy >= 0 && ux < bd.width && uy < bd.height)
						{
							var usx:int = entry.crop.x + ux;
							var usy:int = entry.crop.y + uy;
							if (((m_srcSheet.getPixel32(usx, usy) >>> 24) & 0xFF) > 0)
							{
								return { bmp: bmp, bd: bd, crop: entry.crop, lx: ux, ly: uy, sx: usx, sy: usy, baseRgb: m_srcSheet.getPixel(usx, usy), outRgb: m_outSheet.getPixel(usx, usy) };
							};
						};
					};
				};
			};
			return null;
		}

		private function ensureMagnifier():void
		{
			if (m_magSprite) return;
			m_magSprite = new Sprite();
			m_magSprite.mouseEnabled = false;
			m_magSprite.mouseChildren = false;

			m_magBd = new BitmapData(11, 11, true, 0x00000000);
			m_magBmp = new Bitmap(m_magBd, "auto", false);
			m_magBmp.x = 6;
			m_magBmp.y = 6;
			m_magFrame = new Shape();
			m_magGrid = new Shape();
			m_magReticle = new Shape();
			m_magSwatch = new Shape();
			m_magSwatch.x = 6;
			m_magLabel = makeText("", 9, 0xFFFFFF, true, true);
			m_magLabel.autoSize = TextFieldAutoSize.NONE;
			m_magLabel.multiline = true;
			m_magLabel.wordWrap = true;
			m_magLabel.width = 92;
			m_magLabel.height = 32;
			m_magLabel.x = 24;
			m_magLink = makeText("", 8, 0xC8D0DC, true, true);
			m_magLink.x = 6;
			m_magSprite.addChild(m_magFrame);
			m_magSprite.addChild(m_magBmp);
			m_magSprite.addChild(m_magGrid);
			m_magSprite.addChild(m_magReticle);
			m_magSprite.addChild(m_magSwatch);
			m_magSprite.addChild(m_magLabel);
			m_magSprite.addChild(m_magLink);
			layoutMagnifierZoom();
			m_magSprite.visible = false;
			m_popupLayer.addChild(m_magSprite);
		}

		private function layoutMagnifierZoom():void
		{
			var sample:int = m_magZoom;
			if (sample < 1) sample = 11;
			var pixel:int = CustomColorsDev.magPixel(sample);
			var span:int = sample * pixel;
			var pad:Number = (110 - span) * 0.5;
			if (!m_magBd || m_magBd.width != sample)
			{
				if (m_magBd) m_magBd.dispose();
				m_magBd = new BitmapData(sample, sample, true, 0x00000000);
				m_magBmp.bitmapData = m_magBd;
			};
			m_magBmp.scaleX = pixel;
			m_magBmp.scaleY = pixel;
			m_magBmp.x = 6 + pad;
			m_magBmp.y = 6 + pad;
			paintMagFrame(176);
			m_magGrid.graphics.clear();
			if (pixel >= 4)
			{
				m_magGrid.graphics.lineStyle(1, 0x000000, 0.25);
				for (var g:int = 1; g < sample; g++)
				{
					m_magGrid.graphics.moveTo(6 + pad + g * pixel, 6 + pad);
					m_magGrid.graphics.lineTo(6 + pad + g * pixel, 6 + pad + span);
					m_magGrid.graphics.moveTo(6 + pad, 6 + pad + g * pixel);
					m_magGrid.graphics.lineTo(6 + pad + span, 6 + pad + g * pixel);
				};
			};
			var center:int = (sample - 1) >> 1;
			var rx:Number = 6 + pad + center * pixel;
			m_magReticle.graphics.clear();
			m_magReticle.graphics.lineStyle(2, 0x000000, 1);
			m_magReticle.graphics.drawRect(rx - 1, rx - 1, pixel + 2, pixel + 2);
			m_magReticle.graphics.lineStyle(1.5, 0xFFCC00, 1);
			m_magReticle.graphics.drawRect(rx, rx, pixel, pixel);
			m_magSwatch.y = 122;
			m_magLabel.y = 118;
			m_magLink.y = 138;
		}

		private function paintMagFrame(boxH:Number):void
		{
			if (boxH < 176) boxH = 176;
			m_magBoxH = boxH;
			m_magFrame.graphics.clear();
			m_magFrame.graphics.beginFill(0x0A1014, 0.95);
			m_magFrame.graphics.lineStyle(2, 0x000000, 1);
			m_magFrame.graphics.drawRoundRect(0, 0, 122, boxH, 7, 7);
			m_magFrame.graphics.endFill();
			m_magFrame.graphics.lineStyle(1.2, 0xFFFFFF, 0.85);
			m_magFrame.graphics.drawRoundRect(1.5, 1.5, 119, boxH - 3, 6, 6);
		}

		private function fitMagnifierFooter():void
		{
			m_magLabel.y = 118;
			m_magLabel.height = Math.max(16, m_magLabel.textHeight + 4);
			var linkY:Number = m_magLabel.y + m_magLabel.height + 2;
			if (linkY < 136) linkY = 136;
			m_magLink.y = linkY;
			var boxH:Number = m_magLink.y + Math.max(14, m_magLink.height) + 8;
			paintMagFrame(boxH);
		}

		private function onMagWheel(e:MouseEvent):void
		{
			if (!m_magSprite || !m_magSprite.visible || !m_magHit) return;
			e.stopImmediatePropagation();
			var next:int = CustomColorsDev.magZoom(m_magZoom, e.delta);
			if (next == m_magZoom) return;
			m_magZoom = next;
			layoutMagnifierZoom();
			renderMagnifierForHit(m_magHit, m_magAnchorX, m_magAnchorY);
			Ssf2.gameLog("[SimplePaletteView] mag zoom=" + m_magZoom + " px=" + CustomColorsDev.magPixel(m_magZoom));
		}

		private function updateHoverMagnifier():void
		{
			if (m_magControlDriven)
			{
				if (Math.abs(this.mouseX - m_magLastMouseX) < 4 && Math.abs(this.mouseY - m_magLastMouseY) < 4)
				{
					return;
				};
				m_magControlDriven = false;
			};
			var hit:Object = sampleSpriteUnderMouse();
			if (!hit)
			{
				hideMagnifier();
				return;
			};
			m_magLastMouseX = this.mouseX;
			m_magLastMouseY = this.mouseY;
			renderMagnifierForHit(hit, this.mouseX, this.mouseY);
		}

		private function renderMagnifierForHit(hit:Object, anchorX:Number, anchorY:Number):void
		{
			if (!hit || !m_outSheet)
			{
				hideMagnifier();
				return;
			};
			ensureMagnifier();
			m_magHit = hit;
			var prevHoverRgb:int = m_hoverBaseRgb;
			m_hoverBaseRgb = int(hit.baseRgb);
			if (m_paletteMode && m_hoverBaseRgb != prevHoverRgb)
			{
				var hIdx:int = getColorSortedPalette().indexOf(uint(m_hoverBaseRgb) & 0x00FFFFFF);
				if (hIdx >= 0)
				{
					var hRow:int = int(hIdx / 10);
					if (hRow < m_paletteScrollRow) m_paletteScrollRow = hRow;
					if (hRow >= m_paletteScrollRow + 7) m_paletteScrollRow = hRow - 6;
				};
				refreshPaletteGrid();
			};

			var sample:int = m_magBd.width;
			var radius:int = (sample - 1) >> 1;
			m_magBd.lock();
			m_magBd.fillRect(m_magBd.rect, 0xFF141B24);
			for (var dy:int = -radius; dy <= radius; dy++)
			{
				for (var dx:int = -radius; dx <= radius; dx++)
				{
					var rx:int = hit.sx + dx;
					var ry:int = hit.sy + dy;
					if (rx >= 0 && ry >= 0 && rx < m_outSheet.width && ry < m_outSheet.height)
					{
						var c32:uint = m_outSheet.getPixel32(rx, ry);
						if (((c32 >>> 24) & 0xFF) > 0)
						{
							m_magBd.setPixel32(dx + radius, dy + radius, 0xFF000000 | (c32 & 0x00FFFFFF));
						};
					};
				};
			};
			m_magBd.unlock();

			// Draw 1-texel red pixel dot on the hovered sprite (like the old Palette Maker!)
			updateMagPixelMarker(hit.bmp as Bitmap, int(hit.lx), int(hit.ly));

			m_magSwatch.graphics.clear();
			m_magSwatch.graphics.beginFill(uint(hit.outRgb), 1);
			m_magSwatch.graphics.lineStyle(1.5, 0x000000, 1);
			m_magSwatch.graphics.drawRoundRect(0, 0, 14, 14, 2, 2);
			m_magSwatch.graphics.endFill();

			var owners:Array = findOwnerGroups(uint(hit.baseRgb));
			var lblTxt:String;
			if (m_paletteMode)
			{
				lblTxt = HsvWheel.formatHex(uint(hit.outRgb));
			}
			else if (owners.length > 0)
			{
				var gName:String = String(m_groups[owners[0]].name);
				lblTxt = CustomColorsDev.magGroupLabel(gName, owners.length - 1);
			}
			else
			{
				lblTxt = HsvWheel.formatHex(uint(hit.outRgb));
			};
			m_magLabel.text = lblTxt;
			var hexTxt:String = HsvWheel.formatHex(uint(hit.outRgb));
			var linkId:String = (hit.crop && hit.crop.label) ? String(hit.crop.label) : "";
			var linkTxt:String = CustomColorsDev.linkageTip(SimplePaletteData.devMode, linkId);
			if (lblTxt == hexTxt)
			{
				m_magLink.text = linkTxt;
			}
			else
			{
				m_magLink.text = linkTxt.length > 0 ? (hexTxt + "\n" + linkTxt) : hexTxt;
			};
			m_magLink.multiline = true;
			fitMagnifierFooter();

			// Position neatly away from cursor/pixel so it never blocks what you're aiming at
			m_magAnchorX = anchorX;
			m_magAnchorY = anchorY;
			var mx:Number = anchorX + 18;
			var my:Number = anchorY - 148;
			if (mx + 126 > m_w) mx = anchorX - 140;
			if (my < 34) my = anchorY + 18;
			if (my + m_magBoxH > m_h) my = m_h - m_magBoxH - 2;
			m_magSprite.x = Math.round(mx);
			m_magSprite.y = Math.round(my);
			m_magSprite.visible = true;
			if (m_magPixelMarker && m_magPixelMarker.parent == m_popupLayer)
			{
				m_popupLayer.setChildIndex(m_magPixelMarker, m_popupLayer.numChildren - 1);
			};
			if (m_magSprite.parent == m_popupLayer)
			{
				m_popupLayer.setChildIndex(m_magSprite, m_popupLayer.numChildren - 1);
			};
		}

		private function updateMagPixelMarker(bmp:Bitmap, lx:int, ly:int):void
		{
			if (bmp && !bmp.stage && m_magHit && m_magHit.crop)
			{
				if (m_paCrop == m_magHit.crop && m_paBitmap && m_paBitmap.stage)
				{
					bmp = m_paBitmap;
					m_magHit.bmp = bmp;
				}
				else
				{
					for (var ui:int = 0; ui < m_uniqueBitmaps.length; ui++)
					{
						if (m_uniqueBitmaps[ui] && m_uniqueBitmaps[ui].crop == m_magHit.crop && m_uniqueBitmaps[ui].bmp && m_uniqueBitmaps[ui].bmp.stage)
						{
							bmp = m_uniqueBitmaps[ui].bmp as Bitmap;
							m_magHit.bmp = bmp;
							break;
						};
					};
				};
			};
			if (!bmp || !bmp.stage || !m_popupLayer)
			{
				if (m_magPixelMarker) m_magPixelMarker.visible = false;
				return;
			};
			if (!m_magPixelMarker)
			{
				m_magPixelMarker = new Sprite();
				m_magPixelMarker.mouseEnabled = false;
				m_magPixelMarker.mouseChildren = false;
				m_popupLayer.addChild(m_magPixelMarker);
			}
			else if (m_magPixelMarker.parent != m_popupLayer)
			{
				m_popupLayer.addChild(m_magPixelMarker);
			};
			var tl:Point = bmp.localToGlobal(new Point(lx, ly));
			var br:Point = bmp.localToGlobal(new Point(lx + 1, ly + 1));
			var localTL:Point = m_popupLayer.globalToLocal(tl);
			var localBR:Point = m_popupLayer.globalToLocal(br);
			var rawW:Number = Math.abs(localBR.x - localTL.x);
			var rawH:Number = Math.abs(localBR.y - localTL.y);
			var pw:Number = Math.max(1.5, rawW);
			var ph:Number = Math.max(1.5, rawH);
			var cx:Number = (localTL.x + localBR.x) * 0.5;
			var cy:Number = (localTL.y + localBR.y) * 0.5;
			m_magPixelMarker.graphics.clear();
			m_magPixelMarker.graphics.beginFill(0xFF0000, 1);
			m_magPixelMarker.graphics.drawRect(0, 0, pw, ph);
			m_magPixelMarker.graphics.endFill();
			m_magPixelMarker.x = cx - pw * 0.5;
			m_magPixelMarker.y = cy - ph * 0.5;
			m_magPixelMarker.visible = true;
		}

		private function nudgeMagnifierByPixel(dx:int, dy:int):Boolean
		{
			if (!m_magHit || !m_srcSheet || !m_outSheet) return false;
			var bmp:Bitmap = m_magHit.bmp as Bitmap;
			var bd:BitmapData = m_magHit.bd as BitmapData;
			var crop:Object = m_magHit.crop;
			if (!bmp || !bd || !crop) return false;

			var startX:int = int(m_magHit.lx);
			var startY:int = int(m_magHit.ly);
			var maxSearch:int = 12;
			for (var step:int = 1; step <= maxSearch; step++)
			{
				var nx:int = startX + dx * step;
				var ny:int = startY + dy * step;
				if (nx < 0 || ny < 0 || nx >= bd.width || ny >= bd.height) break;
				var nsx:int = int(crop.x) + nx;
				var nsy:int = int(crop.y) + ny;
				if (nsx >= 0 && nsy >= 0 && nsx < m_srcSheet.width && nsy < m_srcSheet.height)
				{
					if (((m_srcSheet.getPixel32(nsx, nsy) >>> 24) & 0xFF) > 0)
					{
						var nextHit:Object = {
							bmp: bmp, bd: bd, crop: crop,
							lx: nx, ly: ny, sx: nsx, sy: nsy,
							baseRgb: m_srcSheet.getPixel(nsx, nsy),
							outRgb: m_outSheet.getPixel(nsx, nsy)
						};
						m_magControlDriven = true;
						m_magLastMouseX = this.mouseX;
						m_magLastMouseY = this.mouseY;
						var gPt:Point = bmp.localToGlobal(new Point(nx + 0.5, ny + 0.5));
						var lPt:Point = this.globalToLocal(gPt);
						renderMagnifierForHit(nextHit, lPt.x, lPt.y);
						return true;
					};
				};
			};
			return false;
		}

		private function hideMagnifier():void
		{
			var hadHover:Boolean = (m_hoverBaseRgb >= 0);
			m_hoverBaseRgb = -1;
			m_magHit = null;
			m_magControlDriven = false;
			m_magPadDirHold = 0;
			if (m_magSprite) m_magSprite.visible = false;
			if (m_magPixelMarker) m_magPixelMarker.visible = false;
			if (hadHover && m_paletteMode)
			{
				refreshPaletteGrid();
			};
		}

		private function findOwnerGroups(baseRgb:uint):Array
		{
			var owners:Array = [];
			var target:uint = baseRgb & 0x00FFFFFF;
			for (var i:int = 0; i < m_groups.length; i++)
			{
				var members:Array = m_groups[i].members as Array;
				for (var j:int = 0; j < members.length; j++)
				{
					if ((uint(members[j]) & 0x00FFFFFF) == target)
					{
						owners.push(i);
						break;
					};
				};
			};
			return owners;
		}

		private function onStageSpriteClick(e:MouseEvent):void
		{
			if (m_imageMaskPopup || m_colorWheelPopup || m_profilePopup || m_sharePopup || m_newGroupPopup || s_testActive) return;
			if (m_viewPickMode && !m_eyedropperActive)
			{
				if (toggleSoloUniqueUnderMouse()) return;
				m_viewPickMode = false;
				paintViewBtn();
				return;
			};
			if (e && e.shiftKey && !m_eyedropperActive && !m_colorWheelPopup && !m_profilePopup && !m_sharePopup && !m_newGroupPopup && !s_testActive)
			{
				if (toggleSoloUniqueUnderMouse()) return;
			};
			var hit:Object = (m_magControlDriven && m_magHit) ? m_magHit : sampleSpriteUnderMouse();
			selectSpriteHit(hit);
		}

		private function selectSpriteHit(hit:Object):void
		{
			if (!hit) return;
			var baseRgb:uint = uint(hit.baseRgb) & 0x00FFFFFF;

			if (m_paletteMode)
			{
				// Toggle / select that exact swatch in Palette Mode & update strip immediately
				if (m_selectedSwatches[baseRgb])
				{
					removePaletteSwatchFromSelection(baseRgb);
				}
				else
				{
					addPaletteSwatchToSelection(baseRgb);
				};
				// Scroll palette grid so the clicked swatch is visible
				var swIdx:int = m_allPaletteColors.indexOf(baseRgb);
				if (swIdx >= 0)
				{
					var row:int = int(swIdx / 10);
					if (row < m_paletteScrollRow) m_paletteScrollRow = row;
					if (row >= m_paletteScrollRow + 7) m_paletteScrollRow = row - 6;
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
				return;
			};

			// Groups Mode: pick first owner group; clicking same color again cycles to next owner!
			var owners:Array = findOwnerGroups(baseRgb);
			if (owners.length == 0) return;

			var pickIdx:int = owners[0];
			if (owners.length > 1)
			{
				if (m_lastCycleRgb == int(baseRgb))
				{
					m_lastCyclePos = (m_lastCyclePos + 1) % owners.length;
				}
				else
				{
					var curPos:int = owners.indexOf(m_selectedIdx);
					m_lastCyclePos = (curPos >= 0) ? ((curPos + 1) % owners.length) : 0;
				};
				m_lastCycleRgb = int(baseRgb);
				pickIdx = owners[m_lastCyclePos];
			}
			else
			{
				m_lastCycleRgb = int(baseRgb);
				m_lastCyclePos = 0;
			};
			selectGroup(pickIdx);
		}

		private function onStageMouseUp(e:MouseEvent):void
		{
			m_dragSliderIdx = -1;
			m_wheelDragMode = "";
			m_swatchDragMode = 0;
			m_dragSnapshotPushed = false;
		}

		private function applySliderRatio(idx:int, ratio:Number):void
		{
			if (ratio < 0) ratio = 0;
			if (ratio > 1) ratio = 1;
			if (m_sameColorMode)
			{
				var activeList:Array = m_paletteMode
					? m_selectedSwatchOrder
					: getSelectedGroupsMembers();
				if (activeList && activeList.length > 0)
				{
					applySameColorSlider(idx, ratio, activeList);
					return;
				};
			};
			var st:Object = getActiveColorState();
			var r:int = st.r, g:int = st.g, b:int = st.b, a:int = st.a;
			if (idx == 3)
			{
				a = Math.round(ratio * 100);
			}
			else if (m_sliderMode == "rgb")
			{
				var v255:int = Math.round(ratio * 255);
				if (idx == 0) r = v255;
				else if (idx == 1) g = v255;
				else if (idx == 2) b = v255;
			}
			else
			{
				var hsv:Object = SimplePaletteData.rgbToHsv(r, g, b);
				if (idx == 0) hsv.h = Math.round(ratio * 360);
				else if (idx == 1) hsv.s = Math.round(ratio * 100);
				else if (idx == 2) hsv.v = Math.round(ratio * 100);
				var rgb:Object = SimplePaletteData.hsvToRgb(hsv.h, hsv.s, hsv.v);
				r = rgb.r; g = rgb.g; b = rgb.b;
			};
			applyActiveColor(r, g, b, a);
		}

		/** Same Color Mode: adjusts only the dragged channel on each active swatch/group member individually. */
		private function applySameColorSlider(idx:int, ratio:Number, activeList:Array):void
		{
			var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
			var aByte:uint = uint(Math.round(ratio * 255));
			var v255:int = Math.round(ratio * 255);
			var hVal:Number = Math.round(ratio * 360);
			var svVal:Number = Math.round(ratio * 100);

			for (var i:int = 0; i < activeList.length; i++)
			{
				var sRgb:uint = uint(activeList[i]) & 0x00FFFFFF;
				var cur:uint = (lut[sRgb] !== undefined) ? uint(lut[sRgb]) : (0xFF000000 | sRgb);
				var ca:uint = (cur >>> 24) & 0xFF;
				var cr:int = (cur >> 16) & 0xFF;
				var cg:int = (cur >> 8) & 0xFF;
				var cb:int = cur & 0xFF;

				if (idx == 3)
				{
					ca = aByte;
				}
				else if (m_sliderMode == "rgb")
				{
					if (idx == 0) cr = v255;
					else if (idx == 1) cg = v255;
					else if (idx == 2) cb = v255;
				}
				else
				{
					var hsv:Object = SimplePaletteData.rgbToHsv(cr, cg, cb);
					if (idx == 0) hsv.h = hVal;
					else if (idx == 1) hsv.s = svVal;
					else if (idx == 2) hsv.v = svVal;
					var outRgb:Object = SimplePaletteData.hsvToRgb(hsv.h, hsv.s, hsv.v);
					cr = outRgb.r; cg = outRgb.g; cb = outRgb.b;
				};
				m_swatchOverrides[sRgb] = (ca << 24) | ((cr & 0xFF) << 16) | ((cg & 0xFF) << 8) | (cb & 0xFF);
			};

			// Keep group row readouts synced to each selected group's primary swatch when in Groups Mode
			if (!m_paletteMode)
			{
				var selGroups:Array = getSelectedGroupIndices();
				for (var sg:int = 0; sg < selGroups.length; sg++)
				{
					var gIdx:int = int(selGroups[sg]);
					if (!m_groups[gIdx]) continue;
					var primRgb:uint = uint(m_groups[gIdx].basePrim) & 0x00FFFFFF;
					if (m_swatchOverrides[primRgb] !== undefined)
					{
						var pArgb:uint = uint(m_swatchOverrides[primRgb]);
						var st:Object = m_states[gIdx];
						st.r = (pArgb >> 16) & 0xFF;
						st.g = (pArgb >> 8) & 0xFF;
						st.b = pArgb & 0xFF;
						st.a = Math.round((((pArgb >>> 24) & 0xFF) / 255.0) * 100);
						st.editOrder = ++m_editSeq;
					};
				};
			};

			syncSlidersFromSelected();
			refreshRightPanel();
			renderRecoloredSprites();
			if (!m_eyedropperActive)
			{
				saveCurrentAsTempDraft();
			};
		}

		private function onToggleSliderMode(e:MouseEvent):void
		{
			m_sliderMode = (m_sliderMode == "rgb") ? "hsv" : "rgb";
			s_lastSliderMode = m_sliderMode;
			paintSliderModePill();
			syncSlidersFromSelected();
			refreshRightPanel();
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function onRightPanelWheel(e:MouseEvent):void
		{
			if (m_paletteMode)
			{
				m_paletteScrollRow += (e.delta > 0) ? -1 : 1;
				refreshPaletteGrid();
			}
			else
			{
				m_scrollOffset += (e.delta > 0) ? -1 : 1;
				refreshGroupRows();
			};
		}

		private function copyHoveredColor():void
		{
			if (!m_magHit) return;
			var hex:String = HsvWheel.formatHex(uint(m_magHit.outRgb));
			var groupName:String = "";
			var owners:Array = findOwnerGroups(uint(m_magHit.baseRgb));
			if (owners.length > 0) groupName = String(m_groups[owners[0]].name);
			var linkage:String = (m_magHit.crop && m_magHit.crop.label) ? String(m_magHit.crop.label) : "";
			var line:String = CustomColorsDev.copyLine(SimplePaletteData.devMode, groupName, hex, linkage);
			Clipboard.generalClipboard.setData(ClipboardFormats.TEXT_FORMAT, line);
			Ssf2.gameLog("[SimplePaletteView] copy color=" + line);
			Ssf2.MultiplayerManager.notify("Copied " + line);
		}

		private function onKeyDown(e:KeyboardEvent):void
		{
			if (m_eyedropperActive && e.keyCode == Keyboard.ESCAPE)
			{
				cancelEyedropper();
				return;
			};
			if (stage && stage.focus is TextField) return;
			if (e.ctrlKey && e.keyCode == Keyboard.Z)
			{
				if (e.shiftKey) onRedoClick(null);
				else onUndoClick(null);
				return;
			};
			if (e.ctrlKey && e.keyCode == Keyboard.Y)
			{
				onRedoClick(null);
				return;
			};
			if (e.ctrlKey && e.keyCode == Keyboard.C && m_magHit)
			{
				copyHoveredColor();
				e.stopImmediatePropagation();
				return;
			};
			if (m_colorWheelPopup || m_profilePopup || m_sharePopup || m_newGroupPopup || m_charDropdown)
			{
				if (e.keyCode == Keyboard.ESCAPE)
				{
					closeAllPopups();
					closeCharDropdown();
					e.stopImmediatePropagation();
				};
				return;
			};
			if (m_soloUniqueIdx >= 0 && e.keyCode == Keyboard.ESCAPE)
			{
				m_soloUniqueIdx = -1;
				rebuildUniqueDisplayBitmaps();
				renderRecoloredSprites();
				e.stopImmediatePropagation();
				return;
			};
			if (m_helpMode && e.keyCode == Keyboard.ESCAPE)
			{
				onToggleHelpMode(null);
				e.stopImmediatePropagation();
				return;
			};
			if (e.keyCode == Keyboard.ESCAPE)
			{
				// Never let ESC exit Custom Colors (do NOT call preventDefault so AIR can still exit fullscreen!)
				e.stopImmediatePropagation();
				return;
			};
			if (!m_paletteMode && e.keyCode == Keyboard.UP)
			{
				stepVisibleGroup(-1);
			}
			else if (!m_paletteMode && e.keyCode == Keyboard.DOWN)
			{
				stepVisibleGroup(1);
			};
		}

		private function stepVisibleGroup(dir:int):void
		{
			var vis:Array = getVisibleGroupIndices();
			if (vis.length == 0) return;
			var curPos:int = vis.indexOf(m_selectedIdx);
			if (curPos < 0) curPos = 0;
			var nextPos:int = (curPos + dir + vis.length) % vis.length;
			selectGroup(int(vis[nextPos]));
		}

		private function onGamepadPollTick(e:Event):void
		{
			if (m_disposed || !this.visible || m_suspendedForOverlay || s_testActive) return;
			if (stage && stage.focus is TextField) return;
			var SaveData:* = Ssf2.SaveData;
			if (!SaveData || !SaveData.Controllers) return;
			var controllers:* = SaveData.Controllers;
			if (!controllers || controllers.length == 0) return;

			var heldUp:Boolean = false;
			var heldDown:Boolean = false;
			var heldLeft:Boolean = false;
			var heldRight:Boolean = false;
			var downA:Boolean = false;
			var downB:Boolean = false;
			var downShield:Boolean = false;
			var downGrab:Boolean = false;
			var downTaunt:Boolean = false;
			var downStart:Boolean = false;

			for (var i:int = 0; i < controllers.length; i++)
			{
				var pad:* = controllers[i];
				if (!pad) continue;
				if (pad.IsDown(pad._UP)) heldUp = true;
				if (pad.IsDown(pad._DOWN)) heldDown = true;
				if (pad.IsDown(pad._LEFT)) heldLeft = true;
				if (pad.IsDown(pad._RIGHT)) heldRight = true;
				if (pad.IsDown(pad._BUTTON2)) downA = true;
				if (pad.IsDown(pad._BUTTON1)) downB = true;
				if (pad.IsDown(pad._SHIELD)) downShield = true;
				if (pad.IsDown(pad._GRAB)) downGrab = true;
				if (pad.IsDown(pad._TAUNT)) downTaunt = true;
				if (pad.IsDown(pad._START)) downStart = true;
			};

			// B button closes popups / dropdown / solo / eyedropper
			if (downB)
			{
				if (m_padBLetGo)
				{
					m_padBLetGo = false;
					if (m_eyedropperActive) { cancelEyedropper(); return; };
					if (m_colorWheelPopup || m_profilePopup || m_sharePopup || m_newGroupPopup || m_charDropdown)
					{
						closeAllPopups();
						closeCharDropdown();
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (bErr:*) {};
						return;
					};
					if (m_viewPickMode)
					{
						m_viewPickMode = false;
						paintViewBtn();
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (bErrV:*) {};
						return;
					};
					if (m_soloUniqueIdx >= 0)
					{
						m_soloUniqueIdx = -1;
						m_soloColorSetIdx = -1;
						m_soloColorSet = null;
						paintViewBtn();
						rebuildUniqueDisplayBitmaps();
						renderRecoloredSprites();
						m_scrollOffset = 0;
						syncSlidersFromSelected();
						refreshRightPanel();
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (bErr2:*) {};
						return;
					};
					if (m_magSprite && m_magSprite.visible)
					{
						hideMagnifier();
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (bErr3:*) {};
						return;
					};
				};
			}
			else
			{
				m_padBLetGo = true;
			};

			// Shield: cycle RGB -> HSV -> Color Wheel -> RGB (works even when Color Wheel is open!)
			if (downShield && (!m_profilePopup && !m_sharePopup && !m_newGroupPopup && !m_charDropdown && !m_eyedropperActive))
			{
				if (m_padShieldLetGo)
				{
					m_padShieldLetGo = false;
					if (m_colorWheelPopup)
					{
						closeAllPopups();
						if (m_sliderMode != "rgb") onToggleSliderMode(null);
						Ssf2.MultiplayerManager.notify("Slider Mode: RGB");
					}
					else if (m_sliderMode == "rgb")
					{
						onToggleSliderMode(null);
						Ssf2.MultiplayerManager.notify("Slider Mode: HSV");
					}
					else
					{
						openColorWheelPopup(false);
						Ssf2.MultiplayerManager.notify("Slider Mode: Color Wheel");
					};
					return;
				};
			}
			else if (!downShield)
			{
				m_padShieldLetGo = true;
			};

			// Color Wheel gamepad control when Color Wheel is open!
			if (m_colorWheelPopup)
			{
				if (downA)
				{
					if (m_padALetGo)
					{
						m_padALetGo = false;
						m_padWheelHueMode = !m_padWheelHueMode;
						Ssf2.MultiplayerManager.notify(m_padWheelHueMode ? "Color Wheel: Hue Bar (Up/Down)" : "Color Wheel: SV Square (Stick/D-Pad)");
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (waErr:*) {};
					};
				}
				else m_padALetGo = true;

				if (downGrab)
				{
					if (m_padGrabLetGo)
					{
						m_padGrabLetGo = false;
						onFlashGroupClick(null);
					};
				}
				else m_padGrabLetGo = true;

				if (heldUp || heldDown || heldLeft || heldRight)
				{
					if (heldUp) m_padUpHold++; else m_padUpHold = 0;
					if (heldDown) m_padDownHold++; else m_padDownHold = 0;
					if (heldLeft) m_padLeftHold++; else m_padLeftHold = 0;
					if (heldRight) m_padRightHold++; else m_padRightHold = 0;
					var anyFirst:Boolean = (m_padUpHold == 1 || m_padDownHold == 1 || m_padLeftHold == 1 || m_padRightHold == 1);
					if (anyFirst && !m_wheelForTheme) pushUndoSnapshot();

					if (m_padWheelHueMode)
					{
						var hDir:int = (heldDown || heldRight) ? 1 : -1;
						var newH:Number = (m_wheelHue + hDir * 3.5 + 360) % 360;
						updateWheelHue((newH / 360.0) * WHEEL_SV_SIZE);
					}
					else
					{
						var dS:Number = (heldRight ? 0.022 : 0) - (heldLeft ? 0.022 : 0);
						var dV:Number = (heldUp ? 0.022 : 0) - (heldDown ? 0.022 : 0);
						var newS:Number = Math.max(0, Math.min(1, m_wheelSat + dS));
						var newV:Number = Math.max(0, Math.min(1, m_wheelVal + dV));
						updateWheelSv(newS * WHEEL_SV_SIZE, (1 - newV) * WHEEL_SV_SIZE);
					};
				}
				else
				{
					m_padUpHold = 0; m_padDownHold = 0; m_padLeftHold = 0; m_padRightHold = 0;
				};
				return;
			};

			// Block main editor gamepad shortcuts while another modal popup is open
			if (m_profilePopup || m_sharePopup || m_newGroupPopup || m_charDropdown || m_eyedropperActive) return;

			// Magnifier active: Stick/D-Pad nudges 1 pixel at a time, A picks hovered pixel!
			if (m_magSprite && m_magSprite.visible && m_magHit)
			{
				var mdx:int = (heldRight ? 1 : 0) - (heldLeft ? 1 : 0);
				var mdy:int = (heldDown ? 1 : 0) - (heldUp ? 1 : 0);
				if (mdx != 0 || mdy != 0)
				{
					m_magPadDirHold++;
					if (m_magPadDirHold == 1 || (m_magPadDirHold > 14 && (m_magPadDirHold % 4) == 0))
					{
						nudgeMagnifierByPixel(mdx, mdy);
					};
				}
				else
				{
					m_magPadDirHold = 0;
				};

				if (downA)
				{
					if (m_padALetGo)
					{
						m_padALetGo = false;
						selectSpriteHit(m_magHit);
					};
				}
				else m_padALetGo = true;

				if (downGrab)
				{
					if (m_padGrabLetGo) { m_padGrabLetGo = false; onFlashGroupClick(null); };
				}
				else m_padGrabLetGo = true;

				if (downStart)
				{
					if (m_padStartLetGo) { m_padStartLetGo = false; onTestClick(null); };
				}
				else m_padStartLetGo = true;
				return;
			};

			if (heldUp || heldDown || heldLeft || heldRight || downA || downShield || downGrab || downTaunt || downStart)
			{
				if (!m_padUsingGamepad)
				{
					m_padUsingGamepad = true;
					highlightGamepadSlider();
				};
			};

			// Up / Down: navigate groups
			if (heldUp)
			{
				m_padUpHold++;
				if (m_padUpHold == 1 || (m_padUpHold > 14 && (m_padUpHold % 5) == 0))
				{
					if (!m_paletteMode) stepVisibleGroup(-1);
				};
			}
			else m_padUpHold = 0;

			if (heldDown)
			{
				m_padDownHold++;
				if (m_padDownHold == 1 || (m_padDownHold > 14 && (m_padDownHold % 5) == 0))
				{
					if (!m_paletteMode) stepVisibleGroup(1);
				};
			}
			else m_padDownHold = 0;

			// Left / Right: adjust active slider smoothly
			if (heldLeft || heldRight)
			{
				var dir:int = heldRight ? 1 : -1;
				if (heldLeft) m_padLeftHold++; else m_padLeftHold = 0;
				if (heldRight) m_padRightHold++; else m_padRightHold = 0;
				var holdFrames:int = heldRight ? m_padRightHold : m_padLeftHold;
				if (holdFrames == 1) pushUndoSnapshot();
				var step:Number = (holdFrames > 18) ? 0.02 : 0.008;
				nudgeActiveSliderByDelta(m_padSliderIdx, dir * step);
			}
			else
			{
				m_padLeftHold = 0;
				m_padRightHold = 0;
			};

			// A button: cycle active slider channel (R/H -> G/S -> B/V -> Alpha)
			if (downA)
			{
				if (m_padALetGo)
				{
					m_padALetGo = false;
					m_padSliderIdx = (m_padSliderIdx + 1) % 4;
					highlightGamepadSlider();
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (aErr:*) {};
				};
			}
			else m_padALetGo = true;

			// Grab: flash active group
			if (downGrab)
			{
				if (m_padGrabLetGo)
				{
					m_padGrabLetGo = false;
					onFlashGroupClick(null);
				};
			}
			else m_padGrabLetGo = true;

			// Taunt: switch to next fighter
			if (downTaunt)
			{
				if (m_padTauntLetGo)
				{
					m_padTauntLetGo = false;
					switchToAdjacentFighter(1);
					return;
				};
			}
			else m_padTauntLetGo = true;

			// Start: launch TEST Training Mode
			if (downStart)
			{
				if (m_padStartLetGo)
				{
					m_padStartLetGo = false;
					onTestTrainingClick(null);
				};
			}
			else m_padStartLetGo = true;
		}

		private function highlightGamepadSlider():void
		{
			if (!m_sliderLabels) return;
			for (var i:int = 0; i < m_sliderLabels.length; i++)
			{
				var lbl:TextField = m_sliderLabels[i] as TextField;
				if (!lbl) continue;
				lbl.textColor = (m_padUsingGamepad && i == m_padSliderIdx) ? 0xFFCC00 : 0xFFFFFF;
			};
		}

		private function nudgeActiveSliderByDelta(idx:int, delta:Number):void
		{
			var st:Object = getActiveColorState();
			var curRatio:Number = 0;
			if (idx == 3)
			{
				curRatio = st.a / 100.0;
			}
			else if (m_sliderMode == "rgb")
			{
				curRatio = (idx == 0 ? st.r : (idx == 1 ? st.g : st.b)) / 255.0;
			}
			else
			{
				var hsv:Object = SimplePaletteData.rgbToHsv(st.r, st.g, st.b);
				curRatio = (idx == 0 ? (hsv.h / 360.0) : (idx == 1 ? (hsv.s / 100.0) : (hsv.v / 100.0)));
			};
			applySliderRatio(idx, curRatio + delta);
		}

		private function onToggleChecker(e:MouseEvent):void
		{
			m_checkerOn = !m_checkerOn;
			redrawPreviewBg();
		}

		private function onToggleHelpMode(e:MouseEvent = null):void
		{
			m_helpMode = !m_helpMode;
			if (!m_helpMode && m_helpTooltip)
			{
				m_helpTooltip.visible = false;
			};
			if (m_helpMode)
			{
				hideMagnifier();
				Ssf2.MultiplayerManager.notify("Help Tooltips ON — hover any control (click ? again to turn off)");
			}
			else
			{
				Ssf2.MultiplayerManager.notify("Help Tooltips OFF");
			};
			// Refresh ? button highlight
			if (m_helpBtn)
			{
				m_helpBtn.graphics.clear();
				m_helpBtn.graphics.beginFill(m_helpMode ? 0xD97706 : m_theme.dark, 1);
				m_helpBtn.graphics.lineStyle(1.5, 0x000000, 1);
				m_helpBtn.graphics.drawRoundRect(0, 0, 20, 20, 4, 4);
				m_helpBtn.graphics.endFill();
				m_helpBtn.graphics.lineStyle(1, m_helpMode ? 0xFFFFFF : m_theme.accent, 0.9);
				m_helpBtn.graphics.drawRoundRect(1, 1, 18, 18, 3, 3);
			};
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
		}

		private function getHelpInfoAt(mx:Number, my:Number):Object
		{
			// Top bar (y: 0..32)
			if (my <= 32)
			{
				if (mx >= 114 && mx <= 308) return { title: "COSTUME NAME", desc: "Type a name for your custom costume.", pad: "" };
				if (mx >= 309 && mx <= 356) return { title: "SAVE COSTUME", desc: "Saves this costume to your local costume list.", pad: "" };
				if (mx >= 370 && mx <= 398) return { title: "HELP TOOLTIPS (?)", desc: "Toggle hover explanations & gamepad hints on or off.", pad: "Pad: B / ESC to exit Help" };
				if (mx >= 399 && mx <= 472) return { title: "COSTUMES", desc: "Load built-in (#1, #2...) or saved custom costumes.", pad: "" };
				if (mx >= 473 && mx <= 526) return { title: "SHARE & COLOR SHEETS", desc: "Copy/Save pixel-perfect PNG sheets (with code embedded), Export Multiple, or Copy/Paste JSON.", pad: "" };
				if (mx >= 527 && mx <= 592) return { title: "SETTINGS", desc: "Creator Name, UI Theme (Auto/Presets/Custom), Art BG, Stage, Music, Hidden/Extra Sprites, Dev mode.", pad: "" };
				if (mx >= 593) return { title: "BACK", desc: "Return to the Palette Maker character select grid.", pad: "" };
				return { title: "CUSTOM COLORS", desc: "Beginner-friendly palette editor for SSF2.", pad: "Pad: Up/Down=Groups, Left/Right=Slider, A=Next Slider, Start=Test" };
			};
			// Fighter switcher bar (x: 8..366, y: 38..62)
			if (mx >= 8 && mx <= 366 && my >= 36 && my <= 64)
			{
				if (mx <= 42 || mx >= 332) return { title: "SWITCH FIGHTER", desc: "Jump to the previous or next fighter.", pad: "Pad: Taunt = Next Fighter" };
				if (mx >= 278 && mx <= 331 && PaletteMakerUtils.isLinkedFormPair(m_statsName))
					return { title: "LINKED FORM", desc: "Switch directly to this fighter's linked form (Zelda/Sheik or Bowser/Giga).", pad: "" };
				return { title: "FIGHTER DROPDOWN", desc: "Click to open a scrollable list of all 46 fighters.", pad: "Pad: Taunt = Next Fighter" };
			};
			// Left Preview Stage Area (x: 8..366, y: 66..249)
			if (mx >= 8 && mx <= 366 && my >= 66 && my <= 249)
			{
				if (my <= 88)
				{
					if (mx <= 68) return { title: "UNDO / REDO", desc: "Step backward or forward through edits (Ctrl+Z / Ctrl+Y).", pad: "" };
					if (mx >= 176 && mx <= 224) return { title: "TEST IN TRAINING", desc: "Try your live costume in Training Mode (pause for screenshot tools!).", pad: "Pad: Start = Launch TEST" };
					if (mx >= 225 && mx <= 272) return { title: "FLASH GROUP", desc: "Flashes the active group's pixels on PA & unique sprites (auto-scrolls!).", pad: "Pad: Grab = Flash" };
					if (mx >= 273 && mx <= 316) return { title: "VIEW SOLO SPRITE", desc: "Click VIEW then click any unique sprite to solo-zoom it and filter its color groups (click ALL to exit).", pad: "Pad: B = Exit Solo" };
					if (mx >= 317) return { title: "RESET COSTUME", desc: "Resets the entire costume back to Base.", pad: "" };
				};
				if (mx <= 168)
					return { title: "PORTRAIT (PA)", desc: "Hover for pixel magnifier (red dot marks pixel). Click to pick color.", pad: "Pad: Stick/D-Pad = 1px nudge, A = Pick" };
				return { title: "UNIQUE SPRITES (3x4)", desc: "Wheel to scroll. Click pixel to pick. Use VIEW to Solo-Zoom a sprite!", pad: "Pad: Stick/D-Pad = 1px nudge, A = Pick, B = Exit Solo" };
			};
			// Active Swatch Strip (x: 8..366, y: 250..274)
			if (mx >= 8 && mx <= 366 && my >= 250 && my <= 274)
			{
				if (mx >= 174 && mx <= 225) return { title: "ISOLATE", desc: "Shows sprites that use a color in the current selection.", pad: "" };
				if (mx >= 226 && mx <= 270) return { title: "SAME COLOR MODE", desc: "Edits only the dragged channel individually on every active color (great for Alpha!).", pad: "" };
				if (mx >= 271) return { title: "SWITCH PRIMARY / ACTIVE", desc: "Cycles which swatch anchors the shading ramp (or active hidden color).", pad: "" };
				return { title: "ACTIVE SWATCHES", desc: "Shows every color in the active group. Click a swatch to make it Primary.", pad: "" };
			};
			// Right Panel: Groups / Palette Mode (x: 374..632, y: 38..274)
			if (mx >= 374 && my >= 36 && my <= 274)
			{
				if (my >= 242)
				{
					if (mx <= 460) return { title: "PALETTE / GROUPS MODE", desc: "Switch between body-part Color Groups and individual Swatch Palette Mode.", pad: "" };
					if (mx <= 548) return { title: "NEW / SAVE GROUP", desc: "Pick swatches in Palette Mode to create or update your own custom color group.", pad: "" };
					return { title: "MULTI-SELECT", desc: "Select multiple color groups at once to recolor them together.", pad: "" };
				};
				if (m_paletteMode)
					return { title: "COLOR PALETTE GRID", desc: "Click or drag to select swatches. Sorted by rainbow hue + neutrals.", pad: "" };
				return { title: "COLOR GROUPS", desc: "Click a body-part group to edit & flash it. Groups with * are hidden-sprite colors.", pad: "Pad: Up / Down = Select Group" };
			};
			// Bottom Slider Dock (y: 276..356)
			if (my >= 275)
			{
				if (mx <= 148)
				{
					if (my <= 304) return { title: "RGB / HSV / WHEEL", desc: "Cycle between RGB sliders, HSV sliders, and the Color Wheel.", pad: "Pad: Shield = Cycle RGB / HSV / Wheel" };
					if (mx <= 82) return { title: "COLOR WHEEL & HEX", desc: "Click the swatch for the HSV Color Wheel, or click the hex code to type one.", pad: "Pad: Shield=Open/Close, D-Pad=Move, A=SV/Hue" };
					if (my <= 329) return { title: "RESET GROUP", desc: "Resets only the active color group back to its default color.", pad: "" };
					return { title: "EYEDROPPER (PICK)", desc: "Pick any color on screen with live preview. Click again to cancel.", pad: "Pad: B = Cancel Pick" };
				};
				return { title: "COLOR SLIDERS", desc: "Drag R/G/B (or H/S/V) and Alpha sliders to recolor the active group live.", pad: "Pad: Left/Right = Adjust, A (Confirm) = Cycle Slider" };
			};
			return null;
		}

		private function updateHelpTooltip(mx:Number, my:Number):void
		{
			var info:Object = getHelpInfoAt(mx, my);
			if (!info)
			{
				if (m_helpTooltip) m_helpTooltip.visible = false;
				return;
			};
			if (!m_helpTooltip)
			{
				m_helpTooltip = new Sprite();
				m_helpTooltip.mouseEnabled = false;
				m_helpTooltip.mouseChildren = false;
			};
			if (m_helpTooltip.parent != m_popupLayer)
			{
				m_popupLayer.addChild(m_helpTooltip);
			};
			while (m_helpTooltip.numChildren > 0) m_helpTooltip.removeChildAt(0);

			var maxW:Number = 224;
			var tTf:TextField = makeText(String(info.title), 9, 0xFFCC00, true, true);
			tTf.x = 8; tTf.y = 6;

			var dTf:TextField = new TextField();
			dTf.defaultTextFormat = new TextFormat("_sans", 8.5, 0xFFFFFF, false);
			dTf.wordWrap = true;
			dTf.multiline = true;
			dTf.autoSize = TextFieldAutoSize.LEFT;
			dTf.selectable = false;
			dTf.mouseEnabled = false;
			dTf.width = maxW - 16;
			dTf.text = String(info.desc);
			dTf.filters = [makeOutlineFilter()];
			dTf.x = 8;
			dTf.y = tTf.y + tTf.height + 2;

			var totalH:Number = dTf.y + dTf.height + 6;
			var pTf:TextField = null;
			if (info.pad && String(info.pad).length > 0)
			{
				pTf = new TextField();
				pTf.defaultTextFormat = new TextFormat("_sans", 8, 0x7DD3FC, true);
				pTf.wordWrap = true;
				pTf.multiline = true;
				pTf.autoSize = TextFieldAutoSize.LEFT;
				pTf.selectable = false;
				pTf.mouseEnabled = false;
				pTf.width = maxW - 16;
				pTf.text = String(info.pad);
				pTf.filters = [makeOutlineFilter()];
				pTf.x = 8;
				pTf.y = dTf.y + dTf.height + 3;
				totalH = pTf.y + pTf.height + 6;
			};

			var boxW:Number = Math.min(maxW, Math.max(tTf.width + 16, Math.max(dTf.textWidth + 20, pTf ? (pTf.textWidth + 20) : 0)));
			var bg:Shape = new Shape();
			bg.graphics.beginFill(0x0A1018, 0.96);
			bg.graphics.lineStyle(1.5, 0x000000, 1);
			bg.graphics.drawRoundRect(0, 0, boxW, totalH, 6, 6);
			bg.graphics.endFill();
			bg.graphics.lineStyle(1, m_theme.accent, 0.9);
			bg.graphics.drawRoundRect(1, 1, boxW - 2, totalH - 2, 5, 5);
			m_helpTooltip.addChild(bg);
			m_helpTooltip.addChild(tTf);
			m_helpTooltip.addChild(dTf);
			if (pTf) m_helpTooltip.addChild(pTf);

			var tx:Number = mx + 14;
			var ty:Number = my + 16;
			if (tx + boxW > m_w - 6) tx = mx - boxW - 10;
			if (ty + totalH > m_h - 6) ty = my - totalH - 10;
			if (tx < 6) tx = 6;
			if (ty < 6) ty = 6;
			m_helpTooltip.x = Math.round(tx);
			m_helpTooltip.y = Math.round(ty);
			m_helpTooltip.visible = true;
			if (m_helpTooltip.parent == m_popupLayer)
			{
				m_popupLayer.setChildIndex(m_helpTooltip, m_popupLayer.numChildren - 1);
			};
		}

		private function onFlashGroupClick(e:MouseEvent):void
		{
			if (m_flashTimer != 0) clearTimeout(m_flashTimer);
			if (m_paletteMode)
			{
				m_flashIdx = -1;
				m_flashRgbSet = m_selectedSwatches;
			}
			else
			{
				var selGroups:Array = getSelectedGroupIndices();
				if (selGroups.length > 1)
				{
					m_flashIdx = -1;
					m_flashRgbSet = new Dictionary();
					var mems:Array = getSelectedGroupsMembers();
					for (var fm:int = 0; fm < mems.length; fm++) m_flashRgbSet[uint(mems[fm])] = true;
				}
				else
				{
					m_flashIdx = m_selectedIdx;
					m_flashRgbSet = null;
				};
			};
			renderRecoloredSprites();
			// Auto-scroll the 3x4 unique sprite grid if the flashed colors live on an off-screen unique sprite!
			scrollUniqueSpriteIntoViewForFlash();
			m_flashTimer = setTimeout(function():void
			{
				m_flashTimer = 0;
				m_flashIdx = -1;
				m_flashRgbSet = null;
				renderRecoloredSprites();
			}, 380);
		}

		private function scrollUniqueSpriteIntoViewForFlash():void
		{
			if (!m_srcSheet || m_uniqueTotalRows <= UNIQUE_VIS_ROWS || m_uniqueBitmaps.length == 0) return;
			var targetSet:Dictionary = new Dictionary();
			var hasAny:Boolean = false;
			if (m_flashRgbSet)
			{
				for (var fk:* in m_flashRgbSet) { targetSet[uint(fk) & 0x00FFFFFF] = true; hasAny = true; };
			}
			else if (m_flashIdx >= 0 && m_flashIdx < m_groups.length)
			{
				var g:Object = m_groups[m_flashIdx];
				if (String(g.id) == "hidden_colors")
				{
					targetSet[uint(g.basePrim) & 0x00FFFFFF] = true;
					hasAny = true;
				}
				else
				{
					var ms:Array = g.members as Array;
					for (var mi:int = 0; mi < ms.length; mi++) { targetSet[uint(ms[mi]) & 0x00FFFFFF] = true; hasAny = true; };
				};
			};
			if (!hasAny) return;

			// Check if any currently visible unique sprite already shows these colors
			var firstMatch:Object = null;
			for (var i:int = 0; i < m_uniqueBitmaps.length; i++)
			{
				var entry:Object = m_uniqueBitmaps[i];
				var c:Object = entry.crop;
				if (!c) continue;
				var vec:Vector.<uint> = m_srcSheet.getVector(new Rectangle(c.x, c.y, c.w, c.h));
				var matched:Boolean = false;
				for (var vi:int = 0; vi < vec.length; vi++)
				{
					var px:uint = vec[vi];
					if ((px >>> 24) > 0 && targetSet[px & 0x00FFFFFF])
					{
						matched = true;
						break;
					};
				};
				if (matched)
				{
					var r0:int = int(entry.placedRow);
					var rs:int = Math.max(1, int(entry.rowSpan));
					if (r0 >= m_uniqueScrollRow && (r0 + rs) <= (m_uniqueScrollRow + UNIQUE_VIS_ROWS))
					{
						return; // Already visible!
					};
					if (!firstMatch) firstMatch = entry;
				};
			};

			if (firstMatch)
			{
				var tr:int = int(firstMatch.placedRow);
				var trs:int = Math.max(1, int(firstMatch.rowSpan));
				if (tr < m_uniqueScrollRow)
				{
					m_uniqueScrollRow = tr;
				}
				else
				{
					m_uniqueScrollRow = (tr + trs) - UNIQUE_VIS_ROWS;
				};
				applyUniqueScroll();
			};
		}

		private function onResetCostumeBaseClick(e:MouseEvent):void
		{
			pushUndoSnapshot();
			for (var i:int = 0; i < m_groups.length; i++)
			{
				if (m_groups[i].hasOwnProperty("origBasePrim"))
				{
					m_groups[i].basePrim = uint(m_groups[i].origBasePrim) & 0x00FFFFFF;
				};
			};
			initDefaultStates();
			if (m_baseTemplate)
			{
				m_swatchOverrides = SimplePaletteData.extractExactSwatchMap(m_baseTemplate);
			};
			for (var si:int = 0; si < m_allPaletteColors.length; si++)
			{
				var srgb:uint = uint(m_allPaletteColors[si]) & 0x00FFFFFF;
				if (m_swatchOverrides[srgb] === undefined)
				{
					m_swatchOverrides[srgb] = 0xFF000000 | srgb;
				};
			};
			clearPaletteSelection();
			m_textureMasks = [];
			m_savedNameText = "Default " + capitalize(m_statsName);
			if (m_nameInput) m_nameInput.text = m_savedNameText;
			syncSlidersFromSelected();
			refreshRightPanel();
			renderRecoloredSprites();
			saveCurrentAsTempDraft();
			Ssf2.MultiplayerManager.notify("Reset costume to base");
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (err:*) {};
		}

		private function onResetGroupClick(e:MouseEvent):void
		{
			pushUndoSnapshot();
			removeMasksForRgbs(activeMemberRgbs());
			if (m_paletteMode)
			{
				for (var k:* in m_selectedSwatches)
				{
					if (m_selectedSwatches[k]) delete m_swatchOverrides[uint(k)];
				};
				if (m_selectedSwatchOrder.length > 0)
				{
					m_paletteFocusRgb = int(m_selectedSwatchOrder[0]);
				};
				m_paletteSelectionTinted = false;
				m_paletteAppliedTarget = null;
				syncSlidersFromSelected();
				refreshRightPanel();
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
			}
			else
			{
				var selGroups:Array = getSelectedGroupIndices();
				for (var ri:int = 0; ri < selGroups.length; ri++)
				{
					var gIdx:int = int(selGroups[ri]);
					var g:Object = m_groups[gIdx];
					if (!g) continue;
					if (g.hasOwnProperty("origBasePrim"))
					{
						g.basePrim = uint(g.origBasePrim) & 0x00FFFFFF;
					};
					var defRgb:uint = uint(g.defTarget);
					var rSt:Object = m_states[gIdx];
					rSt.r = (defRgb >> 16) & 0xFF;
					rSt.g = (defRgb >> 8) & 0xFF;
					rSt.b = defRgb & 0xFF;
					rSt.a = 100;
					rSt.editOrder = (g.isFxGroup == true) ? 0 : (++m_editSeq);
					var rMems:Array = g.members as Array;
					for (var rm:int = 0; rm < rMems.length; rm++)
					{
						delete m_swatchOverrides[uint(rMems[rm]) & 0x00FFFFFF];
					};
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
			};
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (err:*) {};
		}

		private function switchToAdjacentFighter(dir:int):void
		{
			var list:Array = SimplePaletteData.getAllCharacters();
			var idx:int = list.indexOf(m_statsName);
			if (idx < 0) idx = 0;
			var nextIdx:int = (idx + dir + list.length) % list.length;
			switchToFighter(String(list[nextIdx]));
		}

		private function closeCharDropdown():void
		{
			if (m_charDropdown && m_charDropdown.parent)
			{
				m_charDropdown.parent.removeChild(m_charDropdown);
			};
			m_charDropdown = null;
		}

		private function onToggleCharDropdown(e:MouseEvent):void
		{
			e.stopPropagation();
			if (m_charDropdown)
			{
				closeCharDropdown();
				return;
			};
			openCharDropdown();
		}

		private function openCharDropdown():void
		{
			closeCharDropdown();
			hideMagnifier();
			var list:Array = SimplePaletteData.getAllCharacters();
			var pop:Sprite = new Sprite();

			var backdrop:Sprite = new Sprite();
			backdrop.graphics.beginFill(0x000000, 0.01);
			backdrop.graphics.drawRect(0, 0, m_w, m_h);
			backdrop.graphics.endFill();
			backdrop.addEventListener(MouseEvent.CLICK, function(ev:MouseEvent):void { closeCharDropdown(); });
			pop.addChild(backdrop);

			var ddW:Number = 224;
			var visRows:int = 9;
			var rowH:Number = 22;
			var ddH:Number = visRows * rowH + 8;
			var ddX:Number = 75;
			var ddY:Number = 64;

			var box:Sprite = new Sprite();
			box.x = ddX;
			box.y = ddY;
			box.graphics.beginFill(m_theme.barBot, 0.98);
			box.graphics.lineStyle(2, 0x000000, 1);
			box.graphics.drawRoundRect(0, 0, ddW, ddH, 6, 6);
			box.graphics.endFill();
			box.graphics.lineStyle(1, m_theme.accent, 0.9);
			box.graphics.drawRoundRect(1, 1, ddW - 2, ddH - 2, 5, 5);
			pop.addChild(box);

			var rowsLayer:Sprite = new Sprite();
			rowsLayer.x = 4;
			rowsLayer.y = 4;
			box.addChild(rowsLayer);

			var scrollOff:int = Math.max(0, Math.min(list.length - visRows, list.indexOf(m_statsName) - 3));
			var maxScr:int = Math.max(0, list.length - visRows);

			var sbTrack:Shape = new Shape();
			sbTrack.graphics.beginFill(0x050C07, 0.9);
			sbTrack.graphics.drawRoundRect(ddW - 10, 4, 6, ddH - 8, 3, 3);
			sbTrack.graphics.endFill();
			box.addChild(sbTrack);
			var sbThumb:Shape = new Shape();
			box.addChild(sbThumb);

			var renderRows:Function = function():void
			{
				while (rowsLayer.numChildren > 0) rowsLayer.removeChildAt(0);
				if (scrollOff < 0) scrollOff = 0;
				if (scrollOff > maxScr) scrollOff = maxScr;
				for (var vi:int = 0; vi < visRows; vi++)
				{
					var idx:int = scrollOff + vi;
					if (idx >= list.length) break;
					var cid:String = String(list[idx]);
					var isCur:Boolean = (cid == m_statsName);
					var rSp:Sprite = new Sprite();
					rSp.y = vi * rowH;
					rSp.buttonMode = true;
					rSp.useHandCursor = true;
					rSp.graphics.beginFill(isCur ? m_theme.boxSel : m_theme.dark, isCur ? 0.98 : 0.78);
					rSp.graphics.drawRoundRect(0, 0, ddW - 18, rowH - 2, 3, 3);
					rSp.graphics.endFill();

					var iconX:Number = 6;
					try
					{
						var sIcon:MovieClip = PaletteMakerUtils.getSeriesIcon(cid);
						if (sIcon)
						{
							sIcon.gotoAndStop(1);
							var sb:Rectangle = sIcon.getBounds(sIcon);
							if (sb.height > 0)
							{
								var isc:Number = 14 / sb.height;
								sIcon.scaleX = isc;
								sIcon.scaleY = isc;
								sIcon.x = -sb.x * isc;
								sIcon.y = -sb.y * isc + 3;
								sIcon.transform.colorTransform = new ColorTransform(0, 0, 0, 1, 255, 255, 255, 0);
								var iw:Sprite = new Sprite();
								iw.x = iconX;
								iw.addChild(sIcon);
								iw.filters = [makeOutlineFilter()];
								rSp.addChild(iw);
								iconX += Math.max(16, sb.width * isc + 5);
							};
						};
					}
					catch (icErr:*)
					{
					};
					var expRec:Object = SimplePaletteData.getExpansionEntry(cid);
					var dName:String = (expRec && expRec.displayName) ? String(expRec.displayName) : PaletteMakerUtils.displayNameFor(cid);
					if (!dName || dName.length == 0) dName = cid;
					var labelStr:String = dName.toUpperCase();
					if (expRec)
					{
						labelStr += expRec.isEcho ? " [ALT]" : " [EXP]";
					};
					var nTf:TextField = makeText(labelStr, 9, expRec ? 0xD8F3DC : 0xFFFFFF, true, true);
					nTf.x = iconX;
					nTf.y = 3;
					rSp.addChild(nTf);
					bindCharDropdownRow(rSp, cid, ddW - 18, rowH - 2, isCur);
					rowsLayer.addChild(rSp);
				};
				sbThumb.graphics.clear();
				if (maxScr > 0)
				{
					var th:Number = Math.max(18, Math.round((ddH - 8) * (visRows / list.length)));
					var ty:Number = 4 + Math.round(((ddH - 8) - th) * (scrollOff / maxScr));
					sbThumb.graphics.beginFill(m_theme.accent, 0.95);
					sbThumb.graphics.drawRoundRect(ddW - 9, ty, 4, th, 2, 2);
					sbThumb.graphics.endFill();
				};
			};
			renderRows();

			box.addEventListener(MouseEvent.MOUSE_WHEEL, function(we:MouseEvent):void
			{
				scrollOff += (we.delta > 0) ? -2 : 2;
				renderRows();
				we.stopPropagation();
			});

			m_charDropdown = pop;
			m_popupLayer.addChild(pop);
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
		}

		private function bindCharDropdownRow(rSp:Sprite, cid:String, rw:Number, rh:Number, isCur:Boolean):void
		{
			rSp.addEventListener(MouseEvent.ROLL_OVER, function(e:MouseEvent):void
			{
				rSp.graphics.clear();
				rSp.graphics.beginFill(m_theme.boxHover, 0.98);
				rSp.graphics.drawRoundRect(0, 0, rw, rh, 3, 3);
				rSp.graphics.endFill();
			});
			rSp.addEventListener(MouseEvent.ROLL_OUT, function(e:MouseEvent):void
			{
				rSp.graphics.clear();
				rSp.graphics.beginFill(isCur ? m_theme.boxSel : m_theme.dark, isCur ? 0.98 : 0.78);
				rSp.graphics.drawRoundRect(0, 0, rw, rh, 3, 3);
				rSp.graphics.endFill();
			});
			rSp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				closeCharDropdown();
				switchToFighter(cid);
			});
		}

		private function switchToFighter(targetStatsName:String):void
		{
			if (!targetStatsName || targetStatsName == m_statsName) return;
			saveCurrentAsTempDraft();
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
			var menu:PaletteMakerMenu = (Ssf2.MenuController && Ssf2.MenuController.paletteMakerMenu)
				? (Ssf2.MenuController.paletteMakerMenu as PaletteMakerMenu) : null;
			if (menu)
			{
				menu.switchSimpleCharacter(targetStatsName);
			};
		}

		// =========================================================
		// PALETTE MODE & NEW GROUP
		// =========================================================

		private function onTogglePaletteMode(e:MouseEvent):void
		{
			m_paletteMode = !m_paletteMode;
			m_hoverPaletteSwatchRgb = -1;
			renderRecoloredSprites();
			var tf:TextField = m_paletteModeBtn.getChildByName("lbl") as TextField;
			if (tf)
			{
				tf.text = m_paletteMode ? "GROUPS" : "PALETTE";
				tf.x = Math.round((84 - tf.width) * 0.5);
			};
			if (m_paletteMode && m_paletteFocusRgb < 0 && m_allPaletteColors.length > 0)
			{
				m_paletteFocusRgb = int(m_allPaletteColors[0]);
			};
			syncSlidersFromSelected();
			refreshRightPanel();
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
		}

		private function onNewGroupClick(e:MouseEvent):void
		{
			if (!m_paletteMode)
			{
				m_paletteMode = true;
				m_selectedSwatches = new Dictionary();
				var tf:TextField = m_paletteModeBtn.getChildByName("lbl") as TextField;
				if (tf)
				{
					tf.text = "GROUPS";
					tf.x = Math.round((84 - tf.width) * 0.5);
				};
				refreshRightPanel();
				Ssf2.MultiplayerManager.notify("Select swatches in Palette Mode, then click NEW GROUP again!");
				return;
			};
			var sel:Array = [];
			for (var k:* in m_selectedSwatches)
			{
				if (m_selectedSwatches[k]) sel.push(uint(k));
			};
			if (sel.length == 0)
			{
				Ssf2.MultiplayerManager.notify("Click 1 or more swatches first!");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (err:*) {};
				return;
			};
			if (m_editingCustomGroupId)
			{
				for (var ei:int = 0; ei < m_groups.length; ei++)
				{
					if (String(m_groups[ei].id) == m_editingCustomGroupId)
					{
						m_groups[ei].members = sel.concat();
						m_groups[ei].basePrim = uint(sel[0]) & 0x00FFFFFF;
						persistGroupEdit(m_groups[ei], String(m_groups[ei].name), sel);
						Ssf2.MultiplayerManager.notify("Updated \"" + m_groups[ei].name + "\" (" + sel.length + " colors)");
						break;
					};
				};
				m_editingCustomGroupId = null;
				m_paletteMode = false;
				m_selectedSwatches = new Dictionary();
				var pTf:TextField = m_paletteModeBtn.getChildByName("lbl") as TextField;
				if (pTf) { pTf.text = "PALETTE"; pTf.x = Math.round((84 - pTf.width) * 0.5); };
				var nTf:TextField = m_newGroupBtn.getChildByName("lbl") as TextField;
				if (nTf) { nTf.text = "NEW GROUP"; nTf.x = Math.round((84 - nTf.width) * 0.5); };
				refreshRightPanel();
				saveCurrentAsTempDraft();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
				return;
			};
			openNewGroupPopup(sel);
		}

		private function openNewGroupPopup(members:Array):void
		{
			closeAllPopups();
			var pop:Sprite = createModalBackdrop();
			var box:Sprite = createModalPanel(260, 118);
			pop.addChild(box);

			var title:TextField = makeText("NEW COLOR GROUP (" + members.length + " COLORS)", 10, 0xFFFFFF, true, true);
			title.x = 12; title.y = 10; box.addChild(title);

			var inpBg:Shape = new Shape();
			inpBg.graphics.beginFill(0x061408, 0.95);
			inpBg.graphics.lineStyle(1, m_theme.accent, 0.9);
			inpBg.graphics.drawRoundRect(12, 36, 236, 24, 4, 4);
			inpBg.graphics.endFill();
			box.addChild(inpBg);

			var inp:TextField = new TextField();
			inp.type = TextFieldType.INPUT;
			inp.defaultTextFormat = new TextFormat("_sans", 11, 0xFFFFFF, true);
			inp.filters = [makeOutlineFilter()];
			inp.text = "Custom Group " + (m_groups.length + 1);
			inp.x = 18; inp.y = 40; inp.width = 224; inp.height = 18; inp.maxChars = 22;
			box.addChild(inp);

			var btnOk:Sprite = makeButton("CREATE", 84, 24, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				var gName:String = PaletteMakerUtils.trimString(inp.text);
				if (!gName || gName.length == 0) gName = "Custom Group";
				var primRgb:uint = uint(members[0]);
				var lut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
				var curArgb:uint = (lut[primRgb] !== undefined) ? uint(lut[primRgb]) : (0xFF000000 | primRgb);
				var curRgb:uint = curArgb & 0x00FFFFFF;

				var newG:Object = {
					id: "custom_" + new Date().time,
					name: gName,
					basePrim: primRgb,
					origBasePrim: primRgb,
					defTarget: curRgb,
					members: members.concat(),
					custom: true
				};
				m_groups.push(newG);
				m_states.push({
					r: (curRgb >> 16) & 0xFF,
					g: (curRgb >> 8) & 0xFF,
					b: curRgb & 0xFF,
					a: Math.round((((curArgb >>> 24) & 0xFF) / 255.0) * 100),
					editOrder: 0
				});
				SimplePaletteData.saveCustomGroup(m_statsName, newG);
				autosaveExpansionGroups();

				closeAllPopups();
				m_paletteMode = false;
				m_selectedSwatches = new Dictionary();
				var tf:TextField = m_paletteModeBtn.getChildByName("lbl") as TextField;
				if (tf) { tf.text = "PALETTE"; tf.x = Math.round((84 - tf.width) * 0.5); };
				selectGroup(m_groups.length - 1);
				Ssf2.MultiplayerManager.notify("Created group \"" + gName + "\"!");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
			});
			btnOk.x = 164; btnOk.y = 82; box.addChild(btnOk);

			var btnCancel:Sprite = makeButton("CANCEL", 74, 24, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void { closeAllPopups(); });
			btnCancel.x = 82; btnCancel.y = 82; box.addChild(btnCancel);

			m_newGroupPopup = pop;
			m_popupLayer.addChild(pop);
			if (stage) stage.focus = inp;
		}

		// =========================================================
		// COLOR WHEEL POPUP (CLICK BOTTOM-LEFT SWATCH)
		// =========================================================

		private function onOpenColorWheel(e:MouseEvent):void
		{
			openColorWheelPopup(false);
		}

		private function openColorWheelPopup(forTheme:Boolean, borderTarget:Object = null):void
		{
			closeAllPopups();
			m_wheelForTheme = forTheme;
			m_wheelBorderTarget = borderTarget;
			var initRgb:uint;
			if (borderTarget && borderTarget.mask)
			{
				var bStr:String = String(borderTarget.mask.border || "").toLowerCase();
				if (bStr == "black") initRgb = 0x000000;
				else if (bStr == "white") initRgb = 0xFFFFFF;
				else if (bStr.indexOf("#") == 0 || bStr.indexOf("0x") == 0) initRgb = PaletteMakerUtils.coerceColorValue(bStr.replace("#", "0x")) & 0xFFFFFF;
				else initRgb = 0xFFCC00;
			}
			else if (forTheme)
			{
				initRgb = SimplePaletteData.customThemeColor;
			}
			else
			{
				var st:Object = getActiveColorState();
				initRgb = ((st.r & 0xFF) << 16) | ((st.g & 0xFF) << 8) | (st.b & 0xFF);
			};
			var hsv:Object = HsvWheel.rgbToHsv(initRgb);
			m_wheelHue = hsv.h;
			m_wheelSat = hsv.s;
			m_wheelVal = hsv.v;

			// Dock Color Wheel directly over the right Groups area (x:374, y:38, 258x230)
			// so Mario's PA + Unique Sprites preview stays 100% unobstructed!
			var pop:Sprite = new Sprite();
			var box:Sprite = createModalPanel(258, 230);
			box.x = 374;
			box.y = 38;
			pop.addChild(box);

			var title:TextField = makeText(borderTarget ? "BORDER COLOR" : (forTheme ? "CUSTOM MENU COLOR" : "COLOR WHEEL"), 10, 0xFFFFFF, true, true);
			title.x = 12; title.y = 8; box.addChild(title);

			var svSize:int = WHEEL_SV_SIZE;
			if (m_wheelSvBd) m_wheelSvBd.dispose();
			if (m_wheelHueBd) m_wheelHueBd.dispose();
			m_wheelSvBd = new BitmapData(svSize, svSize, false, 0);
			m_wheelHueBd = new BitmapData(24, svSize, false, 0);
			HsvWheel.drawHueStrip(m_wheelHueBd);
			HsvWheel.drawSvSquare(m_wheelSvBd, m_wheelHue);

			var svBmp:Bitmap = new Bitmap(m_wheelSvBd);
			svBmp.x = 14; svBmp.y = 26;
			box.addChild(svBmp);

			m_wheelSvCross = new Shape();
			m_wheelSvCross.graphics.lineStyle(1.5, 0x000000, 1);
			m_wheelSvCross.graphics.drawCircle(0, 0, 5);
			m_wheelSvCross.graphics.lineStyle(1.2, 0xFFFFFF, 1);
			m_wheelSvCross.graphics.drawCircle(0, 0, 4);
			box.addChild(m_wheelSvCross);

			m_wheelSvHit = new Sprite();
			m_wheelSvHit.graphics.beginFill(0x000000, 0.001);
			m_wheelSvHit.graphics.drawRect(0, 0, svSize, svSize);
			m_wheelSvHit.graphics.endFill();
			m_wheelSvHit.x = 14; m_wheelSvHit.y = 26;
			m_wheelSvHit.buttonMode = true;
			m_wheelSvHit.addEventListener(MouseEvent.MOUSE_DOWN, function(ev:MouseEvent):void
			{
				if (!m_wheelForTheme) pushUndoSnapshot();
				m_wheelDragMode = "sv";
				updateWheelSv(m_wheelSvHit.mouseX, m_wheelSvHit.mouseY);
			});
			box.addChild(m_wheelSvHit);

			var hueBmp:Bitmap = new Bitmap(m_wheelHueBd);
			hueBmp.x = 194; hueBmp.y = 26;
			box.addChild(hueBmp);

			m_wheelHueBar = new Shape();
			m_wheelHueBar.graphics.lineStyle(1.5, 0x000000, 1);
			m_wheelHueBar.graphics.drawRect(-2, -2, 28, 5);
			m_wheelHueBar.graphics.lineStyle(1, 0xFFFFFF, 1);
			m_wheelHueBar.graphics.drawRect(-1, -1, 26, 3);
			m_wheelHueBar.x = 194;
			box.addChild(m_wheelHueBar);

			m_wheelHueHit = new Sprite();
			m_wheelHueHit.graphics.beginFill(0x000000, 0.001);
			m_wheelHueHit.graphics.drawRect(0, 0, 24, svSize);
			m_wheelHueHit.graphics.endFill();
			m_wheelHueHit.x = 194; m_wheelHueHit.y = 26;
			m_wheelHueHit.buttonMode = true;
			m_wheelHueHit.addEventListener(MouseEvent.MOUSE_DOWN, function(ev:MouseEvent):void
			{
				if (!m_wheelForTheme) pushUndoSnapshot();
				m_wheelDragMode = "hue";
				updateWheelHue(m_wheelHueHit.mouseY);
			});
			box.addChild(m_wheelHueHit);

			// Editable hex code input inside Color Wheel
			var whBg:Shape = new Shape();
			whBg.graphics.beginFill(0x061408, 0.95);
			whBg.graphics.lineStyle(1, m_theme.accent, 0.9);
			whBg.graphics.drawRoundRect(14, 202, 92, 20, 4, 4);
			whBg.graphics.endFill();
			box.addChild(whBg);

			m_wheelHexInput = new TextField();
			m_wheelHexInput.type = TextFieldType.INPUT;
			m_wheelHexInput.defaultTextFormat = new TextFormat("_sans", 10, 0xFFFFFF, true);
			m_wheelHexInput.filters = [makeOutlineFilter()];
			m_wheelHexInput.maxChars = 7;
			m_wheelHexInput.restrict = "#0-9A-Fa-f";
			m_wheelHexInput.text = HsvWheel.formatHex(initRgb);
			m_wheelHexInput.x = 18;
			m_wheelHexInput.y = 204;
			m_wheelHexInput.width = 84;
			m_wheelHexInput.height = 17;
			m_wheelHexInput.addEventListener(Event.CHANGE, onWheelHexInputChange);
			box.addChild(m_wheelHexInput);

			var doneBtn:Sprite = makeButton("DONE", 70, 20, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				var wasTheme:Boolean = m_wheelForTheme;
				var wasBorder:Object = m_wheelBorderTarget;
				closeAllPopups();
				if (wasBorder && wasBorder.rgbs)
				{
					openImageMaskPopup(wasBorder.rgbs as Array);
				}
				else if (wasTheme)
				{
					openProfilePopup(false);
				};
			});
			doneBtn.x = 174; doneBtn.y = 202;
			box.addChild(doneBtn);

			syncWheelMarkers();
			m_colorWheelPopup = pop;
			m_popupLayer.addChild(pop);
		}

		private function onWheelHexInputChange(e:Event):void
		{
			if (!m_wheelHexInput) return;
			var parsed:int = HsvWheel.parseHex(m_wheelHexInput.text);
			if (parsed < 0) return;
			var hsv:Object = HsvWheel.rgbToHsv(uint(parsed));
			m_wheelHue = hsv.h;
			m_wheelSat = hsv.s;
			m_wheelVal = hsv.v;
			if (m_wheelSvBd) HsvWheel.drawSvSquare(m_wheelSvBd, m_wheelHue);
			syncWheelMarkers();
			applyWheelToActive();
		}

		private function updateWheelSv(lx:Number, ly:Number):void
		{
			m_wheelSat = HsvWheel.satAt(lx, WHEEL_SV_SIZE);
			m_wheelVal = HsvWheel.valAt(ly, WHEEL_SV_SIZE);
			syncWheelMarkers();
			applyWheelToActive();
		}

		private function updateWheelHue(ly:Number):void
		{
			m_wheelHue = HsvWheel.hueAt(ly, WHEEL_SV_SIZE);
			if (m_wheelSvBd) HsvWheel.drawSvSquare(m_wheelSvBd, m_wheelHue);
			syncWheelMarkers();
			applyWheelToActive();
		}

		private function syncWheelMarkers():void
		{
			if (m_wheelSvCross)
			{
				m_wheelSvCross.x = 14 + m_wheelSat * WHEEL_SV_SIZE;
				m_wheelSvCross.y = 26 + (1 - m_wheelVal) * WHEEL_SV_SIZE;
			};
			if (m_wheelHueBar)
			{
				m_wheelHueBar.y = 26 + (m_wheelHue / 360.0) * WHEEL_SV_SIZE;
			};
			if (m_wheelHexInput && (!stage || stage.focus != m_wheelHexInput))
			{
				var rgb:uint = HsvWheel.hsvToRgb(m_wheelHue, m_wheelSat, m_wheelVal, 0xFF);
				m_wheelHexInput.text = HsvWheel.formatHex(rgb);
			};
		}

		private function applyWheelToActive():void
		{
			var rgb:uint = HsvWheel.hsvToRgb(m_wheelHue, m_wheelSat, m_wheelVal, 0xFF) & 0x00FFFFFF;
			if (m_wheelBorderTarget && m_wheelBorderTarget.mask)
			{
				m_wheelBorderTarget.mask.border = HsvWheel.formatHex(rgb);
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
				return;
			};
			if (m_wheelForTheme)
			{
				SimplePaletteData.customThemeColor = rgb;
				m_theme = SimplePaletteData.getCurrentTheme(m_statsName);
				rebuildThemedUi();
				return;
			};
			var st:Object = getActiveColorState();
			applyActiveColor((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF, st.a);
		}

		// =========================================================
		// SCREEN EYEDROPPER (PICK ANY PIXEL ON SCREEN)
		// =========================================================

		private function onToggleEyedropper(e:MouseEvent):void
		{
			e.stopPropagation();
			if ((getTimer() - m_eyedropperJustCancelledAt) < 250)
			{
				return;
			};
			if (m_eyedropperActive)
			{
				cancelEyedropper();
				return;
			};
			hideMagnifier();
			// Capture a frozen snapshot of the screen BEFORE live-previewing so hovering doesn't feedback-loop
			if (m_eyedropperSnap) m_eyedropperSnap.dispose();
			m_eyedropperSnap = new BitmapData(int(m_w), int(m_h), false, 0);
			m_eyedropperSnap.draw(this);

			// Save original state so ESC cleanly reverts (and Undo can revert a committed pick)
			pushUndoSnapshot();
			var cur:Object = getActiveColorState();
			m_eyedropperOrigState = { r: cur.r, g: cur.g, b: cur.b, a: cur.a };
			m_eyedropperOrigOverrides = new Dictionary();
			for (var k:* in m_swatchOverrides)
			{
				m_eyedropperOrigOverrides[k] = m_swatchOverrides[k];
			};

			m_eyedropperActive = true;
			paintEyedropperBtn();

			m_eyedropperBanner = new Sprite();
			m_eyedropperBanner.mouseEnabled = false;
			m_eyedropperBanner.mouseChildren = false;
			m_eyedropperBanner.graphics.beginFill(0x000000, 0.85);
			m_eyedropperBanner.graphics.lineStyle(1, m_theme.accent, 1);
			m_eyedropperBanner.graphics.drawRoundRect(0, 0, 276, 20, 4, 4);
			m_eyedropperBanner.graphics.endFill();
			var btf:TextField = makeText("COLOR PICKER: HOVER TO PREVIEW, CLICK TO PICK (ESC CANCEL)", 8, 0xFFFFFF, true, true);
			btf.x = Math.round((276 - btf.width) * 0.5);
			btf.y = 3;
			m_eyedropperBanner.addChild(btf);
			m_eyedropperBanner.x = Math.round((m_w - 276) * 0.5);
			m_eyedropperBanner.y = 36;
			m_popupLayer.addChild(m_eyedropperBanner);

			if (stage)
			{
				stage.addEventListener(MouseEvent.MOUSE_DOWN, onEyedropperSample, true, 999);
			};
		}

		private function onEyedropperSample(e:MouseEvent):void
		{
			if (!m_eyedropperActive || !stage) return;
			e.stopImmediatePropagation();
			e.preventDefault();
			// Clicking the CANCEL button cancels & reverts instead of sampling the button's color
			if (m_eyedropperBtn && m_eyedropperBtn.hitTestPoint(e.stageX, e.stageY, true))
			{
				m_eyedropperJustCancelledAt = getTimer();
				cancelEyedropper();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_back"); } catch (cErr:*) {};
				return;
			};
			try
			{
				if (m_eyedropperSnap)
				{
					var lx:int = Math.max(0, Math.min(m_eyedropperSnap.width - 1, int(this.mouseX)));
					var ly:int = Math.max(0, Math.min(m_eyedropperSnap.height - 1, int(this.mouseY)));
					var px:uint = m_eyedropperSnap.getPixel(lx, ly);
					var st:Object = getActiveColorState();
					applyActiveColor((px >> 16) & 0xFF, (px >> 8) & 0xFF, px & 0xFF, st.a);
				};
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sfxErr:*) {};
			}
			catch (err:*)
			{
				trace("[SimplePaletteView] eyedropper fail: " + err);
			};
			stopEyedropper();
			saveCurrentAsTempDraft();
		}

		private function cancelEyedropper():void
		{
			if (m_eyedropperActive)
			{
				if (m_paletteMode && m_eyedropperOrigOverrides)
				{
					m_swatchOverrides = m_eyedropperOrigOverrides;
					syncSlidersFromSelected();
					refreshRightPanel();
					renderRecoloredSprites();
				}
				else if (m_eyedropperOrigState)
				{
					applyActiveColor(m_eyedropperOrigState.r, m_eyedropperOrigState.g, m_eyedropperOrigState.b, m_eyedropperOrigState.a);
				};
			};
			stopEyedropper();
			saveCurrentAsTempDraft();
		}

		private function stopEyedropper():void
		{
			m_eyedropperActive = false;
			if (stage) stage.removeEventListener(MouseEvent.MOUSE_DOWN, onEyedropperSample, true);
			if (m_eyedropperBanner && m_eyedropperBanner.parent)
			{
				m_eyedropperBanner.parent.removeChild(m_eyedropperBanner);
			};
			m_eyedropperBanner = null;
			if (m_eyedropperSnap)
			{
				m_eyedropperSnap.dispose();
				m_eyedropperSnap = null;
			};
			m_eyedropperOrigState = null;
			m_eyedropperOrigOverrides = null;
			paintEyedropperBtn();
		}

		// =========================================================
		// SETTINGS POPUP (CREATOR, THEME, ART BG, STAGE, JUKEBOX, GROUPS)
		// =========================================================

		private function openProfilePopup(isFirstTime:Boolean):void
		{
			closeAllPopups();
			var pop:Sprite = createModalBackdrop();
			var pw:Number = 352;
			var ph:Number = 350;
			var box:Sprite = createModalPanel(pw, ph);
			pop.addChild(box);

			var titleStr:String = isFirstTime ? "WELCOME! SET YOUR CREATOR NAME" : "SETTINGS";
			var title:TextField = makeText(titleStr, 11, 0xFFFFFF, true, true);
			title.x = 12; title.y = 8; box.addChild(title);

			// 1. Creator Name
			var cLbl:TextField = makeText("CREATOR NAME:", 8, 0xFFFFFF, true, true);
			cLbl.x = 12; cLbl.y = 28; box.addChild(cLbl);

			var inpBg:Shape = new Shape();
			inpBg.graphics.beginFill(0x061408, 0.95);
			inpBg.graphics.lineStyle(1, m_theme.accent, 0.9);
			inpBg.graphics.drawRoundRect(12, 42, pw - 24, 20, 4, 4);
			inpBg.graphics.endFill();
			box.addChild(inpBg);

			var inp:TextField = new TextField();
			inp.type = TextFieldType.INPUT;
			inp.defaultTextFormat = new TextFormat("_sans", 10, 0xFFFFFF, true);
			inp.filters = [makeOutlineFilter()];
			inp.text = SimplePaletteData.creatorName;
			inp.x = 18; inp.y = 44; inp.width = pw - 36; inp.height = 17; inp.maxChars = 24;
			box.addChild(inp);

			// 2. UI Theme Color (Match Fighter "AUTO" + 8 presets + Custom wheel)
			var tLbl:TextField = makeText("UI THEME: " + m_theme.name, 8, 0xFFFFFF, true, true);
			tLbl.x = 12; tLbl.y = 68; box.addChild(tLbl);

			var autoBtn:Sprite = makeButton("AUTO", 40, 22, (m_theme.id == "auto") ? SimplePaletteData.getAccentColorForCharacter(m_statsName) : m_theme.dark, 0xFFFFFF, (m_theme.id == "auto") ? 0xFFFFFF : m_theme.border, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				SimplePaletteData.uiThemeId = "auto";
				m_theme = SimplePaletteData.getCurrentTheme(m_statsName);
				closeAllPopups();
				rebuildThemedUi();
				openProfilePopup(false);
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
			});
			autoBtn.x = 12;
			autoBtn.y = 83;
			box.addChild(autoBtn);

			var themes:Array = SimplePaletteData.THEMES;
			for (var i:int = 0; i < themes.length; i++)
			{
				var th:Object = themes[i];
				var isCur:Boolean = (th.id == m_theme.id);
				var sw:Sprite = new Sprite();
				sw.x = 56 + i * 28;
				sw.y = 83;
				sw.buttonMode = true;
				sw.useHandCursor = true;
				sw.graphics.beginFill(uint(th.swatch), 1);
				sw.graphics.lineStyle(isCur ? 2.5 : 1.5, isCur ? 0xFFFFFF : 0x000000, 1);
				sw.graphics.drawRoundRect(0, 0, 23, 22, 5, 5);
				sw.graphics.endFill();
				bindThemeSwatchClick(sw, th, inp);
				box.addChild(sw);
			};

			var customBtn:Sprite = makeButton("CUSTOM", 54, 22, (m_theme.id == "custom") ? SimplePaletteData.customThemeColor : m_theme.dark, 0xFFFFFF, 0xFFFFFF, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				openColorWheelPopup(true);
			});
			customBtn.x = pw - 66;
			customBtn.y = 83;
			box.addChild(customBtn);

			// 3. Art Background Dropdown
			var bgLbl:TextField = makeText("ART BACKGROUND:", 8, 0xFFFFFF, true, true);
			bgLbl.x = 12; bgLbl.y = 113; box.addChild(bgLbl);

			var dropdownLayer:Sprite = new Sprite();
			var ddBtn:Sprite = new Sprite();
			ddBtn.x = 12;
			ddBtn.y = 128;
			ddBtn.buttonMode = true;
			ddBtn.useHandCursor = true;
			var ddW:Number = pw - 24;
			ddBtn.graphics.beginFill(m_theme.dark, 0.96);
			ddBtn.graphics.lineStyle(1.5, 0x000000, 1);
			ddBtn.graphics.drawRoundRect(0, 0, ddW, 22, 4, 4);
			ddBtn.graphics.endFill();
			ddBtn.graphics.lineStyle(1, m_theme.accent, 0.9);
			ddBtn.graphics.drawRoundRect(1, 1, ddW - 2, 20, 3, 3);
			var ddText:TextField = makeText(SimplePaletteData.getArtBgLabel(SimplePaletteData.artBgMode), 9, 0xFFFFFF, true, true);
			ddText.x = 8; ddText.y = 4; ddBtn.addChild(ddText);
			var ddArrow:TextField = makeText("v", 9, 0xFFFFFF, true, true);
			ddArrow.x = ddW - 16; ddArrow.y = 3; ddBtn.addChild(ddArrow);
			box.addChild(ddBtn);

			ddBtn.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				if (dropdownLayer.numChildren > 0)
				{
					while (dropdownLayer.numChildren > 0) dropdownLayer.removeChildAt(0);
					return;
				};
				var modes:Array = SimplePaletteData.ART_BG_MODES;
				var menuSp:Sprite = new Sprite();
				menuSp.x = 12;
				menuSp.y = 151;
				var itemH:Number = 20;
				var menuH:Number = modes.length * itemH + 4;
				menuSp.graphics.beginFill(m_theme.barBot, 0.99);
				menuSp.graphics.lineStyle(1.5, 0x000000, 1);
				menuSp.graphics.drawRoundRect(0, 0, ddW, menuH, 4, 4);
				menuSp.graphics.endFill();
				menuSp.graphics.lineStyle(1, m_theme.accent, 0.9);
				menuSp.graphics.drawRoundRect(1, 1, ddW - 2, menuH - 2, 3, 3);
				for (var mi:int = 0; mi < modes.length; mi++)
				{
					bindArtBgOption(menuSp, modes[mi], mi, ddW, itemH, ddText, dropdownLayer);
				};
				dropdownLayer.addChild(menuSp);
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});

			// 4. Stage & Music (Change Stage + Change Music via My Jukebox)
			var curStageName:String = formatStageName(SimplePaletteData.getStageForCharacter(m_statsName));
			var stLbl:TextField = makeText("STAGE (" + PaletteMakerUtils.displayNameFor(m_statsName).toUpperCase() + "): " + curStageName, 8, 0xFFFFFF, true, true);
			stLbl.x = 12; stLbl.y = 158; box.addChild(stLbl);

			var stageBtn:Sprite = makeButton("CHANGE STAGE", 160, 22, m_theme.box, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				openSimpleStagePicker();
			});
			stageBtn.x = 12; stageBtn.y = 173; box.addChild(stageBtn);

			var musicBtn:Sprite = makeButton("CHANGE MUSIC", 160, 22, m_theme.box, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				openSimpleJukebox();
			});
			musicBtn.x = 180; musicBtn.y = 173; box.addChild(musicBtn);

			// 5. Checkboxes: Show sprites with hidden colors | Do not show extra sprites
			var chkRow:Sprite = new Sprite();
			chkRow.x = 12;
			chkRow.y = 204;
			chkRow.buttonMode = true;
			chkRow.useHandCursor = true;
			var chkOn:Boolean = SimplePaletteData.showHiddenColorSprites;
			var chkBox:Shape = new Shape();
			chkBox.graphics.beginFill(chkOn ? m_theme.boxSel : 0x061408, 1);
			chkBox.graphics.lineStyle(1.5, 0x000000, 1);
			chkBox.graphics.drawRoundRect(0, 0, 14, 14, 3, 3);
			chkBox.graphics.endFill();
			chkBox.graphics.lineStyle(1, m_theme.accent, 0.9);
			chkBox.graphics.drawRoundRect(1, 1, 12, 12, 2, 2);
			if (chkOn)
			{
				chkBox.graphics.lineStyle(2, 0xFFFFFF, 1, false, "normal", "round", "round");
				chkBox.graphics.moveTo(3, 7);
				chkBox.graphics.lineTo(6, 10);
				chkBox.graphics.lineTo(11, 4);
			};
			chkRow.addChild(chkBox);
			var chkLbl:TextField = makeText("Show hidden sprites", 8.5, 0xFFFFFF, true, true);
			chkLbl.x = 18;
			chkLbl.y = 0;
			chkRow.addChild(chkLbl);
			chkRow.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				SimplePaletteData.showHiddenColorSprites = !SimplePaletteData.showHiddenColorSprites;
				if (!SimplePaletteData.showHiddenColorSprites && m_groups[m_selectedIdx] && m_groups[m_selectedIdx].hiddenOnly == true)
				{
					m_selectedIdx = 0;
				};
				rebuildThemedUi();
				openProfilePopup(isFirstTime);
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});
			box.addChild(chkRow);

			var extraRow:Sprite = new Sprite();
			extraRow.x = 172;
			extraRow.y = 204;
			extraRow.buttonMode = true;
			extraRow.useHandCursor = true;
			var extraOff:Boolean = SimplePaletteData.hideExtraSprites;
			var extraBox:Shape = new Shape();
			extraBox.graphics.beginFill(extraOff ? m_theme.boxSel : 0x061408, 1);
			extraBox.graphics.lineStyle(1.5, 0x000000, 1);
			extraBox.graphics.drawRoundRect(0, 0, 14, 14, 3, 3);
			extraBox.graphics.endFill();
			extraBox.graphics.lineStyle(1, m_theme.accent, 0.9);
			extraBox.graphics.drawRoundRect(1, 1, 12, 12, 2, 2);
			if (extraOff)
			{
				extraBox.graphics.lineStyle(2, 0xFFFFFF, 1, false, "normal", "round", "round");
				extraBox.graphics.moveTo(3, 7);
				extraBox.graphics.lineTo(6, 10);
				extraBox.graphics.lineTo(11, 4);
			};
			extraRow.addChild(extraBox);
			var extraLbl:TextField = makeText("Do not show extra sprites", 8.5, 0xFFFFFF, true, true);
			extraLbl.x = 18;
			extraLbl.y = 0;
			extraRow.addChild(extraLbl);
			extraRow.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				SimplePaletteData.hideExtraSprites = !SimplePaletteData.hideExtraSprites;
				rebuildThemedUi();
				openProfilePopup(isFirstTime);
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});
			box.addChild(extraRow);

			var devRow:Sprite = new Sprite();
			devRow.x = 12;
			devRow.y = 226;
			devRow.buttonMode = true;
			devRow.useHandCursor = true;
			var devOn:Boolean = SimplePaletteData.devMode;
			var devBox:Shape = new Shape();
			devBox.graphics.beginFill(devOn ? m_theme.boxSel : 0x061408, 1);
			devBox.graphics.lineStyle(1.5, 0x000000, 1);
			devBox.graphics.drawRoundRect(0, 0, 14, 14, 3, 3);
			devBox.graphics.endFill();
			devBox.graphics.lineStyle(1, m_theme.accent, 0.9);
			devBox.graphics.drawRoundRect(1, 1, 12, 12, 2, 2);
			if (devOn)
			{
				devBox.graphics.lineStyle(2, 0xFFFFFF, 1, false, "normal", "round", "round");
				devBox.graphics.moveTo(3, 7);
				devBox.graphics.lineTo(6, 10);
				devBox.graphics.lineTo(11, 4);
			};
			devRow.addChild(devBox);
			var devLbl:TextField = makeText("Dev mode", 8.5, 0xFFFFFF, true, true);
			devLbl.x = 18;
			devLbl.y = 0;
			devRow.addChild(devLbl);
			devRow.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				SimplePaletteData.devMode = !SimplePaletteData.devMode;
				Ssf2.gameLog("[SimplePaletteView] dev mode=" + (SimplePaletteData.devMode ? 1 : 0));
				Ssf2.MultiplayerManager.notify(SimplePaletteData.devMode ? "Dev mode ON — hover a sprite for its linkage id" : "Dev mode OFF");
				refreshRightPanel();
				rebuildThemedUi();
				openProfilePopup(isFirstTime);
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});
			box.addChild(devRow);

			// 6. Export & Import Color Groups row
			var expBtn:Sprite = makeButton("EXPORT GROUPS", 108, 22, m_theme.dark, 0xFFFFFF, m_theme.accent, onExportGroupsClick);
			expBtn.x = 12; expBtn.y = 250; box.addChild(expBtn);

			var impBtn:Sprite = makeButton("IMPORT GROUPS", 108, 22, m_theme.dark, 0xFFFFFF, m_theme.accent, onImportGroupsClick);
			impBtn.x = 126; impBtn.y = 250; box.addChild(impBtn);

			var hiddenCount:int = countHiddenGroups();
			if (hiddenCount > 0)
			{
				var unhideBtn:Sprite = makeButton("UNHIDE (" + hiddenCount + ")", 98, 22, m_theme.box, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
				{
					m_hiddenIds = {};
					SimplePaletteData.unhideAllGroups(m_statsName);
					refreshRightPanel();
					Ssf2.MultiplayerManager.notify("Restored " + hiddenCount + " hidden group(s)!");
					openProfilePopup(false);
				});
				unhideBtn.x = 240; unhideBtn.y = 250; box.addChild(unhideBtn);
			};

			// 6b. Report an Issue button
			var reportBtn:Sprite = makeButton("REPORT AN ISSUE", 136, 22, m_theme.dark, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				try
				{
					navigateToURL(new URLRequest("https://github.com/SSF2-Mods-Official/SSF2-Mod-Manager-Test-Build/issues/39"), "_blank");
					Ssf2.MultiplayerManager.notify("Opened issue tracker in browser");
				}
				catch (urlErr:*)
				{
					Ssf2.MultiplayerManager.notify("Could not open browser");
				};
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
			});
			reportBtn.x = 12; reportBtn.y = 278; box.addChild(reportBtn);

			if (SimplePaletteData.isExpansionCharacter(m_statsName))
			{
				var rescanBtn:Sprite = makeButton("RE-SCAN SPRITES", 136, 22, m_theme.box, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
				{
					delete s_uniqueSpriteCache[m_statsName];
					delete s_paSrcCache[m_statsName];
					SimplePaletteData.clearExpansionScannedSprites(m_statsName);
					closeAllPopups();
					startDirectCharacterMcScan();
					try { Ssf2.MultiplayerManager.notify("Re-scanning expansion sprites..."); } catch (nErr:*) {};
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sErr:*) {};
				});
				rescanBtn.x = 154; rescanBtn.y = 278; box.addChild(rescanBtn);
			};

			// 7. Footer: CLOSE & SAVE SETTINGS
			var saveBtn:Sprite = makeButton("SAVE SETTINGS", 108, 22, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				SimplePaletteData.markCreatorPrompted();
				closeAllPopups();
				Ssf2.MultiplayerManager.notify("Settings saved!");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
			});
			saveBtn.x = pw - 120; saveBtn.y = ph - 32; box.addChild(saveBtn);

			var closeBtn:Sprite = makeButton(isFirstTime ? "SKIP" : "CLOSE", 68, 22, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void
			{
				SimplePaletteData.markCreatorPrompted();
				closeAllPopups();
			});
			closeBtn.x = pw - 194; closeBtn.y = ph - 32; box.addChild(closeBtn);

			var verTf:TextField = makeText("Custom Colors " + SIMPLE_VERSION + " by MasterWex", 8, m_theme.accent, true, true);
			verTf.x = 12; verTf.y = ph - 25; box.addChild(verTf);

			// Add dropdown overlay last so it floats above everything inside the modal
			box.addChild(dropdownLayer);

			m_profilePopup = pop;
			m_popupLayer.addChild(pop);
			if (isFirstTime && stage) stage.focus = inp;
		}

		private function bindArtBgOption(menuSp:Sprite, opt:Object, idx:int, ddW:Number, itemH:Number, ddText:TextField, dropdownLayer:Sprite):void
		{
			var row:Sprite = new Sprite();
			row.x = 2;
			row.y = 2 + idx * itemH;
			row.buttonMode = true;
			row.useHandCursor = true;
			var isSel:Boolean = (SimplePaletteData.artBgMode == String(opt.id));
			var paintRow:Function = function(hover:Boolean):void
			{
				row.graphics.clear();
				row.graphics.beginFill(hover ? m_theme.boxHover : (isSel ? m_theme.boxSel : m_theme.barBot), 0.98);
				row.graphics.drawRoundRect(0, 0, ddW - 4, itemH - 1, 3, 3);
				row.graphics.endFill();
			};
			paintRow(false);
			var tf:TextField = makeText(String(opt.label), 9, 0xFFFFFF, true, true);
			tf.x = 6; tf.y = 2; row.addChild(tf);
			row.addEventListener(MouseEvent.ROLL_OVER, function(e:MouseEvent):void { paintRow(true); });
			row.addEventListener(MouseEvent.ROLL_OUT, function(e:MouseEvent):void { paintRow(false); });
			row.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				SimplePaletteData.artBgMode = String(opt.id);
				ddText.text = String(opt.label);
				while (dropdownLayer.numChildren > 0) dropdownLayer.removeChildAt(0);
				redrawPreviewBg();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
			});
			menuSp.addChild(row);
		}

		// =========================================================
		// CHANGE MUSIC (MY JUKEBOX) & CHANGE STAGE (STAGE SELECT)
		// =========================================================

		public function isSuspendedForOverlay():Boolean
		{
			return m_suspendedForOverlay;
		}

		private function openSimpleJukebox():void
		{
			m_suspendedForOverlay = true;
			var opened:Boolean = false;
			var curStage:String = SimplePaletteData.getStageForCharacter(m_statsName);
			try
			{
				opened = Boolean(Ssf2.ModHost.door("openMatchJukebox", [curStage], false));
			}
			catch (err:*)
			{
				opened = false;
			};
			if (!opened)
			{
				m_suspendedForOverlay = false;
				Ssf2.MultiplayerManager.notify("My Jukebox is not available");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e2:*) {};
				return;
			};
			this.visible = false;
			startJukeboxWatch();
		}

		private function startJukeboxWatch():void
		{
			stopJukeboxWatch();
			if (!Ssf2.Main.Root) return;
			m_jukeboxSawOpen = false;
			m_jukeboxWaitFrames = 0;
			m_jukeboxWatch = function(e:Event):void
			{
				if (m_disposed)
				{
					stopJukeboxWatch();
					return;
				};
				var jb:DisplayObject = Ssf2.Main.Root ? Ssf2.Main.Root.getChildByName("jukeboxMenu") : null;
				if (jb && jb.stage)
				{
					m_jukeboxSawOpen = true;
					return;
				};
				m_jukeboxWaitFrames++;
				if (m_jukeboxSawOpen || m_jukeboxWaitFrames > 25)
				{
					stopJukeboxWatch();
					onSimpleJukeboxClosed();
				};
			};
			Ssf2.Main.Root.addEventListener(Event.ENTER_FRAME, m_jukeboxWatch, false, 0, true);
		}

		private function stopJukeboxWatch():void
		{
			if (m_jukeboxWatch != null && Ssf2.Main.Root)
			{
				Ssf2.Main.Root.removeEventListener(Event.ENTER_FRAME, m_jukeboxWatch);
			};
			m_jukeboxWatch = null;
			m_jukeboxSawOpen = false;
			m_jukeboxWaitFrames = 0;
		}

		private function onSimpleJukeboxClosed():void
		{
			m_suspendedForOverlay = false;
			if (m_disposed) return;
			if (this.parent) this.parent.visible = true;
			this.visible = true;
			try
			{
				var pickedSong:String = String(Ssf2.ModHost.door("studioSongId", [], "") || "");
				if (pickedSong && pickedSong.length > 0)
				{
					SimplePaletteData.setSongForCharacter(m_statsName, pickedSong);
				};
			}
			catch (err:*)
			{
			};
			openProfilePopup(false);
		}

		private function openSimpleStagePicker():void
		{
			var menu:* = Ssf2.MenuController ? Ssf2.MenuController.stageSelectMenu : null;
			if (!menu)
			{
				Ssf2.MultiplayerManager.notify("Stage select is not available");
				return;
			};
			s_pickingStageView = this;
			m_suspendedForOverlay = true;
			try
			{
				var dummyGame:* = new (Ssf2.Game as Class)(2, Ssf2.Mode.TRAINING);
				menu.setCurrentGame(dummyGame);
			}
			catch (gErr:*)
			{
			};
			this.visible = false;
			menu.show();
			try { Ssf2.GameController.isStarted = false; } catch (sErr:*) {};
			attachStagePickBack(menu);
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sfxErr:*) {};
		}

		private function attachStagePickBack(menu:*):void
		{
			detachStagePickBack();
			var back:* = null;
			try { back = menu.SubMenu.bg_top.back_btn; } catch (err:*) { back = null; };
			if (!back || !Ssf2.Main.Root || !Ssf2.Main.Root.stage) return;
			m_stagePickBackBtn = back;
			m_stagePickBack = function(e:MouseEvent):void
			{
				if (!m_stagePickBackBtn || !m_stagePickBackBtn.hitTestPoint(e.stageX, e.stageY, true)) return;
				e.stopImmediatePropagation();
				finishSimpleStagePick("");
			};
			Ssf2.Main.Root.stage.addEventListener(MouseEvent.CLICK, m_stagePickBack, true);
		}

		private function detachStagePickBack():void
		{
			if (m_stagePickBack != null && Ssf2.Main.Root && Ssf2.Main.Root.stage)
			{
				Ssf2.Main.Root.stage.removeEventListener(MouseEvent.CLICK, m_stagePickBack, true);
			};
			m_stagePickBackBtn = null;
			m_stagePickBack = null;
		}

		public static function handleSimpleStageSelect(ctx:Object):Boolean
		{
			var view:SimplePaletteView = s_pickingStageView;
			if (!view || view.m_disposed) return false;
			var stageId:String = (ctx && ctx.stageId) ? String(ctx.stageId) : "";
			if (ctx) ctx.cancel = true;
			setTimeout(function():void
			{
				if (ctx && ctx.consume) return;
				view.finishSimpleStagePick(stageId);
			}, 1);
			return true;
		}

		private function finishSimpleStagePick(stageId:String):void
		{
			m_suspendedForOverlay = false;
			if (s_pickingStageView == this) s_pickingStageView = null;
			detachStagePickBack();
			try
			{
				if (Ssf2.MenuController && Ssf2.MenuController.stageSelectMenu)
				{
					Ssf2.MenuController.stageSelectMenu.removeSelf();
				};
			}
			catch (hideErr:*)
			{
			};
			try { Ssf2.GameController.isStarted = false; } catch (stErr:*) {};
			if (m_disposed) return;
			this.visible = true;
			if (stageId && stageId.length > 0 && stageId != "random")
			{
				SimplePaletteData.setStageForCharacter(m_statsName, stageId);
				try { Ssf2.ModHost.door("clearStudioSong", [], false); } catch (clrErr:*) {};
				loadStageBackgroundAndMusic(true);
				Ssf2.MultiplayerManager.notify("Stage set to: " + formatStageName(stageId));
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sfxErr:*) {};
			};
			openProfilePopup(false);
		}

		private function onExportGroupsClick(e:MouseEvent):void
		{
			var outPath:String = SimplePaletteData.exportSimpleColorGroupsToFile(m_statsName);
			if (outPath)
			{
				Ssf2.MultiplayerManager.notify("Exported to SSF2 Custom Colors/simple_color_groups.json");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (err:*) {};
			}
			else
			{
				Ssf2.MultiplayerManager.notify("Export color groups failed");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (err2:*) {};
			};
		}

		private function onImportGroupsClick(e:MouseEvent):void
		{
			var file:File = new File();
			file.addEventListener(Event.SELECT, function(ev:Event):void
			{
				var chosen:File = ev.target as File;
				if (!chosen) return;
				var res:Object = SimplePaletteData.importSimpleColorGroupsFromFile(chosen, m_statsName);
				if (!res || !res.ok)
				{
					Ssf2.MultiplayerManager.notify((res && res.error) ? String(res.error) : "Import failed");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (err:*) {};
					return;
				};
				// Reload groups + hidden state cleanly while preserving current visual palette via m_swatchOverrides
				var curLut:Dictionary = SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
				m_groups = SimplePaletteData.getGroupsForCharacter(m_statsName);
				for (var gi:int = 0; gi < m_groups.length; gi++)
				{
					m_groups[gi].origBasePrim = uint(m_groups[gi].basePrim) & 0x00FFFFFF;
				};
				m_hiddenIds = SimplePaletteData.getHiddenGroupIds(m_statsName);
				m_states = [];
				for (var si:int = 0; si < m_groups.length; si++)
				{
					var prim:uint = uint(m_groups[si].basePrim) & 0x00FFFFFF;
					var argb:uint = (curLut[prim] !== undefined) ? uint(curLut[prim]) : (0xFF000000 | uint(m_groups[si].defTarget));
					m_states.push({
						r: (argb >> 16) & 0xFF,
						g: (argb >> 8) & 0xFF,
						b: argb & 0xFF,
						a: Math.round((((argb >>> 24) & 0xFF) / 255.0) * 100),
						editOrder: 0
					});
				};
				m_selectedIdx = 0;
				m_scrollOffset = 0;
				closeAllPopups();
				syncSlidersFromSelected();
				refreshRightPanel();
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
				Ssf2.MultiplayerManager.notify("Imported " + int(res.importedCount) + " color group(s)!");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sErr:*) {};
			});
			try
			{
				file.browseForOpen("Import Color Groups", [new FileFilter("Color Groups JSON", "*.json")]);
			}
			catch (bErr:*)
			{
				Ssf2.MultiplayerManager.notify("Could not open file browser");
			};
		}

		private function bindThemeSwatchClick(sw:Sprite, th:Object, inp:TextField):void
		{
			sw.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				SimplePaletteData.creatorName = inp.text;
				SimplePaletteData.uiThemeId = String(th.id);
				m_theme = SimplePaletteData.getCurrentTheme(m_statsName);
				rebuildThemedUi();
				openProfilePopup(false);
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});
		}

		// =========================================================
		// TEST BUTTON -> LAUNCH TRAINING MODE WITH LIVE COSTUME
		// =========================================================

		private function onTestTrainingClick(e:MouseEvent):void
		{
			if (s_testActive) return;
			try
			{
				Ssf2.SoundQueue.instance.playSoundEffect("menu_select");
				s_testPayload = PaletteMakerUtils.repairCostumeData(
					SimplePaletteData.buildPaletteDataFromGroups(m_statsName, m_groups, m_states, m_baseTemplate, m_swatchOverrides)
				);
				applyLoadedFilterProps(s_testPayload);
				CostumeFxPaletteRuntime.testCostumeOverride = s_testPayload;
				CostumeFxPaletteRuntime.testOwnerStatsName = LinkedFormPaint.spawnStatsName(m_statsName);
				s_testPartnerName = null;
				s_testPartnerPayload = null;
				if (PaletteMakerUtils.isLinkedFormPair(m_statsName))
				{
					var pName:String = PaletteMakerUtils.getLinkedFormPartner(m_statsName);
					if (pName && pName.length > 0)
					{
						s_testPartnerName = pName;
						s_testPartnerPayload = buildPartnerTestPayload(pName);
					};
				};
				s_testApplied = false;
				s_testLastPlayerForm = "";
				s_testSawStage = false;
				s_testDefaultsApplied = false;
				s_testDefaultsLogged = false;
				s_testCamLockFrames = 0;
				s_testWasPaused = false;
				s_testHudHidden = false;
				s_testActive = true;
				s_testStatsName = m_statsName;
				s_testCostumeName = (m_nameInput && m_nameInput.text.length > 0) ? m_nameInput.text : m_savedNameText;

				// Save full editor state so quitting Training Mode returns right back here
				SimplePaletteData.pendingTestResume = buildTempDraftObject();
				saveCurrentAsTempDraft();

				var homeStage:String = SimplePaletteData.getStageForCharacter(m_statsName);
				if (!homeStage || homeStage.length == 0) homeStage = "waitingroom";
				var homeSong:String = SimplePaletteData.getSongForCharacter(m_statsName);
				if (!homeSong || homeSong.length == 0)
				{
					homeSong = StudioHomeStages.homeSongFor(m_statsName);
				};

				var game:* = new (Ssf2.Game as Class)(2, Ssf2.Mode.TRAINING);
				game.LevelData.stage = homeStage;
				game.LevelData.musicOverride = homeSong ? homeSong : "";
				game.LevelData.randSeed = Ssf2.Utils.randomInteger(1, 1000);
				game.UsingLives = false;
				game.UsingTime = false;
				game.UsingStamina = false;
				game.DamageRatio = 1;
				game.StartDamage = 0;
				game.ScoreDisplay = false;
				game.HudDisplay = true;
				game.PauseEnabled = true;
				if (game.LevelData) game.LevelData.pauseEnabled = true;
				game.LevelData.showEntrances = false;
				game.LevelData.showCountdown = false;
				game.LevelData.hazards = false;
				game.ItemFrequency = 0;
				Ssf2.Utils.setRandSeed(game.LevelData.randSeed);

				game.FinalSmashMeter = false;
				game.PlayerSettings[0].character = LinkedFormPaint.spawnStatsName(m_statsName);
				game.PlayerSettings[0].costume = -1;
				game.PlayerSettings[0].human = true;
				game.PlayerSettings[0].team = 1;
				if (m_statsName == "gigabowser")
				{
					game.PlayerSettings[0].unlimitedFinal = true;
				};
				s_testGigaFinal = false;
				s_testGigaDelay = 0;
				s_testGigaPrevRevival = false;
				s_testGigaGame = game;
				s_testTellyInit = false;

				game.PlayerSettings[1].character = "sandbag";
				game.PlayerSettings[1].costume = -1;
				game.PlayerSettings[1].human = false;
				game.PlayerSettings[1].team = 2;

				var toLoad:Array = [homeStage];
				if (homeSong && homeSong.length > 0) toLoad.push(homeSong);
				var loadChars:Array = [m_statsName, "sandbag"];
				if (s_testPartnerName && loadChars.indexOf(s_testPartnerName) == -1) loadChars.push(s_testPartnerName);
				toLoad = toLoad.concat(PaletteMakerUtils.toCharacterResourceIds(loadChars));
				Ssf2.ResourceManager.queueResources(toLoad);
				Ssf2.MultiplayerManager.notify("Launching Training Mode...");
				this.visible = false;

				Ssf2.ResourceManager.load({
					"oncomplete": function(ev:* = null):void
					{
						try
						{
							Ssf2.MenuController.disposeAllMenus(true);
							try
							{
								if (Ssf2.SSF2API && Ssf2.SSF2API.setGlobalVar)
								{
									Ssf2.SSF2API.setGlobalVar("telly", null);
									Ssf2.SSF2API.setGlobalVar("telly_timer", null);
								};
							}
							catch (tClearErr:*) {};
							Ssf2.HudMenu.beforeSnapshot = onTestBeforeSnapshot;
							Ssf2.HudMenu.afterSnapshot = onTestAfterSnapshot;
							Ssf2.GameController.startMatch(game);
							if (Ssf2.Main.Root)
							{
								Ssf2.Main.Root.addEventListener(Event.ENTER_FRAME, onStaticTestTick);
							};
						}
						catch (startErr:*)
						{
							Ssf2.gameLog("[SimplePaletteView] training start fail: " + startErr);
							Ssf2.MultiplayerManager.notify("Training start failed: " + startErr);
							returnFromTestToEditor();
						};
					},
					"flushUnused": false
				});
			}
			catch (err:*)
			{
				Ssf2.gameLog("[SimplePaletteView] test launch fail: " + err);
				Ssf2.MultiplayerManager.notify("Test launch failed: " + err);
				returnFromTestToEditor();
			};
		}

		private function buildPartnerTestPayload(partnerStats:String):Object
		{
			try
			{
				var pGroups:Array = SimplePaletteData.getGroupsForCharacter(partnerStats);
				if (!pGroups || pGroups.length == 0) return null;
				var pStates:Array = [];
				var pOverrides:Dictionary = new Dictionary();
				var draft:Object = SimplePaletteData.loadTempDraft(partnerStats);
				for (var i:int = 0; i < pGroups.length; i++)
				{
					var defRgb:uint = uint(pGroups[i].defTarget);
					if (draft && draft.states is Array && i < (draft.states as Array).length && draft.states[i])
					{
						var ds:Object = draft.states[i];
						pStates.push({ r: int(ds.r), g: int(ds.g), b: int(ds.b), a: int(ds.a), editOrder: int(ds.editOrder || 0) });
					}
					else
					{
						pStates.push({ r: (defRgb >> 16) & 0xFF, g: (defRgb >> 8) & 0xFF, b: defRgb & 0xFF, a: 100, editOrder: 0 });
					};
				};
				if (draft && draft.overrides)
				{
					for (var k:String in draft.overrides) pOverrides[uint(k)] = uint(draft.overrides[k]);
				};
				var pTpl:Object = null;
				try { var rm:Object = Ssf2.ResourceManager.getCostume(partnerStats, null); if (rm) pTpl = Ssf2.Utils.cloneObject(rm); } catch (e1:*) {};
				return PaletteMakerUtils.repairCostumeData(
					SimplePaletteData.buildPaletteDataFromGroups(partnerStats, pGroups, pStates, pTpl, pOverrides)
				);
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function onStaticTestTick(e:Event):void
		{
			if (!s_testActive)
			{
				stopStaticTestWatch();
				return;
			};
			var sd:* = Ssf2.GameController ? Ssf2.GameController.stageData : null;
			if (sd)
			{
				s_testSawStage = true;
				applyTestTrainingDefaults(sd);
				if (s_testDefaultsApplied && s_testCamLockFrames > 0 && !sd.Paused)
				{
					s_testCamLockFrames--;
					try
					{
						var lockHum:* = null;
						if (sd.Players)
						{
							for (var li:int = 0; li < sd.Players.length; li++)
							{
								if (!sd.Players[li]) continue;
								if (testStatName(sd.Players[li]) == "sandbag" || lockHum != null)
								{
									sd.Players[li].StandBy = true;
								}
								else
								{
									lockHum = sd.Players[li];
								};
							};
						};
						if (sd.CamRef && lockHum && lockHum.MC)
						{
							sd.CamRef.deleteAllTargets();
							sd.CamRef.addTarget(lockHum.MC);
							sd.CamRef.PERFORMALL();
							sd.CamRef.forceTarget();
							sd.CamRef.camControl();
						};
					}
					catch (lockErr:*) {};
				};
				// Apply active or linked-form partner palette (re-applies automatically when transforming Zelda <-> Sheik / Bowser <-> Giga!)
				try
				{
					var players:* = sd.Players;
					if (players && players.length > 0 && players[0])
					{
						var p0:* = players[0];
						var curForm:String = "";
						try { curForm = String(p0.getCharacterStat("statsName") || "").toLowerCase(); } catch (fErr:*) {};
						if (curForm == "chibirobo" && s_testDefaultsApplied && !s_testTellyInit)
						{
							try
							{
								var tvBefore:* = null;
								try { tvBefore = p0.getGlobalVariable("telly"); } catch (tgErr:*) {};
								var projCount:int = (sd.Projectiles is Array) ? sd.Projectiles.length : -1;
								var apiChibi:* = null;
								try { if (Ssf2.SSF2API && Ssf2.SSF2API.getCharacter) apiChibi = Ssf2.SSF2API.getCharacter(p0); } catch (acErr:*) {};
								if (!apiChibi)
								{
									try { if (Ssf2.SSF2API && Ssf2.SSF2API.getCharacter) apiChibi = Ssf2.SSF2API.getCharacter(1); } catch (acErr2:*) {};
								};
								var targetChibi:* = apiChibi ? apiChibi : p0;
								if (!tvBefore || tvBefore === true)
								{
									try { targetChibi.setGlobalVariable("telly", null); } catch (s1:*) {};
									try { targetChibi.setGlobalVariable("telly_timer", null); } catch (s2:*) {};
									try { p0.setGlobalVariable("telly", null); } catch (s3:*) {};
									try { p0.setGlobalVariable("telly_timer", null); } catch (s4:*) {};
									try
									{
										if (targetChibi.fireProjectile)
										{
											targetChibi.fireProjectile("telly_vision");
											if (targetChibi.getCurrentProjectile)
											{
												targetChibi.setGlobalVariable("telly", targetChibi.getCurrentProjectile());
											};
										};
									}
									catch (fpErr:*)
									{
										Ssf2.gameLog("[SimplePaletteView] chibi fireProjectile err: " + fpErr);
									};
								};
								var tvAfter:* = null;
								try { tvAfter = targetChibi.getGlobalVariable("telly"); } catch (taErr:*) {};
								var projCountAfter:int = (sd.Projectiles is Array) ? sd.Projectiles.length : -1;
								Ssf2.gameLog("[SimplePaletteView] chibi telly init api=" + Boolean(apiChibi)
									+ " tvBefore=" + tvBefore + " tvAfter=" + tvAfter
									+ " projs=" + projCount + "->" + projCountAfter);
								s_testTellyInit = true;
							}
							catch (telErr:*)
							{
								Ssf2.gameLog("[SimplePaletteView] chibi telly err: " + telErr);
							};
						};

						// Auto-transform Bowser into unlimited Giga Bowser when testing Giga Bowser!
						if (s_testStatsName == "gigabowser")
						{
							var inRev:Boolean = false;
							var inEnt:Boolean = false;
							try { inRev = Boolean(p0.inState(Ssf2.CState.REVIVAL)); } catch (r1:*) {};
							try { inEnt = Boolean(p0.inState(Ssf2.CState.ENTRANCE)); } catch (r2:*) {};
							if (s_testGigaPrevRevival && !inRev)
							{
								s_testGigaFinal = false;
								s_testGigaDelay = 0;
							};
							s_testGigaPrevRevival = inRev;
							if (!s_testGigaFinal && !inRev && !inEnt)
							{
								s_testGigaDelay++;
								if (s_testGigaDelay >= 20)
								{
									try
									{
										if (s_testGigaGame && s_testGigaGame.PlayerSettings && s_testGigaGame.PlayerSettings[0])
										{
											s_testGigaGame.PlayerSettings[0].unlimitedFinal = true;
										};
										p0.forceAttack("special");
										s_testGigaFinal = true;
										s_testApplied = false; // re-apply Giga palette right after transform!
									}
									catch (gfErr:*)
									{
										s_testGigaDelay = 0;
									};
								};
							};
						};

						if (!s_testApplied || (curForm.length > 0 && curForm != s_testLastPlayerForm) || (s_testStatsName == "gigabowser" && s_testGigaFinal && s_testGigaDelay < 150))
						{
							if (s_testStatsName == "gigabowser" && s_testGigaFinal) s_testGigaDelay++;
							var usePayload:Object = s_testPayload;
							if (s_testStatsName == "gigabowser" && !s_testGigaFinal)
							{
								// Before Giga transform starts, keep regular Bowser's linked palette (or base)
								usePayload = s_testPartnerPayload ? s_testPartnerPayload : null;
							}
							else if (s_testStatsName != "gigabowser" && s_testPartnerName && curForm == s_testPartnerName.toLowerCase() && s_testPartnerPayload)
							{
								usePayload = s_testPartnerPayload;
							};
							if (usePayload)
							{
								var ps:Object = usePayload.paletteSwap;
								var pa:Object = usePayload.paletteSwapPA;
								p0.setPaletteSwap(ps, pa ? pa : ps);
								try
								{
									p0.CachedInheritProjectilePaint = { paletteSwap: ps, paletteSwapPA: (pa ? pa : ps) };
								}
								catch (inhErr:*) {};
								try { p0.updatePaletteSwap(); } catch (upErr:*) {};
								s_testApplied = true;
								if (curForm.length > 0) s_testLastPlayerForm = curForm;
							};
						};
					};
				}
				catch (pErr:*)
				{
					Ssf2.gameLog("[SimplePaletteView] test palette apply err: " + pErr);
				};

				// Enhanced Screenshot Mode on Pause (PauseScreenshotToys)
				var isPaused:Boolean = false;
				try { isPaused = Boolean(sd.Paused); } catch (pzErr:*) {};
				if (isPaused != s_testWasPaused)
				{
					s_testWasPaused = isPaused;
					if (isPaused)
					{
						if (!s_testPauseToys && Ssf2.Main.Root)
						{
							s_testPauseToys = new PauseScreenshotToys(Ssf2.Main.Width, Ssf2.Main.Height);
							s_testPauseToys.onToggleHideArt = onTestToggleHideHud;
							Ssf2.Main.Root.addChild(s_testPauseToys);
						};
						if (s_testPauseToys)
						{
							s_testPauseToys.setNames(s_testCostumeName, SimplePaletteData.creatorName);
							s_testPauseToys.showToys();
							if (s_testPauseToys.parent)
							{
								s_testPauseToys.parent.setChildIndex(s_testPauseToys, s_testPauseToys.parent.numChildren - 1);
							};
						};
					}
					else
					{
						if (s_testPauseToys) s_testPauseToys.hideToys();
						onTestToggleHideHud(false);
					};
				};
				return;
			};
			// Stage was running and has now ended (user quit Training Mode!) -> jump straight back to Custom Colors!
			if (s_testSawStage)
			{
				returnFromTestToEditor();
			};
		}

		private static function testCpuText(hud:*):String
		{
			try
			{
				return String(hud.SubMenu.training_menu.cpuNum_txt.text);
			}
			catch (err:*)
			{
				return "";
			};
		}

		private static function testStatName(player:*):String
		{
			try
			{
				return String(player.getCharacterStat("statsName") || "").toLowerCase();
			}
			catch (err:*)
			{
				return "";
			};
		}

		private static function applyTestTrainingDefaults(sd:*):void
		{
			if (s_testDefaultsApplied || !sd || !sd.Players) return;
			var hud:* = Ssf2.GameController ? Ssf2.GameController.hud : null;
			var cam:* = sd.CamRef;
			var human:* = null;
			var bag:* = null;
			var i:int = 0;
			for (i = 0; i < sd.Players.length; i++)
			{
				if (!sd.Players[i]) continue;
				if (testStatName(sd.Players[i]) == "sandbag") bag = sd.Players[i];
				else if (!human) human = sd.Players[i];
			};
			if (!hud || !cam || !human || !human.MC || !sd.ItemsRef) return;
			var spawn:* = null;
			try
			{
				var settings:* = sd.GameRef.PlayerSettings;
				var si:int = 0;
				for (si = 0; si < settings.length; si++)
				{
					if (String(settings[si].character || "").toLowerCase() == testStatName(human)) spawn = settings[si];
				};
			}
			catch (spErr:*) {};
			if (spawn && s_testGigaDelay < 15 && (Math.abs(human.X - Number(spawn.x_start)) > 12 || Math.abs(human.Y - Number(spawn.y_start)) > 12))
			{
				s_testGigaDelay++;
				return;
			};
			if (bag) bag.StandBy = true;
			var inEnt:Boolean = false;
			try { inEnt = Boolean(human.inState(Ssf2.CState.ENTRANCE)); } catch (entErr:*) {};
			if (inEnt) return;
			var cpuTxt:String = testCpuText(hud);
			if (CustomColorsDev.testCpuCount() == 0)
			{
				var cpuTries:int = 0;
				try { hud.prev_cpuNum_CLICK(null); } catch (cpuErr0:*) {};
				cpuTxt = testCpuText(hud);
				while (cpuTxt != "0" && cpuTries < 3)
				{
					try { hud.prev_cpuNum_CLICK(null); } catch (cpuErr:*) {};
					cpuTxt = testCpuText(hud);
					cpuTries++;
				};
				for (i = 0; i < sd.Players.length; i++)
				{
					if (sd.Players[i] && sd.Players[i] != human)
					{
						sd.Players[i].StandBy = true;
					};
				};
				human.StandBy = false;
				cpuTxt = testCpuText(hud);
			};
			if (CustomColorsDev.testCameraMode() == "zoom" && s_testStatsName != "gigabowser")
			{
				var vcam:* = Ssf2.cls("com.mcleodgaming.ssf2.util.Vcam");
				if (!vcam) return;
				try { cam.removeStageFocus(); } catch (focusErr:*) {};
				if (int(cam.Mode) != int(vcam.ZOOM_MODE))
				{
					cam.forceSetMode(int(vcam.ZOOM_MODE));
				};
				try
				{
					if (hud.SubMenu && hud.SubMenu.training_menu && hud.SubMenu.training_menu.camMode_txt)
					{
						hud.SubMenu.training_menu.camMode_txt.text = "Zoom";
					};
				}
				catch (txtErr:*) {};
				cam.deleteAllTargets();
				cam.addTarget(human.MC);
				try { cam.PERFORMALL(); } catch (performErr:*) {};
				try { cam.forceTarget(); } catch (snapErr:*) {};
				try { cam.camControl(); } catch (controlErr:*) {};
				s_testCamLockFrames = 10;
			}
			else
			{
				s_testCamLockFrames = 0;
			};
			s_testDefaultsApplied = true;
			var camx:int = 0;
			var camy:int = 0;
			try
			{
				camx = int(cam.CamMC.x);
				camy = int(cam.CamMC.y);
			}
			catch (camErr:*) {};
			Ssf2.gameLog("[SimplePaletteView] test camera=" + int(cam.Mode) + " cpus=" + cpuTxt + " who=" + testStatName(human) + " at=" + int(human.X) + "," + int(human.Y) + " camx=" + camx + " camy=" + camy + " bag=" + (bag && bag.StandBy ? 1 : 0));
		}

		private static function onTestToggleHideHud(hidden:Boolean):void
		{
			s_testHudHidden = hidden;
			try
			{
				var hudMenu:* = Ssf2.GameController ? Ssf2.GameController.hud : null;
				if (hudMenu && hudMenu.SubMenu)
				{
					if (hudMenu.SubMenu.pause_menu) hudMenu.SubMenu.pause_menu.visible = !hidden;
				};
			}
			catch (err:*)
			{
			};
		}

		private static function onTestBeforeSnapshot():void
		{
			if (s_testPauseToys) s_testPauseToys.prepareForSnapshot();
			try
			{
				var hudMenu:* = Ssf2.GameController ? Ssf2.GameController.hud : null;
				if (hudMenu && hudMenu.SubMenu)
				{
					if (hudMenu.SubMenu.pause_menu) hudMenu.SubMenu.pause_menu.visible = false;
					if (hudMenu.SubMenu.camIcon) hudMenu.SubMenu.camIcon.visible = false;
				};
			}
			catch (err:*)
			{
			};
		}

		private static function onTestAfterSnapshot():void
		{
			if (s_testPauseToys) s_testPauseToys.restoreAfterSnapshot();
			try
			{
				var hudMenu:* = Ssf2.GameController ? Ssf2.GameController.hud : null;
				if (hudMenu && hudMenu.SubMenu && Ssf2.GameController.stageData && Ssf2.GameController.stageData.Paused)
				{
					if (hudMenu.SubMenu.pause_menu) hudMenu.SubMenu.pause_menu.visible = !s_testHudHidden;
					if (hudMenu.SubMenu.camIcon) hudMenu.SubMenu.camIcon.visible = true;
				};
			}
			catch (err:*)
			{
			};
		}

		private static function destroyTestPauseToys():void
		{
			if (Ssf2.HudMenu)
			{
				if (Ssf2.HudMenu.beforeSnapshot == onTestBeforeSnapshot) Ssf2.HudMenu.beforeSnapshot = null;
				if (Ssf2.HudMenu.afterSnapshot == onTestAfterSnapshot) Ssf2.HudMenu.afterSnapshot = null;
			};
			if (s_testPauseToys)
			{
				try
				{
					s_testPauseToys.onToggleHideArt = null;
					s_testPauseToys.destroy();
				}
				catch (dErr:*)
				{
				};
				if (s_testPauseToys.parent) s_testPauseToys.parent.removeChild(s_testPauseToys);
				s_testPauseToys = null;
			};
			s_testWasPaused = false;
			s_testHudHidden = false;
		}

		private static function stopStaticTestWatch():void
		{
			destroyTestPauseToys();
			if (Ssf2.Main.Root)
			{
				Ssf2.Main.Root.removeEventListener(Event.ENTER_FRAME, onStaticTestTick);
			};
		}

		private static function returnFromTestToEditor():void
		{
			var targetChar:String = s_testStatsName ? s_testStatsName : "mario";
			stopStaticTestWatch();
			s_testActive = false;
			s_testSawStage = false;
			s_testDefaultsApplied = false;
			s_testDefaultsLogged = false;
			s_testCamLockFrames = 0;
			s_testApplied = false;
			s_testLastPlayerForm = "";
			s_testPayload = null;
			s_testPartnerName = null;
			s_testPartnerPayload = null;
			CostumeFxPaletteRuntime.testCostumeOverride = null;
			CostumeFxPaletteRuntime.testOwnerStatsName = null;
			try { Ssf2.SoundQueue.instance.stopMusic(); } catch (smErr:*) {};
			try
			{
				Ssf2.MenuController.disposeAllMenus(true);
				PaletteMakerMenu.setCharacter(targetChar);
				if (Ssf2.MenuController && Ssf2.MenuController.paletteMakerMenu)
				{
					Ssf2.MenuController.paletteMakerMenu.show();
				};
			}
			catch (retErr:*)
			{
				Ssf2.gameLog("[SimplePaletteView] return to editor fail: " + retErr);
			};
		}

		// =========================================================
		// MANAGE COSTUMES, SAVE, CODE, BACK
		// =========================================================

		private function onManageCostumesClick(e:MouseEvent):void
		{
			var selector:* = Ssf2.MenuController ? Ssf2.MenuController.costumeSelectorDisplay : null;
			if (!selector)
			{
				Ssf2.MultiplayerManager.notify("Costume selector unavailable");
				return;
			};
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sfxErr:*) {};
			selector.customOnlyMode = false;
			selector.returnToLocalListOnVaultExit = false;
			selector.setCharacter(m_statsName, 0, true, true);
			selector.onClickContainer = function():void
			{
				try
				{
					pushUndoSnapshot();
					m_editSeq = 1;
					var loaded:Object = selector.isNoRecolorSelected() ? null : selector.getSelectedCostumeData();
					if (selector.isNoRecolorSelected())
					{
						for (var gi0:int = 0; gi0 < m_groups.length; gi0++)
						{
							if (m_groups[gi0].hasOwnProperty("origBasePrim"))
							{
								m_groups[gi0].basePrim = uint(m_groups[gi0].origBasePrim) & 0x00FFFFFF;
							};
						};
						m_loadedFilterProps = null;
						m_states = [];
						m_swatchOverrides = new Dictionary();
						for (var i:int = 0; i < m_groups.length; i++)
						{
							var bRgb:uint = uint(m_groups[i].basePrim) & 0x00FFFFFF;
							m_states.push({ r: (bRgb >> 16) & 0xFF, g: (bRgb >> 8) & 0xFF, b: bRgb & 0xFF, a: 100, editOrder: 0 });
						};
						for (var ai:int = 0; ai < m_allPaletteColors.length; ai++)
						{
							var allRgb:uint = uint(m_allPaletteColors[ai]) & 0x00FFFFFF;
							m_swatchOverrides[allRgb] = 0xFF000000 | allRgb;
						};
						clearPaletteSelection();
						m_nameInput.text = "No Recolor";
						m_savedNameText = "No Recolor";
					}
					else
					{
						var isBaseCostume:Boolean = !loaded
							|| Boolean(loaded.base)
							|| (loaded.hasOwnProperty("_gameCostumeIndex") && int(loaded._gameCostumeIndex) == 0)
							|| ((!loaded.paletteSwap || !(loaded.paletteSwap.colors is Array) || loaded.paletteSwap.colors.length == 0)
								&& (!loaded.paletteSwapPA || !(loaded.paletteSwapPA.colors is Array) || loaded.paletteSwapPA.colors.length == 0));
						for (var gi1:int = 0; gi1 < m_groups.length; gi1++)
						{
							if (m_groups[gi1].hasOwnProperty("origBasePrim"))
							{
								m_groups[gi1].basePrim = uint(m_groups[gi1].origBasePrim) & 0x00FFFFFF;
							};
						};
						clearPaletteSelection();
						if (isBaseCostume)
						{
							m_loadedFilterProps = null;
							initDefaultStates();
							m_swatchOverrides = m_baseTemplate
								? SimplePaletteData.extractExactSwatchMap(m_baseTemplate)
								: new Dictionary();
							for (var bi:int = 0; bi < m_allPaletteColors.length; bi++)
							{
								var srgb:uint = uint(m_allPaletteColors[bi]) & 0x00FFFFFF;
								if (m_swatchOverrides[srgb] === undefined)
								{
									m_swatchOverrides[srgb] = 0xFF000000 | srgb;
								};
							};
							m_savedNameText = "Default " + capitalize(m_statsName);
							m_nameInput.text = m_savedNameText;
						}
						else
						{
							captureLoadedFilterProps(loaded);
							// Store exact per-swatch colors from the loaded costume, and seed unmapped colors from Base so outlines never shift!
							m_swatchOverrides = SimplePaletteData.extractExactSwatchMap(loaded);
							var baseSeed:Dictionary = m_baseTemplate ? SimplePaletteData.extractExactSwatchMap(m_baseTemplate) : null;
							for (var sb:int = 0; sb < m_allPaletteColors.length; sb++)
							{
								var sRgbKey:uint = uint(m_allPaletteColors[sb]) & 0x00FFFFFF;
								if (m_swatchOverrides[sRgbKey] === undefined)
								{
									m_swatchOverrides[sRgbKey] = (baseSeed && baseSeed[sRgbKey] !== undefined) ? uint(baseSeed[sRgbKey]) : (0xFF000000 | sRgbKey);
								};
							};
							m_states = SimplePaletteData.extractStatesFromCostume(m_groups, loaded);
							for (var si:int = 0; si < m_states.length; si++) m_states[si].editOrder = 0;
							var cname:String = loaded.profile ? String(loaded.profile) : (loaded.info ? String(loaded.info) : "");
							var upperName:String = cname ? PaletteMakerUtils.trimString(cname).toUpperCase() : "";
							var isBuiltIn:Boolean = (!PaletteMakerUtils.isCustomCostume(loaded)) || upperName.length == 0 || upperName == "IN-GAME" || upperName.indexOf("IN-GAME") == 0;
							if (isBuiltIn && m_statsName != "gigabowser")
							{
								var slotNum:int = (loaded.hasOwnProperty("_gameCostumeIndex") && int(loaded._gameCostumeIndex) >= 0)
									? (int(loaded._gameCostumeIndex) + 1)
									: Math.max(1, int(selector.selectedCostume));
								if (loaded.metal)
								{
									cname = "Metal " + capitalize(m_statsName);
								}
								else
								{
									cname = capitalize(m_statsName) + " #" + slotNum;
								};
							};
							m_savedNameText = cname;
							m_nameInput.text = cname;
						};
					};
					selector.closeAfterPick();
					// Loading a new costume starts with clean undo/redo history
					m_undoStack = [];
					m_redoStack = [];
					syncSessionHistory();
					refreshUndoRedoBtns();
					syncSlidersFromSelected();
					refreshRightPanel();
					renderRecoloredSprites();
					saveCurrentAsTempDraft();
					Ssf2.MultiplayerManager.notify("Loaded costume");
				}
				catch (loadErr:*)
				{
					Ssf2.gameLog("[SimplePaletteView] load costume err: " + loadErr);
				};
			};
			selector.onCloseMenu = function():void {};
		}

		private function onSaveClick(e:MouseEvent):void
		{
			var costumeName:String = m_nameInput ? m_nameInput.text : "";
			costumeName = PaletteMakerUtils.trimString(costumeName);
			if (!costumeName || costumeName.length == 0)
			{
				Ssf2.MultiplayerManager.notify("Enter a costume name before saving");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e0:*) {};
				return;
			};
			var low:String = costumeName.toLowerCase();
			if (low == "in-game" || low == "no recolor" || low == "temp" || low == ("default " + m_statsName) || low == ("metal " + m_statsName))
			{
				Ssf2.MultiplayerManager.notify("\"" + costumeName + "\" is a reserved name — rename before saving");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e1:*) {};
				return;
			};
			// Block saving as built-in Giga 1..15 or built-in "<Fighter> #1..15" stock names
			var gigaStockRe:RegExp = /^giga\s*#?([1-9]|1[0-5])$/i;
			var stockNumRe:RegExp = new RegExp("^" + m_statsName + "\\s*#?([1-9]|1[0-5])$", "i");
			if ((m_statsName == "gigabowser" && gigaStockRe.test(costumeName)) || stockNumRe.test(costumeName))
			{
				Ssf2.MultiplayerManager.notify("\"" + costumeName + "\" is a built-in stock name — pick a custom name");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e1b:*) {};
				return;
			};

			var payload:Object = SimplePaletteData.buildPaletteDataFromGroups(m_statsName, m_groups, m_states, m_baseTemplate, m_swatchOverrides);
			applyLoadedFilterProps(payload);
			var author:String = SimplePaletteData.creatorName;

			// Linked forms (Bowser <-> Giga Bowser, Zelda <-> Sheik): open Linked Form Save modal to keep custom slot indices matched!
			if (FormPair.opensPairList(m_statsName))
			{
				openLinkedFormSavePopup(costumeName, payload, (author && author.length > 0 ? author : null));
				return;
			};

			// Block saving over an already-existing costume name (non-linked fighters)
			try
			{
				PaletteMakerUtils.ensureCostumeFileLoaded(m_statsName);
				var existing:Array = PaletteMakerUtils.getCostume(m_statsName);
				if (existing)
				{
					for (var i:int = 0; i < existing.length; i++)
					{
						var c:Object = existing[i];
						if (!c) continue;
						var exProf:String = c.profile ? PaletteMakerUtils.trimString(String(c.profile)).toLowerCase() : "";
						var exInfo:String = c.info ? PaletteMakerUtils.trimString(String(c.info)).toLowerCase() : "";
						if (exProf == low || exInfo == low)
						{
							Ssf2.MultiplayerManager.notify("Costume \"" + costumeName + "\" already exists — choose another name");
							Ssf2.SoundQueue.instance.playSoundEffect("menu_error");
							return;
						};
					};
				};
			}
			catch (dupErr:*)
			{
			};
			try
			{
				PaletteMakerUtils.saveCostume(m_statsName, costumeName, payload, (author && author.length > 0 ? author : null), false, false, -1);
				Ssf2.MultiplayerManager.notify("Saved \"" + costumeName + "\"" + (author ? (" by " + author) : "") + "!");
				Ssf2.SoundQueue.instance.playSoundEffect("menu_select");
			}
			catch (err:*)
			{
				Ssf2.MultiplayerManager.notify("Save failed: " + err);
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e2:*) {};
			};
		}

		private function openLinkedFormSavePopup(costumeName:String, payload:Object, author:String):void
		{
			var partner:String = PaletteMakerUtils.getLinkedFormPartner(m_statsName);
			if (!partner || partner.length == 0)
			{
				PaletteMakerUtils.saveCostume(m_statsName, costumeName, payload, author, false, false, -1);
				Ssf2.MultiplayerManager.notify("Saved \"" + costumeName + "\"!");
				return;
			};
			var curDisp:String = (m_statsName == "gigabowser") ? "Giga Bowser" : capitalize(m_statsName);
			var partDisp:String = (partner == "gigabowser") ? "Giga Bowser" : capitalize(partner);

			PaletteMakerUtils.ensureCostumeFileLoaded(m_statsName);
			PaletteMakerUtils.ensureCostumeFileLoaded(partner);
			var curList:Array = PaletteMakerUtils.getCostume(m_statsName);
			var partList:Array = PaletteMakerUtils.getCostume(partner);
			if (!curList) curList = [];
			if (!partList) partList = [];

			var pPayload:Object = buildPartnerTestPayload(partner);
			var pairIdx:int = Math.max(curList.length, partList.length);

			closeAllPopups();
			var pop:Sprite = createModalBackdrop();
			var pw:Number = 334;
			var ph:Number = 178;
			var box:Sprite = createModalPanel(pw, ph);
			pop.addChild(box);

			var title:TextField = makeText("CONFIRM LINKED SAVE", 10, 0xFFFFFF, true, true);
			title.x = 12; title.y = 10; box.addChild(title);

			var l1:TextField = makeText("Save \"" + costumeName + "\" as a linked pair?", 8.5, 0xCBD5E1, false, true);
			l1.x = 12; l1.y = 28; box.addChild(l1);

			var l2:TextField = makeText(curDisp + " <-> " + partDisp + "  (Custom #" + (pairIdx + 1) + ")", 9, 0xFFCC00, true, true);
			l2.x = 12; l2.y = 43; box.addChild(l2);

			// Side-by-side recolored stock icons for both currently open forms!
			var curIcon:Sprite = buildRecoloredStockPreview(m_statsName, payload);
			curIcon.x = Math.round(pw * 0.5) - 66;
			curIcon.y = 66;
			box.addChild(curIcon);

			var arrowTf:TextField = makeText("<->", 12, 0xFFFFFF, true, true);
			arrowTf.x = Math.round((pw - arrowTf.width) * 0.5);
			arrowTf.y = 78;
			box.addChild(arrowTf);

			var partIcon:Sprite = buildRecoloredStockPreview(partner, pPayload);
			partIcon.x = Math.round(pw * 0.5) + 22;
			partIcon.y = 66;
			box.addChild(partIcon);

			var curLbl:TextField = makeText((m_statsName == "gigabowser" ? "GIGA" : m_statsName.toUpperCase()), 7.5, 0xCBD5E1, true, true);
			curLbl.x = curIcon.x + Math.round((44 - curLbl.width) * 0.5);
			curLbl.y = 113;
			box.addChild(curLbl);

			var partLbl:TextField = makeText((partner == "gigabowser" ? "GIGA" : partner.toUpperCase()), 7.5, 0xCBD5E1, true, true);
			partLbl.x = partIcon.x + Math.round((44 - partLbl.width) * 0.5);
			partLbl.y = 113;
			box.addChild(partLbl);

			var okBtn:Sprite = makeButton("CONFIRM SAVE", 112, 24, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				try
				{
					// Embed pairedPalette directly on both costumes so in-game transforms ALWAYS find the exact partner regardless of expansion/stock offsets!
					var saveCur:Object = Ssf2.Utils.cloneObject(payload);
					delete saveCur["pairedPalette"];
					var savePart:Object = pPayload ? Ssf2.Utils.cloneObject(pPayload) : null;
					if (savePart)
					{
						delete savePart["pairedPalette"];
						saveCur["pairedPalette"] = Ssf2.Utils.cloneObject(savePart);
						savePart["pairedPalette"] = Ssf2.Utils.cloneObject(saveCur);
						delete savePart["pairedPalette"]["pairedPalette"];
					};
					PaletteMakerUtils.saveCostume(m_statsName, costumeName, saveCur, author, false, false, pairIdx);
					if (savePart)
					{
						PaletteMakerUtils.saveCostume(partner, costumeName, savePart, author, false, false, pairIdx);
					};
					closeAllPopups();
					Ssf2.MultiplayerManager.notify("Saved linked pair \"" + costumeName + "\" (Custom #" + (pairIdx + 1) + ")!");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (se1:*) {};
				}
				catch (pairErr:*)
				{
					Ssf2.MultiplayerManager.notify("Linked save failed: " + pairErr);
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (se2:*) {};
				};
			});
			okBtn.x = pw - 204; okBtn.y = ph - 34; box.addChild(okBtn);

			var cancelBtn:Sprite = makeButton("CANCEL", 76, 24, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void { closeAllPopups(); });
			cancelBtn.x = pw - 88; cancelBtn.y = ph - 34; box.addChild(cancelBtn);

			m_sharePopup = pop;
			m_popupLayer.addChild(pop);
		}

		private function openPartnerCostumeLinkPicker(partner:String, partDisp:String, costumeName:String, payload:Object, author:String):void
		{
			var selector:* = Ssf2.MenuController ? Ssf2.MenuController.costumeSelectorDisplay : null;
			if (!selector)
			{
				Ssf2.MultiplayerManager.notify("Costume selector unavailable");
				return;
			};
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sfxErr:*) {};
			Ssf2.MultiplayerManager.notify("Select a CUSTOM " + partDisp + " costume to link with");
			selector.customOnlyMode = true;
			selector.returnToLocalListOnVaultExit = false;
			selector.setCharacter(partner, 0, true, true);
			selector.forceRefresh();
			selector.onClickContainer = function():void
			{
				try
				{
					if (selector.isNoRecolorSelected())
					{
						Ssf2.MultiplayerManager.notify("Cannot link to No Recolor — pick a custom " + partDisp + " costume");
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e0:*) {};
						return;
					};
					var picked:Object = selector.getSelectedCostumeData();
					if (!picked || !PaletteMakerUtils.isCustomCostume(picked))
					{
						Ssf2.MultiplayerManager.notify("Stock 1-15 are protected — pick a custom " + partDisp + " costume!");
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e1:*) {};
						return;
					};
					PaletteMakerUtils.ensureCostumeFileLoaded(partner);
					var pList:Array = PaletteMakerUtils.getCostume(partner);
					var matchIdx:int = -1;
					var pProf:String = picked.profile ? PaletteMakerUtils.trimString(String(picked.profile)) : "";
					var pInfo:String = picked.info ? PaletteMakerUtils.trimString(String(picked.info)) : "";
					var pDispName:String = pProf.length > 0 ? pProf : pInfo;
					if (pList)
					{
						for (var i:int = 0; i < pList.length; i++)
						{
							var it:Object = pList[i];
							if (!it) continue;
							if (it === picked) { matchIdx = i; break; };
							var ip:String = it.profile ? PaletteMakerUtils.trimString(String(it.profile)) : "";
							var ii:String = it.info ? PaletteMakerUtils.trimString(String(it.info)) : "";
							if ((pProf.length > 0 && ip == pProf) || (pInfo.length > 0 && ii == pInfo))
							{
								matchIdx = i;
								break;
							};
						};
					};
					if (matchIdx < 0)
					{
						Ssf2.MultiplayerManager.notify("Could not find custom slot index for that costume");
						try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e2:*) {};
						return;
					};
					selector.customOnlyMode = false;
					selector.closeAfterPick();
					openConfirmLinkPopup(partner, partDisp, matchIdx, pDispName, picked, costumeName, payload, author);
				}
				catch (pickErr:*)
				{
					Ssf2.MultiplayerManager.notify("Link select error: " + pickErr);
				};
			};
			selector.onCloseMenu = function():void { selector.customOnlyMode = false; };
		}

		private function buildRecoloredStockPreview(statsName:String, costumePayload:Object):Sprite
		{
			var wrap:Sprite = new Sprite();
			wrap.graphics.beginFill(0x061408, 0.92);
			wrap.graphics.lineStyle(1.5, m_theme.accent, 0.9);
			wrap.graphics.drawRoundRect(0, 0, 44, 44, 6, 6);
			wrap.graphics.endFill();
			try
			{
				var stkMc:MovieClip = PaletteMakerUtils.getStockIcon(statsName, false);
				if (stkMc)
				{
					var bd:BitmapData = null;
					var rawStkBd:BitmapData = extractSingleBitmapData(stkMc);
					if (rawStkBd)
					{
						bd = ColorSheetIO.cropOpaque(rawStkBd);
						if (bd === rawStkBd) bd = rawStkBd.clone();
					}
					else
					{
						var b:Rectangle = stkMc.getBounds(stkMc);
						if (b && b.width > 0 && b.height > 0)
						{
							var rawW0:int = Math.max(1, Math.ceil(b.width));
							var rawH0:int = Math.max(1, Math.ceil(b.height));
							bd = new BitmapData(rawW0, rawH0, true, 0x00000000);
							var mat:Matrix = new Matrix();
							mat.translate(-b.x, -b.y);
							bd.draw(stkMc, mat, null, null, null, false);
						};
					};
					if (bd && bd.width > 0 && bd.height > 0)
					{
						var rawW:int = bd.width;
						var rawH:int = bd.height;
						// Apply exact paletteSwap pixel replacement directly on the BitmapData!
						if (costumePayload)
						{
							var lut:Dictionary = SimplePaletteData.extractExactSwatchMap(costumePayload);
							var vec:Vector.<uint> = bd.getVector(bd.rect);
							var vLen:int = vec.length;
							for (var vi:int = 0; vi < vLen; vi++)
							{
								var px:uint = vec[vi];
								var a:uint = (px >>> 24) & 0xFF;
								if (a == 0) continue;
								var rgb:uint = px & 0x00FFFFFF;
								if (lut[rgb] !== undefined)
								{
									var rep:uint = uint(lut[rgb]);
									var ra:uint = (rep >>> 24) & 0xFF;
									var outA:uint = (a == 255) ? ra : uint(Math.round((a * ra) / 255.0));
									vec[vi] = (outA << 24) | (rep & 0x00FFFFFF);
								};
							};
							bd.setVector(bd.rect, vec);
						};
						var bmp:Bitmap = new Bitmap(bd, "auto", false);
						var sc:Number = Math.min(34 / rawW, 34 / rawH);
						bmp.scaleX = sc;
						bmp.scaleY = sc;
						bmp.x = Math.round((44 - rawW * sc) * 0.5);
						bmp.y = Math.round((44 - rawH * sc) * 0.5);
						wrap.addChild(bmp);
					};
				};
			}
			catch (err:*)
			{
			};
			return wrap;
		}

		private function openConfirmLinkPopup(partner:String, partDisp:String, slotIdx:int, partnerCostumeName:String, partnerCostumeData:Object, costumeName:String, payload:Object, author:String):void
		{
			closeAllPopups();
			var pop:Sprite = createModalBackdrop();
			var pw:Number = 334;
			var ph:Number = 178;
			var box:Sprite = createModalPanel(pw, ph);
			pop.addChild(box);

			var title:TextField = makeText("CONFIRM LINKED SAVE", 10, 0xFFFFFF, true, true);
			title.x = 12; title.y = 10; box.addChild(title);

			var l1:TextField = makeText("Link \"" + costumeName + "\" with:", 8.5, 0xCBD5E1, false, true);
			l1.x = 12; l1.y = 28; box.addChild(l1);

			var l2:TextField = makeText(partDisp + " — \"" + partnerCostumeName + "\" (Custom #" + (slotIdx + 1) + ")", 9, 0xFFCC00, true, true);
			l2.x = 12; l2.y = 43; box.addChild(l2);

			// Side-by-side recolored stock icons for both linked forms!
			var curIcon:Sprite = buildRecoloredStockPreview(m_statsName, payload);
			curIcon.x = Math.round(pw * 0.5) - 66;
			curIcon.y = 66;
			box.addChild(curIcon);

			var arrowTf:TextField = makeText("<->", 12, 0xFFFFFF, true, true);
			arrowTf.x = Math.round((pw - arrowTf.width) * 0.5);
			arrowTf.y = 78;
			box.addChild(arrowTf);

			var partIcon:Sprite = buildRecoloredStockPreview(partner, partnerCostumeData);
			partIcon.x = Math.round(pw * 0.5) + 22;
			partIcon.y = 66;
			box.addChild(partIcon);

			var curLbl:TextField = makeText((m_statsName == "gigabowser" ? "GIGA" : m_statsName.toUpperCase()), 7.5, 0xCBD5E1, true, true);
			curLbl.x = curIcon.x + Math.round((44 - curLbl.width) * 0.5);
			curLbl.y = 113;
			box.addChild(curLbl);

			var partLbl:TextField = makeText((partner == "gigabowser" ? "GIGA" : partner.toUpperCase()), 7.5, 0xCBD5E1, true, true);
			partLbl.x = partIcon.x + Math.round((44 - partLbl.width) * 0.5);
			partLbl.y = 113;
			box.addChild(partLbl);

			var okBtn:Sprite = makeButton("CONFIRM LINK", 112, 24, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(e:MouseEvent):void
			{
				try
				{
					PaletteMakerUtils.saveCostume(m_statsName, costumeName, payload, author, false, false, slotIdx);
					closeAllPopups();
					Ssf2.MultiplayerManager.notify("Linked \"" + costumeName + "\" to " + partDisp + " #" + (slotIdx + 1) + " (" + partnerCostumeName + ")!");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (se:*) {};
				}
				catch (err:*)
				{
					Ssf2.MultiplayerManager.notify("Link save failed: " + err);
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (se2:*) {};
				};
			});
			okBtn.x = pw - 204; okBtn.y = ph - 34; box.addChild(okBtn);

			var cancelBtn:Sprite = makeButton("CANCEL", 76, 24, m_theme.dark, 0xFFFFFF, m_theme.border, function(e:MouseEvent):void
			{
				closeAllPopups();
			});
			cancelBtn.x = pw - 88; cancelBtn.y = ph - 34; box.addChild(cancelBtn);

			m_sharePopup = pop;
			m_popupLayer.addChild(pop);
		}

		// =========================================================
		// SHARE POPUP (COPY/PASTE CODE + EXPORT/IMPORT COLOR SHEET)
		// =========================================================

		private function openSharePopup(e:MouseEvent = null):void
		{
			closeAllPopups();
			var pop:Sprite = createModalBackdrop();
			var showCode:Boolean = SimplePaletteData.devMode;
			var pw:Number = 304;
			var ph:Number = showCode ? 226 : 172;
			var box:Sprite = createModalPanel(pw, ph);
			pop.addChild(box);

			var title:TextField = makeText("SHARE & COLOR SHEETS", 11, 0xFFFFFF, true, true);
			title.x = 12; title.y = 10; box.addChild(title);

			// Row 1 (TOP): Color Sheet & Code (PNG with embedded SSF2Costume tEXt chunk)
			var topLbl:TextField = makeText("COLOR SHEET AND CODE (PNG):", 8, 0xFFFFFF, true, true);
			topLbl.x = 12; topLbl.y = 32; box.addChild(topLbl);

			var copySheetBtn:Sprite = makeButton("COPY SHEET", 134, 24, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				onCopyColorSheetClick(ev);
				closeAllPopups();
			});
			copySheetBtn.x = 12; copySheetBtn.y = 47; box.addChild(copySheetBtn);

			var saveSheetBtn:Sprite = makeButton("SAVE SHEET", 134, 24, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				onExportColorSheetClick(ev);
				closeAllPopups();
			});
			saveSheetBtn.x = 158; saveSheetBtn.y = 47; box.addChild(saveSheetBtn);

			// Row 2: Export Multiple & Import Sheet
			var batchLbl:TextField = makeText("BATCH EXPORT & IMPORT:", 8, 0xFFFFFF, true, true);
			batchLbl.x = 12; batchLbl.y = 81; box.addChild(batchLbl);

			var multiBtn:Sprite = makeButton("EXPORT MULTIPLE", 134, 24, m_theme.box, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				openExportMultiplePopup();
			});
			multiBtn.x = 12; multiBtn.y = 96; box.addChild(multiBtn);

			var impSheetBtn:Sprite = makeButton("IMPORT SHEET", 134, 24, m_theme.box, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				closeAllPopups();
				onImportColorSheetClick(ev);
			});
			impSheetBtn.x = 158; impSheetBtn.y = 96; box.addChild(impSheetBtn);

			// Row 3: Palette Code (Text) — Dev Mode only so normal users use Copy Sheet / Save Sheet
			if (showCode)
			{
				var codeLbl:TextField = makeText("PALETTE CODE (TEXT):", 8, 0xFFFFFF, true, true);
				codeLbl.x = 12; codeLbl.y = 130; box.addChild(codeLbl);

				var copyBtn:Sprite = makeButton("COPY CODE", 134, 24, m_theme.dark, 0xFFFFFF, m_theme.border, function(ev:MouseEvent):void
				{
					onCopyCodeClick(ev);
					closeAllPopups();
				});
				copyBtn.x = 12; copyBtn.y = 145; box.addChild(copyBtn);

				var pasteBtn:Sprite = makeButton("PASTE CODE", 134, 24, m_theme.dark, 0xFFFFFF, m_theme.border, function(ev:MouseEvent):void
				{
					onPasteCodeClick(ev);
					closeAllPopups();
				});
				pasteBtn.x = 158; pasteBtn.y = 145; box.addChild(pasteBtn);
			}

			var closeBtn:Sprite = makeButton("CLOSE", 76, 22, m_theme.dark, 0xFFFFFF, m_theme.border, function(ev:MouseEvent):void
			{
				closeAllPopups();
			});
			closeBtn.x = pw - 88; closeBtn.y = ph - 32; box.addChild(closeBtn);

			m_sharePopup = pop;
			m_popupLayer.addChild(pop);
			try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sfxErr:*) {};
		}

		private function onCopyCodeClick(e:MouseEvent):void
		{
			try
			{
				var payload:Object = SimplePaletteData.buildPaletteDataFromGroups(m_statsName, m_groups, m_states, m_baseTemplate, m_swatchOverrides);
				var formatted:String = SimplePaletteData.formatCostumeJson(payload, m_nameInput ? m_nameInput.text : m_savedNameText, SimplePaletteData.creatorName);
				Clipboard.generalClipboard.clear();
				Clipboard.generalClipboard.setData(ClipboardFormats.TEXT_FORMAT, formatted, false);
				Ssf2.MultiplayerManager.notify("Copied palette code to clipboard!");
				Ssf2.SoundQueue.instance.playSoundEffect("menu_select");
			}
			catch (err:*)
			{
				Ssf2.MultiplayerManager.notify("Copy code failed");
			};
		}

		private function onPasteCodeClick(e:MouseEvent):void
		{
			try
			{
				var raw:String = Clipboard.generalClipboard.getData(ClipboardFormats.TEXT_FORMAT) as String;
				if (!raw || raw.length < 2)
				{
					Ssf2.MultiplayerManager.notify("Clipboard is empty");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e1:*) {};
					return;
				};
				var parsed:Object = JSON.parse(raw);
				if (!parsed || (!parsed.paletteSwap && !parsed.paletteSwapPA))
				{
					Ssf2.MultiplayerManager.notify("Clipboard does not contain valid palette code");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e2:*) {};
					return;
				};
				pushUndoSnapshot();
				m_editSeq = 1;
				m_swatchOverrides = SimplePaletteData.extractExactSwatchMap(parsed);
				var pBaseSeed:Dictionary = m_baseTemplate ? SimplePaletteData.extractExactSwatchMap(m_baseTemplate) : null;
				for (var pb:int = 0; pb < m_allPaletteColors.length; pb++)
				{
					var pRgbKey:uint = uint(m_allPaletteColors[pb]) & 0x00FFFFFF;
					if (m_swatchOverrides[pRgbKey] === undefined)
					{
						m_swatchOverrides[pRgbKey] = (pBaseSeed && pBaseSeed[pRgbKey] !== undefined) ? uint(pBaseSeed[pRgbKey]) : (0xFF000000 | pRgbKey);
					};
				};
				m_states = SimplePaletteData.extractStatesFromCostume(m_groups, parsed);
				for (var si:int = 0; si < m_states.length; si++) m_states[si].editOrder = 0;
				var cname:String = parsed.profile ? String(parsed.profile) : (parsed.info ? String(parsed.info) : m_savedNameText);
				if (cname && cname.length > 0)
				{
					m_savedNameText = cname;
					if (m_nameInput) m_nameInput.text = cname;
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
				Ssf2.MultiplayerManager.notify("Pasted palette code!");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (e3:*) {};
			}
			catch (err:*)
			{
				Ssf2.MultiplayerManager.notify("Invalid palette code in clipboard");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e4:*) {};
			};
		}

		private function onExportColorSheetClick(e:MouseEvent):void
		{
			if (!m_outSheet)
			{
				Ssf2.MultiplayerManager.notify("Color sheet not loaded yet");
				return;
			};
			try
			{
				// Ensure clean render without flash highlight
				m_flashIdx = -1;
				m_flashRgbSet = null;
				m_hoverPaletteSwatchRgb = -1;
				renderRecoloredSprites();
				var baseName:String = (m_nameInput && m_nameInput.text.length > 0) ? m_nameInput.text : m_statsName;
				baseName = baseName.replace(/[^a-zA-Z0-9_\- ]/g, "").replace(/\s+/g, "_");
				if (!baseName || baseName.length == 0) baseName = m_statsName;
				var payload:Object = SimplePaletteData.buildPaletteDataFromGroups(m_statsName, m_groups, m_states, m_baseTemplate, m_swatchOverrides);
				applyLoadedFilterProps(payload);
				var costumeTitle:String = (m_nameInput && m_nameInput.text.length > 0) ? m_nameInput.text : m_savedNameText;
				var jsonCode:String = SimplePaletteData.formatCostumeJson(payload, costumeTitle, SimplePaletteData.creatorName);
				var sheetBd:BitmapData = buildTemplateColorSheet(null, payload);
				var masksJson:String = null;
				if (m_textureMasks && m_textureMasks.length > 0)
				{
					masksJson = ColorSheetIO.encodeMaskTexturesJson(m_textureMasks);
					var baseSheet:BitmapData = sheetBd ? sheetBd : m_outSheet;
					if (baseSheet)
					{
						var withStrip:BitmapData = ColorSheetIO.appendMaskStrip(baseSheet, m_textureMasks);
						if (withStrip && withStrip !== baseSheet)
						{
							if (sheetBd) sheetBd.dispose();
							sheetBd = withStrip;
						};
					};
				};
				ColorSheetIO.exportPngWithCode(sheetBd ? sheetBd : m_outSheet, baseName + "_colorsheet.png", jsonCode, masksJson);
				if (sheetBd) sheetBd.dispose();
				Ssf2.MultiplayerManager.notify(masksJson ? "Saving color sheet PNG with embedded masks..." : "Saving color sheet PNG with embedded code...");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sErr:*) {};
			}
			catch (err:*)
			{
				Ssf2.MultiplayerManager.notify("Color sheet export failed");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (eErr:*) {};
			};
		}

		private function onCopyColorSheetClick(e:MouseEvent):void
		{
			if (!m_outSheet)
			{
				Ssf2.MultiplayerManager.notify("Color sheet not ready yet");
				return;
			};
			try
			{
				m_flashIdx = -1;
				m_flashRgbSet = null;
				m_hoverPaletteSwatchRgb = -1;
				renderRecoloredSprites();
				var costumeTitle:String = (m_nameInput && m_nameInput.text.length > 0) ? m_nameInput.text : m_savedNameText;
				var baseName:String = costumeTitle.replace(/[^a-zA-Z0-9_\- ]/g, "").replace(/\s+/g, "_");
				if (!baseName || baseName.length == 0) baseName = m_statsName;
				var payload:Object = SimplePaletteData.buildPaletteDataFromGroups(m_statsName, m_groups, m_states, m_baseTemplate, m_swatchOverrides);
				applyLoadedFilterProps(payload);
				var jsonCode:String = SimplePaletteData.formatCostumeJson(payload, costumeTitle, SimplePaletteData.creatorName);
				var sheetBd:BitmapData = buildTemplateColorSheet(null, payload);
				var masksJson:String = null;
				if (m_textureMasks && m_textureMasks.length > 0)
				{
					masksJson = ColorSheetIO.encodeMaskTexturesJson(m_textureMasks);
					var baseSheetC:BitmapData = sheetBd ? sheetBd : m_outSheet;
					if (baseSheetC)
					{
						var withStripC:BitmapData = ColorSheetIO.appendMaskStrip(baseSheetC, m_textureMasks);
						if (withStripC && withStripC !== baseSheetC)
						{
							if (sheetBd) sheetBd.dispose();
							sheetBd = withStripC;
						};
					};
				};
				var ok:Boolean = ColorSheetIO.copyPngWithCodeToClipboard(sheetBd ? sheetBd : m_outSheet, baseName + "_colorsheet.png", jsonCode, masksJson);
				if (sheetBd) sheetBd.dispose();
				if (ok)
				{
					Ssf2.MultiplayerManager.notify(masksJson ? "Copied sheet PNG (with masks & code) to clipboard!" : "Copied sheet PNG (with embedded code) to clipboard!");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sErr:*) {};
				}
				else
				{
					Ssf2.MultiplayerManager.notify("Clipboard copy failed");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (eErr:*) {};
				};
			}
			catch (err:*)
			{
				Ssf2.MultiplayerManager.notify("Clipboard copy failed");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e2:*) {};
			};
		}

		private function openExportMultiplePopup():void
		{
			closeAllPopups();
			var costumes:Array = [];
			try { costumes = PaletteMakerUtils.loadCostumes(m_statsName); } catch (e:*) { costumes = []; };
			if (!costumes || costumes.length == 0)
			{
				Ssf2.MultiplayerManager.notify("No saved costumes for " + capitalize(m_statsName) + " yet!");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e2:*) {};
				return;
			};

			var pop:Sprite = createModalBackdrop();
			var pw:Number = 330;
			var ph:Number = 266;
			var box:Sprite = createModalPanel(pw, ph);
			pop.addChild(box);

			var title:TextField = makeText("EXPORT MULTIPLE COLOR SHEETS", 10, 0xFFFFFF, true, true);
			title.x = 12; title.y = 10; box.addChild(title);

			var selected:Array = [];
			for (var si:int = 0; si < costumes.length; si++) selected.push(true);

			var rowsLayer:Sprite = new Sprite();
			rowsLayer.x = 12;
			rowsLayer.y = 54;
			box.addChild(rowsLayer);

			var visRows:int = 7;
			var rowH:Number = 22;
			var scrollOff:int = 0;
			var maxScr:int = Math.max(0, costumes.length - visRows);
			var expBtn:Sprite = null;

			var countSel:Function = function():int
			{
				var c:int = 0;
				for (var k:int = 0; k < selected.length; k++) if (selected[k]) c++;
				return c;
			};

			var updateExpLabel:Function = function():void
			{
				if (!expBtn) return;
				var tf:TextField = expBtn.getChildByName("lbl") as TextField;
				if (tf)
				{
					tf.text = "EXPORT (" + countSel() + ")";
					tf.x = Math.round((118 - tf.width) * 0.5);
				};
			};

			var renderList:Function = function():void
			{
				while (rowsLayer.numChildren > 0) rowsLayer.removeChildAt(0);
				if (scrollOff < 0) scrollOff = 0;
				if (scrollOff > maxScr) scrollOff = maxScr;
				for (var vi:int = 0; vi < visRows; vi++)
				{
					var idx:int = scrollOff + vi;
					if (idx >= costumes.length) break;
					var cObj:Object = costumes[idx];
					var cName:String = cObj.profile ? String(cObj.profile) : (cObj.info ? String(cObj.info) : ("Costume " + (idx + 1)));
					var isOn:Boolean = Boolean(selected[idx]);
					var row:Sprite = new Sprite();
					row.y = vi * rowH;
					row.buttonMode = true;
					row.useHandCursor = true;
					row.graphics.beginFill(isOn ? m_theme.box : m_theme.dark, 0.9);
					row.graphics.drawRoundRect(0, 0, pw - 24, rowH - 2, 3, 3);
					row.graphics.endFill();

					var chk:Shape = new Shape();
					chk.graphics.beginFill(isOn ? m_theme.boxSel : 0x061408, 1);
					chk.graphics.lineStyle(1, 0xFFFFFF, 0.85);
					chk.graphics.drawRoundRect(5, 4, 12, 12, 2, 2);
					chk.graphics.endFill();
					if (isOn)
					{
						chk.graphics.lineStyle(2, 0xFFFFFF, 1);
						chk.graphics.moveTo(7, 10);
						chk.graphics.lineTo(10, 13);
						chk.graphics.lineTo(15, 7);
					};
					row.addChild(chk);

					var lbl:TextField = makeText(cName, 9, 0xFFFFFF, true, true);
					lbl.x = 22; lbl.y = 3;
					row.addChild(lbl);
					bindExportMultiRow(row, idx, selected, renderList, updateExpLabel);
					rowsLayer.addChild(row);
				};
			};

			var allBtn:Sprite = makeButton("ALL", 46, 18, m_theme.box, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				for (var k:int = 0; k < selected.length; k++) selected[k] = true;
				renderList(); updateExpLabel();
			});
			allBtn.x = 12; allBtn.y = 30; box.addChild(allBtn);

			var noneBtn:Sprite = makeButton("NONE", 48, 18, m_theme.dark, 0xFFFFFF, m_theme.border, function(ev:MouseEvent):void
			{
				for (var k:int = 0; k < selected.length; k++) selected[k] = false;
				renderList(); updateExpLabel();
			});
			noneBtn.x = 62; noneBtn.y = 30; box.addChild(noneBtn);

			var hintTf:TextField = makeText("Embeds SSF2Costume code in each PNG", 8, m_theme.accent, false, true);
			hintTf.x = 118; hintTf.y = 32; box.addChild(hintTf);

			expBtn = makeButton("EXPORT (" + costumes.length + ")", 118, 22, m_theme.boxSel, 0xFFFFFF, m_theme.accent, function(ev:MouseEvent):void
			{
				var chosen:Array = [];
				for (var k:int = 0; k < costumes.length; k++) if (selected[k]) chosen.push(costumes[k]);
				if (chosen.length == 0)
				{
					Ssf2.MultiplayerManager.notify("Select at least 1 costume!");
					return;
				};
				closeAllPopups();
				runBatchExportSheets(chosen);
			});
			expBtn.x = pw - 130; expBtn.y = ph - 32; box.addChild(expBtn);

			var cancelBtn:Sprite = makeButton("CANCEL", 74, 22, m_theme.dark, 0xFFFFFF, m_theme.border, function(ev:MouseEvent):void
			{
				closeAllPopups();
			});
			cancelBtn.x = 12; cancelBtn.y = ph - 32; box.addChild(cancelBtn);

			renderList();
			box.addEventListener(MouseEvent.MOUSE_WHEEL, function(we:MouseEvent):void
			{
				scrollOff += (we.delta > 0) ? -2 : 2;
				renderList();
				we.stopPropagation();
			});

			m_sharePopup = pop;
			m_popupLayer.addChild(pop);
		}

		private function bindExportMultiRow(row:Sprite, idx:int, selected:Array, renderFn:Function, updateLblFn:Function):void
		{
			row.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				selected[idx] = !selected[idx];
				renderFn();
				updateLblFn();
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_hover"); } catch (err:*) {};
			});
		}

		private function runBatchExportSheets(chosenCostumes:Array):void
		{
			try
			{
				var folder:File = File.documentsDirectory.resolvePath("SSF2 Custom Colors");
				folder.addEventListener(Event.SELECT, function(ev:Event):void
				{
					var targetDir:File = ev.target as File;
					var okCount:int = 0;
					for (var i:int = 0; i < chosenCostumes.length; i++)
					{
						var cObj:Object = chosenCostumes[i];
						if (!cObj) continue;
						var cName:String = cObj.profile ? String(cObj.profile) : (cObj.info ? String(cObj.info) : (m_statsName + "_" + (i + 1)));
						var author:String = cObj.author ? String(cObj.author) : SimplePaletteData.creatorName;
						var safeName:String = cName.replace(/[^a-zA-Z0-9_\- ]/g, "").replace(/\s+/g, "_");
						if (!safeName || safeName.length == 0) safeName = m_statsName + "_" + (i + 1);

						var cMap:Dictionary = SimplePaletteData.extractExactSwatchMap(cObj);
						// Seed any unmapped palette colors to base SWF RGB
						for (var pi:int = 0; pi < m_allPaletteColors.length; pi++)
						{
							var rgb:uint = uint(m_allPaletteColors[pi]) & 0x00FFFFFF;
							if (cMap[rgb] === undefined) cMap[rgb] = 0xFF000000 | rgb;
						};
						var cPayload:Object = PaletteMakerUtils.repairCostumeData(cObj);
						var jsonCode:String = SimplePaletteData.formatCostumeJson(cPayload, cName, author);
						var bd:BitmapData = buildTemplateColorSheet(cMap, cPayload);
						if (bd)
						{
							var outFile:File = targetDir.resolvePath(safeName + "_colorsheet.png");
							if (ColorSheetIO.writePngWithCodeToFile(bd, outFile, jsonCode)) okCount++;
							bd.dispose();
						};
					};
					Ssf2.MultiplayerManager.notify("Exported " + okCount + "/" + chosenCostumes.length + " color sheets with embedded code!");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sErr:*) {};
				});
				folder.browseForDirectory("Select folder to export Color Sheets (with embedded code)");
			}
			catch (err:*)
			{
				Ssf2.MultiplayerManager.notify("Batch export failed");
			};
		}

		/** Compose the pixel-perfect 800x600 template color sheet (+1px lossless import strip at y=600). */
		private function buildTemplateColorSheet(overrideLut:Dictionary = null, overridePayload:Object = null):BitmapData
		{
			try
			{
				var tplBmp:Bitmap = new ColorSheetTemplateAsset() as Bitmap;
				if (!tplBmp || !tplBmp.bitmapData) return null;
				var tpl:BitmapData = tplBmp.bitmapData;
				var tw:int = tpl.width;
				var th:int = tpl.height;

				var lut:Dictionary = overrideLut ? overrideLut : SimplePaletteData.buildColorLut(m_groups, m_states, -1, m_swatchOverrides, null);
				var payload:Object = overridePayload ? PaletteMakerUtils.repairCostumeData(overridePayload) : PaletteMakerUtils.repairCostumeData(
					SimplePaletteData.buildPaletteDataFromGroups(m_statsName, m_groups, m_states, m_baseTemplate, m_swatchOverrides)
				);

				// Build a pixel-recolored sheet bitmap for this LUT (supports batch export without mutating editor state!)
				var workSheet:BitmapData = m_outSheet;
				var tempSheet:BitmapData = null;
				if (overrideLut && m_srcSheet && m_srcPixels)
				{
					tempSheet = new BitmapData(m_srcSheet.width, m_srcSheet.height, true, 0x00000000);
					var len:int = m_srcPixels.length;
					var vec:Vector.<uint> = new Vector.<uint>(len, true);
					for (var vi:int = 0; vi < len; vi++)
					{
						var px:uint = m_srcPixels[vi];
						var srcA:uint = px >>> 24;
						if (srcA == 0) { vec[vi] = 0; continue; };
						var mapped:* = lut[px & 0x00FFFFFF];
						if (mapped !== undefined)
						{
							var mA:uint = uint(mapped) >>> 24;
							var outA:uint = (srcA == 255) ? mA : uint((srcA * mA) / 255);
							vec[vi] = (outA << 24) | (uint(mapped) & 0x00FFFFFF);
						}
						else
						{
							vec[vi] = px;
						};
					};
					tempSheet.setVector(tempSheet.rect, vec);
					workSheet = tempSheet;
				};

				var sheetMaskPal:Object = (payload && payload.paletteSwap && TextureMaskRuntime.hasMasks(payload.paletteSwap))
					? payload.paletteSwap
					: ((m_textureMasks && m_textureMasks.length > 0) ? { "textureMasks": m_textureMasks } : null);

				// Extract fresh recolored sprite bitmaps from ALL loaded sprites BEFORE sizing the 9-slice template!
				var spriteBds:Array = [];
				var miscBds:Array = [];
				var tempAlloc:Array = [];
				var recolorOneBd:Function = function(src:BitmapData):BitmapData
				{
					var w:int = src.width;
					var h:int = src.height;
					var dst:BitmapData = new BitmapData(w, h, true, 0x00000000);
					var sVec:Vector.<uint> = src.getVector(src.rect);
					var dVec:Vector.<uint> = new Vector.<uint>(sVec.length, true);
					for (var k:int = 0; k < sVec.length; k++)
					{
						var sp:uint = sVec[k];
						var sa:uint = sp >>> 24;
						if (sa == 0) { dVec[k] = 0; continue; };
						var mp:* = lut[sp & 0x00FFFFFF];
						if (mp !== undefined)
						{
							var ma:uint = uint(mp) >>> 24;
							var oa:uint = (sa == 255) ? ma : uint((sa * ma) / 255);
							dVec[k] = (oa << 24) | (uint(mp) & 0x00FFFFFF);
						}
						else
						{
							dVec[k] = sp;
						};
					};
					dst.setVector(dst.rect, dVec);
					if (sheetMaskPal)
					{
						TextureMaskRuntime.applyToBitmapData(dst, sheetMaskPal, src);
					};
					return dst;
				};

				if (m_liveUniqueRaw && m_liveUniqueRaw.length > 0)
				{
					for (var ri:int = 0; ri < m_liveUniqueRaw.length; ri++)
					{
						var rawEnt:Object = m_liveUniqueRaw[ri];
						if (!rawEnt || !rawEnt.srcBd) continue;
						var rawBd:BitmapData = rawEnt.srcBd as BitmapData;
						var rb:BitmapData = recolorOneBd(rawBd);
						tempAlloc.push(rb);
						var rLbl:String = String(rawEnt.label || "").toLowerCase();
						var rIsIcon:Boolean = (rLbl == "__stock__" || rLbl.indexOf("ball") >= 0);
						if (rIsIcon || rawEnt.hidden == true)
						{
							miscBds.push(rb);
						}
						else
						{
							spriteBds.push(rb);
						};
					};
				}
				else
				{
					for (var ui:int = 0; ui < m_uniqueBitmaps.length; ui++)
					{
						var uEnt:Object = m_uniqueBitmaps[ui];
						if (!uEnt || !uEnt.crop || !workSheet) continue;
						var uc:Object = uEnt.crop;
						var ub:BitmapData = new BitmapData(uc.w, uc.h, true, 0x00000000);
						ub.copyPixels(workSheet, new Rectangle(uc.x, uc.y, uc.w, uc.h), new Point(0, 0));
						if (sheetMaskPal && m_srcSheet)
						{
							var uOrig:BitmapData = new BitmapData(uc.w, uc.h, true, 0x00000000);
							uOrig.copyPixels(m_srcSheet, new Rectangle(uc.x, uc.y, uc.w, uc.h), new Point(0, 0));
							TextureMaskRuntime.applyToBitmapData(ub, sheetMaskPal, uOrig);
							uOrig.dispose();
						};
						tempAlloc.push(ub);
						var lbl:String = String(uc.label || "").toLowerCase();
						var isIcon:Boolean = (lbl == "__stock__" || lbl.indexOf("ball") >= 0);
						if (isIcon)
						{
							miscBds.push(ub);
						}
						else
						{
							spriteBds.push(ub);
						};
					};
				};
				if (spriteBds.length == 0 && miscBds.length > 0)
				{
					spriteBds = miscBds.concat();
				};

				// Measure row-packed footprint so the existing template 9-slice expands only when sprites overflow.
				var measurePack:Function = function(bds:Array, maxRowW:int):Object
				{
					var gap:int = 6;
					var curX:int = 0, curY:int = 0, rowH:int = 0, maxW:int = 0;
					for (var bi:int = 0; bi < bds.length; bi++)
					{
						var b:BitmapData = bds[bi] as BitmapData;
						if (!b) continue;
						if (curX > 0 && curX + b.width > maxRowW)
						{
							curX = 0;
							curY += rowH + gap;
							rowH = 0;
						};
						curX += b.width + gap;
						if (curX - gap > maxW) maxW = curX - gap;
						if (b.height > rowH) rowH = b.height;
					};
					return { w: maxW, h: curY + rowH };
				};

				var baseSprW:int = 412, baseSprH:int = 260;
				var baseMiscW:int = 772, baseMiscH:int = 191;
				var maxSingleSprW:int = 0;
				for (var swi:int = 0; swi < spriteBds.length; swi++)
				{
					var sb0:BitmapData = spriteBds[swi] as BitmapData;
					if (sb0 && sb0.width > maxSingleSprW) maxSingleSprW = sb0.width;
				};
				var maxSingleMiscW:int = 0;
				for (var mwi:int = 0; mwi < miscBds.length; mwi++)
				{
					var mb0:BitmapData = miscBds[mwi] as BitmapData;
					if (mb0 && mb0.width > maxSingleMiscW) maxSingleMiscW = mb0.width;
				};
				var extraW:int = Math.max(0, Math.max(maxSingleSprW - baseSprW, maxSingleMiscW - baseMiscW));
				var sprPackW:int = baseSprW + extraW;
				var sprMeas:Object = measurePack(spriteBds, sprPackW);
				var extraTopH:int = Math.max(0, int(sprMeas.h) - baseSprH);
				var miscPackW:int = baseMiscW + extraW;
				var miscMeas:Object = measurePack(miscBds, miscPackW);
				var extraMiscH:int = Math.max(0, int(miscMeas.h) - baseMiscH);

				var tplW:int = tw + extraW;
				var tplH:int = th + extraTopH + extraMiscH;
				var outW:int = Math.max(tplW, m_allPaletteColors.length);
				var out:BitmapData = new BitmapData(outW, tplH + 1, true, 0x00000000);

				if (extraW == 0 && extraTopH == 0 && extraMiscH == 0)
				{
					out.copyPixels(tpl, tpl.rect, new Point(0, 0));
				}
				else
				{
					// Exact 9-slice stretch of color_sheet_template.png (divX=458, topY=36, miscY=379)
					var divX:int = 458;
					var topY:int = 36;
					var miscY:int = 379;
					var tileRect:Function = function(srcX:int, srcY:int, srcW:int, srcH:int, dstX:int, dstY:int, dstW:int, dstH:int):void
					{
						if (dstW <= 0 || dstH <= 0 || srcW <= 0 || srcH <= 0) return;
						var yy:int = 0;
						while (yy < dstH)
						{
							var ch:int = Math.min(srcH, dstH - yy);
							var xx:int = 0;
							while (xx < dstW)
							{
								var cw:int = Math.min(srcW, dstW - xx);
								out.copyPixels(tpl, new Rectangle(srcX, srcY, cw, ch), new Point(dstX + xx, dstY + yy));
								xx += cw;
							};
							yy += ch;
						};
					};

					// 1. Top PALETTES bar (y: 0..topY+2)
					out.copyPixels(tpl, new Rectangle(0, 0, tw, topY + 2), new Point(0, 0));
					tileRect(tw - 16, 0, 16, topY + 2, tw, 0, extraW, topY + 2);

					// 2. SPRITES header (y: topY..70)
					out.copyPixels(tpl, new Rectangle(0, topY, divX - 16, 70 - topY), new Point(0, topY));
					tileRect(divX - 32, topY, 16, 70 - topY, divX - 16, topY, extraW, 70 - topY);
					out.copyPixels(tpl, new Rectangle(divX - 16, topY, 16, 70 - topY), new Point(divX - 16 + extraW, topY));

					// 3. SPRITES body (x: 0..divX, y: 70..miscY) — stretch x in [100..divX-40], y in [150..miscY-40]
					var sprTopH:int = 80; // 70..150
					var sprBotY:int = miscY - 40;
					var sprBotH:int = 40;
					var sprMidH:int = (sprBotY - 150) + extraTopH;
					var sprRightX:int = divX - 40;
					var sprMidW:int = (sprRightX - 100) + extraW;
					// Top band of SPRITES body
					out.copyPixels(tpl, new Rectangle(0, 70, 100, sprTopH), new Point(0, 70));
					tileRect(100, 70, 32, sprTopH, 100, 70, sprMidW, sprTopH);
					out.copyPixels(tpl, new Rectangle(sprRightX, 70, 40, sprTopH), new Point(100 + sprMidW, 70));
					// Middle band of SPRITES body
					tileRect(0, 150, 100, 32, 0, 150, 100, sprMidH);
					tileRect(100, 150, 32, 32, 100, 150, sprMidW, sprMidH);
					tileRect(sprRightX, 150, 40, 32, 100 + sprMidW, 150, 40, sprMidH);
					// Bottom band of SPRITES body
					out.copyPixels(tpl, new Rectangle(0, sprBotY, 100, sprBotH), new Point(0, 150 + sprMidH));
					tileRect(100, sprBotY, 32, sprBotH, 100, 150 + sprMidH, sprMidW, sprBotH);
					out.copyPixels(tpl, new Rectangle(sprRightX, sprBotY, 40, sprBotH), new Point(100 + sprMidW, 150 + sprMidH));

					// 4. PORTRAIT section (x: divX..tw, y: topY..miscY) — shifted right by extraW, stretched vertically by extraTopH
					var portW:int = tw - divX;
					out.copyPixels(tpl, new Rectangle(divX, topY, portW, 150 - topY), new Point(divX + extraW, topY));
					tileRect(divX, 150, portW, 32, divX + extraW, 150, portW, sprMidH);
					out.copyPixels(tpl, new Rectangle(divX, sprBotY, portW, sprBotH), new Point(divX + extraW, 150 + sprMidH));

					// 5. MISC section (y: miscY..th) — shifted down by extraTopH, stretched x by extraW and y by extraMiscH
					var miscDstY:int = miscY + extraTopH;
					var miscTopH:int = 71; // miscY (379) .. 450
					var miscBotY:int = th - 30;
					var miscBotH:int = 30;
					var miscMidH:int = (miscBotY - 450) + extraMiscH;
					var miscMidW:int = (tw - 240) + extraW;
					// Top band of MISC
					out.copyPixels(tpl, new Rectangle(0, miscY, 120, miscTopH), new Point(0, miscDstY));
					tileRect(200, miscY, 32, miscTopH, 120, miscDstY, miscMidW, miscTopH);
					out.copyPixels(tpl, new Rectangle(tw - 120, miscY, 120, miscTopH), new Point(120 + miscMidW, miscDstY));
					// Middle band of MISC
					tileRect(0, 450, 120, 32, 0, miscDstY + miscTopH, 120, miscMidH);
					tileRect(200, 450, 32, 32, 120, miscDstY + miscTopH, miscMidW, miscMidH);
					tileRect(tw - 120, 450, 120, 32, 120 + miscMidW, miscDstY + miscTopH, 120, miscMidH);
					// Bottom band of MISC
					out.copyPixels(tpl, new Rectangle(0, miscBotY, 120, miscBotH), new Point(0, miscDstY + miscTopH + miscMidH));
					tileRect(200, miscBotY, 32, miscBotH, 120, miscDstY + miscTopH + miscMidH, miscMidW, miscBotH);
					out.copyPixels(tpl, new Rectangle(tw - 120, miscBotY, 120, miscBotH), new Point(120 + miscMidW, miscDstY + miscTopH + miscMidH));
				};

				// 1. Top PALETTES strips: 1st = Portrait (paletteSwapPA), 2nd = Fighter (paletteSwap)
				var drawStripPair:Function = function(blk:Object, startY:int):void
				{
					if (!blk || !(blk.colors is Array) || !(blk.replacements is Array)) return;
					var cols:Array = blk.colors as Array;
					var reps:Array = blk.replacements as Array;
					var cnt:int = Math.min(cols.length, reps.length);
					if (cnt <= 0) return;
					var swW:int = (cnt * 2 <= tplW - 4) ? 2 : 1;
					var maxCnt:int = Math.min(cnt, int((tplW - 4) / swW));
					for (var si:int = 0; si < maxCnt; si++)
					{
						var cBase:uint = 0xFF000000 | (uint(cols[si]) & 0x00FFFFFF);
						var cRep:uint = uint(reps[si]);
						if ((cRep >>> 24) == 0) cRep = 0xFF000000 | (cRep & 0x00FFFFFF);
						out.fillRect(new Rectangle(2 + si * swW, startY, swW, 2), cBase);
						out.fillRect(new Rectangle(2 + si * swW, startY + 2, swW, 2), cRep);
					};
				};
				if (payload)
				{
					drawStripPair(payload.paletteSwapPA, 20);
					drawStripPair(payload.paletteSwap, 26);
				};

				// 2. PORTRAIT box — STRICT INTEGER PIXEL-PERFECT SCALING (1x, 2x, or 3x)
				if (workSheet && m_paCrop)
				{
					var paCopy:BitmapData = new BitmapData(m_paCrop.w, m_paCrop.h, true, 0x00000000);
					paCopy.copyPixels(workSheet, new Rectangle(m_paCrop.x, m_paCrop.y, m_paCrop.w, m_paCrop.h), new Point(0, 0));
					if (sheetMaskPal && m_srcSheet)
					{
						var paOrig:BitmapData = new BitmapData(m_paCrop.w, m_paCrop.h, true, 0x00000000);
						paOrig.copyPixels(m_srcSheet, new Rectangle(m_paCrop.x, m_paCrop.y, m_paCrop.w, m_paCrop.h), new Point(0, 0));
						TextureMaskRuntime.applyToBitmapData(paCopy, sheetMaskPal, paOrig);
						paOrig.dispose();
					};
					var paBoxX:int = 480 + extraW, paBoxY:int = 75, paBoxW:int = 300, paBoxH:int = 284 + extraTopH;
					var intSc:int = int(Math.floor(Math.min(paBoxW / paCopy.width, paBoxH / paCopy.height)));
					if (intSc < 1) intSc = 1;
					if (intSc > 3) intSc = 3;
					var paM:Matrix = new Matrix();
					paM.scale(intSc, intSc);
					paM.translate(
						paBoxX + int((paBoxW - paCopy.width * intSc) * 0.5),
						paBoxY + int((paBoxH - paCopy.height * intSc) * 0.5)
					);
					var paClip:Rectangle = new Rectangle(paBoxX, paBoxY, paBoxW, paBoxH);
					out.draw(paCopy, paM, null, null, paClip, false);
					if (m_paOverlayBd)
					{
						out.draw(m_paOverlayBd, paM, null, null, paClip, false);
					};
					paCopy.dispose();
				};

				// Helper: STRICT 1x PIXEL-PERFECT PACKING (centered for SPRITES, top-left for MISC, clipped to box!)
				var packPixelPerfect:Function = function(bds:Array, bx:int, by:int, bw:int, bh:int, centerInBox:Boolean = true):void
				{
					if (!bds || bds.length == 0) return;
					var gap:int = 6;
					var curX:int = 0, curY:int = 0, rowH:int = 0;
					var maxW:int = 0;
					var placed:Array = [];
					for (var bi:int = 0; bi < bds.length; bi++)
					{
						var b:BitmapData = bds[bi] as BitmapData;
						if (!b) continue;
						var sw:int = b.width;
						var sh:int = b.height;
						if (curX > 0 && curX + sw > bw)
						{
							curX = 0;
							curY += rowH + gap;
							rowH = 0;
						};
						if (curY + sh > bh) break;
						placed.push({ bd: b, x: curX, y: curY });
						curX += sw + gap;
						if (curX - gap > maxW) maxW = curX - gap;
						if (sh > rowH) rowH = sh;
					};
					var totalH:int = curY + rowH;
					var offX:int = centerInBox ? (bx + Math.max(0, int((bw - maxW) * 0.5))) : bx;
					var offY:int = centerInBox ? (by + Math.max(0, int((bh - totalH) * 0.5))) : by;
					for (var pi:int = 0; pi < placed.length; pi++)
					{
						var p:Object = placed[pi];
						var srcB:BitmapData = p.bd as BitmapData;
						var drawW:int = Math.min(srcB.width, (bx + bw) - (offX + p.x));
						var drawH:int = Math.min(srcB.height, (by + bh) - (offY + p.y));
						if (drawW > 0 && drawH > 0)
						{
							out.copyPixels(srcB, new Rectangle(0, 0, drawW, drawH), new Point(offX + p.x, offY + p.y), null, null, true);
						};
					};
				};

				// 3. SPRITES box — 1x pixel-perfect, auto-expanded so big sprites never overflow!
				packPixelPerfect(spriteBds, 22, 78, sprPackW, baseSprH + extraTopH, true);

				// 4. MISC box — 1x pixel-perfect, starting from upper-left corner!
				packPixelPerfect(miscBds, 14, 395 + extraTopH, miscPackW, baseMiscH + extraMiscH, false);

				// 5. Lossless ColorSheetIO bottom import strip at y = tplH
				for (var ci:int = 0; ci < m_allPaletteColors.length; ci++)
				{
					var baseRgb:uint = uint(m_allPaletteColors[ci]) & 0x00FFFFFF;
					var outArgb:uint = (lut[baseRgb] !== undefined) ? uint(lut[baseRgb]) : (0xFF000000 | baseRgb);
					out.setPixel32(ci, tplH, outArgb);
				};

				for (var ta:int = 0; ta < tempAlloc.length; ta++) (tempAlloc[ta] as BitmapData).dispose();
				if (tempSheet) tempSheet.dispose();
				return out;
			}
			catch (err:*)
			{
				Ssf2.gameLog("[SimplePaletteView] template sheet build err: " + err);
				return null;
			};
			return null;
		}

		private function onImportColorSheetClick(e:MouseEvent):void
		{
			if (!m_srcSheet)
			{
				Ssf2.MultiplayerManager.notify("Base color sheet not loaded yet");
				return;
			};
			ColorSheetIO.importPngs(function(items:Array):void
			{
				if (m_disposed || !items || items.length == 0) return;
				var item:Object = items[0];
				var bd:BitmapData = (item && item.bitmapData) ? (item.bitmapData as BitmapData) : null;
				if (!bd)
				{
					Ssf2.MultiplayerManager.notify("Could not read PNG image");
					return;
				};
				var importedStrip:Object = ColorSheetIO.readPaletteStrip(bd);
				bd.dispose();
				if (!importedStrip || !(importedStrip.colors is Array) || (importedStrip.colors as Array).length == 0)
				{
					Ssf2.MultiplayerManager.notify("Not a valid color sheet (missing bottom palette row)");
					try { Ssf2.SoundQueue.instance.playSoundEffect("menu_error"); } catch (e1:*) {};
					return;
				};
				var baseStrip:Object = ColorSheetIO.readPaletteStrip(m_srcSheet);
				var bases:Array = (baseStrip && baseStrip.colors is Array) ? (baseStrip.colors as Array) : m_allPaletteColors;
				var colors:Array = importedStrip.colors as Array;
				var n:int = Math.min(bases.length, colors.length);
				if (n <= 0)
				{
					Ssf2.MultiplayerManager.notify("Color sheet has no matching colors");
					return;
				};
				pushUndoSnapshot();
				m_editSeq = 1;
				m_swatchOverrides = new Dictionary();
				for (var i:int = 0; i < n; i++)
				{
					var bRgb:uint = uint(bases[i]) & 0x00FFFFFF;
					var repArgb:uint = uint(colors[i]);
					m_swatchOverrides[bRgb] = repArgb;
				};
				// Sync each group's primary state from the imported swatches
				for (var gi:int = 0; gi < m_groups.length; gi++)
				{
					var prim:uint = uint(m_groups[gi].basePrim) & 0x00FFFFFF;
					var mapped:uint = (m_swatchOverrides[prim] !== undefined) ? uint(m_swatchOverrides[prim]) : (0xFF000000 | uint(m_groups[gi].defTarget));
					m_states[gi] = {
						r: (mapped >> 16) & 0xFF,
						g: (mapped >> 8) & 0xFF,
						b: mapped & 0xFF,
						a: Math.round((((mapped >>> 24) & 0xFF) / 255.0) * 100),
						editOrder: 0
					};
				};
				var sheetName:String = ColorSheetIO.basenameNoExtension(item && item.name ? String(item.name) : "");
				if (sheetName && sheetName.length > 0)
				{
					sheetName = sheetName.replace(/_colorsheet$/i, "");
					m_savedNameText = sheetName;
					if (m_nameInput) m_nameInput.text = sheetName;
				};
				var embeddedMasks:Array = (item && item.rawBytes is ByteArray)
					? ColorSheetIO.extractEmbeddedMasksFromPng(item.rawBytes as ByteArray)
					: null;
				m_textureMasks = embeddedMasks ? embeddedMasks : [];
				if (embeddedMasks)
				{
					for (var emi:int = 0; emi < embeddedMasks.length; emi++)
					{
						if (embeddedMasks[emi] && embeddedMasks[emi].image)
						{
							TextureMaskRuntime.ensureLoaded(String(embeddedMasks[emi].image), function(ok:Boolean):void
							{
								if (ok)
								{
									refreshRightPanel();
									renderRecoloredSprites();
								};
							});
						};
					};
				};
				syncSlidersFromSelected();
				refreshRightPanel();
				renderRecoloredSprites();
				saveCurrentAsTempDraft();
				var maskMsg:String = (embeddedMasks && embeddedMasks.length > 0) ? (" + " + embeddedMasks.length + " mask(s)") : "";
				Ssf2.MultiplayerManager.notify("Imported color sheet (" + n + " colors" + maskMsg + ")!");
				try { Ssf2.SoundQueue.instance.playSoundEffect("menu_select"); } catch (sErr:*) {};
			});
		}

		private function onBackClick(e:MouseEvent):void
		{
			if (m_onExit != null) m_onExit();
		}

		// =========================================================
		// MODAL & UI HELPERS
		// =========================================================

		private function ensureAttackFxGroup():void
		{
			if (!m_groups) return;
			for (var i:int = 0; i < m_groups.length; i++)
			{
				if (m_groups[i] && m_groups[i].isFxGroup == true) return;
			};
			var curatedFx:Array = SimplePaletteData.getCuratedFxGroupsForCharacter(m_statsName);
			if (curatedFx != null)
			{
				for (var fi:int = 0; fi < curatedFx.length; fi++)
				{
					var spec:Object = curatedFx[fi];
					if (!spec) continue;
					var links:Array = (spec.linkages is Array) ? (spec.linkages as Array).concat() : [];
					m_groups.push({
						id: "__fx_" + String(spec.id || fi),
						fxId: String(spec.id || ("fx_" + fi)),
						name: String(spec.name || "Attack FX"),
						isFxGroup: true,
						fxLinkages: links,
						fxCatchAll: (spec.catchAll == true),
						basePrim: 0xFFFFFF,
						defTarget: 0xFFFFFF,
						origBasePrim: 0xFFFFFF,
						members: []
					});
				};
				return;
			};
			m_groups.push({
				id: "__attack_fx__",
				fxId: "global_fx",
				name: "Attack FX",
				isFxGroup: true,
				fxLinkages: [],
				basePrim: 0xFFFFFF,
				defTarget: 0xFFFFFF,
				origBasePrim: 0xFFFFFF,
				members: []
			});
		}

		private function captureLoadedFilterProps(src:Object):void
		{
			m_loadedFilterProps = null;
			m_textureMasks = [];
			if (src && src.paletteSwap && TextureMaskRuntime.hasMasks(src.paletteSwap))
			{
				var loadedMasks:Array = TextureMaskRuntime.cloneMasks(src.paletteSwap.textureMasks as Array);
				if (loadedMasks)
				{
					m_textureMasks = loadedMasks;
					for (var tmi:int = 0; tmi < m_textureMasks.length; tmi++)
					{
						if (m_textureMasks[tmi] && m_textureMasks[tmi].image)
						{
							TextureMaskRuntime.ensureLoaded(String(m_textureMasks[tmi].image), function(ok:Boolean):void
							{
								if (ok) renderRecoloredSprites();
							});
						};
					};
				};
			};
			var gi:int;
			if (m_groups && m_states)
			{
				for (gi = 0; gi < m_groups.length && gi < m_states.length; gi++)
				{
					if (m_groups[gi] && m_groups[gi].isFxGroup == true && m_states[gi])
					{
						m_states[gi].r = 255;
						m_states[gi].g = 255;
						m_states[gi].b = 255;
						m_states[gi].a = 100;
						m_states[gi].editOrder = 0;
					};
				};
			};
			if (!src) return;
			var keys:Array = [
				"hue", "saturation", "brightness", "contrast",
				"redMultiplier", "greenMultiplier", "blueMultiplier", "alphaMultiplier",
				"redOffset", "greenOffset", "blueOffset", "alphaOffset"
			];
			var found:Object = {};
			var anyNonDefault:Boolean = false;
			for (var i:int = 0; i < keys.length; i++)
			{
				var k:String = keys[i];
				if (src.hasOwnProperty(k) && src[k] != null && !isNaN(Number(src[k])))
				{
					var v:Number = Number(src[k]);
					found[k] = v;
					var isMult:Boolean = (k.indexOf("Multiplier") >= 0);
					if ((isMult && v != 1) || (!isMult && v != 0))
					{
						anyNonDefault = true;
					};
				};
			};
			if (anyNonDefault) m_loadedFilterProps = found;
			if (m_groups && m_states && src.fxGroups is Array)
			{
				var fgs:Array = src.fxGroups as Array;
				for (var fi:int = 0; fi < fgs.length; fi++)
				{
					var fg:Object = fgs[fi];
					if (!fg) continue;
					var fCol:uint = PaletteMakerUtils.coerceColorValue(fg.color) & 0x00FFFFFF;
					if (fCol == 0) continue;
					var fgId:String = fg.id ? String(fg.id) : "";
					var fgName:String = fg.name ? String(fg.name) : "";
					var fgEmptyLinks:Boolean = (!(fg.linkages is Array) || (fg.linkages as Array).length == 0);
					var matchIdx:int = -1;
					for (gi = 0; gi < m_groups.length && gi < m_states.length; gi++)
					{
						var gObj:Object = m_groups[gi];
						if (!gObj || gObj.isFxGroup != true) continue;
						var gFxId:String = gObj.fxId ? String(gObj.fxId) : String(gObj.id);
						if ((fgId.length > 0 && gFxId == fgId) || (fgName.length > 0 && String(gObj.name) == fgName))
						{
							matchIdx = gi;
							break;
						};
						if (fgEmptyLinks && (!(gObj.fxLinkages is Array) || (gObj.fxLinkages as Array).length == 0))
						{
							matchIdx = gi;
						};
					};
					if (matchIdx >= 0 && m_states[matchIdx])
					{
						m_states[matchIdx].r = (fCol >> 16) & 0xFF;
						m_states[matchIdx].g = (fCol >> 8) & 0xFF;
						m_states[matchIdx].b = fCol & 0xFF;
						m_states[matchIdx].a = (Number(fg.strength) > 0) ? Math.round(Number(fg.strength) * 100) : 100;
						m_states[matchIdx].editOrder = ++m_editSeq;
					};
				};
			};
		}

		private function applyLoadedFilterProps(dst:Object):void
		{
			if (!dst) return;
			if (m_textureMasks && m_textureMasks.length > 0)
			{
				if (!dst.paletteSwap) dst.paletteSwap = { "colors": [], "replacements": [] };
				dst.paletteSwap.textureMasks = TextureMaskRuntime.cloneMasks(m_textureMasks);
				if (dst.paletteSwapPA)
				{
					dst.paletteSwapPA.textureMasks = TextureMaskRuntime.cloneMasks(m_textureMasks);
				};
			};
			if (m_loadedFilterProps)
			{
				for (var k:String in m_loadedFilterProps)
				{
					dst[k] = m_loadedFilterProps[k];
				};
			};
			var outFx:Array = [];
			if (m_groups && m_states)
			{
				for (var gi:int = 0; gi < m_groups.length && gi < m_states.length; gi++)
				{
					var gObj:Object = m_groups[gi];
					if (!gObj || gObj.isFxGroup != true) continue;
					var fSt:Object = m_states[gi];
					if (!fSt || int(fSt.editOrder) <= 0 || int(fSt.a) <= 0) continue;
					var rgb:uint = ((int(fSt.r) & 0xFF) << 16) | ((int(fSt.g) & 0xFF) << 8) | (int(fSt.b) & 0xFF);
					if (rgb == 0) rgb = 0x010101;
					var links:Array = (gObj.fxLinkages is Array) ? (gObj.fxLinkages as Array).concat() : [];
					outFx.push({
						id: gObj.fxId ? String(gObj.fxId) : String(gObj.id),
						name: String(gObj.name || "Attack FX"),
						linkages: links,
						catchAll: (gObj.fxCatchAll == true),
						color: rgb,
						hue: 0,
						saturation: 0,
						brightness: 0,
						contrast: 0,
						strength: Math.max(0.05, Math.min(1.0, int(fSt.a) / 100.0))
					});
				};
			};
			if (outFx.length > 0)
			{
				dst.fxGroups = outFx;
			}
			else
			{
				delete dst.fxGroups;
			};
		}

		private function createModalBackdrop():Sprite
		{
			var pop:Sprite = new Sprite();
			var bg:Sprite = new Sprite();
			bg.graphics.beginFill(0x000000, 0.62);
			bg.graphics.drawRect(0, 0, m_w, m_h);
			bg.graphics.endFill();
			bg.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { closeAllPopups(); });
			pop.addChild(bg);
			return pop;
		}

		private function createModalPanel(pw:Number, ph:Number):Sprite
		{
			var box:Sprite = new Sprite();
			box.x = Math.round((m_w - pw) * 0.5);
			box.y = Math.round((m_h - ph) * 0.5);
			box.graphics.beginFill(m_theme.barBot, 0.97);
			box.graphics.lineStyle(2, 0x000000, 1);
			box.graphics.drawRoundRect(0, 0, pw, ph, 7, 7);
			box.graphics.endFill();
			box.graphics.lineStyle(1.5, m_theme.accent, 0.9);
			box.graphics.drawRoundRect(1.5, 1.5, pw - 3, ph - 3, 6, 6);
			return box;
		}

		private function closeAllPopups():void
		{
			var i:int = m_popupLayer.numChildren - 1;
			while (i >= 0)
			{
				var ch:DisplayObject = m_popupLayer.getChildAt(i);
				if (ch != m_eyedropperBanner && ch != m_magSprite && ch != m_magPixelMarker)
				{
					m_popupLayer.removeChildAt(i);
				};
				i--;
			};
			m_colorWheelPopup = null;
			m_wheelHexInput = null;
			m_profilePopup = null;
			m_sharePopup = null;
			m_newGroupPopup = null;
			m_imageMaskPopup = null;
			m_wheelBorderTarget = null;
			m_wheelDragMode = "";
		}

		private function makeOutlineFilter():GlowFilter
		{
			return new GlowFilter(0x000000, 1.0, 2.4, 2.4, 8, 1);
		}

		private function makeText(str:String, size:int, color:uint, bold:Boolean, outline:Boolean = false):TextField
		{
			var tf:TextField = new TextField();
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.defaultTextFormat = new TextFormat("_sans", size, color, bold);
			if (outline || color == 0xFFFFFF) tf.filters = [makeOutlineFilter()];
			tf.text = str;
			return tf;
		}

		private function makeButton(label:String, w:Number, h:Number, bg:uint, fg:uint, border:uint, onClick:Function):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.useHandCursor = true;
			drawBtnBg(btn, w, h, bg, border, false);
			var tf:TextField = makeText(label, 9, fg, true, true);
			tf.name = "lbl";
			tf.x = Math.round((w - tf.width) * 0.5);
			tf.y = Math.round((h - tf.height) * 0.5);
			btn.addChild(tf);

			btn.addEventListener(MouseEvent.ROLL_OVER, function(e:MouseEvent):void
			{
				drawBtnBg(btn, w, h, m_theme.boxHover, 0xFFFFFF, true);
			});
			btn.addEventListener(MouseEvent.ROLL_OUT, function(e:MouseEvent):void
			{
				drawBtnBg(btn, w, h, bg, border, false);
			});
			if (onClick != null) btn.addEventListener(MouseEvent.CLICK, onClick);
			return btn;
		}

		private function drawBtnBg(btn:Sprite, w:Number, h:Number, fill:uint, border:uint, hot:Boolean):void
		{
			btn.graphics.clear();
			btn.graphics.beginFill(fill, 0.96);
			btn.graphics.lineStyle(1.5, 0x000000, 1);
			btn.graphics.drawRoundRect(0, 0, w, h, 4, 4);
			btn.graphics.endFill();
			btn.graphics.lineStyle(1, border, hot ? 1 : 0.75);
			btn.graphics.drawRoundRect(1, 1, w - 2, h - 2, 3, 3);
		}

		private function capitalize(s:String):String
		{
			if (!s || s.length == 0) return "";
			return s.charAt(0).toUpperCase() + s.slice(1);
		}
	}
}
