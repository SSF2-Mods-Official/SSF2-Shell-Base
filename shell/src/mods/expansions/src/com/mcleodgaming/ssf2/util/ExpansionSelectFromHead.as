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
	import flash.utils.setTimeout;
	import ssf2mm.shared.EngineRefs;

	/**
	 * First CSS capture: draw &lt;id&gt;_head PA into donor select.png blue plate.
	 * Nameplate uses Buu DefineText chid 15 bounds as reference only — no assets.swf at runtime.
	 */
	public class ExpansionSelectFromHead
	{
		public static const STAMP_NAME:String = "select_from_head.ok";
		public static const SELECT_NAME:String = "select.png";
		public static const SELECT_SRC_NAME:String = "select_src.png";
		/** Player-box PA on disk — same pixels as select_src; loaded as `{id}_charselect`. */
		public static const CHARSELECT_NAME:String = "charselect.png";
		public static const NAME_FILE:String = "name.txt";
		/** Legacy marker; needsHueCostumes ignores it so beta packs still get a costumes.json. */
		public static const HUE_SKIP_NAME:String = "costumes.hue.skip";
		public static const DONOR_REL:String = "data/ssf2mm/expansions/select.png";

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
			var stream:FileStream;
			var text:String;
			var parsed:Object;
			if (!folder)
			{
				return false;
			};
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
						return true;
					};
				};
			}
			catch (infoErr:*)
			{
			};
			try
			{
				return ExpansionCssSidecars.writableFile(folder.resolvePath("assets/" + STAMP_NAME)).exists;
			}
			catch (err:*)
			{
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
				paintNameplate(labeled, label);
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
			text = label.toUpperCase().replace(/^\s+|\s+$/g, "").replace(/\s+/g, " ");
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
			var paBust:BitmapData = null;
			var paChip:BitmapData = null;
			if (!chrome)
			{
				chrome = makeFallbackChrome();
				ownChrome = true;
				GameLog.write("[real_expansions] select_from_head donor=fallback id=" + id);
			};
			// Fresh clip for unmask — chip raster must not poison charselect.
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
			// select.png: find head in charselect via select_src overlay, crop that bust.
			paBust = paFull ? cropBustFromCharselect(pa, paFull, 0) : null;
			if (paFull && pa)
			{
				warmFsBust(id, pa, paFull);
			};
			paChip = paintChipExactMap(paBust ? paBust : pa, id);
			chip = compositeChip(chrome, paChip ? paChip : (paBust ? paBust : pa));
			if (paChip && paChip != pa && paChip != paBust)
			{
				try { paChip.dispose(); } catch (pcErr:*) {}
			};
			paChip = null;
			if (paBust && paBust != pa && paBust != paFull)
			{
				try { paBust.dispose(); } catch (pbErr:*) {}
			};
			paBust = null;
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
			label = resolveDisplayName(id, res);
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
				// select_src = masked chip PA; charselect = unmasked player-box PA.
				wrote = writePng(ExpansionCssSidecars.writableFile(assets.resolvePath(SELECT_SRC_NAME)), pa)
					&& writePng(
						ExpansionCssSidecars.writableFile(assets.resolvePath(CHARSELECT_NAME)),
						paFull ? paFull : pa)
					&& writePng(ExpansionCssSidecars.writableFile(assets.resolvePath(SELECT_NAME)), chip);
				if (wrote)
				{
					writeInfoStamp(folder, id, label, paFull ? paFull.width : pa.width, paFull ? paFull.height : pa.height);
					// Legacy .ok kept only as a read fallback until normalize removes it.
					// Soft extract exits before CSS reads the live cache — skip four clones.
					if (!ExpansionSoftExtract.active)
					{
						ExpansionFolderUi.putBd(id, "select", chip.clone());
						ExpansionFolderUi.putBd(id, "event", chip.clone());
						ExpansionFolderUi.putBd(id, "select_src", pa.clone());
						ExpansionFolderUi.putBd(id, "charselect", (paFull ? paFull : pa).clone());
					};
					ensureLog(
						"id=" + id
						+ " src_pa=" + pa.width + "x" + pa.height
						+ " charselect=" + (paFull ? paFull.width + "x" + paFull.height : "fallback")
						+ " chip=" + chip.width + "x" + chip.height
						+ " src=" + paSrc
						+ " files=select+select_src+charselect"
						+ " label=\"" + label + "\""
						+ (ExpansionSoftExtract.active ? " cache=skip" : ""));
				};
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

		/**
		 * select.png PA: clone natural chip BD, exact-RGB palette map, then costume
		 * AdjustColor (hue/sat/…) via Utils.setColorFilter — same order as
		 * setColorFilterCharacter (filter on remapped pixels). Buu base is
		 * hue:-40 saturation:-50 on top of paletteSwapPA.
		 */
		private static function paintChipExactMap(
			natural:BitmapData, packId:String):BitmapData
		{
			var RM:*;
			var UtilsCls:*;
			var costume:Object;
			var pal:Object;
			var chose:String;
			var bd:BitmapData;
			var hits:int;
			var hs:Boolean;
			if (!natural || !packId)
			{
				return null;
			};
			RM = EngineRefs.ssf2("util.ResourceManager");
			costume = (RM && ("getCostume" in RM))
				? RM.getCostume(packId, null, -1) as Object
				: null;
			pal = null;
			chose = "none";
			if (costume)
			{
				// PA first — select/head art (import CostumePaletteRecolor).
				if (costume.paletteSwapPA && costume.paletteSwapPA.colors is Array
					&& (costume.paletteSwapPA.colors as Array).length > 0)
				{
					pal = costume.paletteSwapPA;
					chose = "pa";
				}
				else if (costume.paletteSwap && costume.paletteSwap.colors is Array
					&& (costume.paletteSwap.colors as Array).length > 0)
				{
					pal = costume.paletteSwap;
					chose = "body";
				};
			};
			ensureLog(
				"pa_recolor id=" + packId
				+ " body=" + paletteDiffStats(costume ? costume.paletteSwap : null)
				+ " pa=" + paletteDiffStats(costume ? costume.paletteSwapPA : null)
				+ " chose=" + chose
				+ " hue=" + costumeAdjustField(costume, "hue")
				+ " sat=" + costumeAdjustField(costume, "saturation"));
			if (!pal && !costumeHasAdjust(costume))
			{
				ensureLog("pa_recolor id=" + packId + " err=no-pal");
				return null;
			};
			bd = null;
			hs = false;
			try
			{
				bd = natural.clone();
				hits = pal ? applyExactRgbMap(bd, pal) : 0;
				UtilsCls = EngineRefs.Utils;
				if (UtilsCls && ("setColorFilter" in UtilsCls) && costumeHasAdjust(costume))
				{
					hs = applyCostumeAdjustToBd(bd, costume, UtilsCls);
				};
				ensureLog(
					"pa_recolor id=" + packId
					+ " pairs=" + (pal && pal.colors is Array
						? (pal.colors as Array).length
						: 0)
					+ " hits=" + hits
					+ " hs=" + (hs ? "1" : "0")
					+ " via=map-hs");
				if (hits < 1 && !hs)
				{
					try { bd.dispose(); } catch (d0:*) {}
					return null;
				};
				ensureLog("pa_draw src=map-hs via=chip-map-hs");
				return bd;
			}
			catch (err:*)
			{
				ensureLog("pa_recolor id=" + packId + " err=" + err);
				if (bd)
				{
					try { bd.dispose(); } catch (d1:*) {}
				};
				return null;
			};
		}

		private static function costumeAdjustField(costume:Object, key:String):String
		{
			if (!costume || !(key in costume) || costume[key] == null)
			{
				return "0";
			};
			return String(costume[key]);
		}

		private static function costumeHasAdjust(costume:Object):Boolean
		{
			if (!costume)
			{
				return false;
			};
			return Number(costume.hue || 0) != 0
				|| Number(costume.saturation || 0) != 0
				|| Number(costume.brightness || 0) != 0
				|| Number(costume.contrast || 0) != 0;
		}

		/**
		 * Bake Utils.setColorFilter (AdjustColor) into pixels — engine draws
		 * remapped bitmaps through that filter.
		 */
		private static function applyCostumeAdjustToBd(
			bd:BitmapData, costume:Object, UtilsCls:*):Boolean
		{
			var bmp:Bitmap;
			var wrap:Sprite;
			var out:BitmapData;
			if (!bd || !costume || !UtilsCls)
			{
				return false;
			};
			bmp = new Bitmap(bd);
			wrap = new Sprite();
			wrap.addChild(bmp);
			try
			{
				UtilsCls.setColorFilter(wrap, costume);
			}
			catch (cfErr:*)
			{
				return false;
			};
			if (!wrap.filters || wrap.filters.length < 1)
			{
				return false;
			};
			out = new BitmapData(bd.width, bd.height, true, 0);
			try
			{
				out.draw(wrap);
				bd.copyPixels(out, out.rect, new Point(0, 0));
			}
			catch (drErr:*)
			{
				try { out.dispose(); } catch (d2:*) {}
				return false;
			};
			try { out.dispose(); } catch (d3:*) {}
			return true;
		}

		/**
		 * Exact RGB match (ignore source alpha); write replacement RGB, keep pixel
		 * alpha unless replacement alpha is non-zero. Same rules as ApplyToBgra.
		 */
		private static function applyExactRgbMap(bd:BitmapData, pal:Object):int
		{
			var colors:Array;
			var reps:Array;
			var map:Object;
			var i:int;
			var src:uint;
			var dst:uint;
			var srcRgb:uint;
			var x:int;
			var y:int;
			var px:uint;
			var rgb:uint;
			var a:uint;
			var hits:int;
			var w:int;
			var h:int;
			if (!bd || !pal || !(pal.colors is Array) || !(pal.replacements is Array))
			{
				return 0;
			};
			colors = pal.colors as Array;
			reps = pal.replacements as Array;
			map = {};
			for (i = 0; i < colors.length && i < reps.length; i++)
			{
				src = uint(colors[i]);
				dst = uint(reps[i]);
				srcRgb = src & 0x00FFFFFF;
				if (srcRgb == (dst & 0x00FFFFFF))
				{
					continue;
				};
				map[srcRgb] = dst;
			};
			hits = 0;
			w = bd.width;
			h = bd.height;
			for (y = 0; y < h; y++)
			{
				for (x = 0; x < w; x++)
				{
					px = bd.getPixel32(x, y);
					a = (px >> 24) & 0xFF;
					if (a < 8)
					{
						continue;
					};
					rgb = px & 0x00FFFFFF;
					if (map[rgb] === undefined)
					{
						continue;
					};
					dst = uint(map[rgb]);
					if (((dst >> 24) & 0xFF) != 0)
					{
						a = (dst >> 24) & 0xFF;
					};
					bd.setPixel32(x, y, (a << 24) | (dst & 0x00FFFFFF));
					hits++;
				};
			};
			return hits;
		}

		/** n=total pairs, diff=source≠replacement (real remaps). */
		private static function paletteDiffStats(block:Object):String
		{
			var colors:Array;
			var reps:Array;
			var i:int;
			var diff:int;
			if (!block || !(block.colors is Array))
			{
				return "0/0";
			};
			colors = block.colors as Array;
			reps = (block.replacements is Array) ? block.replacements as Array : [];
			diff = 0;
			for (i = 0; i < colors.length; i++)
			{
				if (i >= reps.length || colors[i] !== reps[i])
				{
					diff++;
				};
			};
			return String(colors.length) + "/" + String(diff);
		}

		/** True when this pack still has no usable costume list in memory (ignore costumes.hue.skip). */
		public static function needsHueCostumes(packId:String):Boolean
		{
			var fromMem:*;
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
			return true;
		}

		/**
		 * Any expansion (beta or 0.9b) missing a usable costume list: write AdjustColor costumes.json.
		 * Empty paletteSwap / paletteSwapPA so Ext code that reads replacements[i] does not #1009.
		 * A on-disk costumes.json that does not load for this pack id is replaced.
		 */
		public static function ensureHueCostumesBackfill(res:Resource):void
		{
			var id:String;
			var folder:File;
			var file:File;
			var asFile:File;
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
			file = folder.resolvePath("costumes.json");
			asFile = folder.resolvePath("costumes.as");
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
			if (!folder || !packId)
			{
				return;
			};
			file = ExpansionCssSidecars.writableFile(folder.resolvePath("costumes.json"));
			if (!file)
			{
				return;
			};
			via = isV09bResource(res) ? "adjust" : "adjust-beta";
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
			a = label.toLowerCase().replace(/[^a-z0-9]+/g, "");
			b = packId.toLowerCase().replace(/[^a-z0-9]+/g, "");
			return a.length == 0 || a == b;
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

		private static function packFolder(packId:String):File
		{
			var mapped:String;
			var direct:File;
			var root:File;
			var kids:Array;
			var i:int;
			var kid:File;
			var sanitized:String;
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
			try
			{
				direct = File.applicationDirectory.resolvePath("expansions/character/" + packId);
				if (direct && direct.exists)
				{
					return direct;
				};
				root = File.applicationDirectory.resolvePath("expansions/character");
				if (!root || !root.exists)
				{
					return direct;
				};
				kids = root.getDirectoryListing();
				for (i = 0; i < kids.length; i++)
				{
					kid = kids[i] as File;
					if (!kid || !kid.isDirectory || kid.name.charAt(0) == "_")
					{
						continue;
					};
					sanitized = kid.name.replace(/[^a-zA-Z0-9_]/g, "_");
					if (sanitized == packId)
					{
						return kid;
					};
				};
				return direct;
			}
			catch (err:*)
			{
			};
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
				bd.draw(obj, m, null, null, null, true);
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
				bd.draw(obj, m, null, null, null, true);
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

		/** Padded face bust for FS cutin — avoid rematching every Smash. */
		private static var s_bustCache:Object = {};

		/** In-flight deferred warm (CSS → match). */
		private static var s_warmPending:Object = {};

		/** Grow the matched face rect so the triangle does not look edge-cropped. */
		private static const BUST_PAD_FRAC:Number = 0.4;

		public static const FS_BUST_NAME:String = "fs_bust.png";

		/**
		 * Folder PA face for FS cutin: disk/memory cache, else match select_src onto charselect.
		 * Null when either PNG is missing or the match fails. Does not rematch while fs_bust.png
		 * is still decoding (Loader is async) — CSS warm + disk cover the first Smash.
		 */
		public static function bustFromFolder(packId:String):BitmapData
		{
			var chipPa:BitmapData;
			var charPa:BitmapData;
			var bust:BitmapData;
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
				GameLog.write("[real_expansions] fs bust via=disk id=" + packId);
				return cached.clone();
			};
			if (fsBustFileExists(packId))
			{
				// PNG on disk but Loader not finished — do not pay for a second template match.
				GameLog.write("[real_expansions] fs bust via=pending id=" + packId);
				return null;
			};
			chipPa = ExpansionFolderUi.ensureBd(packId, "select_src");
			charPa = ExpansionFolderUi.ensureBd(packId, "charselect");
			if (!chipPa || !charPa)
			{
				return null;
			};
			bust = cropBustFromCharselect(chipPa, charPa, BUST_PAD_FRAC);
			if (!bust)
			{
				return null;
			};
			rememberFsBust(packId, bust);
			return bust.clone();
		}

		/** Warm FS bust cache during select_from_head so the first Smash is not a hitch. */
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
			if (fsBustFileExists(packId))
			{
				return;
			};
			bust = cropBustFromCharselect(chipPa, charPa, BUST_PAD_FRAC);
			if (!bust)
			{
				return;
			};
			rememberFsBust(packId, bust);
		}

		/**
		 * After CSS paints folder charselect: load fs_bust.png or match once off the paint path
		 * so Character spawn / first FS does not template-match on the main tick.
		 */
		public static function scheduleWarmFsBust(packId:String):void
		{
			var disk:BitmapData;
			if (!packId || Boolean(s_bustCache[packId]) || Boolean(s_warmPending[packId]))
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
			s_warmPending[packId] = true;
			if (fsBustFileExists(packId))
			{
				// Wait for Loader COMPLETE, then park in s_bustCache.
				setTimeout(function ():void
				{
					var bd:BitmapData = ExpansionFolderUi.getBdPublic(packId, "fs_bust");
					if (!bd)
					{
						ExpansionFolderUi.ensureBd(packId, "fs_bust");
						bd = ExpansionFolderUi.getBdPublic(packId, "fs_bust");
					};
					if (Boolean(bd))
					{
						s_bustCache[packId] = bd;
						GameLog.write("[real_expansions] fs bust via=disk id=" + packId);
					};
					delete s_warmPending[packId];
				}, 40);
				return;
			};
			setTimeout(function ():void
			{
				try
				{
					bustFromFolder(packId);
				}
				catch (warmErr:*)
				{
					GameLog.write("[real_expansions] fs bust warm fail id=" + packId + " err=" + warmErr);
				}
				delete s_warmPending[packId];
			}, 1);
		}

		private static function fsBustFileExists(packId:String):Boolean
		{
			var folder:File;
			var file:File;
			if (!packId)
			{
				return false;
			};
			try
			{
				folder = packFolder(packId);
				if (!folder)
				{
					return false;
				};
				file = folder.resolvePath("assets/" + FS_BUST_NAME);
				return Boolean(file) && file.exists;
			}
			catch (e:*)
			{
			};
			return false;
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
			if (bestTw < 4 || bestScore > 120)
			{
				ensureLog(
					"bust via=fail score=" + int(bestScore)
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
			}
			catch (err:*)
			{
			};
		}
	}
}
