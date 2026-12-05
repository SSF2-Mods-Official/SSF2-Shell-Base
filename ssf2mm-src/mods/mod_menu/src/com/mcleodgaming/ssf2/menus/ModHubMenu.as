package com.mcleodgaming.ssf2.menus
{
	import com.mcleodgaming.ssf2.Main;
	import com.mcleodgaming.ssf2.audio.SoundQueue;
	import com.mcleodgaming.ssf2.controllers.MenuController;
	import com.mcleodgaming.ssf2.util.ResourceManager;

	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	import _shared.EngineRefs;

	/**
	 * Own menu, same path as ReplaySelectMenu. Options is removed, this screen
	 * owns the gamepad mapper, and Back shows the Options menu again.
	 */
	public class ModHubMenu extends Menu
	{
		private var m_host:*;
		private var m_nodes:Array;
		private var m_page:String;

		public function ModHubMenu(host:*)
		{
			var i:int;
			var n:int;
			var child:MovieClip;
			super();
			m_host = host;
			m_page = "hub";
			m_subMenu = ResourceManager.getLibraryMC("menu_options");
			m_backgroundID = "space";
			m_container.addChild(m_subMenu);
			m_subMenu.x = Main.Width / 2;
			m_subMenu.y = Main.Height / 2;
			n = m_subMenu.numChildren;
			i = n - 1;
			while (i >= 0)
			{
				child = m_subMenu.getChildAt(i) as MovieClip;
				if (child && isStockButton(child.name))
				{
					m_subMenu.removeChild(child);
				};
				i--;
			};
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
			setMenuMappingFocus();
		}

		override public function killEvents():void
		{
			super.killEvents();
			m_subMenu.bg_top.back_btn.removeEventListener(MouseEvent.CLICK, onBack);
			m_subMenu.bg_top.home_btn.removeEventListener(MouseEvent.CLICK, onHome);
			Main.Root.stage.removeEventListener(Event.ENTER_FRAME, manageMenuMappings);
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
			step = 40;
			i = 0;
			while (i < labels.length)
			{
				clip = makeRow(String(labels[i]), i, step);
				node = new MenuMapperNode(clip);
				m_nodes.push(node);
				paintRow(clip, false);
				if (presses[i] != null)
				{
					HubRows.bindClick(clip, back == onBack ? i : -1, presses[i]);
				};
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

		private function makeRow(label:String, index:int, step:Number):MovieClip
		{
			var clip:MovieClip;
			var tf:TextField;
			clip = new MovieClip();
			clip.x = -199;
			clip.y = -80 + index * step;
			clip.buttonMode = true;
			clip.mouseChildren = false;
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 15, 0xB0B0B0, true);
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.mouseEnabled = false;
			tf.text = label.toUpperCase();
			tf.x = int((388 - tf.width) * 0.5);
			tf.y = int((34 - tf.height) * 0.5);
			clip.addChild(tf);
			clip.addEventListener(MouseEvent.MOUSE_OVER, function (e:MouseEvent):void
			{
				paintRow(clip, true);
			});
			clip.addEventListener(MouseEvent.MOUSE_OUT, function (e:MouseEvent):void
			{
				paintRow(clip, false);
			});
			return clip;
		}

		private function paintRow(clip:MovieClip, hot:Boolean):void
		{
			var tf:TextField;
			var i:int;
			if (!m_nodes)
			{
				return;
			};
			i = 0;
			while (i < m_nodes.length && m_nodes[i].clip != clip)
			{
				i++;
			};
			if (i >= m_nodes.length)
			{
				return;
			};
			clip.graphics.clear();
			clip.graphics.beginFill(hot ? 0xFFCC00 : 0x000000, 1);
			clip.graphics.lineStyle(1, 0x000000, 1);
			clip.graphics.drawRoundRect(0, 0, 388, 34, 8);
			clip.graphics.endFill();
			tf = clip.numChildren > 0 ? (clip.getChildAt(0) as TextField) : null;
			if (tf)
			{
				tf.textColor = hot ? 0x000000 : 0xB0B0B0;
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
			showModList();
		}

		private function showModList():void
		{
			var MH:*;
			var list:Array;
			var labels:Array;
			var presses:Array;
			var i:int;
			var info:*;
			MH = EngineRefs.ModHost;
			list = [];
			try
			{
				if (MH)
				{
					list = MH.getModList();
				};
			}
			catch (listErr:*)
			{
				list = [];
				EngineRefs.gameLog("[mod_menu] mods getModList fail " + listErr);
			};
			list = HubRows.toggleIds(list);
			labels = [];
			presses = [];
			i = 0;
			while (list && i < list.length)
			{
				info = list[i];
				i++;
				labels.push((MH.isModEnabled(info.id) ? "On  " : "Off  ") + String(info.name || info.id));
				presses.push(toggleMod(String(info.id)));
			};
			EngineRefs.gameLog("[mod_menu] screen=mods via=hub-row n=" + labels.length);
			labels.push("Back");
			presses.push(onHub);
			m_page = "mods";
			buildRows(labels, presses, onHub);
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
				showModList();
			};
		}

		private function onHub(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_back");
			m_page = "hub";
			buildHub();
			EngineRefs.gameLog("[mod_menu] screen=hub via=header-back");
		}

		private function onStage(e:MouseEvent = null):void
		{
			EngineRefs.gameLog("[mod_menu] screen=stage via=hub-row");
			leaveForTool();
			if (m_host)
			{
				m_host.emit("stage_editor.open", {"hub": true});
			};
		}

		private function onCss(e:MouseEvent = null):void
		{
			EngineRefs.gameLog("[mod_menu] screen=css via=hub-row");
			leaveForTool();
			if (m_host)
			{
				m_host.emit("css_editor.open", {"hub": true});
			};
		}

		private function onBackground(e:MouseEvent = null):void
		{
			EngineRefs.gameLog("[mod_menu] screen=background via=hub-row");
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
			if (m_page == "mods")
			{
				onHub(null);
				return;
			};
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
	}
}
