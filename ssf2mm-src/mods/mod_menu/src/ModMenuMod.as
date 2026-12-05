package
{
	import flash.desktop.Clipboard;
	import flash.desktop.ClipboardFormats;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Sprite;
	import flash.utils.describeType;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	import _shared.EngineRefs;

	/**
	 * Options-menu hub. A button sits with Sound, Quality, and Controls.
	 * It opens four choices: mods, stage editor, character select editor, menu background.
	 */
	public class ModMenuMod extends Sprite
	{
		private var m_host:*;
		private var m_button:Sprite;
		private var m_panel:Sprite;
		private var m_screen:String;
		private var m_nudgeStage:*;

		public function ModMenuMod()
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
			host.addHook("MENU_SHOW", onMenuShow);
			host.addEventListener("mod_menu.open", onOpenRequest);
			trace("[mod_menu] boot — Options button");
		}

		public function onBootEnd():void
		{
			closePanel();
			if (m_button && m_button.parent)
			{
				m_button.parent.removeChild(m_button);
			};
			m_button = null;
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
					m_host["removeEventListener"]("mod_menu.open", onOpenRequest);
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
		}

		private function onMenuShow(ctx:Object):void
		{
			var menu:*;
			var MC:*;
			if (!ctx)
			{
				return;
			};
			menu = ctx["menu"];
			MC = EngineRefs.MenuController;
			if (MC && menu == MC["optionsMenu"])
			{
				ensureOptionsButton(menu);
			};
		}

		private function onOpenRequest(e:*):void
		{
			showHub();
		}

		private function ensureOptionsButton(menu:*):void
		{
			var anchor:*;
			var parent:*;
			if (m_button && m_button.parent)
			{
				return;
			};
			parent = optionsBox(menu);
			if (!parent)
			{
				return;
			};
			anchor = findOptionsAnchor(parent);
			if (anchor && anchor.parent && hasAddChild(anchor.parent))
			{
				parent = anchor.parent;
			};
			m_button = makeButton("Mod Menu", 140, 36, onOptionsClick);
			m_button.x = -853 * 0.5 + 18;
			m_button.y = 480 * 0.5 - 36;
			try
			{
				parent.addChild(m_button);
			}
			catch (addErr:*)
			{
				m_button = null;
				return;
			};
			hookNudge();
		}

		private function hookNudge():void
		{
			var st:*;
			if (!m_host || m_nudgeStage)
			{
				return;
			};
			try
			{
				st = m_host.stage;
			}
			catch (err:*)
			{
				st = null;
			};
			if (!st)
			{
				return;
			};
			m_nudgeStage = st;
			st.addEventListener(KeyboardEvent.KEY_DOWN, onNudge, true, 200);
			EngineRefs.gameLog("[mod_menu] nudge on x=" + int(m_button.x) + " y=" + int(m_button.y));
		}

		private function onNudge(e:KeyboardEvent):void
		{
			var step:int;
			var line:String;
			if (!m_button || !m_button.visible)
			{
				return;
			};
			if (e.keyCode != 37 && e.keyCode != 38 && e.keyCode != 39 && e.keyCode != 40)
			{
				return;
			};
			e.stopImmediatePropagation();
			step = e.shiftKey ? 10 : 1;
			if (e.keyCode == 37)
			{
				m_button.x = m_button.x - step;
			}
			else if (e.keyCode == 39)
			{
				m_button.x = m_button.x + step;
			}
			else if (e.keyCode == 38)
			{
				m_button.y = m_button.y - step;
			}
			else
			{
				m_button.y = m_button.y + step;
			};
			line = "modMenu x=" + int(m_button.x) + " y=" + int(m_button.y);
			try
			{
				Clipboard.generalClipboard.setData(ClipboardFormats.TEXT_FORMAT, line);
			}
			catch (clipErr:*)
			{
			};
			EngineRefs.gameLog("[mod_menu] " + line);
		}

		private function optionsBox(menu:*):*
		{
			var names:Array;
			var i:int;
			var sub:*;
			var info:XML;
			var node:XML;
			names = ["SubMenu", "m_subMenu", "subMenu", "content", "m_content", "view", "m_view"];
			i = 0;
			while (i < names.length)
			{
				sub = readProp(menu, String(names[i]));
				if (hasAddChild(sub))
				{
					EngineRefs.gameLog("[mod_menu] options button box=" + names[i]);
					return sub;
				};
				i++;
			};
			try
			{
				info = describeType(menu);
			}
			catch (descErr:*)
			{
				info = null;
			};
			if (info)
			{
				for each (node in info.accessor)
				{
					sub = readProp(menu, String(node.@name));
					if (sub != menu && hasAddChild(sub))
					{
						EngineRefs.gameLog("[mod_menu] options button box=" + node.@name);
						return sub;
					};
				};
				for each (node in info.variable)
				{
					sub = readProp(menu, String(node.@name));
					if (hasAddChild(sub))
					{
						EngineRefs.gameLog("[mod_menu] options button box=" + node.@name);
						return sub;
					};
				};
			};
			EngineRefs.gameLog("[mod_menu] options button missing");
			return null;
		}

		private function readProp(obj:*, name:String):*
		{
			try
			{
				return obj[name];
			}
			catch (err:*)
			{
				return null;
			};
		}

		private function hasAddChild(obj:*):Boolean
		{
			var ok:Boolean;
			ok = false;
			try
			{
				ok = obj != null && (obj.addChild is Function);
			}
			catch (err:*)
			{
				ok = false;
			};
			return ok;
		}

		private function findOptionsAnchor(root:*):*
		{
			var best:*;
			var bestX:Number;
			best = null;
			bestX = -1;
			visit(root, 0, function (d:*):void
			{
				var label:String;
				label = labelOf(d);
				if (label == "sound" || label == "quality" || label == "controls")
				{
					if (d.x >= bestX)
					{
						best = d;
						bestX = d.x;
					};
				};
			});
			return best;
		}

		private function visit(node:*, depth:int, fn:Function):void
		{
			var i:int;
			var n:int;
			if (!node || depth > 6)
			{
				return;
			};
			fn(node);
			try
			{
				n = int(node.numChildren);
			}
			catch (err:*)
			{
				return;
			};
			i = 0;
			while (i < n)
			{
				visit(node.getChildAt(i), depth + 1, fn);
				i++;
			};
		}

		private function labelOf(d:*):String
		{
			var tf:TextField;
			var i:int;
			var n:int;
			var text:String;
			tf = d as TextField;
			if (tf && tf.text)
			{
				return tf.text.toLowerCase();
			};
			try
			{
				n = int(d.numChildren);
			}
			catch (err:*)
			{
				return "";
			};
			i = 0;
			while (i < n && i < 8)
			{
				text = labelOf(d.getChildAt(i));
				if (text == "sound" || text == "quality" || text == "controls")
				{
					return text;
				};
				i++;
			};
			return "";
		}

		private function onOptionsClick(e:MouseEvent):void
		{
			showHub();
		}

		private function showHub():void
		{
			m_screen = "hub";
			openPanel("Mod Menu");
			addRow("Turn mods on/off", showMods);
			addRow("Edit stage select screen", openStageEdit);
			addRow("Edit character select screen", openCssEdit);
			addRow("Change menu background", openBackground);
		}

		private function showMods():void
		{
			var MH:*;
			var list:Array;
			var i:int;
			var info:*;
			var on:Boolean;
			m_screen = "mods";
			openPanel("Mods");
			MH = EngineRefs.ModHost;
			list = (MH && MH["getModList"] is Function) ? (MH["getModList"]() as Array) : [];
			i = 0;
			while (list && i < list.length)
			{
				info = list[i];
				i++;
				if (!info || info.essential)
				{
					continue;
				};
				on = MH["isModEnabled"](info.id);
				addToggle(String(info.name || info.id), on, info.id);
			};
			addRow("Back", showHub);
		}

		private function addToggle(name:String, on:Boolean, id:String):void
		{
			var row:Sprite;
			row = addRow((on ? "On   " : "Off  ") + name, function (e:MouseEvent):void
			{
				var MH:* = EngineRefs.ModHost;
				if (MH && MH["setModEnabled"] is Function)
				{
					MH["setModEnabled"](id, !MH["isModEnabled"](id));
				};
				showMods();
			});
			row.alpha = on ? 1 : 0.4;
		}

		private function openStageEdit():void
		{
			closePanel();
			if (m_host)
			{
				m_host.emit("stage_editor.open", {"hub": true});
			};
		}

		private function openCssEdit():void
		{
			closePanel();
			if (m_host)
			{
				m_host.emit("css_editor.open", {"hub": true});
			};
		}

		private function openBackground():void
		{
			closePanel();
			if (m_host)
			{
				m_host.emit("menu_background.hubPick", {});
			};
		}

		private function openPanel(title:String):void
		{
			var st:*;
			var heading:TextField;
			closePanel();
			st = m_host ? m_host.stage : null;
			if (!st)
			{
				return;
			};
			m_panel = new Sprite();
			m_panel.graphics.beginFill(0x12121A, 0.94);
			m_panel.graphics.drawRect(0, 0, 420, 440);
			m_panel.graphics.endFill();
			m_panel.x = 216;
			m_panel.y = 20;
			heading = new TextField();
			heading.defaultTextFormat = new TextFormat("Arial", 20, 0xFFFFFF, true);
			heading.text = title;
			heading.x = 16;
			heading.y = 8;
			heading.width = 380;
			heading.height = 32;
			m_panel.addChild(heading);
			st.addChild(m_panel);
		}

		private function addRow(label:String, click:Function):Sprite
		{
			var btn:Sprite;
			var y:int;
			y = 48;
			if (m_panel)
			{
				y = 48 + (m_panel.numChildren - 1) * 40;
			};
			btn = makeButton(label, 388, 34, click);
			btn.x = 16;
			btn.y = y;
			if (m_panel)
			{
				m_panel.addChild(btn);
			};
			return btn;
		}

		private function makeButton(label:String, w:int, h:int, click:Function):Sprite
		{
			var btn:Sprite;
			var tf:TextField;
			btn = new Sprite();
			paintModButton(btn, false, w, h);
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 15, 0xB0B0B0, true);
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.mouseEnabled = false;
			tf.text = label.toUpperCase();
			tf.x = int((w - tf.width) * 0.5);
			tf.y = int((h - tf.height) * 0.5);
			btn.addChild(tf);
			btn.buttonMode = true;
			btn.mouseChildren = false;
			btn.addEventListener(MouseEvent.CLICK, click);
			btn.addEventListener(MouseEvent.MOUSE_OVER, function (e:MouseEvent):void
			{
				paintModButton(btn, true, w, h);
			});
			btn.addEventListener(MouseEvent.MOUSE_OUT, function (e:MouseEvent):void
			{
				paintModButton(btn, false, w, h);
			});
			return btn;
		}

		private function paintModButton(btn:Sprite, hot:Boolean, w:Number, h:Number):void
		{
			var tf:TextField;
			btn.graphics.clear();
			btn.graphics.beginFill(hot ? 0xFFCC00 : 0x000000, 1);
			btn.graphics.lineStyle(1, 0x000000, 1);
			btn.graphics.drawRoundRect(0, 0, w, h, 8);
			btn.graphics.endFill();
			tf = btn.numChildren > 0 ? (btn.getChildAt(0) as TextField) : null;
			if (tf)
			{
				tf.textColor = hot ? 0x000000 : 0xB0B0B0;
			};
		}

		private function closePanel():void
		{
			if (m_panel && m_panel.parent)
			{
				m_panel.parent.removeChild(m_panel);
			};
			m_panel = null;
		}
	}
}
