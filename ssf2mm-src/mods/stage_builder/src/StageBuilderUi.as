package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.GradientType;
	import flash.display.Loader;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.net.FileFilter;
	import flash.net.URLRequest;
	import flash.system.System;
	import flash.text.TextField;
	import flash.text.TextFieldType;
	import flash.text.TextFormat;
	import flash.utils.getDefinitionByName;
	import ssf2mm.shared.EngineRefs;

	/**
	 * SSF2 Stage Builder v2 — Custom Colors metallic studio chrome x Smash Ultimate full-bleed canvas (640x360).
	 * Features:
	 *  - Full-bleed live scenic backdrop + 1x Fighter scale ghost + real-time 2D/3D texture preview
	 *  - Slim floating left icon rail with horizontal yellow-accented flyouts (Draw, Place, Move)
	 *  - Lightweight right floating layer stack (FG, Play, BG, Targets) with gold visibility checkmarks
	 *  - Grounded bottom Studio Dock (Shape / Targets tabs) with painted material swatches & 26 vanilla SSF2 target styles
	 *  - Custom Texture Studio modal (2D Flat, Replace Shape, 3D Faces + Stretch/Tile + Tint)
	 *  - Real Undo/Redo history, Settings/Bounds/BG/BGM modal, Presets, Saved Stages, and Share Codes
	 */
	public class StageBuilderUi extends Sprite
	{
		// Custom Colors x Smash Ultimate palette
		private static const COL_INK:uint = 0x040811;
		private static const COL_NAVY_DEEP:uint = 0x070D1B;
		private static const COL_NAVY_BAR:uint = 0x0F2042;
		private static const COL_NAVY_CARD:uint = 0x13254B;
		private static const COL_NAVY_HI:uint = 0x1D3970;
		private static const COL_METAL:uint = 0x4D78BA;
		private static const COL_METAL_HI:uint = 0x89BEFF;
		private static const COL_BLUE:uint = 0x2563EB;
		private static const COL_GOLD:uint = 0xEAB308;
		private static const COL_GOLD_HI:uint = 0xFDE047;
		private static const COL_GREEN:uint = 0x16A34A;
		private static const COL_RED:uint = 0xB91C1C;
		private static const COL_TEXT:uint = 0xF8FAFC;
		private static const COL_MUTED:uint = 0x9AB5DE;

		private static const CANV_X:Number = 0;
		private static const CANV_Y:Number = 32;
		private static const CANV_W:Number = 640;
		private static const CANV_H:Number = 270;

		private static const LAYERS:Array = ["bg", "play", "fg"];
		private static const MATS:Array = ["squiggle", "grass", "wood", "stone", "metal", "ice", "lava", "glass"];
		private static const MAT_LABELS:Array = ["Squig", "Grass", "Wood", "Stone", "Metal", "Ice", "Lava", "Glass"];
		private static const SWATCHES:Array = [0x0D47E8, 0xDC2626, 0x16A34A, 0xEAB308, 0x7C3AED, 0x06B6D4, 0xF1F5F9, 0x27272A];
		private static const BG_SWATCHES:Array = [0x55A8DC, 0x0F172A, 0xF97316, 0x5EEAD4, 0x334155, 0x050509, 0xC4B5FD, 0xFEF3C7];
		private static const HUE_NAMES:Array = ["Off", "Stage", "BG", "Both"];
		private static const FX_NAMES:Array = ["Shadow", "Glass", "Both", "Off"];
		private static const MOVE_MODES:Array = ["off", "horiz", "vert", "diag", "circle"];
		private static const MOVE_LABELS:Array = ["Static", "Side", "Lift", "Diag", "Orbit"];
		private static const SIZE_NAMES:Array = ["Small", "Normal", "Large", "Small Town", "Big City", "Metropolis"];
		private static const BOUND_KEYS:Array = ["camBounds", "deathBounds", "smashBallBounds", "itemBounds"];
		private static const BOUND_LABELS:Array = ["Camera", "Death", "SmashBall", "Items"];

		// 26 real vanilla SSF2 target styles (first 7 shown directly as quick orbs + pager for all 26!)
		private static const TARGET_STYLES:Array = [
			{ id: "targettest", name: "Teal", col: 0x06B6D4 },
			{ id: "targettest2", name: "Night", col: 0x3B82F6 },
			{ id: "targettest3", name: "Pinball", col: 0xEF4444 },
			{ id: "targettest_mario", name: "Mario", col: 0xDC2626 },
			{ id: "targettest_link", name: "Link", col: 0x16A34A },
			{ id: "targettest_megaman", name: "MegaMan", col: 0x2563EB },
			{ id: "targettest_pikachu", name: "Pikachu", col: 0xEAB308 },
			{ id: "targettest_sora", name: "Sora", col: 0xEC4899 },
			{ id: "targettest_sonic", name: "Sonic", col: 0x1D4ED8 },
			{ id: "targettest_kirby", name: "Kirby", col: 0xF472B6 },
			{ id: "targettest_goku", name: "Goku", col: 0xF97316 },
			{ id: "targettest_naruto", name: "Naruto", col: 0xFB923C },
			{ id: "targettest_ichigo", name: "Ichigo", col: 0x94A3B8 },
			{ id: "targettest_samus", name: "Samus", col: 0xEA580C },
			{ id: "targettest_fox", name: "Fox", col: 0x38BDF8 },
			{ id: "targettest_marth", name: "Marth", col: 0x6366F1 },
			{ id: "targettest_ness", name: "Ness", col: 0xEF4444 },
			{ id: "targettest_peach", name: "Peach", col: 0xF9A8D4 },
			{ id: "targettest_zelda", name: "Zelda", col: 0xA855F7 },
			{ id: "targettest_dk", name: "DK", col: 0x92400E },
			{ id: "targettest_bomberman", name: "Bomber", col: 0xE2E8F0 },
			{ id: "targettest_blackmage", name: "BlkMage", col: 0x1E3A8A },
			{ id: "targettest_captainfalcon", name: "Falcon", col: 0xDC2626 },
			{ id: "targettest_lloyd", name: "Lloyd", col: 0xB91C1C },
			{ id: "targettest_metaknight", name: "MetaK", col: 0x4338CA },
			{ id: "targettest_tails", name: "Tails", col: 0xF59E0B }
		];

		// Tool IDs
		private static const T_SELECT:String = "select";
		private static const T_ERASE:String = "erase";
		private static const T_BOX:String = "box";
		private static const T_POLY:String = "poly";
		private static const T_CIRCLE:String = "circle";
		private static const T_PLAT:String = "plat";
		private static const T_FREE:String = "free";
		private static const T_LEDGE_L:String = "ledge_l";
		private static const T_LEDGE_R:String = "ledge_r";
		private static const T_SPAWN:String = "spawn";
		private static const T_BEACON:String = "beacon";
		private static const T_TARGET:String = "target";

		private var m_onClose:Function;
		private var m_onTest:Function;
		private var m_onPickBgm:Function;
		private var m_onPickStageBg:Function;
		private var m_onSaved:Function;
		private var m_onPickFighter:Function;
		private var m_onCycleCostume:Function;
		private var m_testCharId:String = "mario";
		private var m_testCostumeIdx:int = -1;
		private var m_fighterCard:Sprite;
		private var m_fighterIconWrap:Sprite;
		private var m_fighterNameTf:TextField;
		private var m_fighterCostTf:TextField;

		// Project + editor state
		private var m_doc:Object;
		private var m_tool:String = T_SELECT;
		private var m_layerIdx:int = 1; // 0=bg, 1=play, 2=fg
		private var m_matIdx:int = 0;
		private var m_colorIdx:int = 0;
		private var m_activeColor:uint = 0x0D47E8;
		private var m_colorWheelBtn:Sprite;
		private var m_colorWheelChip:Shape;
		private var m_outlineOn:Boolean = true;
		private var m_customTexFile:String = "";
		private var m_customTexMode:String = "faces3d";
		private var m_customTexFaces:String = "all";
		private var m_customTexFit:String = "stretch";
		private var m_customTexTint:Boolean = false;
		private var m_preview3D:Boolean = false;
		private var m_dockTab:String = "shape"; // "shape" | "target"
		private var m_targetPage:int = 0;

		private var m_showGrid:Boolean = true;
		private var m_showBounds:Boolean = true;
		private var m_showScaleGhost:Boolean = true;
		private var m_layerVis:Object = { bg: true, play: true, fg: true, targets: true };
		private var m_activeBoundIdx:int = 0;
		private var m_openFlyout:String = ""; // "" | "draw" | "place" | "move"

		// Undo / Redo stacks
		private var m_undoStack:Array = [];
		private var m_redoStack:Array = [];

		// Selection & drawing state
		private var m_selKind:String = "";
		private var m_selIdx:int = -1;
		private var m_selShapes:Array = []; // Multi-select shape indices!
		private var m_marqueeActive:Boolean = false;
		private var m_marqueeX0:Number = 0;
		private var m_marqueeY0:Number = 0;
		private var m_marqueeX1:Number = 0;
		private var m_marqueeY1:Number = 0;
		private var m_moveDrag:Boolean = false;
		private var m_moveLastSx:Number = 0;
		private var m_moveLastSy:Number = 0;
		private var m_resizeHandle:String = "";
		private var m_resizeOrigMap:Object = null; // shapeIdx -> deep copy of pts
		private var m_resizeOrigBox:Object = null;
		private var m_vertexDragIdx:int = -1;
		private var m_dragging:Boolean = false;
		private var m_dragX0:Number = 0;
		private var m_dragY0:Number = 0;
		private var m_dragX1:Number = 0;
		private var m_dragY1:Number = 0;
		private var m_polyPts:Array = [];
		private var m_freePts:Array = [];

		// Texture preview BitmapData cache (key = stageId + "/" + relFile)
		private var m_texCache:Object = {};
		private var m_texPending:Object = {};

		// Live 3D Mesh3D preview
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

		// Toast timer
		private var m_toastFrames:int = 0;

		// Display containers & refs
		private var m_nameInput:TextField;
		private var m_canvas:Sprite;
		private var m_badgeLayer:Sprite;
		private var m_closePolyBtn:Sprite;
		private var m_toastWrap:Sprite;
		private var m_toastTf:TextField;

		// Floating top pill refs
		private var m_btn2D:Sprite;
		private var m_btn3D:Sprite;
		private var m_btnOrbit:Sprite;
		private var m_btnSizePill:Sprite;
		private var m_sizePillTf:TextField;

		// Left rail + flyout refs
		private var m_railBtns:Object = {};
		private var m_flyoutLayer:Sprite;

		// Right floating layer stack refs
		private var m_layerCards:Object = {};
		private var m_layerChks:Object = {};
		private var m_tgCountSubTf:TextField;
		private var m_btnGridTog:Sprite;
		private var m_btnBoundsTog:Sprite;

		// Bottom Studio Dock refs
		private var m_dockTabShape:Sprite;
		private var m_dockTabTarget:Sprite;
		private var m_dockPaneShape:Sprite;
		private var m_dockPaneTarget:Sprite;
		private var m_matSwatches:Array = [];
		private var m_colSwatches:Array = [];
		private var m_texStudioBtn:Sprite;
		private var m_texStudioBtnTf:TextField;
		private var m_kindPill:Sprite;
		private var m_kindPillTf:TextField;
		private var m_outPill:Sprite;
		private var m_outPillTf:TextField;
		private var m_motPill:Sprite;
		private var m_motPillTf:TextField;
		private var m_targetOrbRow:Sprite;
		private var m_ttOnPill:Sprite;
		private var m_ttOnPillTf:TextField;
		private var m_tgMotPillTf:TextField;

		// Modal overlay
		private var m_modalOverlay:Sprite;
		private var m_activeModal:String = "";
		private var m_codeInput:TextField;

		public function StageBuilderUi(onClose:Function, onTest:Function, onPickBgm:Function = null, onPickStageBg:Function = null, onSaved:Function = null, onPickFighter:Function = null, onCycleCostume:Function = null)
		{
			super();
			m_onClose = onClose;
			m_onTest = onTest;
			m_onPickBgm = onPickBgm;
			m_onPickStageBg = onPickStageBg;
			m_onSaved = onSaved;
			m_onPickFighter = onPickFighter;
			m_onCycleCostume = onCycleCostume;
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
			for (var k:String in m_texCache)
			{
				try { if (m_texCache[k] is BitmapData) (m_texCache[k] as BitmapData).dispose(); } catch (eD:*) {}
			}
			m_texCache = {};
			m_texPending = {};
		}

		public function setPickedBgm(trackId:String) : void
		{
			if (!trackId) return;
			pushUndo();
			m_doc.bgm = trackId;
			showToast("BGM -> " + trackId.replace("bgm_", ""));
			refreshAll();
			if (m_activeModal == "settings") openSettingsModal();
		}

		public function setPickedStageBg(stageId:String) : void
		{
			pushUndo();
			m_doc.stockBg = (stageId && stageId.length > 0) ? stageId : "None";
			if (m_doc.stockBg != "None") { m_doc.bgImg = ""; m_doc.bgVideoFile = ""; }
			showToast("Stage BG -> " + m_doc.stockBg);
			refreshAll();
			if (m_activeModal == "settings") openSettingsModal();
		}

		public function setTestFighter(charId:String, costumeIdx:int) : void
		{
			m_testCharId = (charId && charId.length > 0) ? charId : "mario";
			m_testCostumeIdx = costumeIdx;
			refreshFighterCard();
		}

		private function refreshFighterCard() : void
		{
			if (!m_fighterIconWrap || !m_fighterNameTf || !m_fighterCostTf) return;
			while (m_fighterIconWrap.numChildren > 0) m_fighterIconWrap.removeChildAt(0);
			var disp:String = m_testCharId.toUpperCase();
			try
			{
				var RM:* = EngineRefs.ResourceManager;
				var UtilsCls:* = EngineRefs.Utils;
				var StatsCls:* = EngineRefs.ssf2("util.Stats");
				if (StatsCls && StatsCls["getCharacterStats"] is Function)
				{
					var st:* = StatsCls["getCharacterStats"](m_testCharId);
					if (st && st["DisplayName"]) disp = String(st["DisplayName"]).toUpperCase();
				}
				var icon:DisplayObject = (RM && RM["getLibraryMC"] is Function) ? (RM["getLibraryMC"](m_testCharId + "_stock") as DisplayObject) : null;
				if (!icon && RM && RM["getLibraryMC"] is Function)
				{
					icon = RM["getLibraryMC"]("random_stock") as DisplayObject;
				}
				if (icon)
				{
					if (UtilsCls && UtilsCls["setColorFilterCharacter"] is Function)
					{
						try { UtilsCls["setColorFilterCharacter"](icon, -1, m_testCharId, m_testCostumeIdx, false, true); } catch (eCol:*) {}
					}
					var b:Rectangle = icon.getBounds(icon);
					var bw:Number = (b && b.width > 1) ? b.width : Math.max(1, icon.width);
					var bh:Number = (b && b.height > 1) ? b.height : Math.max(1, icon.height);
					var sc:Number = Math.min(22.0 / bw, 22.0 / bh);
					icon.scaleX = sc;
					icon.scaleY = sc;
					if (b)
					{
						icon.x = 12 - (b.x + bw * 0.5) * sc;
						icon.y = 12 - (b.y + bh * 0.5) * sc;
					}
					else
					{
						icon.x = 12; icon.y = 12;
					}
					m_fighterIconWrap.addChild(icon);
				}
			}
			catch (eIc:*) {}
			if (disp.length > 9) disp = disp.substr(0, 9);
			m_fighterNameTf.text = disp;
			m_fighterCostTf.text = (m_testCostumeIdx < 0) ? "Default ▸" : ("Alt #" + (m_testCostumeIdx + 2) + " ▸");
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
					if (m_nameInput) m_nameInput.text = String(m_doc.name || m_doc.id || "Custom Stage");
					m_undoStack = [];
					m_redoStack = [];
					clearSelection();
					if (m_preview3D) uploadPreviewScene();
					refreshAll();
					showToast("Loaded " + m_doc.name);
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
			if (!d.targetStyle) d.targetStyle = "targettest";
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
				targetTest: false,
				targetStyle: "targettest",
				shapes: [
					makeRectShape(-232, 62, 232, 146, "play", "solid", "squiggle", 0x0D47E8, true),
					makeRectShape(-186, -14, -68, 2, "play", "plat", "squiggle", 0x0D47E8, true),
					makeRectShape(68, -14, 186, 2, "play", "plat", "squiggle", 0x0D47E8, true),
					makeRectShape(-58, -104, 58, -88, "play", "plat", "squiggle", 0x0D47E8, true)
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
			m_freePts = [];
			m_undoStack = [];
			m_redoStack = [];
			clearSelection();
		}

		private function makeRectShape(x0:Number, y0:Number, x1:Number, y1:Number, layer:String, kind:String, mat:String, col:uint, outline:Boolean) : Object
		{
			var sh:Object = {
				layer: layer, kind: kind, mat: mat, color: col, outline: outline,
				texFile: m_customTexFile || "",
				texMode: m_customTexMode,
				texFaces: m_customTexFaces,
				texFit: m_customTexFit,
				texTint: m_customTexTint,
				moveMode: "off", moveAmp: 90, moveSpeed: 0.9,
				pts: [{ x: x0, y: y0 }, { x: x1, y: y0 }, { x: x1, y: y1 }, { x: x0, y: y1 }]
			};
			return sh;
		}

		private function clearSelection() : void
		{
			m_selKind = "";
			m_selIdx = -1;
			m_selShapes = [];
		}

		private function selectedShapeIndices() : Array
		{
			var shs:Array = m_doc ? (m_doc.shapes as Array) : null;
			if (!shs) return [];
			var out:Array = [];
			if (m_selKind == "shape")
			{
				if (m_selShapes && m_selShapes.length > 0)
				{
					for (var i:int = 0; i < m_selShapes.length; i++)
					{
						var idx:int = int(m_selShapes[i]);
						if (idx >= 0 && idx < shs.length && out.indexOf(idx) < 0) out.push(idx);
					}
				}
				if (out.length == 0 && m_selIdx >= 0 && m_selIdx < shs.length) out.push(m_selIdx);
			}
			return out;
		}

		private function isShapeSelected(idx:int) : Boolean
		{
			if (m_selKind != "shape") return false;
			if (m_selShapes && m_selShapes.length > 0) return m_selShapes.indexOf(idx) >= 0;
			return m_selIdx == idx;
		}

		private function setSingleShapeSelection(idx:int) : void
		{
			m_selKind = "shape";
			m_selIdx = idx;
			m_selShapes = (idx >= 0) ? [idx] : [];
		}

		private function selectionBounds(indices:Array) : Object
		{
			var minX:Number = 1e9, maxX:Number = -1e9, minY:Number = 1e9, maxY:Number = -1e9;
			var shs:Array = m_doc.shapes as Array;
			for (var s:int = 0; s < indices.length; s++)
			{
				var sh:Object = shs[int(indices[s])];
				if (!sh || !(sh.pts is Array)) continue;
				var pts:Array = sh.pts as Array;
				for (var i:int = 0; i < pts.length; i++)
				{
					var px:Number = Number(pts[i].x);
					var py:Number = Number(pts[i].y);
					if (px < minX) minX = px;
					if (px > maxX) maxX = px;
					if (py < minY) minY = py;
					if (py > maxY) maxY = py;
				}
			}
			return { minX: minX, maxX: maxX, minY: minY, maxY: maxY };
		}

		private function hitTestShapeIndex(sx:Number, sy:Number) : int
		{
			var shs:Array = m_doc.shapes as Array;
			for (var i:int = shs.length - 1; i >= 0; i--)
			{
				var lay:String = String(shs[i].layer || "play");
				if (!m_layerVis[lay]) continue;
				var pts:Array = shs[i].pts as Array;
				if (!pts || pts.length < 3) continue;
				var b:Object = shapeBounds(pts);
				if (sx >= b.minX - 8 && sx <= b.maxX + 8 && sy >= b.minY - 8 && sy <= b.maxY + 8)
				{
					return i;
				}
			}
			return -1;
		}

		private function pushUndo() : void
		{
			try
			{
				m_undoStack.push(JSON.stringify(m_doc));
				if (m_undoStack.length > 30) m_undoStack.shift();
				m_redoStack = [];
			}
			catch (e:*) {}
		}

		private function doUndo() : void
		{
			if (m_polyPts.length > 0)
			{
				m_polyPts.pop();
				m_closePolyBtn.visible = m_polyPts.length >= 3;
				redrawCanvas();
				return;
			}
			if (m_undoStack.length == 0) { showToast("Nothing to undo"); return; }
			try
			{
				m_redoStack.push(JSON.stringify(m_doc));
				m_doc = ensureDocDefaults(JSON.parse(String(m_undoStack.pop())));
				if (m_nameInput) m_nameInput.text = String(m_doc.name || "Custom Stage");
				clearSelection();
				showToast("Undo");
				refreshAll();
			}
			catch (e:*) {}
		}

		private function doRedo() : void
		{
			if (m_redoStack.length == 0) { showToast("Nothing to redo"); return; }
			try
			{
				m_undoStack.push(JSON.stringify(m_doc));
				m_doc = ensureDocDefaults(JSON.parse(String(m_redoStack.pop())));
				if (m_nameInput) m_nameInput.text = String(m_doc.name || "Custom Stage");
				clearSelection();
				showToast("Redo");
				refreshAll();
			}
			catch (e:*) {}
		}

		// =========================================================================
		// 1. BUILD STUDIO CHROME (EXACT 640x360 NATIVE COORDINATES)
		// =========================================================================
		private function buildChrome() : void
		{
			// Full dark base
			graphics.beginFill(COL_NAVY_DEEP, 1);
			graphics.drawRect(0, 0, 640, 360);
			graphics.endFill();

			// --- FULL-BLEED CANVAS (0, 32, 640x270) ---
			m_canvas = new Sprite();
			m_canvas.x = CANV_X; m_canvas.y = CANV_Y;
			m_canvas.addEventListener(MouseEvent.MOUSE_DOWN, onCanvasDown);
			m_canvas.addEventListener(MouseEvent.MOUSE_MOVE, onCanvasMove);
			m_canvas.addEventListener(MouseEvent.MOUSE_UP, onCanvasUp);
			m_canvas.addEventListener(MouseEvent.RIGHT_CLICK, onCanvasRightClick);
			addChild(m_canvas);

			m_badgeLayer = new Sprite();
			m_badgeLayer.x = CANV_X; m_badgeLayer.y = CANV_Y;
			m_badgeLayer.mouseEnabled = false;
			m_badgeLayer.mouseChildren = false;
			addChild(m_badgeLayer);

			// --- 1. TOP BAR (32px — Exact Custom Colors Metallic Chrome) ---
			var topBar:Sprite = new Sprite();
			drawGradRect(topBar.graphics, 0, 0, 640, 32, [0x1B3261, 0x0F2042, 0x0A152C], [0, 140, 255]);
			topBar.graphics.lineStyle(1, 0xBBD8FF, 0.35);
			topBar.graphics.moveTo(0, 0.5); topBar.graphics.lineTo(640, 0.5);
			topBar.graphics.lineStyle(1.5, COL_METAL, 1);
			topBar.graphics.moveTo(0, 31.5); topBar.graphics.lineTo(640, 31.5);
			addChild(topBar);

			// Angled sky-blue "STAGE BUILDER" badge
			var badge:Sprite = new Sprite();
			badge.x = 6; badge.y = 5;
			var bm:Matrix = new Matrix(); bm.createGradientBox(96, 22, Math.PI * 0.5);
			badge.graphics.lineStyle(1.5, COL_INK, 1);
			badge.graphics.beginGradientFill(GradientType.LINEAR, [0xA6D1FF, 0x61A2F7, 0x3A7AE0], [1, 1, 1], [0, 130, 255], bm);
			badge.graphics.moveTo(5, 0); badge.graphics.lineTo(96, 0);
			badge.graphics.lineTo(91, 22); badge.graphics.lineTo(0, 22); badge.graphics.lineTo(5, 0);
			badge.graphics.endFill();
			var bTf:TextField = makeTf("STAGE BUILDER", 9, 0xFFFFFF, 94, 16, true, "center");
			bTf.x = 1; bTf.y = 3;
			badge.addChild(bTf);
			topBar.addChild(badge);

			var nLbl:TextField = makeTf("NAME:", 8, 0xDBEAFE, 34, 15, true, "left");
			nLbl.x = 106; nLbl.y = 9; topBar.addChild(nLbl);

			var nameBox:Sprite = new Sprite();
			nameBox.x = 140; nameBox.y = 6;
			nameBox.graphics.beginFill(0x060B17, 1);
			nameBox.graphics.lineStyle(1.5, 0x4C75B3, 1);
			nameBox.graphics.drawRoundRect(0, 0, 154, 20, 4, 4);
			nameBox.graphics.endFill();
			topBar.addChild(nameBox);

			m_nameInput = new TextField();
			m_nameInput.type = TextFieldType.INPUT;
			m_nameInput.defaultTextFormat = new TextFormat("_sans", 9.5, 0xFFFFFF, true);
			m_nameInput.x = 145; m_nameInput.y = 8; m_nameInput.width = 144; m_nameInput.height = 17;
			m_nameInput.maxChars = 28;
			m_nameInput.text = String(m_doc.name);
			topBar.addChild(m_nameInput);

			// Right Custom Colors buttons (fit cleanly inside 640px!)
			topBar.addChild(makeCcBtn("PRESETS", 342, 5, 56, 22, 0, openPresetsModal));
			topBar.addChild(makeCcBtn("STAGES", 401, 5, 52, 22, 0, openStagesModal));
			topBar.addChild(makeCcBtn("SHARE", 456, 5, 48, 22, 0, openShareChoiceModal));
			topBar.addChild(makeCcBtn("SETTINGS", 507, 5, 60, 22, 1, openSettingsModal));
			topBar.addChild(makeCcBtn("?", 570, 5, 22, 22, 0, function():void {
				showToast("Drag shapes • Select Layer on right • 3D Orbit previews your stage live!");
			}));
			topBar.addChild(makeCcBtn("BACK", 595, 5, 40, 22, 0, function():void {
				if (m_onClose != null) m_onClose();
			}));

			// --- 2. FLOATING TOP-LEFT PILL (Undo / Redo | 2D / 3D | 3D Orbit | Stage Size) ---
			var topFloat:Sprite = new Sprite();
			topFloat.x = 46; topFloat.y = 37;
			addChild(topFloat);

			topFloat.addChild(makeFloatPill("Undo", 0, 0, 38, 19, false, doUndo));
			topFloat.addChild(makeFloatPill("Redo", 41, 0, 38, 19, false, doRedo));

			// 2D / 3D Segmented Toggle
			var segBg:Sprite = new Sprite();
			segBg.x = 83; segBg.y = 0;
			segBg.graphics.beginFill(0x060C1A, 0.92);
			segBg.graphics.lineStyle(1.2, 0x5985C9, 1);
			segBg.graphics.drawRoundRect(0, 0, 52, 19, 3, 3);
			segBg.graphics.endFill();
			topFloat.addChild(segBg);

			m_btn2D = makeFloatPill("2D", 85, 2, 23, 15, false, function():void { setStageMode("2d"); });
			m_btn3D = makeFloatPill("3D", 110, 2, 23, 15, true, function():void { setStageMode("3d"); });
			topFloat.addChild(m_btn2D);
			topFloat.addChild(m_btn3D);

			m_btnOrbit = makeFloatPill("3D Orbit", 139, 0, 56, 19, false, onTogglePreview3D);
			topFloat.addChild(m_btnOrbit);

			m_btnSizePill = makeFloatPill("Normal 900x510", 199, 0, 96, 19, false, onCycleStageSize);
			m_sizePillTf = m_btnSizePill.getChildAt(0) as TextField;
			topFloat.addChild(m_btnSizePill);

			m_closePolyBtn = makeCcBtn("FINISH POLY", 300, 0, 74, 19, 2, onClosePoly);
			m_closePolyBtn.visible = false;
			topFloat.addChild(m_closePolyBtn);

			// --- 3. SLIM FLOATING LEFT ICON RAIL (x=5, y=37, w=34, h=260) ---
			var leftRail:Sprite = new Sprite();
			leftRail.x = 5; leftRail.y = 37;
			leftRail.graphics.beginFill(0x0B162E, 0.92);
			leftRail.graphics.lineStyle(1.4, 0x5985C9, 1);
			leftRail.graphics.drawRoundRect(0, 0, 34, 238, 5, 5);
			leftRail.graphics.endFill();
			addChild(leftRail);

			addRailTool(leftRail, "select", "SEL", 4, false, function():void { pickTool(T_SELECT); });
			addRailTool(leftRail, "draw", "DRAW", 36, true, function():void { toggleFlyout("draw"); });
			addRailTool(leftRail, "erase", "ERAS", 68, false, function():void { pickTool(T_ERASE); });
			addRailTool(leftRail, "place", "PLAC", 100, true, function():void { toggleFlyout("place"); });
			addRailTool(leftRail, "move", "MOVE", 132, true, function():void { toggleFlyout("move"); });

			leftRail.graphics.lineStyle(1, 0x36568A, 1);
			leftRail.graphics.moveTo(6, 166); leftRail.graphics.lineTo(28, 166);

			addRailTool(leftRail, "copy", "COPY", 170, false, onCopySelected);
			addRailTool(leftRail, "scale", "1X", 202, false, onToggleScaleGhost);

			m_flyoutLayer = new Sprite();
			addChild(m_flyoutLayer);

			// --- 4. LIGHTWEIGHT RIGHT FLOATING LAYER STACK (x=547, y=37, w=88, h=260) ---
			var rightCol:Sprite = new Sprite();
			rightCol.x = 547; rightCol.y = 37;
			addChild(rightCol);

			buildLayerCard(rightCol, "fg", "FG", "Front Prop", 0xA855F7, 0);
			buildLayerCard(rightCol, "play", "PLAY", "Walkable", 0x22D3EE, 29);
			buildLayerCard(rightCol, "bg", "BG", "Scenery", 0x475569, 58);
			buildLayerCard(rightCol, "targets", "TARGETS", "0 • Teal", 0x06B6D4, 87);

			m_btnGridTog = makeTinyTog("GRID", 0, 117, 42, 18, true, function():void {
				m_showGrid = !m_showGrid; refreshAll();
			});
			m_btnBoundsTog = makeTinyTog("BOUNDS", 46, 117, 42, 18, true, function():void {
				m_showBounds = !m_showBounds; refreshAll();
			});
			var btnSky:Sprite = makeTinyTog("SKY BG", 0, 138, 42, 18, false, onCycleQuickBgColor);
			var btnBgmFx:Sprite = makeTinyTog("BGM/FX", 46, 138, 42, 18, false, openSettingsModal);
			rightCol.addChild(m_btnGridTog);
			rightCol.addChild(m_btnBoundsTog);
			rightCol.addChild(btnSky);
			rightCol.addChild(btnBgmFx);

			// Test Fighter & Costume Selector Card (Real Stock Icon Preview — Click for 1P CSS, R-Click for Costume!)
			m_fighterCard = new Sprite();
			m_fighterCard.x = 0; m_fighterCard.y = 161; m_fighterCard.buttonMode = true;
			m_fighterCard.graphics.beginFill(0x0D1B38, 0.95);
			m_fighterCard.graphics.lineStyle(1.3, 0x60A5FA, 1);
			m_fighterCard.graphics.drawRoundRect(0, 0, 88, 39, 5, 5);
			m_fighterCard.graphics.endFill();
			// Dark circular stock-icon well
			m_fighterCard.graphics.lineStyle(1, 0x3B5E98, 1);
			m_fighterCard.graphics.beginFill(0x060D1E, 1);
			m_fighterCard.graphics.drawCircle(16, 19.5, 13);
			m_fighterCard.graphics.endFill();

			m_fighterIconWrap = new Sprite();
			m_fighterIconWrap.x = 4; m_fighterIconWrap.y = 7.5;
			m_fighterIconWrap.mouseEnabled = false;
			m_fighterIconWrap.mouseChildren = false;
			m_fighterCard.addChild(m_fighterIconWrap);

			var p1Lbl:TextField = makeTf("TEST P1", 6.2, COL_MUTED, 54, 10, true, "left");
			p1Lbl.x = 32; p1Lbl.y = 3; m_fighterCard.addChild(p1Lbl);

			m_fighterNameTf = makeTf("MARIO", 7.8, 0xFFFFFF, 55, 13, true, "left");
			m_fighterNameTf.x = 32; m_fighterNameTf.y = 13; m_fighterCard.addChild(m_fighterNameTf);

			m_fighterCostTf = makeTf("Default ▸", 6.6, COL_GOLD_HI, 55, 12, true, "left");
			m_fighterCostTf.x = 32; m_fighterCostTf.y = 25; m_fighterCard.addChild(m_fighterCostTf);

			m_fighterCard.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void {
				e.stopPropagation();
				closeFlyouts();
				if (m_onPickFighter != null) m_onPickFighter();
			});
			m_fighterCard.addEventListener(MouseEvent.RIGHT_CLICK, function(e:MouseEvent):void {
				e.stopPropagation();
				if (m_onCycleCostume != null) m_onCycleCostume();
			});
			rightCol.addChild(m_fighterCard);
			refreshFighterCard();

			// Bottom-Right Smash TEST / SAVE Buttons!
			var btnTest:Sprite = makeSmashActionBtn("   TEST", 0, 206, 88, 24, 0x39DB70, 0x16A34A, 0x86EFAC, onTestClicked, true);
			var btnSave:Sprite = makeSmashActionBtn("✓ SAVE", 0, 234, 88, 24, 0xFDE047, 0xCA8A04, 0xFEF08A, onSaveClicked, false);
			rightCol.addChild(btnTest);
			rightCol.addChild(btnSave);

			// --- 5. GROUNDED BOTTOM STUDIO DOCK (y=302, h=58, w=640) ---
			var dock:Sprite = new Sprite();
			dock.x = 0; dock.y = 302;
			drawGradRect(dock.graphics, 0, 0, 640, 58, [0x13254B, 0x0B162E, 0x081022], [0, 150, 255]);
			dock.graphics.lineStyle(1.5, COL_METAL, 1);
			dock.graphics.moveTo(0, 0.5); dock.graphics.lineTo(640, 0.5);
			addChild(dock);

			m_dockTabShape = makeDockTab("SHAPE", 6, 5, 50, 22, true, function():void { switchDock("shape"); });
			m_dockTabTarget = makeDockTab("TARGETS", 6, 31, 50, 22, false, function():void { switchDock("target"); });
			dock.addChild(m_dockTabShape);
			dock.addChild(m_dockTabTarget);

			buildShapeDockPane(dock);
			buildTargetDockPane(dock);

			// --- 6. FLOATING TOAST NOTIFICATION ---
			m_toastWrap = new Sprite();
			m_toastWrap.y = 281;
			m_toastWrap.visible = false;
			m_toastWrap.mouseEnabled = false;
			m_toastWrap.mouseChildren = false;
			m_toastTf = makeTf("", 8.5, 0xF8FAFC, 360, 16, true, "center");
			m_toastWrap.addChild(m_toastTf);
			addChild(m_toastWrap);

			// --- 7. MODAL OVERLAY ---
			m_modalOverlay = new Sprite();
			m_modalOverlay.visible = false;
			addChild(m_modalOverlay);
		}

		private function buildShapeDockPane(dock:Sprite) : void
		{
			m_dockPaneShape = new Sprite();
			m_dockPaneShape.x = 62; m_dockPaneShape.y = 4;
			dock.addChild(m_dockPaneShape);

			var mLbl:TextField = makeTf("MAT", 7.5, COL_MUTED, 30, 14, true, "left");
			mLbl.x = 0; mLbl.y = 5; m_dockPaneShape.addChild(mLbl);

			m_matSwatches = [];
			for (var mi:int = 0; mi < MATS.length; mi++)
			{
				var ms:Sprite = makeMaterialSwatch(MATS[mi], MAT_LABELS[mi], 32 + mi * 40, 1, mi);
				m_dockPaneShape.addChild(ms);
				m_matSwatches.push(ms);
			}

			m_texStudioBtn = makeCcBtn("+ CUSTOM TEX", 458, 1, 114, 22, 1, openTexModal);
			m_texStudioBtnTf = m_texStudioBtn.getChildAt(0) as TextField;
			m_dockPaneShape.addChild(m_texStudioBtn);

			var cLbl:TextField = makeTf("COLOR", 7.5, COL_MUTED, 34, 14, true, "left");
			cLbl.x = 0; cLbl.y = 32; m_dockPaneShape.addChild(cLbl);

			m_colSwatches = [];
			for (var ci:int = 0; ci < SWATCHES.length; ci++)
			{
				var cs:Sprite = makeColorSwatch(uint(SWATCHES[ci]), 36 + ci * 22, 30, ci);
				m_dockPaneShape.addChild(cs);
				m_colSwatches.push(cs);
			}

			m_colorWheelBtn = makeColorWheelTrigger(214, 29, 64, 19, openShapeColorWheel);
			m_dockPaneShape.addChild(m_colorWheelBtn);

			m_kindPill = makeDockPill("Solid", 282, 29, 64, 19, true, onPropToggleKind);
			m_kindPillTf = m_kindPill.getChildAt(0) as TextField;
			m_dockPaneShape.addChild(m_kindPill);

			m_outPill = makeDockPill("Outline: On", 350, 29, 68, 19, true, onToggleOutlineOrSel);
			m_outPillTf = m_outPill.getChildAt(0) as TextField;
			m_dockPaneShape.addChild(m_outPill);

			m_motPill = makeDockPill("Move: Static", 422, 29, 78, 19, false, openMotionModal);
			m_motPillTf = m_motPill.getChildAt(0) as TextField;
			m_dockPaneShape.addChild(m_motPill);

			var delBtn:Sprite = makeDockPill("DEL", 504, 29, 34, 19, false, onDeleteSelected, true);
			m_dockPaneShape.addChild(delBtn);

			var clrBtn:Sprite = makeDockPill("CLR", 542, 29, 30, 19, false, onClear);
			m_dockPaneShape.addChild(clrBtn);
		}

		private function buildTargetDockPane(dock:Sprite) : void
		{
			m_dockPaneTarget = new Sprite();
			m_dockPaneTarget.x = 62; m_dockPaneTarget.y = 4;
			m_dockPaneTarget.visible = false;
			dock.addChild(m_dockPaneTarget);

			var sLbl:TextField = makeTf("STYLE", 7.5, COL_MUTED, 34, 14, true, "left");
			sLbl.x = 0; sLbl.y = 5; m_dockPaneTarget.addChild(sLbl);

			m_targetOrbRow = new Sprite();
			m_targetOrbRow.x = 34; m_targetOrbRow.y = 0;
			m_dockPaneTarget.addChild(m_targetOrbRow);
			rebuildTargetOrbRow();

			var mLbl:TextField = makeTf("MODE", 7.5, COL_MUTED, 34, 14, true, "left");
			mLbl.x = 0; mLbl.y = 32; m_dockPaneTarget.addChild(mLbl);

			m_ttOnPill = makeDockPill("Target Test: OFF", 36, 29, 178, 19, false, onToggleTargetTestMode);
			m_ttOnPillTf = m_ttOnPill.getChildAt(0) as TextField;
			m_dockPaneTarget.addChild(m_ttOnPill);

			var tgMot:Sprite = makeDockPill("Move: Static", 322, 29, 82, 19, false, openMotionModal);
			m_tgMotPillTf = tgMot.getChildAt(0) as TextField;
			m_dockPaneTarget.addChild(tgMot);

			m_dockPaneTarget.addChild(makeDockPill("+ Add Target", 408, 29, 80, 19, true, onQuickAddTarget));
			m_dockPaneTarget.addChild(makeDockPill("Del", 492, 29, 36, 19, false, onDeleteOrLastTarget, true));
			m_dockPaneTarget.addChild(makeDockPill("Place", 532, 29, 40, 19, false, function():void { pickTool(T_TARGET); }));
		}

		private function rebuildTargetOrbRow() : void
		{
			while (m_targetOrbRow.numChildren > 0) m_targetOrbRow.removeChildAt(0);
			var perPage:int = 7;
			var totalPages:int = int(Math.ceil(TARGET_STYLES.length / Number(perPage)));
			if (m_targetPage < 0) m_targetPage = totalPages - 1;
			if (m_targetPage >= totalPages) m_targetPage = 0;

			var startIdx:int = m_targetPage * perPage;
			var curStyle:String = String(m_doc ? (m_doc.targetStyle || "targettest") : "targettest");
			for (var i:int = 0; i < perPage; i++)
			{
				var idx:int = startIdx + i;
				if (idx >= TARGET_STYLES.length) break;
				var ts:Object = TARGET_STYLES[idx];
				var active:Boolean = (String(ts.id) == curStyle);
				var ob:Sprite = makeTargetOrbBtn(ts, i * 68, 1, 65, 22, active);
				m_targetOrbRow.addChild(ob);
			}
			m_targetOrbRow.addChild(makeDockPill("<", 478, 2, 22, 20, false, function():void { m_targetPage--; rebuildTargetOrbRow(); }));
			m_targetOrbRow.addChild(makeDockPill(">", 502, 2, 22, 20, false, function():void { m_targetPage++; rebuildTargetOrbRow(); }));
		}

		private function makeTargetOrbBtn(ts:Object, bx:Number, by:Number, bw:Number, bh:Number, active:Boolean) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			sp.graphics.beginFill(active ? 0x1E3D75 : 0x102040, 1);
			sp.graphics.lineStyle(active ? 1.5 : 1, active ? COL_GOLD_HI : 0x3C629C, 1);
			sp.graphics.drawRoundRect(0, 0, bw, bh, 3, 3);
			sp.graphics.endFill();

			// Colored bullseye icon
			sp.graphics.lineStyle(1, COL_INK, 1);
			sp.graphics.beginFill(uint(ts.col), 1);
			sp.graphics.drawCircle(10, bh * 0.5, 5.5);
			sp.graphics.endFill();
			sp.graphics.lineStyle();
			sp.graphics.beginFill(0xFFFFFF, 1);
			sp.graphics.drawCircle(10, bh * 0.5, 3);
			sp.graphics.endFill();
			sp.graphics.beginFill(uint(ts.col), 1);
			sp.graphics.drawCircle(10, bh * 0.5, 1.4);
			sp.graphics.endFill();

			var tf:TextField = makeTf(String(ts.name), 7.5, 0xF8FAFC, bw - 18, 15, true, "left");
			tf.x = 18; tf.y = 4;
			sp.addChild(tf);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				pushUndo();
				m_doc.targetStyle = String(ts.id);
				showToast("Target Style -> " + ts.name + " (" + ts.id + ".ssf)");
				refreshAll();
			});
			return sp;
		}

		private function buildLayerCard(parent:Sprite, key:String, title:String, sub:String, thumbCol:uint, by:Number) : void
		{
			var card:Sprite = new Sprite();
			card.x = 0; card.y = by; card.buttonMode = true;
			parent.addChild(card);
			m_layerCards[key] = card;

			var thumb:Shape = new Shape();
			thumb.x = 4; thumb.y = 5;
			thumb.graphics.lineStyle(1, COL_INK, 1);
			thumb.graphics.beginFill(thumbCol, 1);
			if (key == "targets")
			{
				thumb.graphics.drawCircle(8, 7.5, 6.5);
				thumb.graphics.endFill();
				thumb.graphics.lineStyle();
				thumb.graphics.beginFill(0xFFFFFF, 1);
				thumb.graphics.drawCircle(8, 7.5, 3.2);
				thumb.graphics.endFill();
			}
			else
			{
				thumb.graphics.drawRoundRect(0, 0, 16, 15, 2, 2);
				thumb.graphics.endFill();
			}
			card.addChild(thumb);

			var tTf:TextField = makeTf(title, 7.5, 0xFFFFFF, 46, 12, true, "left");
			tTf.x = 23; tTf.y = 2; card.addChild(tTf);
			var sTf:TextField = makeTf(sub, 6.5, 0xA7C4EB, 48, 12, false, "left");
			sTf.x = 23; sTf.y = 13; card.addChild(sTf);
			if (key == "targets") m_tgCountSubTf = sTf;

			// Gold visibility checkmark box
			var chk:Sprite = new Sprite();
			chk.x = 70; chk.y = 6; chk.buttonMode = true;
			var cTf:TextField = makeTf("✓", 9, COL_INK, 14, 15, true, "center");
			cTf.x = 0; cTf.y = -1;
			chk.addChild(cTf);
			chk.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				m_layerVis[key] = !Boolean(m_layerVis[key]);
				refreshAll();
			});
			card.addChild(chk);
			m_layerChks[key] = chk;

			card.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				closeFlyouts();
				if (key == "targets")
				{
					switchDock("target");
				}
				else
				{
					m_layerIdx = LAYERS.indexOf(key);
					if (m_layerIdx < 0) m_layerIdx = 1;
					switchDock("shape");
					showToast("Active Layer -> " + key.toUpperCase());
					refreshAll();
				}
			});
		}

		// =========================================================================
		// 2. LEFT RAIL TOOLS + HORIZONTAL YELLOW FLYOUTS
		// =========================================================================
		private function addRailTool(rail:Sprite, key:String, lbl:String, by:Number, hasArrow:Boolean, cb:Function) : void
		{
			var sp:Sprite = new Sprite();
			sp.x = 3; sp.y = by; sp.buttonMode = true;
			var icon:Shape = new Shape();
			icon.name = "icon";
			sp.addChild(icon);
			var tf:TextField = makeTf(lbl, 6.2, 0xDBEAFE, 28, 11, true, "center");
			tf.name = "lbl";
			tf.x = 0; tf.y = 17;
			sp.addChild(tf);
			if (hasArrow)
			{
				var arr:Shape = new Shape();
				arr.name = "arr";
				sp.addChild(arr);
			}
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			rail.addChild(sp);
			m_railBtns[key] = sp;
		}

		private function paintRailTool(key:String, active:Boolean) : void
		{
			var sp:Sprite = m_railBtns[key] as Sprite;
			if (!sp) return;
			sp.graphics.clear();
			var bm:Matrix = new Matrix(); bm.createGradientBox(28, 29, Math.PI * 0.5);
			sp.graphics.lineStyle(1, active ? COL_GOLD_HI : 0x3C629E, 1);
			sp.graphics.beginGradientFill(GradientType.LINEAR, active ? [COL_GOLD_HI, COL_GOLD] : [0x1B3463, 0x112245], [1, 1], [0, 255], bm);
			sp.graphics.drawRoundRect(0, 0, 28, 29, 4, 4);
			sp.graphics.endFill();

			var fg:uint = active ? COL_INK : 0xE2EEFF;
			var lbl:TextField = sp.getChildByName("lbl") as TextField;
			if (lbl) lbl.textColor = fg;
			var arr:Shape = sp.getChildByName("arr") as Shape;
			if (arr)
			{
				arr.graphics.clear();
				arr.graphics.beginFill(active ? COL_INK : 0x89BEFF, 1);
				arr.graphics.moveTo(23, 11);
				arr.graphics.lineTo(26.5, 14);
				arr.graphics.lineTo(23, 17);
				arr.graphics.lineTo(23, 11);
				arr.graphics.endFill();
			}

			var ic:Shape = sp.getChildByName("icon") as Shape;
			if (!ic) return;
			var g:* = ic.graphics;
			g.clear();
			g.lineStyle(1.5, fg, 1);
			if (key == "select")
			{
				g.moveTo(10, 4); g.lineTo(18, 10); g.lineTo(14, 11); g.lineTo(12, 15); g.lineTo(10, 4);
			}
			else if (key == "draw")
			{
				g.moveTo(9, 14); g.lineTo(17, 6); g.lineTo(19, 8); g.lineTo(11, 16); g.lineTo(9, 14);
			}
			else if (key == "erase")
			{
				g.moveTo(9, 12); g.lineTo(14, 6); g.lineTo(19, 10); g.lineTo(14, 15); g.lineTo(9, 12);
			}
			else if (key == "place")
			{
				g.drawCircle(14, 10, 5);
				g.drawCircle(14, 10, 2);
			}
			else if (key == "move")
			{
				g.moveTo(7, 10); g.lineTo(21, 10);
				g.moveTo(17, 7); g.lineTo(21, 10); g.lineTo(17, 13);
				g.moveTo(11, 7); g.lineTo(7, 10); g.lineTo(11, 13);
			}
			else if (key == "copy")
			{
				g.drawRect(9, 5, 7, 7);
				g.drawRect(13, 8, 7, 7);
			}
			else if (key == "scale")
			{
				g.drawCircle(14, 6, 2.5);
				g.moveTo(14, 9); g.lineTo(14, 14);
				g.moveTo(10, 11); g.lineTo(18, 11);
			}
		}

		private function closeFlyouts() : void
		{
			m_openFlyout = "";
			while (m_flyoutLayer.numChildren > 0) m_flyoutLayer.removeChildAt(0);
		}

		private function toggleFlyout(name:String) : void
		{
			var was:Boolean = (m_openFlyout == name);
			closeFlyouts();
			if (was) { refreshAll(); return; }
			m_openFlyout = name;
			var panel:Sprite = new Sprite();
			panel.x = 43;
			panel.y = (name == "draw") ? 72 : ((name == "place") ? 136 : 168);

			var items:Array = [];
			if (name == "draw")
			{
				items = [
					{ lbl: "BOX", active: (m_tool == T_BOX), cb: function():void { pickTool(T_BOX); } },
					{ lbl: "POLY", active: (m_tool == T_POLY), cb: function():void { pickTool(T_POLY); } },
					{ lbl: "CIRCLE", active: (m_tool == T_CIRCLE), cb: function():void { pickTool(T_CIRCLE); } },
					{ lbl: "PLAT", active: (m_tool == T_PLAT), cb: function():void { pickTool(T_PLAT); } },
					{ lbl: "FREE", active: (m_tool == T_FREE), cb: function():void { pickTool(T_FREE); } }
				];
			}
			else if (name == "place")
			{
				items = [
					{ lbl: "LEDGE L", active: (m_tool == T_LEDGE_L), cb: function():void { pickTool(T_LEDGE_L); } },
					{ lbl: "LEDGE R", active: (m_tool == T_LEDGE_R), cb: function():void { pickTool(T_LEDGE_R); } },
					{ lbl: "SPAWN", active: (m_tool == T_SPAWN), cb: function():void { pickTool(T_SPAWN); } },
					{ lbl: "BEACON", active: (m_tool == T_BEACON), cb: function():void { pickTool(T_BEACON); } },
					{ lbl: "TARGET", active: (m_tool == T_TARGET), cb: function():void { switchDock("target"); pickTool(T_TARGET); } }
				];
			}
			else if (name == "move")
			{
				var selObj:Object = selectedShape() || selectedTarget();
				var curM:String = selObj ? String(selObj.moveMode || "off") : "off";
				items = [
					{ lbl: "TUNE...", active: (curM != "off"), cb: function():void { closeFlyouts(); openMotionModal(); } },
					{ lbl: "STATIC", active: (curM == "off"), cb: function():void { setSelMotion("off"); } },
					{ lbl: "<> SIDE", active: (curM == "horiz"), cb: function():void { setSelMotion("horiz"); } },
					{ lbl: "^v LIFT", active: (curM == "vert"), cb: function():void { setSelMotion("vert"); } },
					{ lbl: "/ DIAG", active: (curM == "diag"), cb: function():void { setSelMotion("diag"); } },
					{ lbl: "O ORBIT", active: (curM == "circle"), cb: function():void { setSelMotion("circle"); } }
				];
			}

			var pw:Number = 8 + items.length * 48;
			panel.graphics.beginFill(0x0B162E, 0.97);
			panel.graphics.lineStyle(1.5, COL_METAL_HI, 1);
			panel.graphics.drawRoundRect(0, 0, pw, 36, 5, 5);
			panel.graphics.endFill();

			for (var i:int = 0; i < items.length; i++)
			{
				var it:Object = items[i];
				var fb:Sprite = new Sprite();
				fb.x = 5 + i * 48; fb.y = 4; fb.buttonMode = true;
				var bm:Matrix = new Matrix(); bm.createGradientBox(44, 28, Math.PI * 0.5);
				fb.graphics.lineStyle(1, it.active ? COL_GOLD_HI : 0x3F66A1, 1);
				fb.graphics.beginGradientFill(GradientType.LINEAR, it.active ? [COL_GOLD_HI, COL_GOLD] : [0x1A3363, 0x112348], [1, 1], [0, 255], bm);
				fb.graphics.drawRoundRect(0, 0, 44, 28, 4, 4);
				fb.graphics.endFill();
				var ft:TextField = makeTf(String(it.lbl), 7, it.active ? COL_INK : 0xE2EEFF, 44, 15, true, "center");
				ft.y = 7;
				fb.addChild(ft);
				fb.addEventListener(MouseEvent.CLICK, (function(fn:Function):Function {
					return function(e:MouseEvent):void { e.stopPropagation(); fn(); };
				})(it.cb));
				panel.addChild(fb);
			}
			m_flyoutLayer.addChild(panel);
			refreshAll();
		}

		private function pickTool(t:String) : void
		{
			m_tool = t;
			m_polyPts = [];
			m_freePts = [];
			m_closePolyBtn.visible = false;
			closeFlyouts();
			showToast("Tool -> " + t.toUpperCase() + " (Layer: " + LAYERS[m_layerIdx].toUpperCase() + ")");
			refreshAll();
		}

		private function setSelMotion(mode:String) : void
		{
			var targets:Array = selectedMotionObjects();
			if (targets.length == 0) { showToast("Select a shape or target first!"); closeFlyouts(); return; }
			pushUndo();
			for (var i:int = 0; i < targets.length; i++)
			{
				var o:Object = targets[i];
				o.moveMode = mode;
				if (!o.moveAmp) o.moveAmp = 85;
				if (!o.moveAmpY) o.moveAmpY = (mode == "circle") ? Math.round(Number(o.moveAmp) * 0.65) : Number(o.moveAmp);
				if (!o.moveSpeed) o.moveSpeed = 0.9;
				if (o.movePhase === undefined) o.movePhase = 0;
				if (!o.moveEase) o.moveEase = "sine";
			}
			closeFlyouts();
			showToast("Motion -> " + mode.toUpperCase() + " (click Move pill to fine-tune!)");
			refreshAll();
		}

		private function selectedMotionObjects() : Array
		{
			var idxs:Array = selectedShapeIndices();
			if (idxs.length > 0)
			{
				var out:Array = [];
				for (var i:int = 0; i < idxs.length; i++) out.push(m_doc.shapes[int(idxs[i])]);
				return out;
			}
			var tg:Object = selectedTarget();
			return tg ? [tg] : [];
		}

		private function sbMotionWaveUi(ang:Number, ease:String) : Number
		{
			if (ease == "linear")
			{
				var u:Number = ((ang / (Math.PI * 2)) % 1 + 1) % 1;
				if (u < 0.25) return u * 4.0;
				if (u < 0.75) return 2.0 - u * 4.0;
				return u * 4.0 - 4.0;
			}
			if (ease == "pause")
			{
				var s:Number = Math.sin(ang) * 1.45;
				return s > 1.0 ? 1.0 : (s < -1.0 ? -1.0 : s);
			}
			return Math.sin(ang);
		}

		private function openMotionModal() : void
		{
			var objs:Array = selectedMotionObjects();
			if (objs.length == 0)
			{
				showToast("Select a shape (or target) first to tune Movement!");
				return;
			}
			closeFlyouts();
			var first:Object = objs[0];
			var curMode:String = String(first.moveMode || "off");
			var curAmpX:Number = Math.max(10, Math.min(360, Number(first.moveAmp || 90)));
			var curAmpY:Number = Math.max(10, Math.min(280, (first.moveAmpY !== undefined && Number(first.moveAmpY) > 0) ? Number(first.moveAmpY) : ((curMode == "circle") ? Math.round(curAmpX * 0.65) : curAmpX)));
			var curSpd:Number = Math.max(0.1, Math.min(4.0, Number(first.moveSpeed || 0.9)));
			var curPhase:Number = Math.max(0, Math.min(360, Number(first.movePhase || 0)));
			var curRev:Boolean = Boolean(first.moveReverse);
			var curEase:String = String(first.moveEase || "sine");

			var titleStr:String = (objs.length > 1) ? ("MOVEMENT TUNER (" + objs.length + " SHAPES)") : "MOVEMENT TUNER";
			var card:Sprite = beginModal("motion", titleStr, 412, 260);
			var pushedOnce:Boolean = false;

			var applyLive:Function = function():void
			{
				if (!pushedOnce) { pushUndo(); pushedOnce = true; }
				for (var i:int = 0; i < objs.length; i++)
				{
					var o:Object = objs[i];
					o.moveMode = curMode;
					o.moveAmp = Math.round(curAmpX);
					o.moveAmpY = Math.round(curAmpY);
					o.moveSpeed = Math.round(curSpd * 10) / 10;
					o.movePhase = Math.round(curPhase);
					o.moveReverse = curRev;
					o.moveEase = curEase;
				}
				refreshAll();
			};

			// Row 1: Motion pattern buttons
			var patHdr:TextField = makeTf("PATTERN", 7.2, COL_MUTED, 70, 12, true, "left");
			patHdr.x = 12; patHdr.y = 32; card.addChild(patHdr);
			var patBtns:Array = [];
			var patDefs:Array = [
				{ id: "off",    lbl: "Static" },
				{ id: "horiz",  lbl: "<> Side" },
				{ id: "vert",   lbl: "^v Lift" },
				{ id: "diag",   lbl: "/ Diag" },
				{ id: "circle", lbl: "O Orbit" }
			];
			var refreshPatBtns:Function = function():void
			{
				for (var pi:int = 0; pi < patBtns.length; pi++)
				{
					paintDockPill(patBtns[pi] as Sprite, patDefs[pi].id == curMode, false);
				}
			};
			for (var pIdx:int = 0; pIdx < patDefs.length; pIdx++)
			{
				var pd:Object = patDefs[pIdx];
				var pb:Sprite = makeDockPill(pd.lbl, 12 + pIdx * 54, 45, 51, 20, pd.id == curMode, (function(mid:String):Function {
					return function():void
					{
						curMode = mid;
						applyLive();
						refreshPatBtns();
					};
				})(pd.id));
				patBtns.push(pb);
				card.addChild(pb);
			}

			// Helper to build an interactive draggable slider row with - / + fine nudge buttons!
			var activeSliderDrag:Function = null;
			var onSliderMove:Function = function(e:MouseEvent):void
			{
				if (activeSliderDrag != null) activeSliderDrag(e.stageX);
			};
			var onSliderUp:Function = function(e:MouseEvent):void
			{
				activeSliderDrag = null;
				if (stage)
				{
					stage.removeEventListener(MouseEvent.MOUSE_MOVE, onSliderMove);
					stage.removeEventListener(MouseEvent.MOUSE_UP, onSliderUp);
				}
			};

			var sliderRefreshers:Array = [];
			var makeTunerSlider:Function = function(label:String, sy:Number, minV:Number, maxV:Number, stepV:Number, getVal:Function, setVal:Function, fmtVal:Function):void
			{
				var lTf:TextField = makeTf(label, 7.2, COL_MUTED, 118, 12, true, "left");
				lTf.x = 12; lTf.y = sy; card.addChild(lTf);

				var vTf:TextField = makeTf("", 7.8, 0xF8FAFC, 62, 13, true, "right");
				vTf.x = 212; vTf.y = sy; card.addChild(vTf);

				var track:Sprite = new Sprite();
				track.x = 34; track.y = sy + 13; track.buttonMode = true;
				card.addChild(track);
				var trackW:Number = 214;

				var drawTrack:Function = function():void
				{
					var v:Number = Number(getVal());
					var frac:Number = Math.max(0, Math.min(1, (v - minV) / Math.max(0.001, maxV - minV)));
					var kx:Number = frac * trackW;
					track.graphics.clear();
					// Invisible generous hit area
					track.graphics.beginFill(0x000000, 0.001);
					track.graphics.drawRect(-4, -5, trackW + 8, 18);
					track.graphics.endFill();
					// Background groove
					track.graphics.lineStyle(1, 0x3B5E98, 1);
					track.graphics.beginFill(0x060E20, 1);
					track.graphics.drawRoundRect(0, 1, trackW, 6, 3, 3);
					track.graphics.endFill();
					// Active cyan/gold fill
					track.graphics.lineStyle();
					track.graphics.beginFill(0x38BDF8, 0.95);
					track.graphics.drawRoundRect(1, 2, Math.max(2, kx), 4, 2, 2);
					track.graphics.endFill();
					// Draggable thumb knob
					track.graphics.lineStyle(1.3, COL_INK, 1);
					track.graphics.beginFill(COL_GOLD_HI, 1);
					track.graphics.drawCircle(kx, 4, 5.2);
					track.graphics.endFill();
					vTf.text = fmtVal(v);
				};

				var applyFromStageX:Function = function(stX:Number):void
				{
					var localPt:Point = track.globalToLocal(new Point(stX, 0));
					var frac:Number = Math.max(0, Math.min(1, localPt.x / trackW));
					var raw:Number = minV + frac * (maxV - minV);
					var snapped:Number = Math.round(raw / stepV) * stepV;
					snapped = Math.max(minV, Math.min(maxV, snapped));
					setVal(snapped);
					if (curMode == "off") { curMode = "horiz"; refreshPatBtns(); }
					applyLive();
					drawTrack();
				};

				track.addEventListener(MouseEvent.MOUSE_DOWN, function(e:MouseEvent):void
				{
					e.stopPropagation();
					activeSliderDrag = applyFromStageX;
					applyFromStageX(e.stageX);
					if (stage)
					{
						stage.addEventListener(MouseEvent.MOUSE_MOVE, onSliderMove);
						stage.addEventListener(MouseEvent.MOUSE_UP, onSliderUp);
					}
				});

				// Fine - / + nudge buttons
				card.addChild(makeDockPill("-", 12, sy + 10, 18, 15, false, function():void
				{
					var nv:Number = Math.max(minV, Math.round((Number(getVal()) - stepV) / stepV) * stepV);
					setVal(nv);
					if (curMode == "off") { curMode = "horiz"; refreshPatBtns(); }
					applyLive(); drawTrack();
				}));
				card.addChild(makeDockPill("+", 254, sy + 10, 18, 15, false, function():void
				{
					var nv:Number = Math.min(maxV, Math.round((Number(getVal()) + stepV) / stepV) * stepV);
					setVal(nv);
					if (curMode == "off") { curMode = "horiz"; refreshPatBtns(); }
					applyLive(); drawTrack();
				}));

				drawTrack();
				sliderRefreshers.push(drawTrack);
			};

			makeTunerSlider("DISTANCE X / TRAVEL", 71, 10, 360, 5,
				function():Number { return curAmpX; },
				function(v:Number):void { curAmpX = v; },
				function(v:Number):String { return Math.round(v) + " px"; });

			makeTunerSlider("DISTANCE Y / HEIGHT", 101, 10, 280, 5,
				function():Number { return curAmpY; },
				function(v:Number):void { curAmpY = v; },
				function(v:Number):String { return Math.round(v) + " px"; });

			makeTunerSlider("SPEED", 131, 0.1, 4.0, 0.1,
				function():Number { return curSpd; },
				function(v:Number):void { curSpd = Math.round(v * 10) / 10; },
				function(v:Number):String { return v.toFixed(1) + "x"; });

			makeTunerSlider("START OFFSET (PHASE)", 161, 0, 360, 15,
				function():Number { return curPhase; },
				function(v:Number):void { curPhase = Math.round(v); },
				function(v:Number):String { return Math.round(v) + " deg"; });

			// Easing & Direction toggles
			var easeBtns:Array = [];
			var easeDefs:Array = [
				{ id: "sine",   lbl: "Smooth" },
				{ id: "linear", lbl: "Linear" },
				{ id: "pause",  lbl: "Pause Ends" }
			];
			var revBtn:Sprite = null;
			var refreshStyleBtns:Function = function():void
			{
				for (var ei:int = 0; ei < easeBtns.length; ei++)
					paintDockPill(easeBtns[ei] as Sprite, easeDefs[ei].id == curEase, false);
				if (revBtn)
				{
					(revBtn.getChildAt(0) as TextField).text = curRev ? "Dir: Reverse" : "Dir: Normal";
					paintDockPill(revBtn, curRev, false);
				}
			};
			for (var eIdx:int = 0; eIdx < easeDefs.length; eIdx++)
			{
				var ed:Object = easeDefs[eIdx];
				var eb:Sprite = makeDockPill(ed.lbl, 12 + eIdx * 62, 194, 59, 19, ed.id == curEase, (function(eid:String):Function {
					return function():void { curEase = eid; applyLive(); refreshStyleBtns(); };
				})(ed.id));
				easeBtns.push(eb);
				card.addChild(eb);
			}
			revBtn = makeDockPill(curRev ? "Dir: Reverse" : "Dir: Normal", 198, 194, 74, 19, curRev, function():void
			{
				curRev = !curRev; applyLive(); refreshStyleBtns();
			});
			card.addChild(revBtn);

			// Live Animated Preview Viewport (right side)
			var pHdr:TextField = makeTf("LIVE PREVIEW", 7.2, COL_MUTED, 118, 12, true, "center");
			pHdr.x = 284; pHdr.y = 32; card.addChild(pHdr);

			var prevSp:Sprite = new Sprite();
			prevSp.x = 284; prevSp.y = 46;
			card.addChild(prevSp);
			var prevT:Number = 0;
			var onPrevFrame:Function = function(e:Event):void
			{
				prevT += 1.0 / 30.0;
				var g2:* = prevSp.graphics;
				var pw:Number = 116, ph:Number = 116;
				g2.clear();
				g2.beginFill(0x060E20, 1);
				g2.lineStyle(1.3, 0x3F66A1, 1);
				g2.drawRoundRect(0, 0, pw, ph, 5, 5);
				g2.endFill();

				// Crosshair grid
				var cx:Number = pw * 0.5, cy:Number = ph * 0.5;
				g2.lineStyle(1, 0xFFFFFF, 0.1);
				g2.moveTo(cx, 6); g2.lineTo(cx, ph - 6);
				g2.moveTo(6, cy); g2.lineTo(pw - 6, cy);

				var maxSpan:Number = Math.max(curAmpX, curAmpY, 60);
				var scP:Number = 42.0 / maxSpan;
				var rx:Number = curAmpX * scP;
				var ry:Number = curAmpY * scP;

				// Draw track path
				if (curMode != "off")
				{
					g2.lineStyle(1.5, 0x22D3EE, 0.75);
					if (curMode == "horiz") { g2.moveTo(cx - rx, cy); g2.lineTo(cx + rx, cy); }
					else if (curMode == "vert") { g2.moveTo(cx, cy - ry); g2.lineTo(cx, cy + ry); }
					else if (curMode == "diag") { g2.moveTo(cx - rx, cy - ry); g2.lineTo(cx + rx, cy + ry); }
					else if (curMode == "circle") { g2.drawEllipse(cx - rx, cy - ry, rx * 2, ry * 2); }
				}

				// Animated block position
				var dir:Number = curRev ? -1.0 : 1.0;
				var ang:Number = prevT * curSpd * dir + (curPhase * Math.PI / 180.0);
				var ox:Number = 0, oy:Number = 0;
				if (curMode == "horiz") ox = sbMotionWaveUi(ang, curEase) * rx;
				else if (curMode == "vert") oy = sbMotionWaveUi(ang, curEase) * ry;
				else if (curMode == "diag") { var dw:Number = sbMotionWaveUi(ang, curEase); ox = dw * rx; oy = dw * ry; }
				else if (curMode == "circle") { ox = Math.cos(ang) * rx; oy = Math.sin(ang) * ry; }

				g2.lineStyle(1.2, COL_INK, 1);
				g2.beginFill(curMode == "off" ? 0x64748B : COL_GOLD_HI, 1);
				g2.drawRoundRect(cx + ox - 11, cy + oy - 5, 22, 10, 3, 3);
				g2.endFill();
			};
			prevSp.addEventListener(Event.ENTER_FRAME, onPrevFrame);

			// Quick presets below preview
			var applyPreset:Function = function(m:String, ax:Number, ay:Number, sp:Number, ea:String):void
			{
				curMode = m; curAmpX = ax; curAmpY = ay; curSpd = sp; curEase = ea; curRev = false;
				applyLive();
				refreshPatBtns();
				refreshStyleBtns();
				for (var sri:int = 0; sri < sliderRefreshers.length; sri++) sliderRefreshers[sri]();
			};
			card.addChild(makeDockPill("Smashville", 284, 168, 56, 18, false, function():void { applyPreset("horiz", 110, 70, 0.7, "linear"); }));
			card.addChild(makeDockPill("Elevator", 344, 168, 56, 18, false, function():void { applyPreset("vert", 90, 95, 0.8, "pause"); }));
			card.addChild(makeDockPill("Fast Orbit", 284, 190, 56, 18, false, function():void { applyPreset("circle", 95, 60, 1.3, "sine"); }));
			card.addChild(makeDockPill("Stop", 344, 190, 56, 18, false, function():void { applyPreset("off", curAmpX, curAmpY, curSpd, curEase); }, true));

			var closeMotion:Function = function():void
			{
				prevSp.removeEventListener(Event.ENTER_FRAME, onPrevFrame);
				onSliderUp(null);
				closeModals();
			};
			card.addChild(makeCcBtn("DONE", 12, 222, 388, 26, 2, closeMotion));
		}

		private function onToggleScaleGhost() : void
		{
			m_showScaleGhost = !m_showScaleGhost;
			showToast("1x Fighter Scale Reference: " + (m_showScaleGhost ? "ON" : "OFF"));
			refreshAll();
		}

		// =========================================================================
		// 3. COORDINATE MAPPING (FULL-BLEED 640x270 SCALES WITH STAGE SIZE!)
		// =========================================================================
		private function viewScale() : Number
		{
			var cb:Object = m_doc ? m_doc.camBounds : null;
			var cw:Number = (cb && Number(cb.w) > 200) ? Number(cb.w) : 900;
			var ch:Number = (cb && Number(cb.h) > 150) ? Number(cb.h) : 510;
			// Leave breathing room around left rail (44px) & right stack (94px)
			var sx:Number = (CANV_W - 140) / (cw * 1.06);
			var sy:Number = (CANV_H - 28) / (ch * 1.08);
			return Math.min(sx, sy);
		}
		private function c2sx(cx:Number) : Number
		{
			var sc:Number = viewScale();
			return Math.round(((cx - CANV_W * 0.465) / sc) / 4) * 4;
		}
		private function c2sy(cy:Number) : Number
		{
			var sc:Number = viewScale();
			return Math.round(((cy - CANV_H * 0.56) / sc) / 4) * 4;
		}
		private function s2cx(sx:Number) : Number { return CANV_W * 0.465 + sx * viewScale(); }
		private function s2cy(sy:Number) : Number { return CANV_H * 0.56 + sy * viewScale(); }

		private function pickObjectAt(sx:Number, sy:Number) : Boolean
		{
			var i:int;
			var hitTol:Number = Math.max(16, 16 / Math.max(0.2, viewScale()));
			if (m_layerVis.targets)
			{
				var tgs:Array = m_doc.targets as Array;
				for (i = (tgs ? tgs.length - 1 : -1); i >= 0; i--)
				{
					if (Math.abs(tgs[i].x - sx) < hitTol + 6 && Math.abs(tgs[i].y - sy) < hitTol + 6)
					{
						m_selKind = "target"; m_selIdx = i; return true;
					}
				}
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
				var lay:String = String(shs[i].layer || "play");
				if (!m_layerVis[lay]) continue;
				var pts:Array = shs[i].pts as Array;
				if (!pts || pts.length < 3) continue;
				var minX:Number = 1e9, maxX:Number = -1e9, minY:Number = 1e9, maxY:Number = -1e9;
				for (var j:int = 0; j < pts.length; j++)
				{
					if (pts[j].x < minX) minX = pts[j].x; if (pts[j].x > maxX) maxX = pts[j].x;
					if (pts[j].y < minY) minY = pts[j].y; if (pts[j].y > maxY) maxY = pts[j].y;
				}
				if (sx >= minX - 8 && sx <= maxX + 8 && sy >= minY - 8 && sy <= maxY + 8)
				{
					m_selKind = "shape"; m_selIdx = i; return true;
				}
			}
			clearSelection();
			return false;
		}

		// =========================================================================
		// 4. CANVAS INTERACTION (SELECT, DRAW, FREEHAND, ERASE, PLACE, 3D ORBIT)
		// =========================================================================
		private function shapeBounds(pts:Array) : Object
		{
			var minX:Number = 1e9, maxX:Number = -1e9, minY:Number = 1e9, maxY:Number = -1e9;
			for (var i:int = 0; i < pts.length; i++)
			{
				var px:Number = Number(pts[i].x);
				var py:Number = Number(pts[i].y);
				if (px < minX) minX = px;
				if (px > maxX) maxX = px;
				if (py < minY) minY = py;
				if (py > maxY) maxY = py;
			}
			return { minX: minX, maxX: maxX, minY: minY, maxY: maxY };
		}

		private function getResizeHandlesScreen(b:Object) : Array
		{
			var fx0:Number = s2cx(b.minX) - 8;
			var fy0:Number = s2cy(b.minY) - 8;
			var fx1:Number = s2cx(b.maxX) + 8;
			var fy1:Number = s2cy(b.maxY) + 8;
			var mx:Number = (fx0 + fx1) * 0.5;
			var my:Number = (fy0 + fy1) * 0.5;
			return [
				{ id: "nw", x: fx0, y: fy0 },
				{ id: "n",  x: mx,  y: fy0 },
				{ id: "ne", x: fx1, y: fy0 },
				{ id: "e",  x: fx1, y: my  },
				{ id: "se", x: fx1, y: fy1 },
				{ id: "s",  x: mx,  y: fy1 },
				{ id: "sw", x: fx0, y: fy1 },
				{ id: "w",  x: fx0, y: my  }
			];
		}

		private function onCanvasRightClick(e:MouseEvent) : void
		{
			if (m_preview3D || m_tool != T_SELECT) return;
			var sh:Object = selectedShape();
			if (!sh || !(sh.pts is Array)) return;
			var pts:Array = sh.pts as Array;
			if (pts.length <= 3) return;
			var mx:Number = m_canvas.mouseX;
			var my:Number = m_canvas.mouseY;
			for (var i:int = 0; i < pts.length; i++)
			{
				var vx:Number = s2cx(pts[i].x);
				var vy:Number = s2cy(pts[i].y);
				if ((mx - vx) * (mx - vx) + (my - vy) * (my - vy) <= 64)
				{
					pushUndo();
					pts.splice(i, 1);
					showToast("Removed vertex (" + pts.length + " pts)");
					refreshAll();
					return;
				}
			}
		}

		private function onCanvasDown(e:MouseEvent) : void
		{
			closeFlyouts();
			if (m_preview3D)
			{
				m_orbDrag = true;
				m_orbLastX = m_canvas.mouseX; m_orbLastY = m_canvas.mouseY;
				return;
			}
			var mx:Number = m_canvas.mouseX;
			var my:Number = m_canvas.mouseY;
			var sx:Number = c2sx(mx);
			var sy:Number = c2sy(my);

			if (m_tool == T_SELECT)
			{
				var selIdxs:Array = selectedShapeIndices();
				var shsAll:Array = m_doc.shapes as Array;

				// 1. Check active selection handles FIRST (Flash 8-point Free Transform + single-shape poly vertex handles!)
				if (selIdxs.length > 0)
				{
					// 1a. Single-shape polygon vertex & (+) edge midpoint handles
					if (selIdxs.length == 1)
					{
						var curSh:Object = shsAll[int(selIdxs[0])];
						if (curSh && curSh.pts is Array && (curSh.pts as Array).length >= 3)
						{
							var cpts:Array = curSh.pts as Array;
							if (cpts.length <= 24)
							{
								for (var vi:int = 0; vi < cpts.length; vi++)
								{
									var vx:Number = s2cx(cpts[vi].x);
									var vy:Number = s2cy(cpts[vi].y);
									if ((mx - vx) * (mx - vx) + (my - vy) * (my - vy) <= 49)
									{
										if (e.shiftKey && cpts.length > 3)
										{
											pushUndo();
											cpts.splice(vi, 1);
											showToast("Removed vertex (" + cpts.length + " pts)");
											refreshAll();
											return;
										}
										pushUndo();
										m_vertexDragIdx = vi;
										showToast("Vertex #" + (vi + 1) + " — drag to reshape (Shift/R-Click removes)");
										redrawCanvas();
										return;
									}
								}
								if (cpts.length < 24)
								{
									for (var ei:int = 0; ei < cpts.length; ei++)
									{
										var ej:int = (ei + 1) % cpts.length;
										var emx:Number = (s2cx(cpts[ei].x) + s2cx(cpts[ej].x)) * 0.5;
										var emy:Number = (s2cy(cpts[ei].y) + s2cy(cpts[ej].y)) * 0.5;
										if ((mx - emx) * (mx - emx) + (my - emy) * (my - emy) <= 36)
										{
											pushUndo();
											var nx:Number = Math.round(((Number(cpts[ei].x) + Number(cpts[ej].x)) * 0.5) / 4) * 4;
											var ny:Number = Math.round(((Number(cpts[ei].y) + Number(cpts[ej].y)) * 0.5) / 4) * 4;
											cpts.splice(ei + 1, 0, { x: nx, y: ny });
											m_vertexDragIdx = ei + 1;
											showToast("Added vertex #" + (ei + 2) + " — drag to shape!");
											redrawCanvas();
											return;
										}
									}
								}
							}
						}
					}

					// 1b. Flash Free-Transform 8-point bounding-box resize handles (works for 1 shape OR multi-select group!)
					var cbBox:Object = selectionBounds(selIdxs);
					var rHandles:Array = getResizeHandlesScreen(cbBox);
					for (var hi:int = 0; hi < rHandles.length; hi++)
					{
						var rh:Object = rHandles[hi];
						if (Math.abs(mx - Number(rh.x)) <= 9 && Math.abs(my - Number(rh.y)) <= 9)
						{
							pushUndo();
							m_resizeHandle = String(rh.id);
							m_resizeOrigBox = cbBox;
							m_resizeOrigMap = {};
							for (var sri:int = 0; sri < selIdxs.length; sri++)
							{
								var sIdx:int = int(selIdxs[sri]);
								var sPts:Array = shsAll[sIdx].pts as Array;
								var copyPts:Array = [];
								for (var ri:int = 0; ri < sPts.length; ri++)
									copyPts.push({ x: Number(sPts[ri].x), y: Number(sPts[ri].y) });
								m_resizeOrigMap[sIdx] = copyPts;
							}
							showToast(selIdxs.length > 1 ? ("Resizing " + selIdxs.length + " shapes (hold Shift to lock aspect)") : "Resizing shape (hold Shift to lock aspect)");
							redrawCanvas();
							return;
						}
					}
				}

				// 2. Shift+Click toggles shapes in/out of multi-selection!
				if (e.shiftKey)
				{
					var hitSh:int = hitTestShapeIndex(sx, sy);
					if (hitSh >= 0)
					{
						var nextSel:Array = selectedShapeIndices();
						var posIn:int = nextSel.indexOf(hitSh);
						if (posIn >= 0) nextSel.splice(posIn, 1);
						else nextSel.push(hitSh);
						if (nextSel.length > 0)
						{
							m_selKind = "shape";
							m_selShapes = nextSel;
							m_selIdx = int(nextSel[nextSel.length - 1]);
							switchDock("shape");
							showToast(nextSel.length + " shapes selected — drag to move or grab box handles to resize!");
						}
						else
						{
							clearSelection();
						}
						refreshAll();
						return;
					}
				}

				// 3. Clicking an ALREADY-selected shape in a multi-select group moves the whole group!
				if (selIdxs.length > 1)
				{
					var hitInGroup:int = hitTestShapeIndex(sx, sy);
					if (hitInGroup >= 0 && selIdxs.indexOf(hitInGroup) >= 0)
					{
						pushUndo();
						m_moveDrag = true;
						m_moveLastSx = sx; m_moveLastSy = sy;
						showToast("Moving " + selIdxs.length + " selected shapes...");
						redrawCanvas();
						return;
					}
				}

				// 4. Normal single-object pick OR drag marquee box on empty space for easy multi-select!
				if (pickObjectAt(sx, sy))
				{
					if (m_selKind == "shape") m_selShapes = [m_selIdx];
					else m_selShapes = [];
					pushUndo();
					m_moveDrag = true;
					m_moveLastSx = sx; m_moveLastSy = sy;
					if (m_selKind == "target") switchDock("target");
					else if (m_selKind == "shape") switchDock("shape");
					if (m_selKind == "shape")
						showToast("Shape #" + (m_selIdx + 1) + ": drag=move • squares=resize • dots=edit pts • Shift/drag empty=multi-select");
					else
						showToast("Selected " + m_selKind + " #" + (m_selIdx + 1) + " — drag to move");
				}
				else
				{
					// Start Flash-style marquee drag box on empty canvas!
					m_marqueeActive = true;
					m_marqueeX0 = m_marqueeX1 = mx;
					m_marqueeY0 = m_marqueeY1 = my;
				}
				refreshAll();
			}
			else if (m_tool == T_ERASE)
			{
				if (pickObjectAt(sx, sy))
				{
					onDeleteSelected();
				}
			}
			else if (m_tool == T_BOX || m_tool == T_CIRCLE || m_tool == T_PLAT)
			{
				m_dragging = true;
				m_dragX0 = m_dragX1 = sx; m_dragY0 = m_dragY1 = sy;
			}
			else if (m_tool == T_FREE)
			{
				m_freePts = [{ x: sx, y: sy }];
				m_dragging = true;
			}
			else if (m_tool == T_POLY)
			{
				if (m_polyPts.length >= 3)
				{
					var dx:Number = sx - Number(m_polyPts[0].x);
					var dy:Number = sy - Number(m_polyPts[0].y);
					if (dx * dx + dy * dy <= 225) { onClosePoly(); return; }
				}
				m_polyPts.push({ x: sx, y: sy });
				m_closePolyBtn.visible = m_polyPts.length >= 3;
				showToast("Poly: " + m_polyPts.length + " pts (click green dot or FINISH POLY)");
				redrawCanvas();
			}
			else if (m_tool == T_LEDGE_L || m_tool == T_LEDGE_R)
			{
				pushUndo();
				(m_doc.ledges as Array).push({ x: sx, y: sy, right: (m_tool == T_LEDGE_R) });
				m_selKind = "ledge"; m_selIdx = (m_doc.ledges as Array).length - 1;
				showToast("Placed Ledge " + (m_tool == T_LEDGE_R ? "R" : "L"));
				refreshAll();
			}
			else if (m_tool == T_SPAWN)
			{
				pushUndo();
				var sp:Array = m_doc.spawns as Array;
				if (sp.length >= 4) sp.shift();
				sp.push({ x: sx, y: sy });
				m_selKind = "spawn"; m_selIdx = sp.length - 1;
				showToast("Placed Spawn P" + sp.length);
				refreshAll();
			}
			else if (m_tool == T_BEACON)
			{
				pushUndo();
				(m_doc.beacons as Array).push({ x: sx, y: sy });
				m_selKind = "beacon"; m_selIdx = (m_doc.beacons as Array).length - 1;
				showToast("Placed CPU Recovery Beacon");
				refreshAll();
			}
			else if (m_tool == T_TARGET)
			{
				pushUndo();
				if (!(m_doc.targets is Array)) m_doc.targets = [];
				m_doc.targetTest = true;
				m_layerVis.targets = true;
				(m_doc.targets as Array).push({ x: sx, y: sy, r: 18, moveMode: "off", moveAmp: 65, moveSpeed: 1.2 });
				m_selKind = "target"; m_selIdx = (m_doc.targets as Array).length - 1;
				switchDock("target");
				showToast("Placed Target #" + (m_selIdx + 1) + " (Target Test ON!)");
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

			if (m_marqueeActive)
			{
				m_marqueeX1 = m_canvas.mouseX;
				m_marqueeY1 = m_canvas.mouseY;
				redrawCanvas();
				return;
			}

			if (m_vertexDragIdx >= 0 && m_selKind == "shape")
			{
				var vSh:Object = selectedShape();
				if (vSh && vSh.pts is Array && m_vertexDragIdx < (vSh.pts as Array).length)
				{
					vSh.pts[m_vertexDragIdx].x = sx;
					vSh.pts[m_vertexDragIdx].y = sy;
					redrawCanvas();
				}
				return;
			}

			if (m_resizeHandle != "" && m_resizeOrigMap && m_resizeOrigBox && m_selKind == "shape")
			{
				var ob:Object = m_resizeOrigBox;
				var nx0:Number = Number(ob.minX);
				var nx1:Number = Number(ob.maxX);
				var ny0:Number = Number(ob.minY);
				var ny1:Number = Number(ob.maxY);
				var minW:Number = 16;
				var minH:Number = 12;
				if (m_resizeHandle.indexOf("w") >= 0) nx0 = Math.min(nx1 - minW, sx);
				if (m_resizeHandle.indexOf("e") >= 0) nx1 = Math.max(nx0 + minW, sx);
				if (m_resizeHandle.indexOf("n") >= 0) ny0 = Math.min(ny1 - minH, sy);
				if (m_resizeHandle.indexOf("s") >= 0) ny1 = Math.max(ny0 + minH, sy);

				var ow:Number = Number(ob.maxX) - Number(ob.minX);
				var oh:Number = Number(ob.maxY) - Number(ob.minY);

				// Shift + corner handle = lock aspect ratio (Flash style!)
				if (e.shiftKey && m_resizeHandle.length == 2 && ow > 1 && oh > 1)
				{
					var aspect:Number = ow / oh;
					var candW:Number = nx1 - nx0;
					var candH:Number = ny1 - ny0;
					if (candW / aspect > candH)
					{
						var lockedH:Number = Math.max(minH, candW / aspect);
						if (m_resizeHandle.indexOf("n") >= 0) ny0 = ny1 - lockedH;
						else ny1 = ny0 + lockedH;
					}
					else
					{
						var lockedW:Number = Math.max(minW, candH * aspect);
						if (m_resizeHandle.indexOf("w") >= 0) nx0 = nx1 - lockedW;
						else nx1 = nx0 + lockedW;
					}
				}

				var nw:Number = nx1 - nx0;
				var nh:Number = ny1 - ny0;
				var shsR:Array = m_doc.shapes as Array;
				for (var keyStr:String in m_resizeOrigMap)
				{
					var sIdxR:int = int(keyStr);
					var origArr:Array = m_resizeOrigMap[keyStr] as Array;
					if (sIdxR < 0 || sIdxR >= shsR.length || !origArr) continue;
					var rpts:Array = shsR[sIdxR].pts as Array;
					if (!rpts || rpts.length != origArr.length) continue;
					for (var k:int = 0; k < rpts.length; k++)
					{
						var op:Object = origArr[k];
						var tx:Number = (ow > 0.01) ? ((Number(op.x) - Number(ob.minX)) / ow) : 0.5;
						var ty:Number = (oh > 0.01) ? ((Number(op.y) - Number(ob.minY)) / oh) : 0.5;
						rpts[k].x = Math.round((nx0 + tx * nw) / 4) * 4;
						rpts[k].y = Math.round((ny0 + ty * nh) / 4) * 4;
					}
				}
				redrawCanvas();
				return;
			}

			if (m_moveDrag && m_selIdx >= 0)
			{
				var mx:Number = sx - m_moveLastSx;
				var my:Number = sy - m_moveLastSy;
				if (mx != 0 || my != 0)
				{
					m_moveLastSx = sx; m_moveLastSy = sy;
					if (m_selKind == "shape")
					{
						var mvIdxs:Array = selectedShapeIndices();
						var shsM:Array = m_doc.shapes as Array;
						for (var smi:int = 0; smi < mvIdxs.length; smi++)
						{
							var pts:Array = shsM[int(mvIdxs[smi])].pts as Array;
							for (var i:int = 0; i < pts.length; i++) { pts[i].x += mx; pts[i].y += my; }
						}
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
			if (m_tool == T_FREE && m_freePts.length > 0)
			{
				var last:Object = m_freePts[m_freePts.length - 1];
				var ddx:Number = sx - Number(last.x);
				var ddy:Number = sy - Number(last.y);
				if (ddx * ddx + ddy * ddy >= 400 && m_freePts.length < 32)
				{
					m_freePts.push({ x: sx, y: sy });
					redrawCanvas();
				}
				return;
			}
			m_dragX1 = sx; m_dragY1 = sy;
			redrawCanvas();
		}

		private function onCanvasUp(e:MouseEvent) : void
		{
			if (m_preview3D) { m_orbDrag = false; return; }
			if (m_marqueeActive)
			{
				m_marqueeActive = false;
				var mqx0:Number = Math.min(m_marqueeX0, m_marqueeX1);
				var mqx1:Number = Math.max(m_marqueeX0, m_marqueeX1);
				var mqy0:Number = Math.min(m_marqueeY0, m_marqueeY1);
				var mqy1:Number = Math.max(m_marqueeY0, m_marqueeY1);
				if (mqx1 - mqx0 >= 6 || mqy1 - mqy0 >= 6)
				{
					var picked:Array = e.shiftKey ? selectedShapeIndices() : [];
					var shsQ:Array = m_doc.shapes as Array;
					for (var qi:int = 0; qi < shsQ.length; qi++)
					{
						var layQ:String = String(shsQ[qi].layer || "play");
						if (!m_layerVis[layQ]) continue;
						var ptsQ:Array = shsQ[qi].pts as Array;
						if (!ptsQ || ptsQ.length < 3) continue;
						var bq:Object = shapeBounds(ptsQ);
						var sx0q:Number = s2cx(bq.minX), sx1q:Number = s2cx(bq.maxX);
						var sy0q:Number = s2cy(bq.minY), sy1q:Number = s2cy(bq.maxY);
						if (sx1q >= mqx0 && sx0q <= mqx1 && sy1q >= mqy0 && sy0q <= mqy1)
						{
							if (picked.indexOf(qi) < 0) picked.push(qi);
						}
					}
					if (picked.length > 0)
					{
						m_selKind = "shape";
						m_selShapes = picked;
						m_selIdx = int(picked[picked.length - 1]);
						switchDock("shape");
						showToast("Selected " + picked.length + (picked.length == 1 ? " shape" : " shapes — drag to move or grab handles to resize!"));
					}
					else if (!e.shiftKey)
					{
						clearSelection();
					}
				}
				refreshAll();
				return;
			}
			if (m_vertexDragIdx >= 0 || m_resizeHandle != "")
			{
				m_vertexDragIdx = -1;
				m_resizeHandle = "";
				m_resizeOrigMap = null;
				m_resizeOrigBox = null;
				refreshAll();
				return;
			}
			if (m_moveDrag) { m_moveDrag = false; refreshAll(); return; }
			if (!m_dragging) return;
			m_dragging = false;

			var layer:String = LAYERS[m_layerIdx];
			var mat:String = MATS[m_matIdx];
			var col:uint = m_activeColor;

			if (m_tool == T_FREE)
			{
				if (m_freePts.length >= 3)
				{
					pushUndo();
					(m_doc.shapes as Array).push({
						layer: layer, kind: "solid", mat: mat, color: col, outline: m_outlineOn,
						texFile: m_customTexFile, texMode: m_customTexMode, texFaces: m_customTexFaces,
						texFit: m_customTexFit, texTint: m_customTexTint,
						moveMode: "off", moveAmp: 90, moveSpeed: 0.9,
						pts: m_freePts.slice()
					});
					m_selKind = "shape"; m_selIdx = (m_doc.shapes as Array).length - 1;
				}
				m_freePts = [];
				refreshAll();
				return;
			}

			var x0:Number = Math.min(m_dragX0, m_dragX1);
			var x1:Number = Math.max(m_dragX0, m_dragX1);
			var y0:Number = Math.min(m_dragY0, m_dragY1);
			var y1:Number = Math.max(m_dragY0, m_dragY1);
			if (x1 - x0 < 12) return;

			pushUndo();
			if (m_tool == T_BOX)
			{
				(m_doc.shapes as Array).push(makeRectShape(x0, y0, x1, Math.max(y0 + 16, y1), layer, "solid", mat, col, m_outlineOn));
			}
			else if (m_tool == T_PLAT)
			{
				(m_doc.shapes as Array).push(makeRectShape(x0, y0, x1, Math.max(y0 + 14, y1), layer, "plat", mat, col, m_outlineOn));
			}
			else if (m_tool == T_CIRCLE)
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
					layer: layer, kind: "solid", mat: mat, color: col, outline: m_outlineOn,
					texFile: m_customTexFile, texMode: m_customTexMode, texFaces: m_customTexFaces,
					texFit: m_customTexFit, texTint: m_customTexTint,
					moveMode: "off", moveAmp: 90, moveSpeed: 0.9, pts: cpts
				});
			}
			setSingleShapeSelection((m_doc.shapes as Array).length - 1);
			refreshAll();
		}

		private function onClosePoly() : void
		{
			if (m_polyPts.length >= 3)
			{
				pushUndo();
				(m_doc.shapes as Array).push({
					layer: LAYERS[m_layerIdx], kind: "solid",
					mat: MATS[m_matIdx], color: m_activeColor,
					outline: m_outlineOn,
					texFile: m_customTexFile, texMode: m_customTexMode, texFaces: m_customTexFaces,
					texFit: m_customTexFit, texTint: m_customTexTint,
					moveMode: "off", moveAmp: 90, moveSpeed: 0.9,
					pts: m_polyPts.slice()
				});
				setSingleShapeSelection((m_doc.shapes as Array).length - 1);
			}
			m_polyPts = [];
			m_closePolyBtn.visible = false;
			refreshAll();
		}

		// =========================================================================
		// 5. SHAPE / TARGET / STAGE ACTIONS
		// =========================================================================
		private function selectedShape() : Object
		{
			if (m_selKind == "shape" && m_selIdx >= 0 && m_selIdx < (m_doc.shapes as Array).length) return m_doc.shapes[m_selIdx];
			return null;
		}
		private function selectedTarget() : Object
		{
			if (m_selKind == "target" && m_doc.targets && m_selIdx >= 0 && m_selIdx < (m_doc.targets as Array).length) return m_doc.targets[m_selIdx];
			return null;
		}

		private function onCopySelected() : void
		{
			closeFlyouts();
			var cIdxs:Array = selectedShapeIndices();
			if (cIdxs.length > 0)
			{
				pushUndo();
				var newSel:Array = [];
				var shsC:Array = m_doc.shapes as Array;
				for (var ci2:int = 0; ci2 < cIdxs.length; ci2++)
				{
					var copy:Object = JSON.parse(JSON.stringify(shsC[int(cIdxs[ci2])]));
					var pts:Array = copy.pts as Array;
					for (var i:int = 0; i < pts.length; i++) { pts[i].x += 20; pts[i].y -= 20; }
					shsC.push(copy);
					newSel.push(shsC.length - 1);
				}
				m_selKind = "shape";
				m_selShapes = newSel;
				m_selIdx = int(newSel[newSel.length - 1]);
				showToast("Duplicated " + newSel.length + (newSel.length == 1 ? " shape" : " shapes"));
				refreshAll();
			}
			else if (m_selKind == "ledge" && m_selIdx >= 0 && m_selIdx < (m_doc.ledges as Array).length)
			{
				pushUndo();
				var lg:Object = m_doc.ledges[m_selIdx];
				(m_doc.ledges as Array).push({ x: lg.x + 20, y: lg.y, right: lg.right });
				m_selIdx = (m_doc.ledges as Array).length - 1;
				showToast("Duplicated ledge");
				refreshAll();
			}
			else if (m_selKind == "target" && m_doc.targets && m_selIdx >= 0 && m_selIdx < (m_doc.targets as Array).length)
			{
				pushUndo();
				var tgC:Object = JSON.parse(JSON.stringify(m_doc.targets[m_selIdx]));
				tgC.x = Number(tgC.x) + 32; tgC.y = Number(tgC.y) - 24;
				(m_doc.targets as Array).push(tgC);
				m_selIdx = (m_doc.targets as Array).length - 1;
				showToast("Duplicated target #" + (m_selIdx + 1));
				refreshAll();
			}
			else
			{
				showToast("Select a shape, ledge, or target to Copy");
			}
		}

		private function onDeleteSelected() : void
		{
			var dIdxs:Array = selectedShapeIndices();
			if (dIdxs.length > 0)
			{
				pushUndo();
				dIdxs.sort(Array.NUMERIC | Array.DESCENDING);
				for (var di:int = 0; di < dIdxs.length; di++) (m_doc.shapes as Array).splice(int(dIdxs[di]), 1);
				clearSelection();
				showToast("Deleted " + dIdxs.length + (dIdxs.length == 1 ? " shape" : " shapes"));
				refreshAll();
				return;
			}
			if (m_selIdx < 0) { showToast("Select an object first to Delete"); return; }
			pushUndo();
			if (m_selKind == "ledge" && m_selIdx < (m_doc.ledges as Array).length) (m_doc.ledges as Array).splice(m_selIdx, 1);
			else if (m_selKind == "spawn" && m_selIdx < (m_doc.spawns as Array).length) (m_doc.spawns as Array).splice(m_selIdx, 1);
			else if (m_selKind == "beacon" && m_selIdx < (m_doc.beacons as Array).length) (m_doc.beacons as Array).splice(m_selIdx, 1);
			else if (m_selKind == "target" && m_doc.targets && m_selIdx < (m_doc.targets as Array).length) (m_doc.targets as Array).splice(m_selIdx, 1);
			clearSelection();
			showToast("Deleted selected object");
			refreshAll();
		}

		private function onClear() : void
		{
			pushUndo();
			m_doc.shapes = []; m_doc.ledges = []; m_doc.spawns = []; m_doc.beacons = []; m_doc.targets = []; m_polyPts = [];
			clearSelection();
			showToast("Cleared stage canvas");
			refreshAll();
		}

		private function onPropToggleKind() : void
		{
			var idxs:Array = selectedShapeIndices();
			if (idxs.length == 0) { showToast("Select a shape to toggle Solid / Pass-Thru"); return; }
			pushUndo();
			var firstKind:String = String(m_doc.shapes[int(idxs[0])].kind || "solid");
			var nextKind:String = (firstKind == "plat") ? "solid" : "plat";
			for (var i:int = 0; i < idxs.length; i++) m_doc.shapes[int(idxs[i])].kind = nextKind;
			showToast("Collision -> " + (nextKind == "plat" ? "Pass-Thru Platform" : "Solid Terrain"));
			refreshAll();
		}

		private function onToggleOutlineOrSel() : void
		{
			var idxs:Array = selectedShapeIndices();
			if (idxs.length > 0)
			{
				pushUndo();
				var nextOut:Boolean = (m_doc.shapes[int(idxs[0])].outline === false);
				for (var i:int = 0; i < idxs.length; i++) m_doc.shapes[int(idxs[i])].outline = nextOut;
				m_outlineOn = nextOut;
			}
			else
			{
				m_outlineOn = !m_outlineOn;
			}
			refreshAll();
		}

		private function onPropCycleMove() : void
		{
			var idxs:Array = selectedShapeIndices();
			if (idxs.length > 0)
			{
				pushUndo();
				var curM:int = MOVE_MODES.indexOf(String(m_doc.shapes[int(idxs[0])].moveMode || "off"));
				var nextM:String = MOVE_MODES[(curM + 1) % MOVE_MODES.length];
				for (var k:int = 0; k < idxs.length; k++)
				{
					var shM:Object = m_doc.shapes[int(idxs[k])];
					shM.moveMode = nextM;
					if (!shM.moveAmp) shM.moveAmp = 80;
					if (!shM.moveSpeed) shM.moveSpeed = 1.0;
				}
				showToast("Move -> " + MOVE_LABELS[(curM + 1) % MOVE_MODES.length]);
				refreshAll();
				return;
			}
			var o:Object = selectedTarget();
			if (!o) { showToast("Select a shape or target first!"); return; }
			pushUndo();
			var i:int = MOVE_MODES.indexOf(String(o.moveMode || "off"));
			o.moveMode = MOVE_MODES[(i + 1) % MOVE_MODES.length];
			if (!o.moveAmp) o.moveAmp = 80;
			if (!o.moveSpeed) o.moveSpeed = 1.0;
			showToast("Move -> " + MOVE_LABELS[(i + 1) % MOVE_MODES.length]);
			refreshAll();
		}

		private function adjustPropAmp(delta:Number) : void
		{
			var sh:Object = selectedShape() || selectedTarget(); if (!sh) return;
			sh.moveAmp = Math.max(20, Math.min(340, Number(sh.moveAmp || 90) + delta));
			if (sh.moveAmp >= 340) sh.moveAmp = 40;
			showToast("Move Dist -> " + sh.moveAmp + "px");
			refreshAll();
		}

		private function adjustPropSpd(delta:Number) : void
		{
			var sh:Object = selectedShape() || selectedTarget(); if (!sh) return;
			sh.moveSpeed = Math.round(Math.max(0.2, Math.min(3.0, Number(sh.moveSpeed || 0.9) + delta)) * 10) / 10;
			if (sh.moveSpeed >= 3.0) sh.moveSpeed = 0.4;
			showToast("Move Speed -> " + Number(sh.moveSpeed).toFixed(1));
			refreshAll();
		}

		private function onMatPick(idx:int) : void
		{
			m_matIdx = idx;
			var idxs:Array = selectedShapeIndices();
			if (idxs.length > 0)
			{
				pushUndo();
				for (var i:int = 0; i < idxs.length; i++) m_doc.shapes[int(idxs[i])].mat = MATS[idx];
			}
			showToast("Material -> " + MAT_LABELS[idx]);
			refreshAll();
		}

		private function onColorPick(idx:int) : void
		{
			m_colorIdx = idx;
			m_activeColor = uint(SWATCHES[idx]);
			var idxs:Array = selectedShapeIndices();
			if (idxs.length > 0)
			{
				pushUndo();
				for (var i:int = 0; i < idxs.length; i++) m_doc.shapes[int(idxs[i])].color = m_activeColor;
			}
			refreshAll();
		}

		private function openShapeColorWheel() : void
		{
			var sh:Object = selectedShape();
			var startCol:uint = sh ? uint(sh.color) : m_activeColor;
			openColorWheelModal(startCol, "SHAPE COLOR WHEEL", function(picked:uint):void
			{
				m_activeColor = picked;
				var idx:int = SWATCHES.indexOf(picked);
				if (idx >= 0) m_colorIdx = idx;
				var idxs:Array = selectedShapeIndices();
				if (idxs.length > 0)
				{
					pushUndo();
					for (var i:int = 0; i < idxs.length; i++) m_doc.shapes[int(idxs[i])].color = picked;
				}
				showToast("Color -> #" + hex6(picked));
				refreshAll();
			});
		}

		private function setStageMode(m:String) : void
		{
			m_doc.mode = m;
			if (m == "2d" && m_preview3D) { m_preview3D = false; m_badgeLayer.visible = true; destroyPreview3D(); }
			showToast("Stage Mode -> " + m.toUpperCase());
			refreshAll();
		}

		private function switchDock(tab:String) : void
		{
			m_dockTab = tab;
			m_dockPaneShape.visible = (tab == "shape");
			m_dockPaneTarget.visible = (tab == "target");
			paintDockTab(m_dockTabShape, tab == "shape");
			paintDockTab(m_dockTabTarget, tab == "target");
			if (tab == "target") rebuildTargetOrbRow();
		}

		private function onCycleStageSize() : void
		{
			pushUndo();
			m_doc.size = (int(m_doc.size) + 1) % SIZE_NAMES.length;
			var b:Object = StageBuilderPresets.sizeBounds(int(m_doc.size));
			m_doc.camBounds = b.camBounds;
			m_doc.deathBounds = b.deathBounds;
			m_doc.smashBallBounds = b.smashBallBounds;
			m_doc.itemBounds = b.itemBounds;
			showToast("Stage Size -> " + b.name + " (" + b.camBounds.w + "x" + b.camBounds.h + ")");
			refreshAll();
			if (m_activeModal == "settings") openSettingsModal();
		}

		private function onCycleQuickBgColor() : void
		{
			pushUndo();
			var idx:int = BG_SWATCHES.indexOf(uint(m_doc.bgColor));
			m_doc.bgColor = uint(BG_SWATCHES[(idx + 1) % BG_SWATCHES.length]);
			showToast("Sky Backdrop changed");
			refreshAll();
		}

		private function onToggleTargetTestMode() : void
		{
			pushUndo();
			m_doc.targetTest = !Boolean(m_doc.targetTest);
			if (m_doc.targetTest && (!m_doc.targets || (m_doc.targets as Array).length == 0))
			{
				m_doc.targets = [
					{ x: -160, y: -40, r: 18, moveMode: "off", moveAmp: 60, moveSpeed: 1.0 },
					{ x: 0, y: -120, r: 18, moveMode: "horiz", moveAmp: 70, moveSpeed: 1.2 },
					{ x: 160, y: -40, r: 18, moveMode: "off", moveAmp: 60, moveSpeed: 1.0 }
				];
			}
			showToast(m_doc.targetTest ? "Target Test ON (appears in Target Test Menu only!)" : "Target Test OFF (standard VS Stage)");
			refreshAll();
		}

		private function onQuickAddTarget() : void
		{
			pushUndo();
			if (!(m_doc.targets is Array)) m_doc.targets = [];
			m_doc.targetTest = true;
			m_layerVis.targets = true;
			var tx:Number = Math.round(((Math.random() - 0.5) * 340) / 4) * 4;
			var ty:Number = Math.round((-20 - Math.random() * 140) / 4) * 4;
			(m_doc.targets as Array).push({ x: tx, y: ty, r: 18, moveMode: "off", moveAmp: 65, moveSpeed: 1.2 });
			m_selKind = "target"; m_selIdx = (m_doc.targets as Array).length - 1;
			showToast("Added Target #" + (m_selIdx + 1));
			refreshAll();
		}

		private function onDeleteOrLastTarget() : void
		{
			if (m_selKind == "target" && m_selIdx >= 0) { onDeleteSelected(); return; }
			var tgs:Array = m_doc.targets as Array;
			if (tgs && tgs.length > 0)
			{
				pushUndo();
				tgs.pop();
				showToast("Removed last target");
				refreshAll();
			}
		}

		private function onAutoGenBeacons() : void
		{
			pushUndo();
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
			showToast("Generated " + bcs.length + " CPU recovery beacons!");
			refreshAll();
		}

		private function adjustActiveBound(dw:Number, dh:Number, dy:Number) : void
		{
			var r:Object = m_doc[BOUND_KEYS[m_activeBoundIdx]];
			if (!r) return;
			pushUndo();
			var nw:Number = Math.max(80, Number(r.w) + dw);
			var nh:Number = Math.max(16, Number(r.h) + dh);
			r.x = Number(r.x) - (nw - Number(r.w)) * 0.5;
			r.y = Number(r.y) - (nh - Number(r.h)) * 0.5 + dy;
			r.w = nw; r.h = nh;
			refreshAll();
			if (m_activeModal == "settings") openSettingsModal();
		}

		// =========================================================================
		// 6. TEXTURE PREVIEW LOADER + LIVE 3D ORBIT PREVIEW
		// =========================================================================
		private function getTexBitmapData(relFile:String) : BitmapData
		{
			if (!relFile) return null;
			var stageId:String = StageBuilderExporter.sanitizeId(m_nameInput ? m_nameInput.text : String(m_doc.id || "Custom_Stage"));
			var key:String = stageId + "/" + relFile;
			if (m_texCache[key] is BitmapData) return m_texCache[key] as BitmapData;
			if (m_texPending[key]) return null;
			m_texPending[key] = true;
			try
			{
				var f:File = StageBuilderExporter.appDir().resolvePath("expansions/stages/" + stageId + "/assets/" + relFile);
				if (!f.exists) return null;
				var ldr:Loader = new Loader();
				ldr.contentLoaderInfo.addEventListener(Event.COMPLETE, function(ev:Event):void
				{
					try
					{
						var bmp:Bitmap = ldr.content as Bitmap;
						if (bmp && bmp.bitmapData)
						{
							m_texCache[key] = bmp.bitmapData.clone();
							redrawCanvas();
							if (m_activeModal == "tex") openTexModal();
						}
					}
					catch (eL:*) {}
				});
				ldr.load(new URLRequest(f.url));
			}
			catch (e:*) {}
			return null;
		}

		private function onTogglePreview3D() : void
		{
			closeFlyouts();
			if (m_doc.mode == "2d") { showToast("Switch mode to 3D to use 3D Orbit Preview"); return; }
			m_preview3D = !m_preview3D;
			m_badgeLayer.visible = !m_preview3D;
			if (m_preview3D)
			{
				initPreview3D();
				showToast("3D Orbit Preview — Drag canvas to inspect your real 3D stage!");
			}
			else
			{
				destroyPreview3D();
				showToast("Returned to Blueprint Edit");
			}
			refreshAll();
		}

		private function initPreview3D() : void
		{
			destroyPreview3D();
			if (!m_m3dCls || !("createBlankScene" in m_m3dCls)) return;
			try
			{
				m_m3dHandle = int(m_m3dCls.createBlankScene(640, 270));
				if (m_m3dHandle <= 0) return;
				m_m3dBmd = new BitmapData(640, 270, true, 0);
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
			var stageId:String = StageBuilderExporter.sanitizeId(m_nameInput ? m_nameInput.text : String(m_doc.id || "Custom_Stage"));
			var baseDir:String = "expansions/stages/" + stageId + "/";
			for (var i:int = 0; i < shs.length; i++)
			{
				var sh:Object = shs[i];
				var pts:Array = sh.pts as Array;
				if (!pts || pts.length < 3) continue;
				var layer:String = String(sh.layer || "play");
				if (!m_layerVis[layer]) continue;
				var hasTex:Boolean = Boolean(sh.texFile && String(sh.texFile).length > 0);
				var texMode:String = hasTex ? String(sh.texMode || "faces3d") : "";
				if (hasTex && texMode == "replace") continue;
				var kind:String = String(sh.kind || "solid");
				var mat:String = String(sh.mat || "squiggle");
				var col:uint = uint(sh.color);
				var outline:int = (layer == "bg" || layer == "fg") ? 0 : ((sh.outline === false) ? 0 : 1);
				var z0:Number = (layer == "bg") ? -300 : ((layer == "fg") ? 90 : (kind == "plat" ? -42 : -70));
				var z1:Number = (layer == "bg") ? -185 : ((layer == "fg") ? 170 : (kind == "plat" ? 42 : 70));
				var matSpec:String = mat;
				var resolvedTex:Boolean = false;
				if (hasTex && ("resolveNativePath" in m_m3dCls))
				{
					var np:String = String(m_m3dCls.resolveNativePath(baseDir + "assets/" + String(sh.texFile)) || "");
					if (np) { matSpec = "file:" + np; resolvedTex = true; }
				}
				var cr:Number = ((col >> 16) & 0xFF) / 255.0;
				var cg:Number = ((col >> 8) & 0xFF) / 255.0;
				var cb:Number = (col & 0xFF) / 255.0;
				if (resolvedTex)
				{
					if (sh.texTint !== true) { cr = 1; cg = 1; cb = 1; }
				}
				else if (mat != "squiggle" && mat != "solid" && mat != "glass" && mat != "ice") { cr = 1; cg = 1; cb = 1; }
				if (layer == "bg")
				{
					var bgLum:Number = cr * 0.299 + cg * 0.587 + cb * 0.114;
					cr = (cr * 0.65 + bgLum * 0.35) * 0.64;
					cg = (cg * 0.65 + bgLum * 0.35) * 0.68;
					cb = (cb * 0.65 + bgLum * 0.35) * 0.78;
				}
				var texFaces:String = resolvedTex ? ((texMode == "flat2d") ? "front" : String(sh.texFaces || "all")) : "all";
				var texFit:String = resolvedTex ? String(sh.texFit || "stretch") : "tile";
				var tok:Array = [];
				for (var pi:int = 0; pi < pts.length; pi++) tok.push(Number(pts[pi].x).toFixed(1) + "," + Number(pts[pi].y).toFixed(1));
				lines.push(matSpec + "|" + z0 + "|" + z1 + "|" + outline + "|" + cr.toFixed(3) + "," + cg.toFixed(3) + "," + cb.toFixed(3) + "|" + tok.join(";") + "|" + texFaces + "|" + texFit + "|" + mat);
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
			if (m_toastFrames > 0)
			{
				m_toastFrames--;
				if (m_toastFrames == 0) m_toastWrap.visible = false;
			}
			if (!m_preview3D || !m_m3dCls || m_m3dHandle <= 0 || !m_m3dBmd) return;
			m_animTime += 1.0 / 30.0;
			try
			{
				m_m3dCls.setAnimTime(m_m3dHandle, m_animTime);
				m_m3dCls.setOrbit(m_m3dHandle, m_orbYaw, m_orbPitch);
				var cb:Object = m_doc.camBounds;
				var vw3:Number = Math.max(580, (cb ? Number(cb.w) : 900) * 0.92);
				var vh3:Number = vw3 * (CANV_H / CANV_W);
				m_m3dCls.render(m_m3dHandle, m_m3dBmd, 0, -48, -469, vw3, vh3, 0.42, 28.0, 0.001, 0.001, 0.001, 1, 1, 1);
			}
			catch (err:*) {}
		}

		// =========================================================================
		// 7. MODALS: CUSTOM TEXTURE STUDIO, SETTINGS, PRESETS, STAGES, SHARE CODE
		// =========================================================================
		private function closeModals() : void
		{
			m_activeModal = "";
			m_modalOverlay.visible = false;
			while (m_modalOverlay.numChildren > 0) m_modalOverlay.removeChildAt(0);
		}

		private function beginModal(id:String, title:String, mw:Number, mh:Number) : Sprite
		{
			closeFlyouts();
			closeModals();
			m_activeModal = id;
			m_modalOverlay.visible = true;

			var bg:Sprite = new Sprite();
			bg.graphics.beginFill(COL_INK, 0.68);
			bg.graphics.drawRect(0, 0, 640, 360);
			bg.graphics.endFill();
			bg.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { closeModals(); });
			m_modalOverlay.addChild(bg);

			var card:Sprite = new Sprite();
			card.x = Math.round((640 - mw) * 0.5);
			card.y = Math.round((360 - mh) * 0.5);
			drawGradRect(card.graphics, 0, 0, mw, mh, [0x142852, 0x0B162E], [0, 255], 6);
			card.graphics.lineStyle(1.5, COL_METAL_HI, 1);
			card.graphics.drawRoundRect(0, 0, mw, mh, 6, 6);
			card.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); });
			m_modalOverlay.addChild(card);

			drawGradRect(card.graphics, 1, 1, mw - 2, 24, [0x21417D, 0x13274F], [0, 255], 5);
			var hTf:TextField = makeTf(title, 9.5, 0xFFFFFF, mw - 36, 16, true, "left");
			hTf.x = 10; hTf.y = 5; card.addChild(hTf);

			var xBtn:Sprite = makeDockPill("X", mw - 24, 4, 18, 17, false, closeModals);
			card.addChild(xBtn);
			return card;
		}

		// --- CUSTOM TEXTURE STUDIO MODAL (2D Flat / Replace Shape / 3D Faces!) ---
		private function openTexModal() : void
		{
			var sh:Object = selectedShape();
			var curFile:String = sh ? String(sh.texFile || "") : m_customTexFile;
			var curMode:String = sh ? String(sh.texMode || (m_doc.mode == "3d" ? "faces3d" : "flat2d")) : m_customTexMode;
			var curFaces:String = sh ? String(sh.texFaces || "all") : m_customTexFaces;
			var curFit:String = sh ? String(sh.texFit || "stretch") : m_customTexFit;
			var curTint:Boolean = sh ? Boolean(sh.texTint === true) : m_customTexTint;

			var card:Sprite = beginModal("tex", "CUSTOM TEXTURE STUDIO" + (sh ? (" — SHAPE #" + (m_selIdx + 1)) : " — NEW SHAPES"), 350, 232);

			// Live thumbnail preview box
			var prevBox:Sprite = new Sprite();
			prevBox.x = 12; prevBox.y = 34;
			prevBox.graphics.beginFill(0x0A1326, 1);
			prevBox.graphics.lineStyle(1, COL_METAL_HI, 1);
			prevBox.graphics.drawRoundRect(0, 0, 42, 42, 4, 4);
			prevBox.graphics.endFill();
			var tbmd:BitmapData = curFile ? getTexBitmapData(curFile) : null;
			if (tbmd)
			{
				var tbmp:Bitmap = new Bitmap(tbmd, "auto", true);
				tbmp.x = 2; tbmp.y = 2; tbmp.width = 38; tbmp.height = 38;
				prevBox.addChild(tbmp);
			}
			else
			{
				var pTf:TextField = makeTf("PNG", 8.5, COL_METAL_HI, 42, 16, true, "center");
				pTf.y = 13; prevBox.addChild(pTf);
			}
			card.addChild(prevBox);

			var statusTxt:String = curFile ? ("assets/" + curFile + (sh ? " (Applied to Shape #" + (m_selIdx + 1) + "!)" : " (Next shapes)")) : "No custom image yet — click Browse to upload & apply!";
			var stTf:TextField = makeTf(statusTxt, 8.5, 0xF8FAFC, 276, 16, true, "left");
			stTf.x = 62; stTf.y = 35; card.addChild(stTf);

			card.addChild(makeDockPill("+ Browse PNG / JPG...", 62, 54, 134, 21, true, onUploadTexture));
			card.addChild(makeDockPill("Clear Texture", 202, 54, 88, 21, false, function():void {
				m_customTexFile = "";
				if (sh) { pushUndo(); sh.texFile = ""; }
				showToast("Cleared custom texture");
				refreshAll();
				openTexModal();
			}));

			// 3 Texture Mode Cards: 2D Flat | Replace Shape | 3D Faces
			var mHdr:TextField = makeTf("TEXTURE MODE", 7.5, COL_MUTED, 140, 14, true, "left");
			mHdr.x = 12; mHdr.y = 83; card.addChild(mHdr);

			var modes:Array = [
				{ id: "flat2d", title: "2D FLAT", sub: "Clipped fill inside\nshape / front face" },
				{ id: "replace", title: "REPLACE SHAPE", sub: "PNG cutout sprite +\nshape hitbox" },
				{ id: "faces3d", title: "3D FACES", sub: "Wrap onto chosen\n3D block faces" }
			];
			for (var mi:int = 0; mi < 3; mi++)
			{
				var md:Object = modes[mi];
				var isAct:Boolean = (curMode == md.id);
				var mc:Sprite = new Sprite();
				mc.x = 12 + mi * 110; mc.y = 97; mc.buttonMode = true;
				mc.graphics.beginFill(isAct ? 0x1E468F : 0x0B162E, 1);
				mc.graphics.lineStyle(1.3, isAct ? COL_GOLD_HI : 0x3C629C, 1);
				mc.graphics.drawRoundRect(0, 0, 104, 42, 4, 4);
				mc.graphics.endFill();
				var mt1:TextField = makeTf(md.title, 8, 0xFFFFFF, 104, 14, true, "center");
				mt1.y = 4; mc.addChild(mt1);
				var mt2:TextField = makeTf(md.sub, 6.8, 0xA7C4EB, 100, 24, false, "center");
				mt2.x = 2; mt2.y = 17; mt2.multiline = true; mt2.wordWrap = true; mc.addChild(mt2);
				mc.addEventListener(MouseEvent.CLICK, (function(mid:String):Function {
					return function(e:MouseEvent):void
					{
						m_customTexMode = mid;
						if (sh) { pushUndo(); sh.texMode = mid; }
						refreshAll();
						openTexModal();
					};
				})(md.id));
				card.addChild(mc);
			}

			// 3D Face Selector (or Fit/Tint options)
			var fHdr:TextField = makeTf(curMode == "faces3d" ? "3D FACE TARGETING & UV" : "TEXTURE FIT & TINT", 7.5, COL_MUTED, 220, 14, true, "left");
			fHdr.x = 12; fHdr.y = 145; card.addChild(fHdr);

			if (curMode == "faces3d")
			{
				var faces:Array = [
					{ id: "all", lbl: "All Faces" },
					{ id: "front", lbl: "Front Only" },
					{ id: "top", lbl: "Top Deck" },
					{ id: "top_front", lbl: "Top + Front" }
				];
				for (var fi:int = 0; fi < 4; fi++)
				{
					var fc:Object = faces[fi];
					card.addChild(makeDockPill(fc.lbl, 12 + fi * 82, 160, 78, 19, curFaces == fc.id, (function(fid:String):Function {
						return function():void
						{
							m_customTexFaces = fid;
							if (sh) { pushUndo(); sh.texFaces = fid; }
							refreshAll();
							openTexModal();
						};
					})(fc.id)));
				}
			}

			var rowY:Number = (curMode == "faces3d") ? 185 : 162;
			card.addChild(makeDockPill("UV Fit: " + (curFit == "tile" ? "Tile Repeat" : "Stretch Fit"), 12, rowY, 126, 19, true, function():void {
				var nf:String = (curFit == "tile") ? "stretch" : "tile";
				m_customTexFit = nf;
				if (sh) { pushUndo(); sh.texFit = nf; }
				refreshAll();
				openTexModal();
			}));
			card.addChild(makeDockPill("Color Tint: " + (curTint ? "ON" : "OFF"), 144, rowY, 102, 19, curTint, function():void {
				var nt:Boolean = !curTint;
				m_customTexTint = nt;
				if (sh) { pushUndo(); sh.texTint = nt; }
				refreshAll();
				openTexModal();
			}));
			card.addChild(makeCcBtn("APPLY & CLOSE", 252, 204, 86, 21, 1, closeModals));
		}

		// --- STAGE SETTINGS, BG, BGM, FX & BOUNDS MODAL ---
		private function openSettingsModal() : void
		{
			var card:Sprite = beginModal("settings", "STAGE SETTINGS, BACKGROUNDS, BGM & BOUNDS", 420, 276);
			var szIdx:int = int(m_doc.size) % SIZE_NAMES.length;
			var cb:Object = m_doc.camBounds;

			// Row 1: Size + Stock Stage BG
			addSettingCell(card, 12, 32, 194, 44, "STAGE SIZE", SIZE_NAMES[szIdx] + " (" + Math.round(cb.w) + "x" + Math.round(cb.h) + ")", "Cycle Size >", onCycleStageSize);
			addSettingCell(card, 214, 32, 194, 44, "VANILLA STAGE BG", String(m_doc.stockBg || "None"), "Pick Stage BG...", function():void {
				closeModals();
				if (m_onPickStageBg != null) m_onPickStageBg();
			});

			// Row 2: BGM + FX / Hue
			addSettingCell(card, 12, 82, 194, 44, "STAGE MUSIC (BGM)", String(m_doc.bgm || "bgm_battlefield").replace("bgm_", ""), "Pick Jukebox...", function():void {
				closeModals();
				if (m_onPickBgm != null) m_onPickBgm();
			});
			addSettingCell(card, 214, 82, 194, 44, "FLOOR FX & HUE", FX_NAMES[int(m_doc.fxMode) % 4] + " • Hue: " + HUE_NAMES[int(m_doc.hueMode) % 4], "FX", function():void {
				m_doc.fxMode = (int(m_doc.fxMode) + 1) % 4;
				refreshAll(); openSettingsModal();
			}, "Hue", function():void {
				m_doc.hueMode = (int(m_doc.hueMode) + 1) % 4;
				refreshAll(); openSettingsModal();
			});

			// Row 3: Sky Color Swatches + Custom Color Wheel + BG Img/MP4 + 2D Layer Uploads
			var bHdr:TextField = makeTf("SKY COLOR & CUSTOM MEDIA", 7.5, COL_MUTED, 180, 14, true, "left");
			bHdr.x = 12; bHdr.y = 132; card.addChild(bHdr);
			for (var bi:int = 0; bi < BG_SWATCHES.length; bi++)
			{
				var bsw:Sprite = new Sprite();
				bsw.x = 12 + bi * 20; bsw.y = 147; bsw.buttonMode = true;
				var actB:Boolean = (uint(BG_SWATCHES[bi]) == uint(m_doc.bgColor));
				bsw.graphics.lineStyle(actB ? 1.8 : 1, actB ? COL_GOLD_HI : COL_INK, 1);
				bsw.graphics.beginFill(uint(BG_SWATCHES[bi]), 1);
				bsw.graphics.drawRoundRect(0, 0, 16, 17, 3, 3);
				bsw.graphics.endFill();
				bsw.addEventListener(MouseEvent.CLICK, (function(cHex:uint):Function {
					return function(e:MouseEvent):void { m_doc.bgColor = cHex; refreshAll(); openSettingsModal(); };
				})(uint(BG_SWATCHES[bi])));
				card.addChild(bsw);
			}
			card.addChild(makeDockPill("Wheel", 174, 146, 44, 19, BG_SWATCHES.indexOf(uint(m_doc.bgColor)) < 0, function():void {
				openColorWheelModal(uint(m_doc.bgColor), "SKY COLOR WHEEL", function(picked:uint):void {
					m_doc.bgColor = picked;
					refreshAll();
					openSettingsModal();
				});
			}));
			card.addChild(makeDockPill("+ BG Img/MP4", 222, 146, 78, 19, true, onUploadBg));
			card.addChild(makeDockPill("Clear BG", 304, 146, 50, 19, false, function():void {
				m_doc.stockBg = "None"; m_doc.bgImg = ""; m_doc.bgVideoFile = "";
				refreshAll(); openSettingsModal();
			}));
			card.addChild(makeDockPill("+2D Art", 358, 146, 50, 19, false, function():void { upload2dLayer("terrainImg", "terrain"); }));

			// Row 4: Bounds Tuner + Auto-Gen AI Beacons
			var zHdr:TextField = makeTf("BOUND ZONES & AI RECOVERY BEACONS", 7.5, COL_MUTED, 240, 14, true, "left");
			zHdr.x = 12; zHdr.y = 174; card.addChild(zHdr);

			var br:Object = m_doc[BOUND_KEYS[m_activeBoundIdx]];
			var brStr:String = BOUND_LABELS[m_activeBoundIdx] + ": " + (br ? (Math.round(br.w) + "x" + Math.round(br.h)) : "");
			card.addChild(makeDockPill("Zone: " + brStr, 12, 190, 152, 20, true, function():void {
				m_activeBoundIdx = (m_activeBoundIdx + 1) % BOUND_KEYS.length;
				refreshAll(); openSettingsModal();
			}));
			card.addChild(makeDockPill("W-", 168, 190, 34, 20, false, function():void { adjustActiveBound(-40, 0, 0); }));
			card.addChild(makeDockPill("W+", 205, 190, 34, 20, false, function():void { adjustActiveBound(40, 0, 0); }));
			card.addChild(makeDockPill("H-", 242, 190, 34, 20, false, function():void { adjustActiveBound(0, -30, 0); }));
			card.addChild(makeDockPill("H+", 279, 190, 34, 20, false, function():void { adjustActiveBound(0, 30, 0); }));
			card.addChild(makeDockPill("Y-", 316, 190, 32, 20, false, function():void { adjustActiveBound(0, 0, -20); }));
			card.addChild(makeDockPill("Y+", 351, 190, 32, 20, false, function():void { adjustActiveBound(0, 0, 20); }));

			var bCnt:int = m_doc.beacons ? (m_doc.beacons as Array).length : 0;
			card.addChild(makeDockPill("Auto-Gen AI Beacons (" + bCnt + ")", 12, 218, 168, 21, true, function():void {
				onAutoGenBeacons(); openSettingsModal();
			}));
			card.addChild(makeCcBtn("DONE", 336, 246, 72, 22, 1, closeModals));
		}

		private function addSettingCell(card:Sprite, cx:Number, cy:Number, cw:Number, ch:Number, k:String, val:String, b1Lbl:String, b1Cb:Function, b2Lbl:String = "", b2Cb:Function = null) : void
		{
			var box:Sprite = new Sprite();
			box.x = cx; box.y = cy;
			box.graphics.beginFill(0x081122, 1);
			box.graphics.lineStyle(1, 0x3C629C, 1);
			box.graphics.drawRoundRect(0, 0, cw, ch, 4, 4);
			box.graphics.endFill();
			var kTf:TextField = makeTf(k, 6.8, COL_MUTED, cw - 10, 12, true, "left");
			kTf.x = 6; kTf.y = 3; box.addChild(kTf);
			var vTf:TextField = makeTf(val, 8.2, 0xFFFFFF, cw - 82, 15, true, "left");
			vTf.x = 6; vTf.y = 17; box.addChild(vTf);
			if (b2Lbl && b2Cb != null)
			{
				box.addChild(makeDockPill(b1Lbl, cw - 76, 17, 34, 19, true, b1Cb));
				box.addChild(makeDockPill(b2Lbl, cw - 39, 17, 34, 19, false, b2Cb));
			}
			else
			{
				box.addChild(makeDockPill(b1Lbl, cw - 78, 17, 72, 19, true, b1Cb));
			}
			card.addChild(box);
		}

		// --- PRESETS MODAL ---
		private function openPresetsModal() : void
		{
			var card:Sprite = beginModal("presets", "STAGE PRESETS (STARTERS + 10 SHOWCASE 3D + XL + TARGET TEST)", 492, 286);
			var presets:Array = StageBuilderPresets.getPresetList();
			for (var i:int = 0; i < presets.length; i++)
			{
				var pr:Object = presets[i];
				var col:int = i % 2;
				var row:int = int(i / 2);
				var px:Number = 12 + col * 236;
				var py:Number = 32 + row * 34;
				var isRed:Boolean = (pr.tag == "Target Test");
				var isBlue:Boolean = (pr.tag == "Small Town" || pr.tag == "Big City" || pr.tag == "Metropolis");
				var btn:Sprite = makeDockPill(pr.name + "  [" + pr.tag + "]", px, py, 230, 27, isBlue, makePresetCb(pr), isRed);
				card.addChild(btn);
			}
		}

		private function makePresetCb(pr:Object) : Function
		{
			return function():void
			{
				pushUndo();
				m_doc = ensureDocDefaults(pr.build());
				m_nameInput.text = String(m_doc.name || "Custom Stage");
				clearSelection();
				closeModals();
				if (m_preview3D) uploadPreviewScene();
				showToast("Loaded Preset -> " + m_doc.name);
				refreshAll();
			};
		}

		// --- SAVED STAGES MODAL ---
		private function openStagesModal() : void
		{
			var card:Sprite = beginModal("stages", "SAVED STAGE BUILDER STAGES", 420, 266);
			card.addChild(makeCcBtn("+ NEW STAGE", 292, 3, 92, 19, 2, function():void {
				resetNewProject();
				m_nameInput.text = m_doc.name;
				closeModals();
				showToast("Started new blank 3D stage");
				refreshAll();
			}));

			var list:Array = StageBuilderExporter.listSavedStages();
			if (list.length == 0)
			{
				var emptyTf:TextField = makeTf("No saved stages yet. Build one and click SAVE!", 9.5, COL_MUTED, 390, 20, false, "center");
				emptyTf.x = 15; emptyTf.y = 60; card.addChild(emptyTf);
				return;
			}
			for (var i:int = 0; i < Math.min(8, list.length); i++)
			{
				var item:Object = list[i];
				var ry:Number = 32 + i * 28;
				var tagStr:String = (item.doc && item.doc.targetTest) ? " [TARGET TEST]" : (" [" + String(item.mode).toUpperCase() + "]");
				card.addChild(makeDockPill(item.name + tagStr, 12, ry, 336, 23, false, makeLoadCb(item.doc)));
				card.addChild(makeDockPill("Del", 354, ry, 54, 23, false, makeDelCb(item.id), true));
			}
		}

		private function makeLoadCb(d:Object) : Function
		{
			return function():void
			{
				m_doc = ensureDocDefaults(d);
				m_nameInput.text = String(m_doc.name || m_doc.id || "Custom Stage");
				m_undoStack = []; m_redoStack = [];
				clearSelection();
				closeModals();
				if (m_preview3D) uploadPreviewScene();
				showToast("Loaded " + m_doc.name);
				refreshAll();
			};
		}

		private function makeDelCb(id:String) : Function
		{
			return function():void
			{
				StageBuilderExporter.deleteStage(id);
				showToast("Deleted " + id);
				openStagesModal();
			};
		}

		// --- SHARE CODE MODAL (Copy & Paste in One Clean Dialog — never overwrites clipboard on open!) ---
		private function openShareChoiceModal() : void
		{
			var code:String = StageBuilderPresets.encodeStageCode(getCurrentDoc());
			var card:Sprite = beginModal("code", "STAGE SHARE CODE — COPY OR PASTE TO IMPORT", 460, 218);

			var box:Sprite = new Sprite();
			box.x = 12; box.y = 32;
			box.graphics.beginFill(0x060B17, 1);
			box.graphics.lineStyle(1, 0x4C75B3, 1);
			box.graphics.drawRoundRect(0, 0, 436, 138, 4, 4);
			box.graphics.endFill();
			card.addChild(box);

			m_codeInput = new TextField();
			m_codeInput.type = TextFieldType.INPUT;
			m_codeInput.multiline = true;
			m_codeInput.wordWrap = true;
			m_codeInput.defaultTextFormat = new TextFormat("_typewriter", 8.5, 0xF8FAFC, false);
			m_codeInput.x = 16; m_codeInput.y = 36; m_codeInput.width = 428; m_codeInput.height = 130;
			m_codeInput.text = code;
			card.addChild(m_codeInput);

			card.addChild(makeCcBtn("COPY CODE", 12, 180, 108, 24, 1, function():void {
				try { System.setClipboard(code); } catch (e2:*) {}
				m_codeInput.text = code;
				showToast("Copied Share Code to clipboard!");
			}));
			card.addChild(makeDockPill("Paste & Import", 126, 181, 114, 22, true, function():void {
				var clipStr:String = "";
				try
				{
					var cbCls:* = getDefinitionByName("flash.desktop.Clipboard");
					var cfCls:* = getDefinitionByName("flash.desktop.ClipboardFormats");
					if (cbCls && cfCls && cbCls["generalClipboard"])
					{
						var raw:* = cbCls["generalClipboard"]["getData"](cfCls["TEXT_FORMAT"]);
						if (raw) clipStr = String(raw);
					}
				}
				catch (eClip:*) {}
				if (clipStr && clipStr.indexOf("SSF2STAGE") >= 0)
				{
					m_codeInput.text = clipStr;
					var decC:Object = StageBuilderPresets.decodeStageCode(clipStr);
					if (decC)
					{
						pushUndo();
						m_doc = ensureDocDefaults(decC);
						m_nameInput.text = String(m_doc.name || "Imported Stage");
						clearSelection();
						closeModals();
						if (m_preview3D) uploadPreviewScene();
						showToast("Imported '" + m_doc.name + "' from clipboard!");
						refreshAll();
						return;
					}
				}
				m_codeInput.text = "";
				if (stage) stage.focus = m_codeInput;
				showToast("Box cleared — press Ctrl+V then click IMPORT CODE!");
			}));
			card.addChild(makeCcBtn("IMPORT CODE", 246, 180, 112, 24, 2, function():void {
				var decoded:Object = StageBuilderPresets.decodeStageCode(m_codeInput.text);
				if (!decoded) { showToast("Invalid code! Paste full SSF2STAGE1:... string."); return; }
				pushUndo();
				m_doc = ensureDocDefaults(decoded);
				m_nameInput.text = String(m_doc.name || "Imported Stage");
				clearSelection();
				closeModals();
				if (m_preview3D) uploadPreviewScene();
				showToast("Imported '" + m_doc.name + "'!");
				refreshAll();
			}));
			card.addChild(makeDockPill("Clear Box", 364, 181, 84, 22, false, function():void {
				m_codeInput.text = "";
				if (stage) stage.focus = m_codeInput;
			}));
		}

		// =========================================================================
		// 8. FILE BROWSERS, SAVE & TEST
		// =========================================================================
		private function onUploadTexture() : void
		{
			browseFile("Select Texture (PNG/JPG)", "*.png;*.jpg;*.jpeg", function(f:File):void
			{
				var id:String = StageBuilderExporter.sanitizeId(m_nameInput.text);
				var copied:String = StageBuilderExporter.copyAssetIntoStage(id, f, "tex");
				if (copied)
				{
					m_customTexFile = copied;
					var sh:Object = selectedShape();
					if (!sh && m_doc.shapes && (m_doc.shapes as Array).length > 0)
					{
						// Auto-apply to first play shape if none selected so user sees immediate feedback!
						m_selKind = "shape";
						m_selIdx = 0;
						sh = m_doc.shapes[0];
					}
					if (sh)
					{
						pushUndo();
						sh.texFile = copied;
						if (!sh.texMode) sh.texMode = (m_doc.mode == "3d") ? m_customTexMode : "flat2d";
						if (!sh.texFaces) sh.texFaces = m_customTexFaces;
						if (!sh.texFit) sh.texFit = m_customTexFit;
						if (sh.texTint === undefined) sh.texTint = m_customTexTint;
					}
					getTexBitmapData(copied);
					showToast("Applied texture: " + copied + " (" + m_customTexMode + ")");
					refreshAll();
					if (m_activeModal == "tex") openTexModal();
				}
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
					pushUndo();
					if (copied.indexOf(".mp4") >= 0) { m_doc.bgVideoFile = copied; m_doc.bgImg = ""; }
					else { m_doc.bgImg = copied; m_doc.bgVideoFile = ""; }
					m_doc.stockBg = "None";
					showToast("Uploaded BG -> assets/" + copied);
					refreshAll();
					if (m_activeModal == "settings") openSettingsModal();
				}
			});
		}

		private function upload2dLayer(field:String, prefix:String) : void
		{
			browseFile("Select 2D Layer PNG", "*.png;*.jpg;*.jpeg", function(f:File):void
			{
				var id:String = StageBuilderExporter.sanitizeId(m_nameInput.text);
				var copied:String = StageBuilderExporter.copyAssetIntoStage(id, f, prefix);
				if (copied)
				{
					pushUndo();
					m_doc[field] = copied;
					showToast("Uploaded 2D " + prefix + " -> " + copied);
				}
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
			catch (e:*) { showToast("File picker error: " + e); }
		}

		private function onSaveClicked() : void
		{
			m_doc.name = m_nameInput.text || "Custom Stage";
			m_doc.id = StageBuilderExporter.sanitizeId(m_doc.name);
			var res:Object = StageBuilderExporter.exportStage(m_doc);
			if (m_onSaved != null) m_onSaved();
			showToast((res && res.ok)
				? ("SAVED " + res.id + (m_doc.targetTest ? " -> Target Test!" : " -> Stage Select!"))
				: "Saved stage.json");
		}

		private function onTestClicked() : void
		{
			onSaveClicked();
			if (m_onTest != null) m_onTest(String(m_doc.id), m_doc);
		}

		// =========================================================================
		// 9. REFRESH UI & FULL-BLEED SCENIC CANVAS RENDERER
		// =========================================================================
		private function getTargetStyleObj() : Object
		{
			var cur:String = String(m_doc.targetStyle || "targettest");
			for (var i:int = 0; i < TARGET_STYLES.length; i++)
			{
				if (String(TARGET_STYLES[i].id) == cur) return TARGET_STYLES[i];
			}
			return TARGET_STYLES[0];
		}

		private function refreshAll() : void
		{
			// Top floating pills
			paintFloatPill(m_btn2D, m_doc.mode == "2d", false);
			paintFloatPill(m_btn3D, m_doc.mode != "2d", false);
			paintFloatPill(m_btnOrbit, false, m_preview3D);
			var szIdx:int = int(m_doc.size) % SIZE_NAMES.length;
			var cb:Object = m_doc.camBounds;
			m_sizePillTf.text = SIZE_NAMES[szIdx] + " " + Math.round(cb.w) + "x" + Math.round(cb.h);

			// Left rail highlight
			var isDraw:Boolean = (m_tool == T_BOX || m_tool == T_POLY || m_tool == T_CIRCLE || m_tool == T_PLAT || m_tool == T_FREE);
			var isPlace:Boolean = (m_tool == T_LEDGE_L || m_tool == T_LEDGE_R || m_tool == T_SPAWN || m_tool == T_BEACON || m_tool == T_TARGET);
			paintRailTool("select", m_tool == T_SELECT && m_openFlyout == "");
			paintRailTool("draw", isDraw || m_openFlyout == "draw");
			paintRailTool("erase", m_tool == T_ERASE);
			paintRailTool("place", isPlace || m_openFlyout == "place");
			paintRailTool("move", m_openFlyout == "move");
			paintRailTool("copy", false);
			paintRailTool("scale", m_showScaleGhost);

			// Right layer cards
			var curLay:String = LAYERS[m_layerIdx];
			var keys:Array = ["fg", "play", "bg", "targets"];
			for (var ki:int = 0; ki < keys.length; ki++)
			{
				var k:String = keys[ki];
				var isActL:Boolean = (k == "targets") ? (m_dockTab == "target") : (m_dockTab == "shape" && curLay == k);
				paintLayerCard(m_layerCards[k] as Sprite, isActL);
				paintLayerChk(m_layerChks[k] as Sprite, Boolean(m_layerVis[k]));
			}
			var tCnt:int = (m_doc.targets is Array) ? (m_doc.targets as Array).length : 0;
			var tsObj:Object = getTargetStyleObj();
			if (m_tgCountSubTf) m_tgCountSubTf.text = tCnt + " • " + tsObj.name;

			paintTinyTog(m_btnGridTog, m_showGrid);
			paintTinyTog(m_btnBoundsTog, m_showBounds);

			// Bottom dock Shape pane sync
			var sh:Object = selectedShape();
			var activeMat:String = sh ? String(sh.mat || "squiggle") : MATS[m_matIdx];
			var activeCol:uint = sh ? uint(sh.color) : m_activeColor;
			for (var mi:int = 0; mi < m_matSwatches.length; mi++)
			{
				paintMatSwatchBorder(m_matSwatches[mi] as Sprite, MATS[mi] == activeMat);
			}
			for (var ci:int = 0; ci < m_colSwatches.length; ci++)
			{
				paintColorSwatch(m_colSwatches[ci] as Sprite, uint(SWATCHES[ci]), uint(SWATCHES[ci]) == activeCol);
			}
			paintColorWheelTrigger(activeCol, SWATCHES.indexOf(activeCol) < 0);
			var activeTex:String = sh ? String(sh.texFile || "") : m_customTexFile;
			m_texStudioBtnTf.text = activeTex ? ("TEX: " + activeTex.substr(0, 10)) : "+ CUSTOM TEX";

			var isPlat:Boolean = sh ? (sh.kind == "plat") : false;
			m_kindPillTf.text = isPlat ? "Pass-Thru" : "Solid";
			paintDockPill(m_kindPill, !isPlat, false);

			var isOut:Boolean = sh ? (sh.outline !== false) : m_outlineOn;
			m_outPillTf.text = "Outline: " + (isOut ? "On" : "Off");
			paintDockPill(m_outPill, isOut, false);

			var selMovObj:Object = sh || selectedTarget();
			var mvIdx:int = selMovObj ? Math.max(0, MOVE_MODES.indexOf(String(selMovObj.moveMode || "off"))) : 0;
			m_motPillTf.text = "Move: " + MOVE_LABELS[mvIdx];
			paintDockPill(m_motPill, mvIdx > 0, false);
			if (m_tgMotPillTf) m_tgMotPillTf.text = "Move: " + MOVE_LABELS[mvIdx];

			// Target Test toggle
			m_ttOnPillTf.text = m_doc.targetTest ? "Target Test: ON (Target Menu)" : "Target Test: OFF (VS Stage)";
			paintDockPill(m_ttOnPill, Boolean(m_doc.targetTest), false);
			if (m_dockTab == "target") rebuildTargetOrbRow();

			if (m_preview3D) uploadPreviewScene();
			redrawCanvas();
		}

		private function shadeHex(hex:uint, delta:int) : uint
		{
			var r:int = Math.max(0, Math.min(255, ((hex >> 16) & 0xFF) + delta));
			var g:int = Math.max(0, Math.min(255, ((hex >> 8) & 0xFF) + delta));
			var b:int = Math.max(0, Math.min(255, (hex & 0xFF) + delta));
			return uint((r << 16) | (g << 8) | b);
		}

		private function redrawCanvas() : void
		{
			var g:* = m_canvas.graphics;
			g.clear();
			while (m_badgeLayer.numChildren > 0) m_badgeLayer.removeChildAt(0);

			// 1. Live Scenic Smash Sky Backdrop!
			var bgCol:uint = uint(m_doc.bgColor);
			var topC:uint = shadeHex(bgCol, -52);
			var botC:uint = shadeHex(bgCol, 48);
			drawGradRect(g, 0, 0, CANV_W, CANV_H, [topC, bgCol, botC], [0, 150, 255]);

			if (m_preview3D) return;

			// Soft distant clouds & floating sanctuary silhouette islands for Smash Ultimate feel
			g.lineStyle();
			g.beginFill(0xFFFFFF, 0.16);
			g.drawEllipse(65, 36, 130, 26);
			g.drawEllipse(220, 24, 175, 32);
			g.drawEllipse(420, 52, 145, 28);
			g.drawEllipse(130, 198, 220, 44);
			g.drawEllipse(340, 206, 200, 42);
			g.endFill();

			g.beginFill(shadeHex(bgCol, -40), 0.24);
			// Left distant floating island
			g.moveTo(82, 126); g.lineTo(148, 126); g.lineTo(132, 154); g.lineTo(115, 166); g.lineTo(98, 154); g.lineTo(82, 126);
			// Right distant floating island
			g.moveTo(436, 114); g.lineTo(512, 114); g.lineTo(494, 146); g.lineTo(474, 160); g.lineTo(454, 146); g.lineTo(436, 114);
			g.endFill();

			// 2. Subtle Grid + Center Axes
			var sc:Number = viewScale();
			if (m_showGrid)
			{
				var step:Number = 40 * sc;
				if (step < 14) step = 14;
				var cx0:Number = s2cx(0);
				var cy0:Number = s2cy(62);
				g.lineStyle(1, 0xFFFFFF, 0.12);
				var gx:Number;
				for (gx = cx0 % step; gx < CANV_W; gx += step) { g.moveTo(gx, 0); g.lineTo(gx, CANV_H); }
				var gy:Number;
				for (gy = cy0 % step; gy < CANV_H; gy += step) { g.moveTo(0, gy); g.lineTo(CANV_W, gy); }
				g.lineStyle(1, 0xFFFFFF, 0.28);
				g.moveTo(cx0, 0); g.lineTo(cx0, CANV_H);
				g.moveTo(0, cy0); g.lineTo(CANV_W, cy0);
			}

			// 3. Bounds Overlay
			if (m_showBounds)
			{
				var bCols:Array = [0xFFFFFF, 0xF87171, 0xC084FC, 0xFACC15];
				var bAlphas:Array = [0.58, 0.35, 0.35, 0.35];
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
						g.lineStyle(bk == 0 ? 1.5 : 1, bCols[bk], bAlphas[bk]);
						g.drawRect(bx0, by0, bx1 - bx0, by1 - by0);
					}
				}
			}

			// 4. Shapes by layer (BG -> Play -> FG), with 3D top deck + live texture preview!
			var shs:Array = m_doc.shapes as Array;
			var i:int;
			for (var pass:int = 0; pass < 3; pass++)
			{
				var passLay:String = LAYERS[pass];
				if (!m_layerVis[passLay]) continue;
				for (i = 0; i < shs.length; i++)
				{
					var sh:Object = shs[i];
					if (String(sh.layer || "play") != passLay) continue;
					var pts:Array = sh.pts as Array;
					if (!pts || pts.length < 3) continue;
					var isSel:Boolean = isShapeSelected(i);
					var isBg:Boolean = (passLay == "bg");
					var col:uint = uint(sh.color);

					var minX:Number = 1e9, maxX:Number = -1e9, minY:Number = 1e9, maxY:Number = -1e9;
					for (var k:int = 0; k < pts.length; k++)
					{
						var sxk:Number = s2cx(pts[k].x);
						var syk:Number = s2cy(pts[k].y);
						if (sxk < minX) minX = sxk; if (sxk > maxX) maxX = sxk;
						if (syk < minY) minY = syk; if (syk > maxY) maxY = syk;
					}

					var hasTex:Boolean = Boolean(sh.texFile && String(sh.texFile).length > 0);
					var texBmd:BitmapData = hasTex ? getTexBitmapData(String(sh.texFile)) : null;
					var texMode:String = hasTex ? String(sh.texMode || "faces3d") : "";

					// 3D top-deck bevel preview in 3D mode (unless Replace Shape cutout)
					if (m_doc.mode != "2d" && !isBg && !(hasTex && texMode == "replace"))
					{
						var dx3:Number = 5;
						var dy3:Number = (sh.kind == "plat") ? 5 : 9;
						g.beginFill(shadeHex(col, 48), 0.92);
						if (sh.outline !== false && passLay == "play") g.lineStyle(1.4, COL_INK, 0.9);
						else g.lineStyle();
						g.moveTo(s2cx(pts[0].x), s2cy(pts[0].y));
						g.lineTo(s2cx(pts[0].x) + dx3, s2cy(pts[0].y) - dy3);
						g.lineTo(s2cx(pts[1].x) + dx3, s2cy(pts[1].y) - dy3);
						g.lineTo(s2cx(pts[1].x), s2cy(pts[1].y));
						g.lineTo(s2cx(pts[0].x), s2cy(pts[0].y));
						g.endFill();
					}

					// Fill shape (with live BitmapData texture if uploaded!)
					if (hasTex && texBmd)
					{
						var tm:Matrix = new Matrix();
						var isTile:Boolean = (String(sh.texFit || "stretch") == "tile") && texMode != "replace";
						if (!isTile)
						{
							tm.scale(Math.max(4, maxX - minX) / Math.max(1, texBmd.width), Math.max(4, maxY - minY) / Math.max(1, texBmd.height));
							tm.translate(minX, minY);
						}
						if (texMode == "replace")
						{
							g.beginBitmapFill(texBmd, tm, false, true);
							g.lineStyle(isSel ? 2.2 : 1, isSel ? COL_GOLD_HI : 0xFFFFFF, isSel ? 1 : 0.45);
							g.drawRect(minX, minY, Math.max(6, maxX - minX), Math.max(6, maxY - minY));
							g.endFill();
						}
						else
						{
							g.beginBitmapFill(texBmd, tm, isTile, true);
							if (isSel) g.lineStyle(2.4, COL_GOLD_HI, 1);
							else if (!isBg && passLay == "play" && sh.outline !== false) g.lineStyle(1.8, COL_INK, 1);
							else g.lineStyle();
							g.moveTo(s2cx(pts[0].x), s2cy(pts[0].y));
							for (var j2:int = 1; j2 < pts.length; j2++) g.lineTo(s2cx(pts[j2].x), s2cy(pts[j2].y));
							g.lineTo(s2cx(pts[0].x), s2cy(pts[0].y));
							g.endFill();
						}
					}
					else
					{
						g.beginFill(col, isBg ? 0.48 : 0.96);
						if (isSel) g.lineStyle(2.4, COL_GOLD_HI, 1);
						else if (passLay == "play" && sh.outline !== false) g.lineStyle(sh.kind == "plat" ? 1.8 : 2.0, sh.kind == "plat" ? 0x22D3EE : COL_INK, 1);
						else g.lineStyle();
						g.moveTo(s2cx(pts[0].x), s2cy(pts[0].y));
						for (var j:int = 1; j < pts.length; j++) g.lineTo(s2cx(pts[j].x), s2cy(pts[j].y));
						g.lineTo(s2cx(pts[0].x), s2cy(pts[0].y));
						g.endFill();
					}

					// Moving platform path preview + badge directly on the 2D canvas!
					if (sh.moveMode && sh.moveMode != "off")
					{
						var mcx:Number = (minX + maxX) * 0.5;
						var mcy:Number = (minY + maxY) * 0.5;
						var mSc:Number = viewScale();
						var mRx:Number = Number(sh.moveAmp || 90) * mSc;
						var mRy:Number = ((sh.moveAmpY !== undefined && Number(sh.moveAmpY) > 0) ? Number(sh.moveAmpY) : ((sh.moveMode == "circle") ? (Number(sh.moveAmp || 90) * 0.65) : Number(sh.moveAmp || 90))) * mSc;
						g.lineStyle(isSel ? 2.0 : 1.3, isSel ? COL_GOLD_HI : 0x22D3EE, isSel ? 0.95 : 0.65);
						if (sh.moveMode == "horiz")
						{
							g.moveTo(mcx - mRx, mcy); g.lineTo(mcx + mRx, mcy);
							g.drawCircle(mcx - mRx, mcy, 2.5); g.drawCircle(mcx + mRx, mcy, 2.5);
						}
						else if (sh.moveMode == "vert")
						{
							g.moveTo(mcx, mcy - mRy); g.lineTo(mcx, mcy + mRy);
							g.drawCircle(mcx, mcy - mRy, 2.5); g.drawCircle(mcx, mcy + mRy, 2.5);
						}
						else if (sh.moveMode == "diag")
						{
							g.moveTo(mcx - mRx, mcy - mRy); g.lineTo(mcx + mRx, mcy + mRy);
							g.drawCircle(mcx - mRx, mcy - mRy, 2.5); g.drawCircle(mcx + mRx, mcy + mRy, 2.5);
						}
						else if (sh.moveMode == "circle")
						{
							g.drawEllipse(mcx - mRx, mcy - mRy, mRx * 2, mRy * 2);
						}
						var mSym:String = (sh.moveMode == "horiz") ? "<>" : ((sh.moveMode == "vert") ? "^v" : ((sh.moveMode == "diag") ? "/" : "O"));
						addBadge(mSym, mcx, mcy, 0x0284C7, false);
					}
				}
			}

			// 4b. Flash-style Free Transform Box (8-point resize for 1 or N selected shapes) + Poly Vertex Handles!
			if (m_tool == T_SELECT)
			{
				var selList:Array = selectedShapeIndices();
				if (selList.length > 0)
				{
					var sb:Object = selectionBounds(selList);
					var fx0:Number = s2cx(sb.minX) - 8;
					var fy0:Number = s2cy(sb.minY) - 8;
					var fx1:Number = s2cx(sb.maxX) + 8;
					var fy1:Number = s2cy(sb.maxY) + 8;

					// Crisp Flash-style outer bounding box (subtle dark shadow + bright white/blue box)
					g.lineStyle(2.4, COL_INK, 0.7);
					g.drawRect(fx0, fy0, Math.max(4, fx1 - fx0), Math.max(4, fy1 - fy0));
					g.lineStyle(1.3, 0x93C5FD, 0.98);
					g.drawRect(fx0, fy0, Math.max(4, fx1 - fx0), Math.max(4, fy1 - fy0));

					// 8 easy-to-grab Flash Free Transform square handles (9x9)
					var hs:Array = getResizeHandlesScreen(sb);
					for (var hi2:int = 0; hi2 < hs.length; hi2++)
					{
						var hh:Object = hs[hi2];
						var hAct:Boolean = (m_resizeHandle == String(hh.id));
						g.lineStyle(1.4, COL_INK, 1);
						g.beginFill(hAct ? COL_GOLD_HI : 0xFFFFFF, 1);
						g.drawRect(Number(hh.x) - 4.5, Number(hh.y) - 4.5, 9, 9);
						g.endFill();
					}

					// Live W x H (+ multi-select count) badge
					var dimW:int = Math.round(Number(sb.maxX) - Number(sb.minX));
					var dimH:int = Math.round(Number(sb.maxY) - Number(sb.minY));
					var dimLbl:String = (selList.length > 1) ? (selList.length + " objs • " + dimW + "x" + dimH) : (dimW + "x" + dimH);
					addBadge(dimLbl, (fx0 + fx1) * 0.5, Math.max(12, fy0 - 11), 0x1E3A8A, false);

					// Direct polygon vertex handles (cyan dots) + edge midpoint (+) add handles (green dots) when 1 shape is selected
					if (selList.length == 1)
					{
						var selSh:Object = m_doc.shapes[int(selList[0])];
						if (selSh && selSh.pts is Array && (selSh.pts as Array).length >= 3)
						{
							var spts:Array = selSh.pts as Array;
							if (spts.length <= 24)
							{
								if (spts.length < 24)
								{
									for (var ei2:int = 0; ei2 < spts.length; ei2++)
									{
										var ej2:int = (ei2 + 1) % spts.length;
										var emx2:Number = (s2cx(spts[ei2].x) + s2cx(spts[ej2].x)) * 0.5;
										var emy2:Number = (s2cy(spts[ei2].y) + s2cy(spts[ej2].y)) * 0.5;
										var edDx:Number = s2cx(spts[ej2].x) - s2cx(spts[ei2].x);
										var edDy:Number = s2cy(spts[ej2].y) - s2cy(spts[ei2].y);
										if (edDx * edDx + edDy * edDy >= 256)
										{
											g.lineStyle(1, COL_INK, 0.95);
											g.beginFill(0x22C55E, 0.95);
											g.drawCircle(emx2, emy2, 3.4);
											g.endFill();
											g.lineStyle(1, 0xFFFFFF, 1);
											g.moveTo(emx2 - 1.8, emy2); g.lineTo(emx2 + 1.8, emy2);
											g.moveTo(emx2, emy2 - 1.8); g.lineTo(emx2, emy2 + 1.8);
										}
									}
								}
								for (var vi2:int = 0; vi2 < spts.length; vi2++)
								{
									var vpx:Number = s2cx(spts[vi2].x);
									var vpy:Number = s2cy(spts[vi2].y);
									var vAct:Boolean = (m_vertexDragIdx == vi2);
									g.lineStyle(1.4, COL_INK, 1);
									g.beginFill(vAct ? COL_GOLD_HI : 0x22D3EE, 1);
									g.drawCircle(vpx, vpy, vAct ? 5.2 : 4.2);
									g.endFill();
								}
							}
						}
					}
				}

				// Marquee selection box (Flash drag-to-select)
				if (m_marqueeActive)
				{
					var mqX:Number = Math.min(m_marqueeX0, m_marqueeX1);
					var mqY:Number = Math.min(m_marqueeY0, m_marqueeY1);
					var mqW:Number = Math.abs(m_marqueeX1 - m_marqueeX0);
					var mqH:Number = Math.abs(m_marqueeY1 - m_marqueeY0);
					g.lineStyle(1.4, 0x93C5FD, 0.95);
					g.beginFill(0x3B82F6, 0.2);
					g.drawRect(mqX, mqY, mqW, mqH);
					g.endFill();
				}
			}

			// 5. In-progress polygon / freehand stroke
			var drawPts:Array = (m_polyPts.length > 0) ? m_polyPts : m_freePts;
			if (drawPts.length > 0)
			{
				g.lineStyle(2, COL_GOLD_HI, 1);
				g.moveTo(s2cx(drawPts[0].x), s2cy(drawPts[0].y));
				for (i = 1; i < drawPts.length; i++) g.lineTo(s2cx(drawPts[i].x), s2cy(drawPts[i].y));
				for (i = 0; i < drawPts.length; i++)
				{
					g.beginFill(i == 0 ? 0x22C55E : COL_GOLD_HI, 1);
					g.drawCircle(s2cx(drawPts[i].x), s2cy(drawPts[i].y), 3.2);
					g.endFill();
				}
			}
			// Drag rectangle / circle preview
			if (m_dragging && m_tool != T_FREE)
			{
				var px0:Number = s2cx(Math.min(m_dragX0, m_dragX1));
				var py0:Number = s2cy(Math.min(m_dragY0, m_dragY1));
				var px1:Number = s2cx(Math.max(m_dragX0, m_dragX1));
				var py1:Number = s2cy(Math.max(m_dragY0, m_dragY1));
				g.beginFill(COL_GOLD_HI, 0.28);
				g.lineStyle(1.5, 0xFFFFFF, 0.95);
				if (m_tool == T_CIRCLE) g.drawEllipse(px0, py0, px1 - px0, py1 - py0);
				else g.drawRect(px0, py0, px1 - px0, Math.max(8, py1 - py0));
				g.endFill();
			}

			// 6. 1x Fighter Scale Reference Ghost at P1!
			var sps:Array = m_doc.spawns as Array;
			if (m_showScaleGhost && sps && sps.length > 0)
			{
				var fx:Number = s2cx(sps[0].x);
				var fy:Number = s2cy(sps[0].y);
				var fh:Number = 36 * sc;
				g.lineStyle();
				g.beginFill(0xEF4444, 0.78); g.drawCircle(fx, fy - fh * 0.85, fh * 0.22); g.endFill();
				g.beginFill(0x2563EB, 0.78); g.drawRect(fx - fh * 0.2, fy - fh * 0.62, fh * 0.4, fh * 0.42); g.endFill();
				g.beginFill(0x92400E, 0.78);
				g.drawRect(fx - fh * 0.22, fy - fh * 0.2, fh * 0.18, fh * 0.2);
				g.drawRect(fx + fh * 0.04, fy - fh * 0.2, fh * 0.18, fh * 0.2);
				g.endFill();
				var gTf:TextField = makeTf("1x FIGHTER", 6.5, 0xFFFFFF, 56, 12, true, "center");
				gTf.x = fx - 28; gTf.y = fy - fh - 12;
				m_badgeLayer.addChild(gTf);
			}

			// 7. Ledges, Spawns, AI Beacons
			var ls:Array = m_doc.ledges as Array;
			for (i = 0; i < ls.length; i++)
			{
				var isR:Boolean = Boolean(ls[i].right);
				addBadge(isR ? "R" : "L", s2cx(ls[i].x), s2cy(ls[i].y), isR ? 0xEA580C : 0xF59E0B, m_selKind == "ledge" && m_selIdx == i);
			}
			for (i = 0; i < sps.length; i++)
			{
				addBadge("P" + (i + 1), s2cx(sps[i].x), s2cy(sps[i].y), 0x16A34A, m_selKind == "spawn" && m_selIdx == i);
			}
			var bcs:Array = m_doc.beacons as Array;
			for (i = 0; i < bcs.length; i++)
			{
				addBadge("B", s2cx(bcs[i].x), s2cy(bcs[i].y), 0x0EA5E9, m_selKind == "beacon" && m_selIdx == i);
			}

			// 8. Vanilla Style-Colored Target Test Bullseyes!
			var tgs:Array = m_doc.targets as Array;
			if (m_layerVis.targets && tgs && tgs.length > 0)
			{
				var tCol:uint = uint(getTargetStyleObj().col);
				for (i = 0; i < tgs.length; i++)
				{
					var tgx:Number = s2cx(tgs[i].x);
					var tgy:Number = s2cy(tgs[i].y);
					var tr:Number = Math.max(7, Number(tgs[i].r || 18) * sc);
					var selT:Boolean = (m_selKind == "target" && m_selIdx == i);
					g.lineStyle(selT ? 2 : 1, selT ? COL_GOLD_HI : COL_INK, 1);
					g.beginFill(tCol, 0.96); g.drawCircle(tgx, tgy, tr); g.endFill();
					g.lineStyle();
					g.beginFill(0xFFFFFF, 1); g.drawCircle(tgx, tgy, tr * 0.65); g.endFill();
					g.beginFill(tCol, 1); g.drawCircle(tgx, tgy, tr * 0.36); g.endFill();
					g.beginFill(0xFFFFFF, 1); g.drawCircle(tgx, tgy, tr * 0.14); g.endFill();
					if (tgs[i].moveMode && tgs[i].moveMode != "off")
					{
						addBadge(tgs[i].moveMode == "horiz" ? "<>" : (tgs[i].moveMode == "vert" ? "^v" : "O"), tgx, tgy - tr - 7, 0x0284C7, false);
					}
				}
			}
		}

		// =========================================================================
		// 10. UI COMPONENT FACTORIES (CUSTOM COLORS BEVELS + TEXTURED SWATCHES)
		// =========================================================================
		private function drawGradRect(g:*, rx:Number, ry:Number, rw:Number, rh:Number, cols:Array, ratios:Array, rad:Number = 0) : void
		{
			var m:Matrix = new Matrix();
			m.createGradientBox(rw, rh, Math.PI * 0.5, rx, ry);
			var alphas:Array = [];
			for (var i:int = 0; i < cols.length; i++) alphas.push(1);
			g.beginGradientFill(GradientType.LINEAR, cols, alphas, ratios, m);
			if (rad > 0) g.drawRoundRect(rx, ry, rw, rh, rad, rad);
			else g.drawRect(rx, ry, rw, rh);
			g.endFill();
		}

		private function makeCcBtn(label:String, bx:Number, by:Number, bw:Number, bh:Number, style:int, cb:Function) : Sprite
		{
			// style: 0=navy metallic, 1=blue accent, 2=green
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			var cols:Array = (style == 1) ? [0x4F94FA, 0x2563EB, 0x1D4ED8] : ((style == 2) ? [0x39DB70, 0x16A34A, 0x147A38] : [0x2B4F8C, 0x173161, 0x11244A]);
			var rim:uint = (style == 1) ? 0x93C5FD : ((style == 2) ? 0x86EFAC : COL_METAL);
			sp.graphics.lineStyle(1.4, COL_INK, 1);
			drawGradRect(sp.graphics, 0, 0, bw, bh, cols, [0, 140, 255], 3);
			sp.graphics.lineStyle(0.8, rim, 0.9);
			sp.graphics.drawRoundRect(1, 1, bw - 2, bh - 2, 2.5, 2.5);
			var tf:TextField = makeTf(label, 8, 0xFFFFFF, bw, 15, true, "center");
			tf.y = Math.round((bh - 14) * 0.5);
			sp.addChild(tf);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			return sp;
		}

		private function makeFloatPill(label:String, bx:Number, by:Number, bw:Number, bh:Number, activeBlue:Boolean, cb:Function) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			var tf:TextField = makeTf(label, 7.6, 0xE8F1FF, bw, 14, true, "center");
			tf.y = Math.round((bh - 13) * 0.5);
			sp.addChild(tf);
			paintFloatPill(sp, activeBlue, false);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			return sp;
		}

		private function paintFloatPill(sp:Sprite, blueOn:Boolean, goldOn:Boolean) : void
		{
			if (!sp) return;
			var tf:TextField = sp.getChildAt(0) as TextField;
			var bw:Number = tf ? tf.width : 40;
			var bh:Number = (tf && tf.y <= 1) ? 15 : 19;
			sp.graphics.clear();
			if (goldOn)
			{
				sp.graphics.lineStyle(1.2, 0xFEF08A, 1);
				drawGradRect(sp.graphics, 0, 0, bw, bh, [COL_GOLD_HI, COL_GOLD], [0, 255], 3);
				if (tf) tf.textColor = COL_INK;
			}
			else if (blueOn)
			{
				sp.graphics.lineStyle(1.2, 0x93C5FD, 1);
				drawGradRect(sp.graphics, 0, 0, bw, bh, [0x4B8FF7, 0x2563EB], [0, 255], 3);
				if (tf) tf.textColor = 0xFFFFFF;
			}
			else
			{
				sp.graphics.beginFill(0x0C1832, 0.88);
				sp.graphics.lineStyle(1.1, 0x5985C9, 0.95);
				sp.graphics.drawRoundRect(0, 0, bw, bh, 3, 3);
				sp.graphics.endFill();
				if (tf) tf.textColor = 0xE8F1FF;
			}
		}

		private function paintLayerCard(card:Sprite, active:Boolean) : void
		{
			if (!card) return;
			card.graphics.clear();
			if (active)
			{
				card.graphics.lineStyle(1.3, COL_GOLD_HI, 1);
				drawGradRect(card.graphics, 0, 0, 88, 26, [0x295AB3, 0x193B7D], [0, 255], 4);
			}
			else
			{
				card.graphics.beginFill(0x0E1C38, 0.9);
				card.graphics.lineStyle(1.1, COL_METAL, 1);
				card.graphics.drawRoundRect(0, 0, 88, 26, 4, 4);
				card.graphics.endFill();
			}
		}

		private function paintLayerChk(chk:Sprite, on:Boolean) : void
		{
			if (!chk) return;
			chk.graphics.clear();
			chk.graphics.beginFill(on ? COL_GOLD : 0x0C1730, 1);
			chk.graphics.lineStyle(1, on ? COL_INK : 0x416399, 1);
			chk.graphics.drawRoundRect(0, 0, 14, 14, 2.5, 2.5);
			chk.graphics.endFill();
			var tf:TextField = chk.getChildAt(0) as TextField;
			if (tf) tf.visible = on;
		}

		private function makeTinyTog(label:String, bx:Number, by:Number, bw:Number, bh:Number, on:Boolean, cb:Function) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			var tf:TextField = makeTf(label, 6.8, 0xFFFFFF, bw, 13, true, "center");
			tf.y = 3;
			sp.addChild(tf);
			paintTinyTog(sp, on);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			return sp;
		}

		private function paintTinyTog(sp:Sprite, on:Boolean) : void
		{
			if (!sp) return;
			var tf:TextField = sp.getChildAt(0) as TextField;
			var bw:Number = tf ? tf.width : 42;
			sp.graphics.clear();
			sp.graphics.beginFill(on ? 0x1E468F : 0x0C1832, 0.9);
			sp.graphics.lineStyle(1, on ? COL_METAL_HI : 0x4870AD, 1);
			sp.graphics.drawRoundRect(0, 0, bw, 18, 3, 3);
			sp.graphics.endFill();
			if (tf) tf.textColor = on ? 0xFFFFFF : 0xB7D0F2;
		}

		private function makeSmashActionBtn(label:String, bx:Number, by:Number, bw:Number, bh:Number, cTop:uint, cBot:uint, rim:uint, cb:Function, playTri:Boolean = false) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			sp.graphics.lineStyle(1.5, COL_INK, 1);
			drawGradRect(sp.graphics, 0, 0, bw, bh, [cTop, cBot], [0, 255], 4);
			sp.graphics.lineStyle(1, rim, 0.95);
			sp.graphics.drawRoundRect(1.2, 1.2, bw - 2.4, bh - 2.4, 3, 3);
			if (playTri)
			{
				sp.graphics.lineStyle();
				sp.graphics.beginFill(0xFFFFFF, 1);
				sp.graphics.moveTo(22, 7.5);
				sp.graphics.lineTo(30, 12);
				sp.graphics.lineTo(22, 16.5);
				sp.graphics.lineTo(22, 7.5);
				sp.graphics.endFill();
			}
			var tf:TextField = makeTf(label, 9.2, (cTop == COL_GOLD_HI) ? COL_INK : 0xFFFFFF, bw, 16, true, "center");
			tf.y = 4;
			sp.addChild(tf);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			return sp;
		}

		private function makeDockTab(label:String, bx:Number, by:Number, bw:Number, bh:Number, active:Boolean, cb:Function) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			var tf:TextField = makeTf(label, 7.2, 0xFFFFFF, bw, 14, true, "center");
			tf.y = 4; sp.addChild(tf);
			paintDockTab(sp, active);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			return sp;
		}

		private function paintDockTab(sp:Sprite, active:Boolean) : void
		{
			if (!sp) return;
			var tf:TextField = sp.getChildAt(0) as TextField;
			sp.graphics.clear();
			if (active)
			{
				sp.graphics.lineStyle(1.2, 0x93C5FD, 1);
				drawGradRect(sp.graphics, 0, 0, 50, 22, [0x3B82F6, 0x1D4ED8], [0, 255], 3);
				if (tf) tf.textColor = 0xFFFFFF;
			}
			else
			{
				sp.graphics.beginFill(0x102040, 1);
				sp.graphics.lineStyle(1, 0x3C629C, 1);
				sp.graphics.drawRoundRect(0, 0, 50, 22, 3, 3);
				sp.graphics.endFill();
				if (tf) tf.textColor = COL_MUTED;
			}
		}

		// Procedurally painted visual textured material swatches!
		private function makeMaterialSwatch(matId:String, label:String, bx:Number, by:Number, idx:int) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			var fill:Shape = new Shape();
			var g:* = fill.graphics;
			var w:Number = 36, h:Number = 22;
			if (matId == "grass")
			{
				g.beginFill(0x22C55E, 1); g.drawRect(0, 0, w, 9); g.endFill();
				g.beginFill(0x78350F, 1); g.drawRect(0, 9, w, h - 9); g.endFill();
			}
			else if (matId == "wood")
			{
				g.beginFill(0xB45309, 1); g.drawRect(0, 0, w, h); g.endFill();
				g.lineStyle(1, 0x78350F, 0.9);
				g.moveTo(0, 5); g.lineTo(w, 5); g.moveTo(0, 10); g.lineTo(w, 10); g.moveTo(0, 15); g.lineTo(w, 15);
			}
			else if (matId == "stone")
			{
				g.beginFill(0x64748B, 1); g.drawRect(0, 0, w, h); g.endFill();
				g.beginFill(0x475569, 1); g.drawRect(0, 0, 18, 10); g.drawRect(18, 10, 18, 12); g.endFill();
			}
			else if (matId == "metal")
			{
				drawGradRect(g, 0, 0, w, h, [0xCBD5E1, 0x475569, 0x94A3B8], [0, 130, 255]);
			}
			else if (matId == "ice")
			{
				drawGradRect(g, 0, 0, w, h, [0xE0F2FE, 0x38BDF8, 0x0284C7], [0, 140, 255]);
			}
			else if (matId == "lava")
			{
				drawGradRect(g, 0, 0, w, h, [0xFDE047, 0xF97316, 0xB91C1C], [0, 110, 255]);
			}
			else if (matId == "glass")
			{
				drawGradRect(g, 0, 0, w, h, [0xA5F3FC, 0x06B6D4, 0x164E63], [0, 120, 255]);
				g.lineStyle(1.5, 0xFFFFFF, 0.65); g.moveTo(4, 14); g.lineTo(14, 2);
			}
			else
			{
				drawGradRect(g, 0, 0, w, h, [0x3B82F6, 0x1D4ED8], [0, 255]);
			}
			// Bottom label strip
			g.lineStyle();
			g.beginFill(COL_INK, 0.72);
			g.drawRect(0, 12, w, 10);
			g.endFill();
			sp.addChild(fill);

			var tf:TextField = makeTf(label, 6.5, 0xFFFFFF, w, 11, true, "center");
			tf.y = 11.5; sp.addChild(tf);

			var rim:Shape = new Shape();
			rim.name = "rim";
			sp.addChild(rim);
			paintMatSwatchBorder(sp, false);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); onMatPick(idx); });
			return sp;
		}

		private function paintMatSwatchBorder(sp:Sprite, active:Boolean) : void
		{
			var rim:Shape = sp.getChildByName("rim") as Shape;
			if (!rim) return;
			rim.graphics.clear();
			rim.graphics.lineStyle(active ? 1.8 : 1.1, active ? COL_GOLD_HI : 0x476EA8, 1);
			rim.graphics.drawRoundRect(0, 0, 36, 22, 3, 3);
		}

		private function makeColorSwatch(col:uint, bx:Number, by:Number, idx:int) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			paintColorSwatch(sp, col, false);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); onColorPick(idx); });
			return sp;
		}

		private function paintColorSwatch(sp:Sprite, col:uint, active:Boolean) : void
		{
			sp.graphics.clear();
			sp.graphics.lineStyle(active ? 1.8 : 1, active ? COL_GOLD_HI : COL_INK, 1);
			sp.graphics.beginFill(col, 1);
			sp.graphics.drawRoundRect(0, 0, 17, 17, 3, 3);
			sp.graphics.endFill();
		}

		private function hex6(col:uint) : String
		{
			var s:String = (col & 0xFFFFFF).toString(16).toUpperCase();
			while (s.length < 6) s = "0" + s;
			return s;
		}

		private function hsvToRgb(hDeg:Number, s:Number, v:Number) : uint
		{
			var h:Number = ((hDeg % 360) + 360) % 360;
			var c:Number = v * s;
			var x:Number = c * (1 - Math.abs(((h / 60) % 2) - 1));
			var m:Number = v - c;
			var r1:Number = 0, g1:Number = 0, b1:Number = 0;
			if (h < 60) { r1 = c; g1 = x; }
			else if (h < 120) { r1 = x; g1 = c; }
			else if (h < 180) { g1 = c; b1 = x; }
			else if (h < 240) { g1 = x; b1 = c; }
			else if (h < 300) { r1 = x; b1 = c; }
			else { r1 = c; b1 = x; }
			var r:int = Math.max(0, Math.min(255, Math.round((r1 + m) * 255)));
			var g:int = Math.max(0, Math.min(255, Math.round((g1 + m) * 255)));
			var b:int = Math.max(0, Math.min(255, Math.round((b1 + m) * 255)));
			return uint((r << 16) | (g << 8) | b);
		}

		private function rgbToHsv(col:uint) : Object
		{
			var r:Number = ((col >> 16) & 0xFF) / 255.0;
			var g:Number = ((col >> 8) & 0xFF) / 255.0;
			var b:Number = (col & 0xFF) / 255.0;
			var maxC:Number = Math.max(r, Math.max(g, b));
			var minC:Number = Math.min(r, Math.min(g, b));
			var d:Number = maxC - minC;
			var h:Number = 0;
			if (d > 0.0001)
			{
				if (maxC == r) h = 60 * (((g - b) / d) % 6);
				else if (maxC == g) h = 60 * (((b - r) / d) + 2);
				else h = 60 * (((r - g) / d) + 4);
				if (h < 0) h += 360;
			}
			var s:Number = (maxC > 0.0001) ? (d / maxC) : 0;
			return { h: h, s: s, v: maxC };
		}

		private function renderColorWheelBitmap(size:int, val:Number) : BitmapData
		{
			var bmd:BitmapData = new BitmapData(size, size, true, 0x00000000);
			var rMax:Number = (size - 2) * 0.5;
			var cx:Number = (size - 1) * 0.5;
			var cy:Number = (size - 1) * 0.5;
			bmd.lock();
			for (var py:int = 0; py < size; py++)
			{
				var dy:Number = py - cy;
				for (var px:int = 0; px < size; px++)
				{
					var dx:Number = px - cx;
					var dist:Number = Math.sqrt(dx * dx + dy * dy);
					if (dist <= rMax)
					{
						var ang:Number = Math.atan2(dy, dx) * 180 / Math.PI;
						if (ang < 0) ang += 360;
						var sat:Number = Math.min(1, dist / rMax);
						var rgb:uint = hsvToRgb(ang, sat, val);
						var alpha:uint = (dist > rMax - 1.0) ? uint(Math.max(0, Math.min(255, Math.round((rMax - dist) * 255)))) : 0xFF;
						bmd.setPixel32(px, py, (alpha << 24) | rgb);
					}
				}
			}
			bmd.unlock();
			return bmd;
		}

		private function makeColorWheelTrigger(bx:Number, by:Number, bw:Number, bh:Number, cb:Function) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;

			// Tiny live rainbow wheel icon (13x13)
			var iconBmp:Bitmap = new Bitmap(renderColorWheelBitmap(13, 1.0), "auto", true);
			iconBmp.x = 3; iconBmp.y = 3;
			sp.addChild(iconBmp);

			// Live active custom color chip
			m_colorWheelChip = new Shape();
			m_colorWheelChip.x = 18; m_colorWheelChip.y = 4;
			sp.addChild(m_colorWheelChip);

			var tf:TextField = makeTf("WHEEL", 6.8, 0xF8FAFC, bw - 31, 14, true, "center");
			tf.x = 29; tf.y = 3;
			sp.addChild(tf);

			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			paintColorWheelTrigger(m_activeColor, false);
			return sp;
		}

		private function paintColorWheelTrigger(col:uint, isCustom:Boolean) : void
		{
			if (!m_colorWheelBtn) return;
			m_colorWheelBtn.graphics.clear();
			m_colorWheelBtn.graphics.beginFill(isCustom ? 0x1E3D75 : 0x142850, 1);
			m_colorWheelBtn.graphics.lineStyle(isCustom ? 1.6 : 1, isCustom ? COL_GOLD_HI : 0x4870AD, 1);
			m_colorWheelBtn.graphics.drawRoundRect(0, 0, 64, 19, 4, 4);
			m_colorWheelBtn.graphics.endFill();
			if (m_colorWheelChip)
			{
				m_colorWheelChip.graphics.clear();
				m_colorWheelChip.graphics.lineStyle(1, COL_INK, 1);
				m_colorWheelChip.graphics.beginFill(col, 1);
				m_colorWheelChip.graphics.drawRoundRect(0, 0, 10, 11, 2, 2);
				m_colorWheelChip.graphics.endFill();
			}
		}

		private function openColorWheelModal(initialHex:uint, title:String, onApply:Function) : void
		{
			var card:Sprite = beginModal("colorwheel", title, 344, 224);
			var hsv:Object = rgbToHsv(initialHex);
			var curH:Number = Number(hsv.h);
			var curS:Number = Number(hsv.s);
			var curV:Number = Number(hsv.v);
			if (curV < 0.05) curV = 1.0;
			var pickedHex:uint = initialHex;

			var wheelSize:int = 132;
			var wheelWrap:Sprite = new Sprite();
			wheelWrap.x = 16; wheelWrap.y = 38; wheelWrap.buttonMode = true;
			card.addChild(wheelWrap);

			var wheelBmd:BitmapData = renderColorWheelBitmap(wheelSize, curV);
			var wheelBmp:Bitmap = new Bitmap(wheelBmd, "auto", true);
			wheelWrap.addChild(wheelBmp);

			var wheelRim:Shape = new Shape();
			wheelRim.graphics.lineStyle(1.5, COL_METAL_HI, 1);
			wheelRim.graphics.drawCircle(wheelSize * 0.5, wheelSize * 0.5, (wheelSize - 2) * 0.5);
			wheelWrap.addChild(wheelRim);

			var wheelDot:Shape = new Shape();
			wheelWrap.addChild(wheelDot);

			// Vertical Brightness (Value) slider bar
			var valBar:Sprite = new Sprite();
			valBar.x = 162; valBar.y = 38; valBar.buttonMode = true;
			card.addChild(valBar);
			var valGrad:Shape = new Shape();
			valBar.addChild(valGrad);
			var valKnob:Shape = new Shape();
			valBar.addChild(valKnob);

			var vLbl:TextField = makeTf("BRIGHT", 6.5, COL_MUTED, 36, 12, true, "center");
			vLbl.x = 153; vLbl.y = 173; card.addChild(vLbl);

			// Right side: Live preview swatch + Hex input + RGB info + Quick vivid chips
			var prevBox:Shape = new Shape();
			prevBox.x = 198; prevBox.y = 38;
			card.addChild(prevBox);

			var hexLbl:TextField = makeTf("HEX COLOR", 7, COL_MUTED, 120, 12, true, "left");
			hexLbl.x = 198; hexLbl.y = 88; card.addChild(hexLbl);

			var hexBg:Shape = new Shape();
			hexBg.x = 198; hexBg.y = 101;
			hexBg.graphics.beginFill(0x060D1E, 1);
			hexBg.graphics.lineStyle(1, 0x4870AD, 1);
			hexBg.graphics.drawRoundRect(0, 0, 128, 22, 4, 4);
			hexBg.graphics.endFill();
			card.addChild(hexBg);

			var hexTf:TextField = makeTf("#" + hex6(pickedHex), 10, 0xFFFFFF, 120, 18, true, "left");
			hexTf.type = TextFieldType.INPUT;
			hexTf.selectable = true;
			hexTf.mouseEnabled = true;
			hexTf.x = 202; hexTf.y = 103; hexTf.maxChars = 7;
			card.addChild(hexTf);

			var rgbTf:TextField = makeTf("", 8, 0xBFDBFE, 130, 16, true, "left");
			rgbTf.x = 198; rgbTf.y = 128; card.addChild(rgbTf);

			var updatePickerUi:Function = function(redrawWheel:Boolean):void
			{
				pickedHex = hsvToRgb(curH, curS, curV);
				if (redrawWheel)
				{
					var oldBmd:BitmapData = wheelBmd;
					wheelBmd = renderColorWheelBitmap(wheelSize, curV);
					wheelBmp.bitmapData = wheelBmd;
					if (oldBmd) oldBmd.dispose();
				}
				var rMax:Number = (wheelSize - 2) * 0.5;
				var rad:Number = curH * Math.PI / 180;
				var dx:Number = (wheelSize - 1) * 0.5 + Math.cos(rad) * curS * rMax;
				var dy:Number = (wheelSize - 1) * 0.5 + Math.sin(rad) * curS * rMax;
				wheelDot.graphics.clear();
				wheelDot.graphics.lineStyle(2, 0x000000, 0.9);
				wheelDot.graphics.drawCircle(dx, dy, 5.2);
				wheelDot.graphics.lineStyle(1.6, 0xFFFFFF, 1);
				wheelDot.graphics.drawCircle(dx, dy, 4.0);

				var topRgb:uint = hsvToRgb(curH, curS, 1.0);
				valGrad.graphics.clear();
				drawGradRect(valGrad.graphics, 0, 0, 18, 132, [topRgb, 0x000000], [0, 255]);
				valGrad.graphics.lineStyle(1.2, COL_METAL_HI, 1);
				valGrad.graphics.drawRoundRect(0, 0, 18, 132, 3, 3);

				var ky:Number = Math.max(0, Math.min(132, (1.0 - curV) * 132));
				valKnob.graphics.clear();
				valKnob.graphics.lineStyle(1.5, 0x000000, 1);
				valKnob.graphics.beginFill(0xFFFFFF, 1);
				valKnob.graphics.drawRoundRect(-2, ky - 3, 22, 6, 2, 2);
				valKnob.graphics.endFill();

				prevBox.graphics.clear();
				prevBox.graphics.lineStyle(1.6, COL_GOLD_HI, 1);
				prevBox.graphics.beginFill(pickedHex, 1);
				prevBox.graphics.drawRoundRect(0, 0, 128, 42, 5, 5);
				prevBox.graphics.endFill();

				if (stage && stage.focus != hexTf) hexTf.text = "#" + hex6(pickedHex);
				var rr:int = (pickedHex >> 16) & 0xFF;
				var gg:int = (pickedHex >> 8) & 0xFF;
				var bb:int = pickedHex & 0xFF;
				rgbTf.text = "R: " + rr + "   G: " + gg + "   B: " + bb;
			};

			var sampleWheelAt:Function = function(lx:Number, ly:Number):void
			{
				var cx:Number = (wheelSize - 1) * 0.5;
				var cy:Number = (wheelSize - 1) * 0.5;
				var rMax:Number = (wheelSize - 2) * 0.5;
				var dx:Number = lx - cx;
				var dy:Number = ly - cy;
				var dist:Number = Math.sqrt(dx * dx + dy * dy);
				var ang:Number = Math.atan2(dy, dx) * 180 / Math.PI;
				if (ang < 0) ang += 360;
				curH = ang;
				curS = Math.max(0, Math.min(1, dist / rMax));
				updatePickerUi(false);
			};

			var sampleValAt:Function = function(ly:Number):void
			{
				curV = Math.max(0.02, Math.min(1.0, 1.0 - (ly / 132.0)));
				updatePickerUi(true);
			};

			var dragWheel:Boolean = false;
			var dragVal:Boolean = false;
			var onModalMove:Function = function(e:MouseEvent):void
			{
				if (dragWheel)
				{
					var ptW:Point = wheelWrap.globalToLocal(new Point(e.stageX, e.stageY));
					sampleWheelAt(ptW.x, ptW.y);
				}
				else if (dragVal)
				{
					var ptV:Point = valBar.globalToLocal(new Point(e.stageX, e.stageY));
					sampleValAt(ptV.y);
				}
			};
			var onModalUp:Function = function(e:MouseEvent):void
			{
				dragWheel = false;
				dragVal = false;
				if (stage)
				{
					stage.removeEventListener(MouseEvent.MOUSE_MOVE, onModalMove);
					stage.removeEventListener(MouseEvent.MOUSE_UP, onModalUp);
				}
			};

			wheelWrap.addEventListener(MouseEvent.MOUSE_DOWN, function(e:MouseEvent):void
			{
				e.stopPropagation();
				dragWheel = true;
				var ptW:Point = wheelWrap.globalToLocal(new Point(e.stageX, e.stageY));
				sampleWheelAt(ptW.x, ptW.y);
				if (stage)
				{
					stage.addEventListener(MouseEvent.MOUSE_MOVE, onModalMove);
					stage.addEventListener(MouseEvent.MOUSE_UP, onModalUp);
				}
			});
			valBar.addEventListener(MouseEvent.MOUSE_DOWN, function(e:MouseEvent):void
			{
				e.stopPropagation();
				dragVal = true;
				var ptV:Point = valBar.globalToLocal(new Point(e.stageX, e.stageY));
				sampleValAt(ptV.y);
				if (stage)
				{
					stage.addEventListener(MouseEvent.MOUSE_MOVE, onModalMove);
					stage.addEventListener(MouseEvent.MOUSE_UP, onModalUp);
				}
			});
			hexTf.addEventListener(Event.CHANGE, function(e:Event):void
			{
				var raw:String = String(hexTf.text || "").replace(/[^0-9A-Fa-f]/g, "");
				if (raw.length == 6)
				{
					var parsed:uint = uint(parseInt(raw, 16));
					var nh:Object = rgbToHsv(parsed);
					curH = Number(nh.h);
					curS = Number(nh.s);
					curV = Number(nh.v);
					updatePickerUi(true);
				}
			});

			// Quick extra vivid swatches (pink, coral, lime, teal, sky, indigo, gold, white)
			var quickCols:Array = [0xFF4D9D, 0xFB7185, 0xF97316, 0x84CC16, 0x14B8A6, 0x38BDF8, 0x818CF8, 0xFDE047];
			for (var qi:int = 0; qi < quickCols.length; qi++)
			{
				var qsp:Sprite = new Sprite();
				qsp.x = 198 + qi * 16; qsp.y = 152; qsp.buttonMode = true;
				qsp.graphics.lineStyle(1, COL_INK, 1);
				qsp.graphics.beginFill(uint(quickCols[qi]), 1);
				qsp.graphics.drawRoundRect(0, 0, 14, 14, 2, 2);
				qsp.graphics.endFill();
				qsp.addEventListener(MouseEvent.CLICK, (function(qc:uint):Function {
					return function(e:MouseEvent):void
					{
						e.stopPropagation();
						var qh:Object = rgbToHsv(qc);
						curH = Number(qh.h); curS = Number(qh.s); curV = Number(qh.v);
						updatePickerUi(true);
					};
				})(uint(quickCols[qi])));
				card.addChild(qsp);
			}

			var cleanupWheel:Function = function():void
			{
				if (stage)
				{
					stage.removeEventListener(MouseEvent.MOUSE_MOVE, onModalMove);
					stage.removeEventListener(MouseEvent.MOUSE_UP, onModalUp);
				}
				if (wheelBmd) { wheelBmd.dispose(); wheelBmd = null; }
			};

			card.addChild(makeCcBtn("APPLY COLOR", 198, 184, 78, 26, 2, function():void
			{
				var finalCol:uint = pickedHex;
				cleanupWheel();
				closeModals();
				if (onApply != null) onApply(finalCol);
			}));
			card.addChild(makeCcBtn("CANCEL", 280, 184, 48, 26, 0, function():void
			{
				cleanupWheel();
				closeModals();
			}));

			updatePickerUi(false);
		}

		private function makeDockPill(label:String, bx:Number, by:Number, bw:Number, bh:Number, on:Boolean, cb:Function, isDanger:Boolean = false) : Sprite
		{
			var sp:Sprite = new Sprite();
			sp.x = bx; sp.y = by; sp.buttonMode = true;
			var tf:TextField = makeTf(label, 7.6, 0xFFFFFF, bw, 15, true, "center");
			tf.y = Math.round((bh - 14) * 0.5);
			sp.addChild(tf);
			paintDockPill(sp, on, isDanger);
			sp.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { e.stopPropagation(); cb(); });
			return sp;
		}

		private function paintDockPill(sp:Sprite, on:Boolean, isDanger:Boolean = false) : void
		{
			if (!sp) return;
			var tf:TextField = sp.getChildAt(0) as TextField;
			var bw:Number = tf ? tf.width : 50;
			var bh:Number = (tf ? (tf.y * 2 + 14) : 19);
			sp.graphics.clear();
			var bg:uint = isDanger ? 0x7F1D1D : (on ? COL_BLUE : 0x142850);
			var bd:uint = isDanger ? 0xF87171 : (on ? 0x93C5FD : 0x4870AD);
			sp.graphics.beginFill(bg, 1);
			sp.graphics.lineStyle(1, bd, 1);
			sp.graphics.drawRoundRect(0, 0, bw, bh, 3, 3);
			sp.graphics.endFill();
		}

		private function addBadge(txt:String, cx:Number, cy:Number, col:uint, selected:Boolean = false) : void
		{
			var sp:Sprite = new Sprite();
			var w:Number = txt.length > 1 ? 18 : 14;
			sp.x = Math.round(cx - w * 0.5);
			sp.y = Math.round(cy - 7);
			sp.graphics.beginFill(col, 0.96);
			sp.graphics.lineStyle(selected ? 2 : 1, selected ? COL_GOLD_HI : COL_INK, 1);
			sp.graphics.drawRoundRect(0, 0, w, 14, 3, 3);
			sp.graphics.endFill();
			var tf:TextField = makeTf(txt, 8, 0xFFFFFF, w, 14, true, "center");
			tf.y = 0;
			sp.addChild(tf);
			m_badgeLayer.addChild(sp);
		}

		private function showToast(msg:String) : void
		{
			if (!m_toastWrap || !m_toastTf) return;
			m_toastTf.text = msg;
			var tw:Number = Math.min(420, Math.max(130, m_toastTf.textWidth + 24));
			m_toastTf.width = tw;
			m_toastWrap.x = Math.round((640 - tw) * 0.5);
			m_toastWrap.graphics.clear();
			m_toastWrap.graphics.beginFill(COL_NAVY_DEEP, 0.92);
			m_toastWrap.graphics.lineStyle(1, 0x7CB4FF, 1);
			m_toastWrap.graphics.drawRoundRect(0, 0, tw, 17, 9, 9);
			m_toastWrap.graphics.endFill();
			m_toastWrap.visible = true;
			m_toastFrames = 75;
		}

		private function makeTf(text:String, size:Number, col:uint, w:Number, h:Number, bold:Boolean, align:String = "left") : TextField
		{
			var tf:TextField = new TextField();
			var fmt:TextFormat = new TextFormat("_sans", size, col, bold);
			fmt.align = align;
			tf.defaultTextFormat = fmt;
			tf.selectable = false; tf.mouseEnabled = false;
			tf.width = w; tf.height = h;
			tf.text = text;
			return tf;
		}
	}
}
