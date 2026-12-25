package
{
	import flash.display.BitmapData;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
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
		private var m_fullStageHolder:Sprite;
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
			if (m_fullStageHolder)
			{
				try
				{
					if (m_fullStageHolder.parent)
						m_fullStageHolder.parent.removeChild(m_fullStageHolder);
				}
				catch (fhErr:*) {}
				m_fullStageHolder = null;
			};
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

		private static function hideStageGuides(stageMc:MovieClip):void
		{
			var i:int;
			var child:*;
			var cname:String;
			for (i = 0; i < stageMc.numChildren; i++)
			{
				child = stageMc.getChildAt(i);
				if (!child) continue;
				cname = String(child.name || "").toLowerCase();
				if (cname.indexOf("collision") >= 0 || cname.indexOf("boundary") >= 0
					|| cname.indexOf("bounds") >= 0 || cname.indexOf("mask") >= 0
					|| cname.indexOf("ledge") >= 0 || cname.indexOf("spawn") >= 0
					|| cname.indexOf("death") >= 0 || cname.indexOf("blast") >= 0
					|| cname.indexOf("kill") >= 0 || cname.indexOf("hitbox") >= 0
					|| cname.indexOf("hurtbox") >= 0 || cname.indexOf("trigger") >= 0
					|| cname.indexOf("sensor") >= 0 || cname.indexOf("cam") == 0
					|| cname.indexOf("plat") == 0 || cname.indexOf("wall") >= 0
					|| cname.indexOf("floor") >= 0 || cname.indexOf("ceiling") >= 0
					|| cname.indexOf("terrain") >= 0 || cname.indexOf("respawn") >= 0
					|| cname.indexOf("guide") >= 0 || cname == "p1" || cname == "p2"
					|| cname == "p3" || cname == "p4")
				{
					child.visible = false;
				};
			};
		}

		private static function computeVisualBounds(mc:MovieClip):Rectangle
		{
			var minX:Number = 1e9;
			var minY:Number = 1e9;
			var maxX:Number = -1e9;
			var maxY:Number = -1e9;
			var hasBounds:Boolean = false;
			var i:int;
			var child:*;
			for (i = 0; i < mc.numChildren; i++)
			{
				child = mc.getChildAt(i);
				if (!child || !child.visible || child.alpha < 0.05) continue;
				var cb:Rectangle = child.getBounds(mc);
				if (!cb || cb.width < 2 || cb.height < 2) continue;
				if (cb.x < minX) minX = cb.x;
				if (cb.y < minY) minY = cb.y;
				if (cb.x + cb.width > maxX) maxX = cb.x + cb.width;
				if (cb.y + cb.height > maxY) maxY = cb.y + cb.height;
				hasBounds = true;
			};
			if (!hasBounds) return null;
			var rough:Rectangle = new Rectangle(minX, minY, maxX - minX, maxY - minY);
			if (rough.width < 10 || rough.height < 10) return rough;
			try
			{
				var bmd:BitmapData = new BitmapData(256, 256, true, 0x00000000);
				var s:Number = Math.min(254 / rough.width, 254 / rough.height);
				var mat:Matrix = new Matrix();
				mat.translate(-rough.x, -rough.y);
				mat.scale(s, s);
				mat.translate(1, 1);
				bmd.draw(mc, mat, null, null, null, false);
				var px:Rectangle = bmd.getColorBoundsRect(0xFF000000, 0x00000000, false);
				bmd.dispose();
				if (px && px.width > 4 && px.height > 4)
				{
					return new Rectangle(
						rough.x + (px.x - 1) / s,
						rough.y + (px.y - 1) / s,
						px.width / s,
						px.height / s
					);
				};
			}
			catch (bmdErr:*) {}
			return rough;
		}

		private static function fitCoverCentered(mc:MovieClip, targetW:Number, targetH:Number, maxScale:Number):void
		{
			var rect:Rectangle = computeVisualBounds(mc);
			if (!rect || rect.width < 10 || rect.height < 10) return;
			var sc:Number = Math.max(targetW / rect.width, targetH / rect.height);
			if (sc > maxScale) sc = maxScale;
			if (sc < 0.25) sc = 0.25;
			mc.scaleX = sc;
			mc.scaleY = sc;
			mc.x = -(rect.x + rect.width * 0.5) * sc;
			mc.y = -(rect.y + rect.height * 0.5) * sc;
		}

		private function mountFullStageOverlay(sd:*, bgStageId:String, bgList:Array):void
		{
			var RM:*;
			var Utils:*;
			var spot:MovieClip;
			var parent:Sprite;
			var stageMc:MovieClip;
			var composite:Sprite;
			var i:int;
			var j:int;
			try
			{
				RM = EngineRefs.ResourceManager;
				Utils = EngineRefs.Utils;
				if (!RM || !bgList || bgList.length < 1) return;
				spot = bgList[0].mc as MovieClip;
				parent = spot ? (spot.parent as Sprite) : null;
				if (!parent) return;

				var viewW:Number = (EngineRefs.Main && Number(EngineRefs.Main["Width"]) > 0) ? Number(EngineRefs.Main["Width"]) : 853;
				var viewH:Number = (EngineRefs.Main && Number(EngineRefs.Main["Height"]) > 0) ? Number(EngineRefs.Main["Height"]) : 480;
				var targetW:Number = Math.max(viewW * 1.06, 880);
				var targetH:Number = Math.max(viewH * 1.06, 500);

				// Build one unified composite container so all layers stay locked together
				// and never parallax/drift apart weirdly during camera movement.
				composite = new Sprite();
				composite.mouseEnabled = false;
				composite.mouseChildren = false;
				composite.x = viewW * 0.5;
				composite.y = viewH * 0.5;

				var bgSprites:Array = [];
				var fgSprites:Array = [];
				var bgs:* = sd && sd["CamRef"] ? sd["CamRef"]["BGs"] : null;
				for (i = 0; bgs && i < bgs.length; i++)
				{
					var entry:* = bgs[i];
					if (!entry || !entry.sprite) continue;
					try
					{
						if (entry.settings)
						{
							entry.settings.horizontalPanLock = true;
							entry.settings.verticalPanLock = true;
							entry.settings.horizontalScroll = false;
							entry.settings.verticalScroll = false;
						};
						if (entry.horizontalScrollPair)
						{
							for (j = 0; j < entry.horizontalScrollPair.length; j++)
								if (entry.horizontalScrollPair[j]) entry.horizontalScrollPair[j].visible = false;
						};
						if (entry.verticalScrollPair)
						{
							for (j = 0; j < entry.verticalScrollPair.length; j++)
								if (entry.verticalScrollPair[j]) entry.verticalScrollPair[j].visible = false;
						};
					}
					catch (lockErr:*) {}
					if (!entry.sprite.visible) continue;
					var isFg:Boolean = Boolean(entry.settings && entry.settings.foreground);
					if (isFg) fgSprites.push(entry.sprite);
					else bgSprites.push(entry.sprite);
				};

				for (i = 0; i < bgSprites.length; i++)
				{
					var bgSp:MovieClip = bgSprites[i] as MovieClip;
					if (!bgSp) continue;
					bgSp.x = 0;
					bgSp.y = 0;
					bgSp.scaleX = 1;
					bgSp.scaleY = 1;
					// Ensure base camera BG also covers the full camera view
					var bgRect:Rectangle = computeVisualBounds(bgSp);
					if (bgRect && bgRect.width > 10 && bgRect.height > 10)
					{
						var bgSc:Number = Math.max(targetW / bgRect.width, targetH / bgRect.height);
						if (bgSc > 1.0)
						{
							if (bgSc > 4.0) bgSc = 4.0;
							bgSp.scaleX = bgSc;
							bgSp.scaleY = bgSc;
							bgSp.x = -(bgRect.x + bgRect.width * 0.5) * bgSc;
							bgSp.y = -(bgRect.y + bgRect.height * 0.5) * bgSc;
						};
					};
					composite.addChild(bgSp);
				};

				stageMc = RM.getLibraryMC("stage_" + bgStageId) as MovieClip;
				if (stageMc)
				{
					stageMc.mouseEnabled = false;
					stageMc.mouseChildren = false;
					hideStageGuides(stageMc);
					fitCoverCentered(stageMc, targetW, targetH, 5.0);
					composite.addChild(stageMc);
					if (Utils)
					{
						try { Utils.recursiveMovieClipPlay(stageMc, true, true); } catch (pErr:*) {}
					};
				};

				for (i = 0; i < fgSprites.length; i++)
				{
					var fgSp:MovieClip = fgSprites[i] as MovieClip;
					if (!fgSp) continue;
					fgSp.x = 0;
					fgSp.y = 0;
					fgSp.scaleX = 1;
					fgSp.scaleY = 1;
					composite.addChild(fgSp);
				};

				parent.addChild(composite);
				m_fullStageHolder = composite;
				EngineRefs.gameLog("[camera_background] full-stage unified overlay id=" + bgStageId + " view=" + viewW + "x" + viewH);
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[camera_background] full-stage overlay err=" + err);
			};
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
			if (mod && mod.m_fullStage)
			{
				mountFullStageOverlay(sd, bgStageId, bgList);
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
