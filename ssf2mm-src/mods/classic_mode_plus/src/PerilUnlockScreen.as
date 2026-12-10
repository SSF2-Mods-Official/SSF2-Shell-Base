package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filters.GlowFilter;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Reuses the real vanilla `menu_postunlock` asset so Classic Plus / Special Smash
	 * unlocks look native, advancing on click or A/Start after the vanilla 60-frame delay.
	 */
	public class PerilUnlockScreen
	{
		private static const TITLE_GLOW:GlowFilter = new GlowFilter(0x000000, 1.0, 4, 4, 10, 2);

		private var m_queue:Array = [];
		private var m_host:Sprite = null;
		private var m_subMenu:MovieClip = null;
		private var m_delay:int = 0;
		private var m_ready:Boolean = false;
		private var m_keyLetGo:Boolean = false;
		private var m_onDone:Function = null;
		private var m_getIconFn:Function = null;

		public function PerilUnlockScreen(getIconFn:Function = null)
		{
			m_getIconFn = getIconFn;
		}

		public function get isShowing():Boolean
		{
			return m_host != null;
		}

		public function showQueue(items:Array, onDone:Function = null):void
		{
			if (!items || items.length == 0)
			{
				if (onDone != null) onDone();
				return;
			};
			m_queue = items.slice();
			m_onDone = onDone;
			showNext();
		}

		private function showNext():void
		{
			closeCurrent();
			if (!m_queue || m_queue.length == 0)
			{
				var cb:Function = m_onDone;
				m_onDone = null;
				if (cb != null) cb();
				return;
			};
			var item:Object = m_queue.shift();
			var mainCls:* = EngineRefs.Main;
			var st:* = (mainCls && mainCls.Root) ? mainCls.Root.stage : null;
			var rm:* = EngineRefs.ResourceManager;
			if (!st || !rm)
			{
				showNext();
				return;
			};

			m_host = new Sprite();
			m_host.name = "__peril_unlock_screen";
			try
			{
				m_subMenu = rm.getLibraryMC("menu_postunlock") as MovieClip;
			}
			catch (mcErr:*)
			{
				m_subMenu = null;
			};

			var w:Number = Number(mainCls.Width || 640);
			var h:Number = Number(mainCls.Height || 360);
			if (m_subMenu)
			{
				m_subMenu.gotoAndStop(1);
				m_subMenu.stop();
				m_subMenu.x = w * 0.5;
				m_subMenu.y = h * 0.5;
				stripStockArt(m_subMenu);
				m_host.addChild(m_subMenu);
			}
			else
			{
				m_host.graphics.beginFill(0x0B0E17, 0.96);
				m_host.graphics.drawRect(0, 0, w, h);
				m_host.graphics.endFill();
			};

			populateOverlay(m_host, item, w, h);
			st.addChild(m_host);

			try
			{
				var sq:* = EngineRefs.SoundQueue;
				if (sq && sq.instance)
				{
					sq.instance.playSoundEffect("menu_unlock");
				};
			}
			catch (sfxErr:*)
			{
			};

			m_delay = 60;
			m_ready = false;
			m_keyLetGo = false;
			m_host.addEventListener(MouseEvent.CLICK, onClick);
			m_host.addEventListener(Event.ENTER_FRAME, onFrame);
		}

		private function stripStockArt(mc:MovieClip):void
		{
			try
			{
				for (var i:int = mc.numChildren - 1; i >= 0; i--)
				{
					var ch:DisplayObject = mc.getChildAt(i);
					if (!ch) continue;
					if (ch is TextField)
					{
						TextField(ch).text = "";
						continue;
					};
					var nm:String = String(ch.name || "").toLowerCase();
					if (nm.indexOf("bg") >= 0 || nm.indexOf("back") >= 0 || nm.indexOf("frame") >= 0 || nm.indexOf("bar") >= 0)
					{
						continue;
					};
					if (ch.width < 500 || ch.height < 280)
					{
						ch.visible = false;
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function populateOverlay(host:Sprite, item:Object, w:Number, h:Number):void
		{
			var cx:Number = w * 0.5;
			var cy:Number = h * 0.5;

			if (item.peril && m_getIconFn != null)
			{
				var bd:BitmapData = m_getIconFn(item.peril) as BitmapData;
				if (bd)
				{
					var bmp:Bitmap = new Bitmap(bd, "auto", true);
					bmp.scaleX = 2.5;
					bmp.scaleY = 2.5;
					bmp.x = cx - (bmp.width * 0.5);
					bmp.y = cy - 58;
					bmp.filters = [TITLE_GLOW];
					host.addChild(bmp);
				};
			}
			else
			{
				var badge:Sprite = new Sprite();
				badge.graphics.lineStyle(3, 0xFFA726, 0.95);
				badge.graphics.beginFill(0x16213E, 0.95);
				badge.graphics.drawCircle(cx, cy - 28, 32);
				badge.graphics.endFill();
				host.addChild(badge);

				var mark:TextField = makeTf("!", 36, 0xFFA726, true, 64);
				mark.x = cx - 32;
				mark.y = cy - 52;
				host.addChild(mark);
			};

			var titleTf:TextField = makeTf(String(item.title || "UNLOCKED!"), 22, 0xFFE066, true, w - 60);
			titleTf.x = 30;
			titleTf.y = cy + 20;
			titleTf.filters = [TITLE_GLOW];
			host.addChild(titleTf);

			var subTf:TextField = makeTf(String(item.subtitle || ""), 13, 0xFFFFFF, false, w - 80);
			subTf.x = 40;
			subTf.y = cy + 56;
			subTf.filters = [TITLE_GLOW];
			host.addChild(subTf);
		}

		private function makeTf(txt:String, sz:int, col:uint, bold:Boolean, w:Number):TextField
		{
			var tf:TextField = new TextField();
			tf.width = w;
			tf.wordWrap = true;
			tf.multiline = true;
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.autoSize = TextFieldAutoSize.CENTER;
			var fmt:TextFormat = new TextFormat("_sans", sz, col, bold, null, null, null, null, TextFormatAlign.CENTER);
			tf.defaultTextFormat = fmt;
			tf.text = txt;
			return tf;
		}

		private function onClick(e:MouseEvent):void
		{
			m_ready = true;
		}

		private function onFrame(e:Event):void
		{
			if (m_delay > 0)
			{
				m_delay--;
				return;
			};
			var found:Boolean = false;
			try
			{
				var sd:* = EngineRefs.SaveData;
				var ctrls:* = sd ? sd.Controllers : null;
				if (ctrls)
				{
					for (var i:int = 0; i < ctrls.length && !m_ready; i++)
					{
						var c:* = ctrls[i];
						if (c && c.IsDown(c._BUTTON2))
						{
							if (m_keyLetGo) m_ready = true;
							found = true;
						};
					};
				};
			}
			catch (err:*)
			{
			};
			if (!found) m_keyLetGo = true;
			if (m_ready)
			{
				try
				{
					var sq:* = EngineRefs.SoundQueue;
					if (sq && sq.instance) sq.instance.playSoundEffect("menu_select");
				}
				catch (sErr:*)
				{
				};
				showNext();
			};
		}

		public function closeCurrent():void
		{
			if (m_host)
			{
				m_host.removeEventListener(MouseEvent.CLICK, onClick);
				m_host.removeEventListener(Event.ENTER_FRAME, onFrame);
				if (m_host.parent)
				{
					m_host.parent.removeChild(m_host);
				};
				m_host = null;
			};
			m_subMenu = null;
		}
	}
}
