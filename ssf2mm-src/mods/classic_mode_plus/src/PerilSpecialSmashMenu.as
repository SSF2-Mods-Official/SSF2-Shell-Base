package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.MouseEvent;
	import flash.filters.GlowFilter;
	import flash.geom.ColorTransform;
	import flash.geom.Rectangle;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Adds the Extra Peril Modes + Peril Versus panel onto the open right half of SpecialModeMenu,
	 * matching the vanilla Special Smash visual style (rounded black frame, flat grey grid tiles,
	 * black text & silhouette icons with white glow, crimson ON state) without overlapping vanilla buttons.
	 */
	public class PerilSpecialSmashMenu
	{
		private static const WHITE_GLOW:GlowFilter = new GlowFilter(0xFFFFFF, 0.92, 4.5, 4.5, 2.6, 2);
		private static const BLACK_GLOW:GlowFilter = new GlowFilter(0x000000, 0.95, 4.0, 4.0, 2.4, 2);
		private static const BLACK_ICON_CT:ColorTransform = new ColorTransform(0, 0, 0, 1, 0, 0, 0, 0);
		private static const WHITE_ICON_CT:ColorTransform = new ColorTransform(0, 0, 0, 1, 255, 255, 255, 0);
		private static const DIM_ICON_CT:ColorTransform = new ColorTransform(0, 0, 0, 0.45, 95, 95, 95, 0);

		private var m_store:PerilSpecialSmashStore;
		private var m_getIconFn:Function;
		private var m_panel:Sprite = null;
		private var m_subMenu:MovieClip = null;
		private var m_rows:Array = [];
		private var m_hoveredId:String = "";

		public function PerilSpecialSmashMenu(store:PerilSpecialSmashStore, getIconFn:Function)
		{
			m_store = store;
			m_getIconFn = getIconFn;
		}

		public function attachIfSpecialMenu(menu:*):void
		{
			detach();
			if (!menu || !m_store.isPanelUnlocked())
			{
				return;
			};
			var sub:MovieClip = null;
			try
			{
				sub = menu["SubMenu"] as MovieClip;
			}
			catch (err:*)
			{
				sub = null;
			};
			if (!sub) return;
			m_subMenu = sub;
			buildPanel(sub);
		}

		public function detach():void
		{
			for (var i:int = 0; i < m_rows.length; i++)
			{
				var r:Sprite = m_rows[i].btn as Sprite;
				if (r)
				{
					r.removeEventListener(MouseEvent.MOUSE_OVER, m_rows[i].over);
					r.removeEventListener(MouseEvent.MOUSE_OUT, m_rows[i].out);
					r.removeEventListener(MouseEvent.CLICK, m_rows[i].click);
				};
			};
			m_rows = [];
			m_hoveredId = "";
			if (m_panel && m_panel.parent)
			{
				m_panel.parent.removeChild(m_panel);
			};
			m_panel = null;
			m_subMenu = null;
		}

		private function measureVanillaBox(sub:MovieClip):Object
		{
			var rightEdge:Number = 76;
			var topEdge:Number = -132;
			var bottomEdge:Number = 122;
			var names:Array = ["mega_btn", "lightning_btn", "vengeance_btn", "egg_btn", "turbo_btn", "heavy_btn", "metal_btn", "ssf1_btn", "size_toggle"];
			var foundRight:Number = -9999;
			var foundTop:Number = 9999;
			var foundBottom:Number = -9999;
			for (var i:int = 0; i < names.length; i++)
			{
				try
				{
					var ch:DisplayObject = sub[names[i]] as DisplayObject;
					if (!ch) continue;
					var b:Rectangle = ch.getBounds(sub);
					if (b.width <= 0 || b.height <= 0) continue;
					if (b.right > foundRight) foundRight = b.right;
					if (b.top < foundTop) foundTop = b.top;
					if (b.bottom > foundBottom) foundBottom = b.bottom;
				}
				catch (err:*)
				{
				};
			};
			if (foundRight > -9000) rightEdge = foundRight;
			if (foundTop < 9000) topEdge = foundTop;
			if (foundBottom > -9000) bottomEdge = foundBottom;
			return { "right": rightEdge, "top": topEdge, "bottom": bottomEdge };
		}

		private function buildPanel(sub:MovieClip):void
		{
			var vb:Object = measureVanillaBox(sub);
			var panelX:Number = Math.round(Number(vb.right) + 12);
			var panelW:Number = Math.max(196, Math.min(228, Math.round(312 - panelX)));
			var panelY:Number = Math.round(Number(vb.top) - 6);
			var panelH:Number = Math.max(220, Math.round((Number(vb.bottom) - Number(vb.top)) + 12));

			m_panel = new Sprite();
			m_panel.name = "__peril_special_smash_panel";
			m_panel.x = panelX;
			m_panel.y = panelY;

			// Vanilla-matched outer rounded black frame (no blue border)
			m_panel.graphics.beginFill(0x000000, 0.86);
			m_panel.graphics.drawRoundRect(0, 0, panelW, panelH, 14);
			m_panel.graphics.endFill();

			var pad:Number = 8;
			var gap:Number = 3;
			var totalRows:int = 10; // 9 rows of 2 modes + 1 bottom row for Peril Versus
			var innerW:Number = panelW - pad * 2;
			var innerH:Number = panelH - pad * 2;
			var rowH:Number = Math.floor((innerH - gap * (totalRows - 1)) / totalRows);
			var colW:Number = Math.floor((innerW - gap) * 0.5);

			for (var i:int = 0; i < PerilSpecialSmashStore.EXTRA_MODES.length; i++)
			{
				var meta:Object = PerilSpecialSmashStore.EXTRA_MODES[i];
				var col:int = i % 2;
				var row:int = int(i / 2);
				var bx:Number = pad + col * (colW + gap);
				var by:Number = pad + row * (rowH + gap);
				var wUse:Number = (col == 1) ? (innerW - colW - gap) : colW;
				var btn:Sprite = buildModeButton(meta, wUse, rowH, col == 0 && row == 0, col == 1 && row == 0);
				btn.x = bx;
				btn.y = by;
				m_panel.addChild(btn);
			};

			// Full-width bottom row for Peril Versus (matches SUPER SMASH FLASH wide row)
			var vBy:Number = pad + 9 * (rowH + gap);
			var vBtn:Sprite = buildVersusButton(innerW, Math.max(rowH, innerH - 9 * (rowH + gap)));
			vBtn.x = pad;
			vBtn.y = vBy;
			m_panel.addChild(vBtn);

			sub.addChild(m_panel);
			refreshVisuals();
		}

		private function buildModeButton(meta:Object, w:Number, h:Number, roundTL:Boolean, roundTR:Boolean):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.mouseChildren = false;
			var id:String = String(meta.id);
			var unlocked:Boolean = m_store.isModeUnlocked(id);

			var bmp:Bitmap = null;
			if (unlocked && m_getIconFn != null)
			{
				var pObj:Object = PerilCatalog.findById(id);
				var bd:BitmapData = pObj ? (m_getIconFn(pObj) as BitmapData) : null;
				if (bd)
				{
					bmp = new Bitmap(bd, "auto", true);
					var iSz:Number = Math.min(13, h - 6);
					bmp.width = iSz;
					bmp.height = iSz;
					bmp.x = 5;
					bmp.y = (h - iSz) * 0.5;
					btn.addChild(bmp);
				};
			};

			var tf:TextField = makeText(unlocked ? String(meta.name) : "???", 8.5, 0x000000, true, w - 22, TextFormatAlign.CENTER);
			tf.x = 18;
			tf.y = Math.max(1, (h - tf.height) * 0.5 + 1);
			btn.addChild(tf);

			var overFn:Function = function(e:MouseEvent):void
			{
				m_hoveredId = id;
				playSfx("menu_hover");
				refreshVisuals();
				if (m_subMenu && m_subMenu.modeDesc)
				{
					m_subMenu.modeDesc.text = unlocked ? String(meta.desc) : "Beat Classic Plus with this peril to unlock!";
				};
			};
			var outFn:Function = function(e:MouseEvent):void
			{
				if (m_hoveredId == id) m_hoveredId = "";
				refreshVisuals();
				if (m_subMenu && m_subMenu.modeDesc)
				{
					m_subMenu.modeDesc.text = "";
				};
			};
			var clickFn:Function = function(e:MouseEvent):void
			{
				if (!m_store.isModeUnlocked(id))
				{
					playSfx("menu_back");
					return;
				};
				playSfx("menu_select");
				m_store.selectedModeIds[id] = !Boolean(m_store.selectedModeIds[id]);
				refreshVisuals();
			};
			btn.addEventListener(MouseEvent.MOUSE_OVER, overFn);
			btn.addEventListener(MouseEvent.MOUSE_OUT, outFn);
			btn.addEventListener(MouseEvent.CLICK, clickFn);
			m_rows.push({
				"id": id, "btn": btn, "w": w, "h": h, "tf": tf, "bmp": bmp,
				"tl": roundTL ? 8 : 0, "tr": roundTR ? 8 : 0, "bl": 0, "br": 0,
				"over": overFn, "out": outFn, "click": clickFn
			});
			return btn;
		}

		private function buildVersusButton(w:Number, h:Number):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.mouseChildren = false;
			var unlocked:Boolean = m_store.isPerilVersusUnlocked();
			var tf:TextField = makeText(unlocked ? "PERIL VERSUS" : "??? (UNLOCK ALL 18)", 10, 0x000000, true, w - 8, TextFormatAlign.CENTER);
			tf.x = 4;
			tf.y = Math.max(1, (h - tf.height) * 0.5 + 1);
			btn.addChild(tf);

			var overFn:Function = function(e:MouseEvent):void
			{
				m_hoveredId = "__versus__";
				playSfx("menu_hover");
				refreshVisuals();
				if (m_subMenu && m_subMenu.modeDesc)
				{
					m_subMenu.modeDesc.text = m_store.isPerilVersusUnlocked()
						? "Roulette spins mid-match! Next hit claims the peril — lose all perils on KO!"
						: "Unlock all 18 Extra Peril Modes in Classic Plus to unlock Peril Versus!";
				};
			};
			var outFn:Function = function(e:MouseEvent):void
			{
				if (m_hoveredId == "__versus__") m_hoveredId = "";
				refreshVisuals();
				if (m_subMenu && m_subMenu.modeDesc) m_subMenu.modeDesc.text = "";
			};
			var clickFn:Function = function(e:MouseEvent):void
			{
				if (!m_store.isPerilVersusUnlocked())
				{
					playSfx("menu_back");
					return;
				};
				playSfx("menu_select");
				m_store.perilVersusSelected = !m_store.perilVersusSelected;
				refreshVisuals();
			};
			btn.addEventListener(MouseEvent.MOUSE_OVER, overFn);
			btn.addEventListener(MouseEvent.MOUSE_OUT, outFn);
			btn.addEventListener(MouseEvent.CLICK, clickFn);
			m_rows.push({
				"id": "__versus__", "btn": btn, "w": w, "h": h, "tf": tf, "bmp": null,
				"tl": 0, "tr": 0, "bl": 8, "br": 8,
				"over": overFn, "out": outFn, "click": clickFn
			});
			return btn;
		}

		private function refreshVisuals():void
		{
			for (var i:int = 0; i < m_rows.length; i++)
			{
				var r:Object = m_rows[i];
				var btn:Sprite = r.btn as Sprite;
				if (!btn) continue;
				var id:String = String(r.id);
				var isVersus:Boolean = (id == "__versus__");
				var unlocked:Boolean = isVersus ? m_store.isPerilVersusUnlocked() : m_store.isModeUnlocked(id);
				var active:Boolean = isVersus ? m_store.perilVersusSelected : Boolean(m_store.selectedModeIds[id]);
				var hovered:Boolean = (m_hoveredId == id);

				btn.graphics.clear();
				var fillCol:uint = 0x3B3535;
				var fillAlpha:Number = 0.78;
				if (!unlocked)
				{
					fillCol = 0x1D1A1A;
					fillAlpha = 0.75;
				}
				else if (active)
				{
					fillCol = 0xB80000;
					fillAlpha = hovered ? 1.0 : 0.94;
				}
				else if (hovered)
				{
					fillCol = 0x564E4E;
					fillAlpha = 0.90;
				};
				btn.graphics.beginFill(fillCol, fillAlpha);
				btn.graphics.drawRoundRectComplex(0, 0, Number(r.w), Number(r.h), Number(r.tl), Number(r.tr), Number(r.bl), Number(r.br));
				btn.graphics.endFill();

				var tf:TextField = r.tf as TextField;
				if (tf)
				{
					if (!unlocked)
					{
						tf.textColor = 0x626262;
						tf.filters = [];
					}
					else if (active)
					{
						tf.textColor = 0xFFFFFF;
						tf.filters = [BLACK_GLOW];
					}
					else
					{
						tf.textColor = 0x000000;
						tf.filters = [WHITE_GLOW];
					};
				};

				var bmp:Bitmap = r.bmp as Bitmap;
				if (bmp)
				{
					if (!unlocked)
					{
						bmp.transform.colorTransform = DIM_ICON_CT;
						bmp.filters = [];
					}
					else if (active)
					{
						bmp.transform.colorTransform = WHITE_ICON_CT;
						bmp.filters = [BLACK_GLOW];
					}
					else
					{
						bmp.transform.colorTransform = BLACK_ICON_CT;
						bmp.filters = [WHITE_GLOW];
					};
				};
			};
		}

		private function makeText(txt:String, sz:Number, col:uint, bold:Boolean, w:Number, align:String):TextField
		{
			var tf:TextField = new TextField();
			tf.width = w;
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.autoSize = TextFieldAutoSize.NONE;
			tf.height = sz + 6;
			var fmt:TextFormat = new TextFormat("_sans", sz, col, bold, null, null, null, null, align);
			tf.defaultTextFormat = fmt;
			tf.text = txt;
			return tf;
		}

		private function playSfx(name:String):void
		{
			try
			{
				var sq:* = EngineRefs.SoundQueue;
				if (sq && sq.instance) sq.instance.playSoundEffect(name);
			}
			catch (err:*)
			{
			};
		}
	}
}
