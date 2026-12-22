package com.mcleodgaming.ssf2.util
{
	import com.mcleodgaming.ssf2.*;
	import com.mcleodgaming.ssf2.engine.*;
	import flash.display.*;
	import flash.events.*;
	import flash.filesystem.*;
	import flash.geom.*;
	import flash.system.*;
	import flash.text.*;
	import flash.utils.ByteArray;
	import ssf2mm.shared.EngineRefs;

	/**
	 * First CSS capture: draw &lt;id&gt;_head PA into donor select.png blue plate.
	 * Nameplate uses Buu DefineText chid 15 bounds as reference only — no assets.swf at runtime.
	 */
	public class ExpansionSelectFromHead
	{
		public static const STAMP_NAME:String = "select_from_head.ok";
		public static const SELECT_NAME:String = "select.png";
		/** Baked CSS plate is exactly 44×8 = 352. Smaller FMC sprites are not the chip. */
		public static const SELECT_CHIP_SIZE:int = 352;
		public static const SELECT_SRC_NAME:String = "select_src.png";
		/** Player-box PA on disk — same pixels as select_src; loaded as `{id}_charselect`. */
		public static const CHARSELECT_NAME:String = "charselect.png";
		public static const NAME_FILE:String = "name.txt";
		/** Legacy marker; needsHueCostumes ignores it so beta packs still get a costumes.json. */
		public static const HUE_SKIP_NAME:String = "costumes.hue.skip";
		public static const DONOR_REL:String = "data/ssf2mm/templates/select.png";

		// Donor 44×44: fill the light-blue box including the pale border (not only inner plate).
		// Inner plate alone was (3,14,38×27); plate+border is (2,13,40×29).
		private static const PLATE_X:int = 2;
		private static const PLATE_Y:int = 13;
		private static const PLATE_W:int = 40;
		private static const PLATE_H:int = 29;
		// Bake chrome×N so PA + raster name stay sharp when CSS fits to 42 / fullscreen stage scale.
		private static const CHIP_SCALE:int = 8;
		// Raster *_head larger than native bounds so select_src stays sharp in the plate.
		private static const PA_DRAW_SCALE:Number = 8;
		private static const PA_DRAW_MAX:int = 1024;
		// Cover-fill then zoom in 25% so the face fills the blue box.
		private static const PA_ZOOM:Number = 1.25;
		// Sparse edge strips (sword tips) below this opaque density get trimmed.
		private static const SPARSE_DENSITY:Number = 0.10;
		private static const SPARSE_STRIP_FRAC:Number = 0.06;
		private static const SPARSE_KEEP_FRAC:Number = 0.50;
		// Donor select.png dark name bar is rows 0..12 (13px); plate starts at y=13.
		private static const REF_NAME_Y:Number = 0;
		private static const REF_NAME_H:Number = 13;
		private static const BAR_PAD:Number = 1;
		private static const BAR_INNER_W:Number = 42;
		/** Max nameplate size at donor 44px scale (bake uses max × chip/44). */
		private static const NAME_FONT_MAX:Number = 8;
		/** Wrap two-word names when letter count (no spaces) reaches this. */
		private static const NAME_WRAP_LETTERS:int = 12;
		/** Tall/narrow PA — extra zoom on chip + player-box fit. */
		private static const THIN_PA_ASPECT:Number = 1.75;
		private static const THIN_PA_ZOOM:Number = 1.25;
		private static const CSS_BASE:Number = 42;

		private static var s_donor:BitmapData = null;
		private static var s_donorLoading:Boolean = false;
		private static var s_failLogged:Object = {};
		/** Cache hasStamp — Play getLibraryMC must not FileStream info.json per call. */
		private static var s_stampCache:Object = {};

		public static function preloadDonor():void
		{
			var file:File;
			var stream:FileStream;
			var bytes:ByteArray;
			var loader:Loader;
			var ctx:LoaderContext;
			if (s_donor || s_donorLoading)
			{
				return;
			};
			s_donorLoading = true;
			try
			{
				file = ExpansionCssSidecars.writableFile(
					File.applicationDirectory.resolvePath(DONOR_REL));
				if (!file || !file.exists)
				{
					s_donorLoading = false;
					GameLog.write("[real_expansions] select_from_head donor missing");
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes);
				stream.close();
				loader = new Loader();
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function (e:Event):void
				{
					var content:*;
					try
					{
						content = e.target.content;
						if (content is Bitmap)
						{
							s_donor = (content as Bitmap).bitmapData.clone();
							GameLog.write(
								"[real_expansions] select_from_head donor "
								+ s_donor.width + "x" + s_donor.height);
						};
					}
					catch (err:*)
					{
					};
					s_donorLoading = false;
				});
				loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function (e:IOErrorEvent):void
				{
					s_donorLoading = false;
					GameLog.write("[real_expansions] select_from_head donor load error");
				});
				ctx = new LoaderContext();
				ctx.checkPolicyFile = false;
				loader.loadBytes(bytes, ctx);
			}
			catch (err:*)
			{
				s_donorLoading = false;
				GameLog.write("[real_expansions] select_from_head donor fail " + err);
			};
		}

		public static function hasStamp(packId:String):Boolean
		{
			var folder:File = packFolder(packId);
			var info:File;
			var selectPng:File;
			var stream:FileStream;
			var text:String;
			var parsed:Object;
			var stamped:Boolean;
			var ok:Boolean;
			if (!packId)
			{
				return false;
			};
			if (s_stampCache[packId] != null)
			{
				return Boolean(s_stampCache[packId]);
			};
			if (!folder)
			{
				s_stampCache[packId] = false;
				return false;
			};
			stamped = false;
			try
			{
				info = ExpansionCssSidecars.writableFile(folder.resolvePath("info.json"));
				if (info && info.exists)
				{
					stream = new FileStream();
					stream.open(info, FileMode.READ);
					text = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					parsed = JSON.parse(text);
					if (parsed && parsed.selectFromHead)
					{
						stamped = true;
					};
				};
			}
			catch (infoErr:*)
			{
			};
			if (!stamped)
			{
				try
				{
					stamped = ExpansionCssSidecars.writableFile(folder.resolvePath("assets/" + STAMP_NAME)).exists;
				}
				catch (err:*)
				{
				};
			};
			if (!stamped)
			{
				s_stampCache[packId] = false;
				return false;
			};
			// Stamp string alone is not enough — wiped assets/ must rebake select.
			// Full-body FMC `{id}_select` (e.g. Frieza 715×959) is not the CSS chip.
			ok = false;
			try
			{
				selectPng = ExpansionCssSidecars.writableFile(folder.resolvePath("assets/" + SELECT_NAME));
				ok = Boolean(selectPng && selectPng.exists && selectPngIsChip(selectPng));
			}
			catch (selErr:*)
			{
			};
			s_stampCache[packId] = ok;
			return ok;
		}

		/** Soft extract / stamp write — drop cache so next hasStamp re-reads disk. */
		public static function clearStampCache(packId:String = null):void
		{
			if (packId)
			{
				delete s_stampCache[packId];
				return;
			};
			s_stampCache = {};
		}

		/** True when PNG IHDR is the CSS plate (exactly SELECT_CHIP_SIZE square). */
		public static function selectPngIsChip(file:File):Boolean
		{
			var stream:FileStream;
			var bytes:ByteArray;
			var w:int;
			var h:int;
			if (!file || !file.exists || file.size < 24)
			{
				return false;
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes, 0, 24);
				stream.close();
				if (bytes.length < 24 || bytes[0] != 137)
				{
					return false;
				};
				w = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
				h = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
				return w == SELECT_CHIP_SIZE && h == SELECT_CHIP_SIZE;
			}
			catch (err:*)
			{
				try
				{
					if (stream)
					{
						stream.close();
					};
				}
				catch (closeErr:*)
				{
				};
			};
			return false;
		}

		/**
		 * Stamped select: raster name into chip pixels (device TextField ignores stage scale),
		 * then same 42-base Bitmap fit as folder UI.
		 */
		public static function trySelectMc(packId:String):MovieClip
		{
			var bd:BitmapData;
			var labeled:BitmapData;
			var label:String;
			var wrap:MovieClip;
			var bmp:Bitmap;
			var step:String;
			if (!packId || !hasStamp(packId))
			{
				return null;
			};
			try
			{
				step = "bd";
				bd = ExpansionFolderUi.getBdPublic(packId, "select");
				if (!bd)
				{
					ExpansionFolderUi.tryFolderAssetMC(packId, "select");
					bd = ExpansionFolderUi.getBdPublic(packId, "select");
				};
				if (!bd)
				{
					return null;
				};
				step = "label";
				label = resolveDisplayName(packId, null);
				step = "clone";
				labeled = bd.clone();
				step = "paint";
				if (!hasBakedNameplate(labeled))
				{
					paintNameplate(labeled, label);
				};
				step = "fit";
				wrap = ExpansionPortraitResources.bitmapDataToFittedMC(
					labeled, CSS_BASE, CSS_BASE, "center");
				if (!wrap)
				{
					try { labeled.dispose(); } catch (dErr:*) {}
					return null;
				};
				bmp = wrap.numChildren > 0 ? wrap.getChildAt(0) as Bitmap : null;
				if (bmp)
				{
					bmp.smoothing = false;
					bmp.pixelSnapping = "always";
				};
				GameLog.write(
					"[real_expansions] select_from_head mc id=" + packId
					+ " label=\"" + label + "\""
					+ " chip=" + labeled.width + "x" + labeled.height);
				return wrap;
			}
			catch (err:*)
			{
				if (!s_failLogged[packId])
				{
					s_failLogged[packId] = true;
					GameLog.write(
						"[real_expansions] select_from_head mc fail id=" + packId
						+ " step=" + step + " " + String(err)
						+ (err && err.message ? (" msg=" + err.message) : ""));
				};
				return null;
			};
		}

		/** True when the chip's dark top bar already contains baked white nameplate pixels. */
		private static function hasBakedNameplate(chip:BitmapData):Boolean
		{
			var n:Number;
			var x0:int;
			var x1:int;
			var y0:int;
			var y1:int;
			var stepX:int;
			var stepY:int;
			var x:int;
			var y:int;
			var px:uint;
			var bright:int = 0;
			if (!chip || chip.width < 16 || chip.height < 16)
			{
				return false;
			};
			n = chip.width / 44.0;
			x0 = int(Math.round(2 * n));
			x1 = int(Math.round(42 * n));
			y0 = int(Math.round(2 * n));
			y1 = int(Math.round(12 * n));
			if (x1 > chip.width) x1 = chip.width;
			if (y1 > chip.height) y1 = chip.height;
			stepX = n >= 4 ? 4 : 1;
			stepY = n >= 4 ? 2 : 1;
			for (y = y0; y < y1; y += stepY)
			{
				for (x = x0; x < x1; x += stepX)
				{
					px = chip.getPixel(x, y);
					if (((px >> 16) & 0xFF) > 180 && ((px >> 8) & 0xFF) > 180 && (px & 0xFF) > 180)
					{
						bright++;
						if (bright >= 12)
						{
							return true;
						};
					};
				};
			};
			return false;
		}

		/** Draw label centered in the dark bar; bar size follows chip pixels (donor×N). */
		private static function paintNameplate(chip:BitmapData, label:String):void
		{
			var tf:TextField;
			var fmt:TextFormat;
			var size:int;
			var n:Number;
			var barW:Number;
			var barH:Number;
			var barX:Number;
			var barY:Number;
			var m:Matrix;
			var gutter:Number;
			var innerW:Number;
			var ox:Number;
			var oy:Number;
			var text:String;
			var wrap:Boolean;
			var words:Array;
			var letters:int;
			var firstLen:int;
			var glyphH:Number;
			var lm:TextLineMetrics;
			var line:int;
			var maxLineW:Number;
			var pad:Number;
			if (!chip || !label || chip.width < 8)
			{
				return;
			};
			n = chip.width / 44.0;
			barX = BAR_PAD * n;
			barY = REF_NAME_Y * n;
			barW = BAR_INNER_W * n;
			barH = REF_NAME_H * n;
			if (barW < 4 || barH < 4)
			{
				return;
			};
			text = label.toUpperCase().replace(/_/g, " ").replace(/^\s+|\s+$/g, "").replace(/\s+/g, " ");
			words = text.split(" ");
			letters = text.replace(/ /g, "").length;
			firstLen = words.length > 0
				? String(words[0]).replace(/[^A-Z0-9]/g, "").length
				: 0;
			// Side pad so glyphs (Eggman N, Ronaldo O) are not clipped by the border.
			gutter = Math.max(6, n * 1.25);
			pad = Math.max(3, n * 0.5);
			innerW = barW - gutter * 2;
			tf = new TextField();
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.embedFonts = false;
			size = Math.max(7, int(Math.round(NAME_FONT_MAX * n)));
			fmt = new TextFormat("Franklin Gothic Demi", size, 0xFFFFFF, true);
			fmt.letterSpacing = -Math.max(1, int(Math.round(n * 0.25)));
			wrap = false;
			if (words.length >= 2 && firstLen >= 4)
			{
				fmt.align = "left";
				tf.defaultTextFormat = fmt;
				tf.multiline = false;
				tf.wordWrap = false;
				tf.autoSize = "left";
				tf.text = text;
				wrap = (tf.textWidth > innerW - pad) || (letters >= NAME_WRAP_LETTERS);
			};
			if (wrap)
			{
				var maxSize:int = Math.max(7, int(Math.round(NAME_FONT_MAX * n)));
				var bestSize:int = 6;
				text = String(words[0]) + "\n" + words.slice(1).join(" ");
				tf.multiline = true;
				tf.wordWrap = false;
				// Fixed width + center align — each line centers in the bar.
				tf.autoSize = "none";
				tf.width = innerW;
				tf.height = barH;
				fmt.align = "center";
				tf.text = text;
				// Grow to the largest size that fits width+height (fills the bar).
				size = 6;
				while (size <= maxSize)
				{
					fmt.size = size;
					fmt.leading = -int(Math.round(size * 0.32));
					tf.defaultTextFormat = fmt;
					tf.setTextFormat(fmt);
					tf.text = text;
					maxLineW = 0;
					glyphH = 0;
					for (line = 0; line < tf.numLines; line++)
					{
						lm = tf.getLineMetrics(line);
						if (lm.width > maxLineW)
						{
							maxLineW = lm.width;
						};
						glyphH += lm.ascent + lm.descent;
						if (line < tf.numLines - 1)
						{
							glyphH += lm.leading;
						};
					};
					if (maxLineW <= innerW - pad && glyphH <= barH - pad)
					{
						bestSize = size;
						size++;
					}
					else
					{
						break;
					};
				};
				size = bestSize;
				fmt.size = size;
				fmt.leading = -int(Math.round(size * 0.32));
				tf.defaultTextFormat = fmt;
				tf.setTextFormat(fmt);
				tf.text = text;
				glyphH = 0;
				for (line = 0; line < tf.numLines; line++)
				{
					lm = tf.getLineMetrics(line);
					glyphH += lm.ascent + lm.descent;
					if (line < tf.numLines - 1)
					{
						glyphH += lm.leading;
					};
				};
				ox = barX + gutter;
				oy = barY + (barH - glyphH) * 0.5;
			}
			else
			{
				tf.multiline = false;
				tf.wordWrap = false;
				tf.autoSize = "left";
				fmt.align = "left";
				fmt.leading = 0;
				tf.defaultTextFormat = fmt;
				tf.text = text;
				while (size >= 6 && tf.textWidth > innerW - pad)
				{
					size--;
					fmt.size = size;
					tf.setTextFormat(fmt);
				};
				maxLineW = tf.textWidth;
				lm = tf.getLineMetrics(0);
				glyphH = lm.ascent + lm.descent;
				ox = barX + (barW - maxLineW) * 0.5;
				oy = barY + (barH - glyphH) * 0.5;
			};
			m = new Matrix();
			m.translate(ox, oy);
			chip.draw(tf, m, null, null, new Rectangle(barX, barY, barW, barH), true);
		}

		/** True when PA is tall/narrow (Sakura) — needs extra zoom. */
		public static function isThinPa(bd:BitmapData):Boolean
		{
			if (!bd || bd.width < 1)
			{
				return false;
			};
			return (bd.height / bd.width) >= THIN_PA_ASPECT;
		}

		public static function thinPaZoom():Number
		{
			return THIN_PA_ZOOM;
		}

		private static function readLabel(packId:String):String
		{
			var folder:File;
			var file:File;
			var stream:FileStream;
			var text:String;
			var meta:File;
			var parsed:Object;
			var name:String;
			folder = packFolder(packId);
			if (!folder)
			{
				return packId;
			};
			try
			{
				meta = ExpansionCssSidecars.writableFile(folder.resolvePath("info.json"));
				if (meta && meta.exists)
				{
					stream = new FileStream();
					stream.open(meta, FileMode.READ);
					text = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					parsed = JSON.parse(text);
					if (parsed)
					{
						if (parsed.name)
						{
							name = cleanDisplayName(String(parsed.name));
							if (name && !isPlaceholderDisplayName(name, packId))
							{
								return name;
							};
						};
						if (parsed.displayName)
						{
							name = cleanDisplayName(String(parsed.displayName));
							if (name && !isPlaceholderDisplayName(name, packId))
							{
								return name;
							};
						};
					};
				};
			}
			catch (infoErr:*)
			{
			};
			try
			{
				file = ExpansionCssSidecars.writableFile(folder.resolvePath("assets/" + NAME_FILE));
				if (file && file.exists)
				{
					stream = new FileStream();
					stream.open(file, FileMode.READ);
					text = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					name = cleanDisplayName(text);
					if (name && !isPlaceholderDisplayName(name, packId))
					{
						return name;
					};
				};
			}
			catch (nameErr:*)
			{
			};
			try
			{
				meta = ExpansionCssSidecars.writableFile(folder.resolvePath("css_meta.json"));
				if (meta && meta.exists)
				{
					stream = new FileStream();
					stream.open(meta, FileMode.READ);
					text = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					parsed = JSON.parse(text);
					if (parsed && parsed.displayName)
					{
						name = cleanDisplayName(String(parsed.displayName));
						if (name && !isPlaceholderDisplayName(name, packId))
						{
							return name;
						};
					};
				};
			}
			catch (metaErr:*)
			{
			};
			return "";
		}

		/**
		 * Write select_src + select from SWF; charselect only if missing on disk.
		 */
		private static function writeSelectOutputs(
			id:String, folder:File, assets:File,
			pa:BitmapData, paFull:BitmapData, chip:BitmapData,
			label:String, paSrc:String):Boolean
		{
			var csFile:File;
			var kept:Boolean;
			var ok:Boolean;
			if (!assets || !pa || !chip)
			{
				return false;
			};
			csFile = ExpansionCssSidecars.writableFile(assets.resolvePath(CHARSELECT_NAME));
			kept = Boolean(csFile && csFile.exists);
			ok = writePng(ExpansionCssSidecars.writableFile(assets.resolvePath(SELECT_SRC_NAME)), pa)
				&& writeCharselectPng(csFile, paFull ? paFull : pa)
				&& writePng(ExpansionCssSidecars.writableFile(assets.resolvePath(SELECT_NAME)), chip);
			if (!ok)
			{
				return false;
			};
			writeInfoStamp(folder, id, label, paFull ? paFull.width : pa.width, paFull ? paFull.height : pa.height);
			if (!ExpansionSoftExtract.active)
			{
				ExpansionFolderUi.putBd(id, "select", chip.clone());
				ExpansionFolderUi.putBd(id, "event", chip.clone());
				ExpansionFolderUi.putBd(id, "select_src", pa.clone());
				if (kept)
				{
					// Do not cache SWF as charselect — reload authored file for CSS / win stamp.
					ExpansionFolderUi.clearBd(id, "charselect");
					ExpansionFolderUi.warmCssSlots(id);
				}
				else
				{
					ExpansionFolderUi.putBd(id, "charselect", (paFull ? paFull : pa).clone());
				};
			};
			ensureLog(
				"id=" + id
				+ " src_pa=" + pa.width + "x" + pa.height
				+ " charselect=" + (kept ? "keep" : (paFull ? paFull.width + "x" + paFull.height : "fallback"))
				+ " chip=" + chip.width + "x" + chip.height
				+ " src=" + paSrc
				+ " files=select+select_src" + (kept ? "+charselect-keep" : "+charselect")
				+ " label=\"" + label + "\""
				+ (ExpansionSoftExtract.active ? " cache=skip" : ""));
			return true;
		}

		public static function ensureFromResource(res:Resource):Boolean
		{
			var id:String;
			var folder:File;
			var assets:File;
			var stamp:File;
			var domain:ApplicationDomain;
			var head:DisplayObject;
			var paSrc:String;
			var pa:BitmapData;
			var chip:BitmapData;
			var wrote:Boolean;
			var label:String;
			if (!res)
			{
				return false;
			};
			try
			{
				id = String(res.ID);
			}
			catch (idErr:*)
			{
				return false;
			};
			if (!id)
			{
				return false;
			};
			folder = packFolder(id);
			if (!folder)
			{
				ensureLog("skip id=" + id + " reason=no-folder");
				return false;
			};
			assets = ExpansionCssSidecars.writableFile(folder.resolvePath("assets"));
			stamp = ExpansionCssSidecars.writableFile(folder.resolvePath("assets/" + STAMP_NAME));
			if (hasStamp(id))
			{
				return false;
			};
			if (!s_donor)
			{
				preloadDonor();
			};
			try
			{
				if (!res.Loaded || !res.MC || !res.MC.loaderInfo || !res.MC.loaderInfo.applicationDomain)
				{
					ensureLog("skip id=" + id + " reason=no-domain");
					return false;
				};
				domain = res.MC.loaderInfo.applicationDomain;
			}
			catch (domErr:*)
			{
				ensureLog("skip id=" + id + " reason=domain-err");
				return false;
			};
			ExpansionCostumeResources.ensureLoadedForPack(id);
			paSrc = null;
			pa = null;
			head = null;
			var triedEmpty:Object = {};
			var tryN:int = 0;
			while (tryN < 8 && !pa)
			{
				head = resolvePortraitClip(domain, id, res, triedEmpty);
				if (!head)
				{
					break;
				};
				try { paSrc = head.name; } catch (nErr:*) { paSrc = "?"; };
				// Natural PA — same pixels HUD loads as select_src before live costume paint.
				pa = drawDisplayChip(head);
				if (!pa)
				{
					triedEmpty[paSrc] = true;
					ensureLog("empty-pa try src=" + paSrc);
					tryN++;
					continue;
				};
			};
			if (!pa)
			{
				ensureLog("skip id=" + id + " reason=empty-pa src=" + (paSrc ? paSrc : "-"));
				return false;
			};
			writeAdjustColorCostumes(folder, id, res);
			var chrome:BitmapData = s_donor;
			var ownChrome:Boolean = false;
			var paFull:BitmapData = null;
			var paChip:BitmapData = null;
			var keepCs:Boolean = false;
			if (!chrome)
			{
				chrome = makeFallbackChrome();
				ownChrome = true;
				GameLog.write("[real_expansions] select_from_head donor=fallback id=" + id);
			};
			try
			{
				keepCs = Boolean(
					ExpansionCssSidecars.writableFile(assets.resolvePath(CHARSELECT_NAME)).exists);
			}
			catch (csErr:*)
			{
				keepCs = false;
			};
			// Charselect: normal SWF unmask only when the file is missing.
			if (!keepCs)
			{
				try
				{
					var headUnmask:DisplayObject = resolvePortraitClip(domain, id, res, null);
					if (headUnmask)
					{
						paFull = drawDisplayCharselect(headUnmask);
					};
					if (!paFull)
					{
						paFull = drawDisplayCharselect(head);
					};
				}
				catch (unmaskErr:*)
				{
					ensureLog("charselect fail id=" + id + " err=" + unmaskErr + " using=chip-pa");
					paFull = null;
				};
			};
			if (paFull && pa)
			{
				warmFsBust(id, pa, paFull);
			};
			label = resolveDisplayName(id, res);
			var sourceCharId:String = null;
			try
			{
				var sciFile:File = folder.resolvePath("info.json");
				if (sciFile && sciFile.exists)
				{
					var sciStream:FileStream = new FileStream();
					sciStream.open(sciFile, FileMode.READ);
					var sciText:String = sciStream.readUTFBytes(sciStream.bytesAvailable);
					sciStream.close();
					var srcInfoObj:Object = JSON.parse(sciText);
					if (srcInfoObj)
					{
						if (srcInfoObj["sourceCharacter"])
						{
							sourceCharId = String(srcInfoObj["sourceCharacter"]);
						}
						else if (srcInfoObj["alts"])
						{
							sourceCharId = String(srcInfoObj["alts"]);
						};
					};
				};
			}
			catch (sciErr:*) { sourceCharId = null; };
			// select.png never uses charselect — base-recolor masked select_src only.
			paChip = ExpansionSelectBake.paintChipExactMap(pa, id, label, sourceCharId);
			if (paChip && paChip != pa)
			{
				try
				{
					if (!assets.exists)
					{
						assets.createDirectory();
					};
					writePng(
						ExpansionCssSidecars.writableFile(assets.resolvePath("select_chip_src.png")),
						paChip);
				}
				catch (scsErr:*)
				{
					ensureLog("select_chip_src write fail id=" + id + " err=" + scsErr);
				};
			};
			chip = compositeChip(chrome, paChip ? paChip : pa);
			if (paChip && paChip != pa)
			{
				try { paChip.dispose(); } catch (pcErr:*) {}
			};
			paChip = null;
			if (ownChrome)
			{
				try { chrome.dispose(); } catch (cErr:*) {}
			};
			if (!chip)
			{
				pa.dispose();
				if (paFull)
				{
					try { paFull.dispose(); } catch (pf0:*) {}
				};
				ensureLog("skip id=" + id + " reason=composite-fail");
				return false;
			};
			try
			{
				paintNameplate(chip, label);
			}
			catch (paintErr:*)
			{
				GameLog.write(
					"[real_expansions] select_from_head paint fail id=" + id + " " + paintErr);
			};
			wrote = false;
			try
			{
				if (!assets.exists)
				{
					assets.createDirectory();
				};
				// select_src + select from SWF; charselect kept when already on disk.
				wrote = writeSelectOutputs(id, folder, assets, pa, paFull, chip, label, paSrc);
			}
			catch (writeErr:*)
			{
				ensureLog("write fail id=" + id + " err=" + writeErr);
				wrote = false;
			};
			try { pa.dispose(); } catch (e1:*) {}
			try { if (paFull) paFull.dispose(); } catch (e1b:*) {}
			try { chip.dispose(); } catch (e2:*) {}
			return wrote;
		}

		public static function logBake(msg:String):void
		{
			ensureLog(msg);
		}

		private static function ensureLog(msg:String):void
		{
			var line:String;
			var MH:Class;
			line = "[real_expansions] select_from_head " + msg;
			try
			{
				MH = EngineRefs.ssf2("modhost.ModHost") as Class;
				if (MH && MH["appendGameLog"])
				{
					MH["appendGameLog"](line);
					return;
				};
			}
			catch (hostErr:*)
			{
			};
			try
			{
				GameLog.write(line);
			}
			catch (logErr:*)
			{
				trace(line);
			};
		}

		/**
		 * Prefer cData.thumbnail from Main (beta) / MainTimeline (0.9b), then stock fallbacks.
		 * skipNames: linkages that already drew empty (e.g. buu_head).
		 */
		private static function resolvePortraitClip(
			domain:ApplicationDomain, id:String, res:Resource, skipNames:Object = null):DisplayObject
		{
			var names:Array;
			var i:int;
			var n:String;
			var cls:Class;
			var obj:DisplayObject;
			var thumb:String;
			var via:String;
			if (!domain || !id)
			{
				return null;
			};
			thumb = readThumbnailLinkage(res, id);
			names = [];
			if (thumb)
			{
				names.push(thumb);
			};
			names.push(
				id + "_head",
				id + "_cssp",
				id + "_charselect",
				id + "_damageIcon",
				id + "_seriesIcon"
			);
			for (i = 0; i < names.length; i++)
			{
				n = String(names[i]);
				if (!n)
				{
					continue;
				};
				// Skip dupes when thumbnail already equals a fallback.
				if (i > 0 && thumb && n == thumb)
				{
					continue;
				};
				if (skipNames && skipNames[n])
				{
					continue;
				};
				try
				{
					if (!domain.hasDefinition(n))
					{
						continue;
					};
					cls = domain.getDefinition(n) as Class;
					obj = new cls() as DisplayObject;
					if (obj)
					{
						try { obj.name = n; } catch (nameErr:*) {}
						via = (thumb && n == thumb) ? "thumbnail" : "fallback";
						ensureLog("pa_src id=" + id + " linkage=" + n + " via=" + via);
						return obj;
					};
				}
				catch (err:*)
				{
				};
			};
			return null;
		}

		/**
		 * Beta Main.as: register("characters",…) → getProp("characters")[0].cData.thumbnail.
		 * 0.9b MainTimeline: getChar1().cData.thumbnail (no characters prop).
		 */
		private static function readThumbnailLinkage(res:Resource, id:String):String
		{
			var thumb:String;
			var domain:ApplicationDomain;
			var chars:*;
			var cData:Object;
			if (!res)
			{
				return null;
			};
			// Beta: Resource forwards to Main.getProp("characters").
			chars = safeGetProp(res, "characters");
			try
			{
				cData = (chars is Array && chars.length > 0 && chars[0]) ? chars[0].cData : null;
				ensureLog(
					"thumbprobe id=" + id
					+ " chars=" + (chars is Array ? chars.length : -1)
					+ " keys=" + (cData ? cDataKeys(cData) : "-")
					+ " thumb=" + (cData && cData.thumbnail ? String(cData.thumbnail) : "-"));
			}
			catch (probeErr:*)
			{
			};
			thumb = thumbnailFromChars(chars, id);
			if (thumb)
			{
				ensureLog("thumbnail id=" + id + " via=getProp raw=" + thumb);
				return thumb;
			};
			// Same register map on the loaded Main root (SSF2Asset.getProp).
			thumb = thumbnailFromMcGetProp(res, id);
			if (thumb)
			{
				return thumb;
			};
			// 0.9b MainTimeline: characters come from getChar1(), not getProp.
			thumb = thumbnailFromV09bGetChar(res, id);
			if (thumb)
			{
				return thumb;
			};
			try
			{
				if (res.MC && res.MC.loaderInfo)
				{
					domain = res.MC.loaderInfo.applicationDomain;
					thumb = thumbnailFromDocument(domain, id);
					if (thumb)
					{
						return thumb;
					};
				};
			}
			catch (docErr:*)
			{
			};
			return null;
		}

		/** Loaded Main root: getProp("characters") — not a .characters field. */
		private static function thumbnailFromMcGetProp(res:Resource, id:String):String
		{
			var mc:*;
			var readFn:Function;
			var chars:*;
			var thumb:String;
			if (!res)
			{
				return null;
			};
			try
			{
				mc = res.MC;
				if (!mc || !("getProp" in mc))
				{
					return null;
				};
				readFn = mc["getProp"] as Function;
				if (readFn == null)
				{
					return null;
				};
				chars = readFn("characters");
				thumb = thumbnailFromChars(chars, id);
				if (thumb)
				{
					ensureLog("thumbnail id=" + id + " via=main-getProp raw=" + thumb);
					return thumb;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		/** Same path as V09bLoad.characters — MainTimeline.getChar1().cData.thumbnail. */
		private static function thumbnailFromV09bGetChar(res:Resource, id:String):String
		{
			var mc:*;
			var readFn:Function;
			var row:Object;
			var thumb:String;
			if (!res)
			{
				return null;
			};
			try
			{
				mc = res.MC;
				if (!mc || !("getChar1" in mc))
				{
					return null;
				};
				readFn = mc["getChar1"] as Function;
				if (readFn == null)
				{
					return null;
				};
				row = readFn(null) as Object;
				thumb = thumbnailFromChars(row ? [row] : null, id);
				if (thumb)
				{
					ensureLog("thumbnail id=" + id + " via=getChar1 raw=" + thumb);
					return thumb;
				};
			}
			catch (err:*)
			{
				ensureLog("thumbnail id=" + id + " getChar1 err=" + err);
			};
			return null;
		}

		private static function safeGetProp(res:Resource, name:String):*
		{
			try
			{
				return res.getProp(name);
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function cDataKeys(cData:Object):String
		{
			var k:String;
			var out:Array;
			out = [];
			if (!cData)
			{
				return "-";
			};
			for (k in cData)
			{
				out.push(k);
			};
			return out.join(",");
		}

		private static function thumbnailFromChars(chars:*, id:String):String
		{
			var cData:Object;
			var thumb:String;
			try
			{
				if (!(chars is Array) || chars.length < 1 || !chars[0])
				{
					return null;
				};
				cData = chars[0].cData;
				if (!cData && chars[0].thumbnail)
				{
					thumb = String(chars[0].thumbnail);
				}
				else if (cData && cData.thumbnail)
				{
					thumb = String(cData.thumbnail);
				};
				if (thumb && thumb != id && thumb != "smash_symbol"
					&& thumb.indexOf("_stock") < 0)
				{
					return thumb;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		/**
		 * Fresh Main (beta) / MainTimeline: SSF2Asset.register → getProp("characters").
		 * .characters is never set; only the register map holds the array.
		 */
		private static function thumbnailFromDocument(
			domain:ApplicationDomain, id:String):String
		{
			var names:Array;
			var i:int;
			var n:String;
			var cls:Class;
			var doc:*;
			var chars:*;
			var readFn:Function;
			var thumb:String;
			if (!domain || !id)
			{
				return null;
			};
			names = [
				"Main",
				id + "_fla.Main",
				id + "_fla.MainTimeline",
				"MainTimeline"
			];
			for (i = 0; i < names.length; i++)
			{
				n = String(names[i]);
				try
				{
					if (!domain.hasDefinition(n))
					{
						continue;
					};
					cls = domain.getDefinition(n) as Class;
					doc = new cls();
					chars = null;
					if (doc && ("getProp" in doc))
					{
						readFn = doc["getProp"] as Function;
						if (readFn != null)
						{
							chars = readFn("characters");
						};
					};
					if (!chars && doc)
					{
						chars = doc.characters;
					};
					thumb = thumbnailFromChars(chars, id);
					if (thumb)
					{
						ensureLog("thumbnail id=" + id + " via=main doc=" + n + " raw=" + thumb);
						return thumb;
					};
				}
				catch (err:*)
				{
				};
			};
			return null;
		}


		/** True when this pack still has no usable costume list in memory or on disk (ignore costumes.hue.skip). */
		public static function needsHueCostumes(packId:String):Boolean
		{
			var fromMem:*;
			var folder:File;
			var file:File;
			if (!packId)
			{
				return false;
			};
			try
			{
				fromMem = ResourceManager.m_expansionCostumeData[packId];
				if (fromMem is Array && (fromMem as Array).length > 0)
				{
					return false;
				};
			}
			catch (memErr:*)
			{
			};
			// Manager Soft extract / FMC may write costumes.json without loading memory yet.
			try
			{
				folder = packFolder(packId);
				if (folder)
				{
					file = folder.resolvePath("costumes.json");
					if (file && file.exists && file.size > 32)
					{
						return false;
					};
					file = folder.resolvePath("costumes.as");
					if (file && file.exists)
					{
						return false;
					};
				};
			}
			catch (diskErr:*)
			{
			};
			return true;
		}

		/**
		 * Upgrade Stats / info.json name from SWF (e.g. Gohan vs gohan) for a loaded pack.
		 * Call on every CSS hydrate load — stamped packs skip ensureFromResource.
		 */
		public static function ensureDisplayName(res:Resource):void
		{
			var id:String;
			if (!res)
			{
				return;
			};
			try
			{
				id = String(res.ID);
			}
			catch (idErr:*)
			{
				return;
			};
			if (!id)
			{
				return;
			};
			try
			{
				resolveDisplayName(id, res);
			}
			catch (dnErr:*)
			{
			};
		}

		/**
		 * Any expansion (beta or 0.9b) missing a usable costume list: write AdjustColor costumes.json.
		 * Empty paletteSwap / paletteSwapPA so Ext code that reads replacements[i] does not #1009.
		 * Never replace an on-disk palette costumes.json (Sandbox workshop port) — even when the
		 * in-memory key is a different alias (diobrando vs Dio_Brando).
		 */
		public static function ensureHueCostumesBackfill(res:Resource):void
		{
			var id:String;
			var folder:File;
			var file:File;
			var asFile:File;
			var infoId:String;
			if (!res)
			{
				return;
			};
			try
			{
				id = String(res.ID);
			}
			catch (idErr:*)
			{
				return;
			};
			if (!id)
			{
				return;
			};
			folder = packFolder(id);
			if (!folder)
			{
				return;
			};
			ensureDisplayName(res);
			file = folder.resolvePath("costumes.json");
			asFile = folder.resolvePath("costumes.as");
			// Workshop palette file already on disk — do not clobber with hue swaps.
			// size>2048: Flash JSON.parse can miss huge color arrays; still treat as palette.
			if (file && file.exists && (costumesFileHasPalettes(file) || file.size > 2048))
			{
				try
				{
					ExpansionCostumeResources.loadExpansionCostumesJson(id, file);
				}
				catch (loadPal:*)
				{
				};
				infoId = packInfoId(folder);
				if (infoId && infoId != id)
				{
					try
					{
						ExpansionCostumeResources.loadExpansionCostumesJson(infoId, file);
					}
					catch (loadAlias:*)
					{
					};
				};
				ensureLog("costumes id=" + id + " keep=palette size=" + file.size);
				return;
			};
			if (file && file.exists)
			{
				try
				{
					ExpansionCostumeResources.loadExpansionCostumesJson(id, file);
				}
				catch (loadTry:*)
				{
				};
			}
			else if (asFile && asFile.exists)
			{
				try
				{
					ExpansionCostumeResources.loadExpansionCostumesJson(id, asFile);
				}
				catch (loadAs:*)
				{
				};
			};
			if (!needsHueCostumes(id))
			{
				return;
			};
			writeAdjustColorCostumes(folder, id, res);
		}

		/** True when costumes.json already has real paletteSwap colors (not hue backfill). */
		private static function costumesFileHasPalettes(file:File):Boolean
		{
			var stream:FileStream;
			var text:String;
			var raw:*;
			var list:Array;
			var i:int;
			var entry:Object;
			var swap:Object;
			var colors:Array;
			if (!file || !file.exists)
			{
				return false;
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				text = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				raw = JSON.parse(text);
			}
			catch (err:*)
			{
				return false;
			};
			list = null;
			if (raw is Array)
			{
				list = raw as Array;
			}
			else if (raw && raw.costumes is Array)
			{
				list = raw.costumes as Array;
			};
			if (!list || list.length < 1)
			{
				return false;
			};
			i = 0;
			while (i < list.length)
			{
				entry = list[i] as Object;
				i++;
				if (!entry)
				{
					continue;
				};
				swap = entry["paletteSwap"] as Object;
				if (!swap)
				{
					continue;
				};
				colors = swap["colors"] as Array;
				if (colors && colors.length > 0)
				{
					return true;
				};
			};
			return false;
		}

		private static function packInfoId(folder:File):String
		{
			var info:File;
			var stream:FileStream;
			var text:String;
			var raw:*;
			var id:String;
			if (!folder)
			{
				return null;
			};
			try
			{
				info = folder.resolvePath("info.json");
				if (!info || !info.exists)
				{
					return null;
				};
				stream = new FileStream();
				stream.open(info, FileMode.READ);
				text = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				raw = JSON.parse(text);
				if (raw && raw.id)
				{
					id = String(raw.id);
					return id ? id : null;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		/**
		 * Identity base + ~9 alts using hue / saturation / contrast
		 * (fl.motion.AdjustColor via Utils.setColorFilter). Used for beta and 0.9b
		 * when the pack has no costume_data and no costumes.json.
		 */
		private static function writeAdjustColorCostumes(
			folder:File, packId:String, res:Resource):void
		{
			var file:File;
			var slots:Array;
			var presets:Array;
			var i:int;
			var p:Object;
			var slot:Object;
			var stream:FileStream;
			var via:String;
			var existing:File;
			if (!folder || !packId)
			{
				return;
			};
			// Never clobber a workshop palette costumes.json (Flash JSON.parse can
			// fail on huge color arrays → false-negative in costumesFileHasPalettes).
			existing = folder.resolvePath("costumes.json");
			if (existing && existing.exists
				&& (costumesFileHasPalettes(existing) || existing.size > 2048))
			{
				ensureLog("costumes id=" + packId + " keep=palette via=write-guard size=" + existing.size);
				try
				{
					ExpansionCostumeResources.loadExpansionCostumesJson(packId, existing);
				}
				catch (guardLoad:*)
				{
				};
				return;
			};
			file = ExpansionCssSidecars.writableFile(folder.resolvePath("costumes.json"));
			if (!file)
			{
				return;
			};
			via = isV09bResource(res) ? "adjust" : "adjust-beta";
			// For tweaked/voice alts or modified vanilla characters (sourceCharacter / alts),
			// copy the OG character's real costumes into costumes.json so it already has
			// authentic palettes if it ever gets its own CSS slot later.
			var ogId:String = null;
			try
			{
				var ogInfoFile:File = folder.resolvePath("info.json");
				if (ogInfoFile && ogInfoFile.exists)
				{
					var ogStream:FileStream = new FileStream();
					ogStream.open(ogInfoFile, FileMode.READ);
					var ogText:String = ogStream.readUTFBytes(ogStream.bytesAvailable);
					ogStream.close();
					var ogInfo:Object = JSON.parse(ogText);
					if (ogInfo)
					{
						if (ogInfo["sourceCharacter"])
						{
							ogId = String(ogInfo["sourceCharacter"]);
						}
						else if (ogInfo["alts"])
						{
							ogId = String(ogInfo["alts"]);
						};
					};
				};
			}
			catch (ogErr:*) { ogId = null; };
			if (ogId && ogId != packId)
			{
				try
				{
					var RM:* = EngineRefs.ssf2("util.ResourceManager");
					var ogCostumes:Array = (RM && ("getAllCostumes" in RM))
						? RM.getAllCostumes(ogId, null, false) as Array
						: null;
					if (ogCostumes && ogCostumes.length > 0)
					{
						var copied:Array = [];
						for (var oci:int = 0; oci < ogCostumes.length; oci++)
						{
							var oc:Object = ogCostumes[oci];
							if (!oc)
							{
								continue;
							};
							var entry:Object = {};
							var copyKeys:Array = ["base", "name", "hue", "saturation", "brightness", "contrast", "team", "paletteSwap", "paletteSwapPA"];
							for (var ki:int = 0; ki < copyKeys.length; ki++)
							{
								var ck:String = String(copyKeys[ki]);
								if (ck in oc && oc[ck] !== undefined)
								{
									entry[ck] = oc[ck];
								};
							};
							copied.push(entry);
						};
						if (copied.length > 0)
						{
							var ogOut:FileStream = new FileStream();
							ogOut.open(file, FileMode.WRITE);
							ogOut.writeUTFBytes(JSON.stringify(copied));
							ogOut.close();
							ensureLog("costumes id=" + packId + " via=og-copy source=" + ogId + " n=" + copied.length);
							try
							{
								ExpansionCostumeResources.loadExpansionCostumesJson(packId, file);
							}
							catch (ogLoadErr:*)
							{
							};
							return;
						};
					};
				}
				catch (ogCopyErr:*)
				{
					ensureLog("costumes id=" + packId + " og-copy fail source=" + ogId + " err=" + ogCopyErr);
				};
			};
			// hue −180…180, saturation/contrast −100…100 (engine AdjustColor).
			// Do NOT set profile/author/info — Palette Maker treats those as custom
			// and drops them from the stock costume strip (isCustomCostume).
			presets = [
				{ hue: 0, saturation: 0, contrast: 0, base: true },
				{ hue: 40, saturation: 15, contrast: 5 },
				{ hue: 75, saturation: 10, contrast: 0 },
				{ hue: 110, saturation: 5, contrast: 5 },
				{ hue: 160, saturation: 10, contrast: 0 },
				{ hue: 200, saturation: 15, contrast: 5 },
				{ hue: 265, saturation: 20, contrast: 0 },
				{ hue: 310, saturation: 15, contrast: 5 },
				{ hue: 0, saturation: -70, contrast: 20 },
				{ hue: 25, saturation: 5, contrast: 30 }
			];
			slots = [];
			for (i = 0; i < presets.length; i++)
			{
				p = presets[i];
				slot = {
					"hue": int(p.hue),
					"saturation": int(p.saturation),
					"brightness": 0,
					"contrast": int(p.contrast),
					// Empty blocks so CSS / Palette Maker code that assumes paletteSwap still runs.
					"paletteSwap": { "colors": [], "replacements": [] },
					"paletteSwapPA": { "colors": [], "replacements": [] }
				};
				if (p.base)
				{
					slot["base"] = true;
				};
				slots.push(slot);
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(JSON.stringify(slots));
				stream.close();
				try
				{
					ExpansionCostumeResources.loadExpansionCostumesJson(packId, file);
					ExpansionCostumeResources.appendExpansionCostumes();
				}
				catch (loadErr:*)
				{
					ensureLog("costumes id=" + packId + " merge-err=" + loadErr);
				};
				ensureLog("costumes id=" + packId + " n=" + slots.length + " via=" + via);
			}
			catch (writeErr:*)
			{
				ensureLog("costumes id=" + packId + " err=" + writeErr);
			};
		}

		private static function isV09bResource(res:Resource):Boolean
		{
			var mc:*;
			try
			{
				mc = res ? res.MC : null;
				return Boolean(mc && ("getChar1" in mc));
			}
			catch (err:*)
			{
			};
			return false;
		}

		private static function writeHueSkipMarker(folder:File, packId:String, reason:String):void
		{
			var file:File;
			var stream:FileStream;
			if (!folder)
			{
				return;
			};
			try
			{
				file = ExpansionCssSidecars.writableFile(folder.resolvePath(HUE_SKIP_NAME));
				if (!file)
				{
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(reason ? reason : "skip");
				stream.close();
				ensureLog("costumes id=" + packId + " skip=" + reason);
			}
			catch (err:*)
			{
			};
		}

		/** URL-decode + trim; empty → "". */
		private static function cleanDisplayName(raw:String):String
		{
			var s:String;
			if (!raw)
			{
				return "";
			};
			s = String(raw).replace(/^\s+|\s+$/g, "");
			if (!s)
			{
				return "";
			};
			try
			{
				if (s.indexOf("%") >= 0)
				{
					s = decodeURIComponent(s.replace(/\+/g, " "));
				};
			}
			catch (decErr:*)
			{
				try
				{
					s = unescape(s.replace(/\+/g, " "));
				}
				catch (unErr:*)
				{
				};
			};
			return s.replace(/^\s+|\s+$/g, "");
		}

		/** True when label is empty or just the pack id (folder / linkage). */
		private static function isPlaceholderDisplayName(label:String, packId:String):Boolean
		{
			var a:String;
			var b:String;
			if (!label)
			{
				return true;
			};
			if (!packId)
			{
				return false;
			};
			// Exact match (info.json name copied from id) — placeholder.
			if (label == packId)
			{
				return true;
			};
			// Case-only difference (SWF "Gohan" vs id "gohan") is a real display name.
			if (label.toLowerCase() == packId.toLowerCase())
			{
				return false;
			};
			a = label.toLowerCase().replace(/[^a-z0-9]+/g, "");
			b = packId.toLowerCase().replace(/[^a-z0-9]+/g, "");
			if (a.length == 0 || a != b)
			{
				return a.length == 0;
			};
			// Same letters as id, but hyphen/space means a real display name (Spider-Man).
			if (label.indexOf("-") >= 0 || label.indexOf(" ") >= 0)
			{
				return false;
			};
			return true;
		}

		/** SWF characters[0].cData.displayName (URL-decoded). */
		private static function readSwfDisplayName(packId:String, res:Resource):String
		{
			var resource:Resource;
			var chars:Array;
			var cData:Object;
			var name:String;
			resource = res;
			if (!resource && packId)
			{
				try
				{
					resource = ResourceManager.getResourceByID(packId) as Resource;
				}
				catch (rmErr:*)
				{
					resource = null;
				};
			};
			if (!resource || !resource.getProp)
			{
				return "";
			};
			try
			{
				chars = resource.getProp("characters") as Array;
				if (chars && chars.length > 0 && chars[0] && chars[0].cData)
				{
					cData = chars[0].cData as Object;
					if (cData && cData.displayName != null)
					{
						name = cleanDisplayName(String(cData.displayName));
						if (name && !isPlaceholderDisplayName(name, packId))
						{
							return name;
						};
					};
				};
			}
			catch (err:*)
			{
			};
			return "";
		}

		private static function resolveDisplayName(packId:String, res:Resource):String
		{
			var fromMeta:String;
			var fromSwf:String;
			var stats:*;
			var label:String;
			fromMeta = readLabel(packId);
			if (fromMeta)
			{
				label = fromMeta;
			}
			else
			{
				fromSwf = readSwfDisplayName(packId, res);
				if (fromSwf)
				{
					label = fromSwf;
				}
				else
				{
					try
					{
						stats = Stats.getStats(packId, -1);
						if (stats && stats.DisplayName)
						{
							label = cleanDisplayName(String(stats.DisplayName));
							if (isPlaceholderDisplayName(label, packId))
							{
								label = "";
							};
						};
					}
					catch (statsErr:*)
					{
					};
				};
			};
			if (!label)
			{
				fromSwf = readSwfDisplayName(packId, res);
				label = fromSwf ? fromSwf : packId;
			};
			syncDisplayName(packId, label);
			return label;
		}

		/** Keep info.json name + live Stats.DisplayName on the resolved label. */
		private static function syncDisplayName(packId:String, label:String):void
		{
			var folder:File;
			var stats:*;
			var cur:String;
			var metaName:String;
			if (!packId || !label || isPlaceholderDisplayName(label, packId))
			{
				return;
			};
			try
			{
				stats = Stats.getStats(packId, -1);
				cur = stats && stats.DisplayName ? cleanDisplayName(String(stats.DisplayName)) : "";
				if (isPlaceholderDisplayName(cur, packId) || cur.toLowerCase() != label.toLowerCase())
				{
					Stats.writeStats({"cData": {
						"statsName": packId,
						"displayName": label
					}});
				};
			}
			catch (stErr:*)
			{
			};
			metaName = readLabel(packId);
			if (!metaName)
			{
				folder = packFolder(packId);
				if (folder)
				{
					writeInfoStamp(folder, packId, label, 0, 0);
				};
			};
		}

		private static function writeNameFile(file:File, label:String):void
		{
			var stream:FileStream;
			if (!file || !label)
			{
				return;
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(label);
				stream.close();
			}
			catch (err:*)
			{
			};
		}

		private static function folderInfoId(folder:File):String
		{
			var info:File;
			var stream:FileStream;
			var parsed:Object;
			if (!folder)
			{
				return "";
			};
			try
			{
				info = folder.resolvePath("info.json");
				if (!info || !info.exists)
				{
					return "";
				};
				stream = new FileStream();
				stream.open(info, FileMode.READ);
				parsed = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
				stream.close();
				return parsed && parsed.id ? String(parsed.id) : "";
			}
			catch (err:*)
			{
			};
			return "";
		}

		private static var s_packFolderCache:Object = {};
		private static var s_packFolderIndexBuilt:Boolean = false;

		private static function packFolder(packId:String):File
		{
			var mapped:String;
			var cached:*;
			var direct:File;
			var root:File;
			var kids:Array;
			var i:int;
			var kid:File;
			var sanitized:String;
			var infoId:String;
			if (!packId)
			{
				return null;
			};
			try
			{
				mapped = RealExpansionsMod.packFolderPath(packId);
				if (mapped)
				{
					return new File(mapped);
				};
			}
			catch (mapErr:*)
			{
			};
			cached = s_packFolderCache[packId];
			if (cached === false)
			{
				return null;
			};
			if (cached is File)
			{
				return cached as File;
			};
			try
			{
				direct = File.applicationDirectory.resolvePath("expansions/character/" + packId);
				if (direct && direct.exists)
				{
					s_packFolderCache[packId] = direct;
					return direct;
				};
				if (!s_packFolderIndexBuilt)
				{
					s_packFolderIndexBuilt = true;
					root = File.applicationDirectory.resolvePath("expansions/character");
					if (root && root.exists)
					{
						kids = root.getDirectoryListing();
						for (i = 0; i < kids.length; i++)
						{
							kid = kids[i] as File;
							if (!kid || !kid.isDirectory || kid.name.charAt(0) == "_")
							{
								continue;
							};
							sanitized = kid.name.replace(/[^a-zA-Z0-9_]/g, "_");
							if (sanitized && !(s_packFolderCache[sanitized] is File))
							{
								s_packFolderCache[sanitized] = kid;
							};
							infoId = folderInfoId(kid);
							if (infoId && !(s_packFolderCache[infoId] is File))
							{
								s_packFolderCache[infoId] = kid;
							};
						};
					};
					cached = s_packFolderCache[packId];
					if (cached is File)
					{
						return cached as File;
					};
				};
				s_packFolderCache[packId] = false;
				return null;
			}
			catch (err:*)
			{
			};
			s_packFolderCache[packId] = false;
			return null;
		}

		/**
		 * select_src: keep the timeline export mask (hex crop on disk).
		 */
		private static function drawDisplayChip(obj:DisplayObject):BitmapData
		{
			return drawDisplayChipCore(obj, false);
		}

		/**
		 * select.png PA: same raster path with .mask cleared so plate corners
		 * fill — same getBounds crop, no hex cutout.
		 */
		private static function drawDisplayChipOpen(obj:DisplayObject):BitmapData
		{
			return drawDisplayChipCore(obj, true);
		}

		private static function drawDisplayChipCore(
			obj:DisplayObject, clearMasks:Boolean):BitmapData
		{
			var mc:MovieClip;
			var frame:int;
			var total:int;
			var bd:BitmapData;
			var via:String;
			if (!obj)
			{
				return null;
			};
			if (clearMasks)
			{
				unlinkMasks(obj);
			};
			via = clearMasks ? "chip-open" : "chip";
			bd = rasterDisplay(obj);
			if (bd)
			{
				ensureLog("pa_draw src=" + obj.name + " via=" + via);
				return bd;
			};
			bd = rasterOnStage(obj);
			if (bd)
			{
				ensureLog("pa_draw src=" + obj.name + " via=" + via + "-stage");
				return bd;
			};
			// clipDepth masks: getBounds has size but BitmapData.draw is blank.
			bd = rasterWithoutClipDepth(obj);
			if (bd)
			{
				ensureLog(
					"pa_draw src=" + obj.name
					+ " via=" + (clearMasks ? "chip-open-noclip" : "chip-noclip"));
				return bd;
			};
			logEmptyDraw(obj);
			mc = obj as MovieClip;
			if (!mc || mc.totalFrames < 2)
			{
				return null;
			};
			total = mc.totalFrames;
			if (total > 24)
			{
				total = 24;
			};
			for (frame = 2; frame <= total; frame++)
			{
				try
				{
					mc.gotoAndStop(frame);
				}
				catch (frameErr:*)
				{
					continue;
				};
				if (clearMasks)
				{
					unlinkMasks(mc);
				};
				bd = rasterDisplay(mc);
				if (!bd)
				{
					bd = rasterOnStage(mc);
				};
				if (bd)
				{
					ensureLog(
						"pa_frame src=" + obj.name + " frame=" + frame
						+ " via=" + via);
					return bd;
				};
			};
			return null;
		}

		/**
		 * Player-box unmask: same as JPEXS — removeChild the mask layer (not
		 * visible=false). Prefer that canvas when portrait-art bounds grow;
		 * canvas size alone can be tall empty black (Luminary/hero).
		 * Flat/park is fallback only (dense masked crop must not win).
		 */
		private static function drawDisplayCharselect(obj:DisplayObject):BitmapData
		{
			var bdMasked:BitmapData;
			var bdTop:BitmapData;
			var bdFlat:BitmapData;
			var bdUnmask:BitmapData;
			var areaM:Number;
			var areaT:Number;
			var areaU:Number;
			var artM:int;
			var artT:int;
			var artU:int;
			var via:String;
			var artOk:Boolean;
			var boxM:Rectangle;
			var boxU:Rectangle;
			if (!obj)
			{
				return null;
			};
			// Fast path: layer-delete is the usual winner — try it before masked/flat rasters.
			bdTop = rasterHideTopmostLayer(obj);
			areaT = opaqueArtArea(bdTop);
			artT = countPortraitArtPixels(bdTop);
			boxU = opaqueBounds(bdTop, 12);
			areaU = boxU ? boxU.width * boxU.height : 0;
			if (bdTop && artT >= 64 && areaU >= 64 * 64)
			{
				bdTop = dropDisconnectedSideIslands(bdTop);
				bdTop = trimTransparent(bdTop);
				ensureLog(
					"pa_draw src=" + obj.name
					+ " via=charselect-fast-layer"
					+ " size=" + bdTop.width + "x" + bdTop.height
					+ " art=" + artT);
				return bdTop;
			};
			bdMasked = rasterDisplay(obj);
			if (!bdMasked)
			{
				bdMasked = rasterOnStage(obj);
			};
			// Empty masked draw = clipDepth. Skip opaqueBounds(null) (#1009) but still
			// fall through to flat when layer did not expand the canvas.
			if (bdMasked)
			{
				boxM = opaqueBounds(bdMasked, 12);
				areaM = boxM ? boxM.width * boxM.height : 0;
				artM = countPortraitArtPixels(bdMasked);
			}
			else
			{
				boxM = null;
				areaM = 0;
				artM = 0;
			};
			bdFlat = rasterWithoutClipDepth(obj);
			bdUnmask = null;
			via = "none";
			// Layer-delete wins when opaque bounds expand (full body, not just face art).
			if (bdTop && areaT > areaM * 1.05 && artT >= 64)
			{
				bdUnmask = bdTop;
				via = "layer";
				if (bdFlat && bdFlat != bdTop)
				{
					try { bdFlat.dispose(); } catch (eFlat:*) {}
				};
			}
			else
			{
				bdUnmask = pickBetterArtCanvas(bdTop, bdFlat);
				if (bdUnmask == bdTop && bdFlat && bdFlat != bdTop)
				{
					try { bdFlat.dispose(); } catch (eFlat2:*) {}
				}
				else if (bdUnmask == bdFlat && bdTop && bdTop != bdFlat)
				{
					try { bdTop.dispose(); } catch (eTop:*) {}
				};
				via = (bdUnmask == bdTop) ? "layer" : ((bdUnmask == bdFlat) ? "flat" : "none");
			};
			boxU = opaqueBounds(bdUnmask, 12);
			areaU = boxU ? boxU.width * boxU.height : 0;
			artU = countPortraitArtPixels(bdUnmask);
			ensureLog(
				"pa_draw src=" + obj.name
				+ " masked=" + (bdMasked ? bdMasked.width + "x" + bdMasked.height : "0")
				+ " opaqueM=" + (boxM ? int(boxM.width) + "x" + int(boxM.height) : "0")
				+ " artM=" + artM
				+ " unmask=" + (bdUnmask ? bdUnmask.width + "x" + bdUnmask.height : "0")
				+ " opaqueU=" + (boxU ? int(boxU.width) + "x" + int(boxU.height) : "0")
				+ " artU=" + artU
				+ " try=" + via);
			artOk = (via == "layer")
				? (artU >= 64)
				: (artU >= Math.max(64, int(artM * 0.85)));
			if (bdUnmask && areaU > areaM * 1.05 && artOk)
			{
				if (bdMasked)
				{
					try { bdMasked.dispose(); } catch (d0:*) {}
				};
				bdUnmask = dropDisconnectedSideIslands(bdUnmask);
				bdUnmask = trimTransparent(bdUnmask);
				ensureLog(
					"pa_draw src=" + obj.name
					+ " via=charselect-unmask-" + via
					+ " size=" + bdUnmask.width + "x" + bdUnmask.height);
				return bdUnmask;
			};
			if (bdUnmask)
			{
				try { bdUnmask.dispose(); } catch (d1:*) {}
			};
			if (bdMasked)
			{
				bdMasked = dropDisconnectedSideIslands(bdMasked);
				bdMasked = trimTransparent(bdMasked);
				ensureLog(
					"pa_draw src=" + obj.name
					+ " via=charselect-masked"
					+ " size=" + bdMasked.width + "x" + bdMasked.height);
			};
			return bdMasked;
		}

		/**
		 * Detect mask layers by which removeChilds expand getBounds (alone or in
		 * combo — conjunctive masks like hero layers 1+3), strip all of them, raster.
		 * Not pack-specific. Nested clips included. visible=false does not beat clipDepth.
		 */
		private static function rasterHideTopmostLayer(obj:DisplayObject):BitmapData
		{
			var root:MovieClip;
			var cands:Array;
			var host:MovieClip;
			var ch:DisplayObject;
			var nest:MovieClip;
			var i:int;
			var j:int;
			var k:int;
			var n:int;
			var bd:BitmapData;
			var best:BitmapData;
			var bestArt:int;
			var bestArea:Number;
			var bestMaskLabel:String;
			var art:int;
			var area:Number;
			var baseBounds:Rectangle;
			var baseArea:Number;
			var maskIdx:Array;
			var subset:Array;
			var removed:Array;
			var rec:Object;
			var tries:int;
			var label:String;
			var hosts:Array;
			root = obj as MovieClip;
			if (!root || root.numChildren < 1)
			{
				return null;
			};
			clearTimelineMasks(root);
			hosts = [root];
			for (i = 0; i < root.numChildren; i++)
			{
				nest = root.getChildAt(i) as MovieClip;
				if (nest && nest.numChildren > 0)
				{
					hosts.push(nest);
				};
			};
			// Timeline layers: prefer root kids (JPEXS layer N ≈ getChildAt(N-1) or N).
			cands = [];
			for (i = 0; i < hosts.length; i++)
			{
				host = hosts[i] as MovieClip;
				if (!host)
				{
					continue;
				};
				for (j = 0; j < host.numChildren; j++)
				{
					ch = host.getChildAt(j);
					if (!ch)
					{
						continue;
					};
					cands.push({
						host: host,
						ch: ch,
						idx: j,
						// 1-based layer id within this host (matches JPEXS layer numbers).
						layer: j + 1,
						nest: (host == root ? "root" : String(host.name))
					});
				};
			};
			try
			{
				baseBounds = root.getBounds(root);
			}
			catch (b0:*)
			{
				baseBounds = null;
			};
			baseArea = (baseBounds && baseBounds.width > 0 && baseBounds.height > 0)
				? baseBounds.width * baseBounds.height
				: 0;
			maskIdx = detectMaskLayerIndices(root, cands, baseArea);
			best = null;
			bestArt = 0;
			bestArea = 0;
			bestMaskLabel = "-";
			tries = 0;
			// Always also score the empty subset (no delete) and every detected combo raster.
			subset = maskIdx;
			removed = [];
			label = formatMaskLayers(cands, subset);
			for (i = 0; i < subset.length; i++)
			{
				rec = cands[int(subset[i])];
				ch = rec.ch as DisplayObject;
				host = rec.host as MovieClip;
				if (!ch || !host || ch.parent != host)
				{
					continue;
				};
				rec.idx = host.getChildIndex(ch);
				try
				{
					host.removeChild(ch);
					removed.push(rec);
				}
				catch (rmErr:*)
				{
				};
			};
			bd = rasterDisplayArt(root);
			if (!bd)
			{
				bd = rasterDisplay(root);
			};
			if (!bd)
			{
				bd = rasterOnStage(root);
			};
			tries++;
			for (i = removed.length - 1; i >= 0; i--)
			{
				rec = removed[i];
				host = rec.host as MovieClip;
				ch = rec.ch as DisplayObject;
				if (!host || !ch)
				{
					continue;
				};
				try
				{
					k = int(rec.idx);
					if (k > host.numChildren)
					{
						k = host.numChildren;
					};
					host.addChildAt(ch, k);
				}
				catch (restErr:*)
				{
					try { host.addChild(ch); } catch (rest2:*) {}
				};
			};
			if (bd)
			{
				art = countPortraitArtPixels(bd);
				// Opaque area — dark body after unmask still counts as growth.
				area = opaqueArtArea(bd);
				if (art >= 64 && area >= bestArea)
				{
					best = bd;
					bestArt = art;
					bestArea = area;
					bestMaskLabel = label;
				}
				else
				{
					try { bd.dispose(); } catch (d0:*) {}
				};
			};
			// Also try every single and every pair (covers any pack; small n).
			n = cands.length;
			if (n > 10)
			{
				n = 10;
			};
			for (i = 0; i < n; i++)
			{
				bd = rasterWithRemovedIndices(root, cands, [i]);
				tries++;
				if (!bd)
				{
					continue;
				};
				art = countPortraitArtPixels(bd);
				area = opaqueArtArea(bd);
				if (art >= 64 && area > bestArea)
				{
					if (best)
					{
						try { best.dispose(); } catch (d1:*) {}
					};
					best = bd;
					bestArt = art;
					bestArea = area;
					bestMaskLabel = formatMaskLayers(cands, [i]);
				}
				else
				{
					try { bd.dispose(); } catch (d2:*) {}
				};
			};
			for (i = 0; i < n; i++)
			{
				for (j = i + 1; j < n; j++)
				{
					bd = rasterWithRemovedIndices(root, cands, [i, j]);
					tries++;
					if (!bd)
					{
						continue;
					};
					art = countPortraitArtPixels(bd);
					area = opaqueArtArea(bd);
					if (art >= 64 && area > bestArea)
					{
						if (best)
						{
							try { best.dispose(); } catch (d3:*) {}
						};
						best = bd;
						bestArt = art;
						bestArea = area;
						bestMaskLabel = formatMaskLayers(cands, [i, j]);
					}
					else
					{
						try { bd.dispose(); } catch (d4:*) {}
					};
				};
			};
			// Triplets when still small (3 masks rare; hero is a pair).
			if (n <= 8)
			{
				for (i = 0; i < n; i++)
				{
					for (j = i + 1; j < n; j++)
					{
						for (k = j + 1; k < n; k++)
						{
							bd = rasterWithRemovedIndices(root, cands, [i, j, k]);
							tries++;
							if (!bd)
							{
								continue;
							};
							art = countPortraitArtPixels(bd);
							area = opaqueArtArea(bd);
							if (art >= 64 && area > bestArea)
							{
								if (best)
								{
									try { best.dispose(); } catch (d5:*) {}
								};
								best = bd;
								bestArt = art;
								bestArea = area;
								bestMaskLabel = formatMaskLayers(cands, [i, j, k]);
							}
							else
							{
								try { bd.dispose(); } catch (d6:*) {}
							};
						};
					};
				};
			};
			if (best)
			{
				best = trimTransparent(best);
			};
			ensureLog(
				"pa_draw layer-delete src=" + root.name
				+ " tries=" + tries
				+ " masks=" + bestMaskLabel
				+ " art=" + bestArt
				+ " opaque=" + int(bestArea)
				+ " size=" + (best ? best.width + "x" + best.height : "0"));
			return best;
		}

		/**
		 * Mask layers = kids whose removal grows getBounds (alone or with another).
		 * Returns candidate indices into cands.
		 */
		private static function detectMaskLayerIndices(root:MovieClip, cands:Array, baseArea:Number):Array
		{
			var out:Array;
			var i:int;
			var j:int;
			var n:int;
			var area:Number;
			var alone:Vector.<Number>;
			var grow:Number;
			out = [];
			if (!root || !cands || cands.length < 1)
			{
				return out;
			};
			n = cands.length;
			if (n > 12)
			{
				n = 12;
			};
			alone = new Vector.<Number>(n, true);
			for (i = 0; i < n; i++)
			{
				area = boundsAreaAfterRemoving(root, cands, [i]);
				alone[i] = area;
				grow = baseArea > 1 ? area / baseArea : 0;
				if (area > baseArea * 1.08)
				{
					out.push(i);
				};
			};
			// Conjunctive masks: pair grows when neither alone did enough.
			for (i = 0; i < n; i++)
			{
				for (j = i + 1; j < n; j++)
				{
					area = boundsAreaAfterRemoving(root, cands, [i, j]);
					if (area > baseArea * 1.08
						&& area > alone[i] * 1.05
						&& area > alone[j] * 1.05)
					{
						if (out.indexOf(i) < 0)
						{
							out.push(i);
						};
						if (out.indexOf(j) < 0)
						{
							out.push(j);
						};
					};
				};
			};
			return out;
		}

		private static function boundsAreaAfterRemoving(root:MovieClip, cands:Array, indices:Array):Number
		{
			var removed:Array;
			var i:int;
			var k:int;
			var rec:Object;
			var host:MovieClip;
			var ch:DisplayObject;
			var b:Rectangle;
			var area:Number;
			removed = [];
			for (i = 0; i < indices.length; i++)
			{
				rec = cands[int(indices[i])];
				if (!rec)
				{
					continue;
				};
				ch = rec.ch as DisplayObject;
				host = rec.host as MovieClip;
				if (!ch || !host || ch.parent != host)
				{
					continue;
				};
				rec.idx = host.getChildIndex(ch);
				try
				{
					host.removeChild(ch);
					removed.push(rec);
				}
				catch (rmErr:*)
				{
				};
			};
			try
			{
				b = root.getBounds(root);
				area = (b && b.width > 0 && b.height > 0) ? b.width * b.height : 0;
			}
			catch (bErr:*)
			{
				area = 0;
			};
			for (i = removed.length - 1; i >= 0; i--)
			{
				rec = removed[i];
				host = rec.host as MovieClip;
				ch = rec.ch as DisplayObject;
				if (!host || !ch)
				{
					continue;
				};
				try
				{
					k = int(rec.idx);
					if (k > host.numChildren)
					{
						k = host.numChildren;
					};
					host.addChildAt(ch, k);
				}
				catch (restErr:*)
				{
					try { host.addChild(ch); } catch (rest2:*) {}
				};
			};
			return area;
		}

		private static function rasterWithRemovedIndices(root:MovieClip, cands:Array, indices:Array):BitmapData
		{
			var removed:Array;
			var i:int;
			var k:int;
			var rec:Object;
			var host:MovieClip;
			var ch:DisplayObject;
			var bd:BitmapData;
			removed = [];
			for (i = 0; i < indices.length; i++)
			{
				rec = cands[int(indices[i])];
				if (!rec)
				{
					continue;
				};
				ch = rec.ch as DisplayObject;
				host = rec.host as MovieClip;
				if (!ch || !host || ch.parent != host)
				{
					continue;
				};
				rec.idx = host.getChildIndex(ch);
				try
				{
					host.removeChild(ch);
					removed.push(rec);
				}
				catch (rmErr:*)
				{
				};
			};
			bd = rasterDisplayArt(root);
			if (!bd)
			{
				bd = rasterDisplay(root);
			};
			if (!bd)
			{
				bd = rasterOnStage(root);
			};
			for (i = removed.length - 1; i >= 0; i--)
			{
				rec = removed[i];
				host = rec.host as MovieClip;
				ch = rec.ch as DisplayObject;
				if (!host || !ch)
				{
					continue;
				};
				try
				{
					k = int(rec.idx);
					if (k > host.numChildren)
					{
						k = host.numChildren;
					};
					host.addChildAt(ch, k);
				}
				catch (restErr:*)
				{
					try { host.addChild(ch); } catch (rest2:*) {}
				};
			};
			return bd;
		}

		private static function formatMaskLayers(cands:Array, indices:Array):String
		{
			var parts:Array;
			var i:int;
			var rec:Object;
			if (!indices || indices.length < 1)
			{
				return "-";
			};
			parts = [];
			for (i = 0; i < indices.length; i++)
			{
				rec = cands[int(indices[i])];
				if (!rec)
				{
					continue;
				};
				parts.push(String(rec.nest) + ":L" + String(rec.layer));
			};
			return parts.length > 0 ? parts.join("+") : "-";
		}

		private static function opaqueArtArea(bd:BitmapData):Number
		{
			var box:Rectangle;
			if (!bd)
			{
				return 0;
			};
			box = opaqueBounds(bd, 12);
			if (!box)
			{
				return 0;
			};
			return box.width * box.height;
		}

		/** Bounding box of non-clear / non-near-black portrait pixels. */
		private static function portraitArtBounds(bd:BitmapData):Rectangle
		{
			var x:int;
			var y:int;
			var minX:int;
			var minY:int;
			var maxX:int;
			var maxY:int;
			var found:Boolean;
			var stepX:int;
			var stepY:int;
			if (!bd || bd.width < 1 || bd.height < 1)
			{
				return null;
			};
			minX = bd.width;
			minY = bd.height;
			maxX = -1;
			maxY = -1;
			found = false;
			stepX = Math.max(1, int(bd.width / 96));
			stepY = Math.max(1, int(bd.height / 96));
			for (y = 0; y < bd.height; y += stepY)
			{
				for (x = 0; x < bd.width; x += stepX)
				{
					if (pixelIsPortraitArt(bd.getPixel32(x, y)))
					{
						found = true;
						if (x < minX)
						{
							minX = x;
						};
						if (y < minY)
						{
							minY = y;
						};
						if (x > maxX)
						{
							maxX = x;
						};
						if (y > maxY)
						{
							maxY = y;
						};
					};
				};
			};
			if (!found)
			{
				return null;
			};
			// Expand one step so sampling does not shave the real edge.
			minX = Math.max(0, minX - stepX);
			minY = Math.max(0, minY - stepY);
			maxX = Math.min(bd.width - 1, maxX + stepX);
			maxY = Math.min(bd.height - 1, maxY + stepY);
			return new Rectangle(minX, minY, maxX - minX + 1, maxY - minY + 1);
		}

		private static function portraitArtArea(bd:BitmapData):Number
		{
			var box:Rectangle = portraitArtBounds(bd);
			if (!box)
			{
				return 0;
			};
			return box.width * box.height;
		}

		/** Crop away clear and near-black padding left by a failed/partial unmask. */
		private static function trimToPortraitArt(bd:BitmapData):BitmapData
		{
			var box:Rectangle;
			var next:BitmapData;
			if (!bd)
			{
				return null;
			};
			box = portraitArtBounds(bd);
			if (!box || box.width < 2 || box.height < 2)
			{
				return bd;
			};
			if (box.x <= 0 && box.y <= 0
				&& box.right >= bd.width - 1 && box.bottom >= bd.height - 1)
			{
				return bd;
			};
			next = new BitmapData(int(box.width), int(box.height), true, 0);
			next.copyPixels(bd, box, new Point(0, 0));
			try { bd.dispose(); } catch (eTrim:*) {}
			return next;
		}

		/** Prefer the canvas with more portrait art; larger area wins ties. */
		private static function pickBetterArtCanvas(a:BitmapData, b:BitmapData):BitmapData
		{
			var artA:int;
			var artB:int;
			var areaA:Number;
			var areaB:Number;
			if (!a)
			{
				return b;
			};
			if (!b)
			{
				return a;
			};
			artA = countPortraitArtPixels(a);
			artB = countPortraitArtPixels(b);
			areaA = a.width * a.height;
			areaB = b.width * b.height;
			if (artB > artA || (artB == artA && areaB > areaA))
			{
				return b;
			};
			return a;
		}

		/** Non-near-black opaque samples — rejects solid black “unmask” canvases. */
		private static function countPortraitArtPixels(bd:BitmapData):int
		{
			var n:int;
			var x:int;
			var y:int;
			var stepX:int;
			var stepY:int;
			if (!bd || bd.width < 1 || bd.height < 1)
			{
				return 0;
			};
			n = 0;
			stepX = Math.max(1, int(bd.width / 48));
			stepY = Math.max(1, int(bd.height / 48));
			for (y = 0; y < bd.height; y += stepY)
			{
				for (x = 0; x < bd.width; x += stepX)
				{
					if (pixelIsPortraitArt(bd.getPixel32(x, y)))
					{
						n++;
					};
				};
			};
			return n;
		}

		/** True when the pixel is visible art (not clear / not near-black PA fill). */
		private static function pixelIsPortraitArt(c:uint):Boolean
		{
			var a:int;
			var r:int;
			var g:int;
			var b:int;
			a = (c >> 24) & 0xFF;
			if (a <= 12)
			{
				return false;
			};
			r = (c >> 16) & 0xFF;
			g = (c >> 8) & 0xFF;
			b = c & 0xFF;
			if (r < 18 && g < 18 && b < 18)
			{
				return false;
			};
			return true;
		}

		/**
		 * Drop thin art column-runs separated by a clear/black gap (Little Mac left
		 * sliver). Keeps the widest art run; no-op when only one run exists.
		 */
		private static function dropDisconnectedSideIslands(bd:BitmapData):BitmapData
		{
			var w:int;
			var h:int;
			var x:int;
			var y:int;
			var c:uint;
			var colHit:Vector.<Boolean>;
			var runs:Array;
			var runStart:int;
			var inRun:Boolean;
			var i:int;
			var bestI:int;
			var bestW:int;
			var rw:int;
			var x0:int;
			var x1:int;
			var next:BitmapData;
			var box:Rectangle;
			if (!bd || bd.width < 8)
			{
				return bd;
			};
			w = bd.width;
			h = bd.height;
			colHit = new Vector.<Boolean>(w, true);
			for (x = 0; x < w; x++)
			{
				colHit[x] = false;
				for (y = 0; y < h; y++)
				{
					c = bd.getPixel32(x, y);
					if (pixelIsPortraitArt(c))
					{
						colHit[x] = true;
						break;
					};
				};
			};
			runs = [];
			inRun = false;
			runStart = 0;
			for (x = 0; x < w; x++)
			{
				if (colHit[x])
				{
					if (!inRun)
					{
						inRun = true;
						runStart = x;
					};
				}
				else if (inRun)
				{
					runs.push({ a: runStart, b: x - 1 });
					inRun = false;
				};
			};
			if (inRun)
			{
				runs.push({ a: runStart, b: w - 1 });
			};
			if (runs.length < 2)
			{
				return bd;
			};
			bestI = 0;
			bestW = 0;
			for (i = 0; i < runs.length; i++)
			{
				rw = int(runs[i].b) - int(runs[i].a) + 1;
				if (rw > bestW)
				{
					bestW = rw;
					bestI = i;
				};
			};
			x0 = int(runs[bestI].a);
			x1 = int(runs[bestI].b);
			if (x0 <= 0 && x1 >= w - 1)
			{
				return bd;
			};
			box = new Rectangle(x0, 0, x1 - x0 + 1, h);
			next = new BitmapData(int(box.width), h, true, 0);
			next.copyPixels(bd, box, new Point(0, 0));
			try { bd.dispose(); } catch (e0:*) {}
			ensureLog(
				"pa_draw islands runs=" + runs.length
				+ " kept=" + next.width + "x" + next.height);
			return trimTransparent(next);
		}

		/**
		 * Break clipDepth by parking leaves, then try: all visible, each Shape hidden,
		 * all full-frame Shapes hidden. Keep the raster with the most portrait art
		 * (and larger area on ties) — never a black/empty canvas.
		 */
		private static function rasterWithoutClipDepth(obj:DisplayObject):BitmapData
		{
			var mc:MovieClip;
			var host:Sprite;
			var parked:Array;
			var i:int;
			var rec:Object;
			var ch:DisplayObject;
			var parent:DisplayObjectContainer;
			var shapeIdx:Array;
			var si:int;
			var idx:int;
			var best:BitmapData;
			var bestArt:int;
			var bestArea:Number;
			var bd:BitmapData;
			var art:int;
			var area:Number;
			var nShapes:int;
			mc = obj as MovieClip;
			if (!mc || mc.numChildren < 1)
			{
				return null;
			};
			host = new Sprite();
			parked = [];
			best = null;
			bestArt = 0;
			bestArea = 0;
			try
			{
				parkLeavesOntoHost(mc, host, parked, 0, 0);
				shapeIdx = [];
				nShapes = 0;
				for (i = 0; i < host.numChildren; i++)
				{
					ch = host.getChildAt(i);
					if (ch && (ch is Shape))
					{
						shapeIdx.push(i);
						nShapes++;
					};
				};
				// All visible (clipDepth already broken by park).
				bd = rasterDisplayArt(host);
				if (bd)
				{
					art = countPortraitArtPixels(bd);
					area = bd.width * bd.height;
					if (art >= 64 && (art > bestArt || (art == bestArt && area > bestArea)))
					{
						if (best)
						{
							try { best.dispose(); } catch (d0:*) {}
						};
						best = bd;
						bestArt = art;
						bestArea = area;
					}
					else
					{
						try { bd.dispose(); } catch (d1:*) {}
					};
				};
				// Hide one Shape at a time (mask vs art).
				for (si = 0; si < shapeIdx.length; si++)
				{
					idx = int(shapeIdx[si]);
					ch = host.getChildAt(idx);
					if (!ch)
					{
						continue;
					};
					ch.visible = false;
					bd = rasterDisplayArt(host);
					ch.visible = true;
					if (!bd)
					{
						continue;
					};
					art = countPortraitArtPixels(bd);
					area = bd.width * bd.height;
					if (art >= 64 && (art > bestArt || (art == bestArt && area > bestArea)))
					{
						if (best)
						{
							try { best.dispose(); } catch (d2:*) {}
						};
						best = bd;
						bestArt = art;
						bestArea = area;
					}
					else
					{
						try { bd.dispose(); } catch (d3:*) {}
					};
				};
				// Hide every full-frame Shape together.
				hideFullFrameShapesOnly(host);
				bd = rasterDisplayArt(host);
				for (si = 0; si < shapeIdx.length; si++)
				{
					ch = host.getChildAt(int(shapeIdx[si]));
					if (ch)
					{
						ch.visible = true;
					};
				};
				if (bd)
				{
					art = countPortraitArtPixels(bd);
					area = bd.width * bd.height;
					if (art >= 64 && (art > bestArt || (art == bestArt && area > bestArea)))
					{
						if (best)
						{
							try { best.dispose(); } catch (d4:*) {}
						};
						best = bd;
						bestArt = art;
						bestArea = area;
					}
					else
					{
						try { bd.dispose(); } catch (d5:*) {}
					};
				};
				ensureLog(
					"pa_draw charselect-flat src=" + mc.name
					+ " leaves=" + host.numChildren
					+ " shapes=" + nShapes
					+ " art=" + bestArt
					+ " size=" + (best ? best.width + "x" + best.height : "0"));
			}
			catch (drawErr:*)
			{
				if (best)
				{
					try { best.dispose(); } catch (d6:*) {}
				};
				best = null;
			};
			for (i = parked.length - 1; i >= 0; i--)
			{
				rec = parked[i];
				ch = rec.ch as DisplayObject;
				parent = rec.parent as DisplayObjectContainer;
				if (!ch || !parent)
				{
					continue;
				};
				try
				{
					ch.x = Number(rec.x);
					ch.y = Number(rec.y);
					ch.visible = Boolean(rec.visible);
					parent.addChild(ch);
				}
				catch (backErr:*)
				{
				};
			};
			return best;
		}

		/** Like rasterDisplay but keeps sparse canvases; caller filters by art pixels. */
		private static function rasterDisplayArt(obj:DisplayObject):BitmapData
		{
			var bounds:Rectangle;
			var bd:BitmapData;
			var m:Matrix;
			var w:int;
			var h:int;
			var s:Number;
			if (!obj)
			{
				return null;
			};
			try
			{
				bounds = obj.getBounds(obj);
				if (bounds.width < 1 || bounds.height < 1)
				{
					return null;
				};
				s = PA_DRAW_SCALE < 1 ? 1 : PA_DRAW_SCALE;
				w = Math.max(1, Math.ceil(bounds.width * s));
				h = Math.max(1, Math.ceil(bounds.height * s));
				if (w > PA_DRAW_MAX || h > PA_DRAW_MAX)
				{
					s *= Math.min(PA_DRAW_MAX / w, PA_DRAW_MAX / h);
					w = Math.max(1, Math.ceil(bounds.width * s));
					h = Math.max(1, Math.ceil(bounds.height * s));
				};
				bd = new BitmapData(w, h, true, 0);
				m = new Matrix();
				m.translate(-bounds.x, -bounds.y);
				m.scale(s, s);
				// Nearest — exact-RGB base map needs unblended fill colors.
				bd.draw(obj, m, null, null, null, false);
				bd = trimTransparent(bd);
				return trimSparseEdges(bd);
			}
			catch (err:*)
			{
			};
			return null;
		}

		/** Move leaf display objects onto host; recurse through nested MovieClips. */
		private static function parkLeavesOntoHost(
			container:DisplayObjectContainer,
			host:Sprite,
			parked:Array,
			ox:Number,
			oy:Number):void
		{
			var list:Array;
			var i:int;
			var ch:DisplayObject;
			var nested:MovieClip;
			list = [];
			for (i = 0; i < container.numChildren; i++)
			{
				list.push(container.getChildAt(i));
			};
			for (i = 0; i < list.length; i++)
			{
				ch = list[i] as DisplayObject;
				if (!ch)
				{
					continue;
				};
				nested = ch as MovieClip;
				if (nested && nested.numChildren > 0)
				{
					parkLeavesOntoHost(nested, host, parked, ox + nested.x, oy + nested.y);
					continue;
				};
				parked.push({
					ch: ch,
					parent: ch.parent,
					x: ch.x,
					y: ch.y,
					visible: ch.visible
				});
				host.addChild(ch);
				ch.x = ox + ch.x;
				ch.y = oy + ch.y;
			};
		}

		/** Only Shape (export mask window). MovieClips are art — do not hide. */
		private static function hideFullFrameShapesOnly(host:Sprite):int
		{
			var pb:Rectangle;
			var cb:Rectangle;
			var i:int;
			var ch:DisplayObject;
			var n:int;
			if (!host || host.numChildren < 1)
			{
				return 0;
			};
			try
			{
				pb = host.getBounds(host);
			}
			catch (bErr:*)
			{
				return 0;
			};
			if (!pb || pb.width < 8 || pb.height < 8)
			{
				return 0;
			};
			n = 0;
			for (i = 0; i < host.numChildren; i++)
			{
				ch = host.getChildAt(i);
				if (!ch || !(ch is Shape) || !ch.visible)
				{
					continue;
				};
				try
				{
					cb = ch.getBounds(host);
				}
				catch (cErr:*)
				{
					continue;
				};
				if (cb && cb.width >= pb.width * 0.85 && cb.height >= pb.height * 0.85)
				{
					ch.visible = false;
					n++;
				};
			};
			return n;
		}

		/**
		 * Drop .mask links and hide only objects that are a mask target (not art layers).
		 */
		private static function clearTimelineMasks(obj:DisplayObject):int
		{
			var n:int = 0;
			var targets:Array = [];
			collectMaskTargets(obj, targets);
			n += unlinkMasks(obj);
			n += hideMaskTargets(targets);
			return n;
		}

		private static function collectMaskTargets(obj:DisplayObject, out:Array):void
		{
			var mc:MovieClip;
			var i:int;
			var ch:DisplayObject;
			var m:DisplayObject;
			mc = obj as MovieClip;
			if (!mc)
			{
				return;
			};
			try
			{
				m = mc.mask as DisplayObject;
				if (m && out.indexOf(m) < 0)
				{
					out.push(m);
				};
			}
			catch (a:*)
			{
			};
			for (i = 0; i < mc.numChildren; i++)
			{
				ch = mc.getChildAt(i);
				if (!ch)
				{
					continue;
				};
				try
				{
					m = ch.mask as DisplayObject;
					if (m && out.indexOf(m) < 0)
					{
						out.push(m);
					};
				}
				catch (b:*)
				{
				};
				collectMaskTargets(ch, out);
			};
		}

		private static function unlinkMasks(obj:DisplayObject):int
		{
			var mc:MovieClip;
			var i:int;
			var ch:DisplayObject;
			var n:int;
			mc = obj as MovieClip;
			if (!mc)
			{
				return 0;
			};
			n = 0;
			try
			{
				if (mc.mask)
				{
					mc.mask = null;
					n++;
				};
			}
			catch (a:*)
			{
			};
			for (i = 0; i < mc.numChildren; i++)
			{
				ch = mc.getChildAt(i);
				if (!ch)
				{
					continue;
				};
				try
				{
					if (ch.mask)
					{
						ch.mask = null;
						n++;
					};
				}
				catch (b:*)
				{
				};
				n += unlinkMasks(ch);
			};
			return n;
		}

		private static function hideMaskTargets(targets:Array):int
		{
			var i:int;
			var d:DisplayObject;
			var n:int;
			n = 0;
			for (i = 0; i < targets.length; i++)
			{
				d = targets[i] as DisplayObject;
				if (!d)
				{
					continue;
				};
				try
				{
					if (d.visible)
					{
						d.visible = false;
						n++;
					};
				}
				catch (err:*)
				{
				};
			};
			return n;
		}


		private static function rasterOnStage(obj:DisplayObject):BitmapData
		{
			var st:Stage;
			var host:Sprite;
			var bd:BitmapData;
			var parentPrev:DisplayObjectContainer;
			var idxPrev:int;
			st = findStage(obj);
			if (!st || !obj)
			{
				return null;
			};
			host = null;
			parentPrev = null;
			idxPrev = -1;
			try
			{
				parentPrev = obj.parent;
				if (parentPrev)
				{
					idxPrev = parentPrev.getChildIndex(obj);
				};
				host = new Sprite();
				host.x = -4000;
				host.y = -4000;
				st.addChild(host);
				host.addChild(obj);
				bd = rasterDisplay(obj);
			}
			catch (err:*)
			{
				bd = null;
			};
			try
			{
				if (host && host.parent)
				{
					host.parent.removeChild(host);
				};
			}
			catch (rmErr:*)
			{
			};
			try
			{
				if (parentPrev && obj.parent != parentPrev)
				{
					if (idxPrev >= 0 && idxPrev <= parentPrev.numChildren)
					{
						parentPrev.addChildAt(obj, idxPrev);
					}
					else
					{
						parentPrev.addChild(obj);
					};
				};
			}
			catch (reparentErr:*)
			{
			};
			return bd;
		}

		private static function findStage(obj:DisplayObject):Stage
		{
			var st:Stage;
			var mainCls:*;
			var inst:*;
			try
			{
				if (obj && obj.stage)
				{
					return obj.stage;
				};
			}
			catch (a:*)
			{
			};
			try
			{
				mainCls = EngineRefs.Main;
				if (mainCls)
				{
					inst = ("instance" in mainCls) ? mainCls["instance"] : null;
					if (inst && inst.stage)
					{
						return inst.stage as Stage;
					};
					if (mainCls.stage)
					{
						return mainCls.stage as Stage;
					};
				};
			}
			catch (b:*)
			{
			};
			return null;
		}

		private static function logEmptyDraw(obj:DisplayObject):void
		{
			var bounds:Rectangle;
			var mc:MovieClip;
			var kids:int;
			try
			{
				bounds = obj.getBounds(obj);
				mc = obj as MovieClip;
				kids = mc ? mc.numChildren : -1;
				ensureLog(
					"pa_draw empty src=" + obj.name
					+ " bounds=" + int(bounds.width) + "x" + int(bounds.height)
					+ " kids=" + kids
					+ " frames=" + (mc ? mc.totalFrames : 0));
			}
			catch (err:*)
			{
			};
		}

		private static function rasterDisplay(obj:DisplayObject):BitmapData
		{
			var bounds:Rectangle;
			var bd:BitmapData;
			var m:Matrix;
			var w:int;
			var h:int;
			var s:Number;
			if (!obj)
			{
				return null;
			};
			try
			{
				bounds = obj.getBounds(obj);
				if (bounds.width < 1 || bounds.height < 1)
				{
					return null;
				};
				s = PA_DRAW_SCALE < 1 ? 1 : PA_DRAW_SCALE;
				w = Math.max(1, Math.ceil(bounds.width * s));
				h = Math.max(1, Math.ceil(bounds.height * s));
				if (w > PA_DRAW_MAX || h > PA_DRAW_MAX)
				{
					s *= Math.min(PA_DRAW_MAX / w, PA_DRAW_MAX / h);
					w = Math.max(1, Math.ceil(bounds.width * s));
					h = Math.max(1, Math.ceil(bounds.height * s));
				};
				bd = new BitmapData(w, h, true, 0);
				m = new Matrix();
				m.translate(-bounds.x, -bounds.y);
				m.scale(s, s);
				bd.draw(obj, m, null, null, null, false);
				if (isMostlyEmpty(bd))
				{
					bd.dispose();
					return null;
				};
				bd = trimTransparent(bd);
				return trimSparseEdges(bd);
			}
			catch (err:*)
			{
			};
			return null;
		}

		/** Crop to opaque pixels so contain-fit fills the blue plate. */
		private static function trimTransparent(bd:BitmapData, alphaThreshold:int = 12):BitmapData
		{
			var box:Rectangle;
			var next:BitmapData;
			if (!bd || bd.width < 2 || bd.height < 2)
			{
				return bd;
			};
			box = opaqueBounds(bd, alphaThreshold);
			if (!box || box.width < 1 || box.height < 1)
			{
				return bd;
			};
			if (box.x <= 0 && box.y <= 0
				&& box.right >= bd.width - 1 && box.bottom >= bd.height - 1)
			{
				return bd;
			};
			next = new BitmapData(int(box.width), int(box.height), true, 0);
			next.copyPixels(bd, box, new Point(0, 0));
			try { bd.dispose(); } catch (e:*) {}
			return next;
		}

		/**
		 * Shrink edges whose strip is mostly empty so thin weapon tips do not own the frame.
		 * Stops when no strip is sparse or remaining opaque mass would drop below SPARSE_KEEP_FRAC.
		 */
		private static function trimSparseEdges(bd:BitmapData, alphaThreshold:int = 12):BitmapData
		{
			var minX:int;
			var minY:int;
			var maxX:int;
			var maxY:int;
			var total:int;
			var kept:int;
			var strip:int;
			var edge:String;
			var dens:Number;
			var bestEdge:String;
			var bestDens:Number;
			var next:BitmapData;
			var guard:int;
			if (!bd || bd.width < 8 || bd.height < 8)
			{
				return bd;
			};
			minX = 0;
			minY = 0;
			maxX = bd.width - 1;
			maxY = bd.height - 1;
			total = countOpaque(bd, minX, minY, maxX, maxY, alphaThreshold);
			if (total < 16)
			{
				return bd;
			};
			guard = 0;
			while (guard < 64)
			{
				guard++;
				strip = Math.max(1, int(Math.min(maxX - minX + 1, maxY - minY + 1) * SPARSE_STRIP_FRAC));
				bestEdge = null;
				bestDens = 1;
				dens = stripDensity(bd, minX, minY, minX + strip - 1, maxY, alphaThreshold);
				if (dens < bestDens)
				{
					bestDens = dens;
					bestEdge = "L";
				};
				dens = stripDensity(bd, maxX - strip + 1, minY, maxX, maxY, alphaThreshold);
				if (dens < bestDens)
				{
					bestDens = dens;
					bestEdge = "R";
				};
				dens = stripDensity(bd, minX, minY, maxX, minY + strip - 1, alphaThreshold);
				if (dens < bestDens)
				{
					bestDens = dens;
					bestEdge = "T";
				};
				dens = stripDensity(bd, minX, maxY - strip + 1, maxX, maxY, alphaThreshold);
				if (dens < bestDens)
				{
					bestDens = dens;
					bestEdge = "B";
				};
				if (!bestEdge || bestDens >= SPARSE_DENSITY)
				{
					break;
				};
				edge = bestEdge;
				if (edge == "L")
				{
					minX += strip;
				}
				else if (edge == "R")
				{
					maxX -= strip;
				}
				else if (edge == "T")
				{
					minY += strip;
				}
				else
				{
					maxY -= strip;
				};
				if (maxX - minX < 8 || maxY - minY < 8)
				{
					break;
				};
				kept = countOpaque(bd, minX, minY, maxX, maxY, alphaThreshold);
				if (kept < total * SPARSE_KEEP_FRAC)
				{
					if (edge == "L")
					{
						minX -= strip;
					}
					else if (edge == "R")
					{
						maxX += strip;
					}
					else if (edge == "T")
					{
						minY -= strip;
					}
					else
					{
						maxY += strip;
					};
					break;
				};
			};
			if (minX <= 0 && minY <= 0 && maxX >= bd.width - 1 && maxY >= bd.height - 1)
			{
				return bd;
			};
			next = new BitmapData(maxX - minX + 1, maxY - minY + 1, true, 0);
			next.copyPixels(
				bd, new Rectangle(minX, minY, maxX - minX + 1, maxY - minY + 1), new Point(0, 0));
			try { bd.dispose(); } catch (e:*) {}
			return next;
		}

		private static function opaqueBounds(bd:BitmapData, alphaThreshold:int):Rectangle
		{
			var minX:int;
			var minY:int;
			var maxX:int;
			var maxY:int;
			var x:int;
			var y:int;
			var a:int;
			minX = bd.width;
			minY = bd.height;
			maxX = -1;
			maxY = -1;
			for (y = 0; y < bd.height; y++)
			{
				for (x = 0; x < bd.width; x++)
				{
					a = (bd.getPixel32(x, y) >> 24) & 0xFF;
					if (a <= alphaThreshold)
					{
						continue;
					};
					if (x < minX)
					{
						minX = x;
					};
					if (y < minY)
					{
						minY = y;
					};
					if (x > maxX)
					{
						maxX = x;
					};
					if (y > maxY)
					{
						maxY = y;
					};
				};
			};
			if (maxX < minX || maxY < minY)
			{
				return null;
			};
			return new Rectangle(minX, minY, maxX - minX + 1, maxY - minY + 1);
		}

		private static function countOpaque(
			bd:BitmapData, x0:int, y0:int, x1:int, y1:int, alphaThreshold:int):int
		{
			var x:int;
			var y:int;
			var n:int;
			n = 0;
			for (y = y0; y <= y1; y++)
			{
				for (x = x0; x <= x1; x++)
				{
					if (((bd.getPixel32(x, y) >> 24) & 0xFF) > alphaThreshold)
					{
						n++;
					};
				};
			};
			return n;
		}

		private static function stripDensity(
			bd:BitmapData, x0:int, y0:int, x1:int, y1:int, alphaThreshold:int):Number
		{
			var area:int;
			area = Math.max(1, (x1 - x0 + 1) * (y1 - y0 + 1));
			return countOpaque(bd, x0, y0, x1, y1, alphaThreshold) / Number(area);
		}

		private static function isMostlyEmpty(bd:BitmapData):Boolean
		{
			var x:int;
			var y:int;
			var c:uint;
			var solid:int;
			if (!bd)
			{
				return true;
			};
			solid = 0;
			for (y = 0; y < bd.height; y += Math.max(1, int(bd.height / 8)))
			{
				for (x = 0; x < bd.width; x += Math.max(1, int(bd.width / 8)))
				{
					c = bd.getPixel32(x, y);
					if (((c >> 24) & 0xFF) > 16)
					{
						solid++;
					};
				};
			};
			return solid < 3;
		}

		/** Matches _ui_tpl_donor/select.png when the PNG is not loaded yet. */
		private static function makeFallbackChrome():BitmapData
		{
			var bd:BitmapData = new BitmapData(44, 44, true, 0xFF101820);
			var box:Rectangle = new Rectangle(PLATE_X, PLATE_Y, PLATE_W, PLATE_H);
			bd.fillRect(box, 0xFFBACFFF);
			bd.fillRect(new Rectangle(PLATE_X + 1, PLATE_Y + 1, PLATE_W - 2, PLATE_H - 2), 0xFF709CFF);
			return bd;
		}

		/** Padded face bust for FS cutin — filled at select_from_head stamp, not on CSS pick. */
		private static var s_bustCache:Object = {};

		/** Grow the matched face rect so the triangle does not look edge-cropped. */
		private static const BUST_PAD_FRAC:Number = 0.4;

		public static const FS_BUST_NAME:String = "fs_bust.png";

		/**
		 * Folder PA face for FS cutin: memory or assets/fs_bust.png only.
		 * Never template-matches here — that hitch froze CSS picks and palette tiles.
		 */
		public static function bustFromFolder(packId:String):BitmapData
		{
			var cached:BitmapData;
			if (!packId)
			{
				return null;
			};
			cached = s_bustCache[packId] as BitmapData;
			if (Boolean(cached))
			{
				return cached.clone();
			};
			cached = ExpansionFolderUi.getBdPublic(packId, "fs_bust");
			if (!cached)
			{
				ExpansionFolderUi.ensureBd(packId, "fs_bust");
				cached = ExpansionFolderUi.getBdPublic(packId, "fs_bust");
			};
			if (Boolean(cached))
			{
				s_bustCache[packId] = cached;
				return cached.clone();
			};
			return null;
		}

		/** Stamp-time only: match once and write assets/fs_bust.png. */
		public static function warmFsBust(packId:String, chipPa:BitmapData, charPa:BitmapData):void
		{
			var bust:BitmapData;
			var disk:BitmapData;
			if (!packId || !chipPa || !charPa || Boolean(s_bustCache[packId]))
			{
				return;
			};
			disk = ExpansionFolderUi.getBdPublic(packId, "fs_bust");
			if (!disk)
			{
				ExpansionFolderUi.ensureBd(packId, "fs_bust");
				disk = ExpansionFolderUi.getBdPublic(packId, "fs_bust");
			};
			if (Boolean(disk))
			{
				s_bustCache[packId] = disk;
				return;
			};
			bust = cropBustFromCharselect(chipPa, charPa, BUST_PAD_FRAC);
			if (!bust)
			{
				// Chip PA is already a head bust (select_src) — use it when match fails.
				try
				{
					bust = chipPa.clone();
				}
				catch (cloneErr:*)
				{
					return;
				};
			};
			rememberFsBust(packId, bust);
		}

		private static function rememberFsBust(packId:String, bust:BitmapData):void
		{
			var folder:File;
			var assets:File;
			var file:File;
			if (!packId || !bust)
			{
				return;
			};
			s_bustCache[packId] = bust;
			ExpansionFolderUi.putBd(packId, "fs_bust", bust);
			try
			{
				folder = packFolder(packId);
				if (!folder)
				{
					return;
				};
				assets = ExpansionCssSidecars.writableFile(folder.resolvePath("assets"));
				if (!assets)
				{
					return;
				};
				if (!assets.exists)
				{
					assets.createDirectory();
				};
				file = ExpansionCssSidecars.writableFile(assets.resolvePath(FS_BUST_NAME));
				if (Boolean(file) && writePng(file, bust))
				{
					GameLog.write("[real_expansions] fs bust via=write id=" + packId);
				};
			}
			catch (writeErr:*)
			{
			};
		}

		/**
		 * Lay select_src (hex chip) on charselect to find the head bust, then
		 * crop that rectangle from charselect (unmasked corners).
		 * padFrac grows the rect before crop so the FS triangle is not edge-clipped.
		 */
		private static function cropBustFromCharselect(
			chipPa:BitmapData, charPa:BitmapData, padFrac:Number = 0):BitmapData
		{
			var dsChip:BitmapData;
			var dsChar:BitmapData;
			var samples:Array;
			var i:int;
			var x:int;
			var y:int;
			var px:uint;
			var bestScore:Number;
			var bestOx:int;
			var bestOy:int;
			var bestTw:int;
			var bestTh:int;
			var bestScale:Number;
			var scales:Array;
			var si:int;
			var scale:Number;
			var tw:int;
			var th:int;
			var step:int;
			var ox:int;
			var oy:int;
			var sum:Number;
			var n:int;
			var t:int;
			var fx:int;
			var fy:int;
			var samp:Object;
			var score:Number;
			var invX:Number;
			var invY:Number;
			var cx:int;
			var cy:int;
			var cw:int;
			var ch:int;
			var crop:BitmapData;
			var trimmed:BitmapData;
			if (!chipPa || !charPa || chipPa.width < 4 || charPa.width < 8)
			{
				return null;
			};
			dsChip = downscaleBd(chipPa, 48);
			dsChar = downscaleBd(charPa, 200);
			if (!dsChip || !dsChar)
			{
				return null;
			};
			samples = [];
			for (y = 0; y < dsChip.height; y += 2)
			{
				for (x = 0; x < dsChip.width; x += 2)
				{
					px = dsChip.getPixel32(x, y);
					if (((px >> 24) & 0xFF) < 40)
					{
						continue;
					};
					samples.push({
						x: x,
						y: y,
						r: (px >> 16) & 0xFF,
						g: (px >> 8) & 0xFF,
						b: px & 0xFF
					});
				};
			};
			if (samples.length < 20)
			{
				try { dsChip.dispose(); } catch (a0:*) {}
				try { dsChar.dispose(); } catch (a1:*) {}
				return null;
			};
			bestScore = 1e18;
			bestOx = 0;
			bestOy = 0;
			bestTw = 0;
			bestTh = 0;
			bestScale = 1;
			scales = [0.4, 0.5, 0.6, 0.7, 0.85, 1.0, 1.15, 1.3, 1.5, 1.8, 2.2];
			for (si = 0; si < scales.length; si++)
			{
				scale = Number(scales[si]);
				tw = int(dsChip.width * scale);
				th = int(dsChip.height * scale);
				if (tw < 10 || th < 10 || tw >= dsChar.width || th >= dsChar.height)
				{
					continue;
				};
				step = tw / 6;
				if (step < 2)
				{
					step = 2;
				};
				for (oy = 0; oy <= dsChar.height - th; oy += step)
				{
					for (ox = 0; ox <= dsChar.width - tw; ox += step)
					{
						sum = 0;
						n = 0;
						for (t = 0; t < samples.length; t++)
						{
							samp = samples[t];
							fx = ox + int(samp.x * scale);
							fy = oy + int(samp.y * scale);
							if (fx >= dsChar.width || fy >= dsChar.height)
							{
								continue;
							};
							px = dsChar.getPixel32(fx, fy);
							if (((px >> 24) & 0xFF) < 12)
							{
								sum += 180;
								n++;
								continue;
							};
							sum += Math.abs(((px >> 16) & 0xFF) - int(samp.r))
								+ Math.abs(((px >> 8) & 0xFF) - int(samp.g))
								+ Math.abs((px & 0xFF) - int(samp.b));
							n++;
						};
						if (n < 20)
						{
							continue;
						};
						score = sum / n;
						if (score < bestScore)
						{
							bestScore = score;
							bestOx = ox;
							bestOy = oy;
							bestTw = tw;
							bestTh = th;
							bestScale = scale;
						};
					};
				};
			};
			// Tiny scale = local texture (Spider webbing). Tiny crop vs chip =
			// wrong local hit upscaled to the plate (Metal Sonic chunky select).
			if (bestTw < 4 || bestScore > 120 || bestScale < 0.5)
			{
				ensureLog(
					"bust via=fail score=" + int(bestScore)
					+ " scale=" + (Math.round(bestScale * 100) / 100)
					+ " oy=" + bestOy
					+ " chip=" + chipPa.width + "x" + chipPa.height
					+ " char=" + charPa.width + "x" + charPa.height);
				try { dsChip.dispose(); } catch (a2b:*) {}
				try { dsChar.dispose(); } catch (a3b:*) {}
				return null;
			};
			invX = Number(charPa.width) / Number(dsChar.width);
			invY = Number(charPa.height) / Number(dsChar.height);
			try { dsChip.dispose(); } catch (a2:*) {}
			try { dsChar.dispose(); } catch (a3:*) {}
			cx = int(bestOx * invX);
			cy = int(bestOy * invY);
			cw = int(bestTw * invX);
			ch = int(bestTh * invY);
			if (cw * ch < chipPa.width * chipPa.height * 0.35)
			{
				ensureLog(
					"bust via=fail score=" + int(bestScore)
					+ " scale=" + (Math.round(bestScale * 100) / 100)
					+ " crop=" + cw + "x" + ch
					+ " chip=" + chipPa.width + "x" + chipPa.height
					+ " char=" + charPa.width + "x" + charPa.height);
				return null;
			};
			if (cw < 2)
			{
				cw = 2;
			};
			if (ch < 2)
			{
				ch = 2;
			};
			if (padFrac > 0)
			{
				var padX:int = int(cw * padFrac);
				var padY:int = int(ch * padFrac);
				cx -= padX;
				cy -= padY;
				cw += padX * 2;
				ch += padY * 2;
				if (cx < 0)
				{
					cw += cx;
					cx = 0;
				};
				if (cy < 0)
				{
					ch += cy;
					cy = 0;
				};
			};
			if (cx + cw > charPa.width)
			{
				cw = charPa.width - cx;
			};
			if (cy + ch > charPa.height)
			{
				ch = charPa.height - cy;
			};
			if (cw < 2 || ch < 2)
			{
				return null;
			};
			crop = new BitmapData(cw, ch, true, 0);
			crop.copyPixels(charPa, new Rectangle(cx, cy, cw, ch), new Point(0, 0));
			// Keep shoulder pad for FS; CSS chip path still wants a tight bust — callers pass padFrac=0.
			if (padFrac <= 0)
			{
				trimmed = trimTransparent(crop);
				if (trimmed != crop)
				{
					try { crop.dispose(); } catch (a4:*) {}
					crop = trimmed;
				};
			};
			ensureLog(
				"bust via=charselect score=" + int(bestScore)
				+ " scale=" + (Math.round(bestScale * 100) / 100)
				+ " at=" + cx + "," + cy
				+ " size=" + crop.width + "x" + crop.height
				+ " pad=" + (Math.round(padFrac * 100) / 100)
				+ " chip=" + chipPa.width + "x" + chipPa.height);
			return crop;
		}

		private static function downscaleBd(bd:BitmapData, maxW:int):BitmapData
		{
			var w:int;
			var h:int;
			var out:BitmapData;
			var m:Matrix;
			if (!bd || maxW < 4)
			{
				return null;
			};
			if (bd.width <= maxW)
			{
				return bd.clone();
			};
			w = maxW;
			h = Math.max(1, int(Math.round(bd.height * maxW / bd.width)));
			out = new BitmapData(w, h, true, 0);
			m = new Matrix();
			m.scale(w / bd.width, h / bd.height);
			out.draw(bd, m, null, null, null, true);
			return out;
		}

		/**
		 * Upscale donor chrome (nearest), cover opaque PA into the blue plate
		 * (fill width and height — no side letterbox). Centered. No PA_ZOOM
		 * (that over-cropped faces). ExpansionFolderUi scales to CSS 42 base.
		 */
		private static function compositeChip(donor:BitmapData, pa:BitmapData):BitmapData
		{
			var chip:BitmapData;
			var plate:Rectangle;
			var art:Rectangle;
			var scale:Number;
			var dw:Number;
			var dh:Number;
			var dx:Number;
			var dy:Number;
			var m:Matrix;
			var outW:int;
			var outH:int;
			var n:int;
			if (!donor || !pa)
			{
				return null;
			};
			n = CHIP_SCALE < 1 ? 1 : CHIP_SCALE;
			outW = donor.width * n;
			outH = donor.height * n;
			chip = new BitmapData(outW, outH, true, 0);
			m = new Matrix();
			m.scale(n, n);
			// Nearest chrome — keep plate edges crisp.
			chip.draw(donor, m, null, null, null, false);
			plate = new Rectangle(
				int(Math.round(PLATE_X * outW / 44)),
				int(Math.round(PLATE_Y * outH / 44)),
				int(Math.round(PLATE_W * outW / 44)),
				int(Math.round(PLATE_H * outH / 44)));
			art = opaqueBounds(pa, 8);
			if (!art || art.width < 2 || art.height < 2)
			{
				art = new Rectangle(0, 0, pa.width, pa.height);
			};
			// Cover plate — fills sides; mild center crop only when art is taller.
			scale = Math.max(
				plate.width / Math.max(1, art.width),
				plate.height / Math.max(1, art.height));
			dw = art.width * scale;
			dh = art.height * scale;
			dx = plate.x + (plate.width - dw) * 0.5 - art.x * scale;
			dy = plate.y + (plate.height - dh) * 0.5 - art.y * scale;
			m = new Matrix();
			m.scale(scale, scale);
			m.translate(dx, dy);
			ensureLog(
				"frame cover plate=" + int(plate.width) + "x" + int(plate.height)
				+ " art=" + int(art.width) + "x" + int(art.height)
				+ " scale=" + (Math.round(scale * 100) / 100));
			chip.draw(pa, m, null, null, plate, true);
			return chip;
		}

		/** If charselect.png exists, leave it; else write. */
		private static function writeCharselectPng(file:File, bd:BitmapData):Boolean
		{
			if (file && file.exists)
			{
				ensureLog("charselect keep path=" + file.nativePath);
				return true;
			};
			if (!bd)
			{
				return false;
			};
			return writePng(file, bd);
		}

		private static function writePng(file:File, bd:BitmapData):Boolean
		{
			var bytes:ByteArray;
			var stream:FileStream;
			var enc:Class;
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
				GameLog.write("[real_expansions] select_from_head png fail " + err);
			};
			return false;
		}

		private static function writeStamp(stamp:File, id:String, pw:int, ph:int):void
		{
			var stream:FileStream;
			if (!stamp)
			{
				return;
			};
			try
			{
				stream = new FileStream();
				stream.open(stamp, FileMode.WRITE);
				stream.writeUTFBytes("id=" + id + " pa=" + pw + "x" + ph + "\n");
				stream.close();
			}
			catch (err:*)
			{
			};
		}

		/** Stamp + display name on info.json (replaces name.txt / select_from_head.ok). */
		private static function writeInfoStamp(folder:File, id:String, label:String, pw:int, ph:int):void
		{
			var info:File;
			var stream:FileStream;
			var text:String;
			var parsed:Object;
			if (!folder)
			{
				return;
			};
			try
			{
				info = ExpansionCssSidecars.writableFile(folder.resolvePath("info.json"));
				parsed = {};
				if (info && info.exists)
				{
					stream = new FileStream();
					stream.open(info, FileMode.READ);
					text = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					try
					{
						parsed = JSON.parse(text) || {};
					}
					catch (parseErr:*)
					{
						parsed = {};
					};
				};
				if (label && (!parsed.name || isPlaceholderDisplayName(String(parsed.name), id)))
				{
					parsed.name = label;
				};
				if (pw > 0 || ph > 0)
				{
					parsed.selectFromHead = "id=" + id + " pa=" + pw + "x" + ph;
				};
				stream = new FileStream();
				stream.open(info, FileMode.WRITE);
				stream.writeUTFBytes(JSON.stringify(parsed));
				stream.close();
				clearStampCache(id);
			}
			catch (err:*)
			{
			};
		}
	}
}
