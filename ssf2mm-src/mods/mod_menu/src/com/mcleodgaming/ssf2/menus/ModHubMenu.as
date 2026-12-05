package com.mcleodgaming.ssf2.menus
{
	import com.mcleodgaming.ssf2.Main;
	import com.mcleodgaming.ssf2.audio.SoundQueue;
	import com.mcleodgaming.ssf2.controllers.MenuController;
	import com.mcleodgaming.ssf2.util.ResourceManager;

	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.ui.Keyboard;

	import _shared.EngineRefs;

	/**
	 * Own menu, same path as ReplaySelectMenu. Options is removed, this screen
	 * owns the gamepad mapper, and Back shows the Options menu again.
	 */
	public class ModHubMenu extends Menu
	{
		private var m_host:*;
		private var m_nodes:Array;
		private var m_title:TextField;
		private var m_titleSize:int;

		public function ModHubMenu(host:*)
		{
			var i:int;
			var n:int;
			var child:MovieClip;
			super();
			m_host = host;
			m_titleSize = 28;
			m_subMenu = ResourceManager.getLibraryMC("menu_options");
			m_backgroundID = "space";
			m_container.addChild(m_subMenu);
			m_subMenu.x = Main.Width / 2;
			m_subMenu.y = Main.Height / 2;
			n = m_subMenu.numChildren;
			i = 0;
			while (i < n)
			{
				child = m_subMenu.getChildAt(i) as MovieClip;
				if (child && isStockButton(child.name))
				{
					child.visible = false;
					child.mouseEnabled = false;
					child.mouseChildren = false;
				};
				i++;
			};
			m_title = new TextField();
			m_title.defaultTextFormat = new TextFormat("Arial", m_titleSize, 0x000000, true);
			m_title.autoSize = TextFieldAutoSize.LEFT;
			m_title.selectable = false;
			m_title.mouseEnabled = false;
			m_title.text = "MOD MENU";
			m_title.x = -180;
			m_title.y = -190;
			m_subMenu.addChild(m_title);
			buildHub();
		}

		override public function show():void
		{
			super.show();
			EngineRefs.gameLog("[mod_menu] screen=hub via=menu-mapper");
		}

		override public function makeEvents():void
		{
			if (m_showCount == 0)
			{
				findSubMenuButtons();
				findSpecificMenuButtons(m_subMenu.bg_top);
			};
			super.makeEvents();
			resetAllButtons();
			m_subMenu.bg_top.back_btn.addEventListener(MouseEvent.CLICK, onBack);
			m_subMenu.bg_top.home_btn.addEventListener(MouseEvent.CLICK, onHome);
			Main.Root.stage.addEventListener(Event.ENTER_FRAME, manageMenuMappings);
			Main.Root.stage.addEventListener(KeyboardEvent.KEY_DOWN, onTitleKey);
			Main.Root.stage.addEventListener(MouseEvent.MOUSE_WHEEL, onTitleWheel);
			setMenuMappingFocus();
		}

		override public function killEvents():void
		{
			super.killEvents();
			m_subMenu.bg_top.back_btn.removeEventListener(MouseEvent.CLICK, onBack);
			m_subMenu.bg_top.home_btn.removeEventListener(MouseEvent.CLICK, onHome);
			Main.Root.stage.removeEventListener(Event.ENTER_FRAME, manageMenuMappings);
			Main.Root.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onTitleKey);
			Main.Root.stage.removeEventListener(MouseEvent.MOUSE_WHEEL, onTitleWheel);
		}

		private function buildHub():void
		{
			var labels:Array;
			var presses:Array;
			labels = ["Turn mods on/off", "Edit stage select screen", "Edit character select screen", "Change menu background"];
			presses = [onMods, onStage, onCss, onBackground];
			buildRows(labels, presses, onBack);
		}

		private function buildRows(labels:Array, presses:Array, back:Function):void
		{
			var i:int;
			var clip:MovieClip;
			var node:MenuMapperNode;
			var step:Number;
			clearRows();
			m_nodes = [];
			step = 36;
			if (m_subMenu.quality_btn && m_subMenu.sounds_btn)
			{
				step = m_subMenu.quality_btn.y - m_subMenu.sounds_btn.y;
				if (step < 20)
				{
					step = 36;
				};
			};
			i = 0;
			while (i < labels.length)
			{
				clip = cloneButton(String(labels[i]), i, step);
				node = new MenuMapperNode(clip);
				m_nodes.push(node);
				m_subMenu.addChild(clip);
				i++;
			};
			i = 0;
			while (i < m_nodes.length)
			{
				m_nodes[i].updateNodes(i > 0 ? [m_nodes[i - 1]] : null, i < m_nodes.length - 1 ? [m_nodes[i + 1]] : null, i > 0 ? [m_nodes[i - 1]] : null, i < m_nodes.length - 1 ? [m_nodes[i + 1]] : null, onHover, null, presses[i], back);
				i++;
			};
			m_menuMapper = new MenuMapper(m_nodes[0]);
			m_menuMapper.init();
		}

		private function clearRows():void
		{
			var i:int;
			if (!m_nodes)
			{
				return;
			};
			i = 0;
			while (i < m_nodes.length)
			{
				if (m_nodes[i].clip && m_nodes[i].clip.parent)
				{
					m_nodes[i].clip.parent.removeChild(m_nodes[i].clip);
				};
				i++;
			};
			m_nodes = null;
		}

		private function cloneButton(label:String, index:int, step:Number):MovieClip
		{
			var src:MovieClip;
			var Btn:Class;
			var clip:MovieClip;
			src = m_subMenu.sounds_btn;
			Btn = src.constructor as Class;
			clip = new Btn();
			clip.x = -199;
			clip.y = -80 + index * step;
			clip.visible = true;
			clip.mouseEnabled = true;
			clip.mouseChildren = true;
			writeLabel(clip, label);
			return clip;
		}

		private function writeLabel(clip:MovieClip, label:String):void
		{
			var i:int;
			var tf:TextField;
			i = 0;
			while (i < clip.numChildren)
			{
				tf = clip.getChildAt(i) as TextField;
				if (tf)
				{
					tf.text = label.toUpperCase();
				};
				i++;
			};
		}

		private function isStockButton(name:String):Boolean
		{
			if (!name)
			{
				return false;
			};
			name = name.toLowerCase();
			if (name == "back_btn" || name == "home_btn")
			{
				return false;
			};
			return name.indexOf("_btn") >= 0;
		}

		private function onMods(e:MouseEvent = null):void
		{
			var MH:*;
			var list:Array;
			var labels:Array;
			var presses:Array;
			var i:int;
			var info:*;
			SoundQueue.instance.playSoundEffect("menu_select");
			MH = EngineRefs.ModHost;
			list = (MH && MH["getModList"] is Function) ? (MH["getModList"]() as Array) : [];
			labels = [];
			presses = [];
			i = 0;
			while (list && i < list.length && labels.length < 8)
			{
				info = list[i];
				i++;
				if (!info || info.essential)
				{
					continue;
				};
				labels.push((MH["isModEnabled"](info.id) ? "On  " : "Off  ") + String(info.name || info.id));
				presses.push(toggleMod(String(info.id)));
			};
			labels.push("Back");
			presses.push(onHub);
			buildRows(labels, presses, onHub);
			EngineRefs.gameLog("[mod_menu] screen=mods via=menu-mapper n=" + (labels.length - 1));
		}

		private function toggleMod(id:String):Function
		{
			return function (e:MouseEvent = null):void
			{
				var MH:* = EngineRefs.ModHost;
				if (MH && MH["setModEnabled"] is Function)
				{
					MH["setModEnabled"](id, !MH["isModEnabled"](id));
				};
				onMods(null);
			};
		}

		private function onHub(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_back");
			buildHub();
			EngineRefs.gameLog("[mod_menu] screen=hub via=menu-mapper");
		}

		private function onStage(e:MouseEvent = null):void
		{
			leaveForTool();
			if (m_host)
			{
				m_host.emit("stage_editor.open", {"hub": true});
			};
		}

		private function onCss(e:MouseEvent = null):void
		{
			leaveForTool();
			if (m_host)
			{
				m_host.emit("css_editor.open", {"hub": true});
			};
		}

		private function onBackground(e:MouseEvent = null):void
		{
			leaveForTool();
			if (m_host)
			{
				m_host.emit("menu_background.hubPick", {});
			};
		}

		private function leaveForTool():void
		{
			SoundQueue.instance.playSoundEffect("menu_select");
			removeSelf();
		}

		private function onBack(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_back");
			removeSelf();
			MenuController.optionsMenu.show();
			EngineRefs.gameLog("[mod_menu] screen=options via=header-back");
		}

		private function onHome(e:MouseEvent):void
		{
			SoundQueue.instance.playSoundEffect("menu_back");
			SoundQueue.instance.stopMusic();
			MenuController.removeAllMenus();
			MenuController.titleMenu.show();
		}

		private function onHover(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_hover");
		}

		private function onTitleKey(e:KeyboardEvent):void
		{
			if (!m_title)
			{
				return;
			};
			if (e.keyCode == Keyboard.LEFT)
			{
				m_title.x = m_title.x - 1;
			}
			else if (e.keyCode == Keyboard.RIGHT)
			{
				m_title.x = m_title.x + 1;
			}
			else if (e.keyCode == Keyboard.UP)
			{
				m_title.y = m_title.y - 1;
			}
			else if (e.keyCode == Keyboard.DOWN)
			{
				m_title.y = m_title.y + 1;
			}
			else
			{
				return;
			};
			EngineRefs.gameLog("[mod_menu] title x=" + int(m_title.x) + " y=" + int(m_title.y) + " size=" + m_titleSize);
		}

		private function onTitleWheel(e:MouseEvent):void
		{
			if (!m_title)
			{
				return;
			};
			m_titleSize = m_titleSize + (e.delta > 0 ? 1 : -1);
			if (m_titleSize < 8)
			{
				m_titleSize = 8;
			};
			if (m_titleSize > 72)
			{
				m_titleSize = 72;
			};
			m_title.defaultTextFormat = new TextFormat("Arial", m_titleSize, 0x000000, true);
			m_title.text = "MOD MENU";
			EngineRefs.gameLog("[mod_menu] title x=" + int(m_title.x) + " y=" + int(m_title.y) + " size=" + m_titleSize);
		}
	}
}
