package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.net.FileFilter;
	import flash.system.System;
	import flash.text.TextField;
	import flash.text.TextFieldType;
	import flash.text.TextFormat;
	import flash.utils.getDefinitionByName;

	/**
	 * Custom-Colors-styled full-screen 2D & 3D Stage Builder Studio UI (640x360).
	 * Supports: Select/Move/Copy/Delete, Box/Poly/Circle/Plat/Ledge L/R/Spawn/Beacon,
	 *           Object Properties (Fallthrough, Moving Platform), Stage Size & Bounds Editor,
	 *           My Jukebox BGM picker, Stage Select BG picker, and Live 3D Orbit Preview.
	 */
	public class StageBuilderUi extends Sprite
	{
		private static const COL_BG:uint = 0x0A0E18;
		private static const COL_CARD:uint = 0x121929;
		private static const COL_CARD_HI:uint = 0x192338;
		private static const COL_BORDER:uint = 0x293B5E;
		private static const COL_ACCENT:uint = 0x3B82F6;
		private static const COL_ACCENT_HI:uint = 0x60A5FA;
		private static const COL_GREEN:uint = 0x16A34A;
		private static const COL_RED:uint = 0xB91C1C;
		private static const COL_TEXT:uint = 0xF1F5F9;
		private static const COL_MUTED:uint = 0x94A3B8;

		private static const TOOLS:Array = ["Select", "Box", "Poly", "Circle", "Plat", "Ledge L", "Ledge R", "Spawn", "Beacon", "Target"];
		private static const LAYERS:Array = ["bg", "play", "fg"];
		private static const LAYER_LABELS:Array = ["BG", "Play", "FG"];
		private static const MATS:Array = ["squiggle", "grass", "wood", "stone", "metal", "ice", "lava", "glass"];
		private static const MAT_LABELS:Array = ["Squig", "Grass", "Wood", "Stone", "Metal", "Ice", "Lava", "Glass"];
		private static const SWATCHES:Array = [0x0D1CE0, 0xD91E36, 0x16A34A, 0xEAB308, 0x7C3AED, 0x06B6D4, 0xF1F5F9, 0x27272A];
		private static const BG_SWATCHES:Array = [0x55A8DC, 0x0F172A, 0xF97316, 0x5EEAD4, 0x334155, 0x050509, 0xC4B5FD, 0xFEF3C7];
		private static const HUE_NAMES:Array = ["Off", "Stage", "BG", "Both"];
		private static const FX_NAMES:Array = ["Shadow", "Glass", "Both", "Off"];
		private static const MOVE_MODES:Array = ["off", "horiz", "vert", "circle"];
		private static const MOVE_LABELS:Array = ["Static", "Horiz", "Vert", "Circle"];
		private static const SIZE_NAMES:Array = ["Small", "Normal", "Large", "Small Town", "Big City", "Metropolis"];
		private static const BOUND_KEYS:Array = ["camBounds", "deathBounds", "smashBallBounds", "itemBounds"];
		private static const BOUND_LABELS:Array = ["Camera", "Death", "SmashBall", "Items"];

		private static const CANV_X:Number = 76;
		private static const CANV_Y:Number = 36;
		private static const CANV_W:Number = 408;
		private static const CANV_H:Number = 294;

		private var m_onClose:Function;
		private var m_onTest:Function;
		private var m_onPickBgm:Function;
		private var m_onPickStageBg:Function;
		private var m_onSaved:Function;

		// Project state
		private var m_doc:Object;
		private var m_tool:int = 0; // 0=Select
		private var m_layerIdx:int = 1;
		private var m_matIdx:int = 0;
		private var m_colorIdx:int = 0;
		private var m_outlineOn:Boolean = true;
		private var m_customTexFile:String = "";
		private var m_preview3D:Boolean = false;
		private var m_stagesOpen:Boolean = false;
		private var m_presetsOpen:Boolean = false;
		private var m_codeOpen:Boolean = false;
		private var m_rightTab:int = 0; // 0=Style, 1=Props, 2=Bounds
		private var m_showBounds:Boolean = true;
		private var m_activeBoundIdx:int = 0;

		// Selection state
		private var m_selKind:String = ""; // "shape" | "ledge" | "spawn" | "beacon"
		private var m_selIdx:int = -1;
		private var m_moveDrag:Boolean = false;
		private var m_moveLastSx:Number = 0;
		private var m_moveLastSy:Number = 0;

		// Drawing interaction
		private var m_dragging:Boolean = false;
		private var m_dragX0:Number = 0;
		private var m_dragY0:Number = 0;
		private var m_dragX1:Number = 0;
		private var m_dragY1:Number = 0;
		private var m_polyPts:Array = [];

		// Live 3D preview via Mesh3DRenderer
		private var m_m3dCls:* = null;
		private var m_m3dHandle:int = -1;
		private var m_m3dBmd:BitmapData = null;
		private var m_m3dBmp:Bitmap = null;
		private var m_orbYaw:Number = -16;
		private var m_orbPitch:Number = 12;
		private var m_orbDrag:Boolean = false;
		private var m_orbLastX:Number = 0;
		private var m_orbLastY:Number = 0;
		private var m_animTime:Number = 0;

		// UI refs
		private var m_nameInput:TextField;
		private var m_canvas:Sprite;
		private var m_badgeLayer:Sprite;
		private var m_statusTf:TextField;
		private var m_modeBtnTf:TextField;
		private var m_prevBtnTf:TextField;
		private var m_toolBtns:Array = [];
		private var m_tabBtns:Array = [];
		private var m_tabStyleBox:Sprite;
		private var m_tabPropsBox:Sprite;
		private var m_tabBoundsBox:Sprite;
		private var m_layerBtns:Array = [];
		private var m_matBtns:Array = [];
		private var m_swatchBtns:Array = [];
		private var m_bgSwatchBtns:Array = [];
		private var m_outlineBtnTf:TextField;
		private var m_hueBtnTf:TextField;
		private var m_fxBtnTf:TextField;
		private var m_bgmBtnTf:TextField;
		private var m_stockBgBtnTf:TextField;
		private var m_closePolyBtn:Sprite;
		private var m_2dUploadsBox:Sprite;
		private var m_stagesDrawer:Sprite;
		private var m_presetsDrawer:Sprite;
		private var m_codeModal:Sprite;
		private var m_codeInput:TextField;
		private var m_worldInfoTf:TextField;

		// Props tab refs
		private var m_propTitleTf:TextField;
		private var m_propKindTf:TextField;
		private var m_propLayerTf:TextField;
		private var m_propMatTf:TextField;
		private var m_propOutTf:TextField;
		private var m_propMoveTf:TextField;
		private var m_propAmpTf:TextField;
		private var m_propSpdTf:TextField;

		// Bounds tab refs
		private var m_sizeBtnTf:TextField;
		private var m_boundSelTf:TextField;
		private var m_boundInfoTf:TextField;
		private var m_showBoundsTf:TextField;
		private var m_beaconCntTf:TextField;
		private var m_targetModeTf:TextField;

		public function StageBuilderUi(onClose:Function, onTest:Function, onPickBgm:Function = null, onPickStageBg:Function = null, onSaved:Function = null)
		{
			super();
			m_onClose = onClose;
			m_onTest = onTest;
			m_onPickBgm = onPickBgm;
			m_onPickStageBg = onPickStageBg;
			m_onSaved = onSaved;
			try { m_m3dCls = getDefinitionByName("com.masterwex.ane.mesh3d.Mesh3DRenderer"); }
			catch (e:*) { m_m3dCls = null; }

			resetNewProject();
			buildChrome();
			refreshAll();
			addEventListener(Event.ENTER_FRAME, onFrame);
		}

		public function dispose() : void
		{
			removeEventListener(Event.ENTER_FRAME, onFrame);
			destroyPreview3D();
		}

		public function setPickedBgm(trackId:String) : void
		{
			if (!trackId) return;
			m_doc.bgm = trackId;
			setStatus("Picked BGM from My Jukebox: " + trackId);
			refreshAll();
		}

		public function setPickedStageBg(stageId:String) : void
		{
			m_doc.stockBg = (stageId && stageId.length > 0) ? stageId : "None";
			if (m_doc.stockBg != "None") { m_doc.bgImg = ""; m_doc.bgVideoFile = ""; }
			setStatus("Picked Stage BG: " + m_doc.stockBg);
			refreshAll();
		}

		public function getCurrentDoc() : Object
		{
			m_doc.name = m_nameInput ? (m_nameInput.text || "Custom Stage") : String(m_doc.name || "Custom Stage");
			m_doc.id = StageBuilderExporter.sanitizeId(m_doc.name);
			return m_doc;
		}

		public function loadStageById(stageId:String) : void
		{
			if (!stageId) return;
			var list:Array = StageBuilderExporter.listSavedStages();
			for (var i:int = 0; i < list.length; i++)
			{
				if (String(list[i].id) == stageId && list[i].doc)
				{
					m_doc = ensureDocDefaults(list[i].doc);
					m_nameInput.text = String(m_doc.name || m_doc.id || "Custom Stage");
					clearSelection();
					if (m_preview3D) uploadPreviewScene();
					refreshAll();
					setStatus("Editing " + m_doc.name);
					return;
				}
			}
		}

		private function ensureDocDefaults(d:Object) : Object
		{
			if (d.size === undefined || isNaN(Number(d.size))) d.size = 1;
			if (!d.camBounds) d.camBounds = { x: -450, y: -290, w: 900, h: 510 };
			if (!d.deathBounds) d.deathBounds = { x: -660, y: -520, w: 1320, h: 920 };
			if (!d.smashBallBounds) d.smashBallBounds = { x: -260, y: -150, w: 520, h: 190 };
			if (!d.itemBounds) d.itemBounds = { x: -210, y: -140, w: 420, h: 18 };
			if (!(d.beacons is Array)) d.beacons = [{ x: -160, y: 40 }, { x: 0, y: 40 }, { x: 160, y: 40 }];
			if (!(d.shapes is Array)) d.shapes = [];
			if (!(d.ledges is Array)) d.ledges = [];
			if (!(d.spawns is Array)) d.spawns = [];
			if (!(d.targets is Array)) d.targets = [];
			if (d.targetTest === undefined) d.targetTest = (d.targets.length > 0);
			return d;
		}

		private function resetNewProject() : void
		{
			m_doc = ensureDocDefaults({
				id: "Custom_Stage",
				name: "My 3D Stage",
				mode: "3d",
				size: 1,
				bgColor: 0x55A8DC,
				stockBg: "None",
				bgImg: "",
				bgVideoFile: "",
				mgImg: "",
				terrainImg: "",
				fgImg: "",
				bgm: "bgm_battlefield",
				hueMode: 0,
				fxMode: 0,
				shapes: [
					makeRectShape(-232, 62, 232, 146, "play", "solid", "squiggle", 0x0D1CE0, true, ""),
					makeRectShape(-186, -14, -68, 2, "play", "plat", "squiggle", 0x0D1CE0, true, ""),
					makeRectShape(68, -14, 186, 2, "play", "plat", "squiggle", 0x0D1CE0, true, ""),
					makeRectShape(-58, -104, 58, -88, "play", "plat", "squiggle", 0x0D1CE0, true, "")
				],
				ledges: [
					{ x: -232, y: 62, right: false },
					{ x: 232, y: 62, right: true }
				],
				spawns: [
					{ x: -120, y: 58 },
					{ x: 120, y: 58 },
					{ x: -48, y: 58 },
					{ x: 48, y: 58 }
				]
			});
			m_polyPts = [];
			clearSelection();
		}

		private function makeRectShape(x0:Number, y0:Number, x1:Number, y1:Number, layer:String, kind:String, mat:String, col:uint, outline:Boolean, texFile:String) : Object
		{
			return {
				layer: layer, kind: kind, mat: mat, color: col, outline: outline, texFile: texFile || "",
				moveMode: "off", moveAmp: 90, moveSpeed: 0.9,
				pts: [{ x: x0, y: y0 }, { x: x1, y: y0 }, { x: x1, y: y1 }, { x: x0, y: y1 }]
			};
		}

		private function clearSelection() : void
		{
			m_selKind = "";
			m_selIdx = -1;
		}

		// =========================================================================
		// Custom-Colors-Style Studio Chrome
		// =========================================================================
		private function buildChrome() : void
		{
			graphics.beginFill(COL_BG, 0.98);
			graphics.drawRect(0, 0, 640, 360);
			graphics.endFill();

			// Top Header Bar
			graphics.beginFill(COL_CARD, 1);
			graphics.drawRect(0, 0, 640, 32);
			graphics.endFill();
			graphics.lineStyle(1, COL_BORDER, 1);
			graphics.moveTo(0, 32); graphics.lineTo(640, 32);

			addChild(makePill("< Back", 4, 5, 44, 22, COL_CARD_HI, function():void { if (m_onClose != null) m_onClose(); }));
			var titleTf:TextField = makeTf("STAGE BUILDER", 10, COL_ACCENT_HI, 86, 18, true);
			titleTf.x = 52; titleTf.y = 8; addChild(titleTf);

			var nameBg:Sprite = new Sprite();
			nameBg.x = 138; nameBg.y = 5;
			nameBg.graphics.beginFill(0x090D16, 1);
			nameBg.graphics.lineStyle(1, COL_BORDER, 1);
			nameBg.graphics.drawRoundRect(0, 0, 114, 22, 5, 5);
			nameBg.graphics.endFill();
			addChild(nameBg);

			m_nameInput = new TextField();
			m_nameInput.type = TextFieldType.INPUT;
			m_nameInput.defaultTextFormat = new TextFormat("_sans", 10, COL_TEXT, true);
			m_nameInput.x = 142; m_nameInput.y = 8; m_nameInput.width = 106; m_nameInput.height = 17;
			m_nameInput.maxChars = 28;
			m_nameInput.text = String(m_doc.name);
			addChild(m_nameInput);

			var modeBtn:Sprite = makePill("Mode: 3D", 256, 5, 56, 22, COL_ACCENT, onToggleMode);
			m_modeBtnTf = modeBtn.getChildAt(0) as TextField;
			addChild(modeBtn);

			var prevBtn:Sprite = makePill("3D View", 315, 5, 52, 22, COL_CARD_HI, onTogglePreview3D);
			m_prevBtnTf = prevBtn.getChildAt(0) as TextField;
			addChild(prevBtn);

			addChild(makePill("Presets", 370, 5, 52, 22, 0x6D28D9, onTogglePresetsDrawer));
			addChild(makePill("Stages", 425, 5, 48, 22, COL_CARD_HI, onToggleStagesDrawer));
			addChild(makePill("Save", 476, 5, 56, 22, COL_GREEN, onSaveClicked));
			addChild(makePill("Test >", 535, 5, 99, 22, 0x2563EB, onTestClicked));

			// Left Tool Rail Card
			drawCard(6, 36, 66, 294);
			for (var ti:int = 0; ti < TOOLS.length; ti++)
			{
				var tb:Sprite = makeIndexedBtn(TOOLS[ti], 10, 40 + ti * 20, 58, 18, ti, onToolPick);
				addChild(tb);
				m_toolBtns.push(tb);
			}
			m_closePolyBtn = makePill("Close Poly", 10, 242, 58, 18, COL_GREEN, onClosePoly);
			m_closePolyBtn.visible = false;
			addChild(m_closePolyBtn);

			addChild(makePill("Copy", 10, 263, 58, 18, 0x0F766E, onCopySelected));
			addChild(makePill("Delete", 10, 284, 58, 18, COL_RED, onDeleteSelected));
			addChild(makePill("Undo", 10, 305, 28, 18, COL_CARD_HI, onUndo));
			addChild(makePill("Clr", 40, 305, 28, 18, COL_CARD_HI, onClear));

			// Center Blueprint / 3D Canvas + Text Badge overlay (L / R / P1-P4 / B)
			m_canvas = new Sprite();
			m_canvas.x = CANV_X; m_canvas.y = CANV_Y;
			m_canvas.addEventListener(MouseEvent.MOUSE_DOWN, onCanvasDown);
			m_canvas.addEventListener(MouseEvent.MOUSE_MOVE, onCanvasMove);
			m_canvas.addEventListener(MouseEvent.MOUSE_UP, onCanvasUp);
			addChild(m_canvas);

			m_badgeLayer = new Sprite();
			m_badgeLayer.x = CANV_X; m_badgeLayer.y = CANV_Y;
			m_badgeLayer.mouseEnabled = false;
			m_badgeLayer.mouseChildren = false;
			addChild(m_badgeLayer);

			m_worldInfoTf = makeTf("", 8, 0x93C5FD, 280, 15, true);
			m_worldInfoTf.x = CANV_X + 6; m_worldInfoTf.y = CANV_Y + 4;
			addChild(m_worldInfoTf);

			// Right Inspector Panel with 3 Tabs: Style | Props | Bounds
			drawCard(488, 36, 146, 294);
			var tabNames:Array = ["Style", "Props", "Bounds"];
			for (var tabI:int = 0; tabI < 3; tabI++)
			{
				var tabB:Sprite = makeIndexedBtn(tabNames[tabI], 493 + tabI * 46, 40, 44, 19, tabI, onRightTabPick);
				addChild(tabB);
				m_tabBtns.push(tabB);
			}

			buildStyleTab();
			buildPropsTab();
			buildBoundsTab();

			// Bottom Status Bar
			graphics.beginFill(COL_CARD, 1);
			graphics.drawRect(0, 334, 640, 26);
			graphics.endFill();
			graphics.lineStyle(1, COL_BORDER, 1);
			graphics.moveTo(0, 334); graphics.lineTo(640, 334);

			m_statusTf = makeTf("Select & drag objects | Presets & Share Codes | Target tool -> Target Test mode!", 9, COL_MUTED, 452, 18, false);
			m_statusTf.x = 8; m_statusTf.y = 339;
			addChild(m_statusTf);

			addChild(makePill("Copy Code", 468, 338, 78, 19, 0x0369A1, onCopyShareCode));
			addChild(makePill("Paste Code", 552, 338, 82, 19, 0x7C3AED, onOpenPasteModal));

			m_stagesDrawer = new Sprite();
			m_stagesDrawer.x = 120; m_stagesDrawer.y = 44;
			m_stagesDrawer.visible = false;
			addChild(m_stagesDrawer);

			m_presetsDrawer = new Sprite();
			m_presetsDrawer.x = 80; m_presetsDrawer.y = 40;
			m_presetsDrawer.visible = false;
			addChild(m_presetsDrawer);

			m_codeModal = new Sprite();
			m_codeModal.x = 90; m_codeModal.y = 66;
			m_codeModal.visible = false;
			addChild(m_codeModal);
		}

		private function buildStyleTab() : void
		{
			m_tabStyleBox = new Sprite();
			m_tabStyleBox.x = 494; m_tabStyleBox.y = 63;
			addChild(m_tabStyleBox);

			var lHdr:TextField = makeTf("LAYER", 8, COL_MUTED, 134, 13, true);
			m_tabStyleBox.addChild(lHdr);
			for (var li:int = 0; li < 3; li++)
			{
				var lb:Sprite = makeIndexedBtn(LAYER_LABELS[li], li * 45, 13, 42, 18, li, onLayerPick);
				m_tabStyleBox.addChild(lb); m_layerBtns.push(lb);
			}

			var mHdr:TextField = makeTf("MATERIAL / TEXTURE", 8, COL_MUTED, 134, 13, true);
			mHdr.y = 35; m_tabStyleBox.addChild(mHdr);
			for (var mi:int = 0; mi < MATS.length; mi++)
			{
				var mb:Sprite = makeIndexedBtn(MAT_LABELS[mi], (mi % 4) * 34, 48 + int(mi / 4) * 19, 32, 17, mi, onMatPick);
				m_tabStyleBox.addChild(mb); m_matBtns.push(mb);
			}
			m_tabStyleBox.addChild(makePill("+ Upload Tex", 0, 88, 74, 17, COL_CARD_HI, onUploadTexture));
			var outBtn:Sprite = makePill("Outline: On", 76, 88, 58, 17, COL_CARD_HI, onToggleOutline);
			m_outlineBtnTf = outBtn.getChildAt(0) as TextField;
			m_tabStyleBox.addChild(outBtn);

			var cHdr:TextField = makeTf("SHAPE COLOR", 8, COL_MUTED, 134, 13, true);
			cHdr.y = 109; m_tabStyleBox.addChild(cHdr);
			for (var ci:int = 0; ci < SWATCHES.length; ci++)
			{
				var sw:Sprite = makeSwatch(SWATCHES[ci], ci * 16.8, 122, 14, ci, onColorPick);
				m_tabStyleBox.addChild(sw); m_swatchBtns.push(sw);
			}

			var bHdr:TextField = makeTf("BACKGROUND & FX", 8, COL_MUTED, 134, 13, true);
			bHdr.y = 140; m_tabStyleBox.addChild(bHdr);
			for (var bi:int = 0; bi < BG_SWATCHES.length; bi++)
			{
				var bsw:Sprite = makeSwatch(BG_SWATCHES[bi], bi * 16.8, 153, 14, bi, onBgColorPick);
				m_tabStyleBox.addChild(bsw); m_bgSwatchBtns.push(bsw);
			}
			m_tabStyleBox.addChild(makePill("+ BG Img/Vid", 0, 171, 68, 17, COL_CARD_HI, onUploadBg));
			var sbgBtn:Sprite = makePill("BG: None", 70, 171, 64, 17, COL_CARD_HI, onCycleStockBg);
			m_stockBgBtnTf = sbgBtn.getChildAt(0) as TextField;
			m_tabStyleBox.addChild(sbgBtn);

			var fxBtn:Sprite = makePill("FX: Shadow", 0, 192, 66, 17, COL_CARD_HI, onCycleFx);
			m_fxBtnTf = fxBtn.getChildAt(0) as TextField;
			m_tabStyleBox.addChild(fxBtn);

			var hueBtn:Sprite = makePill("Hue: Off", 68, 192, 66, 17, COL_CARD_HI, onCycleHue);
			m_hueBtnTf = hueBtn.getChildAt(0) as TextField;
			m_tabStyleBox.addChild(hueBtn);

			var bgmBtn:Sprite = makePill("BGM: Battlefield", 0, 213, 134, 18, COL_CARD_HI, onCycleBgm);
			m_bgmBtnTf = bgmBtn.getChildAt(0) as TextField;
			m_tabStyleBox.addChild(bgmBtn);

			m_2dUploadsBox = new Sprite();
			m_2dUploadsBox.y = 236;
			m_2dUploadsBox.addChild(makePill("+Terrain", 0, 0, 44, 17, COL_CARD_HI, function():void { upload2dLayer("terrainImg", "terrain"); }));
			m_2dUploadsBox.addChild(makePill("+Mid", 46, 0, 42, 17, COL_CARD_HI, function():void { upload2dLayer("mgImg", "mg"); }));
			m_2dUploadsBox.addChild(makePill("+FG", 90, 0, 44, 17, COL_CARD_HI, function():void { upload2dLayer("fgImg", "fg"); }));
			m_tabStyleBox.addChild(m_2dUploadsBox);
		}

		private function buildPropsTab() : void
		{
			m_tabPropsBox = new Sprite();
			m_tabPropsBox.x = 494; m_tabPropsBox.y = 63;
			m_tabPropsBox.visible = false;
			addChild(m_tabPropsBox);

			m_propTitleTf = makeTf("No object selected", 10, COL_ACCENT_HI, 134, 18, true);
			m_tabPropsBox.addChild(m_propTitleTf);

			var b1:Sprite = makePill("Type: Solid", 0, 22, 134, 20, COL_CARD_HI, onPropToggleKind);
			m_propKindTf = b1.getChildAt(0) as TextField; m_tabPropsBox.addChild(b1);

			var b2:Sprite = makePill("Layer: Play", 0, 46, 134, 20, COL_CARD_HI, onPropCycleLayer);
			m_propLayerTf = b2.getChildAt(0) as TextField; m_tabPropsBox.addChild(b2);

			var b3:Sprite = makePill("Mat: Squig", 0, 70, 66, 20, COL_CARD_HI, onPropCycleMat);
			m_propMatTf = b3.getChildAt(0) as TextField; m_tabPropsBox.addChild(b3);

			var b4:Sprite = makePill("Outline: On", 68, 70, 66, 20, COL_CARD_HI, onPropToggleOutline);
			m_propOutTf = b4.getChildAt(0) as TextField; m_tabPropsBox.addChild(b4);

			var mHdr:TextField = makeTf("MOVING PLATFORM", 8, COL_MUTED, 134, 13, true);
			mHdr.y = 98; m_tabPropsBox.addChild(mHdr);

			var b5:Sprite = makePill("Move: Static", 0, 112, 134, 20, COL_CARD_HI, onPropCycleMove);
			m_propMoveTf = b5.getChildAt(0) as TextField; m_tabPropsBox.addChild(b5);

			m_propAmpTf = makeTf("Dist: 90 px", 9, COL_TEXT, 74, 18, true);
			m_propAmpTf.x = 2; m_propAmpTf.y = 138; m_tabPropsBox.addChild(m_propAmpTf);
			m_tabPropsBox.addChild(makePill("-", 80, 136, 25, 18, COL_CARD_HI, function():void { adjustPropAmp(-20); }));
			m_tabPropsBox.addChild(makePill("+", 108, 136, 25, 18, COL_CARD_HI, function():void { adjustPropAmp(20); }));

			m_propSpdTf = makeTf("Speed: 0.9", 9, COL_TEXT, 74, 18, true);
			m_propSpdTf.x = 2; m_propSpdTf.y = 160; m_tabPropsBox.addChild(m_propSpdTf);
			m_tabPropsBox.addChild(makePill("-", 80, 158, 25, 18, COL_CARD_HI, function():void { adjustPropSpd(-0.2); }));
			m_tabPropsBox.addChild(makePill("+", 108, 158, 25, 18, COL_CARD_HI, function():void { adjustPropSpd(0.2); }));

			m_tabPropsBox.addChild(makePill("Copy Selected", 0, 192, 134, 22, 0x0F766E, onCopySelected));
			m_tabPropsBox.addChild(makePill("Delete Selected", 0, 218, 134, 22, COL_RED, onDeleteSelected));
		}

		private function buildBoundsTab() : void
		{
			m_tabBoundsBox = new Sprite();
			m_tabBoundsBox.x = 494; m_tabBoundsBox.y = 63;
			m_tabBoundsBox.visible = false;
			addChild(m_tabBoundsBox);

			var sHdr:TextField = makeTf("STAGE SIZE PRESET", 8, COL_MUTED, 134, 13, true);
			m_tabBoundsBox.addChild(sHdr);
			var szBtn:Sprite = makePill("Size: Normal", 0, 14, 134, 20, COL_ACCENT, onCycleStageSize);
			m_sizeBtnTf = szBtn.getChildAt(0) as TextField; m_tabBoundsBox.addChild(szBtn);

			var zHdr:TextField = makeTf("EDIT BOUND ZONE", 8, COL_MUTED, 134, 13, true);
			zHdr.y = 40; m_tabBoundsBox.addChild(zHdr);
			var zbBtn:Sprite = makePill("Zone: Camera", 0, 54, 134, 20, COL_CARD_HI, onCycleBoundZone);
			m_boundSelTf = zbBtn.getChildAt(0) as TextField; m_tabBoundsBox.addChild(zbBtn);

			m_boundInfoTf = makeTf("", 8, COL_TEXT, 134, 26, false);
			m_boundInfoTf.y = 78; m_tabBoundsBox.addChild(m_boundInfoTf);

			m_tabBoundsBox.addChild(makePill("W -", 0, 106, 65, 18, COL_CARD_HI, function():void { adjustActiveBound(-40, 0, 0); }));
			m_tabBoundsBox.addChild(makePill("W +", 69, 106, 65, 18, COL_CARD_HI, function():void { adjustActiveBound(40, 0, 0); }));
			m_tabBoundsBox.addChild(makePill("H -", 0, 128, 65, 18, COL_CARD_HI, function():void { adjustActiveBound(0, -30, 0); }));
			m_tabBoundsBox.addChild(makePill("H +", 69, 128, 65, 18, COL_CARD_HI, function():void { adjustActiveBound(0, 30, 0); }));
			m_tabBoundsBox.addChild(makePill("Y Up", 0, 150, 65, 18, COL_CARD_HI, function():void { adjustActiveBound(0, 0, -20); }));
			m_tabBoundsBox.addChild(makePill("Y Dn", 69, 150, 65, 18, COL_CARD_HI, function():void { adjustActiveBound(0, 0, 20); }));

			var visB:Sprite = makePill("Show Bounds: On", 0, 174, 134, 18, COL_CARD_HI, onToggleShowBounds);
			m_showBoundsTf = visB.getChildAt(0) as TextField; m_tabBoundsBox.addChild(visB);

			var rHdr:TextField = makeTf("TARGET TEST & BEACONS", 8, COL_MUTED, 134, 13, true);
			rHdr.y = 196; m_tabBoundsBox.addChild(rHdr);
			var ttBtn:Sprite = makePill("Target Test: Off", 0, 210, 134, 18, COL_RED, onToggleTargetTestMode);
			m_targetModeTf = ttBtn.getChildAt(0) as TextField; m_tabBoundsBox.addChild(ttBtn);
			m_beaconCntTf = makeTf("Beacons: 3 | Targets: 0", 8, COL_TEXT, 134, 14, true);
			m_beaconCntTf.y = 231; m_tabBoundsBox.addChild(m_beaconCntTf);
			m_tabBoundsBox.addChild(makePill("Auto-Gen Beacons", 0, 246, 134, 18, COL_GREEN, onAutoGenBeacons));
		}

		// =========================================================================
		// Coordinate Mapping (Dynamic Zoom scales visually with Stage Size!)
		// =========================================================================
		private function viewWorldW() : Number
		{
			var cb:Object = m_doc ? m_doc.camBounds : null;
			var cw:Number = (cb && Number(cb.w) > 200) ? Number(cb.w) : 900;
			return Math.max(580, cw * 0.98);
		}
		private function viewWorldH() : Number
		{
			var cb:Object = m_doc ? m_doc.camBounds : null;
			var ch:Number = (cb && Number(cb.h) > 150) ? Number(cb.h) : 510;
			return Math.max(360, ch * 0.98);
		}
		private function c2sx(cx:Number) : Number { return Math.round(((cx - CANV_W * 0.5) * (viewWorldW() / CANV_W)) / 4) * 4; }
		private function c2sy(cy:Number) : Number { return Math.round(((cy - CANV_H * 0.56) * (viewWorldH() / CANV_H)) / 4) * 4; }
		private function s2cx(sx:Number) : Number { return CANV_W * 0.5 + sx * (CANV_W / viewWorldW()); }
		private function s2cy(sy:Number) : Number { return CANV_H * 0.56 + sy * (CANV_H / viewWorldH()); }

		private function pickObjectAt(sx:Number, sy:Number) : Boolean
		{
			var i:int;
			var hitTol:Number = Math.max(16, viewWorldW() * 0.025);
			var tgs:Array = m_doc.targets as Array;
			for (i = (tgs ? tgs.length - 1 : -1); i >= 0; i--)
			{
				if (Math.abs(tgs[i].x - sx) < hitTol + 6 && Math.abs(tgs[i].y - sy) < hitTol + 6) { m_selKind = "target"; m_selIdx = i; return true; }
			}
			var ls:Array = m_doc.ledges as Array;
			for (i = ls.length - 1; i >= 0; i--)
			{
				if (Math.abs(ls[i].x - sx) < hitTol && Math.abs(ls[i].y - sy) < hitTol) { m_selKind = "ledge"; m_selIdx = i; return true; }
			}
			var sps:Array = m_doc.spawns as Array;
			for (i = sps.length - 1; i >= 0; i--)
			{
				if (Math.abs(sps[i].x - sx) < hitTol && Math.abs(sps[i].y - sy) < hitTol) { m_selKind = "spawn"; m_selIdx = i; return true; }
			}
			var bcs:Array = m_doc.beacons as Array;
			for (i = bcs.length - 1; i >= 0; i--)
			{
				if (Math.abs(bcs[i].x - sx) < hitTol && Math.abs(bcs[i].y - sy) < hitTol) { m_selKind = "beacon"; m_selIdx = i; return true; }
			}
			var shs:Array = m_doc.shapes as Array;
			for (i = shs.length - 1; i >= 0; i--)
			{
				var pts:Array = shs[i].pts as Array;
				if (!pts || pts.length < 3) continue;
				var minX:Number = 1e9, maxX:Number = -1e9, minY:Number = 1e9, maxY:Number = -1e9;
				for (var j:int = 0; j < pts.length; j++)
				{
					if (pts[j].x < minX) minX = pts[j].x; if (pts[j].x > maxX) maxX = pts[j].x;
					if (pts[j].y < minY) minY = pts[j].y; if (pts[j].y > maxY) maxY = pts[j].y;
				}
				if (sx >= minX - 6 && sx <= maxX + 6 && sy >= minY - 6 && sy <= maxY + 6)
				{
					m_selKind = "shape"; m_selIdx = i; return true;
				}
			}
			clearSelection();
			return false;
		}

		private function onCanvasDown(e:MouseEvent) : void
		{
			if (m_preview3D)
			{
				m_orbDrag = true;
				m_orbLastX = m_canvas.mouseX; m_orbLastY = m_canvas.mouseY;
				return;
			}
			var sx:Number = c2sx(m_canvas.mouseX);
			var sy:Number = c2sy(m_canvas.mouseY);

			if (m_tool == 0) // Select & Move!
			{
				if (pickObjectAt(sx, sy))
				{
					m_moveDrag = true;
					m_moveLastSx = sx; m_moveLastSy = sy;
					if (m_selKind == "shape" || m_selKind == "target") m_rightTab = 1; // Auto-focus Props tab!
					setStatus("Selected " + m_selKind + " #" + (m_selIdx + 1) + " — drag to move, or edit in Props!");
				}
				else
				{
					setStatus("Clicked empty space (deselected)");
				}
				refreshAll();
			}
			else if (m_tool == 1 || m_tool == 3 || m_tool == 4) // Box, Circle, Plat
			{
				m_dragging = true;
				m_dragX0 = m_dragX1 = sx; m_dragY0 = m_dragY1 = sy;
			}
			else if (m_tool == 2) // Poly
			{
				if (m_polyPts.length >= 3)
				{
					var dx:Number = sx - Number(m_polyPts[0].x);
					var dy:Number = sy - Number(m_polyPts[0].y);
					if (dx * dx + dy * dy <= 144) { onClosePoly(); return; }
				}
				m_polyPts.push({ x: sx, y: sy });
				m_closePolyBtn.visible = m_polyPts.length >= 3;
				setStatus("Poly: " + m_polyPts.length + " pts (click green start dot or 'Close Poly')");
				redrawCanvas();
			}
			else if (m_tool == 5 || m_tool == 6) // Ledge L / R
			{
				(m_doc.ledges as Array).push({ x: sx, y: sy, right: (m_tool == 6) });
				m_selKind = "ledge"; m_selIdx = (m_doc.ledges as Array).length - 1;
				setStatus("Placed Ledge " + (m_tool == 6 ? "R" : "L") + " at (" + sx + ", " + sy + ")");
				refreshAll();
			}
			else if (m_tool == 7) // Spawn
			{
				var sp:Array = m_doc.spawns as Array;
				if (sp.length >= 4) sp.shift();
				sp.push({ x: sx, y: sy });
				m_selKind = "spawn"; m_selIdx = sp.length - 1;
				setStatus("Placed Spawn P" + sp.length + " at (" + sx + ", " + sy + ")");
				refreshAll();
			}
			else if (m_tool == 8) // CPU Recovery Beacon
			{
				(m_doc.beacons as Array).push({ x: sx, y: sy });
				m_selKind = "beacon"; m_selIdx = (m_doc.beacons as Array).length - 1;
				setStatus("Placed CPU Recovery Beacon at (" + sx + ", " + sy + ")");
				refreshAll();
			}
			else if (m_tool == 9) // Break-the-Targets Bullseye!
			{
				if (!(m_doc.targets is Array)) m_doc.targets = [];
				m_doc.targetTest = true;
				(m_doc.targets as Array).push({ x: sx, y: sy, r: 18, moveMode: "off", moveAmp: 65, moveSpeed: 1.2 });
				m_selKind = "target"; m_selIdx = (m_doc.targets as Array).length - 1;
				setStatus("Placed Target #" + (m_selIdx + 1) + " (Target Test Mode ON — shows up in Target Test!)");
				refreshAll();
			}
		}

		private function onCanvasMove(e:MouseEvent) : void
		{
			if (m_preview3D)
			{
				if (m_orbDrag)
				{
					var dx:Number = m_canvas.mouseX - m_orbLastX;
					var dy:Number = m_canvas.mouseY - m_orbLastY;
					m_orbLastX = m_canvas.mouseX; m_orbLastY = m_canvas.mouseY;
					m_orbYaw = Math.max(-70, Math.min(70, m_orbYaw + dx * 0.45));
					m_orbPitch = Math.max(-35, Math.min(50, m_orbPitch + dy * 0.35));
				}
				return;
			}
			var sx:Number = c2sx(m_canvas.mouseX);
			var sy:Number = c2sy(m_canvas.mouseY);

			if (m_moveDrag && m_selIdx >= 0)
			{
				var mx:Number = sx - m_moveLastSx;
				var my:Number = sy - m_moveLastSy;
				if (mx != 0 || my != 0)
				{
					m_moveLastSx = sx; m_moveLastSy = sy;
					if (m_selKind == "shape" && m_selIdx < (m_doc.shapes as Array).length)
					{
						var pts:Array = m_doc.shapes[m_selIdx].pts as Array;
						for (var i:int = 0; i < pts.length; i++) { pts[i].x += mx; pts[i].y += my; }
					}
					else if (m_selKind == "ledge" && m_selIdx < (m_doc.ledges as Array).length)
					{
						m_doc.ledges[m_selIdx].x += mx; m_doc.ledges[m_selIdx].y += my;
					}
					else if (m_selKind == "spawn" && m_selIdx < (m_doc.spawns as Array).length)
					{
						m_doc.spawns[m_selIdx].x += mx; m_doc.spawns[m_selIdx].y += my;
					}
					else if (m_selKind == "beacon" && m_selIdx < (m_doc.beacons as Array).length)
					{
						m_doc.beacons[m_selIdx].x += mx; m_doc.beacons[m_selIdx].y += my;
					}
					else if (m_selKind == "target" && m_doc.targets && m_selIdx < (m_doc.targets as Array).length)
					{
						m_doc.targets[m_selIdx].x += mx; m_doc.targets[m_selIdx].y += my;
					}
					redrawCanvas();
				}
				return;
			}
			if (!m_dragging) return;
			m_dragX1 = sx; m_dragY1 = sy;
			redrawCanvas();
		}

		private function onCanvasUp(e:MouseEvent) : void
		{
			if (m_preview3D) { m_orbDrag = false; return; }
			if (m_moveDrag) { m_moveDrag = false; return; }
			if (!m_dragging) return;
			m_dragging = false;
			var x0:Number = Math.min(m_dragX0, m_dragX1);
			var x1:Number = Math.max(m_dragX0, m_dragX1);
			var y0:Number = Math.min(m_dragY0, m_dragY1);
			var y1:Number = Math.max(m_dragY0, m_dragY1);
			if (x1 - x0 < 12) return;

			var layer:String = LAYERS[m_layerIdx];
			var mat:String = MATS[m_matIdx];
			var col:uint = uint(SWATCHES[m_colorIdx]);

			if (m_tool == 1)
			{
				(m_doc.shapes as Array).push(makeRectShape(x0, y0, x1, Math.max(y0 + 16, y1), layer, "solid", mat, col, m_outlineOn, m_customTexFile));
			}
			else if (m_tool == 4)
			{
				(m_doc.shapes as Array).push(makeRectShape(x0, y0, x1, Math.max(y0 + 14, y1), layer, "plat", mat, col, m_outlineOn, m_customTexFile));
			}
			else if (m_tool == 3) // Circle
			{
				var cx:Number = (x0 + x1) * 0.5, cy:Number = (y0 + y1) * 0.5;
				var rx:Number = Math.max(12, (x1 - x0) * 0.5), ry:Number = Math.max(12, (y1 - y0) * 0.5);
				var cpts:Array = [];
				for (var a:int = 0; a < 16; a++)
				{
					var rad:Number = (a / 16.0) * Math.PI * 2;
					cpts.push({ x: Math.round(cx + Math.cos(rad) * rx), y: Math.round(cy + Math.sin(rad) * ry) });
				}
				(m_doc.shapes as Array).push({
					layer: layer, kind: "solid", mat: mat, color: col, outline: m_outlineOn, texFile: m_customTexFile,
					moveMode: "off", moveAmp: 90, moveSpeed: 0.9, pts: cpts
				});
			}
			m_selKind = "shape"; m_selIdx = (m_doc.shapes as Array).length - 1;
			refreshAll();
		}

		private function onClosePoly() : void
		{
			if (m_polyPts.length >= 3)
			{
				(m_doc.shapes as Array).push({
					layer: LAYERS[m_layerIdx], kind: "solid",
					mat: MATS[m_matIdx], color: uint(SWATCHES[m_colorIdx]),
					outline: m_outlineOn, texFile: m_customTexFile,
					moveMode: "off", moveAmp: 90, moveSpeed: 0.9,
					pts: m_polyPts.slice()
				});
				m_selKind = "shape"; m_selIdx = (m_doc.shapes as Array).length - 1;
			}
			m_polyPts = [];
			m_closePolyBtn.visible = false;
			refreshAll();
		}

		private function onCopySelected() : void
		{
			if (m_selKind == "shape" && m_selIdx >= 0 && m_selIdx < (m_doc.shapes as Array).length)
			{
				var src:Object = m_doc.shapes[m_selIdx];
				var copy:Object = JSON.parse(JSON.stringify(src));
				var pts:Array = copy.pts as Array;
				for (var i:int = 0; i < pts.length; i++) { pts[i].x += 20; pts[i].y -= 20; }
				(m_doc.shapes as Array).push(copy);
				m_selIdx = (m_doc.shapes as Array).length - 1;
				setStatus("Copied shape #" + (m_selIdx + 1) + "!");
				refreshAll();
			}
			else if (m_selKind == "ledge" && m_selIdx >= 0 && m_selIdx < (m_doc.ledges as Array).length)
			{
				var lg:Object = m_doc.ledges[m_selIdx];
				(m_doc.ledges as Array).push({ x: lg.x + 20, y: lg.y, right: lg.right });
				m_selIdx = (m_doc.ledges as Array).length - 1;
				setStatus("Copied ledge!");
				refreshAll();
			}
			else if (m_selKind == "target" && m_doc.targets && m_selIdx >= 0 && m_selIdx < (m_doc.targets as Array).length)
			{
				var tgC:Object = JSON.parse(JSON.stringify(m_doc.targets[m_selIdx]));
				tgC.x = Number(tgC.x) + 32; tgC.y = Number(tgC.y) - 24;
				(m_doc.targets as Array).push(tgC);
				m_selIdx = (m_doc.targets as Array).length - 1;
				setStatus("Copied target #" + (m_selIdx + 1) + "!");
				refreshAll();
			}
			else
			{
				setStatus("Select a shape or ledge first to Copy!");
			}
		}

		private function onDeleteSelected() : void
		{
			if (m_selIdx < 0) { setStatus("Select an object first to Delete!"); return; }
			if (m_selKind == "shape" && m_selIdx < (m_doc.shapes as Array).length) (m_doc.shapes as Array).splice(m_selIdx, 1);
			else if (m_selKind == "ledge" && m_selIdx < (m_doc.ledges as Array).length) (m_doc.ledges as Array).splice(m_selIdx, 1);
			else if (m_selKind == "spawn" && m_selIdx < (m_doc.spawns as Array).length) (m_doc.spawns as Array).splice(m_selIdx, 1);
			else if (m_selKind == "beacon" && m_selIdx < (m_doc.beacons as Array).length) (m_doc.beacons as Array).splice(m_selIdx, 1);
			else if (m_selKind == "target" && m_doc.targets && m_selIdx < (m_doc.targets as Array).length) (m_doc.targets as Array).splice(m_selIdx, 1);
			clearSelection();
			setStatus("Deleted selected object.");
			refreshAll();
		}

		// =========================================================================
		// Object Properties Tab Actions
		// =========================================================================
		private function selectedShape() : Object
		{
			if (m_selKind == "shape" && m_selIdx >= 0 && m_selIdx < (m_doc.shapes as Array).length) return m_doc.shapes[m_selIdx];
			return null;
		}
		private function onPropToggleKind() : void
		{
			var sh:Object = selectedShape(); if (!sh) return;
			sh.kind = (sh.kind == "plat") ? "solid" : "plat";
			refreshAll();
		}
		private function onPropCycleLayer() : void
		{
			var sh:Object = selectedShape(); if (!sh) return;
			var i:int = LAYERS.indexOf(String(sh.layer || "play"));
			sh.layer = LAYERS[(i + 1) % LAYERS.length];
			refreshAll();
		}
		private function onPropCycleMat() : void
		{
			var sh:Object = selectedShape(); if (!sh) return;
			var i:int = MATS.indexOf(String(sh.mat || "squiggle"));
			sh.mat = MATS[(i + 1) % MATS.length];
			refreshAll();
		}
		private function onPropToggleOutline() : void
		{
			var sh:Object = selectedShape(); if (!sh) return;
			sh.outline = (sh.outline === false);
			refreshAll();
		}
		private function selectedTarget() : Object
		{
			if (m_selKind == "target" && m_doc.targets && m_selIdx >= 0 && m_selIdx < (m_doc.targets as Array).length) return m_doc.targets[m_selIdx];
			return null;
		}
		private function onPropCycleMove() : void
		{
			var sh:Object = selectedShape() || selectedTarget(); if (!sh) return;
			var i:int = MOVE_MODES.indexOf(String(sh.moveMode || "off"));
			sh.moveMode = MOVE_MODES[(i + 1) % MOVE_MODES.length];
			if (!sh.moveAmp) sh.moveAmp = 75;
			if (!sh.moveSpeed) sh.moveSpeed = 1.0;
			refreshAll();
		}
		private function adjustPropAmp(delta:Number) : void
		{
			var sh:Object = selectedShape() || selectedTarget(); if (!sh) return;
			sh.moveAmp = Math.max(20, Math.min(340, Number(sh.moveAmp || 90) + delta));
			refreshAll();
		}
		private function adjustPropSpd(delta:Number) : void
		{
			var sh:Object = selectedShape() || selectedTarget(); if (!sh) return;
			sh.moveSpeed = Math.round(Math.max(0.2, Math.min(3.0, Number(sh.moveSpeed || 0.9) + delta)) * 10) / 10;
			refreshAll();
		}

		// =========================================================================
		// Stage Size & Bounds Tab Actions (6 Sizes incl. Small Town / Big City / Metropolis!)
		// =========================================================================
		private function onCycleStageSize() : void
		{
			m_doc.size = (int(m_doc.size) + 1) % SIZE_NAMES.length;
			var b:Object = StageBuilderPresets.sizeBounds(int(m_doc.size));
			m_doc.camBounds = b.camBounds;
			m_doc.deathBounds = b.deathBounds;
			m_doc.smashBallBounds = b.smashBallBounds;
			m_doc.itemBounds = b.itemBounds;
			setStatus("Stage Size -> " + b.name + " (" + b.camBounds.w + "x" + b.camBounds.h + ") — canvas zoomed to fit!");
			refreshAll();
		}

		private function onToggleTargetTestMode() : void
		{
			m_doc.targetTest = !Boolean(m_doc.targetTest);
			if (m_doc.targetTest && (!m_doc.targets || (m_doc.targets as Array).length == 0))
			{
				m_doc.targets = [
					{ x: -160, y: -40, r: 18, moveMode: "off", moveAmp: 60, moveSpeed: 1.0 },
					{ x: 0, y: -120, r: 18, moveMode: "horiz", moveAmp: 70, moveSpeed: 1.2 },
					{ x: 160, y: -40, r: 18, moveMode: "off", moveAmp: 60, moveSpeed: 1.0 }
				];
			}
			setStatus(m_doc.targetTest ? "Target Test ON — Save to show up in Single Player -> Target Test!" : "Target Test OFF (standard VS stage)");
			refreshAll();
		}

		private function onCycleBoundZone() : void
		{
			m_activeBoundIdx = (m_activeBoundIdx + 1) % BOUND_KEYS.length;
			refreshAll();
		}

		private function adjustActiveBound(dw:Number, dh:Number, dy:Number) : void
		{
			var r:Object = m_doc[BOUND_KEYS[m_activeBoundIdx]];
			if (!r) return;
			var nw:Number = Math.max(80, Number(r.w) + dw);
			var nh:Number = Math.max(16, Number(r.h) + dh);
			r.x = Number(r.x) - (nw - Number(r.w)) * 0.5;
			r.y = Number(r.y) - (nh - Number(r.h)) * 0.5 + dy;
			r.w = nw; r.h = nh;
			refreshAll();
		}

		private function onToggleShowBounds() : void
		{
			m_showBounds = !m_showBounds;
			refreshAll();
		}

		private function onAutoGenBeacons() : void
		{
			var bcs:Array = [];
			var shs:Array = m_doc.shapes as Array;
			for (var i:int = 0; i < shs.length; i++)
			{
				if (String(shs[i].layer || "play") != "play") continue;
				var pts:Array = shs[i].pts as Array;
				if (!pts || pts.length < 3) continue;
				var minX:Number = 1e9, maxX:Number = -1e9, minY:Number = 1e9;
				for (var j:int = 0; j < pts.length; j++)
				{
					if (pts[j].x < minX) minX = pts[j].x;
					if (pts[j].x > maxX) maxX = pts[j].x;
					if (pts[j].y < minY) minY = pts[j].y;
				}
				bcs.push({ x: Math.round((minX + maxX) * 0.5), y: Math.round(minY - 22) });
				if (maxX - minX > 220)
				{
					bcs.push({ x: Math.round(minX + 36), y: Math.round(minY - 22) });
					bcs.push({ x: Math.round(maxX - 36), y: Math.round(minY - 22) });
				}
			}
			m_doc.beacons = bcs;
			setStatus("Auto-generated " + bcs.length + " CPU recovery beacons!");
			refreshAll();
		}

		// =========================================================================
		// Live 3D Mesh3D Preview right inside the Editor Canvas!
		// =========================================================================
		private function onTogglePreview3D() : void
		{
			m_preview3D = !m_preview3D;
			m_badgeLayer.visible = !m_preview3D;
			if (m_preview3D)
			{
				initPreview3D();
				setStatus("3D Preview — Drag inside canvas to orbit your real 3D stage!");
			}
			else
			{
				destroyPreview3D();
				setStatus("2D Blueprint mode.");
			}
			refreshAll();
		}

		private function initPreview3D() : void
		{
			destroyPreview3D();
			if (!m_m3dCls || !("createBlankScene" in m_m3dCls)) return;
			try
			{
				m_m3dHandle = int(m_m3dCls.createBlankScene(640, 460));
				if (m_m3dHandle <= 0) return;
				m_m3dBmd = new BitmapData(640, 460, true, 0);
				m_m3dBmp = new Bitmap(m_m3dBmd, "auto", false);
				m_m3dBmp.width = CANV_W; m_m3dBmp.height = CANV_H;
				m_canvas.addChild(m_m3dBmp);
				uploadPreviewScene();
			}
			catch (e:*) {}
		}

		private function uploadPreviewScene() : void
		{
			if (!m_m3dCls || m_m3dHandle <= 0) return;
			var lines:Array = [];
			var shs:Array = m_doc.shapes as Array;
			var stageId:String = StageBuilderExporter.sanitizeId(m_nameInput.text);
			var baseDir:String = "expansions/stages/" + stageId + "/";
			for (var i:int = 0; i < shs.length; i++)
			{
				var sh:Object = shs[i];
				var pts:Array = sh.pts as Array;
				if (!pts || pts.length < 3) continue;
				var layer:String = String(sh.layer || "play");
				var kind:String = String(sh.kind || "solid");
				var mat:String = String(sh.mat || "squiggle");
				var col:uint = uint(sh.color);
				var outline:int = (sh.outline === false) ? 0 : 1;
				var z0:Number = (layer == "bg") ? -240 : ((layer == "fg") ? 90 : (kind == "plat" ? -42 : -70));
				var z1:Number = (layer == "bg") ? -130 : ((layer == "fg") ? 170 : (kind == "plat" ? 42 : 70));
				var matSpec:String = mat;
				if (sh.texFile && ("resolveNativePath" in m_m3dCls))
				{
					var np:String = String(m_m3dCls.resolveNativePath(baseDir + "assets/" + String(sh.texFile)) || "");
					if (np) matSpec = "file:" + np;
				}
				var cr:Number = ((col >> 16) & 0xFF) / 255.0;
				var cg:Number = ((col >> 8) & 0xFF) / 255.0;
				var cb:Number = (col & 0xFF) / 255.0;
				if (mat != "squiggle" && mat != "solid" && mat != "glass" && mat != "ice") { cr = 1; cg = 1; cb = 1; }
				var tok:Array = [];
				for (var pi:int = 0; pi < pts.length; pi++) tok.push(Number(pts[pi].x).toFixed(1) + "," + Number(pts[pi].y).toFixed(1));
				lines.push(matSpec + "|" + z0 + "|" + z1 + "|" + outline + "|" + cr.toFixed(3) + "," + cg.toFixed(3) + "," + cb.toFixed(3) + "|" + tok.join(";"));
			}
			m_m3dCls.setCustomScene(m_m3dHandle, lines.join("\n"), 0, 62, 469);
		}

		private function destroyPreview3D() : void
		{
			try { if (m_m3dBmp && m_m3dBmp.parent) m_m3dBmp.parent.removeChild(m_m3dBmp); } catch (e1:*) {}
			try { if (m_m3dBmd) m_m3dBmd.dispose(); } catch (e2:*) {}
			try { if (m_m3dCls && m_m3dHandle > 0) m_m3dCls.unload(m_m3dHandle); } catch (e3:*) {}
			m_m3dBmp = null; m_m3dBmd = null; m_m3dHandle = -1;
		}

		private function onFrame(e:Event) : void
		{
			if (!m_preview3D || !m_m3dCls || m_m3dHandle <= 0 || !m_m3dBmd) return;
			m_animTime += 1.0 / 30.0;
			try
			{
				m_m3dCls.setAnimTime(m_m3dHandle, m_animTime);
				m_m3dCls.setOrbit(m_m3dHandle, m_orbYaw, m_orbPitch);
				var vw3:Number = Math.max(540, viewWorldW() * 0.86);
				var vh3:Number = vw3 * (388.0 / 540.0);
				m_m3dCls.render(m_m3dHandle, m_m3dBmd, 0, -56, -469, vw3, vh3, 0.42, 28.0, 0.001, 0.001, 0.001, 1, 1, 1);
			}
			catch (err:*) {}
		}

		// =========================================================================
		// File Uploads, Save, Test, Stages Drawer
		// =========================================================================
		private function onToggleMode() : void
		{
			m_doc.mode = (m_doc.mode == "3d") ? "2d" : "3d";
			if (m_doc.mode == "2d" && m_preview3D) { m_preview3D = false; m_badgeLayer.visible = true; destroyPreview3D(); }
			refreshAll();
		}

		private function onUploadTexture() : void
		{
			browseFile("Select Texture (PNG/JPG)", "*.png;*.jpg;*.jpeg", function(f:File):void
			{
				var id:String = StageBuilderExporter.sanitizeId(m_nameInput.text);
				var copied:String = StageBuilderExporter.copyAssetIntoStage(id, f, "tex");
				if (copied) { m_customTexFile = copied; setStatus("Uploaded texture: assets/" + copied); }
			});
		}

		private function onUploadBg() : void
		{
			browseFile("Select Background (PNG/JPG/MP4)", "*.png;*.jpg;*.jpeg;*.mp4", function(f:File):void
			{
				var id:String = StageBuilderExporter.sanitizeId(m_nameInput.text);
				var copied:String = StageBuilderExporter.copyAssetIntoStage(id, f, "bg");
				if (copied)
				{
					if (copied.indexOf(".mp4") >= 0) { m_doc.bgVideoFile = copied; m_doc.bgImg = ""; }
					else { m_doc.bgImg = copied; m_doc.bgVideoFile = ""; }
					m_doc.stockBg = "None";
					setStatus("Uploaded background: assets/" + copied);
					refreshAll();
				}
			});
		}

		private function upload2dLayer(field:String, prefix:String) : void
		{
			browseFile("Select 2D Layer PNG", "*.png;*.jpg;*.jpeg", function(f:File):void
			{
				var id:String = StageBuilderExporter.sanitizeId(m_nameInput.text);
				var copied:String = StageBuilderExporter.copyAssetIntoStage(id, f, prefix);
				if (copied) { m_doc[field] = copied; setStatus("Uploaded 2D " + prefix + ": assets/" + copied); }
			});
		}

		private function browseFile(desc:String, exts:String, onPick:Function) : void
		{
			try
			{
				var f:File = new File();
				f.addEventListener(Event.SELECT, function(ev:Event):void { onPick(f); });
				f.browseForOpen(desc, [new FileFilter(desc, exts)]);
			}
			catch (e:*) { setStatus("File picker error: " + e); }
		}

		private function onSaveClicked() : void
		{
			m_doc.name = m_nameInput.text || "Custom Stage";
			m_doc.id = StageBuilderExporter.sanitizeId(m_doc.name);
			var res:Object = StageBuilderExporter.exportStage(m_doc);
			if (m_onSaved != null) m_onSaved();
			setStatus((res && res.ok)
				? ("SAVED -> expansions/stages/" + res.id + "/" + (m_doc.targetTest ? " [Added to Target Test!]" : " [Ready on SSS!]"))
				: "Saved stage.json (template SWF missing)");
		}

		private function closeAllModals() : void
		{
			m_stagesOpen = false; if (m_stagesDrawer) m_stagesDrawer.visible = false;
			m_presetsOpen = false; if (m_presetsDrawer) m_presetsDrawer.visible = false;
			m_codeOpen = false; if (m_codeModal) m_codeModal.visible = false;
		}

		private function onTogglePresetsDrawer() : void
		{
			var next:Boolean = !m_presetsOpen;
			closeAllModals();
			m_presetsOpen = next;
			m_presetsDrawer.visible = m_presetsOpen;
			if (!m_presetsOpen) return;
			while (m_presetsDrawer.numChildren > 0) m_presetsDrawer.removeChildAt(0);
			m_presetsDrawer.graphics.clear();
			m_presetsDrawer.graphics.beginFill(COL_CARD, 0.97);
			m_presetsDrawer.graphics.lineStyle(2, 0x8B5CF6, 0.95);
			m_presetsDrawer.graphics.drawRoundRect(0, 0, 480, 276, 10, 10);
			m_presetsDrawer.graphics.endFill();

			var hdr:TextField = makeTf("STAGE PRESETS (STARTERS + 10 SHOWCASE 3D + EXTRA LARGE)", 10, 0xC4B5FD, 390, 18, true);
			hdr.x = 12; hdr.y = 8; m_presetsDrawer.addChild(hdr);
			m_presetsDrawer.addChild(makePill("Close", 418, 6, 52, 20, COL_CARD_HI, closeAllModals));

			var presets:Array = StageBuilderPresets.getPresetList();
			for (var i:int = 0; i < presets.length; i++)
			{
				var pr:Object = presets[i];
				var col:int = i % 2;
				var row:int = int(i / 2);
				var px:Number = 12 + col * 232;
				var py:Number = 34 + row * 33;
				var pCol:uint = (pr.tag == "Target Test") ? 0x991B1B : ((pr.tag == "Small Town" || pr.tag == "Big City" || pr.tag == "Metropolis") ? 0x1E40AF : COL_CARD_HI);
				m_presetsDrawer.addChild(makePill(pr.name + "  [" + pr.tag + "]", px, py, 224, 26, pCol, makePresetCb(pr)));
			}
		}

		private function makePresetCb(pr:Object) : Function
		{
			return function():void
			{
				m_doc = ensureDocDefaults(pr.build());
				m_nameInput.text = String(m_doc.name || "Custom Stage");
				clearSelection();
				closeAllModals();
				if (m_preview3D) uploadPreviewScene();
				setStatus("Loaded Preset: " + m_doc.name + " (" + SIZE_NAMES[int(m_doc.size) % SIZE_NAMES.length] + ")");
				refreshAll();
			};
		}

		private function onCopyShareCode() : void
		{
			var code:String = StageBuilderPresets.encodeStageCode(getCurrentDoc());
			if (!code) { setStatus("Could not encode stage share code!"); return; }
			try { System.setClipboard(code); } catch (eC:*) {}
			openCodeModal("STAGE SHARE CODE COPIED TO CLIPBOARD!", code, false);
			setStatus("Copied Stage Share Code (" + code.length + " chars) to clipboard!");
		}

		private function onOpenPasteModal() : void
		{
			openCodeModal("PASTE STAGE SHARE CODE (Ctrl+V) & IMPORT", "", true);
		}

		private function openCodeModal(title:String, initialText:String, allowImport:Boolean) : void
		{
			closeAllModals();
			m_codeOpen = true;
			m_codeModal.visible = true;
			while (m_codeModal.numChildren > 0) m_codeModal.removeChildAt(0);
			m_codeModal.graphics.clear();
			m_codeModal.graphics.beginFill(COL_CARD, 0.98);
			m_codeModal.graphics.lineStyle(2, COL_ACCENT, 0.95);
			m_codeModal.graphics.drawRoundRect(0, 0, 460, 210, 10, 10);
			m_codeModal.graphics.endFill();

			var hdr:TextField = makeTf(title, 10, COL_ACCENT_HI, 385, 18, true);
			hdr.x = 12; hdr.y = 10; m_codeModal.addChild(hdr);
			m_codeModal.addChild(makePill("Close", 398, 7, 50, 20, COL_CARD_HI, closeAllModals));

			var box:Sprite = new Sprite();
			box.x = 12; box.y = 34;
			box.graphics.beginFill(0x070B14, 1);
			box.graphics.lineStyle(1, COL_BORDER, 1);
			box.graphics.drawRoundRect(0, 0, 436, 132, 6, 6);
			box.graphics.endFill();
			m_codeModal.addChild(box);

			m_codeInput = new TextField();
			m_codeInput.type = TextFieldType.INPUT;
			m_codeInput.multiline = true;
			m_codeInput.wordWrap = true;
			m_codeInput.defaultTextFormat = new TextFormat("_typewriter", 9, COL_TEXT, false);
			m_codeInput.x = 16; m_codeInput.y = 38; m_codeInput.width = 428; m_codeInput.height = 124;
			m_codeInput.text = initialText;
			m_codeModal.addChild(m_codeInput);

			if (allowImport)
			{
				m_codeModal.addChild(makePill("Import Stage Code", 140, 174, 180, 26, COL_GREEN, function():void
				{
					var decoded:Object = StageBuilderPresets.decodeStageCode(m_codeInput.text);
					if (!decoded)
					{
						setStatus("Invalid stage code! Make sure you pasted the full SSF2STAGE1:... string.");
						return;
					}
					m_doc = ensureDocDefaults(decoded);
					m_nameInput.text = String(m_doc.name || "Imported Stage");
					clearSelection();
					closeAllModals();
					if (m_preview3D) uploadPreviewScene();
					setStatus("Imported stage '" + m_doc.name + "' from share code!");
					refreshAll();
				}));
			}
			else
			{
				m_codeModal.addChild(makePill("Copy Again to Clipboard", 140, 174, 180, 26, COL_ACCENT, function():void
				{
					try { System.setClipboard(m_codeInput.text); } catch (eC2:*) {}
					setStatus("Copied Stage Share Code to clipboard!");
				}));
			}
		}

		private function onTestClicked() : void
		{
			onSaveClicked();
			if (m_onTest != null) m_onTest(String(m_doc.id), m_doc);
		}

		private function onToggleStagesDrawer() : void
		{
			var next:Boolean = !m_stagesOpen;
			closeAllModals();
			m_stagesOpen = next;
			m_stagesDrawer.visible = m_stagesOpen;
			if (!m_stagesOpen) return;
			while (m_stagesDrawer.numChildren > 0) m_stagesDrawer.removeChildAt(0);
			m_stagesDrawer.graphics.clear();
			m_stagesDrawer.graphics.beginFill(COL_CARD, 0.96);
			m_stagesDrawer.graphics.lineStyle(2, COL_ACCENT, 0.95);
			m_stagesDrawer.graphics.drawRoundRect(0, 0, 400, 240, 10, 10);
			m_stagesDrawer.graphics.endFill();

			var hdr:TextField = makeTf("SAVED STAGE BUILDER STAGES", 11, COL_ACCENT_HI, 260, 18, true);
			hdr.x = 12; hdr.y = 8; m_stagesDrawer.addChild(hdr);
			m_stagesDrawer.addChild(makePill("+ New", 272, 6, 56, 20, COL_GREEN, function():void { resetNewProject(); m_nameInput.text = m_doc.name; m_stagesOpen = false; m_stagesDrawer.visible = false; refreshAll(); }));
			m_stagesDrawer.addChild(makePill("Close", 334, 6, 56, 20, COL_CARD_HI, function():void { m_stagesOpen = false; m_stagesDrawer.visible = false; }));

			var list:Array = StageBuilderExporter.listSavedStages();
			if (list.length == 0)
			{
				var emptyTf:TextField = makeTf("No saved stages yet. Build one and click Save!", 10, COL_MUTED, 370, 20, false);
				emptyTf.x = 14; emptyTf.y = 44; m_stagesDrawer.addChild(emptyTf);
				return;
			}
			for (var i:int = 0; i < Math.min(7, list.length); i++)
			{
				var item:Object = list[i];
				var ry:Number = 36 + i * 28;
				var tagStr:String = (item.doc && item.doc.targetTest) ? " [TARGET]" : (" [" + String(item.mode).toUpperCase() + "]");
				m_stagesDrawer.addChild(makePill(item.name + tagStr, 12, ry, 310, 22, COL_CARD_HI, makeLoadCb(item.doc)));
				m_stagesDrawer.addChild(makePill("Del", 328, ry, 60, 22, COL_RED, makeDelCb(item.id)));
			}
		}

		private function makeLoadCb(d:Object) : Function
		{
			return function():void
			{
				m_doc = ensureDocDefaults(d);
				m_nameInput.text = String(m_doc.name || m_doc.id || "Custom Stage");
				clearSelection();
				m_stagesOpen = false; m_stagesDrawer.visible = false;
				if (m_preview3D) uploadPreviewScene();
				setStatus("Loaded " + m_doc.name);
				refreshAll();
			};
		}

		private function makeDelCb(id:String) : Function
		{
			return function():void { StageBuilderExporter.deleteStage(id); onToggleStagesDrawer(); onToggleStagesDrawer(); };
		}

		private function onUndo() : void
		{
			if (m_polyPts.length > 0) { m_polyPts.pop(); m_closePolyBtn.visible = m_polyPts.length >= 3; }
			else if ((m_doc.shapes as Array).length > 0) (m_doc.shapes as Array).pop();
			clearSelection();
			refreshAll();
		}

		private function onClear() : void
		{
			m_doc.shapes = []; m_doc.ledges = []; m_doc.spawns = []; m_doc.beacons = []; m_doc.targets = []; m_polyPts = [];
			clearSelection();
			refreshAll();
		}

		private function onToolPick(idx:int) : void { m_tool = idx; refreshAll(); }
		private function onRightTabPick(idx:int) : void { m_rightTab = idx; refreshAll(); }
		private function onLayerPick(idx:int) : void { m_layerIdx = idx; refreshAll(); }
		private function onMatPick(idx:int) : void { m_matIdx = idx; m_customTexFile = ""; refreshAll(); }
		private function onColorPick(idx:int) : void
		{
			m_colorIdx = idx;
			var sh:Object = selectedShape();
			if (sh) sh.color = uint(SWATCHES[idx]);
			refreshAll();
		}
		private function onBgColorPick(idx:int) : void { m_doc.bgColor = uint(BG_SWATCHES[idx]); refreshAll(); }
		private function onToggleOutline() : void { m_outlineOn = !m_outlineOn; refreshAll(); }
		private function onCycleFx() : void { m_doc.fxMode = (int(m_doc.fxMode) + 1) % FX_NAMES.length; refreshAll(); }
		private function onCycleHue() : void { m_doc.hueMode = (int(m_doc.hueMode) + 1) % HUE_NAMES.length; refreshAll(); }
		private function onCycleBgm() : void { if (m_onPickBgm != null) m_onPickBgm(); }
		private function onCycleStockBg() : void { if (m_onPickStageBg != null) m_onPickStageBg(); }

		// =========================================================================
		// Refresh & Render Blueprint + L/R/P1-P4/B Badges
		// =========================================================================
		private function refreshAll() : void
		{
			m_modeBtnTf.text = "Mode: " + String(m_doc.mode || "3d").toUpperCase();
			m_prevBtnTf.text = m_preview3D ? "2D Edit" : "3D View";
			m_outlineBtnTf.text = m_outlineOn ? "Outline: On" : "Outline: Off";
			m_fxBtnTf.text = "FX: " + FX_NAMES[int(m_doc.fxMode) % FX_NAMES.length];
			m_hueBtnTf.text = "Hue: " + HUE_NAMES[int(m_doc.hueMode) % HUE_NAMES.length];
			m_bgmBtnTf.text = "BGM: " + String(m_doc.bgm || "bgm_battlefield").replace("bgm_", "");
			m_stockBgBtnTf.text = "BG: " + String(m_doc.stockBg || "None");
			m_2dUploadsBox.visible = (m_doc.mode == "2d");

			m_tabStyleBox.visible = (m_rightTab == 0);
			m_tabPropsBox.visible = (m_rightTab == 1);
			m_tabBoundsBox.visible = (m_rightTab == 2);

			for (var ti:int = 0; ti < m_toolBtns.length; ti++) paintBtn(m_toolBtns[ti], 58, 18, ti == m_tool ? (ti == 9 ? COL_RED : COL_ACCENT) : COL_CARD_HI, ti == m_tool);
			for (var rt:int = 0; rt < m_tabBtns.length; rt++) paintBtn(m_tabBtns[rt], 44, 19, rt == m_rightTab ? COL_ACCENT : COL_CARD_HI, rt == m_rightTab);
			for (var li:int = 0; li < m_layerBtns.length; li++) paintBtn(m_layerBtns[li], 42, 18, li == m_layerIdx ? COL_ACCENT : COL_CARD_HI, li == m_layerIdx);
			for (var mi:int = 0; mi < m_matBtns.length; mi++) paintBtn(m_matBtns[mi], 32, 17, mi == m_matIdx ? COL_ACCENT : COL_CARD_HI, mi == m_matIdx);
			for (var ci:int = 0; ci < m_swatchBtns.length; ci++) paintSwatch(m_swatchBtns[ci], SWATCHES[ci], ci == m_colorIdx);
			for (var bi:int = 0; bi < m_bgSwatchBtns.length; bi++) paintSwatch(m_bgSwatchBtns[bi], BG_SWATCHES[bi], uint(BG_SWATCHES[bi]) == uint(m_doc.bgColor));

			// Props tab text
			var sh:Object = selectedShape();
			var tgSel:Object = selectedTarget();
			if (sh)
			{
				m_propTitleTf.text = "Shape #" + (m_selIdx + 1) + " Selected";
				m_propKindTf.text = "Type: " + (sh.kind == "plat" ? "Fallthrough Plat" : "Solid Terrain");
				m_propLayerTf.text = "Layer: " + String(sh.layer || "play").toUpperCase();
				m_propMatTf.text = "Mat: " + String(sh.mat || "squiggle");
				m_propOutTf.text = "Outline: " + (sh.outline === false ? "Off" : "On");
				var mvI:int = Math.max(0, MOVE_MODES.indexOf(String(sh.moveMode || "off")));
				m_propMoveTf.text = "Move: " + MOVE_LABELS[mvI];
				m_propAmpTf.text = "Dist: " + Math.round(Number(sh.moveAmp || 90)) + " px";
				m_propSpdTf.text = "Speed: " + Number(sh.moveSpeed || 0.9).toFixed(1);
			}
			else if (tgSel)
			{
				m_propTitleTf.text = "Target #" + (m_selIdx + 1) + " (Break!)";
				m_propKindTf.text = "Type: Target Bullseye";
				m_propLayerTf.text = "Layer: PLAY";
				m_propMatTf.text = "Radius: " + Math.round(Number(tgSel.r || 18));
				m_propOutTf.text = "Breakable";
				var mvT:int = Math.max(0, MOVE_MODES.indexOf(String(tgSel.moveMode || "off")));
				m_propMoveTf.text = "Move: " + MOVE_LABELS[mvT];
				m_propAmpTf.text = "Dist: " + Math.round(Number(tgSel.moveAmp || 65)) + " px";
				m_propSpdTf.text = "Speed: " + Number(tgSel.moveSpeed || 1.2).toFixed(1);
			}
			else if (m_selKind != "" && m_selIdx >= 0)
			{
				m_propTitleTf.text = m_selKind.toUpperCase() + " #" + (m_selIdx + 1) + " Selected";
			}
			else
			{
				m_propTitleTf.text = "Select an object...";
			}

			// Bounds tab text
			var szIdx:int = int(m_doc.size) % SIZE_NAMES.length;
			m_sizeBtnTf.text = "Size: " + SIZE_NAMES[szIdx];
			m_boundSelTf.text = "Zone: " + BOUND_LABELS[m_activeBoundIdx];
			var br:Object = m_doc[BOUND_KEYS[m_activeBoundIdx]];
			if (br) m_boundInfoTf.text = "x:" + Math.round(br.x) + " y:" + Math.round(br.y) + "\nw:" + Math.round(br.w) + " h:" + Math.round(br.h);
			m_showBoundsTf.text = "Show Bounds: " + (m_showBounds ? "On" : "Off");
			var tCnt:int = (m_doc.targets is Array) ? (m_doc.targets as Array).length : 0;
			if (m_targetModeTf) m_targetModeTf.text = "Target Test: " + (m_doc.targetTest ? "ON" : "Off");
			m_beaconCntTf.text = "Beacons: " + (m_doc.beacons ? (m_doc.beacons as Array).length : 0) + " | Targets: " + tCnt;
			if (m_worldInfoTf)
			{
				var cbInfo:Object = m_doc.camBounds;
				m_worldInfoTf.text = SIZE_NAMES[szIdx].toUpperCase() + "  (" + Math.round(cbInfo.w) + "x" + Math.round(cbInfo.h) + ")" + (m_doc.targetTest ? ("  |  TARGET TEST (" + tCnt + ")") : "");
			}

			if (m_preview3D) uploadPreviewScene();
			redrawCanvas();
		}

		private function redrawCanvas() : void
		{
			var g:* = m_canvas.graphics;
			g.clear();
			while (m_badgeLayer.numChildren > 0) m_badgeLayer.removeChildAt(0);

			g.beginFill(m_preview3D ? uint(m_doc.bgColor) : 0x0D1424, 1);
			g.lineStyle(1.5, COL_BORDER, 1);
			g.drawRect(0, 0, CANV_W, CANV_H);
			g.endFill();
			if (m_preview3D) return;

			// World-scaled snap grid (visually shrinks grid spacing as stage size grows!)
			var vw:Number = viewWorldW();
			var vh:Number = viewWorldH();
			var gridStep:Number = (vw > 1300) ? 100 : ((vw > 950) ? 80 : 60);
			g.lineStyle(1, 0x1A253D, 0.78);
			for (var wgx:Number = -Math.ceil(vw * 0.6 / gridStep) * gridStep; wgx <= vw * 0.6; wgx += gridStep)
			{
				var gcx:Number = s2cx(wgx);
				if (gcx > 0 && gcx < CANV_W) { g.moveTo(gcx, 0); g.lineTo(gcx, CANV_H); }
			}
			for (var wgy:Number = -Math.ceil(vh * 0.6 / gridStep) * gridStep; wgy <= vh * 0.6; wgy += gridStep)
			{
				var gcy:Number = s2cy(wgy);
				if (gcy > 0 && gcy < CANV_H) { g.moveTo(0, gcy); g.lineTo(CANV_W, gcy); }
			}
			g.lineStyle(1, COL_ACCENT, 0.42);
			g.moveTo(s2cx(0), 0); g.lineTo(s2cx(0), CANV_H);
			g.moveTo(0, s2cy(62)); g.lineTo(CANV_W, s2cy(62));

			// Optional Bounds overlay (Camera=blue, Death=red, SmashBall=purple, Items=yellow)
			if (m_showBounds)
			{
				var bCols:Array = [0x38BDF8, 0xF87171, 0xC084FC, 0xFACC15];
				for (var bk:int = 0; bk < BOUND_KEYS.length; bk++)
				{
					var br:Object = m_doc[BOUND_KEYS[bk]];
					if (!br) continue;
					var bx0:Number = Math.max(2, s2cx(br.x));
					var by0:Number = Math.max(2, s2cy(br.y));
					var bx1:Number = Math.min(CANV_W - 2, s2cx(Number(br.x) + Number(br.w)));
					var by1:Number = Math.min(CANV_H - 2, s2cy(Number(br.y) + Number(br.h)));
					if (bx1 > bx0 && by1 > by0)
					{
						g.lineStyle(bk == m_activeBoundIdx && m_rightTab == 2 ? 2 : 1, bCols[bk], bk == m_activeBoundIdx && m_rightTab == 2 ? 0.95 : 0.45);
						g.drawRect(bx0, by0, bx1 - bx0, by1 - by0);
					}
				}
			}

			// Shapes
			var shs:Array = m_doc.shapes as Array;
			var i:int;
			for (i = 0; i < shs.length; i++)
			{
				var sh:Object = shs[i];
				var pts:Array = sh.pts as Array;
				if (!pts || pts.length < 3) continue;
				var isSel:Boolean = (m_selKind == "shape" && m_selIdx == i);
				var alpha:Number = (sh.layer == "bg") ? 0.45 : ((sh.layer == "fg") ? 0.75 : 0.90);
				g.beginFill(uint(sh.color), alpha);
				g.lineStyle(isSel ? 2.5 : (sh.kind == "plat" ? 2 : 1.5), isSel ? 0xFFFFFF : (sh.kind == "plat" ? 0x22D3EE : 0x000000), 1);
				g.moveTo(s2cx(pts[0].x), s2cy(pts[0].y));
				for (var j:int = 1; j < pts.length; j++) g.lineTo(s2cx(pts[j].x), s2cy(pts[j].y));
				g.lineTo(s2cx(pts[0].x), s2cy(pts[0].y));
				g.endFill();

				// Moving platform indicator arrows
				if (sh.moveMode && sh.moveMode != "off")
				{
					var cxm:Number = s2cx((Number(pts[0].x) + Number(pts[1].x)) * 0.5);
					var cym:Number = s2cy((Number(pts[0].y) + Number(pts[pts.length - 1].y)) * 0.5);
					addBadge(sh.moveMode == "horiz" ? "<->" : (sh.moveMode == "vert" ? "^v" : "O"), cxm, cym, 0x0EA5E9);
				}
			}

			// In-progress polygon
			if (m_polyPts.length > 0)
			{
				g.lineStyle(2, 0xFACC15, 1);
				g.moveTo(s2cx(m_polyPts[0].x), s2cy(m_polyPts[0].y));
				for (i = 1; i < m_polyPts.length; i++) g.lineTo(s2cx(m_polyPts[i].x), s2cy(m_polyPts[i].y));
				for (i = 0; i < m_polyPts.length; i++)
				{
					g.beginFill(i == 0 ? 0x22C55E : 0xFACC15, 1);
					g.drawCircle(s2cx(m_polyPts[i].x), s2cy(m_polyPts[i].y), 3.5);
					g.endFill();
				}
			}
			// Drag preview
			if (m_dragging)
			{
				var px0:Number = s2cx(Math.min(m_dragX0, m_dragX1));
				var py0:Number = s2cy(Math.min(m_dragY0, m_dragY1));
				var px1:Number = s2cx(Math.max(m_dragX0, m_dragX1));
				var py1:Number = s2cy(Math.max(m_dragY0, m_dragY1));
				g.beginFill(COL_ACCENT_HI, 0.35);
				g.lineStyle(1.5, 0xFFFFFF, 0.9);
				if (m_tool == 3) g.drawEllipse(px0, py0, px1 - px0, py1 - py0);
				else g.drawRect(px0, py0, px1 - px0, Math.max(8, py1 - py0));
				g.endFill();
			}

			// Distinct L and R Ledge Badges!
			var ls:Array = m_doc.ledges as Array;
			for (i = 0; i < ls.length; i++)
			{
				var isR:Boolean = Boolean(ls[i].right);
				var selL:Boolean = (m_selKind == "ledge" && m_selIdx == i);
				addBadge(isR ? "R" : "L", s2cx(ls[i].x), s2cy(ls[i].y), isR ? 0xEA580C : 0xF59E0B, selL);
			}
			// Numbered P1..P4 Spawn Badges!
			var sps:Array = m_doc.spawns as Array;
			for (i = 0; i < sps.length; i++)
			{
				var selS:Boolean = (m_selKind == "spawn" && m_selIdx == i);
				addBadge("P" + (i + 1), s2cx(sps[i].x), s2cy(sps[i].y), 0x16A34A, selS);
			}
			// CPU Recovery Beacon Badges!
			var bcs:Array = m_doc.beacons as Array;
			for (i = 0; i < bcs.length; i++)
			{
				var selB:Boolean = (m_selKind == "beacon" && m_selIdx == i);
				addBadge("B", s2cx(bcs[i].x), s2cy(bcs[i].y), 0x06B6D4, selB);
			}
			// Break-the-Targets Bullseye Badges!
			var tgs:Array = m_doc.targets as Array;
			if (tgs)
			{
				for (i = 0; i < tgs.length; i++)
				{
					var selT:Boolean = (m_selKind == "target" && m_selIdx == i);
					var tx:Number = s2cx(tgs[i].x);
					var ty:Number = s2cy(tgs[i].y);
					g.lineStyle(selT ? 2 : 1.5, selT ? 0xFFFFFF : 0xEF4444, 1);
					g.beginFill(0xEF4444, 0.95); g.drawCircle(tx, ty, 8); g.endFill();
					g.lineStyle();
					g.beginFill(0xFFFFFF, 1); g.drawCircle(tx, ty, 5); g.endFill();
					g.beginFill(0xEF4444, 1); g.drawCircle(tx, ty, 2.5); g.endFill();
					if (tgs[i].moveMode && tgs[i].moveMode != "off")
					{
						addBadge(tgs[i].moveMode == "horiz" ? "<->" : (tgs[i].moveMode == "vert" ? "^v" : "O"), tx, ty - 11, 0xEF4444, selT);
					}
				}
			}
		}

		private function addBadge(txt:String, cx:Number, cy:Number, col:uint, sel:Boolean = false) : void
		{
			var b:Sprite = new Sprite();
			b.x = cx; b.y = cy;
			var w:Number = txt.length > 1 ? 18 : 13;
			b.graphics.beginFill(col, 0.96);
			b.graphics.lineStyle(sel ? 2 : 1, sel ? 0xFFFFFF : 0x0A0E18, 1);
			b.graphics.drawRoundRect(-w * 0.5, -7, w, 14, 4, 4);
			b.graphics.endFill();
			var tf:TextField = makeTf(txt, 8, 0xFFFFFF, w, 13, true, "center");
			tf.x = -w * 0.5; tf.y = -6.5;
			b.addChild(tf);
			m_badgeLayer.addChild(b);
		}

		// =========================================================================
		// UI Helpers
		// =========================================================================
		private function drawCard(x:Number, y:Number, w:Number, h:Number) : void
		{
			graphics.beginFill(COL_CARD, 0.96);
			graphics.lineStyle(1, COL_BORDER, 1);
			graphics.drawRoundRect(x, y, w, h, 8, 8);
			graphics.endFill();
		}

		private function makeTf(s:String, sz:int, col:uint, w:Number, h:Number, bold:Boolean, align:String = "left") : TextField
		{
			var tf:TextField = new TextField();
			var fmt:TextFormat = new TextFormat("_sans", sz, col, bold);
			fmt.align = align;
			tf.defaultTextFormat = fmt;
			tf.selectable = false; tf.mouseEnabled = false;
			tf.width = w; tf.height = h; tf.text = s;
			return tf;
		}

		private function makePill(label:String, x:Number, y:Number, w:Number, h:Number, col:uint, cb:Function) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = x; sp.y = y; sp.buttonMode = true;
			paintBtn(sp, w, h, col, false);
			var tf:TextField = makeTf(label, 9, COL_TEXT, w, h - 2, true, "center");
			tf.y = Math.max(1, (h - 14) * 0.5);
			sp.addChild(tf);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { cb(); });
			return sp;
		}

		private function makeIndexedBtn(label:String, x:Number, y:Number, w:Number, h:Number, idx:int, cb:Function) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = x; sp.y = y; sp.buttonMode = true;
			var tf:TextField = makeTf(label, 9, COL_TEXT, w, h - 2, true, "center");
			tf.y = Math.max(1, (h - 14) * 0.5);
			sp.addChild(tf);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { cb(idx); });
			return sp;
		}

		private function paintBtn(sp:Sprite, w:Number, h:Number, col:uint, active:Boolean) : void
		{
			sp.graphics.clear();
			sp.graphics.beginFill(col, 0.96);
			sp.graphics.lineStyle(1, active ? COL_ACCENT_HI : COL_BORDER, 1);
			sp.graphics.drawRoundRect(0, 0, w, h, 5, 5);
			sp.graphics.endFill();
		}

		private function makeSwatch(col:uint, x:Number, y:Number, sz:Number, idx:int, cb:Function) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = x; sp.y = y; sp.buttonMode = true;
			paintSwatch(sp, col, false);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { cb(idx); });
			return sp;
		}

		private function paintSwatch(sp:Sprite, col:uint, sel:Boolean) : void
		{
			sp.graphics.clear();
			sp.graphics.beginFill(col, 1);
			sp.graphics.lineStyle(sel ? 2 : 1, sel ? 0xFFFFFF : COL_BORDER, 1);
			sp.graphics.drawRoundRect(0, 0, 14, 14, 3, 3);
			sp.graphics.endFill();
		}

		private function setStatus(s:String) : void { if (m_statusTf) m_statusTf.text = s; }
	}
}
