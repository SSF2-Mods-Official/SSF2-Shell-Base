package com.mcleodgaming.ssf2.menus
{
	import com.mcleodgaming.ssf2.Main;
	import com.mcleodgaming.ssf2.audio.SoundQueue;
	import com.mcleodgaming.ssf2.controllers.MenuController;
	import com.mcleodgaming.ssf2.util.ResourceManager;

	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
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
			labels = ["Turn mods on/off", "Edit stage select screen", "Edit character select screen", "Change menu background", "Change menu music", "Manage game intros"];
			presses = [onMods, onStage, onCss, onBackground, onMenuMusic, onIntros];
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
			view = (m_page == "mods" || m_page == "intros") ? 6 : 7;
			origin = (m_page == "mods" || m_page == "intros") ? HubRows.modsOrigin() : -120;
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
			if (!m_group || (m_page != "mods" && m_page != "intros"))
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
				var idLow:String = id.toLowerCase();
				if (idLow != "rumble" && idLow != "css_sprite_preview")
				{
					continue;
				};
				labels.push((isModToggleOn(info.id) ? "On  " : "Off  ") + String(info.name || info.id));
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

		private function isModToggleOn(id:String):Boolean
		{
			var idLow:String = String(id || "").toLowerCase();
			if (idLow == "css_sprite_preview")
			{
				try
				{
					var SD:* = EngineRefs.SaveData;
					if (SD && SD.ModEnabled && SD.ModEnabled["css_sprite_preview"] === false)
					{
						return false;
					};
					return true;
				}
				catch (err:*)
				{
					return true;
				};
			};
			var MH:* = EngineRefs.ModHost;
			return MH ? Boolean(MH.isModEnabled(id)) : false;
		}

		private function toggleMod(id:String):Function
		{
			return function (e:MouseEvent = null):void
			{
				var saved:int = currentFocusIndex();
				var MH:* = EngineRefs.ModHost;
				var idLow:String = String(id || "").toLowerCase();
				if (idLow == "css_sprite_preview")
				{
					var nextVal:Boolean = !isModToggleOn(id);
					try
					{
						var SD:* = EngineRefs.SaveData;
						if (SD)
						{
							if (!SD.ModEnabled) SD.ModEnabled = {};
							SD.ModEnabled["css_sprite_preview"] = nextVal;
							if (SD.saveGame is Function) SD.saveGame();
						};
					}
					catch (sdErr:*)
					{
					};
					if (MH && ("emit" in MH))
					{
						try { MH.emit("modEnabledChanged", { "id": "css_sprite_preview", "enabled": nextVal }); } catch (emErr:*) {};
					};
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

		private function writeBootPrefsObj(obj:Object):void
		{
			var f:File;
			var s:FileStream;
			try
			{
				f = File.applicationDirectory.resolvePath("expansions/state/boot.json");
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

		private function showIntrosList(focusIdx:int = 0):void
		{
			var prefs:Object = readBootPrefsObj();
			var customs:Array = scanCustomIntros(prefs);
			var curBoot:String = String(prefs.bootIntro || "default").toLowerCase();
			var isRandomMode:Boolean = (curBoot == "random");
			var pool:Array = prefs.randomPoolKeys as Array;
			var activeLabel:String = introLabelForBoot(prefs, customs);
			var labels:Array = [];
			var presses:Array = [];

			labels.push("Mode: " + activeLabel);
			presses.push(function (e:MouseEvent = null):void
			{
				var saved:int = currentFocusIndex();
				var p:Object = readBootPrefsObj();
				var cs:Array = scanCustomIntros(p);
				var modes:Array = [
					{"k": "default", "p": "", "l": "Default (Beta)"},
					{"k": "skip", "p": "", "l": "Skip Intro"},
					{"k": "random", "p": "", "l": "Random"},
					{"k": "intro2", "p": "", "l": "SSF2 v0.9b"},
					{"k": "intro1", "p": "", "l": "SSF2 v0.8b"}
				];
				for (var ci:int = 0; ci < cs.length; ci++)
				{
					modes.push({"k": "custom:" + cs[ci].id, "p": cs[ci].path, "l": cs[ci].label});
				};
				var curK:String = String(p.bootIntro || "default").toLowerCase();
				if (curK == "intro3" || curK == "beta") curK = "default";
				var curIdx:int = 0;
				for (var mi:int = 0; mi < modes.length; mi++)
				{
					if (String(modes[mi].k).toLowerCase() == curK)
					{
						curIdx = mi;
						break;
					};
				};
				var next:Object = modes[(curIdx + 1) % modes.length];
				p.bootIntro = next.k;
				p.bootIntroPath = next.p;
				p.bootIntroLabel = next.l;
				writeBootPrefsObj(p);
				SoundQueue.instance.playSoundEffect("menu_select");
				showIntrosList(saved);
			});

			labels.push("Preview: " + activeLabel);
			presses.push(function (e:MouseEvent = null):void
			{
				var p:Object = readBootPrefsObj();
				SoundQueue.instance.playSoundEffect("menu_select");
				removeSelf();
				if (m_host)
				{
					m_host.emit("intro.preview", {
						"bootIntro": String(p.bootIntro || "default"),
						"bootIntroPath": String(p.bootIntroPath || "")
					});
				};
			});

			labels.push("Open Intros Folder");
			presses.push(function (e:MouseEvent = null):void
			{
				SoundQueue.instance.playSoundEffect("menu_select");
				try
				{
					var dir:File = File.applicationDirectory.resolvePath("expansions/intros");
					if (!dir.exists) dir.createDirectory();
					dir.openWithDefaultApplication();
				}
				catch (openErr:*)
				{
					EngineRefs.gameLog("[mod_menu] open intros folder err " + openErr);
				};
			});

			var entries:Array = [
				{"bootKey": "default", "poolKey": "default", "label": "Default (Beta)", "path": ""},
				{"bootKey": "intro2", "poolKey": "v09", "label": "SSF2 v0.9b", "path": ""},
				{"bootKey": "intro1", "poolKey": "v08", "label": "SSF2 v0.8b", "path": ""}
			];
			for (var k:int = 0; k < customs.length; k++)
			{
				entries.push({
					"bootKey": "custom:" + customs[k].id,
					"poolKey": "custom:" + customs[k].id,
					"label": customs[k].label,
					"path": customs[k].path
				});
			};
			for (var pi:int = 0; pi < entries.length; pi++)
			{
				(function (entry:Object):void
				{
					if (isRandomMode)
					{
						var inPool:Boolean = pool.indexOf(entry.poolKey) >= 0;
						labels.push((inPool ? "[ON]  " : "[OFF] ") + entry.label);
						presses.push(function (e:MouseEvent = null):void
						{
							var saved:int = currentFocusIndex();
							var p:Object = readBootPrefsObj();
							var cs:Array = scanCustomIntros(p);
							var arr:Array = (p.randomPoolKeys is Array) ? (p.randomPoolKeys as Array) : [];
							var idx:int = arr.indexOf(entry.poolKey);
							if (idx >= 0) arr.splice(idx, 1);
							else arr.push(entry.poolKey);
							p.randomPoolKeys = arr;
							syncRandomPoolObjects(p, cs);
							writeBootPrefsObj(p);
							SoundQueue.instance.playSoundEffect("menu_select");
							showIntrosList(saved);
						});
					}
					else
					{
						var bKeyLow:String = String(entry.bootKey).toLowerCase();
						var isCur:Boolean = (curBoot == bKeyLow) || (bKeyLow == "default" && (curBoot == "intro3" || curBoot == "beta"));
						labels.push((isCur ? "[*] " : "    ") + entry.label);
						presses.push(function (e:MouseEvent = null):void
						{
							var saved:int = currentFocusIndex();
							var p:Object = readBootPrefsObj();
							p.bootIntro = entry.bootKey;
							p.bootIntroPath = entry.path;
							p.bootIntroLabel = entry.label;
							writeBootPrefsObj(p);
							SoundQueue.instance.playSoundEffect("menu_select");
							showIntrosList(saved);
						});
					};
				})(entries[pi]);
			};

			m_page = "intros";
			buildRows(labels, presses, onHub);
			placeGroup();
			if (focusIdx > 0 && focusIdx < m_nodes.length)
			{
				focusIndex(focusIdx);
			};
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
			if (m_page == "mods" || m_page == "intros")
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
