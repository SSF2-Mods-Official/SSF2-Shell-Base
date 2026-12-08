package
{
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.utils.describeType;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.ui.Keyboard;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	import ssf2mm.shared.EngineRefs;
	import ssf2mm.shared.OptionsPad;
	import com.mcleodgaming.ssf2.audio.SoundQueue;
	import com.mcleodgaming.ssf2.menus.ModHubMenu;
	import com.mcleodgaming.ssf2.menus.OptionsPadBridge;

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
		private var m_hub:ModHubMenu;
		private var m_optionsMenu:*;
		private var m_optionsBox:*;
		private var m_backBtn:*;
		private var m_title:TextField;
		private var m_titleSize:int;
		private var m_keys:Boolean;
		private var m_hand:*;
		private var m_handLists:Array;
		private var m_list:*;
		private var m_anchor:*;
		private var m_rowX:Number;
		private var m_rowY:Number;
		private var m_rowStep:Number;
		private var m_hidden:Array;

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
			host.addHook("GROUP_MENU_NAV", onPadNav);
			host.addEventListener("mod_menu.open", onOpenRequest);
			host.addEventListener("mod_menu.showHub", onJukeboxClose);
			host.addEventListener("options_pad.join", onPadJoin);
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
					m_host["removeHook"]("GROUP_MENU_NAV", onPadNav);
					m_host["removeEventListener"]("mod_menu.open", onOpenRequest);
					m_host["removeEventListener"]("mod_menu.showHub", onJukeboxClose);
					m_host["removeEventListener"]("options_pad.join", onPadJoin);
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
				m_optionsMenu = menu;
				ensureOptionsButton(menu);
			}
			else if (m_screen == "hub" || m_screen == "mods")
			{
				m_screen = "";
				closePanel();
				if (MC && MC["optionsMenu"])
				{
					MC["optionsMenu"]["show"]();
				};
				EngineRefs.gameLog("[mod_menu] screen=options via=header-back");
			}
			else
			{
				closePanel();
			};
		}

		private function onOpenRequest(e:*):void
		{
			openHub();
		}

		private function onJukeboxClose(e:*):void
		{
			openHub();
			EngineRefs.gameLog("[mod_menu] screen=hub via=jukebox-close");
		}

		private function ensureOptionsButton(menu:*):void
		{
			var anchor:*;
			var parent:*;
			parent = optionsBox(menu);
			if (!parent)
			{
				return;
			};
			m_optionsBox = parent;
			anchor = findOptionsAnchor(parent);
			if (anchor && anchor.parent && hasAddChild(anchor.parent))
			{
				parent = anchor.parent;
			};
			m_list = parent;
			m_anchor = anchor;
			if (!m_button)
			{
				m_button = makeButton("Mod Menu", 140, 36, onOptionsClick);
				m_button.name = "mod_menu";
				m_button.x = -306;
				m_button.y = 93;
				m_button.addEventListener(MouseEvent.MOUSE_OVER, onOptionsOver);
				m_button.addEventListener(MouseEvent.MOUSE_OUT, onOptionsOut);
			};
			if (OptionsPad.showPlan(parent != null, m_button != null) == "skip")
			{
				EngineRefs.gameLog("[options_pad] skip name=mod_menu");
				return;
			};
			try
			{
				if (m_button.parent != parent)
				{
					parent.addChild(m_button);
				};
			}
			catch (addErr:*)
			{
				EngineRefs.gameLog("[options_pad] skip name=mod_menu");
				return;
			};
			OptionsPadBridge.attach(menu, m_button as MovieClip, onOptionsOver, onOptionsOut, onOptionsClick);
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

		private function onOptionsClick(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_select");
			setOptionsDesc("");
			openHub();
		}

		private function onOptionsOver(e:MouseEvent = null):void
		{
			paintModButton(m_button, true, 140, 36);
			SoundQueue.instance.playSoundEffect("menu_hover");
			setOptionsDesc("Open the hub for mods, stage select, character select, and the menu background.");
		}

		private function onOptionsOut(e:MouseEvent = null):void
		{
			paintModButton(m_button, false, 140, 36);
			setOptionsDesc("");
		}

		private function setOptionsDesc(text:String):void
		{
			var sub:*;
			sub = m_optionsMenu ? m_optionsMenu["SubMenu"] : null;
			if (sub && sub.desc_txt)
			{
				sub.desc_txt.text = text;
			};
		}

		private function onPadJoin(e:*):void
		{
			var data:Object;
			var clip:MovieClip;
			data = e ? e.data : null;
			clip = data ? (data.clip as MovieClip) : null;
			if (!clip || !data.menu)
			{
				return;
			};
			OptionsPadBridge.attach(data.menu, clip, data.over as Function, data.out as Function, data.press as Function);
		}

		private function onPadNav(ctx:Object):void
		{
			var node:*;
			var clip:*;
			var name:String;
			node = ctx ? ctx["node"] : null;
			clip = node ? node.clip : null;
			name = clip ? String(clip.name) : "";
			if (name == "sounds_btn" || name == "quality_btn" || name == "controls_btn" || name == "mod_menu" || name == "my_jukebox")
			{
				EngineRefs.gameLog("[options_pad] node=" + name);
			};
		}

		private function openHub():void
		{
			var MC:*;
			var options:*;
			MC = EngineRefs.MenuController;
			options = MC ? MC["optionsMenu"] : null;
			if (options)
			{
				try
				{
					if (options["killEvents"] is Function)
					{
						options["killEvents"]();
					};
				}
				catch (killErr:*)
				{
				};
				try
				{
					if (options["removeSelf"] is Function)
					{
						options["removeSelf"]();
					};
				}
				catch (err:*)
				{
				};
			};
			if (!m_hub)
			{
				m_hub = new ModHubMenu(m_host);
			};
			m_hub.show();
		}

		private function showHub(e:MouseEvent = null):void
		{
			m_screen = "hub";
			openPanel("Mod Menu");
			addRow("Turn mods on/off", showMods);
			addRow("Edit stage select screen", openStageEdit);
			addRow("Edit character select screen", openCssEdit);
			addRow("Change menu background", openBackground);
		}

		private function showOptions(e:MouseEvent = null):void
		{
			m_screen = "options";
			closePanel();
			EngineRefs.gameLog("[mod_menu] screen=options via=header-back");
		}

		private function showMods(e:MouseEvent = null):void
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

		private function openStageEdit(e:MouseEvent = null):void
		{
			closePanel();
			if (m_host)
			{
				m_host.emit("stage_editor.open", {"hub": true});
			};
		}

		private function openCssEdit(e:MouseEvent = null):void
		{
			closePanel();
			if (m_host)
			{
				m_host.emit("css_editor.open", {"hub": true});
			};
		}

		private function openBackground(e:MouseEvent = null):void
		{
			closePanel();
			if (m_host)
			{
				m_host.emit("menu_background.hubPick", {});
			};
		}

		private function openPanel(title:String):void
		{
			var host:*;
			closePanel();
			m_panel = new Sprite();
			m_panel.mouseEnabled = false;
			if (m_optionsBox && hasAddChild(m_optionsBox))
			{
				m_optionsBox.addChild(m_panel);
			}
			else
			{
				host = m_host ? m_host.stage : null;
				if (!host)
				{
					m_panel = null;
					return;
				};
				host.addChild(m_panel);
			};
			hideOptions();
			armChrome();
		}

		private function addRow(label:String, click:Function):Sprite
		{
			var btn:Sprite;
			var y:int;
			var x:int;
			x = 0;
			y = 0;
			if (m_panel)
			{
				y = m_panel.numChildren * 40;
			};
			btn = makeButton(label, 388, 34, click);
			btn.x = x;
			btn.y = y;
			if (m_panel)
			{
				m_panel.addChild(btn);
			};
			return btn;
		}

		private function makeButton(label:String, w:int, h:int, click:Function):MovieClip
		{
			var btn:MovieClip;
			var tf:TextField;
			btn = new MovieClip();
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

		private function hideOptions():void
		{
			var box:*;
			var i:int;
			var n:int;
			var child:*;
			restoreOptions();
			box = m_optionsBox;
			if (!box)
			{
				EngineRefs.gameLog("[mod_menu] screen=" + m_screen + " via=options-screen hidden=0");
				return;
			};
			m_rowX = -199;
			m_rowY = -80;
			m_hidden = [];
			try
			{
				n = int(box.numChildren);
			}
			catch (err:*)
			{
				n = 0;
			};
			i = 0;
			while (i < n)
			{
				child = box.getChildAt(i);
				if (child && child != m_panel && child.visible && !isChrome(child))
				{
					if (mentionsOption(child))
					{
						setModMenuText(child);
						i++;
						continue;
					};
					child.visible = false;
					try
					{
						child.mouseEnabled = false;
						child.mouseChildren = false;
					}
					catch (mouseErr:*)
					{
					};
					m_hidden.push(child);
				};
				i++;
			};
			if (m_panel)
			{
				m_panel.x = -199;
				m_panel.y = -80;
			};
			silenceHand();
			EngineRefs.gameLog("[mod_menu] screen=" + m_screen + " via=vault-chrome hidden=" + m_hidden.length + " group=-199,-80");
		}

		private function mentionsOption(node:*):Boolean
		{
			var tf:TextField;
			var i:int;
			var n:int;
			tf = node as TextField;
			if (tf && tf.text && tf.text.toLowerCase().indexOf("option") >= 0)
			{
				return true;
			};
			try
			{
				n = int(node.numChildren);
			}
			catch (err:*)
			{
				return false;
			};
			i = 0;
			while (i < n && i < 8)
			{
				if (mentionsOption(node.getChildAt(i)))
				{
					return true;
				};
				i++;
			};
			return false;
		}

		private function setModMenuText(node:*):void
		{
			var tf:TextField;
			var i:int;
			var n:int;
			tf = node as TextField;
			if (tf && tf.text && tf.text.toLowerCase().indexOf("option") >= 0)
			{
				if (!m_title)
				{
					m_title = tf;
					m_titleText = tf.text;
				};
				tf.text = "MOD MENU";
				tf.visible = true;
				return;
			};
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
				setModMenuText(node.getChildAt(i));
				i++;
			};
		}

		private function isChrome(child:*):Boolean
		{
			var name:String;
			name = "";
			try
			{
				name = String(child.name).toLowerCase();
			}
			catch (err:*)
			{
				name = "";
			};
			if (name.indexOf("bg") >= 0 || name.indexOf("back") >= 0 || name.indexOf("home") >= 0)
			{
				return true;
			};
			return false;
		}

		private function hideBranch(node:*):void
		{
			var i:int;
			var n:int;
			var child:*;
			var name:String;
			if (!node || node == m_panel)
			{
				return;
			};
			name = "";
			try
			{
				name = String(node.name).toLowerCase();
			}
			catch (err:*)
			{
				name = "";
			};
			if (name == "back_btn" || name == "home_btn" || name.indexOf("bg") >= 0)
			{
				try
				{
					n = int(node.numChildren);
				}
				catch (nestErr:*)
				{
					n = 0;
				};
				i = 0;
				while (i < n)
				{
					hideBranch(node.getChildAt(i));
					i++;
				};
				return;
			};
			if (node != m_optionsBox && node.parent == m_optionsBox || (name.indexOf("btn") >= 0))
			{
				if (node.visible)
				{
					node.visible = false;
					try
					{
						node.mouseEnabled = false;
						node.mouseChildren = false;
					}
					catch (mouseErr:*)
					{
					};
					m_hidden.push(node);
				};
				return;
			};
			try
			{
				n = int(node.numChildren);
			}
			catch (deepErr:*)
			{
				return;
			};
			i = 0;
			while (i < n)
			{
				child = node.getChildAt(i);
				hideBranch(child);
				i++;
			};
		}

		private function armChrome():void
		{
			var top:*;
			var back:*;
			top = readProp(m_optionsBox, "bg_top");
			if (!top)
			{
				top = readProp(m_optionsMenu, "bg_top");
			};
			back = top ? readProp(top, "back_btn") : null;
			if (back)
			{
				if (m_backBtn && m_backBtn != back)
				{
					m_backBtn.removeEventListener(MouseEvent.CLICK, onHeaderBack, true);
				};
				m_backBtn = back;
				m_backBtn.addEventListener(MouseEvent.CLICK, onHeaderBack, true, 0, true);
			};
			EngineRefs.gameLog("[mod_menu] chrome back=" + (back ? 1 : 0) + " top=" + (top ? 1 : 0) + " title=" + (m_title ? 1 : 0));
		}

		private function silenceHand():void
		{
			var names:Array;
			var i:int;
			var hand:*;
			var info:XML;
			var node:XML;
			names = ["selectHand", "m_selectHand", "hand", "m_hand"];
			hand = null;
			i = 0;
			while (!hand && i < names.length)
			{
				hand = readProp(m_optionsMenu, String(names[i]));
				if (!hand)
				{
					hand = readProp(m_optionsBox, String(names[i]));
				};
				i++;
			};
			m_hand = hand;
			if (!hand)
			{
				EngineRefs.gameLog("[mod_menu] hand=0");
				return;
			};
			m_handLists = [];
			try
			{
				info = describeType(hand);
			}
			catch (descErr:*)
			{
				info = null;
			};
			if (info)
			{
				for each (node in info.accessor)
				{
					stripHandList(hand, String(node.@name));
				};
				for each (node in info.variable)
				{
					stripHandList(hand, String(node.@name));
				};
			};
			EngineRefs.gameLog("[mod_menu] hand=1 lists=" + m_handLists.length);
		}

		private function stripHandList(hand:*, name:String):void
		{
			var list:*;
			var i:int;
			var n:int;
			var item:*;
			var removed:Array;
			list = readProp(hand, name);
			if (!list || !(list.splice is Function))
			{
				return;
			};
			try
			{
				n = int(list.length);
			}
			catch (err:*)
			{
				return;
			};
			if (n <= 0 || n > 40)
			{
				return;
			};
			removed = [];
			i = 0;
			while (i < n)
			{
				item = list[i];
				if (m_hidden && m_hidden.indexOf(item) >= 0)
				{
					removed.push(item);
					list.splice(i, 1);
					n--;
					if (hand["removeClickEventClipCheckBounds"] is Function)
					{
						hand["removeClickEventClipCheckBounds"](item);
					};
				}
				else
				{
					i++;
				};
			};
			if (removed.length > 0)
			{
				m_handLists.push({"list": list, "items": removed});
			};
		}

		private function restoreHand():void
		{
			var i:int;
			var saved:*;
			if (!m_hand || !m_handLists)
			{
				m_handLists = null;
				return;
			};
			i = 0;
			while (i < m_handLists.length)
			{
				saved = m_handLists[i];
				try
				{
					var j:int = 0;
					while (j < saved.items.length)
					{
						saved.list.push(saved.items[j]);
						j++;
					};
				}
				catch (err:*)
				{
				};
				i++;
			};
			m_handLists = null;
			m_hand = null;
		}

		private function onHeaderBack(e:MouseEvent):void
		{
			if (m_screen != "hub" && m_screen != "mods")
			{
				return;
			};
			e.stopImmediatePropagation();
			showOptions(null);
		}

		private function restoreOptions():void
		{
			var i:int;
			var child:*;
			if (!m_hidden)
			{
				return;
			};
			i = 0;
			while (i < m_hidden.length)
			{
				child = m_hidden[i];
				try
				{
					child.visible = true;
					child.mouseEnabled = true;
					child.mouseChildren = true;
				}
				catch (err:*)
				{
				};
				i++;
			};
			m_hidden = null;
			if (m_title)
			{
				m_title.text = m_titleText;
				m_title = null;
			};
		}

		private function closePanel():void
		{
			restoreHand();
			restoreOptions();
			if (m_panel && m_panel.parent)
			{
				m_panel.parent.removeChild(m_panel);
			};
			m_panel = null;
		}
	}
}
