package
{
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import ssf2mm.shared.EngineRefs;

	/**
	 * After the engine's overlayBG, waits for the background stage SWF and its visible camera
	 * BGs, then boots the menu_background stage stub on those clips so scripted layers
	 * (hearts, clouds) move in the match. Rain is moved onto the match WEATHER layer.
	 */
	public class CameraBgOverlay
	{
		/** Frames to wait for the BG SWF / overlay before giving up. */
		private static const MAX_WAIT:int = 180;

		internal var mod:CameraBackgroundMod;
		private var m_stub:MenuBgStageStub;
		private var m_armed:Boolean;
		private var m_pendingStageData:*;
		private var m_tries:int;

		public function CameraBgOverlay(owner:CameraBackgroundMod)
		{
			mod = owner;
		}

		/** Boot the stub on a later frame, once Vcam.BGs already include the overlay sprites. */
		internal function arm(sd:*):void
		{
			var root:*;
			m_pendingStageData = sd;
			if (m_armed)
			{
				return;
			};
			m_tries = 0;
			root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			if (root)
			{
				root.addEventListener(Event.ENTER_FRAME, onFrame, false, 0, true);
				m_armed = true;
			};
		}

		internal function disarm():void
		{
			var root:*;
			if (m_armed)
			{
				root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
				if (root)
				{
					root.removeEventListener(Event.ENTER_FRAME, onFrame);
				};
			};
			m_armed = false;
			m_tries = 0;
			m_pendingStageData = null;
		}

		internal function dispose():void
		{
			disarm();
			if (!m_stub)
			{
				return;
			};
			try
			{
				m_stub.dispose(true);
			}
			catch (err:*)
			{
				trace("[camera_background] stub dispose failed: " + err);
			};
			m_stub = null;
		}

		private function onFrame(e:Event):void
		{
			var bgId:String = mod.resolveBgStageId();
			var sd:* = m_pendingStageData;
			if (!bgId || !sd)
			{
				disarm();
				return;
			};
			m_tries++;
			// Wait for BG SWF + StageData.overlayBG (deferred on replay) before stubbing.
			if (!stageResourceLoaded(bgId))
			{
				if (m_tries > MAX_WAIT)
				{
					trace("[camera_background] stub wait timed out (SWF) " + bgId);
					disarm();
				};
				return;
			};
			if (placeNineBBackground(sd, bgId))
			{
				disarm();
				mod.m_lastOverlayId = bgId;
				return;
			};
			if (visibleCamBgs(sd).length < 1)
			{
				if (m_tries > MAX_WAIT)
				{
					trace("[camera_background] stub wait timed out (overlay) " + bgId);
					disarm();
				};
				return;
			};
			disarm();
			boot(sd, bgId);
		}

		/** A 0.9b background is clips in that stage file, not beta camera sprites. */
		private function placeNineBBackground(sd:*, bgId:String):Boolean
		{
			var GC:*;
			var matchId:String;
			var res:*;
			var clips:*;
			var match:Array;
			var parent:Sprite;
			var spot:MovieClip;
			var i:int;
			var clip:MovieClip;
			matchId = "";
			try
			{
				GC = EngineRefs.GameController;
				if (GC && GC.currentGame && GC.currentGame.LevelData)
				{
					matchId = String(GC.currentGame.LevelData.stage || "");
				};
			}
			catch (idErr:*)
			{
			};
			if (!bgId || bgId == matchId || !EngineRefs.ModHost)
			{
				return false;
			};
			try
			{
				res = EngineRefs.ResourceManager.getResourceByID(bgId);
			}
			catch (resErr:*)
			{
				return false;
			};
			if (!res || !res.MC)
			{
				return false;
			};
			try
			{
				var cam:Object = res.getProp("camera") as Object;
				if (cam && cam.backgrounds is Array && (cam.backgrounds as Array).length > 0)
				{
					return false;
				};
			}
			catch (camErr:*)
			{
			};
			// An Array means the 0.9b door ran. Do not fall through to MenuBgStageStub
			// (that boots the whole stage timeline and can throw #1010 on the match).
			clips = EngineRefs.ModHost.door("v09b.backgroundClips", [res.MC], null);
			if (!(clips is Array))
			{
				return false;
			};
			match = visibleCamBgs(sd);
			if (match.length < 1 || !match[0].mc)
			{
				return false;
			};
			if ((clips as Array).length < 1)
			{
				EngineRefs.gameLog("[camera_background] 9b bg empty id=" + bgId);
				return false;
			};
			spot = match[0].mc as MovieClip;
			parent = spot.parent as Sprite;
			if (!parent)
			{
				return false;
			};
			i = 0;
			while (i < match.length)
			{
				if (match[i].mc)
				{
					match[i].mc.visible = false;
				};
				i++;
			};
			i = 0;
			while (i < (clips as Array).length)
			{
				clip = clips[i] as MovieClip;
				i++;
				if (!clip)
				{
					continue;
				};
				try
				{
					clip.x = spot.x;
					clip.y = spot.y;
					clip.mouseEnabled = false;
					clip.mouseChildren = false;
					parent.addChild(clip);
				}
				catch (placeErr:*)
				{
					EngineRefs.gameLog("[camera_background] 9b bg place err=" + placeErr);
				};
			};
			EngineRefs.gameLog("[camera_background] 9b bg id=" + bgId + " n=" + (clips as Array).length);
			return true;
		}

		private static function stageResourceLoaded(stageId:String):Boolean
		{
			var res:*;
			try
			{
				res = EngineRefs.ResourceManager.getResourceByID(stageId);
				return (Boolean(res && res.Loaded));
			}
			catch (err:*)
			{
			};
			return (false);
		}

		/** Original stage BGs are hidden by overlayBG; the overlay sprites stay visible. */
		private static function visibleCamBgs(sd:*):Array
		{
			var out:Array = [];
			var bgs:*;
			var entry:*;
			var i:int;
			try
			{
				bgs = sd["CamRef"] ? sd["CamRef"]["BGs"] : null;
			}
			catch (camErr:*)
			{
				return (out);
			};
			for (i = 0; bgs && i < bgs.length; i++)
			{
				entry = bgs[i];
				if (entry && entry.sprite && entry.sprite.visible)
				{
					out.push({"mc": entry.sprite as MovieClip});
				};
			};
			return (out);
		}

		private function boot(sd:*, bgStageId:String):void
		{
			var bgList:Array;
			var res:*;
			var stageClass:Class;
			dispose();
			bgList = visibleCamBgs(sd);
			if (bgList.length < 1)
			{
				trace("[camera_background] no visible overlay BGs for stub");
				return;
			};
			try
			{
				res = EngineRefs.ResourceManager.getResourceByID(bgStageId, true);
				stageClass = res ? res.getProp("stage") as Class : null;
			}
			catch (resErr:*)
			{
				stageClass = null;
			};
			if (!stageClass)
			{
				return;
			};
			try
			{
				var Utils:* = EngineRefs.Utils;
				if (Utils)
				{
					for (var k:int = 0; k < bgList.length; k++)
					{
						if (bgList[k] && bgList[k].mc)
						{
							Utils.recursiveMovieClipPlay(bgList[k].mc, true, true);
						};
					};
				};
				m_stub = new MenuBgStageStub();
				m_stub.setCameraBackgrounds(bgList);
				m_stub.initStageClass(stageClass, bgStageId, true);
				attachWeather(sd, m_stub);
				mod.m_lastOverlayId = bgStageId;
				trace("[camera_background] overlay stage stub booted for " + bgStageId + " clips=" + bgList.length);
			}
			catch (stubErr:*)
			{
				trace("[camera_background] stub failed: " + stubErr);
				dispose();
			};
		}

		/** Rain/weather is parented to the stub — attach it to the live match WEATHER layer. */
		private static function attachWeather(sd:*, stub:MenuBgStageStub):void
		{
			var weather:MovieClip = stub.getWeatherMC();
			var host:*;
			if (!weather)
			{
				return;
			};
			try
			{
				host = sd["WeatherRef"];
			}
			catch (wErr:*)
			{
				host = null;
			};
			if (!host)
			{
				try
				{
					host = sd["WEATHER"];
				}
				catch (w2:*)
				{
					host = null;
				};
			};
			if (!host || !("addChild" in host))
			{
				trace("[camera_background] no WeatherRef to attach rain");
				return;
			};
			try
			{
				if (weather.parent)
				{
					weather.parent.removeChild(weather);
				};
				host.addChild(weather);
				weather.x = 0;
				weather.y = 0;
				weather.visible = true;
				trace("[camera_background] weather attached to match layer");
			}
			catch (addErr:*)
			{
				trace("[camera_background] weather attach: " + addErr);
			};
		}
	}
}
