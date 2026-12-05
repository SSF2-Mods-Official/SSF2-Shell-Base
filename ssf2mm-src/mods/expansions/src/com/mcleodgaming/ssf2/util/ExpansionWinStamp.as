package com.mcleodgaming.ssf2.util
{
	import flash.display.BitmapData;
	import flash.display.MovieClip;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;
	import ssf2mm.shared.EngineRefs;

	/**
	 * PA portrait on a gradient sampled from the PA → classic.png / allstar.png.
	 * See Dev Wiki win-screen-stamp.
	 */
	public class ExpansionWinStamp
	{
		private static const W:int = 640;
		private static const H:int = 360;

		/** Soft extract: stamp job chars (missing only) then continue. */
		public static function startExtract(onComplete:Function = null):void
		{
			stampAllPacks(false);
			if (onComplete != null)
			{
				try
				{
					onComplete();
				}
				catch (cbErr:*)
				{
					winLog("onComplete err " + cbErr);
				};
			};
		}

		public static function stampListed():void
		{
			stampAllPacks(false);
		}

		public static function stampFallbackListed():void
		{
			stampAllPacks(false);
		}

		/**
		 * Walk every character pack. Soft extract filters to job ids when active.
		 * force=true overwrites existing classic/allstar PNGs.
		 */
		public static function stampAllPacks(force:Boolean = false):void
		{
			var root:File;
			var listing:Array;
			var i:int;
			var folder:File;
			var pid:String;
			var n:int;
			try
			{
				root = File.applicationDirectory.resolvePath("expansions/character");
				if (!root.exists || !root.isDirectory)
				{
					return;
				};
				listing = root.getDirectoryListing();
				n = 0;
				i = 0;
				while (i < listing.length)
				{
					folder = listing[i] as File;
					i++;
					if (!folder || !folder.isDirectory || folder.name.charAt(0) == "_")
					{
						continue;
					};
					pid = folder.name.replace(/[^a-zA-Z0-9_]/g, "_");
					if (!ExpansionSoftExtract.wantsCharacter(pid)
						&& !ExpansionSoftExtract.wantsCharacter(folder.name))
					{
						continue;
					};
					if (stampFolder(folder, pid, force))
					{
						n++;
					};
				};
				winLog("done packs=" + n + " force=" + (force ? 1 : 0));
			}
			catch (err:*)
			{
				winLog("all fail " + err);
			};
		}

		/** After charselect.png lands in the folder-UI cache — fill missing classic/allstar. */
		public static function stampPackIfNeeded(packId:String):void
		{
			var folder:File;
			var mapped:String;
			if (!packId)
			{
				return;
			};
			// Charselect decodes finish after the stage queue is armed and paintChipExactMap
			// blocks the frame, so the preview pump stays on "starting…".
			if (ExpansionSoftExtract.stagePump)
			{
				winLog("hold id=" + packId + " via=stages");
				return;
			};
			try
			{
				mapped = RealExpansionsMod.packFolderPath(packId);
				folder = mapped ? new File(mapped) : null;
				if (!folder || !folder.exists)
				{
					folder = File.applicationDirectory.resolvePath(
						"expansions/character/" + packId);
				};
				if (folder && folder.exists)
				{
					stampFolder(folder, packId, false);
				};
			}
			catch (err:*)
			{
			};
		}

		/** Boot: mass walk only with force flag or soft extract. Play is stamp-only. */
		public static function stampFromBootFlag():void
		{
			var flag:File;
			try
			{
				if (ExpansionSoftExtract.active)
				{
					stampAllPacks(false);
					return;
				};
				flag = File.applicationDirectory.resolvePath("expansions/state/win_stamp_force.flag");
				if (!flag.exists)
				{
					winLog("boot skip via=play-stamp-only");
					return;
				};
				stampAllPacks(true);
				try
				{
					flag = ExpansionCssSidecars.writableFile(flag) || flag;
					if (flag.exists)
					{
						flag.deleteFile();
					};
				}
				catch (delErr:*)
				{
					winLog("force flag del " + delErr);
				};
			}
			catch (err:*)
			{
				winLog("boot flag " + err);
			};
		}

		private static function stampFolder(folder:File, packId:String, force:Boolean):Boolean
		{
			var assets:File;
			var classicFile:File;
			var allstarFile:File;
			var src:BitmapData;
			var painted:BitmapData;
			var ownSrc:Boolean;
			var via:String;
			var classic:int;
			var allstar:int;
			var colors:Object;
			var needClassic:Boolean;
			var needAllstar:Boolean;
			assets = ExpansionCssSidecars.writableFile(folder.resolvePath("assets"));
			if (!assets)
			{
				return false;
			};
			try
			{
				if (!assets.exists)
				{
					assets.createDirectory();
				};
			}
			catch (mkErr:*)
			{
			};
			classicFile = ExpansionCssSidecars.writableFile(assets.resolvePath("classic.png"));
			allstarFile = ExpansionCssSidecars.writableFile(assets.resolvePath("allstar.png"));
			needClassic = Boolean(classicFile && (force || !classicFile.exists));
			needAllstar = Boolean(allstarFile && (force || !allstarFile.exists));
			if (!needClassic && !needAllstar)
			{
				return false;
			};
			src = loadSourcePng(packId);
			via = "png";
			ownSrc = false;
			if (!src)
			{
				src = drawLibraryPose(packId);
				via = "clip";
				ownSrc = Boolean(src);
			};
			if (!src)
			{
				return false;
			};
			// Base costume on classic/allstar PA (same map as select.png).
			// Never dispose loadSourcePng — that BD is the folder UI cache.
			painted = null;
			try
			{
				painted = ExpansionSelectBake.paintChipExactMap(src, packId);
				if (painted)
				{
					if (ownSrc)
					{
						try { src.dispose(); } catch (srcDisp:*) {}
					};
					src = painted;
					ownSrc = true;
					via = via + "+base";
				};
			}
			catch (paintErr:*)
			{
				winLog("id=" + packId + " base-paint err " + paintErr);
			};
			colors = samplePaColors(src);
			classic = 0;
			allstar = 0;
			if (needClassic)
			{
				if (writeStamp(classicFile, src, colors.classicTop, colors.classicBot))
				{
					classic = 1;
				};
			};
			if (needAllstar)
			{
				if (writeStamp(allstarFile, src, colors.allstarTop, colors.allstarBot))
				{
					allstar = 1;
				};
			};
			if (ownSrc && src)
			{
				try { src.dispose(); } catch (ownDisp:*) {}
			};
			if (classic > 0 || allstar > 0)
			{
				winLog(
					"id=" + packId
					+ " via=" + via
					+ " classic=" + classic
					+ " allstar=" + allstar
					+ " force=" + (force ? 1 : 0)
					+ " colors=#" + hex6(colors.classicTop)
					+ "/#" + hex6(colors.classicBot)
					+ "|#" + hex6(colors.allstarTop)
					+ "/#" + hex6(colors.allstarBot));
				return true;
			};
			return false;
		}

		private static function samplePaColors(src:BitmapData):Object
		{
			var x:int;
			var y:int;
			var c:uint;
			var a:int;
			var r:int;
			var g:int;
			var b:int;
			var n:int;
			var sumR:Number;
			var sumG:Number;
			var sumB:Number;
			var avgR:int;
			var avgG:int;
			var avgB:int;
			var top:uint;
			var bot:uint;
			var out:Object;
			sumR = 0;
			sumG = 0;
			sumB = 0;
			n = 0;
			y = 0;
			while (y < src.height)
			{
				x = 0;
				while (x < src.width)
				{
					c = src.getPixel32(x, y);
					a = (c >>> 24) & 0xff;
					if (a > 140)
					{
						r = (c >> 16) & 0xff;
						g = (c >> 8) & 0xff;
						b = c & 0xff;
						if ((r + g + b) > 40 && (r + g + b) < 720)
						{
							sumR += r;
							sumG += g;
							sumB += b;
							n++;
						};
					};
					x += 3;
				};
				y += 3;
			};
			if (n < 8)
			{
				return {
					classicTop: 0x1a3a6e,
					classicBot: 0x4a90d9,
					allstarTop: 0x3a1a5e,
					allstarBot: 0xc9a227
				};
			};
			avgR = int(sumR / n);
			avgG = int(sumG / n);
			avgB = int(sumB / n);
			top = rgb(clamp(avgR * 0.35), clamp(avgG * 0.35), clamp(avgB * 0.45));
			bot = rgb(clamp(avgR * 0.85 + 40), clamp(avgG * 0.85 + 40), clamp(avgB * 0.85 + 40));
			return {
				classicTop: rgb(
					clamp(((top >> 16) & 0xff) * 0.85),
					clamp(((top >> 8) & 0xff) * 0.9),
					clamp(((top & 0xff) * 1.15) + 20)),
				classicBot: rgb(
					clamp(((bot >> 16) & 0xff) * 0.9),
					clamp(((bot >> 8) & 0xff) * 0.95),
					clamp((bot & 0xff) * 1.05)),
				allstarTop: rgb(
					clamp(((top >> 16) & 0xff) * 1.05 + 10),
					clamp(((top >> 8) & 0xff) * 0.75),
					clamp(((top & 0xff) * 1.1) + 15)),
				allstarBot: rgb(
					clamp(((bot >> 16) & 0xff) * 1.15 + 30),
					clamp(((bot >> 8) & 0xff) * 0.95 + 20),
					clamp((bot & 0xff) * 0.7))
			};
		}

		private static function rgb(r:int, g:int, b:int):uint
		{
			return (clamp(r) << 16) | (clamp(g) << 8) | clamp(b);
		}

		private static function clamp(v:Number):int
		{
			if (v < 0)
			{
				return 0;
			};
			if (v > 255)
			{
				return 255;
			};
			return int(v);
		}

		private static function hex6(c:uint):String
		{
			var s:String;
			s = (c & 0xffffff).toString(16);
			while (s.length < 6)
			{
				s = "0" + s;
			};
			return s;
		}

		/**
		 * Classic/allstar PA: prefer charselect (cache or disk warm), never select.png.
		 * select_src only when charselect.png is absent.
		 */
		private static function loadSourcePng(packId:String):BitmapData
		{
			var bd:BitmapData;
			var folder:File;
			var file:File;
			var hasCs:Boolean;
			bd = ExpansionFolderUi.getBdPublic(packId, "charselect");
			if (bd)
			{
				return bd;
			};
			hasCs = false;
			try
			{
				folder = File.applicationDirectory.resolvePath(
					"expansions/character/" + packId);
				file = ExpansionCssSidecars.writableFile(
					folder.resolvePath("assets/charselect.png"));
				hasCs = Boolean(file && file.exists);
			}
			catch (fErr:*)
			{
				hasCs = false;
			};
			if (hasCs)
			{
				// Kick async decode; stamp may retry next boot if still cold.
				ExpansionFolderUi.warmCssSlots(packId);
				bd = ExpansionFolderUi.getBdPublic(packId, "charselect");
				if (bd)
				{
					return bd;
				};
				return null;
			};
			bd = ExpansionFolderUi.getBdPublic(packId, "select_src");
			if (bd)
			{
				return bd;
			};
			return ExpansionFolderUi.getBdPublic(packId, "cssp");
		}

		private static function drawLibraryPose(packId:String):BitmapData
		{
			var RM:*;
			var mc:MovieClip;
			var names:Array;
			var i:int;
			var bounds:Rectangle;
			var bd:BitmapData;
			var m:Matrix;
			try
			{
				RM = EngineRefs.ResourceManager;
				if (!RM || !RM.getLibraryMC)
				{
					return null;
				};
				names = [packId + "_cssp", packId + "_charselect", packId + "_win", packId + "_stand"];
				i = 0;
				while (i < names.length)
				{
					mc = RM.getLibraryMC(String(names[i])) as MovieClip;
					i++;
					if (!mc)
					{
						continue;
					};
					bounds = mc.getBounds(mc);
					if (!bounds || bounds.width < 2 || bounds.height < 2)
					{
						continue;
					};
					bd = new BitmapData(Math.ceil(bounds.width) + 4, Math.ceil(bounds.height) + 4, true, 0);
					m = new Matrix();
					m.translate(2 - bounds.x, 2 - bounds.y);
					bd.draw(mc, m, null, null, null, true);
					return bd;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function writeStamp(file:File, src:BitmapData, bgTop:uint, bgBot:uint):Boolean
		{
			var canvas:BitmapData;
			var y:int;
			var t:Number;
			var c:uint;
			var m:Matrix;
			var scale:Number;
			var dx:Number;
			var dy:Number;
			if (!file || !src)
			{
				return false;
			};
			try
			{
				canvas = new BitmapData(W, H, false, bgTop);
				y = 0;
				while (y < H)
				{
					t = y / (H - 1);
					c = mixRgb(bgTop, bgBot, t);
					canvas.fillRect(new Rectangle(0, y, W, 1), c);
					y++;
				};
				scale = Math.min((W * 0.55) / src.width, (H * 0.85) / src.height);
				if (scale <= 0 || isNaN(scale))
				{
					scale = 1;
				};
				dx = (W - src.width * scale) * 0.5;
				dy = (H - src.height * scale) * 0.55;
				m = new Matrix();
				m.scale(scale, scale);
				m.translate(dx, dy);
				canvas.draw(src, m, null, null, null, true);
				return writePng(file, canvas);
			}
			catch (err:*)
			{
				winLog("png fail " + err);
			};
			return false;
		}

		private static function writePng(file:File, bd:BitmapData):Boolean
		{
			var enc:Class;
			var bytes:ByteArray;
			var stream:FileStream;
			if (!file || !bd)
			{
				return false;
			};
			try
			{
				enc = EngineRefs.cls("com.adobe.images.PNGEncoder") as Class;
				if (!enc)
				{
					return false;
				};
				bytes = enc["encode"](bd) as ByteArray;
				if (!bytes)
				{
					return false;
				};
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeBytes(bytes);
				stream.close();
				return true;
			}
			catch (err:*)
			{
				winLog("png fail " + err);
			};
			return false;
		}

		private static function mixRgb(a:uint, b:uint, t:Number):uint
		{
			var ar:int = (a >> 16) & 0xff;
			var ag:int = (a >> 8) & 0xff;
			var ab:int = a & 0xff;
			var br:int = (b >> 16) & 0xff;
			var bg:int = (b >> 8) & 0xff;
			var bb:int = b & 0xff;
			var r:int = int(ar + (br - ar) * t);
			var g:int = int(ag + (bg - ag) * t);
			var bl:int = int(ab + (bb - ab) * t);
			return (r << 16) | (g << 8) | bl;
		}

		private static function winLog(msg:String):void
		{
			try
			{
				EngineRefs.gameLog("[win_stamp] " + msg);
			}
			catch (e0:*)
			{
				try
				{
					EngineRefs.GameLog.write("[win_stamp] " + msg);
				}
				catch (e1:*)
				{
				};
			};
		}
	}
}
