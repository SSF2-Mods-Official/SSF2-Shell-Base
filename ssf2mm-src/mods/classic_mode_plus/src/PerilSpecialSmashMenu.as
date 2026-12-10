package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Adds the Extra Peril Modes + Peril Versus panel onto the right half of SpecialModeMenu
	 * without altering the vanilla Special Smash layout on the left.
	 */
	public class PerilSpecialSmashMenu
	{
		private var m_store:PerilSpecialSmashStore;
		private var m_getIconFn:Function;
		private var m_panel:Sprite = null;
		private var m_subMenu:MovieClip = null;
		private var m_rows:Array = [];
		private var m_versusBtn:Sprite = null;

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
			if (m_versusBtn)
			{
				m_versusBtn = null;
			};
			if (m_panel && m_panel.parent)
			{
				m_panel.parent.removeChild(m_panel);
			};
			m_panel = null;
			m_subMenu = null;
		}

		private function buildPanel(sub:MovieClip):void
		{
			m_panel = new Sprite();
			m_panel.name = "__peril_special_smash_panel";
			// Open right half of SpecialModeMenu (x: 24..304, y: -136..118 in centered subMenu coords)
			m_panel.x = 24;
			m_panel.y = -134;

			var panelW:Number = 278;
			var panelH:Number = 250;
			m_panel.graphics.lineStyle(2, 0x3C4256, 0.9);
			m_panel.graphics.beginFill(0x0B0E17, 0.88);
			m_panel.graphics.drawRoundRect(0, 0, panelW, panelH, 12);
			m_panel.graphics.endFill();

			var hdr:TextField = makeText("EXTRA PERIL MODES", 10, 0xFFA726, true, panelW, TextFormatAlign.CENTER);
			hdr.x = 0;
			hdr.y = 5;
			m_panel.addChild(hdr);

			var colW:Number = 130;
			var rowH:Number = 20;
			var startY:Number = 24;
			for (var i:int = 0; i < PerilSpecialSmashStore.EXTRA_MODES.length; i++)
			{
				var meta:Object = PerilSpecialSmashStore.EXTRA_MODES[i];
				var col:int = i % 2;
				var row:int = int(i / 2);
				var bx:Number = 7 + col * (colW + 4);
				var by:Number = startY + row * (rowH + 2);
				var btn:Sprite = buildModeButton(meta, colW, rowH);
				btn.x = bx;
				btn.y = by;
				m_panel.addChild(btn);
			};

			// Bottom Peril Versus banner button
			var vBtn:Sprite = buildVersusButton(panelW - 14, 24);
			vBtn.x = 7;
			vBtn.y = panelH - 30;
			m_panel.addChild(vBtn);
			m_versusBtn = vBtn;

			sub.addChild(m_panel);
			refreshVisuals();
		}

		private function buildModeButton(meta:Object, w:Number, h:Number):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.mouseChildren = false;
			var id:String = String(meta.id);
			var unlocked:Boolean = m_store.isModeUnlocked(id);

			if (unlocked && m_getIconFn != null)
			{
				var pObj:Object = PerilCatalog.findById(id);
				var bd:BitmapData = pObj ? (m_getIconFn(pObj) as BitmapData) : null;
				if (bd)
				{
					var bmp:Bitmap = new Bitmap(bd, "auto", true);
					bmp.width = 14;
					bmp.height = 14;
					bmp.x = 4;
					bmp.y = (h - 14) * 0.5;
					btn.addChild(bmp);
				};
			};

			var tf:TextField = makeText(unlocked ? String(meta.name) : "???", 9.5, unlocked ? 0xE8EAF0 : 0x6B7280, true, w - 24, TextFormatAlign.LEFT);
			tf.x = 20;
			tf.y = 2;
			btn.addChild(tf);

			var overFn:Function = function(e:MouseEvent):void
			{
				playSfx("menu_hover");
				if (m_subMenu && m_subMenu.modeDesc)
				{
					m_subMenu.modeDesc.text = unlocked ? String(meta.desc) : "Beat Classic Plus with this peril to unlock!";
				};
			};
			var outFn:Function = function(e:MouseEvent):void
			{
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
			m_rows.push({ "id": id, "btn": btn, "w": w, "h": h, "tf": tf, "over": overFn, "out": outFn, "click": clickFn });
			return btn;
		}

		private function buildVersusButton(w:Number, h:Number):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.mouseChildren = false;
			var unlocked:Boolean = m_store.isPerilVersusUnlocked();
			var tf:TextField = makeText(unlocked ? "PERIL VERSUS" : "??? (UNLOCK ALL 18 MODES)", 10.5, unlocked ? 0xFFFFFF : 0x6B7280, true, w - 8, TextFormatAlign.CENTER);
			tf.x = 4;
			tf.y = 3;
			btn.addChild(tf);
			btn.addEventListener(MouseEvent.MOUSE_OVER, function(e:MouseEvent):void
			{
				playSfx("menu_hover");
				if (m_subMenu && m_subMenu.modeDesc)
				{
					m_subMenu.modeDesc.text = m_store.isPerilVersusUnlocked()
						? "Roulette spins mid-match! Next hit claims the peril — lose all perils on KO!"
						: "Unlock all 18 Extra Peril Modes in Classic Plus to unlock Peril Versus!";
				};
			});
			btn.addEventListener(MouseEvent.MOUSE_OUT, function(e:MouseEvent):void
			{
				if (m_subMenu && m_subMenu.modeDesc) m_subMenu.modeDesc.text = "";
			});
			btn.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				if (!m_store.isPerilVersusUnlocked())
				{
					playSfx("menu_back");
					return;
				};
				playSfx("menu_select");
				m_store.perilVersusSelected = !m_store.perilVersusSelected;
				refreshVisuals();
			});
			m_rows.push({ "id": "__versus__", "btn": btn, "w": w, "h": h, "tf": tf, "over": null, "out": null, "click": null });
			return btn;
		}

		private function refreshVisuals():void
		{
			for (var i:int = 0; i < m_rows.length; i++)
			{
				var r:Object = m_rows[i];
				var btn:Sprite = r.btn as Sprite;
				if (!btn) continue;
				var isVersus:Boolean = (r.id == "__versus__");
				var unlocked:Boolean = isVersus ? m_store.isPerilVersusUnlocked() : m_store.isModeUnlocked(String(r.id));
				var active:Boolean = isVersus ? m_store.perilVersusSelected : Boolean(m_store.selectedModeIds[r.id]);
				btn.graphics.clear();
				if (!unlocked)
				{
					btn.graphics.beginFill(0x141926, 0.75);
					btn.graphics.lineStyle(1, 0x283044, 0.6);
				}
				else if (active)
				{
					btn.graphics.beginFill(isVersus ? 0xB91C1C : 0xA81818, 0.95);
					btn.graphics.lineStyle(1.5, 0xFFCC00, 0.95);
				}
				else
				{
					btn.graphics.beginFill(0x1B2234, 0.92);
					btn.graphics.lineStyle(1, 0x3D4866, 0.85);
				};
				btn.graphics.drawRoundRect(0, 0, Number(r.w), Number(r.h), 5);
				btn.graphics.endFill();
				if (r.tf is TextField)
				{
					TextField(r.tf).textColor = !unlocked ? 0x6B7280 : (active ? 0xFFFFFF : 0xD1D5DB);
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
			tf.height = sz + 8;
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
