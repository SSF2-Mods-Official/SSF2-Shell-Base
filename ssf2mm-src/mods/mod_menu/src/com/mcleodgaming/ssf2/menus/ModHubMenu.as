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
	import flash.utils.getTimer;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Own menu, same path as ReplaySelectMenu. Options is removed, this screen
	 * owns the gamepad mapper, and Back shows the Options menu again.
	 */
	public class ModHubMenu extends Menu
	{
		private var m_host:*;
		private var m_nodes:Array;
		private var m_page:String;
		private var m_pad:MenuMapper;
		private var m_list:MovieClip;
		private var m_mask:MovieClip;
		private var m_bar:MovieClip;
		private var m_group:MovieClip;
		private var m_drag:Boolean;
		private var m_upOk:Boolean;
		private var m_downOk:Boolean;
		private var m_leftOk:Boolean;
		private var m_rightOk:Boolean;
		private var m_aOk:Boolean;
		private var m_bOk:Boolean;
		private var m_confirmCooldownUntil:int;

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
			m_upOk = false;
			m_downOk = false;
			m_leftOk = false;
			m_rightOk = false;
			m_aOk = false;
			m_bOk = false;
			m_confirmCooldownUntil = getTimer() + 180;
			m_subMenu.bg_top.back_btn.addEventListener(MouseEvent.CLICK, onBack);
			m_subMenu.bg_top.home_btn.addEventListener(MouseEvent.CLICK, onHome);
			Main.Root.stage.addEventListener(Event.ENTER_FRAME, manageMenuMappings);
			Main.Root.stage.addEventListener(MouseEvent.MOUSE_WHEEL, onWheel);
			logOptionsGone();
		}

		override public function manageMenuMappings(e:Event):void
		{
			var SD:*;
			var list:*;
			var c:*;
			var i:int;
			var moved:Boolean;
			if (!m_pad)
			{
				return;
			};
			SD = EngineRefs.SaveData;
			list = SD ? SD["Controllers"] : null;
			if (!list)
			{
				return;
			};
			moved = false;
			i = 0;
			while (i < list.length)
			{
				c = list[i];
				i++;
				if (!c || !(c["IsDown"] is Function))
				{
					continue;
				};
				if (Boolean(c["IsDown"](c["_DOWN"])))
				{
					moved = true;
					if (m_downOk)
					{
						m_downOk = false;
						m_pad.down();
						followPad();
						logPad("down");
					};
				};
				if (Boolean(c["IsDown"](c["_UP"])))
				{
					moved = true;
					if (m_upOk)
					{
						m_upOk = false;
						m_pad.up();
						followPad();
						logPad("up");
					};
				};
				if (Boolean(c["IsDown"](c["_LEFT"])))
				{
					moved = true;
					if (m_leftOk)
					{
						m_leftOk = false;
						m_pad.left();
						logPad("left");
					};
				};
				if (Boolean(c["IsDown"](c["_RIGHT"])))
				{
					moved = true;
					if (m_rightOk)
					{
						m_rightOk = false;
						m_pad.right();
						logPad("right");
					};
				};
				if (Boolean(c["IsDown"](c["_BUTTON2"])))
				{
					moved = true;
					if (m_aOk && getTimer() >= m_confirmCooldownUntil)
					{
						m_aOk = false;
						m_confirmCooldownUntil = getTimer() + 180;
						m_pad.press();
						logPad("press");
					};
				};
				if (Boolean(c["IsDown"](c["_BUTTON1"])))
				{
					moved = true;
					if (m_bOk && getTimer() >= m_confirmCooldownUntil)
					{
						m_bOk = false;
						m_confirmCooldownUntil = getTimer() + 180;
						m_pad.back();
						logPad("back");
					};
				};
			};
			if (!moved)
			{
				m_upOk = true;
				m_downOk = true;
				m_leftOk = true;
				m_rightOk = true;
				m_aOk = true;
				m_bOk = true;
			};
		}

		override public function killEvents():void
		{
			super.killEvents();
			m_subMenu.bg_top.back_btn.removeEventListener(MouseEvent.CLICK, onBack);
			m_subMenu.bg_top.home_btn.removeEventListener(MouseEvent.CLICK, onHome);
			Main.Root.stage.removeEventListener(Event.ENTER_FRAME, manageMenuMappings);
			Main.Root.stage.removeEventListener(MouseEvent.MOUSE_WHEEL, onWheel);
			Main.Root.stage.removeEventListener(MouseEvent.MOUSE_MOVE, onBarMove);
			Main.Root.stage.removeEventListener(MouseEvent.MOUSE_UP, onBarUp);
		}

		private function buildHub():void
		{
			var labels:Array;
			var presses:Array;
			labels = ["Turn mods on/off", "Edit stage select screen", "Edit character select screen", "Change menu background", "Change menu music"];
			presses = [onMods, onStage, onCss, onBackground, onMenuMusic];
			buildRows(labels, presses, onBack);
		}

		private function currentFocusIndex():int
		{
			var i:int;
			var clip:MovieClip;
			if (!m_pad || !m_pad.currentNode || !m_nodes)
			{
				return 0;
			};
			clip = m_pad.currentNode.clip;
			i = 0;
			while (i < m_nodes.length)
			{
				if (m_nodes[i].clip == clip)
				{
					return i;
				};
				i++;
			};
			return 0;
		}

		private function focusIndex(idx:int):void
		{
			if (m_pad && m_nodes && idx >= 0 && idx < m_nodes.length)
			{
				m_pad.currentNode = m_nodes[idx];
				followPad();
			};
		}

		private function isGameLogEnabled():Boolean
		{
			var GL:* = EngineRefs.ssf2("util.GameLogCtl");
			if (GL && ("isEnabled" in GL) && GL["isEnabled"] is Function)
			{
				return Boolean(GL["isEnabled"]());
			};
			return true;
		}

		private function onToggleGameLog(e:MouseEvent = null):void
		{
			var saved:int = currentFocusIndex();
			var GL:* = EngineRefs.ssf2("util.GameLogCtl");
			if (GL && ("setEnabled" in GL) && GL["setEnabled"] is Function)
			{
				GL["setEnabled"](!isGameLogEnabled());
			};
			SoundQueue.instance.playSoundEffect("menu_select");
			showModList();
			focusIndex(saved);
		}

		private function buildRows(labels:Array, presses:Array, back:Function):void
		{
			m_aOk = false;
			m_bOk = false;
			m_confirmCooldownUntil = getTimer() + 180;
			var i:int;
			var clip:MovieClip;
			var node:MenuMapperNode;
			var step:Number;
			clearRows();
			m_list = null;
			m_nodes = [];
			step = 40;
			i = 0;
			while (i < labels.length)
			{
				clip = makeRow(String(labels[i]), i, step, m_page == "mods" ? HubRows.modsOrigin() : -120);
				node = new MenuMapperNode(clip);
				m_nodes.push(node);
				paintRow(clip, false);
				if (presses[i] != null)
				{
					HubRows.bindClick(clip, back == onBack ? i : -1, presses[i]);
				};
				if (!m_group)
				{
					m_group = new MovieClip();
					m_subMenu.addChild(m_group);
				};
				if (!m_list)
				{
					m_list = new MovieClip();
					m_group.addChild(m_list);
				};
				m_list.addChild(clip);
				i++;
			};
			i = 0;
			while (i < m_nodes.length)
			{
				m_nodes[i].updateNodes(i > 0 ? [m_nodes[i - 1]] : null, i < m_nodes.length - 1 ? [m_nodes[i + 1]] : null, i > 0 ? [m_nodes[i - 1]] : null, i < m_nodes.length - 1 ? [m_nodes[i + 1]] : null, onHover, onRowOut, presses[i], back);
				i++;
			};
			m_pad = new MenuMapper(m_nodes[0]);
			m_pad.init();
			m_upOk = true;
			m_downOk = true;
			m_leftOk = true;
			m_rightOk = true;
			m_aOk = true;
			m_bOk = true;
			fitList();
			followPad();
		}

		private function fitList():void
		{
			var view:int;
			var origin:Number;
			view = m_page == "mods" ? 6 : 7;
			origin = m_page == "mods" ? HubRows.modsOrigin() : -120;
			if (!m_list)
			{
				return;
			};
			if (m_mask && m_mask.parent)
			{
				m_mask.parent.removeChild(m_mask);
			};
			if (m_bar && m_bar.parent)
			{
				m_bar.parent.removeChild(m_bar);
			};
			m_mask = null;
			m_bar = null;
			m_list.mask = null;
			m_list.y = 0;
			if (!m_nodes || m_nodes.length <= view)
			{
				return;
			};
			m_mask = new MovieClip();
			m_mask.graphics.beginFill(0x000000, 1);
			m_mask.graphics.drawRect(-210, origin, 400, view * 40);
			m_mask.graphics.endFill();
			m_group.addChild(m_mask);
			m_list.mask = m_mask;
			m_bar = new MovieClip();
			m_bar.x = 192;
			m_bar.y = origin;
			m_bar.buttonMode = true;
			m_bar.addEventListener(MouseEvent.MOUSE_DOWN, onBarDown);
			m_group.addChild(m_bar);
			placeGroup();
		}

		private function placeGroup():void
		{
			if (!m_group || m_page != "mods")
			{
				return;
			};
			m_group.x = 0;
			m_group.y = 34;
		}

		private function onBarDown(e:MouseEvent):void
		{
			m_drag = true;
			Main.Root.stage.addEventListener(MouseEvent.MOUSE_MOVE, onBarMove);
			Main.Root.stage.addEventListener(MouseEvent.MOUSE_UP, onBarUp);
			onBarMove(e);
		}

		private function onBarUp(e:MouseEvent):void
		{
			m_drag = false;
			Main.Root.stage.removeEventListener(MouseEvent.MOUSE_MOVE, onBarMove);
			Main.Root.stage.removeEventListener(MouseEvent.MOUSE_UP, onBarUp);
		}

		private function onBarMove(e:MouseEvent):void
		{
			var view:int;
			var track:Number;
			var box:Object;
			var travel:Number;
			var top:int;
			var index:int;
			var t:Number;
			if (!m_drag || !m_bar || !m_nodes || !m_pad)
			{
				return;
			};
			view = 6;
			track = view * 40;
			box = HubRows.thumbBox(m_nodes.length, 0, view, track);
			travel = track - Number(box.h);
			t = 0;
			if (travel > 0)
			{
				t = (m_bar.mouseY - Number(box.h) * 0.5) / travel;
			};
			if (t < 0)
			{
				t = 0;
			};
			if (t > 1)
			{
				t = 1;
			};
			top = int(t * (m_nodes.length - view) + 0.5);
			index = top + view - 1;
			if (index < 0)
			{
				index = 0;
			};
			if (index >= m_nodes.length)
			{
				index = m_nodes.length - 1;
			};
			m_pad.currentNode = m_nodes[index];
			followPad();
		}

		private function followPad():void
		{
			var i:int;
			var clip:MovieClip;
			if (!m_list || !m_pad || !m_pad.currentNode || !m_nodes)
			{
				return;
			};
			clip = m_pad.currentNode.clip;
			i = 0;
			while (i < m_nodes.length && m_nodes[i].clip != clip)
			{
				i++;
			};
			m_list.y = HubRows.listY(m_nodes.length, i, m_page == "mods" ? 6 : 7, 40);
			paintFocus();
			paintThumb(i);
		}

		private function paintFocus():void
		{
			var i:int;
			var hot:Boolean;
			if (!m_nodes)
			{
				return;
			};
			i = 0;
			while (i < m_nodes.length)
			{
				hot = m_pad && m_pad.currentNode && m_nodes[i].clip == m_pad.currentNode.clip;
				paintRow(m_nodes[i].clip, hot);
				i++;
			};
		}

		private function paintThumb(index:int):void
		{
			var box:Object;
			var view:int;
			if (!m_bar || !m_nodes)
			{
				return;
			};
			view = m_page == "mods" ? 6 : 7;
			box = HubRows.thumbBox(m_nodes.length, index, view, view * 40);
			m_bar.graphics.clear();
			m_bar.graphics.beginFill(0x222222, 1);
			m_bar.graphics.drawRect(0, 0, 20, view * 40);
			m_bar.graphics.endFill();
			m_bar.graphics.beginFill(0xFFCC00, 1);
			m_bar.graphics.drawRect(2, Number(box.y), 16, Number(box.h));
			m_bar.graphics.endFill();
		}

		private function onWheel(e:MouseEvent):void
		{
			var i:int;
			if (!m_pad || !m_nodes || m_nodes.length <= (m_page == "mods" ? 6 : 7))
			{
				return;
			};
			i = 0;
			while (i < m_nodes.length && m_pad.currentNode && m_nodes[i].clip != m_pad.currentNode.clip)
			{
				i++;
			};
			if (e.delta < 0 && i < m_nodes.length - 1)
			{
				m_pad.down();
			};
			if (e.delta > 0 && i > 0)
			{
				m_pad.up();
			};
			followPad();
		}

		private function logPad(dir:String):void
		{
			var clip:MovieClip;
			var tf:TextField;
			var label:String;
			var i:int;
			label = "";
			clip = m_pad && m_pad.currentNode ? m_pad.currentNode.clip : null;
			tf = clip && clip.numChildren > 0 ? (clip.getChildAt(0) as TextField) : null;
			if (tf)
			{
				label = tf.text;
			};
			i = 0;
			while (m_nodes && i < m_nodes.length && m_nodes[i].clip != clip)
			{
				i++;
			};
			EngineRefs.gameLog("[mod_menu] pad dir=" + dir + " node=" + i + " label=" + label);
		}

		private function logOptionsGone():void
		{
			var MC:*;
			var options:*;
			var on:int;
			on = 0;
			try
			{
				MC = EngineRefs.MenuController;
				options = MC ? MC["optionsMenu"] : null;
				if (options && options["isOnscreen"] is Function && options["isOnscreen"]())
				{
					on = 1;
					if (options["killEvents"] is Function)
					{
						options["killEvents"]();
					};
					if (options["removeSelf"] is Function)
					{
						options["removeSelf"]();
					};
				};
			}
			catch (err:*)
			{
			};
			EngineRefs.gameLog("[mod_menu] pad=hub options=" + on);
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
			if (m_list && m_list.parent)
			{
				m_list.parent.removeChild(m_list);
			};
			m_list = null;
			if (m_mask && m_mask.parent)
			{
				m_mask.parent.removeChild(m_mask);
			};
			m_mask = null;
			if (m_bar && m_bar.parent)
			{
				m_bar.parent.removeChild(m_bar);
			};
			m_bar = null;
		}

		private function makeRow(label:String, index:int, step:Number, origin:Number = -120):MovieClip
		{
			var clip:MovieClip;
			var tf:TextField;
			clip = new MovieClip();
			clip.x = -199;
			clip.y = origin + index * step;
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
			clip.hubIndex = index;
			clip.addEventListener(MouseEvent.MOUSE_OVER, function (e:MouseEvent):void
			{
				paintRow(clip, true);
				SoundQueue.instance.playSoundEffect("menu_hover");
				setDesc(rowBlurb(int(clip.hubIndex)));
			});
			clip.addEventListener(MouseEvent.MOUSE_OUT, function (e:MouseEvent):void
			{
				paintRow(clip, false);
				setDesc("");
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
			var id:String;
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
				id = info ? String(info.id || "") : "";
				if (id.toLowerCase() != "rumble")
				{
					continue;
				};
				labels.push((MH.isModEnabled(info.id) ? "On  " : "Off  ") + String(info.name || info.id));
				presses.push(toggleMod(String(info.id)));
			};
			labels.push((isGameLogEnabled() ? "On  " : "Off  ") + "Game Log");
			presses.push(onToggleGameLog);
			EngineRefs.gameLog("[mod_menu] screen=mods via=hub-row n=" + labels.length);
			m_page = "mods";
			buildRows(labels, presses, onHub);
			placeGroup();
			EngineRefs.gameLog("[mod_menu] mods x=0 y=34");
		}

		private function toggleMod(id:String):Function
		{
			return function (e:MouseEvent = null):void
			{
				var saved:int = currentFocusIndex();
				var MH:* = EngineRefs.ModHost;
				if (MH && MH["setModEnabled"] is Function)
				{
					MH["setModEnabled"](id, !MH["isModEnabled"](id));
				};
				SoundQueue.instance.playSoundEffect("menu_select");
				showModList();
				focusIndex(saved);
			};
		}

		private function rowBlurb(index:int):String
		{
			if (m_page == "mods")
			{
				if (m_nodes && index >= 0 && index < m_nodes.length)
				{
					var clip:MovieClip = m_nodes[index].clip;
					var tf:TextField = clip && clip.numChildren > 0 ? (clip.getChildAt(0) as TextField) : null;
					var txt:String = tf ? tf.text.toLowerCase() : "";
					if (txt.indexOf("game log") >= 0)
					{
						return "Turn game.log disk logging on or off.";
					};
					if (txt.indexOf("rumble") >= 0)
					{
						return "Turn controller rumble on or off.";
					};
				};
				return "";
			};
			return HubRows.blurb(index);
		}

		private function onHub(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_back");
			m_page = "hub";
			buildHub();
			if (m_group)
			{
				m_group.x = 0;
				m_group.y = 0;
			};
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
			var MC:*;
			var menu:*;
			var on:Boolean;
			EngineRefs.gameLog("[mod_menu] screen=background via=hub-row");
			SoundQueue.instance.playSoundEffect("menu_select");
			on = false;
			if (m_host)
			{
				m_host.emit("menu_background.hubPick", {});
			};
			try
			{
				MC = EngineRefs.MenuController;
				menu = MC ? MC["stageSelectMenu"] : null;
				on = menu && menu["isOnscreen"] is Function && menu["isOnscreen"]();
			}
			catch (err:*)
			{
				on = false;
			};
			if (on)
			{
				removeSelf();
			}
			else
			{
				EngineRefs.gameLog("[mod_menu] screen=background fail=no-show");
			};
		}

		private function leaveForTool():void
		{
			SoundQueue.instance.playSoundEffect("menu_select");
			removeSelf();
		}

		private function onMenuMusic(e:MouseEvent = null):void
		{
			EngineRefs.gameLog("[mod_menu] screen=music via=hub-row");
			leaveForTool();
			if (m_host)
			{
				m_host.emit("music_player.openMenuPlaylist", {});
			};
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
			var clip:MovieClip;
			SoundQueue.instance.playSoundEffect("menu_hover");
			clip = m_pad && m_pad.currentNode ? m_pad.currentNode.clip : null;
			setDesc(clip ? rowBlurb(int(clip.hubIndex)) : "");
			if (clip)
			{
				paintRow(clip, true);
			};
		}

		private function onRowOut(e:MouseEvent = null):void
		{
			var clip:MovieClip;
			clip = m_pad && m_pad.currentNode ? m_pad.currentNode.clip : null;
			if (clip)
			{
				paintRow(clip, false);
			};
			setDesc("");
		}

		private function setDesc(text:String):void
		{
			if (m_subMenu && m_subMenu.desc_txt)
			{
				m_subMenu.desc_txt.text = text;
			};
		}
	}
}
