package
{
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.utils.getQualifiedClassName;
	import flash.utils.getTimer;
	import flash.utils.setTimeout;

	import ssf2mm.shared.EngineRefs;

	public class QualityProbeMod extends Sprite
	{
		private var m_opened:Boolean;
		private var m_prev:*;
		private var m_watch:Boolean;
		private var m_frames:int;
		private var m_t0:int;

		public function onBoot(host:*):void
		{
			if (!host)
			{
				return;
			};
			host.addHook("MENU_SHOW", onMenuShow);
			setTimeout(openQuality, 12000);
		}

		private function onMenuShow(ctx:Object):void
		{
			var menu:*;
			var q:String;
			menu = ctx ? ctx["menu"] : null;
			q = menu ? getQualifiedClassName(menu) : "";
			if (q.indexOf("QualityMenu") >= 0)
			{
				arm();
				return;
			};
			if (!m_opened && (q.indexOf("MainMenu") >= 0 || q.indexOf("TitleMenu") >= 0 || q.indexOf("OptionsMenu") >= 0))
			{
				m_opened = true;
				m_prev = menu;
				setTimeout(openQuality, 400);
			};
		}

		private function openQuality():void
		{
			if (m_watch)
			{
				return;
			};
			m_opened = true;
			try
			{
				EngineRefs.gameLog("[qprobe] show");
				try
				{
					if (m_prev)
					{
						m_prev.removeSelf();
					};
				}
				catch (hideErr:*)
				{
					EngineRefs.gameLog("[qprobe] hide prev err=" + hideErr);
				};
				EngineRefs.MenuController.qualityMenu.show();
				var root:* = EngineRefs.Main["Root"];
				var kids:int = root ? int(root.numChildren) : -1;
				var qv:String = "";
				try { qv = String(root.stage.quality); } catch (qErr:*) {}
				EngineRefs.gameLog("[qprobe] show back kids=" + kids + " quality=" + qv);
				setTimeout(function():void {
					EngineRefs.gameLog("[qprobe] timeout kids=" + (root ? root.numChildren : -1));
				}, 500);
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[qprobe] err=" + err);
			};
		}

		private function hideMenu(menu:*):void
		{
			var MH:*;
			var n:*;
			var names:Array;
			var i:int;
			var child:*;
			var line:String;
			try
			{
				MH = EngineRefs.ModHost;
				n = MH.safeReadProp(menu, ["numChildren"]);
				names = ["BackgroundContainer", "m_backgroundContainer", "m_background", "background", "m_list", "m_dropdown", "m_qualityList"];
				line = "kids=" + n;
				i = 0;
				while (i < names.length)
				{
					child = MH.safeReadProp(menu, [names[i]]);
					if (child)
					{
						try
						{
							child.visible = false;
							line += " hid=" + names[i];
						}
						catch (visErr:*)
						{
							line += " viserr=" + names[i];
						};
					};
					i++;
				};
				EngineRefs.gameLog("[qprobe] " + line);
			}
			catch (hideErr:*)
			{
				EngineRefs.gameLog("[qprobe] hid err=" + hideErr);
			};
		}

		private function arm():void
		{
			var root:*;
			if (m_watch)
			{
				return;
			};
			try
			{
				root = EngineRefs.Main["Root"];
				m_watch = true;
				m_frames = 0;
				m_t0 = getTimer();
				root.addEventListener(Event.ENTER_FRAME, onFrameFirst, false, int.MAX_VALUE);
				root.addEventListener(Event.ENTER_FRAME, onFrame, false, int.MIN_VALUE);
				if (root.stage)
				{
					root.stage.addEventListener(Event.ENTER_FRAME, onStageFirst, false, int.MAX_VALUE);
					root.stage.addEventListener(Event.ENTER_FRAME, onStageFrame, false, int.MIN_VALUE);
				};
				EngineRefs.gameLog("[qprobe] arm");
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[qprobe] arm err=" + err);
			};
		}

		private var m_stageFrames:int;

		private function onStageFirst(e:* = null):void
		{
			if (m_stageFrames < 3)
			{
				EngineRefs.gameLog("[qprobe] stage first n=" + (m_stageFrames + 1) + " ms=" + (getTimer() - m_t0));
			};
		}

		private function onFrameFirst(e:* = null):void
		{
			if (m_frames < 3)
			{
				EngineRefs.gameLog("[qprobe] root first n=" + (m_frames + 1) + " ms=" + (getTimer() - m_t0));
			};
		}

		private function onStageFrame(e:* = null):void
		{
			m_stageFrames++;
			if (m_stageFrames <= 3 || m_stageFrames == 30)
			{
				EngineRefs.gameLog("[qprobe] stage last n=" + m_stageFrames + " ms=" + (getTimer() - m_t0));
			};
		}

		private function stopTree(menu:*):void
		{
			var sub:*;
			var n:int;
			var i:int;
			var child:*;
			var line:String;
			line = "";
			try
			{
				sub = menu.SubMenu;
			}
			catch (subErr:*)
			{
				EngineRefs.gameLog("[qprobe] sub err=" + subErr);
				return;
			};
			if (!sub)
			{
				EngineRefs.gameLog("[qprobe] sub null");
				return;
			};
			try
			{
				n = int(sub.numChildren);
			}
			catch (kidsErr:*)
			{
				EngineRefs.gameLog("[qprobe] sub kids err=" + kidsErr);
				return;
			};
			i = 0;
			while (i < n)
			{
				child = sub.getChildAt(i);
				haltClip(child, 0);
				try
				{
					child.visible = false;
				}
				catch (visErr:*)
				{
				};
				line += i + "=" + child.name + ";";
				i++;
			};
			haltClip(sub, 0);
			EngineRefs.gameLog("[qprobe] stopped n=" + n + " " + line);
		}

		private function haltClip(clip:*, depth:int):void
		{
			var n:int;
			var i:int;
			var child:*;
			if (!clip || depth > 3)
			{
				return;
			};
			try
			{
				clip.stop();
			}
			catch (stopErr:*)
			{
			};
			try
			{
				n = int(clip.numChildren);
			}
			catch (kidsErr:*)
			{
				return;
			};
			i = 0;
			while (i < n && i < 30)
			{
				child = clip.getChildAt(i);
				haltClip(child, depth + 1);
				i++;
			};
		}

		private function onFrame(e:* = null):void
		{
			m_frames++;
			if (m_frames == 1 || m_frames == 30 || m_frames == 60)
			{
				EngineRefs.gameLog("[qprobe] frames=" + m_frames + " ms=" + (getTimer() - m_t0));
			};
			if (m_frames >= 60)
			{
				try
				{
					EngineRefs.Main["Root"].removeEventListener(Event.ENTER_FRAME, onFrame);
				}
				catch (err:*)
				{
				};
			};
		}
	}
}
