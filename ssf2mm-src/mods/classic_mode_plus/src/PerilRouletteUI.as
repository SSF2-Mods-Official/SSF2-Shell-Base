package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.GradientType;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.filters.GlowFilter;
	import flash.geom.ColorTransform;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
	import flash.media.Sound;
	import flash.system.System;
	import flash.text.Font;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import flash.utils.Dictionary;
	import ssf2mm.shared.EngineRefs;

	/**
	 * - Map screen wheels: upper-left (Player) and upper-right (Opponent), flush with top.
	 *   Neutral while spinning; tints green (good) or red (bad) when landed, 2x tray outline.
	 * - In-match Master Hand boss roulette spin (top-center) for 10-second bad peril drops.
	 * - Per-HUD peril icons keyed by HealthBox instance (handles multi-spawn clones, Master Hand,
	 *   and live updates), with unlinked per-slot offsets (p1..p4, boss) + clipboard copy on drag.
	 * - Pause screen Active Perils panel: white outline/header, P1->P4 ordered, team-grouped with
	 *   costume-recolored stock icons, and vertical scrollbar when > ~15 lines.
	 */
	public class PerilRouletteUI
	{
		private static const ROULETTE_CLASS:String = "classic_mode_fla.perilRouletteMC_wrapper_30";
		private static const TICK_SFX_CLASS:String = "score_tick";
		private static const HUD_CFG_REL:String = "expansions/user/peril_hud.json";
		private static const HUD_BASE_X:Number = -54;
		private static const HUD_BASE_Y:Number = -28;
		private static const DEFAULT_SLOT_OFFSETS:Object = {
			"p1": { "dx": 53, "dy": 29 },
			"p2": { "dx": 45, "dy": 23 },
			"p3": { "dx": 48, "dy": 21 },
			"p4": { "dx": 47, "dy": 22 },
			"boss": { "dx": 27, "dy": 16 }
		};

		private static const NEUTRAL_CT:ColorTransform = new ColorTransform();
		private static const GOOD_CT:ColorTransform = new ColorTransform(0.70, 1.15, 0.72, 1, 0, 45, 0, 0);
		private static const BAD_CT:ColorTransform = new ColorTransform(1.20, 0.62, 0.62, 1, 55, 0, 0, 0);
		private static const ICON_OUTLINE:GlowFilter = new GlowFilter(0x000000, 1.0, 2.6, 2.6, 10, 2);
		private static const TRAY_OUTLINE:GlowFilter = new GlowFilter(0x000000, 1.0, 5.2, 5.2, 16, 2);

		private var m_decoratedMenu:Object = null;
		private var m_menuOverlay:Sprite = null;
		private var m_sides:Array = [];
		private var m_spinTick:int = 0;
		private var m_spinning:Boolean = false;

		private var m_iconCache:Object = {};
		private var m_hudByHb:Dictionary = new Dictionary(true);
		private var m_hudRows:Array = [];

		private var m_hudOffsets:Object = {};
		private var m_cfgLoaded:Boolean = false;

		// In-match Master Hand roulette state
		private var m_bossSpinOverlay:Sprite = null;
		private var m_bossSpinClip:MovieClip = null;
		private var m_bossSpinCustomOverlay:Sprite = null;
		private var m_bossSpinTarget:Object = null;
		private var m_bossSpinOnLand:Function = null;
		private var m_bossSpinTick:int = 0;
		private var m_bossSpinNextStep:int = 2;
		private var m_bossSpinLanded:Boolean = false;
		private var m_bossSpinBaseScale:Number = 0.30;
		private var m_bossSpinBounds:Rectangle = null;
		private var m_bossSpinKeep:Boolean = false;
		private var m_bossSpinFallback:Sprite = null;
		private var m_bossSpinFallbackIcon:Sprite = null;
		private var m_bossSpinFallbackLabel:TextField = null;
		private var m_bossSpinFallbackSub:TextField = null;
		private var m_microFontAvailable:int = -1;

		// Pause panel & scroll state
		private var m_pausePanel:Sprite = null;
		private var m_pauseSig:String = "";
		private var m_pauseContent:Sprite = null;
		private var m_pauseMaxScroll:Number = 0;
		private var m_pauseThumb:Sprite = null;
		private var m_pauseTrackH:Number = 0;
		private var m_pauseTrackY:Number = 0;
		private var m_scrollDragging:Boolean = false;
		private var m_scrollDragStartY:Number = 0;
		private var m_scrollDragStartContentY:Number = 0;
		private var m_scrollStage:* = null;

		// HUD icon drag state
		private var m_dragging:Boolean = false;
		private var m_dragStartStageX:Number = 0;
		private var m_dragStartStageY:Number = 0;
		private var m_dragStartOffX:Number = 2;
		private var m_dragStartOffY:Number = 2;
		private var m_dragScaleX:Number = 1;
		private var m_dragScaleY:Number = 1;
		private var m_dragSlotKey:String = "p1";
		private var m_dragStage:* = null;

		// Match-start slide-in info card state (Classic Plus)
		private var m_matchCard:Sprite = null;
		private var m_matchCardTick:int = 0;
		private var m_matchCardTargetX:Number = 380;

		public function PerilRouletteUI()
		{
			loadHudOffsets();
		}

		public function getHudOffsetString():String
		{
			var parts:Array = [];
			for (var k:String in m_hudOffsets)
			{
				var o:Object = m_hudOffsets[k];
				if (o)
				{
					parts.push(k + "=(" + Math.round(Number(o.dx)) + "," + Math.round(Number(o.dy)) + ")");
				};
			};
			parts.sort();
			return parts.length > 0 ? parts.join(" ") : "p1=(2,2)";
		}

		public function getSlotOffset(slotKey:String):Object
		{
			if (!m_hudOffsets[slotKey])
			{
				var def:Object = DEFAULT_SLOT_OFFSETS[slotKey];
				m_hudOffsets[slotKey] = def ? { "dx": Number(def.dx), "dy": Number(def.dy) } : { "dx": 48, "dy": 22 };
			};
			return m_hudOffsets[slotKey];
		}

		public function setHudOffset(slotKey:String, dx:Number, dy:Number):void
		{
			m_hudOffsets[slotKey] = { "dx": dx, "dy": dy };
			saveHudOffsets();
			repositionHudRowsForSlot(slotKey);
		}

		public function resetAllHudOffsets():void
		{
			m_hudOffsets = {};
			saveHudOffsets();
			repositionHudRowsForSlot(null);
		}

		private function loadHudOffsets():void
		{
			if (m_cfgLoaded) return;
			m_cfgLoaded = true;
			try
			{
				var f:File = File.applicationDirectory.resolvePath(HUD_CFG_REL);
				if (!f.exists) return;
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.READ);
				var obj:Object = JSON.parse(fs.readUTFBytes(fs.bytesAvailable));
				fs.close();
				if (obj)
				{
					if (obj.slots)
					{
						for (var k:String in obj.slots)
						{
							var s:Object = obj.slots[k];
							if (s && !isNaN(Number(s.dx)) && !isNaN(Number(s.dy)))
							{
								m_hudOffsets[k] = { "dx": Number(s.dx), "dy": Number(s.dy) };
							};
						};
					}
					else if (!isNaN(Number(obj.dx)) && !isNaN(Number(obj.dy)))
					{
						m_hudOffsets["p1"] = { "dx": Number(obj.dx), "dy": Number(obj.dy) };
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function saveHudOffsets():void
		{
			try
			{
				var outSlots:Object = {};
				for (var k:String in m_hudOffsets)
				{
					var o:Object = m_hudOffsets[k];
					if (o)
					{
						outSlots[k] = { "dx": Math.round(Number(o.dx)), "dy": Math.round(Number(o.dy)) };
					};
				};
				var f:File = new File(File.applicationDirectory.resolvePath(HUD_CFG_REL).nativePath);
				if (f.parent && !f.parent.exists)
				{
					f.parent.createDirectory();
				};
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.WRITE);
				fs.writeUTFBytes(JSON.stringify({ "slots": outSlots }));
				fs.close();
			}
			catch (err:*)
			{
			};
		}

		public function resetMenuState():void
		{
			if (m_menuOverlay && m_menuOverlay.parent)
			{
				m_menuOverlay.parent.removeChild(m_menuOverlay);
			};
			m_menuOverlay = null;
			m_decoratedMenu = null;
			m_sides = [];
			m_spinTick = 0;
			m_spinning = false;
		}

		public function tickPreMatchMenu(runState:PerilRunState):void
		{
			var mainCls:* = EngineRefs.Main;
			var root:DisplayObjectContainer = mainCls ? mainCls.Root as DisplayObjectContainer : null;
			if (!root) return;

			var menuMc:MovieClip = findClassicPreMatchMenuMC(root);
			if (!menuMc)
			{
				if (m_decoratedMenu != null)
				{
					resetMenuState();
				};
				return;
			};

			if (m_decoratedMenu !== menuMc)
			{
				resetMenuState();
				m_decoratedMenu = menuMc;
				startSpinOnRoot(root, runState);
			};

			if (m_spinning)
			{
				stepSpin();
			}
			else
			{
				for (var i:int = 0; i < m_sides.length; i++)
				{
					var s:Object = m_sides[i];
					var clip:MovieClip = s.clip as MovieClip;
					var pinnedPeril:Object = s.pinnedPeril;
					if (clip && pinnedPeril && clip.currentFrame != int(pinnedPeril.frame))
					{
						applyPerilToWheel(clip, s.customOverlay as Sprite, pinnedPeril, Boolean(pinnedPeril.good) ? GOOD_CT : BAD_CT);
					};
				};
			};
		}

		private function findClassicPreMatchMenuMC(root:DisplayObjectContainer):MovieClip
		{
			for (var i:int = root.numChildren - 1; i >= 0; i--)
			{
				var child:DisplayObject = root.getChildAt(i);
				if (child is DisplayObjectContainer)
				{
					var c:DisplayObjectContainer = child as DisplayObjectContainer;
					for (var j:int = 0; j < c.numChildren; j++)
					{
						var inner:MovieClip = c.getChildAt(j) as MovieClip;
						if (inner && ("menu" in inner) && inner["menu"] is MovieClip)
						{
							var m:MovieClip = inner["menu"] as MovieClip;
							if (("renderMovement" in m) && ("sidebar" in m))
							{
								return m;
							};
						};
					};
				};
			};
			return null;
		}

		private function startSpinOnRoot(root:DisplayObjectContainer, runState:PerilRunState):void
		{
			var classicModeCls:* = getClassicModeClass();
			if (!classicModeCls) return;

			var matchIndex:int = 0;
			var matchType:String = "";
			try
			{
				matchIndex = int(classicModeCls.getCurrentMatchNumber());
				var mdata:* = classicModeCls.getMatchData();
				if (mdata && mdata.type)
				{
					matchType = String(mdata.type);
				};
			}
			catch (err:*)
			{
			};

			runState.rollForMatch(matchIndex, matchType);
			if (!runState.hasAnyActive())
			{
				return;
			};

			var dom:* = getClassicDomain();
			if (!dom || !dom.hasDefinition(ROULETTE_CLASS)) return;
			var rouletteCls:Class = dom.getDefinition(ROULETTE_CLASS) as Class;
			if (!rouletteCls) return;

			m_menuOverlay = new Sprite();
			m_menuOverlay.mouseEnabled = false;
			m_menuOverlay.mouseChildren = false;
			root.addChild(m_menuOverlay);

			m_sides = [];
			m_spinTick = 0;

			setupSideWheel(rouletteCls, true, 8, runState.playerPerils, true);
			setupSideWheel(rouletteCls, false, 632, runState.opponentPerils, false);

			m_spinning = m_sides.length > 0;
			EngineRefs.gameLog("[classic_mode_plus] roulette spin match=" + matchIndex + " type=" + matchType
				+ " player=[" + formatNames(runState.playerPerils) + "]"
				+ " opp=[" + formatNames(runState.opponentPerils) + "]");
			logPerilDetails("PLAYER", runState.playerPerils);
			logPerilDetails("OPP", runState.opponentPerils);
		}

		private function setupSideWheel(rouletteCls:Class, alignLeft:Boolean, edgeX:Number, perils:Array, alignBottom:Boolean = false):void
		{
			if (!perils || perils.length == 0) return;

			var clip:MovieClip = new rouletteCls() as MovieClip;
			if (!clip) return;

			var allPerils:Array = PerilCatalog.PERILS;
			clip.gotoAndStop(66);
			clip.stop();
			hideOverlayMask(clip);
			var b:Rectangle = clip.getBounds(clip);
			var targetW:Number = 96;
			var sc:Number = (b.width > 1) ? (targetW / b.width) : 0.40;
			var w:Number = b.width * sc;
			var h:Number = b.height * sc;
			var centerX:Number = alignLeft ? (edgeX + w * 0.5) : (edgeX - w * 0.5);
			var centerY:Number = alignBottom ? (360 - (h * 0.5)) : (h * 0.5);

			var holder:Sprite = new Sprite();
			holder.x = centerX;
			holder.y = centerY;
			m_menuOverlay.addChild(holder);

			clip.scaleX = sc;
			clip.scaleY = sc;
			clip.x = -((b.x + b.width * 0.5) * sc);
			clip.y = -((b.y + b.height * 0.5) * sc);
			holder.addChild(clip);

			var customOverlay:Sprite = new Sprite();
			customOverlay.mouseEnabled = false;
			customOverlay.mouseChildren = false;
			customOverlay.scaleX = sc;
			customOverlay.scaleY = sc;
			customOverlay.x = clip.x;
			customOverlay.y = clip.y;
			holder.addChild(customOverlay);

			var initPeril:Object = allPerils[int(Math.random() * allPerils.length)];
			applyPerilToWheel(clip, customOverlay, initPeril, NEUTRAL_CT);

			var tray:Sprite = new Sprite();
			tray.y = alignBottom ? (-(h * 0.5) - 10) : ((h * 0.5) + 10);
			holder.addChild(tray);

			var schedule:Array = [];
			var totalWindow:int = 108;
			var stepSpan:Number = totalWindow / perils.length;
			for (var i:int = 0; i < perils.length; i++)
			{
				schedule.push(Math.max(24, int(Math.round((i + 1) * stepSpan))));
			};

			m_sides.push({
				"holder": holder,
				"clip": clip,
				"customOverlay": customOverlay,
				"baseScale": sc,
				"bounds": b,
				"tray": tray,
				"perils": perils,
				"schedule": schedule,
				"spinIdx": 0,
				"nextStepAt": 2,
				"popTicks": 0,
				"pinnedPeril": null,
				"lastSpinIdx": -1,
				"done": false
			});
		}

		private function stepSpin():void
		{
			m_spinTick++;
			var allPerils:Array = PerilCatalog.PERILS;
			var anyActive:Boolean = false;
			var playedTick:Boolean = false;

			for (var i:int = 0; i < m_sides.length; i++)
			{
				var s:Object = m_sides[i];
				var clip:MovieClip = s.clip as MovieClip;
				var customOv:Sprite = s.customOverlay as Sprite;
				if (!clip) continue;

				if (!s.done)
				{
					anyActive = true;
					var idx:int = int(s.spinIdx);
					var landAt:int = int(s.schedule[idx]);
					if (m_spinTick >= landAt)
					{
						var landedPeril:Object = s.perils[idx];
						s.pinnedPeril = landedPeril;
						applyPerilToWheel(clip, customOv, landedPeril, Boolean(landedPeril.good) ? GOOD_CT : BAD_CT);
						addTrayIcon(s.tray as Sprite, landedPeril, idx, s.perils.length);
						s.popTicks = 6;
						s.spinIdx = idx + 1;
						if (int(s.spinIdx) >= s.perils.length)
						{
							s.done = true;
						}
						else
						{
							s.nextStepAt = m_spinTick + 8;
						};
						if (!playedTick)
						{
							playTickSfx();
							playedTick = true;
						};
					}
					else if (m_spinTick >= int(s.nextStepAt))
					{
						var rpIdx:int = int(Math.random() * allPerils.length);
						if (rpIdx == int(s.lastSpinIdx))
						{
							rpIdx = (rpIdx + 1) % allPerils.length;
						};
						s.lastSpinIdx = rpIdx;
						applyPerilToWheel(clip, customOv, allPerils[rpIdx], NEUTRAL_CT);
						var rem:int = landAt - m_spinTick;
						var delay:int = (rem < 10) ? 5 : ((rem < 20) ? 3 : 2);
						s.nextStepAt = m_spinTick + delay;
						if (!playedTick)
						{
							playTickSfx();
							playedTick = true;
						};
					};
				}
				else if (s.pinnedPeril && clip.currentFrame != int(s.pinnedPeril.frame))
				{
					applyPerilToWheel(clip, customOv, s.pinnedPeril, Boolean(s.pinnedPeril.good) ? GOOD_CT : BAD_CT);
				};

				if (int(s.popTicks) > 0)
				{
					anyActive = true;
					s.popTicks = int(s.popTicks) - 1;
					var mult:Number = 1.0 + (0.12 * (Number(s.popTicks) / 6.0));
					var sc:Number = Number(s.baseScale) * mult;
					var b:Rectangle = s.bounds as Rectangle;
					clip.scaleX = sc;
					clip.scaleY = sc;
					clip.x = -((b.x + b.width * 0.5) * sc);
					clip.y = -((b.y + b.height * 0.5) * sc);
					if (customOv)
					{
						customOv.scaleX = sc;
						customOv.scaleY = sc;
						customOv.x = clip.x;
						customOv.y = clip.y;
					};
				};
			};

			if (!anyActive)
			{
				m_spinning = false;
			};
		}

		private function addTrayIcon(tray:Sprite, peril:Object, idx:int, total:int):void
		{
			if (!tray || total <= 1) return;
			var bd:BitmapData = getPerilIconBitmapData(peril);
			if (!bd) return;
			var spacing:Number = 16;
			var startX:Number = -((total - 1) * spacing) * 0.5;
			var bmp:Bitmap = new Bitmap(bd, "auto", true);
			bmp.width = 14;
			bmp.height = 14;
			bmp.x = startX + idx * spacing - 7;
			bmp.y = -7;
			bmp.transform.colorTransform = Boolean(peril.good) ? GOOD_CT : BAD_CT;
			bmp.filters = [TRAY_OUTLINE];
			tray.addChild(bmp);
		}

		/**
		 * In-match roulette spin for Master Hand's 10-second bad peril drops.
		 */
		public function startInMatchBossSpin(targetPeril:Object, onLand:Function, keepUntilCleared:Boolean = false):void
		{
			clearInMatchBossSpin();
			if (!targetPeril) return;

			m_bossSpinKeep = keepUntilCleared;
			var mainCls:* = EngineRefs.Main;
			var root:DisplayObjectContainer = mainCls ? mainCls.Root as DisplayObjectContainer : null;
			if (!root)
			{
				if (onLand != null) onLand();
				return;
			};

			var allPerils:Array = PerilCatalog.PERILS;
			var dom:* = getClassicDomain();
			if (!dom || !dom.hasDefinition(ROULETTE_CLASS))
			{
				var fbOverlay:Sprite = new Sprite();
				fbOverlay.mouseEnabled = false;
				fbOverlay.mouseChildren = false;
				fbOverlay.x = 320;
				fbOverlay.y = 40;
				root.addChild(fbOverlay);

				var fbIcon:Sprite = new Sprite();
				fbIcon.x = -62;
				fbIcon.y = 0;
				fbOverlay.addChild(fbIcon);

				var fbLbl:TextField = new TextField();
				fbLbl.selectable = false;
				fbLbl.autoSize = TextFieldAutoSize.NONE;
				fbLbl.width = 136;
				fbLbl.height = 20;
				fbLbl.defaultTextFormat = new TextFormat("_sans", 11.5, 0xFFFFFF, true, null, null, null, null, TextFormatAlign.CENTER);
				fbLbl.x = -46;
				fbLbl.y = -15;
				fbOverlay.addChild(fbLbl);

				var fbSub:TextField = new TextField();
				fbSub.selectable = false;
				fbSub.autoSize = TextFieldAutoSize.NONE;
				fbSub.width = 136;
				fbSub.height = 16;
				fbSub.defaultTextFormat = new TextFormat("_sans", 8.5, 0xFFCC00, true, null, null, null, null, TextFormatAlign.CENTER);
				fbSub.x = -46;
				fbSub.y = 2;
				fbOverlay.addChild(fbSub);

				m_bossSpinOverlay = fbOverlay;
				m_bossSpinFallback = fbOverlay;
				m_bossSpinFallbackIcon = fbIcon;
				m_bossSpinFallbackLabel = fbLbl;
				m_bossSpinFallbackSub = fbSub;
				m_bossSpinTarget = targetPeril;
				m_bossSpinOnLand = onLand;
				m_bossSpinTick = 0;
				m_bossSpinNextStep = 2;
				m_bossSpinLanded = false;
				applyFallbackWheel(allPerils[int(Math.random() * allPerils.length)], false);
				return;
			};

			var rouletteCls:Class = dom.getDefinition(ROULETTE_CLASS) as Class;
			var clip:MovieClip = new rouletteCls() as MovieClip;
			if (!clip)
			{
				if (onLand != null) onLand();
				return;
			};

			clip.gotoAndStop(66);
			clip.stop();
			hideOverlayMask(clip);

			var b:Rectangle = clip.getBounds(clip);
			var targetW:Number = 72;
			var sc:Number = (b.width > 1) ? (targetW / b.width) : 0.30;

			var overlay:Sprite = new Sprite();
			overlay.mouseEnabled = false;
			overlay.mouseChildren = false;
			overlay.x = 320;
			overlay.y = 42;
			root.addChild(overlay);

			clip.scaleX = sc;
			clip.scaleY = sc;
			clip.x = -((b.x + b.width * 0.5) * sc);
			clip.y = -((b.y + b.height * 0.5) * sc);
			overlay.addChild(clip);

			var customOv:Sprite = new Sprite();
			customOv.mouseEnabled = false;
			customOv.mouseChildren = false;
			customOv.scaleX = sc;
			customOv.scaleY = sc;
			customOv.x = clip.x;
			customOv.y = clip.y;
			overlay.addChild(customOv);

			applyPerilToWheel(clip, customOv, allPerils[int(Math.random() * allPerils.length)], NEUTRAL_CT);

			m_bossSpinOverlay = overlay;
			m_bossSpinClip = clip;
			m_bossSpinCustomOverlay = customOv;
			m_bossSpinTarget = targetPeril;
			m_bossSpinOnLand = onLand;
			m_bossSpinTick = 0;
			m_bossSpinNextStep = 2;
			m_bossSpinLanded = false;
			m_bossSpinBaseScale = sc;
			m_bossSpinBounds = b;
		}

		private function applyFallbackWheel(peril:Object, landed:Boolean):void
		{
			if (!m_bossSpinFallback || !peril) return;
			var colBorder:uint = landed ? (Boolean(peril.good) ? 0x66BB6A : 0xEF5350) : 0xFFCC00;
			var colFill:uint = landed ? (Boolean(peril.good) ? 0x102A14 : 0x2F1010) : 0x111622;
			m_bossSpinFallback.graphics.clear();
			m_bossSpinFallback.graphics.lineStyle(2, colBorder, 0.95);
			m_bossSpinFallback.graphics.beginFill(colFill, 0.90);
			m_bossSpinFallback.graphics.drawRoundRect(-88, -22, 176, 44, 10, 10);
			m_bossSpinFallback.graphics.endFill();

			if (m_bossSpinFallbackIcon)
			{
				while (m_bossSpinFallbackIcon.numChildren > 0)
				{
					m_bossSpinFallbackIcon.removeChildAt(0);
				};
				var bd:BitmapData = getPerilIconBitmapData(peril);
				if (bd)
				{
					var bmp:Bitmap = new Bitmap(bd, "auto", true);
					bmp.width = 24;
					bmp.height = 24;
					bmp.x = -12;
					bmp.y = -12;
					bmp.transform.colorTransform = landed ? (Boolean(peril.good) ? GOOD_CT : BAD_CT) : NEUTRAL_CT;
					bmp.filters = [ICON_OUTLINE];
					m_bossSpinFallbackIcon.addChild(bmp);
				};
			};
			if (m_bossSpinFallbackLabel)
			{
				m_bossSpinFallbackLabel.text = String(peril.name || "");
				m_bossSpinFallbackLabel.textColor = landed ? (Boolean(peril.good) ? 0xA5D6A7 : 0xFFCDD2) : 0xFFFFFF;
			};
			if (m_bossSpinFallbackSub)
			{
				m_bossSpinFallbackSub.text = landed ? "NEXT HIT CLAIMS!" : "SPINNING...";
				m_bossSpinFallbackSub.textColor = landed ? 0xFFCC00 : 0xB0BEC5;
			};
		}

		public function tickInMatchSpin():void
		{
			if (!m_bossSpinOverlay || (!m_bossSpinClip && !m_bossSpinFallback) || !m_bossSpinTarget) return;

			m_bossSpinTick++;
			if (!m_bossSpinLanded)
			{
				if (m_bossSpinTick >= 45)
				{
					m_bossSpinLanded = true;
					if (m_bossSpinClip)
					{
						applyPerilToWheel(m_bossSpinClip, m_bossSpinCustomOverlay, m_bossSpinTarget, Boolean(m_bossSpinTarget.good) ? GOOD_CT : BAD_CT);
					}
					else
					{
						applyFallbackWheel(m_bossSpinTarget, true);
					};
					playTickSfx();
					if (m_bossSpinOnLand != null)
					{
						var cb:Function = m_bossSpinOnLand;
						m_bossSpinOnLand = null;
						cb();
					};
				}
				else if (m_bossSpinTick >= m_bossSpinNextStep)
				{
					var allPerils:Array = PerilCatalog.PERILS;
					var rp:Object = allPerils[int(Math.random() * allPerils.length)];
					if (m_bossSpinClip)
					{
						applyPerilToWheel(m_bossSpinClip, m_bossSpinCustomOverlay, rp, NEUTRAL_CT);
					}
					else
					{
						applyFallbackWheel(rp, false);
					};
					var rem:int = 45 - m_bossSpinTick;
					m_bossSpinNextStep = m_bossSpinTick + ((rem < 12) ? 4 : 2);
					playTickSfx();
				};
			}
			else
			{
				if (m_bossSpinClip && m_bossSpinClip.currentFrame != int(m_bossSpinTarget.frame))
				{
					applyPerilToWheel(m_bossSpinClip, m_bossSpinCustomOverlay, m_bossSpinTarget, Boolean(m_bossSpinTarget.good) ? GOOD_CT : BAD_CT);
				};
				if (!m_bossSpinKeep && m_bossSpinTick >= 90)
				{
					clearInMatchBossSpin();
				};
			};
		}

		public function clearInMatchBossSpin():void
		{
			if (m_bossSpinOverlay && m_bossSpinOverlay.parent)
			{
				m_bossSpinOverlay.parent.removeChild(m_bossSpinOverlay);
			};
			m_bossSpinOverlay = null;
			m_bossSpinClip = null;
			m_bossSpinCustomOverlay = null;
			m_bossSpinFallback = null;
			m_bossSpinFallbackIcon = null;
			m_bossSpinFallbackLabel = null;
			m_bossSpinFallbackSub = null;
			m_bossSpinTarget = null;
			m_bossSpinOnLand = null;
			m_bossSpinTick = 0;
			m_bossSpinLanded = false;
			m_bossSpinKeep = false;
		}

		public function initMatchHudIcons():void
		{
			removeMatchHudIcons();
			m_hudByHb = new Dictionary(true);
		}

		/**
		 * Attaches half-size (11x11) black-outlined peril icons directly to each fighter/boss HealthBox,
		 * keyed by HealthBox instance so P2's icons never attach to P1 and multi-spawn clones & Master Hand work cleanly.
		 */
		public function tickMatchHudIcons(stageData:*, playerPerils:Array, opponentPerils:Array, perilsResolver:Function = null):void
		{
			if (!stageData) return;

			var entities:Array = [];
			try
			{
				var chars:* = stageData.Characters;
				if (chars)
				{
					for (var ci:int = 0; ci < chars.length; ci++)
					{
						if (chars[ci]) entities.push({ "ent": chars[ci], "isEnemy": false, "idx": ci });
					};
				};
				var enemies:* = stageData.Enemies;
				if (enemies)
				{
					for (var ei:int = 0; ei < enemies.length; ei++)
					{
						if (enemies[ei] && isMasterHandEnemy(enemies[ei])) entities.push({ "ent": enemies[ei], "isEnemy": true, "idx": ei });
					};
				};
			}
			catch (err:*)
			{
				return;
			};

			for (var i:int = 0; i < entities.length; i++)
			{
				var ent:* = entities[i].ent;
				var isEnemy:Boolean = Boolean(entities[i].isEnemy);
				var hb:DisplayObjectContainer = ("HealthBox" in ent) ? (ent.HealthBox as DisplayObjectContainer) : null;
				if (!hb || !hb.stage) continue;

				var perils:Array = isEnemy ? opponentPerils : (perilsResolver != null ? (perilsResolver(ent, playerPerils) as Array) : (PerilEffects.isPlayerSide(ent, stageData) ? playerPerils : opponentPerils));
				var sig:String = formatPerilIds(perils);
				var slotKey:String = isEnemy ? "boss" : ("p" + ((("ID" in ent) && int(ent.ID) > 0) ? int(ent.ID) : (int(entities[i].idx) + 1)));

				var existing:Object = m_hudByHb[hb];
				if (existing && existing.sig == sig)
				{
					if (!existing.row || existing.row.parent === hb)
					{
						continue;
					};
				};

				// Remove old row on this HealthBox if signature changed
				if (existing && existing.row)
				{
					removeHudRowEntry(existing);
				};

				if (!perils || perils.length == 0)
				{
					m_hudByHb[hb] = { "row": null, "sig": "", "slotKey": slotKey, "hb": hb };
					continue;
				};

				var hbBounds:Rectangle = hb.getBounds(hb);
				if (hbBounds.width < 10 || hbBounds.height < 10) continue;

				var row:Sprite = new Sprite();
				row.mouseEnabled = false;
				row.mouseChildren = false;
				row.buttonMode = false;

				var size:Number = 11;
				var step:Number = 13;
				var maxCol:int = 0;
				var maxRow:int = 0;
				var countForChar:int = 0;

				for (var k:int = 0; k < perils.length; k++)
				{
					var bd:BitmapData = getPerilIconBitmapData(perils[k]);
					if (!bd) continue;
					var col:int = int(k / 3);
					var rIdx:int = k % 3;
					if (col > maxCol) maxCol = col;
					if (rIdx > maxRow) maxRow = rIdx;

					var bmp:Bitmap = new Bitmap(bd, "auto", true);
					bmp.width = size;
					bmp.height = size;
					bmp.x = -(col * step);
					bmp.y = rIdx * step;
					bmp.transform.colorTransform = Boolean(perils[k].good) ? GOOD_CT : BAD_CT;
					bmp.filters = [ICON_OUTLINE];
					row.addChild(bmp);
					countForChar++;
				};

				var item:Object = {
					"row": row,
					"hb": hb,
					"ax": HUD_BASE_X,
					"ay": HUD_BASE_Y,
					"slotKey": slotKey,
					"sig": sig
				};
				hb.addChild(row);

				m_hudRows.push(item);
				m_hudByHb[hb] = item;
				repositionHudRowsForSlot(slotKey);
				EngineRefs.gameLog("[classic_mode_plus] hud icons placed slot=" + slotKey + " count=" + countForChar);
			};
		}

		private function removeHudRowEntry(item:Object):void
		{
			if (!item) return;
			var row:Sprite = item.row as Sprite;
			if (row)
			{
				row.removeEventListener(MouseEvent.MOUSE_DOWN, onHudRowMouseDown);
				if (row.parent)
				{
					row.parent.removeChild(row);
				};
			};
			var idx:int = m_hudRows.indexOf(item);
			if (idx >= 0)
			{
				m_hudRows.splice(idx, 1);
			};
			if (item.hb)
			{
				delete m_hudByHb[item.hb];
			};
		}

		private function repositionHudRowsForSlot(slotKey:String):void
		{
			for (var i:int = 0; i < m_hudRows.length; i++)
			{
				var item:Object = m_hudRows[i];
				if (slotKey && item.slotKey != slotKey) continue;
				var row:Sprite = item.row as Sprite;
				if (!row) continue;
				var off:Object = getSlotOffset(String(item.slotKey));
				row.x = Number(item.ax) + Number(off.dx);
				row.y = Number(item.ay) + Number(off.dy);
			};
		}

		private function onHudRowMouseDown(e:MouseEvent):void
		{
			var mainCls:* = EngineRefs.Main;
			var stg:* = (mainCls && mainCls.Root) ? mainCls.Root.stage : null;
			if (!stg) return;

			var row:Sprite = e.currentTarget as Sprite;
			var slotKey:String = "p1";
			for (var i:int = 0; i < m_hudRows.length; i++)
			{
				if (m_hudRows[i] && m_hudRows[i].row === row)
				{
					slotKey = String(m_hudRows[i].slotKey);
					break;
				};
			};
			var off:Object = getSlotOffset(slotKey);

			var sx:Number = 1;
			var sy:Number = 1;
			if (row && row.parent)
			{
				sx = (Math.abs(row.parent.scaleX) > 0.05) ? row.parent.scaleX : 1;
				sy = (Math.abs(row.parent.scaleY) > 0.05) ? row.parent.scaleY : 1;
			};

			m_dragging = true;
			m_dragSlotKey = slotKey;
			m_dragStartStageX = stg.mouseX;
			m_dragStartStageY = stg.mouseY;
			m_dragStartOffX = Number(off.dx);
			m_dragStartOffY = Number(off.dy);
			m_dragScaleX = sx;
			m_dragScaleY = sy;
			m_dragStage = stg;
			stg.addEventListener(MouseEvent.MOUSE_MOVE, onHudStageMouseMove);
			stg.addEventListener(MouseEvent.MOUSE_UP, onHudStageMouseUp);
		}

		private function onHudStageMouseMove(e:MouseEvent):void
		{
			if (!m_dragging || !m_dragStage) return;
			var off:Object = getSlotOffset(m_dragSlotKey);
			off.dx = m_dragStartOffX + ((m_dragStage.mouseX - m_dragStartStageX) / m_dragScaleX);
			off.dy = m_dragStartOffY + ((m_dragStage.mouseY - m_dragStartStageY) / m_dragScaleY);
			repositionHudRowsForSlot(m_dragSlotKey);
		}

		private function onHudStageMouseUp(e:MouseEvent):void
		{
			var slotKey:String = m_dragSlotKey;
			stopDragListeners();
			saveHudOffsets();
			var off:Object = getSlotOffset(slotKey);
			var clipTxt:String = slotKey + ": dx=" + Math.round(Number(off.dx)) + ", dy=" + Math.round(Number(off.dy));
			try
			{
				System.setClipboard(clipTxt);
				EngineRefs.gameLog("[classic_mode_plus] copied HUD coords: " + clipTxt);
			}
			catch (clipErr:*)
			{
			};
		}

		private function stopDragListeners():void
		{
			m_dragging = false;
			if (m_dragStage)
			{
				try
				{
					m_dragStage.removeEventListener(MouseEvent.MOUSE_MOVE, onHudStageMouseMove);
					m_dragStage.removeEventListener(MouseEvent.MOUSE_UP, onHudStageMouseUp);
				}
				catch (err:*)
				{
				};
			};
			m_dragStage = null;
		}

		public function removeMatchHudIcons():void
		{
			clearInMatchBossSpin();
			removeMatchStartCard();
			removePauseOverlay();
			stopDragListeners();
			for (var i:int = 0; i < m_hudRows.length; i++)
			{
				var row:Sprite = m_hudRows[i].row as Sprite;
				if (row)
				{
					row.removeEventListener(MouseEvent.MOUSE_DOWN, onHudRowMouseDown);
					if (row.parent)
					{
						row.parent.removeChild(row);
					};
				};
			};
			m_hudRows = [];
			m_hudByHb = new Dictionary(true);
		}

		public function getPerilIconBitmapData(peril:Object):BitmapData
		{
			if (!peril) return null;
			var id:String = String(peril.id);
			if (m_iconCache[id])
			{
				return m_iconCache[id] as BitmapData;
			};

			if (Boolean(peril.custom))
			{
				try
				{
					var customBd:BitmapData = PerilCustomIcons.renderIconBitmapData(id, 24);
					if (customBd)
					{
						m_iconCache[id] = customBd;
						return customBd;
					};
				}
				catch (customErr:*)
				{
				};
			};

			try
			{
				var dom:* = getClassicDomain();
				if (!dom || !dom.hasDefinition(ROULETTE_CLASS)) return null;
				var rouletteCls:Class = dom.getDefinition(ROULETTE_CLASS) as Class;
				var clip:MovieClip = new rouletteCls() as MovieClip;
				if (!clip) return null;

				clip.gotoAndStop(int(peril.frame));
				clip.stop();
				hideOverlayMask(clip);

				var target:DisplayObject = null;
				if (clip.numChildren >= 2)
				{
					var cand:DisplayObject = clip.getChildAt(1);
					if (cand && cand.visible)
					{
						var cb1:Rectangle = cand.getBounds(clip);
						if (cb1.width >= 10 && cb1.height >= 10)
						{
							target = cand;
						};
					};
				};
				if (!target)
				{
					var maxIdx:int = Math.max(0, clip.numChildren - 1);
					var bestScore:Number = 999999;
					for (var i:int = 0; i < maxIdx; i++)
					{
						var ch:DisplayObject = clip.getChildAt(i);
						if (!ch || !ch.visible) continue;
						var cb:Rectangle = ch.getBounds(clip);
						if (cb.width < 10 || cb.height < 10) continue;
						var ratio:Number = cb.width / cb.height;
						if (ratio >= 0.7 && ratio <= 1.4 && cb.width < bestScore)
						{
							bestScore = cb.width;
							target = ch;
						};
					};
				};
				if (!target) return null;

				var b:Rectangle = target.getBounds(target);
				if (b.width < 2 || b.height < 2) return null;

				var outSize:int = 24;
				var scale:Number = Math.min((outSize - 2) / b.width, (outSize - 2) / b.height);

				var mat:Matrix = new Matrix();
				mat.translate(-(b.x + b.width * 0.5), -(b.y + b.height * 0.5));
				mat.scale(scale, scale);
				mat.translate(outSize * 0.5, outSize * 0.5);

				var bd:BitmapData = new BitmapData(outSize, outSize, true, 0x00000000);
				bd.draw(target, mat, null, null, null, true);
				m_iconCache[id] = bd;
				return bd;
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[classic_mode_plus] icon extract err=" + err);
			};
			try
			{
				var fbIconBd:BitmapData = PerilCustomIcons.renderIconBitmapData(id, 24);
				if (fbIconBd)
				{
					m_iconCache[id] = fbIconBd;
					return fbIconBd;
				};
			}
			catch (fbCustomErr:*)
			{
			};
			// Final fallback badge (e.g. Special Smash Versus when classic_mode SWF isn't loaded)
			var badge:Sprite = new Sprite();
			badge.graphics.beginFill(0xFFFFFF, 1);
			badge.graphics.drawCircle(12, 12, 10);
			badge.graphics.endFill();
			var ltf:TextField = new TextField();
			ltf.selectable = false;
			ltf.width = 24;
			ltf.height = 20;
			ltf.defaultTextFormat = new TextFormat("_sans", 13, 0x000000, true, null, null, null, null, TextFormatAlign.CENTER);
			ltf.text = String(peril.name || "?").substr(0, 1).toUpperCase();
			ltf.y = 2;
			badge.addChild(ltf);
			var genBd:BitmapData = new BitmapData(24, 24, true, 0x00000000);
			genBd.draw(badge);
			m_iconCache[id] = genBd;
			return genBd;
		}

		private function applyPerilToWheel(clip:MovieClip, customOverlay:Sprite, peril:Object, ct:ColorTransform):void
		{
			if (!clip || !peril) return;
			clip.gotoAndStop(int(peril.frame));
			clip.stop();
			hideOverlayMask(clip);
			clip.transform.colorTransform = ct;

			if (!Boolean(peril.custom))
			{
				if (clip.numChildren >= 2 && clip.getChildAt(1))
				{
					clip.getChildAt(1).visible = true;
				};
				if (customOverlay)
				{
					customOverlay.visible = false;
				};
				return;
			};

			var sb:Rectangle = new Rectangle(-48, -60, 96, 96);
			if (clip.numChildren >= 2 && clip.getChildAt(1))
			{
				var origSphere:DisplayObject = clip.getChildAt(1);
				origSphere.visible = true;
				sb = origSphere.getBounds(clip);
				origSphere.visible = false;
			};

			if (!customOverlay) return;
			while (customOverlay.numChildren > 0)
			{
				customOverlay.removeChildAt(0);
			};
			customOverlay.graphics.clear();

			// 1. Cover original plate text with matching silver gradient + find window center
			var cb:Rectangle = clip.getBounds(clip);
			var plateLeft:Number = cb.left + 12;
			var plateRight:Number = cb.right - 12;
			var plateW:Number = Math.max(40, plateRight - plateLeft);
			var plateH:Number = 34;
			var plateTop:Number = cb.bottom - plateH - 8;

			// 2. Custom sphere + gray Lucide/Special Smash icon centered in the roulette window
			var winCenterX:Number = cb.left + cb.width * 0.5;
			var winCenterY:Number = cb.top + (plateTop - cb.top) * 0.5;
			var radius:Number = Math.min(cb.width, cb.height) * 0.28;
			var sphere:Sprite = PerilCustomIcons.createWheelSphere(String(peril.id), radius);
			sphere.x = winCenterX;
			sphere.y = winCenterY;
			customOverlay.addChild(sphere);

			var pMat:Matrix = new Matrix();
			pMat.createGradientBox(plateW, plateH, Math.PI * 0.5, plateLeft, plateTop);
			customOverlay.graphics.beginGradientFill(GradientType.LINEAR, [0xE6E8EC, 0xCED2D8, 0xAFB5BE], [1, 1, 1], [0, 140, 255], pMat);
			customOverlay.graphics.drawRect(plateLeft, plateTop, plateW, plateH);
			customOverlay.graphics.endFill();

			// 3. Label text in Microstyle Bold Extended ATT
			var useEmbed:Boolean = hasMicrostyleFont();
			var tf:TextField = new TextField();
			tf.embedFonts = useEmbed;
			tf.selectable = false;
			tf.autoSize = TextFieldAutoSize.CENTER;
			tf.defaultTextFormat = new TextFormat(
				useEmbed ? "Microstyle Bold Extended ATT" : "_sans",
				19,
				0x000000,
				true,
				false,
				false,
				null,
				null,
				TextFormatAlign.CENTER
			);
			tf.text = String(peril.name);
			var maxTxtW:Number = plateW - 8;
			if (tf.width > maxTxtW && tf.width > 1)
			{
				var tsc:Number = maxTxtW / tf.width;
				tf.scaleX = tsc;
				tf.scaleY = Math.max(0.75, tsc);
			};
			tf.x = plateLeft + (plateW - tf.width) * 0.5;
			tf.y = plateTop + (plateH - tf.height) * 0.5;
			customOverlay.addChild(tf);

			customOverlay.transform.colorTransform = ct;
			customOverlay.visible = true;
		}

		private function hasMicrostyleFont():Boolean
		{
			if (m_microFontAvailable >= 0) return m_microFontAvailable == 1;
			try
			{
				var fonts:Array = Font.enumerateFonts(false);
				for (var i:int = 0; i < fonts.length; i++)
				{
					var f:Font = fonts[i] as Font;
					if (f && f.fontName == "Microstyle Bold Extended ATT")
					{
						m_microFontAvailable = 1;
						return true;
					};
				};
			}
			catch (err:*)
			{
			};
			m_microFontAvailable = 0;
			return false;
		}

		private function hideOverlayMask(clip:MovieClip):void
		{
			if (clip && clip.numChildren >= 3)
			{
				var topChild:DisplayObject = clip.getChildAt(clip.numChildren - 1);
				if (topChild)
				{
					topChild.visible = false;
				};
			};
		}

		/**
		 * Pause screen Active Perils panel:
		 * - White border & header
		 * - Ordered P1 -> P4 on top, Opponents/Boss below
		 * - Grouped by team with costume-recolored stock icons side-by-side
		 * - Vertical scrollbar + mouse wheel when > ~15 lines
		 */
		public function updatePauseOverlay(stageData:*, playerPerils:Array, opponentPerils:Array, perilsResolver:Function = null):void
		{
			var paused:Boolean = false;
			try
			{
				paused = Boolean(stageData && stageData.Paused && !stageData.GameEnded);
			}
			catch (err:*)
			{
				paused = false;
			};

			if (!paused)
			{
				removePauseOverlay();
				return;
			};

			// Collect fighters sorted P1..P4
			var playerEnts:Array = [];
			var oppEnts:Array = [];
			var charsList:Array = [];
			try
			{
				var rawChars:* = stageData.Characters;
				if (rawChars)
				{
					for (var ci:int = 0; ci < rawChars.length; ci++)
					{
						if (rawChars[ci]) charsList.push(rawChars[ci]);
					};
				};
				charsList.sort(function(a:*, b:*):Number
				{
					return int(a.ID) - int(b.ID);
				});
			}
			catch (errSort:*)
			{
			};

			var sigParts:Array = [];
			var fighterSections:Array = [];
			if (perilsResolver != null)
			{
				for (var fi:int = 0; fi < charsList.length; fi++)
				{
					var fch:* = charsList[fi];
					var fp:Array = perilsResolver(fch, playerPerils) as Array;
					if (fp && fp.length > 0)
					{
						var fid:int = ("ID" in fch) ? int(fch.ID) : (fi + 1);
						sigParts.push("P" + fid + ":" + formatPerilIds(fp));
						fighterSections.push({ "ent": fch, "perils": fp, "isPlayer": PerilEffects.isPlayerSide(fch, stageData) });
					};
				};
				if (fighterSections.length == 0)
				{
					removePauseOverlay();
					return;
				};
			}
			else
			{
				if ((!playerPerils || playerPerils.length == 0) && (!opponentPerils || opponentPerils.length == 0))
				{
					removePauseOverlay();
					return;
				};
				sigParts.push(formatPerilIds(playerPerils) + "|" + formatPerilIds(opponentPerils));
			};

			var sig:String = sigParts.join(";");
			if (m_pausePanel && m_pausePanel.parent && m_pauseSig == sig)
			{
				return;
			};
			if (m_pausePanel)
			{
				removePauseOverlay();
			};

			var mainCls:* = EngineRefs.Main;
			var root:DisplayObjectContainer = mainCls ? mainCls.Root as DisplayObjectContainer : null;
			if (!root) return;

			var panel:Sprite = new Sprite();
			panel.mouseEnabled = true;
			panel.mouseChildren = true;

			var panelW:Number = 286;
			var headerH:Number = 26;

			var hdr:TextField = new TextField();
			hdr.defaultTextFormat = new TextFormat("_sans", 11, 0xFFFFFF, true);
			hdr.autoSize = TextFieldAutoSize.LEFT;
			hdr.selectable = false;
			hdr.text = "ACTIVE PERILS";
			hdr.x = 10;
			hdr.y = 6;
			panel.addChild(hdr);

			if (perilsResolver == null)
			{
				try
				{
					for (var si:int = 0; si < charsList.length; si++)
					{
						var ch:* = charsList[si];
						if (PerilEffects.isPlayerSide(ch, stageData))
						{
							playerEnts.push(ch);
						}
						else
						{
							oppEnts.push(ch);
						};
					};
					var enemies:* = stageData.Enemies;
					if (enemies)
					{
						for (var ei:int = 0; ei < enemies.length; ei++)
						{
							if (enemies[ei] && isMasterHandEnemy(enemies[ei])) oppEnts.push(enemies[ei]);
						};
					};
				}
				catch (errList:*)
				{
				};
			};

			var content:Sprite = new Sprite();
			content.x = 0;
			content.y = 0;

			var curY:Number = 2;
			if (perilsResolver != null)
			{
				for (var fsIdx:int = 0; fsIdx < fighterSections.length; fsIdx++)
				{
					var sec:Object = fighterSections[fsIdx];
					curY = addPauseTeamSection(content, [sec.ent], sec.perils as Array, Boolean(sec.isPlayer), curY, panelW - 18, stageData);
				};
			}
			else
			{
				if (playerPerils && playerPerils.length > 0)
				{
					curY = addPauseTeamSection(content, playerEnts, playerPerils, true, curY, panelW - 18, stageData);
				};
				if (opponentPerils && opponentPerils.length > 0)
				{
					curY = addPauseTeamSection(content, oppEnts, opponentPerils, false, curY, panelW - 18, stageData);
				};
			};

			var contentH:Number = Math.max(20, curY);
			var maxViewH:Number = 240; // ~15 lines max before scrolling
			var viewH:Number = Math.min(contentH, maxViewH);
			var needsScroll:Boolean = contentH > maxViewH;

			var contentHolder:Sprite = new Sprite();
			contentHolder.x = 0;
			contentHolder.y = headerH;
			contentHolder.addChild(content);

			var maskShape:Shape = new Shape();
			maskShape.graphics.beginFill(0xFFFFFF, 1);
			maskShape.graphics.drawRect(0, 0, panelW - (needsScroll ? 12 : 2), viewH);
			maskShape.graphics.endFill();
			contentHolder.addChild(maskShape);
			content.mask = maskShape;
			panel.addChild(contentHolder);

			m_pauseContent = content;
			m_pauseMaxScroll = Math.max(0, contentH - viewH);
			m_pauseThumb = null;

			if (needsScroll)
			{
				var trackX:Number = panelW - 9;
				m_pauseTrackY = headerH + 2;
				m_pauseTrackH = viewH - 4;

				panel.graphics.beginFill(0xFFFFFF, 0.14);
				panel.graphics.drawRoundRect(trackX, m_pauseTrackY, 5, m_pauseTrackH, 3, 3);
				panel.graphics.endFill();

				var thumbH:Number = Math.max(22, m_pauseTrackH * (viewH / contentH));
				var thumb:Sprite = new Sprite();
				thumb.buttonMode = true;
				thumb.graphics.beginFill(0xFFFFFF, 0.80);
				thumb.graphics.drawRoundRect(0, 0, 5, thumbH, 3, 3);
				thumb.graphics.endFill();
				thumb.x = trackX;
				thumb.y = m_pauseTrackY;
				thumb.addEventListener(MouseEvent.MOUSE_DOWN, onPauseThumbMouseDown);
				panel.addChild(thumb);
				m_pauseThumb = thumb;
			};

			var panelH:Number = headerH + viewH + 8;
			panel.graphics.beginFill(0x0D1017, 0.88);
			panel.graphics.lineStyle(1.5, 0xFFFFFF, 0.90);
			panel.graphics.drawRoundRect(0, 0, panelW, panelH, 8, 8);
			panel.graphics.endFill();

			panel.x = 640 - panelW - 10;
			panel.y = 10;
			panel.addEventListener(MouseEvent.MOUSE_WHEEL, onPauseMouseWheel);
			root.addChild(panel);
			m_pausePanel = panel;
			m_pauseSig = sig;
		}

		private function addPauseTeamSection(container:Sprite, ents:Array, perils:Array, isPlayer:Boolean, startY:Number, contentW:Number, stageData:*):Number
		{
			var curY:Number = startY;
			var iconX:Number = 10;
			var rm:* = EngineRefs.ResourceManager;
			var seenStocks:Object = {};
			var labels:Array = [];

			for (var i:int = 0; i < ents.length; i++)
			{
				var ent:* = ents[i];
				if (!ent) continue;
				var isChar:Boolean = ("CharacterStats" in ent) && ent.CharacterStats;
				var statsName:String = isChar ? String(ent.CharacterStats.StatsName) : "masterhand";
				var costumeId:int = ("CostumeID" in ent) ? int(ent.CostumeID) : -1;
				var dedupeKey:String = statsName + "_" + costumeId;

				if (!seenStocks[dedupeKey] && rm && iconX < contentW - 85)
				{
					seenStocks[dedupeKey] = true;
					try
					{
						var stockMc:DisplayObject = rm.getSafeUiIconMC(statsName + "_stock") as DisplayObject;
						if (stockMc)
						{
							if (isChar)
							{
								recolorStockIconToBase(stockMc as MovieClip, ent, rm);
							};
							var sb:Rectangle = stockMc.getBounds(stockMc);
							if (sb.width > 0 && sb.height > 0)
							{
								var sc:Number = Math.min(16 / sb.width, 16 / sb.height);
								stockMc.scaleX = sc;
								stockMc.scaleY = sc;
								stockMc.x = iconX - (sb.x * sc);
								stockMc.y = curY - (sb.y * sc);
								container.addChild(stockMc);
								iconX += 18;
							};
						};
					}
					catch (stErr:*)
					{
					};
				};

				var tag:String = isChar ? ("P" + (int(ent.ID) > 0 ? int(ent.ID) : 2)) : "MASTER HAND";
				if (labels.indexOf(tag) < 0 && labels.length < 4)
				{
					labels.push(tag);
				};
			};

			var whoTf:TextField = new TextField();
			whoTf.defaultTextFormat = new TextFormat("_sans", 10, isPlayer ? 0x90CAF9 : 0xFFAB91, true);
			whoTf.autoSize = TextFieldAutoSize.LEFT;
			whoTf.selectable = false;
			whoTf.text = (labels.length > 0 ? labels.join(", ") : (isPlayer ? "PLAYER" : "OPPONENT"));
			whoTf.x = Math.max(30, iconX + 4);
			whoTf.y = curY + 1;
			container.addChild(whoTf);
			curY += 20;

			for (var k:int = 0; k < perils.length; k++)
			{
				var p:Object = perils[k];
				var bd:BitmapData = getPerilIconBitmapData(p);
				if (bd)
				{
					var bmp:Bitmap = new Bitmap(bd, "auto", true);
					bmp.width = 14;
					bmp.height = 14;
					bmp.x = 12;
					bmp.y = curY + 1;
					bmp.transform.colorTransform = Boolean(p.good) ? GOOD_CT : BAD_CT;
					bmp.filters = [ICON_OUTLINE];
					container.addChild(bmp);
				};

				var descTf:TextField = new TextField();
				descTf.wordWrap = true;
				descTf.multiline = true;
				descTf.width = contentW - 34;
				descTf.autoSize = TextFieldAutoSize.LEFT;
				descTf.selectable = false;
				var colHex:String = p.good ? "#81C784" : "#E57373";
				descTf.htmlText = "<font face='_sans' size='10' color='" + colHex + "'><b>" + p.name + "</b></font>"
					+ "<font face='_sans' size='10' color='#ECEFF1'> - " + p.description + "</font>";
				descTf.x = 30;
				descTf.y = curY - 1;
				container.addChild(descTf);

				curY += Math.max(16, descTf.height + 2);
			};

			return curY + 6;
		}

		private function recolorStockIconToBase(stockMc:MovieClip, ent:*, rm:*):void
		{
			if (!stockMc || !ent || !rm) return;
			try
			{
				var utilsCls:* = EngineRefs.ssf2("util.Utils");
				var statsName:String = (ent.CharacterStats && ent.CharacterStats.StatsName) ? String(ent.CharacterStats.StatsName) : "";
				var costumeName:String = ("CostumeName" in ent && ent.CostumeName) ? String(ent.CostumeName) : statsName;
				var colorObj:Object = rm.getCostume(statsName, null, -1);
				var hasBaseData:Boolean = Boolean(colorObj && (colorObj.paletteSwap || colorObj.paletteSwapPA || colorObj.mcName));
				if (!hasBaseData && costumeName != statsName)
				{
					var altObj:Object = rm.getCostume(costumeName, null, -1);
					if (altObj)
					{
						colorObj = altObj;
					};
				};
				if (colorObj)
				{
					if (utilsCls)
					{
						utilsCls.setColorFilter(stockMc, colorObj);
						var palData:Object = colorObj.paletteSwap ? colorObj.paletteSwap : colorObj.paletteSwapPA;
						if (palData)
						{
							utilsCls.replacePalette(stockMc, palData, 12, true, true);
						};
					};
					if (EngineRefs.ModHost)
					{
						EngineRefs.ModHost.applyPatch("applyCostumeMcName", [stockMc, statsName, colorObj], null);
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function onPauseMouseWheel(e:MouseEvent):void
		{
			if (!m_pauseContent || m_pauseMaxScroll <= 0) return;
			setPauseScrollY(-m_pauseContent.y - (e.delta * 12));
		}

		private function onPauseThumbMouseDown(e:MouseEvent):void
		{
			var mainCls:* = EngineRefs.Main;
			var stg:* = (mainCls && mainCls.Root) ? mainCls.Root.stage : null;
			if (!stg || !m_pauseContent) return;
			m_scrollDragging = true;
			m_scrollDragStartY = stg.mouseY;
			m_scrollDragStartContentY = -m_pauseContent.y;
			m_scrollStage = stg;
			stg.addEventListener(MouseEvent.MOUSE_MOVE, onPauseScrollMouseMove);
			stg.addEventListener(MouseEvent.MOUSE_UP, onPauseScrollMouseUp);
		}

		private function onPauseScrollMouseMove(e:MouseEvent):void
		{
			if (!m_scrollDragging || !m_scrollStage || !m_pauseThumb) return;
			var avail:Number = Math.max(1, m_pauseTrackH - m_pauseThumb.height);
			var ratio:Number = m_pauseMaxScroll / avail;
			setPauseScrollY(m_scrollDragStartContentY + ((m_scrollStage.mouseY - m_scrollDragStartY) * ratio));
		}

		private function onPauseScrollMouseUp(e:MouseEvent):void
		{
			stopPauseScrollListeners();
		}

		private function setPauseScrollY(val:Number):void
		{
			if (!m_pauseContent) return;
			var clamped:Number = Math.max(0, Math.min(m_pauseMaxScroll, val));
			m_pauseContent.y = -clamped;
			if (m_pauseThumb && m_pauseMaxScroll > 0)
			{
				var avail:Number = Math.max(0, m_pauseTrackH - m_pauseThumb.height);
				m_pauseThumb.y = m_pauseTrackY + (clamped / m_pauseMaxScroll) * avail;
			};
		}

		private function stopPauseScrollListeners():void
		{
			m_scrollDragging = false;
			if (m_scrollStage)
			{
				try
				{
					m_scrollStage.removeEventListener(MouseEvent.MOUSE_MOVE, onPauseScrollMouseMove);
					m_scrollStage.removeEventListener(MouseEvent.MOUSE_UP, onPauseScrollMouseUp);
				}
				catch (err:*)
				{
				};
			};
			m_scrollStage = null;
		}

		public function removePauseOverlay():void
		{
			stopPauseScrollListeners();
			if (m_pauseThumb)
			{
				m_pauseThumb.removeEventListener(MouseEvent.MOUSE_DOWN, onPauseThumbMouseDown);
			};
			if (m_pausePanel)
			{
				m_pausePanel.removeEventListener(MouseEvent.MOUSE_WHEEL, onPauseMouseWheel);
				if (m_pausePanel.parent)
				{
					m_pausePanel.parent.removeChild(m_pausePanel);
				};
			};
			m_pausePanel = null;
			m_pauseContent = null;
			m_pauseThumb = null;
			m_pauseSig = "";
		}

		private function logPerilDetails(side:String, list:Array):void
		{
			if (!list) return;
			for (var i:int = 0; i < list.length; i++)
			{
				var p:Object = list[i];
				EngineRefs.gameLog("[classic_mode_plus]   " + side + ": " + p.name + " [" + (p.good ? "GOOD" : "BAD") + "] - " + p.description);
			};
		}

		private function playTickSfx():void
		{
			try
			{
				var dom:* = getClassicDomain();
				if (dom && dom.hasDefinition(TICK_SFX_CLASS))
				{
					var sndCls:Class = dom.getDefinition(TICK_SFX_CLASS) as Class;
					var snd:Sound = new sndCls() as Sound;
					if (snd)
					{
						snd.play();
						return;
					};
				};
				var sq:* = EngineRefs.SoundQueue;
				if (sq && sq.instance)
				{
					sq.instance.playSoundEffect("menu_hover");
				};
			}
			catch (err:*)
			{
			};
		}

		private function getClassicDomain():*
		{
			try
			{
				var rm:* = EngineRefs.ResourceManager;
				var res:* = rm ? rm.getResourceByID("classic_mode") : null;
				if (res && res.MC && res.MC.loaderInfo)
				{
					return res.MC.loaderInfo.applicationDomain;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private function getClassicModeClass():*
		{
			var dom:* = getClassicDomain();
			if (dom && dom.hasDefinition("ClassicMode"))
			{
				return dom.getDefinition("ClassicMode");
			};
			return null;
		}

		private static function isMasterHandEnemy(e:*):Boolean
		{
			if (!e) return false;
			try
			{
				if (("LinkageID" in e) && String(e.LinkageID).toLowerCase().indexOf("masterhand") >= 0) return true;
				if (("EnemyStats" in e) && e.EnemyStats && ("StatsName" in e.EnemyStats) && String(e.EnemyStats.StatsName).toLowerCase().indexOf("masterhand") >= 0) return true;
			}
			catch (err:*)
			{
			};
			return false;
		}

		public function showMatchStartCard(stageData:*, playerPerils:Array, opponentPerils:Array):void
		{
			removeMatchStartCard();
			if ((!playerPerils || playerPerils.length == 0) && (!opponentPerils || opponentPerils.length == 0))
			{
				return;
			};
			var mainCls:* = EngineRefs.Main;
			var root:DisplayObjectContainer = mainCls ? mainCls.Root as DisplayObjectContainer : null;
			if (!root) return;

			var cardW:Number = 252;
			var card:Sprite = new Sprite();
			card.mouseEnabled = false;
			card.mouseChildren = false;

			var hdr:TextField = new TextField();
			hdr.defaultTextFormat = new TextFormat("_sans", 10.5, 0xFFA726, true);
			hdr.autoSize = TextFieldAutoSize.LEFT;
			hdr.selectable = false;
			hdr.text = "ACTIVE PERILS";
			hdr.x = 10;
			hdr.y = 6;
			card.addChild(hdr);

			var curY:Number = 24;
			var sides:Array = [
				{ "label": "YOU", "col": "#90CAF9", "list": playerPerils },
				{ "label": "OPPONENT", "col": "#FFAB91", "list": opponentPerils }
			];
			for (var s:int = 0; s < sides.length; s++)
			{
				var list:Array = sides[s].list as Array;
				if (!list || list.length == 0) continue;
				var sh:TextField = new TextField();
				sh.autoSize = TextFieldAutoSize.LEFT;
				sh.selectable = false;
				sh.htmlText = "<font face='_sans' size='9.5' color='" + sides[s].col + "'><b>" + sides[s].label + "</b></font>";
				sh.x = 10;
				sh.y = curY;
				card.addChild(sh);
				curY += 15;

				for (var i:int = 0; i < list.length; i++)
				{
					var p:Object = list[i];
					var bd:BitmapData = getPerilIconBitmapData(p);
					if (bd)
					{
						var bmp:Bitmap = new Bitmap(bd, "auto", true);
						bmp.width = 13;
						bmp.height = 13;
						bmp.x = 12;
						bmp.y = curY + 1;
						bmp.transform.colorTransform = Boolean(p.good) ? GOOD_CT : BAD_CT;
						bmp.filters = [ICON_OUTLINE];
						card.addChild(bmp);
					};
					var tf:TextField = new TextField();
					tf.wordWrap = true;
					tf.multiline = true;
					tf.width = cardW - 36;
					tf.autoSize = TextFieldAutoSize.LEFT;
					tf.selectable = false;
					var cHex:String = Boolean(p.good) ? "#81C784" : "#E57373";
					tf.htmlText = "<font face='_sans' size='9.5' color='" + cHex + "'><b>" + p.name + "</b></font>"
						+ "<font face='_sans' size='9.5' color='#ECEFF1'> - " + p.description + "</font>";
					tf.x = 29;
					tf.y = curY - 1;
					card.addChild(tf);
					curY += Math.max(15, tf.height + 2);
				};
				curY += 3;
			};

			var cardH:Number = curY + 5;
			card.graphics.beginFill(0x0D1017, 0.88);
			card.graphics.lineStyle(1.5, 0xFFFFFF, 0.88);
			card.graphics.drawRoundRect(0, 0, cardW, cardH, 8, 8);
			card.graphics.endFill();

			m_matchCardTargetX = 640 - cardW - 10;
			card.x = 650;
			card.y = 48;
			root.addChild(card);
			m_matchCard = card;
			m_matchCardTick = 0;
		}

		public function tickMatchStartCard():void
		{
			if (!m_matchCard) return;
			m_matchCardTick++;
			var slideInFrames:int = 14;
			var holdEndFrame:int = 14 + 135;
			var slideOutEndFrame:int = holdEndFrame + 14;
			if (m_matchCardTick <= slideInFrames)
			{
				var tIn:Number = m_matchCardTick / slideInFrames;
				var easeIn:Number = 1 - Math.pow(1 - tIn, 3);
				m_matchCard.x = 650 + (m_matchCardTargetX - 650) * easeIn;
			}
			else if (m_matchCardTick <= holdEndFrame)
			{
				m_matchCard.x = m_matchCardTargetX;
			}
			else if (m_matchCardTick <= slideOutEndFrame)
			{
				var tOut:Number = (m_matchCardTick - holdEndFrame) / 14;
				var easeOut:Number = tOut * tOut * tOut;
				m_matchCard.x = m_matchCardTargetX + (650 - m_matchCardTargetX) * easeOut;
			}
			else
			{
				removeMatchStartCard();
			};
		}

		public function removeMatchStartCard():void
		{
			if (m_matchCard && m_matchCard.parent)
			{
				m_matchCard.parent.removeChild(m_matchCard);
			};
			m_matchCard = null;
			m_matchCardTick = 0;
		}

		private static function formatPerilIds(list:Array):String
		{
			if (!list || list.length == 0) return "";
			var out:Array = [];
			for (var i:int = 0; i < list.length; i++)
			{
				out.push(list[i].id);
			};
			return out.join(",");
		}

		private static function formatNames(list:Array):String
		{
			if (!list || list.length == 0) return "none";
			var out:Array = [];
			for (var i:int = 0; i < list.length; i++)
			{
				out.push(list[i].name);
			};
			return out.join("+");
		}
	}
}
