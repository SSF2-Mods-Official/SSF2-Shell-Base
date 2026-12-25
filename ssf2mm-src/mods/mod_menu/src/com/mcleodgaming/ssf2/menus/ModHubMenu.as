package com.mcleodgaming.ssf2.menus
{
	import com.mcleodgaming.ssf2.Main;
	import com.mcleodgaming.ssf2.audio.SoundQueue;
	import com.mcleodgaming.ssf2.controllers.MenuController;
	import com.mcleodgaming.ssf2.util.ResourceManager;

	import flash.desktop.NativeApplication;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.net.FileFilter;
	import flash.net.URLRequest;
	import flash.net.navigateToURL;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import flash.utils.getTimer;
	import flash.utils.setTimeout;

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
		private var m_introPanel:Sprite;
		private var m_introSelectedKey:String = "";
		private var m_introScroll:int = 0;
		private var m_introMaxScroll:int = 0;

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
			if (m_host && ("setSessionFlag" in m_host))
			{
				try { m_host.setSessionFlag("mod_menu.open", true); } catch (sfErr:*) {};
			};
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
			clearIntroPanel();
			if (m_host && ("setSessionFlag" in m_host))
			{
				try { m_host.setSessionFlag("mod_menu.open", false); } catch (sfErr:*) {};
			};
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
			// Organized 2-column x 4-row grid:
			// Left: Gameplay & Captures | Right: Look & Sound
			labels = [
				"Turn mods on/off",          "Change menu background",
				"Edit character select",     "Change menu music",
				"Edit stage select",         "Manage game intros",
				"Match recordings",          "Announcer & SFX"
			];
			presses = [
				onMods,       onBackground,
				onCss,        onMenuMusic,
				onStage,      onIntros,
				onRecordings, onAudioPacks
			];
			buildHubGrid(labels, presses, onBack);
		}

		private function buildHubGrid(labels:Array, presses:Array, back:Function):void
		{
			m_aOk = false;
			m_bOk = false;
			m_confirmCooldownUntil = getTimer() + 180;
			var i:int;
			var col:int;
			var row:int;
			var clip:MovieClip;
			var node:MenuMapperNode;
			var colW:Number = 264;
			var rowH:Number = 40;
			var gapX:Number = 16;
			var stepY:Number = 50;
			var startX:Number = -(colW + gapX * 0.5);
			var originY:Number = -102;
			clearRows();
			m_list = null;
			m_nodes = [];
			if (!m_group)
			{
				m_group = new MovieClip();
				m_subMenu.addChild(m_group);
			};
			m_group.x = 0;
			m_group.y = 0;
			m_list = new MovieClip();
			m_group.addChild(m_list);

			i = 0;
			while (i < labels.length)
			{
				col = i % 2;
				row = int(i / 2);
				clip = makeRowSized(String(labels[i]), i, startX + col * (colW + gapX), originY + row * stepY, colW, rowH, 14);
				node = new MenuMapperNode(clip);
				m_nodes.push(node);
				paintRow(clip, false);
				if (presses[i] != null)
				{
					HubRows.bindClick(clip, i, presses[i]);
				};
				m_list.addChild(clip);
				i++;
			};

			var totalRows:int = int((labels.length + 1) / 2);
			i = 0;
			while (i < m_nodes.length)
			{
				col = i % 2;
				row = int(i / 2);
				var upIdx:int = (row > 0) ? (i - 2) : -1;
				var downIdx:int = (row + 1 < totalRows && i + 2 < m_nodes.length) ? (i + 2) : -1;
				var leftIdx:int = (col == 1) ? (i - 1) : -1;
				var rightIdx:int = (col == 0 && i + 1 < m_nodes.length) ? (i + 1) : -1;
				m_nodes[i].updateNodes(
					upIdx >= 0 ? [m_nodes[upIdx]] : null,
					downIdx >= 0 ? [m_nodes[downIdx]] : null,
					leftIdx >= 0 ? [m_nodes[leftIdx]] : null,
					rightIdx >= 0 ? [m_nodes[rightIdx]] : null,
					onHover, onRowOut, presses[i], back
				);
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
			followPad();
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
			view = (m_page == "mods" || m_page == "intros" || m_page == "audio") ? 6 : 7;
			origin = (m_page == "mods" || m_page == "intros" || m_page == "audio") ? HubRows.modsOrigin() : -120;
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
			if (!m_group || (m_page != "mods" && m_page != "intros" && m_page != "audio"))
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
			m_list.y = (m_page == "hub" || m_page == "audio" || m_page == "recordings")
				? 0
				: HubRows.listY(m_nodes.length, i, m_page == "mods" ? 6 : 7, 40);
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
			if (m_page == "intros" && m_introPanel && m_introMaxScroll > 0)
			{
				if (e.delta < 0 && m_introScroll < m_introMaxScroll)
				{
					m_introScroll++;
					showIntrosList(0);
				}
				else if (e.delta > 0 && m_introScroll > 0)
				{
					m_introScroll--;
					showIntrosList(0);
				};
				return;
			};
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

		private function clearIntroPanel():void
		{
			if (m_introPanel && m_introPanel.parent)
			{
				m_introPanel.parent.removeChild(m_introPanel);
			};
			m_introPanel = null;
		}

		private function clearRows():void
		{
			var i:int;
			clearIntroPanel();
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
			return makeRowSized(label, index, -199, origin + index * step, 388, 34, 15);
		}

		private function makeRowSized(label:String, index:int, rx:Number, ry:Number, rw:Number, rh:Number, fontSize:int):MovieClip
		{
			var clip:MovieClip;
			var tf:TextField;
			clip = new MovieClip();
			clip.x = rx;
			clip.y = ry;
			clip.rowW = rw;
			clip.rowH = rh;
			clip.buttonMode = true;
			clip.mouseChildren = false;
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", fontSize, 0xB0B0B0, true);
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.mouseEnabled = false;
			tf.text = label.toUpperCase();
			if (tf.width > rw - 16)
			{
				var sc:Number = (rw - 16) / tf.width;
				tf.scaleX = sc;
				tf.scaleY = sc;
			};
			tf.x = int((rw - tf.width) * 0.5);
			tf.y = int((rh - tf.height) * 0.5);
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
			var rw:Number = ("rowW" in clip && Number(clip.rowW) > 0) ? Number(clip.rowW) : 388;
			var rh:Number = ("rowH" in clip && Number(clip.rowH) > 0) ? Number(clip.rowH) : 34;
			clip.graphics.clear();
			clip.graphics.beginFill(hot ? 0xFFCC00 : 0x000000, 1);
			clip.graphics.lineStyle(1, 0x000000, 1);
			clip.graphics.drawRoundRect(0, 0, rw, rh, 8);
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
				var idLow:String = id.toLowerCase();
				if (idLow != "rumble" && idLow != "stadium_tv" && idLow != "roa_buddies" && idLow != "dynamic_ai_recovery" && idLow != "perf_boost")
				{
					continue;
				};
				var isOn:Boolean = Boolean(MH.isModEnabled(info.id));
				labels.push((isOn ? "On  " : "Off  ") + String(info.name || info.id));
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
				if (String(id).toLowerCase() == "perhaps_sandbag" && MH && MH["hasPatch"] is Function && MH["hasPatch"]("perhaps_sandbag.toggle"))
				{
					MH["applyPatch"]("perhaps_sandbag.toggle", [], null);
				}
				else if (MH && MH["setModEnabled"] is Function)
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
			if (m_page == "recordings")
			{
				if (index == 0) return "Automatically record matches to MP4 with 4K thumbnails.";
				if (index == 1) return "Discord (<10MB 360p), High (720p), or Max (Native 6 Mbps).";
				if (index == 2) return "How many auto-recorded matches to keep before pruning old ones.";
				if (index == 3) return "Open Documents/SSF2 Recordings in Windows Explorer.";
				return "";
			};
			if (m_page == "intros")
			{
				if (index == 0)
				{
					return "Cycle startup intro mode (Default, Skip, Random, stock, or custom).";
				};
				if (index == 1)
				{
					return "Preview the currently selected intro right now.";
				};
				if (index == 2)
				{
					return "Open expansions/intros in Explorer to add .flv / .mp4 intro videos.";
				};
				var pObj:Object = readBootPrefsObj();
				if (String(pObj.bootIntro || "default").toLowerCase() == "random")
				{
					return "Toggle whether this intro is included in the Random pool.";
				};
				return "Select this intro to play on game startup.";
			};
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
					if (txt.indexOf("sprite preview") >= 0)
					{
						return "Show animated fighters inside Character Select boxes.";
					};
				};
				return "";
			};
			if (m_page == "audio")
			{
				if (index == 0)
				{
					return "Cycle active Announcer pack (or Default). Drop .swf or .mp3 files in expansions/announcer/<Name>/.";
				};
				if (index == 1)
				{
					return "Cycle active SFX pack (or Default). Drop .swf or .mp3 files in expansions/sfx/<Name>/.";
				};
				if (index == 2)
				{
					return "Open expansions/announcer in Explorer to add custom announcer packs.";
				};
				if (index == 3)
				{
					return "Open expansions/sfx in Explorer to add custom SFX packs.";
				};
				if (index == 4)
				{
					return isVoicesPlusInstalled()
						? "Alternate Voices Plus is already installed. Press Jump on Character Select to cycle voice alts."
						: "Send Alternate Voices Plus to Mod Manager for automatic download & install (closes game).";
				};
				return "";
			};
			return HubRows.blurb(index);
		}

		public function openIntrosDirect():void
		{
			showIntrosList(0);
		}

		private function onIntros(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_select");
			showIntrosList(0);
		}

		private function onAudioPacks(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_select");
			showAudioPacksPage(0);
		}

		private function scanAudioPackNames(category:String):Array
		{
			var out:Array = [];
			try
			{
				var dir:File = File.applicationDirectory.resolvePath("expansions/" + category);
				if (dir && dir.exists && dir.isDirectory)
				{
					var entries:Array = dir.getDirectoryListing();
					for (var i:int = 0; i < entries.length; i++)
					{
						var sub:File = entries[i] as File;
						if (!sub || !sub.isDirectory)
						{
							continue;
						};
						var name:String = String(sub.name || "");
						if (!name || name.charAt(0) == "." || name.charAt(0) == "_")
						{
							continue;
						};
						out.push(name);
					};
				};
			}
			catch (err:*)
			{
			};
			out.sort(Array.CASEINSENSITIVE);
			return out;
		}

		private function showAudioPacksPage(focusIdx:int = 0):void
		{
			clearIntroPanel();
			var prefs:Object = readBootPrefsObj();
			var annPacks:Array = scanAudioPackNames("announcer");
			var sfxPacks:Array = scanAudioPackNames("sfx");
			var curAnn:String = prefs.announcerPack ? String(prefs.announcerPack) : "";
			var curSfx:String = prefs.sfxPack ? String(prefs.sfxPack) : "";
			if (curAnn && annPacks.indexOf(curAnn) < 0) curAnn = "";
			if (curSfx && sfxPacks.indexOf(curSfx) < 0) curSfx = "";

			var vpInstalled:Boolean = isVoicesPlusInstalled();
			var labels:Array = [
				"Announcer: " + (curAnn || "Default"),
				"SFX: " + (curSfx || "Default"),
				"Open announcer folder",
				"Open SFX folder",
				vpInstalled ? "Voices Plus (Installed)" : "Download Voices Plus"
			];
			var presses:Array = [
				function (e:MouseEvent = null):void
				{
					var opts:Array = [""].concat(annPacks);
					var idx:int = opts.indexOf(curAnn);
					var next:String = String(opts[(idx + 1) % opts.length]);
					var p:Object = readBootPrefsObj();
					p.announcerPack = next;
					writeBootPrefsObj(p);
					reloadAudioPacksAndPreview("narrator_choose");
					showAudioPacksPage(0);
				},
				function (e:MouseEvent = null):void
				{
					var opts:Array = [""].concat(sfxPacks);
					var idx:int = opts.indexOf(curSfx);
					var next:String = String(opts[(idx + 1) % opts.length]);
					var p:Object = readBootPrefsObj();
					p.sfxPack = next;
					writeBootPrefsObj(p);
					reloadAudioPacksAndPreview("menu_select");
					showAudioPacksPage(1);
				},
				function (e:MouseEvent = null):void
				{
					if (vpInstalled)
					{
						SoundQueue.instance.playSoundEffect("menu_back");
						return;
					};
					SoundQueue.instance.playSoundEffect("menu_select");
					try
					{
						var adir:File = writableAppFile("expansions/announcer");
						if (!adir.exists) adir.createDirectory();
						adir.openWithDefaultApplication();
					}
					catch (openErr:*)
					{
						EngineRefs.gameLog("[mod_menu] open announcer folder err " + openErr);
					};
				},
				function (e:MouseEvent = null):void
				{
					if (vpInstalled)
					{
						SoundQueue.instance.playSoundEffect("menu_back");
						return;
					};
					SoundQueue.instance.playSoundEffect("menu_select");
					try
					{
						var sdir:File = writableAppFile("expansions/sfx");
						if (!sdir.exists) sdir.createDirectory();
						sdir.openWithDefaultApplication();
					}
					catch (openErr:*)
					{
						EngineRefs.gameLog("[mod_menu] open sfx folder err " + openErr);
					};
				},
				function (e:MouseEvent = null):void
				{
					if (vpInstalled)
					{
						SoundQueue.instance.playSoundEffect("menu_back");
						return;
					};
					SoundQueue.instance.playSoundEffect("menu_select");
					var gdriveUrl:String = "https://drive.google.com/file/d/1hCp4cLyOXuJmwpUXWRr56gqSgGpNnLiv/view?usp=sharing";
					var oneClickUrl:String = "ssf2mm:" + gdriveUrl + ",Mod,641874";
					try
					{
						navigateToURL(new URLRequest(oneClickUrl));
						EngineRefs.gameLog("[mod_menu] voices_plus handoff url=" + oneClickUrl);
						setTimeout(function ():void
						{
							try { NativeApplication.nativeApplication.exit(0); } catch (exitErr:*) {}
						}, 350);
					}
					catch (mmErr:*)
					{
						EngineRefs.gameLog("[mod_menu] voices_plus handoff err " + mmErr + " -> fallback browser");
						try { navigateToURL(new URLRequest(gdriveUrl)); } catch (webErr:*) {}
					};
				}
			];

			m_page = "audio";
			buildRows(labels, presses, onHub);
			if (vpInstalled && m_nodes && m_nodes.length > 4 && m_nodes[4] && m_nodes[4].clip)
			{
				m_nodes[4].clip.alpha = 0.45;
			};
			placeGroup();
			focusIndex(focusIdx);
			EngineRefs.gameLog("[mod_menu] screen=audio ann=" + (curAnn || "Default") + " sfx=" + (curSfx || "Default") + " vp=" + (vpInstalled ? 1 : 0));
		}

		private function isVoicesPlusInstalled():Boolean
		{
			try
			{
				var gbFile:File = File.applicationDirectory.resolvePath("expansions/user/gamebanana-installs.json");
				if (gbFile && gbFile.exists)
				{
					var fs:FileStream = new FileStream();
					fs.open(gbFile, FileMode.READ);
					var raw:String = fs.readUTFBytes(fs.bytesAvailable);
					fs.close();
					if (raw && raw.indexOf("641874") >= 0) return true;
				};
				var charDir:File = File.applicationDirectory.resolvePath("expansions/character");
				if (charDir && charDir.exists && charDir.isDirectory)
				{
					var dirs:Array = charDir.getDirectoryListing();
					for (var i:int = 0; i < dirs.length; i++)
					{
						var d:File = dirs[i] as File;
						if (!d || !d.isDirectory) continue;
						var infoFile:File = d.resolvePath("info.json");
						if (!infoFile.exists) continue;
						var s:FileStream = new FileStream();
						s.open(infoFile, FileMode.READ);
						var txt:String = s.readUTFBytes(s.bytesAvailable);
						s.close();
						if (txt && txt.indexOf("641874") >= 0) return true;
					};
				};
			}
			catch (err:*) {}
			return false;
		}

		private function reloadAudioPacksAndPreview(soundId:String):void
		{
			if (!m_host)
			{
				setTimeout(function ():void
				{
					try { SoundQueue.instance.playSoundEffect(soundId); } catch (sndErr:*) {};
				}, 150);
				return;
			}
			var played:Boolean = false;
			var onReady:Function = null;
			var playOnce:Function = function ():void
			{
				if (played) return;
				played = true;
				if (onReady != null)
				{
					try { m_host.removeEventListener("audio_packs.ready", onReady); } catch (rmErr:*) {};
				}
				try { SoundQueue.instance.playSoundEffect(soundId); } catch (sndErr:*) {};
			};
			onReady = function (ev:* = null):void
			{
				playOnce();
			};
			try { m_host.addEventListener("audio_packs.ready", onReady); } catch (addErr:*) {};
			try { m_host.emit("audio_packs.reload"); } catch (evErr:*) {};
			setTimeout(playOnce, 500);
		}

		private function readBootPrefsObj():Object
		{
			var f:File;
			var s:FileStream;
			var raw:String;
			var obj:Object = {};
			try
			{
				f = File.applicationDirectory.resolvePath("expansions/state/boot.json");
				if (f && f.exists)
				{
					s = new FileStream();
					s.open(f, FileMode.READ);
					raw = s.readUTFBytes(s.bytesAvailable);
					s.close();
					obj = JSON.parse(raw) || {};
				};
			}
			catch (err:*)
			{
				obj = {};
			};
			if (!obj.bootIntro)
			{
				obj.bootIntro = "default";
			};
			if (!(obj.randomPoolKeys is Array))
			{
				obj.randomPoolKeys = ["default", "v09", "v08"];
			};
			return obj;
		}

		private function writableAppFile(relPath:String):File
		{
			var appRef:File = File.applicationDirectory.resolvePath(relPath);
			return new File(appRef.nativePath);
		}

		private function writeBootPrefsObj(obj:Object):void
		{
			var f:File;
			var s:FileStream;
			try
			{
				f = writableAppFile("expansions/state/boot.json");
				if (f.parent && !f.parent.exists)
				{
					f.parent.createDirectory();
				};
				s = new FileStream();
				s.open(f, FileMode.WRITE);
				s.writeUTFBytes(JSON.stringify(obj, null, 2));
				s.close();
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[mod_menu] boot.json write err " + err);
			};
		}

		private function scanCustomIntros(prefs:Object = null):Array
		{
			var out:Array = [];
			var labelById:Object = {};
			try
			{
				if (prefs && prefs.customs is Array)
				{
					for (var ci:int = 0; ci < prefs.customs.length; ci++)
					{
						var ce:Object = prefs.customs[ci];
						if (ce && ce.id && ce.label)
						{
							labelById[String(ce.id).toLowerCase()] = String(ce.label);
						};
					};
				};
				if (prefs && prefs.randomPool is Array)
				{
					for (var ri:int = 0; ri < prefs.randomPool.length; ri++)
					{
						var re:Object = prefs.randomPool[ri];
						if (re && re.bootIntro && re.bootIntroLabel)
						{
							var rk:String = String(re.bootIntro).toLowerCase();
							if (rk.indexOf("custom:") == 0 && !labelById[rk.substr(7)])
							{
								labelById[rk.substr(7)] = String(re.bootIntroLabel);
							};
						};
					};
				};
			}
			catch (lblErr:*)
			{
			};
			try
			{
				var dir:File = File.applicationDirectory.resolvePath("expansions/intros");
				if (!dir || !dir.exists || !dir.isDirectory)
				{
					return out;
				};
				var list:Array = dir.getDirectoryListing();
				for (var i:int = 0; i < list.length; i++)
				{
					var f:File = list[i] as File;
					if (!f || f.isDirectory) continue;
					var ext:String = String(f.extension || "").toLowerCase();
					if (ext != "flv" && ext != "mp4") continue;
					var dot:int = f.name.lastIndexOf(".");
					var id:String = dot > 0 ? f.name.substr(0, dot) : f.name;
					var friendly:String = labelById[id.toLowerCase()] ? String(labelById[id.toLowerCase()]) : id;
					out.push({"id": id, "label": friendly, "path": f.nativePath});
				};
			}
			catch (err:*)
			{
			};
			return out;
		}

		private function introLabelForBoot(prefs:Object, customs:Array):String
		{
			var cur:String = String(prefs.bootIntro || "default").toLowerCase();
			if (cur == "default" || cur == "intro3" || cur == "beta") return "Default (Beta)";
			if (cur == "skip" || cur == "none") return "Skip Intro";
			if (cur == "random") return "Random";
			if (cur == "intro2" || cur == "v9") return "SSF2 v0.9b";
			if (cur == "intro1" || cur == "v8") return "SSF2 v0.8b";
			if (cur.indexOf("custom:") == 0)
			{
				var cid:String = cur.substr(7);
				for (var i:int = 0; i < customs.length; i++)
				{
					if (String(customs[i].id).toLowerCase() == cid)
					{
						return String(customs[i].label);
					};
				};
				if (prefs.bootIntroLabel) return String(prefs.bootIntroLabel);
				return cid;
			};
			return cur;
		}

		private function syncRandomPoolObjects(p:Object, customs:Array):void
		{
			var keys:Array = (p.randomPoolKeys is Array) ? (p.randomPoolKeys as Array) : [];
			var customMap:Object = {};
			for (var ci:int = 0; ci < customs.length; ci++)
			{
				customMap["custom:" + String(customs[ci].id).toLowerCase()] = customs[ci];
			};
			var out:Array = [];
			for (var i:int = 0; i < keys.length; i++)
			{
				var k:String = String(keys[i]).toLowerCase();
				if (k.indexOf("custom:") == 0 && customMap[k])
				{
					out.push({
						"bootIntro": "custom:" + String(customMap[k].id),
						"bootIntroPath": String(customMap[k].path),
						"bootIntroLabel": String(customMap[k].label)
					});
				};
			};
			p.randomPool = out;
		}

		private function makeIntroText(txt:String, sz:Number, col:uint, bold:Boolean, w:Number, align:String = "left", wrap:Boolean = false):TextField
		{
			var tf:TextField = new TextField();
			tf.width = w;
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.wordWrap = wrap;
			tf.multiline = wrap;
			tf.autoSize = wrap ? TextFieldAutoSize.LEFT : TextFieldAutoSize.NONE;
			if (!wrap) tf.height = sz + 8;
			tf.defaultTextFormat = new TextFormat("_sans", sz, col, bold, null, null, null, null, align);
			tf.text = txt;
			return tf;
		}

		private function makeIntroBtn(label:String, w:Number, h:Number, isActive:Boolean, onClick:Function, blurb:String):Sprite
		{
			var btn:Sprite = new Sprite();
			btn.buttonMode = true;
			btn.mouseChildren = false;
			var drawState:Function = function(hot:Boolean):void
			{
				var bg:uint = hot ? 0xFFCC00 : (isActive ? 0xFFFFFF : 0x0A0A0A);
				var brd:uint = hot ? 0xFFCC00 : 0xFFFFFF;
				var fg:uint = (hot || isActive) ? 0x000000 : 0xFFFFFF;
				btn.graphics.clear();
				btn.graphics.lineStyle(1.5, brd, (hot || isActive) ? 1.0 : 0.70);
				btn.graphics.beginFill(bg, 0.96);
				btn.graphics.drawRoundRect(0, 0, w, h, 6, 6);
				btn.graphics.endFill();
				if (btn.numChildren > 0 && (btn.getChildAt(0) is TextField))
				{
					TextField(btn.getChildAt(0)).textColor = fg;
				};
			};
			var tf:TextField = makeIntroText(label, 10.5, isActive ? 0x000000 : 0xFFFFFF, true, w - 8, TextFormatAlign.CENTER, false);
			tf.x = 4;
			tf.y = Math.max(2, (h - tf.height) * 0.5 + 1);
			btn.addChild(tf);
			drawState(false);
			btn.addEventListener(MouseEvent.MOUSE_OVER, function(e:MouseEvent):void
			{
				SoundQueue.instance.playSoundEffect("menu_hover");
				drawState(true);
				setDesc(blurb);
			});
			btn.addEventListener(MouseEvent.MOUSE_OUT, function(e:MouseEvent):void
			{
				drawState(false);
				setDesc("");
			});
			btn.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				onClick();
			});
			return btn;
		}

		private function startUploadIntro():void
		{
			try
			{
				var picker:File = new File();
				picker.addEventListener(Event.SELECT, function(ev:Event):void
				{
					try
					{
						var src:File = ev.target as File;
						if (!src || !src.exists) return;
						var dir:File = writableAppFile("expansions/intros");
						if (!dir.exists) dir.createDirectory();
						var dest:File = dir.resolvePath(src.name);
						src.copyTo(dest, true);
						var dot:int = src.name.lastIndexOf(".");
						var stem:String = dot > 0 ? src.name.substr(0, dot) : src.name;
						var p:Object = readBootPrefsObj();
						var cs:Array = (p.customs is Array) ? (p.customs as Array) : [];
						var found:Boolean = false;
						for (var i:int = 0; i < cs.length; i++)
						{
							if (cs[i] && String(cs[i].id).toLowerCase() == stem.toLowerCase())
							{
								cs[i].label = stem;
								cs[i].path = dest.nativePath;
								found = true;
								break;
							};
						};
						if (!found)
						{
							cs.push({ "id": stem, "label": stem, "path": dest.nativePath });
						};
						p.customs = cs;
						writeBootPrefsObj(p);
						m_introSelectedKey = "custom:" + stem;
						SoundQueue.instance.playSoundEffect("menu_select");
						showIntrosList(0);
					}
					catch (cpErr:*)
					{
						EngineRefs.gameLog("[mod_menu] upload intro copy err " + cpErr);
					};
				});
				picker.browseForOpen("Select Intro Video (.flv or .mp4)", [new FileFilter("Intro Videos (*.flv;*.mp4)", "*.flv;*.mp4")]);
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[mod_menu] upload intro err " + err);
			};
		}

		private function showIntrosList(focusIdx:int = 0):void
		{
			clearRows();
			m_pad = null;
			m_page = "intros";

			var prefs:Object = readBootPrefsObj();
			var customs:Array = scanCustomIntros(prefs);
			var curBoot:String = String(prefs.bootIntro || "default").toLowerCase();
			if (curBoot == "intro3" || curBoot == "beta") curBoot = "default";
			var isRandomMode:Boolean = (curBoot == "random");
			var isSkipMode:Boolean = (curBoot == "skip" || curBoot == "none");
			var isSingleMode:Boolean = (!isRandomMode && !isSkipMode);
			var pool:Array = prefs.randomPoolKeys as Array;

			var entries:Array = [
				{"bootKey": "default", "poolKey": "default", "label": "Default (Beta)", "path": "", "custom": false},
				{"bootKey": "intro2", "poolKey": "v09", "label": "SSF2 v0.9b", "path": "", "custom": false},
				{"bootKey": "intro1", "poolKey": "v08", "label": "SSF2 v0.8b", "path": "", "custom": false}
			];
			for (var k:int = 0; k < customs.length; k++)
			{
				entries.push({
					"bootKey": "custom:" + customs[k].id,
					"poolKey": "custom:" + customs[k].id,
					"label": customs[k].label,
					"path": customs[k].path,
					"custom": true
				});
			};

			// Pick selected card
			var selEntry:Object = null;
			for (var si:int = 0; si < entries.length; si++)
			{
				if (m_introSelectedKey && String(entries[si].bootKey).toLowerCase() == m_introSelectedKey.toLowerCase())
				{
					selEntry = entries[si];
					break;
				};
			};
			if (!selEntry)
			{
				for (var bi:int = 0; bi < entries.length; bi++)
				{
					if (String(entries[bi].bootKey).toLowerCase() == curBoot)
					{
						selEntry = entries[bi];
						break;
					};
				};
			};
			if (!selEntry) selEntry = entries[0];
			m_introSelectedKey = String(selEntry.bootKey);

			var panel:Sprite = new Sprite();
			panel.x = -255;
			panel.y = -112;
			m_subMenu.addChild(panel);
			m_introPanel = panel;

			// Top mode pills (SINGLE INTRO | RANDOM POOL | SKIP INTRO)
			var modeY:Number = 0;
			var modeW:Number = 162;
			var modeH:Number = 28;
			var singleBtn:Sprite = makeIntroBtn(
				(isSingleMode ? "● " : "") + "SINGLE INTRO", modeW, modeH, isSingleMode,
				function():void
				{
					var p:Object = readBootPrefsObj();
					p.bootIntro = selEntry.bootKey;
					p.bootIntroPath = selEntry.path;
					p.bootIntroLabel = selEntry.label;
					writeBootPrefsObj(p);
					SoundQueue.instance.playSoundEffect("menu_select");
					showIntrosList(0);
				},
				"Play one chosen intro every time the game boots."
			);
			singleBtn.x = 0;
			singleBtn.y = modeY;
			panel.addChild(singleBtn);

			var randomBtn:Sprite = makeIntroBtn(
				(isRandomMode ? "● " : "") + "RANDOM POOL", modeW, modeH, isRandomMode,
				function():void
				{
					var p:Object = readBootPrefsObj();
					var cs:Array = scanCustomIntros(p);
					p.bootIntro = "random";
					p.bootIntroPath = "";
					p.bootIntroLabel = "Random";
					syncRandomPoolObjects(p, cs);
					writeBootPrefsObj(p);
					SoundQueue.instance.playSoundEffect("menu_select");
					showIntrosList(0);
				},
				"Pick a random intro from your enabled pool on each boot."
			);
			randomBtn.x = modeW + 12;
			randomBtn.y = modeY;
			panel.addChild(randomBtn);

			var skipBtn:Sprite = makeIntroBtn(
				(isSkipMode ? "● " : "") + "SKIP INTRO", modeW, modeH, isSkipMode,
				function():void
				{
					var p:Object = readBootPrefsObj();
					p.bootIntro = "skip";
					p.bootIntroPath = "";
					p.bootIntroLabel = "Skip Intro";
					writeBootPrefsObj(p);
					SoundQueue.instance.playSoundEffect("menu_select");
					showIntrosList(0);
				},
				"Skip the startup intro video and jump straight to the Title Screen."
			);
			skipBtn.x = (modeW + 12) * 2;
			skipBtn.y = modeY;
			panel.addChild(skipBtn);

			// Left intro cards container (w = 276, h = 198)
			var listX:Number = 0;
			var listY:Number = 36;
			var listW:Number = 276;
			var listH:Number = 200;
			var listBg:Sprite = new Sprite();
			listBg.x = listX;
			listBg.y = listY;
			listBg.graphics.lineStyle(1.5, 0xFFFFFF, 0.75);
			listBg.graphics.beginFill(0x000000, 0.88);
			listBg.graphics.drawRoundRect(0, 0, listW, listH, 8, 8);
			listBg.graphics.endFill();
			panel.addChild(listBg);

			var visibleCards:int = 5;
			m_introMaxScroll = Math.max(0, entries.length - visibleCards);
			if (m_introScroll > m_introMaxScroll) m_introScroll = m_introMaxScroll;
			if (m_introScroll < 0) m_introScroll = 0;

			var cardW:Number = listW - (m_introMaxScroll > 0 ? 22 : 14);
			var cardH:Number = 34;
			var cardGap:Number = 5;
			for (var ci:int = 0; ci < visibleCards && (ci + m_introScroll) < entries.length; ci++)
			{
				(function(entry:Object, rowIdx:int):void
				{
					var isSel:Boolean = (String(entry.bootKey).toLowerCase() == m_introSelectedKey.toLowerCase());
					var isActiveSingle:Boolean = (isSingleMode && curBoot == String(entry.bootKey).toLowerCase());
					var inPool:Boolean = (pool.indexOf(entry.poolKey) >= 0);

					var card:Sprite = new Sprite();
					card.buttonMode = true;
					card.mouseChildren = false;
					card.x = 7;
					card.y = 6 + rowIdx * (cardH + cardGap);

					var titleTf:TextField = makeIntroText(String(entry.label), 11, 0xFFFFFF, true, cardW - 68, TextFormatAlign.LEFT, false);
					titleTf.x = 10;
					titleTf.y = 7;
					card.addChild(titleTf);

					// Status badge on right of card
					var badgeText:String = "";
					var badgeFill:uint = 0x1A1A1A;
					var badgeTxtCol:uint = 0x999999;
					if (isRandomMode)
					{
						badgeText = inPool ? "IN POOL" : "OFF";
						badgeFill = inPool ? 0xFFFFFF : 0x1A1A1A;
						badgeTxtCol = inPool ? 0x000000 : 0x888888;
					}
					else if (isActiveSingle)
					{
						badgeText = "ACTIVE";
						badgeFill = 0xFFFFFF;
						badgeTxtCol = 0x000000;
					};
					if (badgeText != "")
					{
						var pill:Sprite = new Sprite();
						pill.x = cardW - 60;
						pill.y = 7;
						pill.graphics.beginFill(badgeFill, 1);
						pill.graphics.drawRoundRect(0, 0, 52, 20, 4, 4);
						pill.graphics.endFill();
						var btf:TextField = makeIntroText(badgeText, 9, badgeTxtCol, true, 52, TextFormatAlign.CENTER, false);
						btf.y = 2;
						pill.addChild(btf);
						card.addChild(pill);
					};

					var paintCard:Function = function(hot:Boolean):void
					{
						card.graphics.clear();
						card.graphics.lineStyle(isSel ? 2 : 1, hot ? 0xFFCC00 : (isSel ? 0xFFFFFF : 0x555555), 0.95);
						card.graphics.beginFill(hot ? 0xFFCC00 : (isSel ? 0x1C1C1C : 0x080808), 0.95);
						card.graphics.drawRoundRect(0, 0, cardW, cardH, 6, 6);
						card.graphics.endFill();
						titleTf.textColor = hot ? 0x000000 : 0xFFFFFF;
					};
					paintCard(false);

					card.addEventListener(MouseEvent.MOUSE_OVER, function(e:MouseEvent):void
					{
						SoundQueue.instance.playSoundEffect("menu_hover");
						paintCard(true);
						setDesc(isRandomMode ? "Click to toggle this intro in the Random Pool." : "Click to select this intro.");
					});
					card.addEventListener(MouseEvent.MOUSE_OUT, function(e:MouseEvent):void
					{
						paintCard(false);
						setDesc("");
					});
					card.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
					{
						m_introSelectedKey = String(entry.bootKey);
						if (isRandomMode)
						{
							var p:Object = readBootPrefsObj();
							var cs:Array = scanCustomIntros(p);
							var arr:Array = (p.randomPoolKeys is Array) ? (p.randomPoolKeys as Array) : [];
							var idx:int = arr.indexOf(entry.poolKey);
							if (idx >= 0) arr.splice(idx, 1);
							else arr.push(entry.poolKey);
							p.randomPoolKeys = arr;
							syncRandomPoolObjects(p, cs);
							writeBootPrefsObj(p);
						};
						SoundQueue.instance.playSoundEffect("menu_select");
						showIntrosList(0);
					});
					listBg.addChild(card);
				})(entries[ci + m_introScroll], ci);
			};

			if (m_introMaxScroll > 0)
			{
				var trackH:Number = listH - 16;
				listBg.graphics.beginFill(0x222222, 0.9);
				listBg.graphics.drawRoundRect(listW - 11, 8, 5, trackH, 3, 3);
				listBg.graphics.endFill();
				var thumbH:Number = Math.max(24, trackH * (visibleCards / entries.length));
				var thumbY:Number = 8 + (trackH - thumbH) * (m_introScroll / m_introMaxScroll);
				listBg.graphics.beginFill(0xFFFFFF, 0.95);
				listBg.graphics.drawRoundRect(listW - 11, thumbY, 5, thumbH, 3, 3);
				listBg.graphics.endFill();
			};

			// Right Inspector & Actions panel (w = 222, h = 200)
			var inspX:Number = listW + 12;
			var inspW:Number = 222;
			var inspBg:Sprite = new Sprite();
			inspBg.x = inspX;
			inspBg.y = listY;
			inspBg.graphics.lineStyle(1.5, 0xFFFFFF, 0.75);
			inspBg.graphics.beginFill(0x000000, 0.88);
			inspBg.graphics.drawRoundRect(0, 0, inspW, listH, 8, 8);
			inspBg.graphics.endFill();
			panel.addChild(inspBg);

			var selTitle:TextField = makeIntroText(String(selEntry.label), 12.5, 0xFFFFFF, true, inspW - 20, TextFormatAlign.LEFT, true);
			selTitle.x = 10;
			selTitle.y = 8;
			inspBg.addChild(selTitle);

			var srcTxt:String = Boolean(selEntry.custom) ? "Custom Video (.flv / .mp4)" : "Stock SSF2 Intro";
			var selSub:TextField = makeIntroText(srcTxt, 9.5, 0xAAAAAA, false, inspW - 20, TextFormatAlign.LEFT, false);
			selSub.x = 10;
			selSub.y = selTitle.y + selTitle.height + 2;
			inspBg.addChild(selSub);

			var modeNote:String = isSkipMode
				? "Mode: Skip Intro"
				: (isRandomMode ? ("Mode: Random (" + pool.length + " in pool)") : ("Active: " + introLabelForBoot(prefs, customs)));
			var noteTf:TextField = makeIntroText(modeNote, 9.5, 0xFFCC00, true, inspW - 20, TextFormatAlign.LEFT, false);
			noteTf.x = 10;
			noteTf.y = selSub.y + 16;
			inspBg.addChild(noteTf);

			var selInPool:Boolean = (pool.indexOf(selEntry.poolKey) >= 0);
			var primaryLabel:String = isRandomMode ? (selInPool ? "REMOVE FROM POOL" : "ADD TO POOL") : "SET ACTIVE INTRO";
			var primaryBlurb:String = isRandomMode ? "Add or remove this intro from the Random Pool." : "Set this intro as the active startup intro.";
			var primaryBtn:Sprite = makeIntroBtn(
				primaryLabel, inspW - 20, 26, false,
				function():void
				{
					var p:Object = readBootPrefsObj();
					if (isRandomMode)
					{
						var cs:Array = scanCustomIntros(p);
						var arr:Array = (p.randomPoolKeys is Array) ? (p.randomPoolKeys as Array) : [];
						var idx:int = arr.indexOf(selEntry.poolKey);
						if (idx >= 0) arr.splice(idx, 1);
						else arr.push(selEntry.poolKey);
						p.randomPoolKeys = arr;
						syncRandomPoolObjects(p, cs);
					}
					else
					{
						p.bootIntro = selEntry.bootKey;
						p.bootIntroPath = selEntry.path;
						p.bootIntroLabel = selEntry.label;
					};
					writeBootPrefsObj(p);
					SoundQueue.instance.playSoundEffect("menu_select");
					showIntrosList(0);
				},
				primaryBlurb
			);
			primaryBtn.x = 10;
			primaryBtn.y = 74;
			inspBg.addChild(primaryBtn);

			var previewBtn:Sprite = makeIntroBtn(
				"PREVIEW INTRO", inspW - 20, 26, false,
				function():void
				{
					SoundQueue.instance.playSoundEffect("menu_select");
					removeSelf();
					if (m_host)
					{
						m_host.emit("intro.preview", {
							"bootIntro": String(selEntry.bootKey),
							"bootIntroPath": String(selEntry.path || "")
						});
					};
				},
				"Play '" + selEntry.label + "' right now."
			);
			previewBtn.x = 10;
			previewBtn.y = 105;
			inspBg.addChild(previewBtn);

			var uploadBtn:Sprite = makeIntroBtn(
				"UPLOAD INTRO", inspW - 20, 26, false,
				function():void
				{
					SoundQueue.instance.playSoundEffect("menu_select");
					startUploadIntro();
				},
				"Import an .flv or .mp4 intro video into expansions/intros."
			);
			uploadBtn.x = 10;
			uploadBtn.y = 136;
			inspBg.addChild(uploadBtn);

			var folderBtn:Sprite = makeIntroBtn(
				"OPEN INTROS FOLDER", inspW - 20, 26, false,
				function():void
				{
					SoundQueue.instance.playSoundEffect("menu_select");
					try
					{
						var dir:File = writableAppFile("expansions/intros");
						if (!dir.exists) dir.createDirectory();
						dir.openWithDefaultApplication();
					}
					catch (openErr:*)
					{
						EngineRefs.gameLog("[mod_menu] open intros folder err " + openErr);
					};
				},
				"Open expansions/intros in Explorer."
			);
			folderBtn.x = 10;
			folderBtn.y = 167;
			inspBg.addChild(folderBtn);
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

		private function onRecordings(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_select");
			EngineRefs.gameLog("[mod_menu] screen=recordings via=hub-row");
			showRecordings();
		}

		private function getRecAutoEnabled():Boolean
		{
			if (!m_host) return true;
			try
			{
				var v:* = m_host.saveExtGet("match_recorder.autoEnabled", true);
				return (v !== false && v !== "false" && v !== 0);
			}
			catch (err:*) {}
			return true;
		}

		private function getRecQualityMode():int
		{
			if (!m_host) return 0;
			try
			{
				var q:int = int(m_host.saveExtGet("match_recorder.qualityMode", 0));
				if (q >= 0 && q <= 2) return q;
			}
			catch (err:*) {}
			return 0;
		}

		private function getRecMaxKeep():int
		{
			if (!m_host) return 10;
			try
			{
				var m:int = int(m_host.saveExtGet("match_recorder.maxRecordings", 10));
				if (m == 0 || m == 5 || m == 10 || m == 20 || m == 50) return m;
			}
			catch (err:*) {}
			return 10;
		}

		private function recQualityText(mode:int):String
		{
			if (mode == 1) return "High (720p)";
			if (mode == 2) return "Max (Native)";
			return "Discord (360p)";
		}

		private function recMaxText(maxKeep:int):String
		{
			return (maxKeep <= 0) ? "Unlimited" : String(maxKeep);
		}

		private function notifyRecorderSettings():void
		{
			if (!m_host) return;
			try { m_host.emit("match_recorder.settingsChanged", {}); } catch (err:*) {}
		}

		private function showRecordings(keepFocus:int = 0):void
		{
			m_page = "recordings";
			var autoOn:Boolean = getRecAutoEnabled();
			var qMode:int = getRecQualityMode();
			var maxKeep:int = getRecMaxKeep();

			var labels:Array = [
				"Auto-Record Matches: " + (autoOn ? "ON" : "OFF"),
				"Recording Quality: " + recQualityText(qMode),
				"Max Recordings Kept: " + recMaxText(maxKeep),
				"Open Recordings Folder"
			];
			var presses:Array = [
				onRecToggleAuto,
				onRecCycleQuality,
				onRecCycleMax,
				onRecOpenFolder
			];
			buildRows(labels, presses, onHub);
			buildRecordingsTipPanel();
			if (keepFocus > 0 && keepFocus < labels.length)
			{
				focusIndex(keepFocus);
			};
		}

		private function buildRecordingsTipPanel():void
		{
			clearIntroPanel();
			m_introPanel = new Sprite();
			m_introPanel.x = -199;
			m_introPanel.y = 48;

			var bg:Shape = new Shape();
			bg.graphics.beginFill(0x000000, 1);
			bg.graphics.lineStyle(1, 0x000000, 1);
			bg.graphics.drawRoundRect(0, 0, 388, 44, 8);
			bg.graphics.endFill();
			m_introPanel.addChild(bg);

			var tipTitle:TextField = new TextField();
			tipTitle.width = 388;
			tipTitle.height = 18;
			tipTitle.x = 0;
			tipTitle.y = 6;
			tipTitle.selectable = false;
			tipTitle.mouseEnabled = false;
			var tFmt:TextFormat = new TextFormat("Arial", 11, 0xFFCC00, true);
			tFmt.align = TextFormatAlign.CENTER;
			tipTitle.defaultTextFormat = tFmt;
			tipTitle.text = "CTRL + SHIFT + R  —  MANUAL START / STOP RECORDING";
			m_introPanel.addChild(tipTitle);

			var tipSub:TextField = new TextField();
			tipSub.width = 388;
			tipSub.height = 18;
			tipSub.x = 0;
			tipSub.y = 23;
			tipSub.selectable = false;
			tipSub.mouseEnabled = false;
			var sFmt:TextFormat = new TextFormat("Arial", 10, 0xB0B0B0, true);
			sFmt.align = TextFormatAlign.CENTER;
			tipSub.defaultTextFormat = sFmt;
			tipSub.text = "SAVED TO DOCUMENTS\\SSF2 RECORDINGS (+ 4K THUMBNAILS)";
			m_introPanel.addChild(tipSub);

			m_subMenu.addChild(m_introPanel);
		}

		private function onRecToggleAuto(e:MouseEvent = null):void
		{
			if (m_host)
			{
				try { m_host.saveExtSet("match_recorder.autoEnabled", !getRecAutoEnabled()); } catch (err:*) {}
				notifyRecorderSettings();
			};
			SoundQueue.instance.playSoundEffect("menu_select");
			showRecordings(0);
		}

		private function onRecCycleQuality(e:MouseEvent = null):void
		{
			if (m_host)
			{
				var nextQ:int = (getRecQualityMode() + 1) % 3;
				try { m_host.saveExtSet("match_recorder.qualityMode", nextQ); } catch (err:*) {}
				notifyRecorderSettings();
			};
			SoundQueue.instance.playSoundEffect("menu_select");
			showRecordings(1);
		}

		private function onRecCycleMax(e:MouseEvent = null):void
		{
			if (m_host)
			{
				var opts:Array = [5, 10, 20, 50, 0];
				var cur:int = getRecMaxKeep();
				var idx:int = opts.indexOf(cur);
				var nextVal:int = opts[(idx + 1) % opts.length];
				try { m_host.saveExtSet("match_recorder.maxRecordings", nextVal); } catch (err:*) {}
				notifyRecorderSettings();
			};
			SoundQueue.instance.playSoundEffect("menu_select");
			showRecordings(2);
		}

		private function onRecOpenFolder(e:MouseEvent = null):void
		{
			SoundQueue.instance.playSoundEffect("menu_select");
			try
			{
				var dir:File = File.documentsDirectory.resolvePath("SSF2 Recordings");
				if (!dir.exists) dir.createDirectory();
				dir.openWithDefaultApplication();
			}
			catch (err:*) {}
		}

		private function onBack(e:MouseEvent = null):void
		{
			if (m_page == "mods" || m_page == "intros" || m_page == "audio" || m_page == "recordings")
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
