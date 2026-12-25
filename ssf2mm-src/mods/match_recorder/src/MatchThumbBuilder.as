package
{
	import ssf2mm.shared.EngineRefs;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Graphics;
	import flash.display.JPEGEncoderOptions;
	import flash.display.MovieClip;
	import flash.display.PixelSnapping;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.display.StageQuality;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.filters.DropShadowFilter;
	import flash.filters.GlowFilter;
	import flash.geom.ColorTransform;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.text.AntiAliasType;
	import flash.text.Font;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.utils.ByteArray;

	/**
	 * Renders a TRUE 4K (3840x2160) full-bleed official SSF2-style match thumbnail:
	 *  - Pure VcamBG stage backdrop (full-bleed, no top bar, no footer, no yellow lines)
	 *  - Official SSF2 logo PNG floating cleanly in the upper-left corner
	 *  - Pixel-perfect (unscaled native 1:1 -> exact integer nearest-neighbor) full-body PA portraits
	 *    for bitmap sprites, and crisp 4K high-res vector renders for pure-vector PAs (e.g. G&W)
	 *  - 2x giant slanted Nimbus "VS" emblem
	 *  - +25% larger Nimbus T Bold names (auto-fitted to each panel!) + Series Icon beside each name
	 *  - Consistent nametag placement across all panels (centered right above the bottom name strip)
	 *  - Clean WIN / LOSE badges (hidden on ties / 2+ winners / No Contest)
	 */
	public class MatchThumbBuilder
	{
		// True 4K (exact 6x integer multiple of SSF2's 640x360)
		private static const W:int = 3840;
		private static const H:int = 2160;
		private static const S:Number = 6.0;

		[Embed(source="ssf2_logo.png")]
		private static const Ssf2LogoAsset:Class;

		private static const PLAYER_COLORS:Array = [
			0xE53935, // P1 Red
			0x1E88E5, // P2 Blue
			0xF9A825, // P3 Yellow
			0x43A047, // P4 Green
			0xFB8C00, // P5 Orange
			0x00ACC1, // P6 Cyan
			0xEC407A, // P7 Pink
			0x8E24AA  // P8 Purple
		];

		private static var s_fontName:String = null;
		private static var s_fontEmbedded:Boolean = false;
		private static var s_logoBD:BitmapData = null;

		private static function resolveFont():void
		{
			if (s_fontName != null) return;
			try
			{
				var fonts:Array = Font.enumerateFonts(false);
				var best:String = null;
				for (var i:int = 0; i < fonts.length; i++)
				{
					var f:Font = fonts[i] as Font;
					if (!f || !f.fontName) continue;
					var low:String = f.fontName.toLowerCase();
					if (low.indexOf("nimbus") >= 0)
					{
						best = f.fontName;
						if (low.indexOf("bold") >= 0 || low.indexOf("sant") >= 0) break;
					}
				}
				if (best)
				{
					s_fontName = best;
					s_fontEmbedded = true;
					return;
				}
			}
			catch (err:*) {}
			s_fontName = "Arial";
			s_fontEmbedded = false;
		}

		private static function getLogoBitmapData():BitmapData
		{
			if (s_logoBD != null) return s_logoBD;
			try
			{
				var bmp:Bitmap = new Ssf2LogoAsset() as Bitmap;
				if (bmp && bmp.bitmapData)
				{
					s_logoBD = bmp.bitmapData;
					return s_logoBD;
				}
			}
			catch (err:*) {}
			return null;
		}

		private static function makeText(txt:String, size:int, color:uint, bold:Boolean = true):TextField
		{
			resolveFont();
			var tf:TextField = new TextField();
			tf.embedFonts = s_fontEmbedded;
			tf.antiAliasType = AntiAliasType.NORMAL;
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.selectable = false;
			var fmt:TextFormat = new TextFormat(s_fontName, size, color, bold, false);
			tf.defaultTextFormat = fmt;
			tf.text = txt;
			tf.filters = [new DropShadowFilter(8, 45, 0x000000, 0.95, 14, 14, 2.2, 1)];
			return tf;
		}

		/**
		 * Recursively seek a MovieClip (and nested MovieClips) to its final frame so
		 * CSS slide-in / fade-in timelines are at 100% visibility and settled pose.
		 */
		private static function seekToEndRecursive(obj:DisplayObject):void
		{
			if (!obj) return;
			var mc:MovieClip = obj as MovieClip;
			if (mc && mc.totalFrames > 1)
			{
				try { mc.gotoAndStop(mc.totalFrames); } catch (e:*) {}
			}
			var cont:DisplayObjectContainer = obj as DisplayObjectContainer;
			if (cont)
			{
				for (var i:int = 0; i < cont.numChildren; i++)
				{
					seekToEndRecursive(cont.getChildAt(i));
				}
			}
		}

		/**
		 * Recursively strip CSS box masks/scrollRects (hiding the mask shape so it never renders as a solid box).
		 */
		private static function stripMasksRecursive(obj:DisplayObject):void
		{
			if (!obj) return;
			if (obj.mask)
			{
				var m:DisplayObject = obj.mask;
				obj.mask = null;
				m.visible = false;
			}
			obj.scrollRect = null;
			var cont:DisplayObjectContainer = obj as DisplayObjectContainer;
			if (cont)
			{
				for (var i:int = 0; i < cont.numChildren; i++)
				{
					stripMasksRecursive(cont.getChildAt(i));
				}
			}
		}

		/**
		 * Collect all Bitmap descendants, disable smoothing on every one, and report count.
		 */
		private static function collectAndCrispBitmaps(obj:DisplayObject, out:Array):void
		{
			if (!obj) return;
			var bmp:Bitmap = obj as Bitmap;
			if (bmp)
			{
				bmp.smoothing = false;
				bmp.pixelSnapping = PixelSnapping.ALWAYS;
				out.push(bmp);
			}
			var cont:DisplayObjectContainer = obj as DisplayObjectContainer;
			if (cont)
			{
				for (var i:int = 0; i < cont.numChildren; i++)
				{
					collectAndCrispBitmaps(cont.getChildAt(i), out);
				}
			}
		}

		/**
		 * Instantiate and costume-paint the REAL full-body PA (<StatsName>_charselect).
		 * Returns { bd:BitmapData, isVector:Boolean } so bitmap PAs use exact 1:1 native pixels +
		 * integer nearest-neighbor scaling, while pure-vector PAs (e.g. G&W) render crisp 4K vectors!
		 */
		private static function buildFullBodyPA(statsName:String, charId:String, teamId:int, costumeId:int):Object
		{
			var rm:* = EngineRefs.ResourceManager;
			if (!rm) return null;

			var pa:MovieClip = null;
			var isExpansionPa:Boolean = false;
			var paSource:String = "";
			try
			{
				if (statsName && ("getExpansionCharSelectMC" in rm))
				{
					pa = rm.getExpansionCharSelectMC(statsName) as MovieClip;
					if (pa) { isExpansionPa = true; paSource = "exp_charselect"; }
				}
			}
			catch (eExp:*) {}

			// Prefer uncropped full-body _classic_trophy (same as Custom Colors / Discord Presence — no 160px CSS mask or detached FLA shadow!)
			if (!pa && statsName)
			{
				try
				{
					pa = rm.getLibraryMC(statsName + "_classic_trophy") as MovieClip;
					if (pa) paSource = "classic_trophy";
				}
				catch (eT1:*) {}
			}
			if (!pa && charId && charId != statsName)
			{
				try
				{
					pa = rm.getLibraryMC(charId + "_classic_trophy") as MovieClip;
					if (pa) paSource = "classic_trophy";
				}
				catch (eT2:*) {}
			}
			if (!pa && statsName)
			{
				try
				{
					pa = rm.getLibraryMC(statsName + "_charselect") as MovieClip;
					if (pa) paSource = "charselect";
				}
				catch (e1:*) {}
			}
			if (!pa && charId && charId != statsName)
			{
				try
				{
					pa = rm.getLibraryMC(charId + "_charselect") as MovieClip;
					if (pa) paSource = "charselect";
				}
				catch (e2:*) {}
			}
			if (!pa) return null;

			// 1. Seek to final frame so FLA slide-in/fade-in is fully visible
			seekToEndRecursive(pa);

			// 2. Paint with costume + Palette Maker + Expansion hooks (paletteSmoothing=false for crisp pixels)
			var utils:* = EngineRefs.Utils;
			var painted:Boolean = false;
			try
			{
				var modHost:* = EngineRefs.cls("com.mcleodgaming.ssf2.modhost.ModHost");
				var modPatches:* = EngineRefs.cls("com.mcleodgaming.ssf2.modhost.ModPatches");
				if (modHost && modPatches && utils && ("setColorFilterCharacter" in utils))
				{
					var paintTarget:String = (charId && charId != "xp") ? charId : statsName;
					modHost.applyPatch(modPatches.CSS_PREVIEW_PAINT, [pa, teamId, paintTarget, costumeId, true, false], utils.setColorFilterCharacter);
					painted = true;
				}
			}
			catch (ePatch:*) {}

			if (!painted && utils && ("setColorFilterCharacter" in utils))
			{
				try
				{
					utils.setColorFilterCharacter(pa, teamId, statsName || charId, costumeId, true, false);
				}
				catch (eCol:*) {}
			}

			// 3. Strip CSS positioning offsets and CSS 160px box masks so NOTHING (Pit's wing, Miku's head) gets cropped!
			pa.x = 0;
			pa.y = 0;
			stripMasksRecursive(pa);

			// 4. Inspect bitmaps inside PA: disable smoothing everywhere; ONLY undo fractional CSS box downscaling
			//    on Expansion PA wrappers (never mutate vanilla FLA child bitmap positions/scales or they detach from shadows!)
			var bmps:Array = [];
			collectAndCrispBitmaps(pa, bmps);
			var isVector:Boolean = (bmps.length == 0);

			if (isExpansionPa && bmps.length == 1)
			{
				var soleBmp:Bitmap = bmps[0] as Bitmap;
				if (soleBmp)
				{
					var sxSign:Number = (soleBmp.scaleX < 0) ? -1 : 1;
					var sySign:Number = (soleBmp.scaleY < 0) ? -1 : 1;
					soleBmp.scaleX = sxSign;
					soleBmp.scaleY = sySign;
					soleBmp.x = 0;
					soleBmp.y = 0;
					var walk:DisplayObject = soleBmp.parent;
					while (walk && walk != pa)
					{
						walk.scaleX = (walk.scaleX < 0) ? -1 : 1;
						walk.scaleY = (walk.scaleY < 0) ? -1 : 1;
						walk.x = 0;
						walk.y = 0;
						walk = walk.parent;
					}
					pa.scaleX = (pa.scaleX < 0) ? -1 : 1;
					pa.scaleY = (pa.scaleY < 0) ? -1 : 1;
				}
			}

			// 5. Snapshot: pure vectors at high-res 4K scale (smooth=true, HIGH), bitmap sprites at native 1:1 (smooth=false, LOW)
			var bd:BitmapData = null;
			if (isVector)
			{
				// Measure natural size first to pick a crisp high-res vector render scale (target ~1200px)
				var rawB:Rectangle = pa.getBounds(pa);
				var vecScale:Number = 8.0;
				if (rawB && rawB.width > 1 && rawB.height > 1)
				{
					vecScale = Math.min(12.0, Math.min(1400 / rawB.width, 1400 / rawB.height));
					if (vecScale < 2.0) vecScale = 2.0;
				}
				bd = snapshotClipToData(pa, vecScale, true);
			}
			else
			{
				bd = snapshotClipToData(pa, 1.0, false);
			}

			if (bd)
			{
				// Normalize pre-upscaled expansion pixel-art PNGs (e.g. 850x1024 @ 6x) back to 1x native art pixels
				if (!isVector && (bd.width >= 300 || bd.height >= 300))
				{
					var blockSz:int = detectPixelBlockSize(bd);
					if (blockSz >= 2)
					{
						var normBD:BitmapData = nearestScaleBitmapData(bd, 1.0 / Number(blockSz));
						bd.dispose();
						bd = normBD;
						EngineRefs.gameLog("[match_recorder] normalized pre-upscaled PA (" + blockSz + "x -> 1x): " + (statsName || charId) + " " + bd.width + "x" + bd.height);
					}
					else
					{
						// Smooth high-res HD art (not pixel art) -> scale smoothly to fill panel
						isVector = true;
					}
				}
				EngineRefs.gameLog("[match_recorder] PA captured (" + paSource + "): " + (statsName || charId) + " " + bd.width + "x" + bd.height + (isVector ? " [HD/VEC]" : " [PIXEL]") + " (frames=" + pa.totalFrames + ")");
				return { bd: bd, isVector: isVector };
			}
			else
			{
				EngineRefs.gameLog("[match_recorder] PA empty after snapshot: " + (statsName || charId) + " frames=" + pa.totalFrames);
				return null;
			}
		}

		/**
		 * Try capturing full-body CSS PA portraits while CSS is still in memory.
		 */
		public static function captureCssPortraits(gameObj:*):Array
		{
			var snaps:Array = [];
			if (!gameObj || !gameObj.PlayerSettings) return snaps;
			var statsCls:* = EngineRefs.ssf2("engine.Stats");
			var psList:* = gameObj.PlayerSettings;
			var found:int = 0;

			for (var i:int = 0; i < psList.length; i++)
			{
				var ps:* = psList[i];
				var entry:Object = null;
				if (ps && ps.character && ps.character != "random")
				{
					try
					{
						var charId:String = String(ps.character);
						var expNum:int = ("expansion" in ps) ? int(ps.expansion) : -1;
						var statsName:String = charId;
						if (statsCls)
						{
							var st:* = (charId == "xp" || expNum >= 0)
								? (("resolveExpansionCharacterData" in statsCls) ? statsCls.resolveExpansionCharacterData(expNum) : null)
								: statsCls.getStats(charId, -1);
							if (st && st.StatsName) statsName = String(st.StatsName);
						}
						entry = buildFullBodyPA(statsName, charId, int(ps.team), int(ps.costume));
						if (entry) found++;
					}
					catch (err:*) {}
				}
				snaps.push(entry);
			}
			EngineRefs.gameLog("[match_recorder] captureCssPortraits found=" + found + "/" + psList.length);
			return snaps;
		}

		/**
		 * Fill any missing portraits from live match (prefers full-body PA, only falls back to HUD charHead if needed).
		 */
		public static function fillLivePortraits(sd:*, existing:Array):Array
		{
			var snaps:Array = existing ? existing : [];
			if (!sd || !sd.Players) return snaps;
			var statsCls:* = EngineRefs.ssf2("engine.Stats");
			var list:* = sd.Players;
			var added:int = 0;
			for (var i:int = 0; i < list.length; i++)
			{
				if (i < snaps.length && snaps[i] != null) continue;
				while (snaps.length <= i) snaps.push(null);

				var ch:* = list[i];
				var entry:Object = null;
				if (ch)
				{
					try
					{
						var ps:* = ch.getPlayerSettings();
						var charId:String = ps ? String(ps.character) : "";
						var expNum:int = (ps && ("expansion" in ps)) ? int(ps.expansion) : -1;
						var statsName:String = charId;
						if (statsCls && charId)
						{
							var st:* = (charId == "xp" || expNum >= 0)
								? (("resolveExpansionCharacterData" in statsCls) ? statsCls.resolveExpansionCharacterData(expNum) : null)
								: statsCls.getStats(charId, -1);
							if (st && st.StatsName) statsName = String(st.StatsName);
						}
						if (statsName)
						{
							entry = buildFullBodyPA(statsName, charId, ps ? int(ps.team) : -1, ps ? int(ps.costume) : -1);
						}
					}
					catch (ePa:*) {}

					if (!entry)
					{
						try
						{
							var hb:* = ("HealthBox" in ch) ? ch.HealthBox : null;
							if (hb && hb.charHead)
							{
								var hbd:BitmapData = snapshotClipToData(hb.charHead as DisplayObject, 1.0, false);
								if (hbd) entry = { bd: hbd, isVector: false };
							}
						}
						catch (e1:*) {}
					}

					if (!entry)
					{
						try
						{
							if (ch.MC)
							{
								var mbd:BitmapData = snapshotClipToData(ch.MC as DisplayObject, 1.0, false);
								if (mbd) entry = { bd: mbd, isVector: false };
							}
						}
						catch (e2:*) {}
					}
				}
				snaps[i] = entry;
				if (entry) added++;
			}
			if (added > 0)
			{
				EngineRefs.gameLog("[match_recorder] filled live portraits: " + added);
			}
			return snaps;
		}

		public static function disposePortraits(snaps:Array):void
		{
			if (!snaps) return;
			for (var i:int = 0; i < snaps.length; i++)
			{
				var item:* = snaps[i];
				var bd:BitmapData = (item is BitmapData) ? (item as BitmapData) : ((item && item.bd) ? (item.bd as BitmapData) : null);
				if (bd) { try { bd.dispose(); } catch (e:*) {} }
			}
			snaps.length = 0;
		}

		private static function snapshotClipToData(clip:DisplayObject, scale:Number, smooth:Boolean):BitmapData
		{
			if (!clip) return null;

			// Wrap in a temporary Sprite if unparented so clip.filters (e.g. ColorMatrixFilter) ARE rendered,
			// AND measure bounds in drawTarget's coordinate space so clip.x / clip.y NEVER crop!
			var drawTarget:DisplayObject = clip;
			var tempHolder:Sprite = null;
			if (!clip.parent)
			{
				tempHolder = new Sprite();
				tempHolder.addChild(clip);
				drawTarget = tempHolder;
			}

			var b:Rectangle = clip.getBounds(drawTarget);
			if (!b || b.width < 2 || b.height < 2 || b.width > 2400 || b.height > 2400)
			{
				if (tempHolder) tempHolder.removeChild(clip);
				return null;
			}
			var bw:int = Math.ceil(b.width * scale) + 8;
			var bh:int = Math.ceil(b.height * scale) + 8;
			if (bw < 4 || bh < 4 || bw > 2400 || bh > 2400)
			{
				if (tempHolder) tempHolder.removeChild(clip);
				return null;
			}

			var bd:BitmapData = new BitmapData(bw, bh, true, 0);
			var m:Matrix = new Matrix();
			m.translate(-b.x, -b.y);
			m.scale(scale, scale);
			m.translate(4, 4);
			var q:String = smooth ? StageQuality.HIGH : StageQuality.LOW;
			if ("drawWithQuality" in bd)
			{
				bd.drawWithQuality(drawTarget, m, tempHolder ? null : clip.transform.colorTransform, null, null, smooth, q);
			}
			else
			{
				bd.draw(drawTarget, m, tempHolder ? null : clip.transform.colorTransform, null, null, smooth);
			}
			if (tempHolder)
			{
				tempHolder.removeChild(clip);
			}

			var nonEmpty:Rectangle = bd.getColorBoundsRect(0xFF000000, 0x00000000, false);
			if (!nonEmpty || nonEmpty.width < 2 || nonEmpty.height < 2)
			{
				bd.dispose();
				return null;
			}
			var trimmed:BitmapData = new BitmapData(Math.ceil(nonEmpty.width), Math.ceil(nonEmpty.height), true, 0);
			trimmed.copyPixels(bd, nonEmpty, new Point(0, 0));
			bd.dispose();
			return trimmed;
		}

		/**
		 * Detect baked-in integer pixel-block size (2..10) on pre-upscaled expansion PNGs
		 * (e.g. an 850x1024 charselect.png made of 6x6 pixel blocks) so we can normalize it
		 * back to its 1x native art grid and match vanilla SSF2 pixel density!
		 */
		private static function detectPixelBlockSize(bd:BitmapData):int
		{
			if (!bd || (bd.width < 300 && bd.height < 300)) return 1;
			var counts:Array = [];
			for (var ci:int = 0; ci <= 16; ci++) counts[ci] = 0;

			var w:int = bd.width;
			var h:int = bd.height;
			var stepY:int = Math.max(1, int(h / 24));
			for (var y:int = stepY; y < h - stepY; y += stepY)
			{
				var prev:uint = bd.getPixel32(0, y);
				var run:int = 1;
				for (var x:int = 1; x < w; x++)
				{
					var c:uint = bd.getPixel32(x, y);
					if (c == prev)
					{
						run++;
					}
					else
					{
						if ((prev >>> 24) > 128 && run >= 1 && run <= 16)
						{
							counts[run]++;
						}
						prev = c;
						run = 1;
					}
				}
			}

			// If there are lots of 1px runs, it's either smooth HD art or native 1x
			var bestRun:int = 1;
			var bestVotes:int = counts[1];
			for (var r:int = 2; r <= 12; r++)
			{
				if (counts[r] > bestVotes)
				{
					bestVotes = counts[r];
					bestRun = r;
				}
			}
			// Only normalize if clearly blocky pixel art (far fewer 1px runs than bestRun)
			if (bestRun >= 2 && bestVotes > counts[1] * 3 && bestVotes >= 12)
			{
				return bestRun;
			}
			return 1;
		}

		/**
		 * Scale a pixel-art BitmapData by an exact factor using nearest-neighbor (zero blur!)
		 * so even with a DropShadowFilter applied, every pixel edge stays 100% razor-sharp at 4K.
		 */
		private static function nearestScaleBitmapData(src:BitmapData, scale:Number):BitmapData
		{
			var tw:int = Math.max(1, Math.round(src.width * scale));
			var th:int = Math.max(1, Math.round(src.height * scale));
			var out:BitmapData = new BitmapData(tw, th, true, 0);
			var m:Matrix = new Matrix();
			m.scale(scale, scale);
			if ("drawWithQuality" in out)
			{
				out.drawWithQuality(src, m, null, null, null, false, StageQuality.LOW);
			}
			else
			{
				out.draw(src, m, null, null, null, false);
			}
			return out;
		}

		public static function buildToJpeg(sd:*, outJpgPath:String, cachedPortraits:Array = null):Boolean
		{
			if (!sd || !outJpgPath) return false;
			var bmp:BitmapData = null;
			var tempBDs:Array = [];
			try
			{
				bmp = new BitmapData(W, H, false, 0x0B132B);

				// 1. Pure VcamBG stage background (full-bleed 4K, no top bar!)
				drawVcamBackdrop(bmp, sd);

				var card:Sprite = new Sprite();

				var vig:Shape = new Shape();
				vig.graphics.beginFill(0x050812, 0.26);
				vig.graphics.drawRect(0, 0, W, H);
				vig.graphics.endFill();
				card.addChild(vig);

				try { if ("updateRanks" in sd) sd.updateRanks(true); } catch (eUr:*) {}

				var players:Array = collectPlayers(sd, cachedPortraits);

				// Show WIN / LOSE ONLY when there is a single clear winner (never on ties / 2 winners / NoContest)
				var noContest:Boolean = false;
				try { noContest = Boolean(sd.NoContest); } catch (eNc:*) {}
				var winnerCount:int = 0;
				var anyKOOrFall:Boolean = false;
				for (var pi:int = 0; pi < players.length; pi++)
				{
					if (players[pi].rank == 1) winnerCount++;
					if (players[pi].kos > 0 || players[pi].falls > 0) anyKOOrFall = true;
				}
				var showWinLose:Boolean = (!noContest && winnerCount == 1 && anyKOOrFall);

				// Full-bleed panels from y=0 to H (no top bar!)
				if (players.length > 0)
				{
					drawPlayerPanels(card, players, 0, H, showWinLose, tempBDs);
				}

				// Slanted "VS" emblem centered at bottom-center between 1v1 fighters
				if (players.length == 2)
				{
					var botStripH2:Number = 50 * S;
					drawVsGraphic(card, W * 0.5, H - botStripH2 * 0.55, tempBDs);
				}

				// Official SSF2 Logo PNG floating cleanly in the upper-left corner
				drawCornerLogo(card);

				if ("drawWithQuality" in bmp)
				{
					bmp.drawWithQuality(card, null, null, null, null, false, StageQuality.HIGH);
				}
				else
				{
					bmp.draw(card, null, null, null, null, false);
				}

				var bytes:ByteArray = bmp.encode(new Rectangle(0, 0, W, H), new JPEGEncoderOptions(95));
				bmp.dispose();
				bmp = null;

				for (var ti:int = 0; ti < tempBDs.length; ti++)
				{
					try { (tempBDs[ti] as BitmapData).dispose(); } catch (eDisp:*) {}
				}

				var f:File = new File(outJpgPath);
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.WRITE);
				fs.writeBytes(bytes);
				fs.close();
				return true;
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[match_recorder] thumb build err: " + err);
				if (bmp) { try { bmp.dispose(); } catch (e2:*) {} }
				for (var ti2:int = 0; ti2 < tempBDs.length; ti2++)
				{
					try { (tempBDs[ti2] as BitmapData).dispose(); } catch (eDisp2:*) {}
				}
				return false;
			}
			return false;
		}

		private static function drawCornerLogo(card:Sprite):void
		{
			var lbd:BitmapData = getLogoBitmapData();
			if (!lbd) return;
			var lbmp:Bitmap = new Bitmap(lbd, PixelSnapping.AUTO, true);
			var targetW:Number = 1536; // 2x bigger (768 -> 1536) centered at top-middle!
			var lsc:Number = targetW / Number(lbd.width);
			lbmp.scaleX = lsc;
			lbmp.scaleY = lsc;
			lbmp.x = Math.round((W - targetW) * 0.5);
			lbmp.y = 20;
			lbmp.filters = [new DropShadowFilter(18, 45, 0x000000, 0.94, 30, 30, 2.4, 1)];
			card.addChild(lbmp);
		}

		private static function drawVcamBackdrop(bmp:BitmapData, sd:*):void
		{
			try
			{
				var cam:* = sd.CamRef;
				if (!cam || !cam.BGs) return;
				var bgs:* = cam.BGs;

				// 1. Best path: draw the live composed m_bg_holder (parent of non-foreground VcamBG sprites)
				//    at the exact 640x360 camera viewport framing scaled 6x to 4K — preserves all parallax layers,
				//    scroll pairs, relative positions, alpha, blend modes, and filters just like Menu Background!
				var bgHolder:DisplayObjectContainer = null;
				for (var hi:int = 0; hi < bgs.length; hi++)
				{
					var hbg:* = bgs[hi];
					if (!hbg || !hbg.sprite || (hbg.settings && hbg.settings.foreground)) continue;
					var hsp:DisplayObject = hbg.sprite as DisplayObject;
					if (hsp && hsp.parent)
					{
						bgHolder = hsp.parent;
						break;
					}
				}

				if (bgHolder)
				{
					var viewW:Number = 640;
					var viewH:Number = 360;
					try
					{
						var mainCls:* = EngineRefs.Main;
						if (mainCls && Number(mainCls.Width) > 0 && Number(mainCls.Height) > 0)
						{
							viewW = Number(mainCls.Width);
							viewH = Number(mainCls.Height);
						}
					}
					catch (eMw:*) {}

					var hMat:Matrix = bgHolder.transform.matrix ? bgHolder.transform.matrix.clone() : new Matrix();
					hMat.scale(W / viewW, H / viewH);
					if ("drawWithQuality" in bmp)
					{
						bmp.drawWithQuality(bgHolder, hMat, bgHolder.transform.colorTransform, null, null, false, StageQuality.HIGH);
					}
					else
					{
						bmp.draw(bgHolder, hMat, bgHolder.transform.colorTransform, null, null, false);
					}
					return;
				}

				// 2. Fallback: individual BGs if holder isn't mounted
				for (var i:int = 0; i < bgs.length; i++)
				{
					var bg:* = bgs[i];
					if (!bg || !bg.sprite || (bg.settings && bg.settings.foreground)) continue;
					var sp:DisplayObject = bg.sprite as DisplayObject;
					if (!sp) continue;

					var b:Rectangle = sp.getBounds(sp);
					if (b && b.width > 10 && b.height > 10)
					{
						var sc:Number = Math.max(W / b.width, H / b.height);
						var mat:Matrix = new Matrix();
						mat.translate(-(b.x + b.width * 0.5), -(b.y + b.height * 0.5));
						mat.scale(sc, sc);
						mat.translate(W * 0.5, H * 0.5);
						if ("drawWithQuality" in bmp)
						{
							bmp.drawWithQuality(sp, mat, sp.transform.colorTransform, null, null, false, StageQuality.HIGH);
						}
						else
						{
							bmp.draw(sp, mat, sp.transform.colorTransform, null, null, false);
						}
					}
				}
			}
			catch (err:*) {}
		}

		private static function getSeriesIconMC(statsName:String, seriesIcon:String):DisplayObject
		{
			var rm:* = EngineRefs.ResourceManager;
			if (!rm) return null;
			var icon:DisplayObject = null;
			try
			{
				if (statsName && ("getRosterSeriesIconMC" in rm))
				{
					icon = rm.getRosterSeriesIconMC(statsName) as DisplayObject;
				}
			}
			catch (e1:*) {}
			if (!icon && seriesIcon)
			{
				try { icon = rm.getLibraryMC(seriesIcon) as DisplayObject; } catch (e2:*) {}
			}
			return icon;
		}

		private static function collectPlayers(sd:*, cachedPortraits:Array):Array
		{
			var out:Array = [];
			var statsCls:* = EngineRefs.ssf2("engine.Stats");
			var list:* = sd.Players;
			if (!list) return out;
			for (var i:int = 0; i < list.length; i++)
			{
				var ch:* = list[i];
				if (!ch) continue;
				var ps:* = null;
				try { ps = ch.getPlayerSettings(); } catch (e0:*) {}
				var charId:String = ps ? String(ps.character) : "";
				var expNum:int = (ps && ("expansion" in ps)) ? int(ps.expansion) : -1;
				var statsName:String = charId;
				var dispName:String = charId.toUpperCase();
				var seriesIcon:String = "";
				try
				{
					if (statsCls && charId)
					{
						var st:* = (charId == "xp" || expNum >= 0)
							? (("resolveExpansionCharacterData" in statsCls) ? statsCls.resolveExpansionCharacterData(expNum) : null)
							: statsCls.getStats(charId, -1);
						if (st)
						{
							if (st.StatsName) statsName = String(st.StatsName);
							if (st.DisplayName) dispName = String(st.DisplayName).toUpperCase();
							if (st.SeriesIcon) seriesIcon = String(st.SeriesIcon);
						}
					}
				}
				catch (e1:*) {}

				// Only show a tag if the player actually has a custom nametag (NO P1/CPU tags!)
				var nametag:String = "";
				try
				{
					if (ps && ps.name && String(ps.name).length > 0)
					{
						nametag = String(ps.name);
					}
				}
				catch (e2:*) {}

				var col:uint = PLAYER_COLORS[i % PLAYER_COLORS.length];
				try
				{
					if (ps && int(ps.team) > 0)
					{
						var t:int = int(ps.team);
						if (t == 1) col = 0xE53935;
						else if (t == 2) col = 0x1E88E5;
						else if (t == 3) col = 0x43A047;
					}
				}
				catch (e3:*) {}

				var rank:int = 0;
				var kos:int = 0;
				var falls:int = 0;
				try
				{
					var mr:* = ch.getMatchResults();
					if (mr)
					{
						rank = int(mr.Rank);
						kos = int(mr.KOs);
						falls = int(mr.Falls);
					}
				}
				catch (e4:*) {}

				var portraitEntry:Object = (cachedPortraits && i < cachedPortraits.length) ? cachedPortraits[i] : null;
				if (portraitEntry is BitmapData)
				{
					portraitEntry = { bd: portraitEntry as BitmapData, isVector: false };
				}
				if (!portraitEntry && statsName)
				{
					portraitEntry = buildFullBodyPA(statsName, charId, ps ? int(ps.team) : -1, ps ? int(ps.costume) : -1);
				}
				if (!portraitEntry)
				{
					try
					{
						var hb:* = ("HealthBox" in ch) ? ch.HealthBox : null;
						if (hb && hb.charHead)
						{
							var hbd:BitmapData = snapshotClipToData(hb.charHead as DisplayObject, 1.0, false);
							if (hbd) portraitEntry = { bd: hbd, isVector: false };
						}
					}
					catch (eP1:*) {}
				}

				out.push({
					index: i,
					charId: charId,
					statsName: statsName,
					seriesIcon: seriesIcon,
					name: dispName,
					nametag: nametag,
					color: col,
					rank: rank,
					kos: kos,
					falls: falls,
					portraitBD: portraitEntry ? (portraitEntry.bd as BitmapData) : null,
					portraitIsVector: portraitEntry ? Boolean(portraitEntry.isVector) : false
				});
			}
			return out;
		}

		private static function drawPlayerPanels(card:Sprite, players:Array, bodyY:Number, bodyH:Number, showWinLose:Boolean, tempBDs:Array):void
		{
			var n:int = players.length;
			var cols:int = (n <= 4) ? n : 4;
			var rows:int = (n <= 4) ? 1 : 2;
			var cellW:Number = W / Number(cols);
			var cellH:Number = bodyH / Number(rows);
			var skew:Number = (rows == 1) ? (18 * S) : 0;

			var botStripH:Number = ((n <= 4) ? 50 : 35) * S;
			var availH:Number = cellH - botStripH;
			var fillW:Number = cellW * 1.06;
			var fillH:Number = availH * 1.06;

			// FILL mode + locked uniform pixel-block size across ALL pixel-art fighters!
			// Pick ONE consistent integer scale so every fighter shares identical pixel size
			// while filling their masked panel (wide capes/wings crop cleanly at the panel mask).
			var minPixelSc:int = (n == 2) ? 11 : (n <= 4 ? 8 : 5);
			var maxPixelSc:int = (n == 2) ? 14 : (n <= 4 ? 10 : 7);
			var sharedIntSc:int = minPixelSc;
			var maxFit:Number = 0;
			for (var si:int = 0; si < n; si++)
			{
				var sInfo:Object = players[si];
				if (sInfo.portraitBD && !sInfo.portraitIsVector)
				{
					var sbd:BitmapData = sInfo.portraitBD as BitmapData;
					var sFit:Number = Math.min(fillW / sbd.width, fillH / sbd.height);
					if (sFit > maxFit) maxFit = sFit;
				}
			}
			if (maxFit > 0)
			{
				sharedIntSc = Math.round(maxFit);
				if (sharedIntSc < minPixelSc) sharedIntSc = minPixelSc;
				if (sharedIntSc > maxPixelSc) sharedIntSc = maxPixelSc;
			}

			for (var i:int = 0; i < n; i++)
			{
				var info:Object = players[i];
				var isWinner:Boolean = (showWinLose && info.rank == 1);
				var colIdx:int = i % cols;
				var rowIdx:int = int(i / cols);
				var x0:Number = colIdx * cellW;
				var y0:Number = bodyY + rowIdx * cellH;

				var panel:Sprite = new Sprite();
				var maskShape:Shape = new Shape();
				var g:Graphics = panel.graphics;
				var mg:Graphics = maskShape.graphics;

				var xTL:Number = x0 + (colIdx == 0 ? 0 : skew * 0.5);
				var xTR:Number = x0 + cellW + (colIdx == cols - 1 ? 0 : skew * 0.5);
				var xBR:Number = x0 + cellW - (colIdx == cols - 1 ? 0 : skew * 0.5);
				var xBL:Number = x0 - (colIdx == 0 ? 0 : skew * 0.5);

				g.beginFill(info.color, isWinner ? 0.44 : 0.30);
				g.moveTo(xTL, y0); g.lineTo(xTR, y0); g.lineTo(xBR, y0 + cellH); g.lineTo(xBL, y0 + cellH);
				g.endFill();

				mg.beginFill(0xFFFFFF, 1);
				mg.moveTo(xTL, y0); mg.lineTo(xTR, y0); mg.lineTo(xBR, y0 + cellH); mg.lineTo(xBL, y0 + cellH);
				mg.endFill();

				var contentLayer:Sprite = new Sprite();
				contentLayer.mask = maskShape;
				panel.addChild(maskShape);
				panel.addChild(contentLayer);

				// 1. Subtle Series Icon watermark in background (crisp vector at 4K)
				try
				{
					var bgIcon:DisplayObject = getSeriesIconMC(info.statsName, info.seriesIcon);
					if (bgIcon)
					{
						var ib:Rectangle = bgIcon.getBounds(bgIcon);
						if (ib && ib.width > 1 && ib.height > 1)
						{
							var isc:Number = Math.min((cellW * 0.72) / ib.width, (cellH * 0.70) / ib.height);
							bgIcon.scaleX = isc;
							bgIcon.scaleY = isc;
							bgIcon.x = x0 + cellW * 0.5 - (ib.x + ib.width * 0.5) * isc;
							bgIcon.y = y0 + cellH * 0.45 - (ib.y + ib.height * 0.5) * isc;
							bgIcon.alpha = 0.16;
							contentLayer.addChild(bgIcon);
						}
					}
				}
				catch (eIcon:*) {}

				// 2. Full-body PA portrait in FILL mode:
				//    - Pixel-art sprites: locked uniform integer pixel scale (exact same pixel-block size!)
				//    - HD / pure-vector sprites: smooth cover-fill scale
				if (info.portraitBD)
				{
					var pbd:BitmapData = info.portraitBD as BitmapData;
					var pbmp:Bitmap = null;
					var drawW:Number = 0;
					var drawH:Number = 0;

					if (info.portraitIsVector)
					{
						var coverSc:Number = Math.max(fillW / pbd.width, fillH / pbd.height);
						pbmp = new Bitmap(pbd, PixelSnapping.AUTO, true);
						pbmp.scaleX = coverSc;
						pbmp.scaleY = coverSc;
						drawW = pbd.width * coverSc;
						drawH = pbd.height * coverSc;
					}
					else
					{
						var scaledBD:BitmapData = nearestScaleBitmapData(pbd, sharedIntSc);
						tempBDs.push(scaledBD);
						pbmp = new Bitmap(scaledBD, PixelSnapping.ALWAYS, false);
						drawW = scaledBD.width;
						drawH = scaledBD.height;
					}

					pbmp.x = Math.round(x0 + cellW * 0.5 - drawW * 0.5);
					// Center vertically, but keep head/upper body cleanly in frame when tall PAs overflow
					var targetY:Number = y0 + availH * 0.52 - drawH * 0.5;
					if (drawH > availH)
					{
						targetY = y0 - (drawH - availH) * 0.22;
					}
					pbmp.y = Math.round(targetY);
					pbmp.filters = [new DropShadowFilter(18, 45, 0x000000, 0.85, 24, 24, 1.8, 1)];
					contentLayer.addChild(pbmp);
				}

				// Bottom dark strip inside panel for crisp [Series Icon] + Fighter Name (or Nametag)
				var botStrip:Shape = new Shape();
				botStrip.graphics.beginFill(0x000000, 0.66);
				botStrip.graphics.drawRect(x0 - 120, y0 + cellH - botStripH, cellW + 240, botStripH + 24);
				botStrip.graphics.endFill();
				contentLayer.addChild(botStrip);

				// Clean black panel border
				var border:Shape = new Shape();
				border.graphics.lineStyle(12, 0x000000, 0.88);
				border.graphics.moveTo(xTL, y0);
				border.graphics.lineTo(xTR, y0);
				border.graphics.lineTo(xBR, y0 + cellH);
				border.graphics.lineTo(xBL, y0 + cellH);
				border.graphics.lineTo(xTL, y0);
				panel.addChild(border);

				// Character Series Icon + Nametag IN CAPS (if set) OR Character Name, auto-fitted cleanly inside each panel!
				// Winner's name + Series Icon are tinted light green (no WIN/LOSE badges!)
				var displayLabel:String = (info.nametag && info.nametag.length > 0) ? info.nametag.toUpperCase() : info.name;
				var nameSize:int = Math.round(((n == 2) ? 30 : (n <= 4 ? 21.25 : 16.25)) * S);
				var nameColor:uint = isWinner ? 0x81FF9C : 0xFFFFFF;
				var nameTf:TextField = makeText(displayLabel, nameSize, nameColor);

				var nameIcon:DisplayObject = null;
				var iconW:Number = 0;
				var iconGap:Number = Math.round(nameSize * 0.24);
				try
				{
					nameIcon = getSeriesIconMC(info.statsName, info.seriesIcon);
					if (nameIcon)
					{
						var nib:Rectangle = nameIcon.getBounds(nameIcon);
						if (nib && nib.width > 1 && nib.height > 1)
						{
							var targetIconH:Number = botStripH * 0.66;
							var nisc:Number = Math.min(targetIconH / nib.height, (botStripH * 0.82) / nib.width);
							nameIcon.scaleX = nisc;
							nameIcon.scaleY = nisc;
							iconW = nib.width * nisc;

							if (isWinner)
							{
								nameIcon.transform.colorTransform = new ColorTransform(0, 0, 0, 1, 129, 255, 156, 0);
							}
							else
							{
								nameIcon.transform.colorTransform = new ColorTransform(0, 0, 0, 1, 255, 255, 255, 0);
							}
							nameIcon.filters = [new DropShadowFilter(6, 45, 0x000000, 0.95, 10, 10, 2, 1)];
						}
						else
						{
							nameIcon = null;
						}
					}
				}
				catch (eNI:*) { nameIcon = null; }

				var nameGroup:Sprite = new Sprite();
				var totalW:Number = nameTf.width + (nameIcon ? (iconW + iconGap) : 0);
				if (nameIcon)
				{
					var nib2:Rectangle = nameIcon.getBounds(nameIcon);
					nameIcon.x = -nib2.x * nameIcon.scaleX;
					nameIcon.y = -(nib2.y + nib2.height * 0.5) * nameIcon.scaleY;
					nameGroup.addChild(nameIcon);
					nameTf.x = iconW + iconGap;
				}
				else
				{
					nameTf.x = 0;
				}
				nameTf.y = -nameTf.height * 0.5;
				nameGroup.addChild(nameTf);

				// Clamp combined [Icon + Name] width inside the panel's safe bottom width
				var safeBotW:Number = (xBR - xBL) - Math.abs(skew) * 0.35 - 72;
				var fitScale:Number = (totalW > safeBotW && safeBotW > 80) ? (safeBotW / totalW) : 1.0;
				nameGroup.scaleX = fitScale;
				nameGroup.scaleY = fitScale;

				var stripCenterX:Number = (xBL + xBR) * 0.5;
				var stripMidY:Number = y0 + cellH - botStripH * 0.5;
				nameGroup.x = Math.round(stripCenterX - (totalW * fitScale) * 0.5);
				nameGroup.y = Math.round(stripMidY);
				panel.addChild(nameGroup);

				card.addChild(panel);
			}
		}

		private static function drawVsGraphic(card:Sprite, cx:Number, cy:Number, tempBDs:Array):void
		{
			// Crisp 4K Nimbus "VS" (half previous size) rendered to offscreen BitmapData then slanted cleanly
			var vsTf:TextField = makeText("VS", Math.round(54 * S), 0xFFFFFF, true);
			vsTf.filters = [
				new GlowFilter(0x000000, 1.0, 28, 28, 6, 2),
				new DropShadowFilter(18, 45, 0xE53935, 1.0, 18, 18, 2.0, 1)
			];
			var pad:int = 90;
			var bw:int = Math.ceil(vsTf.width) + pad * 2;
			var bh:int = Math.ceil(vsTf.height) + pad * 2;
			var bd:BitmapData = new BitmapData(bw, bh, true, 0);
			tempBDs.push(bd);
			var dm:Matrix = new Matrix();
			dm.translate(pad, pad);
			bd.draw(vsTf, dm, null, null, null, true);

			var bmp:Bitmap = new Bitmap(bd, PixelSnapping.AUTO, true);
			var vm:Matrix = new Matrix();
			vm.translate(-bw * 0.5, -bh * 0.5);
			vm.c = -0.22;
			vm.tx += cx;
			vm.ty += cy;
			bmp.transform.matrix = vm;
			card.addChild(bmp);
		}
	}
}
