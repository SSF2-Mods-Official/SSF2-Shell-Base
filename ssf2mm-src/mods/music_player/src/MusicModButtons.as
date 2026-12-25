package
{
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.utils.Dictionary;
	import flash.utils.getQualifiedClassName;
	import ssf2mm.shared.EngineRefs;
	import ssf2mm.shared.LucideIcons;

	/**
	 * Jukebox entry buttons on Options > Sounds and Stage Select (plus the SSS hand cursor save/restore).
	 */
	public class MusicModButtons
	{
		private var mod:MusicPlayerMod;
		private var m_soundsBtn:Sprite;
		private var m_sssBtn:Sprite;
		private var m_optionsBtn:Sprite;
		private var m_optionsMenu:*;
		private var m_box:Dictionary;
		private var m_discTrack:Dictionary;
		private var m_sssHandX:Number;
		private var m_sssHandY:Number;

		public function MusicModButtons(owner:MusicPlayerMod)
		{
			mod = owner;
			m_soundsBtn = null;
			m_sssBtn = null;
			m_optionsBtn = null;
			m_box = new Dictionary(true);
			m_discTrack = new Dictionary(true);
			m_sssHandX = 0;
			m_sssHandY = 0;
		}

		/** Temporary entry on Sounds (Options > Sounds) bottom-left. */
		internal function attachSoundsButton(menu:*):void
		{
			var sub:*;
			var size:Object;
			detachSoundsButton();
			mod.m_soundsMenu = menu;
			sub = resolveSubMenu(menu);
			if (!sub)
			{
				return;
			};
			size = gameSize();
			m_soundsBtn = makeJukeboxButton(140, 36, 15, 3, 0);
			m_soundsBtn.x = -size.w * 0.5 + 18;
			m_soundsBtn.y = size.h * 0.5 - 36;
			m_soundsBtn.addEventListener(MouseEvent.CLICK, onSoundsJukeboxClick);
			try
			{
				sub.addChild(m_soundsBtn);
			}
			catch (addErr:*)
			{
				m_soundsBtn = null;
			};
		}

		internal function detachSoundsButton():void
		{
			if (m_soundsBtn)
			{
				try
				{
					m_soundsBtn.removeEventListener(MouseEvent.CLICK, onSoundsJukeboxClick);
					if (m_soundsBtn.parent)
					{
						m_soundsBtn.parent.removeChild(m_soundsBtn);
					};
				}
				catch (err:*)
				{
				};
			};
			m_soundsBtn = null;
			mod.m_soundsMenu = null;
		}

		private function onSoundsJukeboxClick(e:MouseEvent):void
		{
			e.stopPropagation();
			mod.openDeepLink(null, false, true);
		}

		/** Options, to the right of the Mod Menu button. */
		internal function attachOptionsButton(menu:*):void
		{
			var sub:*;
			sub = resolveSubMenu(menu);
			if (!sub)
			{
				sub = firstAddChild(menu);
			};
			m_optionsMenu = menu;
			if (!m_optionsBtn)
			{
				m_optionsBtn = makeJukeboxButton(140, 36, 15, 3, -8);
				m_optionsBtn.name = "my_jukebox";
				m_optionsBtn.x = -306 + 140 + 8;
				m_optionsBtn.y = 93;
				m_optionsBtn.addEventListener(MouseEvent.CLICK, onOptionsPress);
				m_optionsBtn.addEventListener(MouseEvent.MOUSE_OVER, onOptionsOver);
				m_optionsBtn.addEventListener(MouseEvent.MOUSE_OUT, onOptionsOut);
			};
			if (!sub || !m_optionsBtn)
			{
				EngineRefs.gameLog("[options_pad] skip name=my_jukebox");
				return;
			};
			if (mod.m_host)
			{
				mod.m_host.emit("options_pad.join", {
					"menu": menu,
					"clip": m_optionsBtn,
					"over": onOptionsOver,
					"out": onOptionsOut,
					"press": onOptionsPress
				});
			};
			try
			{
				if (m_optionsBtn.parent != sub)
				{
					sub.addChild(m_optionsBtn);
				};
			}
			catch (addErr:*)
			{
				EngineRefs.gameLog("[options_pad] skip name=my_jukebox");
			};
		}

		internal function detachOptionsButton():void
		{
			if (!m_optionsBtn)
			{
				return;
			};
			try
			{
				m_optionsBtn.removeEventListener(MouseEvent.CLICK, onOptionsPress);
				m_optionsBtn.removeEventListener(MouseEvent.MOUSE_OVER, onOptionsOver);
				m_optionsBtn.removeEventListener(MouseEvent.MOUSE_OUT, onOptionsOut);
				if (m_optionsBtn.parent)
				{
					m_optionsBtn.parent.removeChild(m_optionsBtn);
				};
			}
			catch (err:*)
			{
			};
			m_optionsBtn = null;
			m_optionsMenu = null;
		}

		private function onOptionsPress(e:MouseEvent = null):void
		{
			if (e)
			{
				e.stopPropagation();
			};
			playMenuSfx("menu_select");
			setOptionsDesc("");
			mod.openDeepLink(null, false, false, true);
		}

		private function onOptionsOver(e:MouseEvent = null):void
		{
			if (m_optionsBtn)
			{
				paintJuke(m_optionsBtn, true);
			};
			playMenuSfx("menu_hover");
			setOptionsDesc("Open the music player.");
		}

		private function onOptionsOut(e:MouseEvent = null):void
		{
			if (m_optionsBtn)
			{
				paintJuke(m_optionsBtn, false);
			};
			setOptionsDesc("");
		}

		private function setOptionsDesc(text:String):void
		{
			var sub:*;
			try
			{
				sub = m_optionsMenu ? m_optionsMenu["SubMenu"] : null;
			}
			catch (err:*)
			{
				sub = null;
			};
			if (sub && sub.desc_txt)
			{
				sub.desc_txt.text = text;
			};
		}

		private function playMenuSfx(id:String):void
		{
			var SQ:*;
			try
			{
				SQ = EngineRefs.ssf2("audio.SoundQueue");
				if (SQ && SQ.instance && SQ.instance.playSoundEffect)
				{
					SQ.instance.playSoundEffect(id);
				};
			}
			catch (err:*)
			{
			};
		}

		/** Stage Select bottom-right — opens jukebox in match-pick mode (picked song plays in match). */
		internal function attachSssButton(menu:*):void
		{
			var sub:*;
			var size:Object;
			detachSssButton();
			mod.m_sssMenu = menu;
			sub = resolveSubMenu(menu);
			if (!sub)
			{
				return;
			};
			size = gameSize();
			m_sssBtn = makeJukeboxButton(106, 24, 12, 2, 0);
			m_sssBtn.x = size.w * 0.5 - Number(m_box[m_sssBtn].w) - 18;
			m_sssBtn.y = size.h * 0.5 - 35;
			m_sssBtn.addEventListener(MouseEvent.CLICK, onSssJukeboxClick);
			m_sssBtn.addEventListener(MouseEvent.MOUSE_OVER, onSssJukeboxOver);
			m_sssBtn.addEventListener(MouseEvent.MOUSE_OUT, onSssJukeboxOut);
			try
			{
				sub.addChild(m_sssBtn);
			}
			catch (addErr:*)
			{
				m_sssBtn = null;
			};
			hookSssHandButton();
		}

		internal function detachSssButton():void
		{
			if (m_sssBtn)
			{
				try
				{
					unhookSssHandButton();
					m_sssBtn.removeEventListener(MouseEvent.CLICK, onSssJukeboxClick);
					m_sssBtn.removeEventListener(MouseEvent.MOUSE_OVER, onSssJukeboxOver);
					m_sssBtn.removeEventListener(MouseEvent.MOUSE_OUT, onSssJukeboxOut);
					if (m_sssBtn.parent)
					{
						m_sssBtn.parent.removeChild(m_sssBtn);
					};
				}
				catch (err:*)
				{
				};
			};
			m_sssBtn = null;
			mod.m_sssMenu = null;
		}

		private function onSssJukeboxClick(e:MouseEvent):void
		{
			e.stopPropagation();
			saveStageSelectHand();
			mod.openDeepLink(mod.m_match.currentStageId(), true, false);
		}

		private function onSssJukeboxOver(e:MouseEvent):void
		{
		}

		private function onSssJukeboxOut(e:MouseEvent):void
		{
		}

		private function hookSssHandButton():void
		{
			var hand:*;
			if (!m_sssBtn || !mod.m_sssMenu)
			{
				return;
			};
			try
			{
				hand = mod.m_sssMenu["selectHand"];
				if (hand && hand["addClickEventClipCheckBounds"])
				{
					hand["addClickEventClipCheckBounds"](m_sssBtn);
				};
			}
			catch (err:*)
			{
			};
		}

		private function unhookSssHandButton():void
		{
			var hand:*;
			if (!m_sssBtn || !mod.m_sssMenu)
			{
				return;
			};
			try
			{
				hand = mod.m_sssMenu["selectHand"];
				if (hand && hand["removeClickEventClipCheckBounds"])
				{
					hand["removeClickEventClipCheckBounds"](m_sssBtn);
				};
			}
			catch (err:*)
			{
			};
		}

		internal function saveStageSelectHand():void
		{
			var hand:MovieClip;
			mod.m_sssHandSaved = false;
			hand = findStageSelectHand();
			if (!hand)
			{
				return;
			};
			m_sssHandX = hand.x;
			m_sssHandY = hand.y;
			mod.m_sssHandSaved = true;
		}

		internal function restoreStageSelectHand():void
		{
			var hand:MovieClip;
			if (!mod.m_sssHandSaved)
			{
				return;
			};
			hand = findStageSelectHand();
			if (!hand)
			{
				return;
			};
			hand.x = m_sssHandX;
			hand.y = m_sssHandY;
			hand.visible = true;
		}

		private function findStageSelectHand():MovieClip
		{
			var MC:*;
			var menu:*;
			var sh:*;
			var sub:*;
			var i:int;
			var c:DisplayObject;
			var qn:String;
			try
			{
				MC = EngineRefs.ssf2("controllers.MenuController");
				menu = MC ? MC["stageSelectMenu"] : null;
				if (!menu)
				{
					return (null);
				};
				sh = menu["selectHand"];
				if (sh && sh["Hand"])
				{
					return (sh["Hand"] as MovieClip);
				};
				sub = resolveSubMenu(menu) as DisplayObjectContainer;
				if (!sub)
				{
					return (null);
				};
				i = 0;
				while (i < sub.numChildren)
				{
					c = sub.getChildAt(i);
					i++;
					if (!(c is MovieClip))
					{
						continue;
					};
					qn = getQualifiedClassName(c).toLowerCase();
					if (qn.indexOf("stageselect_hand") >= 0
						|| (qn.indexOf("hand") >= 0 && qn.indexOf("stage") >= 0))
					{
						return (c as MovieClip);
					};
				};
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function makeJukeboxButton(w:int, h:int, fontSize:int, stroke:int, textDx:int):MovieClip
		{
			var btn:MovieClip;
			var tf:TextField;
			var iconBox:int;
			btn = new MovieClip();
			m_box[btn] = {"w": w, "h": h, "stroke": stroke};
			iconBox = h - 6;
			tf = new TextField();
			tf.name = "label";
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.defaultTextFormat = new TextFormat("_sans", fontSize, 0xB0B0B0, true);
			tf.text = "MY JUKEBOX";
			tf.x = 6 + iconBox + 4 + textDx;
			tf.y = int((h - tf.height) * 0.5);
			btn.addChild(tf);
			if (tf.x + tf.width + 8 > w)
			{
				m_box[btn].w = int(tf.x + tf.width + 8);
			};
			paintJuke(btn, false);
			ensureDiscIcon(btn);
			btn.buttonMode = true;
			btn.useHandCursor = true;
			btn.addEventListener(MouseEvent.MOUSE_OVER, onJukeOver);
			btn.addEventListener(MouseEvent.MOUSE_OUT, onJukeOut);
			btn.addEventListener(Event.ENTER_FRAME, onDiscFrame);
			return (btn);
		}

		private function paintJuke(btn:Sprite, hot:Boolean):void
		{
			var tf:TextField;
			var w:Number;
			var h:Number;
			w = m_box[btn] ? Number(m_box[btn].w) : 140;
			h = m_box[btn] ? Number(m_box[btn].h) : 36;
			btn.graphics.clear();
			btn.graphics.beginFill(hot ? 0xFFCC00 : 0x000000, 1);
			btn.graphics.lineStyle(1, 0x000000, 1);
			btn.graphics.drawRoundRect(0, 0, w, h, 6, 6);
			btn.graphics.endFill();
			tf = btn.getChildByName("label") as TextField;
			if (tf)
			{
				tf.textColor = hot ? 0x000000 : 0xB0B0B0;
			};
			ensureDiscIcon(btn);
		}

		private function ensureDiscIcon(btn:Sprite):void
		{
			var h:Number = m_box[btn] ? Number(m_box[btn].h) : 36;
			var dia:Number = h - 6;
			var rad:Number = dia * 0.5;
			var disc:Sprite = btn.getChildByName("cdDisc") as Sprite;
			if (!disc)
			{
				disc = new Sprite();
				disc.name = "cdDisc";
				disc.mouseEnabled = false;
				disc.mouseChildren = false;
				disc.x = 5 + rad;
				disc.y = h * 0.5;
				btn.addChild(disc);
			};
			refreshDiscArt(btn, disc, dia);
		}

		private function currentActiveTrackId():String
		{
			try
			{
				if (mod && mod.m_currentMusicId) return String(mod.m_currentMusicId);
				if (mod && mod.m_host && mod.m_host.getSessionFlag is Function)
				{
					var flagId:String = String(mod.m_host.getSessionFlag("music_player.now_id") || "");
					if (flagId.length > 0) return flagId;
				};
			}
			catch (err:*) {}
			return "";
		}

		private function isMusicPaused():Boolean
		{
			try
			{
				if (mod && mod.m_paused && !currentActiveTrackId()) return true;
			}
			catch (err:*) {}
			return false;
		}

		private function refreshDiscArt(btn:Sprite, disc:Sprite, dia:Number):void
		{
			var tid:String = currentActiveTrackId();
			var lastTid:String = m_discTrack[btn] as String;
			if (lastTid == tid && disc.numChildren > 0)
			{
				return;
			};
			m_discTrack[btn] = tid;
			while (disc.numChildren > 0)
			{
				disc.removeChildAt(0);
			};
			var rad:Number = dia * 0.5;
			// Base vinyl disc
			var base:Shape = new Shape();
			base.graphics.beginFill(0x181A24, 1);
			base.graphics.lineStyle(1, 0x3A3F54, 0.9);
			base.graphics.drawCircle(0, 0, rad);
			base.graphics.endFill();
			disc.addChild(base);

			// Resolve active song's stage album art + series symbol
			var sid:String = null;
			var key:String = null;
			try
			{
				var cat:MusicCatalog = mod ? mod.m_catalog : null;
				if (tid && cat)
				{
					if (cat.songMeta && cat.songMeta[tid])
					{
						if (cat.songMeta[tid].symbolKey) key = String(cat.songMeta[tid].symbolKey);
						if (!key && cat.songMeta[tid].seriesKey) key = String(cat.songMeta[tid].seriesKey);
					};
					sid = cat.stageForTrack(tid);
				};
			}
			catch (catErr:*) {}
			if (!sid || sid == MusicStageVisuals.OTHER_STAGE_ID)
			{
				sid = MusicStageVisuals.WAITING_ROOM_ID;
			};
			if (!key)
			{
				key = MusicSeriesResolver.keyForStage(sid);
			};

			// Circular masked album art
			var artHost:Sprite = new Sprite();
			artHost.mouseEnabled = false;
			artHost.mouseChildren = false;
			var art:DisplayObject = null;
			try
			{
				if (sid.indexOf("file:") == 0)
				{
					art = MusicStageVisuals.attachTileArt(artHost, sid, int(dia), int(dia));
					if (artHost.numChildren > 0)
					{
						var fc:DisplayObject = artHost.getChildAt(artHost.numChildren - 1);
						fc.x = -rad;
						fc.y = -rad;
					};
				}
				else
				{
					art = MusicStageVisuals.attachPreviewBitmap(artHost, sid, int(dia), int(dia));
					if (!art)
					{
						art = MusicStageVisuals.attachTileArt(artHost, sid, int(dia), int(dia));
						if (art) { art.x -= rad; art.y -= rad; };
					};
				};
			}
			catch (artErr:*) {}
			var maskShape:Shape = new Shape();
			maskShape.graphics.beginFill(0xFFFFFF, 1);
			maskShape.graphics.drawCircle(0, 0, Math.max(2, rad - 1));
			maskShape.graphics.endFill();
			disc.addChild(artHost);
			disc.addChild(maskShape);
			artHost.mask = maskShape;

			// Series icon overlay centered on the disc
			try
			{
				var symHost:Sprite = new Sprite();
				symHost.mouseEnabled = false;
				symHost.mouseChildren = false;
				var icon:DisplayObject = MusicSeriesResolver.attachIcon(symHost, key, int(dia * 0.58), true);
				if (icon)
				{
					MusicStageVisuals.mountCenteredIcon(symHost, icon, int(dia * 0.58));
					symHost.alpha = 0.85;
					disc.addChild(symHost);
				};
			}
			catch (symErr:*) {}

			// Center spindle hole + outer glossy rim
			var rim:Shape = new Shape();
			rim.graphics.lineStyle(1, 0xFFFFFF, 0.35);
			rim.graphics.drawCircle(0, 0, Math.max(2, rad - 0.5));
			rim.graphics.lineStyle(1, 0x000000, 0.85);
			rim.graphics.beginFill(0x0A0B10, 1);
			rim.graphics.drawCircle(0, 0, Math.max(2, rad * 0.24));
			rim.graphics.endFill();
			disc.addChild(rim);
		}

		private function onDiscFrame(e:Event):void
		{
			var btn:Sprite = e.currentTarget as Sprite;
			if (!btn || !btn.stage || !btn.visible)
			{
				return;
			};
			var disc:Sprite = btn.getChildByName("cdDisc") as Sprite;
			if (!disc)
			{
				return;
			};
			var h:Number = m_box[btn] ? Number(m_box[btn].h) : 36;
			refreshDiscArt(btn, disc, h - 6);
			if (!isMusicPaused())
			{
				disc.rotation = (disc.rotation + 2.2) % 360;
			};
		}

		private function drawNotes(btn:Sprite, color:uint):void
		{
			ensureDiscIcon(btn);
			return;
			var icon:Sprite;
			var h:Number;
			var box:int;
			h = m_box[btn] ? Number(m_box[btn].h) : 36;
			box = int(h - 8);
			icon = btn.getChildByName("notes") as Sprite;
			if (!icon)
			{
				icon = new Sprite();
				icon.name = "notes";
				icon.mouseEnabled = false;
				btn.addChild(icon);
			};
			LucideIcons.draw(icon.graphics, LucideIcons.MUSIC, box, color, 0, m_box[btn] ? Number(m_box[btn].stroke) : 3);
			icon.x = 4;
			icon.y = int((h - box) * 0.5);
		}

		private function firstAddChild(menu:*):*
		{
			var names:Array;
			var i:int;
			var sub:*;
			names = ["SubMenu", "m_subMenu", "subMenu", "content", "m_content", "view", "m_view"];
			i = 0;
			while (i < names.length)
			{
				try
				{
					sub = menu[String(names[i])];
				}
				catch (err:*)
				{
					sub = null;
				};
				try
				{
					if (sub && sub.addChild is Function)
					{
						return sub;
					};
				}
				catch (addErr:*)
				{
				};
				i++;
			};
			return null;
		}

		private function onJukeOver(e:MouseEvent):void
		{
			paintJuke(e.currentTarget as Sprite, true);
		}

		private function onJukeOut(e:MouseEvent):void
		{
			paintJuke(e.currentTarget as Sprite, false);
		}

		private function resolveSubMenu(menu:*):*
		{
			var sub:*;
			try
			{
				sub = menu["SubMenu"] || menu["m_subMenu"] || menu["subMenu"];
			}
			catch (err:*)
			{
				sub = null;
			};
			return (sub);
		}

		private function gameSize():Object
		{
			var MainCls:*;
			var gw:Number;
			var gh:Number;
			gw = 853;
			gh = 480;
			try
			{
				MainCls = EngineRefs.ssf2("Main");
				if (MainCls)
				{
					gw = Number(MainCls["Width"] || gw);
					gh = Number(MainCls["Height"] || gh);
				};
			}
			catch (mainErr:*)
			{
			};
			return ({"w": gw, "h": gh});
		}
	}
}
