package com.mcleodgaming.ssf2.util
{
	import flash.desktop.NativeProcess;
	import flash.desktop.NativeProcessStartupInfo;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.BlendMode;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Graphics;
	import flash.display.GraphicsBitmapFill;
	import flash.display.IGraphicsData;
	import flash.display.Loader;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.events.NativeProcessExitEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;
	import flash.utils.Dictionary;

	/**
	 * Runtime PNG/JPG texture masking for custom costumes.
	 *
	 * Mask schema on `paletteData.textureMasks`:
	 *   [{
	 *      "image": "forest_sandbag.png",
	 *      "colors": ["0xFFF0F0FF", ...],
	 *      "mode": "shaded" | "flat",
	 *      "detail": "pixel" | "hd",
	 *      "motion": "sprite" | "chowder",
	 *      "fit": "cover" | "tile",
	 *      "scale": 1.0
	 *   }]
	 */
	public class TextureMaskRuntime
	{
		private static const MAX_TEX_DIM:int = 512;
		private static const HD_MAX_OUT_DIM:int = 512;

		/** lowercased filename -> { bd:BitmapData, vec:Vector.<uint>, w:int, h:int } */
		private static var s_textures:Object = {};
		/** lowercased filename -> Boolean (currently loading) */
		private static var s_loading:Object = {};
		/** lowercased filename -> Array of Function callbacks waiting for decode */
		private static var s_waiters:Object = {};
		private static var s_preloaded:Boolean = false;

		/** BitmapData -> pristine original 1x BitmapData */
		private static var s_pristine:Dictionary = new Dictionary(true);
		/** BitmapData -> last paletteData object that applied a texture mask */
		private static var s_lastPal:Dictionary = new Dictionary(true);
		/** BitmapData -> last texture mask signature string */
		private static var s_lastSig:Dictionary = new Dictionary(true);
		/** BitmapData -> last engine mc.__lastPal[bd] ref seen when we painted (detects Utils.replacePalette overwrite!) */
		private static var s_lastEnginePal:Dictionary = new Dictionary(true);
		/** BitmapData -> last Chowder screen offset key "x,y" */
		private static var s_lastChowderPos:Dictionary = new Dictionary(true);
		/** BitmapData -> true if last applyToBitmapData matched 0 pixels (skip even on Chowder move) */
		private static var s_lastMiss:Dictionary = new Dictionary(true);
		/** Shape -> Array of GraphicsBitmapFill BitmapDatas, or false if pure vector (avoids 60fps readGraphicsData!) */
		private static var s_shapeBds:Dictionary = new Dictionary(true);

		/** Bitmap -> current HD overlay Bitmap child (never mutates timeline bmp.scaleX/scaleY!) */
		private static var s_bmpOverlay:Dictionary = new Dictionary(true);
		/** HD overlay Bitmap -> source timeline Bitmap (weak ref; Bitmap is sealed in AS3) */
		private static var s_overlaySrcBmp:Dictionary = new Dictionary(true);
		/** origBd -> { sig:String, posKey:String, bd:BitmapData, factor:int } cached HD BitmapData */
		private static var s_hdCache:Dictionary = new Dictionary(true);
		/** DisplayObject root -> active loop paletteData (for Chowder scrolling & HD overlay sync) */
		private static var s_liveRoots:Dictionary = new Dictionary(true);
		/** DisplayObject root -> EXIT_FRAME handler Function */
		private static var s_liveListeners:Dictionary = new Dictionary(true);
		private static const OVERLAY_NAME:String = "__tmHdOverlay";

		private static var s_texVersion:int = 1;
		public static var lastError:String = "";
		private static var s_zeroPt:Point = new Point(0, 0);
		private static var s_chowderMat:Matrix = new Matrix();
		/** Cached Chowder per-sprite cutouts: key -> { baseBd, masks:[{ alphaBd, shadeBd, ... }], scratchBd } */
		private static var s_chowderCache:Dictionary = new Dictionary(true);
		private static var s_chowderShape:Shape = new Shape();
		/** character -> last active paletteSwapData (so spawned projectiles & effects inherit textureMasks) */
		private static var s_charPalettes:Dictionary = new Dictionary(true);
		/** character -> last active paletteSwapPAData (for Final Smash cut-in triangle PA) */
		private static var s_charPalettesPA:Dictionary = new Dictionary(true);

		public static function getTexturesFolder():File
		{
			return File.documentsDirectory.resolvePath("SSF2 Custom Colors/textures");
		}

		public static function ensureTexturesFolder():File
		{
			var f:File = getTexturesFolder();
			try
			{
				if (!f.exists)
				{
					f.createDirectory();
				}
			}
			catch (err:*)
			{
			}
			return f;
		}

		/** Preload all PNG/JPG files in `Documents/SSF2 Custom Colors/textures/` at mod boot. */
		public static function preloadAll():void
		{
			if (s_preloaded)
			{
				return;
			}
			s_preloaded = true;
			try
			{
				var folder:File = getTexturesFolder();
				if (!folder || !folder.exists || !folder.isDirectory)
				{
					return;
				}
				var list:Array = folder.getDirectoryListing();
				var i:int = 0;
				while (i < list.length)
				{
					var f:File = list[i] as File;
					if (f && !f.isDirectory)
					{
						var ext:String = String(f.extension || "").toLowerCase();
						if (ext == "png" || ext == "jpg" || ext == "jpeg" || ext == "webp")
						{
							loadTextureFile(f.name, f, null);
						}
					}
					i++;
				}
			}
			catch (err:*)
			{
				trace("[TextureMask] preloadAll err: " + err);
			}
		}

		/** Register an already-decoded BitmapData under `name`. */
		public static function registerTexture(name:String, bd:BitmapData):void
		{
			if (!name || !bd || !PaletteDeep.isUsableBitmapData(bd))
			{
				return;
			}
			var key:String = normalizeKey(name);
			var scaled:BitmapData = clampTextureSize(bd);
			var vec:Vector.<uint> = scaled.getVector(scaled.rect);
			s_textures[key] = {
				"bd": scaled,
				"vec": vec,
				"w": scaled.width,
				"h": scaled.height
			};
			delete s_loading[key];
			s_texVersion++;
		}

		public static function invalidateTexture(name:String):void
		{
			if (!name) return;
			var key:String = normalizeKey(name);
			var old:Object = s_textures[key];
			if (old && old.bd is BitmapData)
			{
				try { (old.bd as BitmapData).dispose(); } catch (err:*) {}
			}
			delete s_textures[key];
			delete s_loading[key];
			s_texVersion++;
		}

		public static function getTextureEntry(name:String):Object
		{
			if (!name)
			{
				return null;
			}
			return s_textures[normalizeKey(name)];
		}

		public static function ensureLoaded(name:String, onReady:Function = null):Boolean
		{
			if (!name)
			{
				return false;
			}
			var key:String = normalizeKey(name);
			if (s_textures[key])
			{
				if (onReady != null)
				{
					onReady(true);
				}
				return true;
			}
			if (onReady != null)
			{
				if (!s_waiters[key])
				{
					s_waiters[key] = [];
				}
				(s_waiters[key] as Array).push(onReady);
			}
			if (s_loading[key])
			{
				return false;
			}
			var file:File = resolveTextureFile(name);
			if (!file || !file.exists)
			{
				flushWaiters(key, false);
				return false;
			}
			loadTextureFile(name, file, null);
			return false;
		}

		private static function resolveTextureFile(name:String):File
		{
			try
			{
				var f:File = getTexturesFolder().resolvePath(name);
				if (f && f.exists)
				{
					return f;
				}
				var abs:File = new File(name);
				if (abs && abs.exists)
				{
					return abs;
				}
			}
			catch (err:*)
			{
			}
			return null;
		}

		private static function isNativeFlashImage(bytes:ByteArray):Boolean
		{
			if (!bytes || bytes.length < 12) return false;
			var b0:int = bytes[0] & 0xFF;
			var b1:int = bytes[1] & 0xFF;
			var b2:int = bytes[2] & 0xFF;
			var b3:int = bytes[3] & 0xFF;
			// PNG: 89 50 4E 47
			if (b0 == 0x89 && b1 == 0x50 && b2 == 0x4E && b3 == 0x47) return true;
			// JPEG: FF D8 FF
			if (b0 == 0xFF && b1 == 0xD8 && b2 == 0xFF) return true;
			// GIF: 47 49 46 38
			if (b0 == 0x47 && b1 == 0x49 && b2 == 0x46 && b3 == 0x38) return true;
			return false;
		}

		private static function findFfmpegExecutable():File
		{
			try
			{
				// Convert app:/ File to a real native File so .parent works in Adobe AIR!
				var appNative:File = new File(File.applicationDirectory.nativePath);
				var dirs:Array = [appNative];
				if (appNative && appNative.parent)
				{
					dirs.push(appNative.parent);
					if (appNative.parent.parent) dirs.push(appNative.parent.parent);
				}
				var rels:Array = [
					"runtime/ffmpeg/ffmpeg.exe",
					"ffmpeg/ffmpeg.exe",
					"tools/ffmpeg/ffmpeg.exe",
					"ffmpeg.exe"
				];
				for (var di:int = 0; di < dirs.length; di++)
				{
					var base:File = dirs[di] as File;
					if (!base) continue;
					for (var ri:int = 0; ri < rels.length; ri++)
					{
						try
						{
							var f:File = base.resolvePath(String(rels[ri]));
							if (f && f.exists && !f.isDirectory) return f;
						}
						catch (e:*) {}
					}
				}
				var absPaths:Array = [
					"C:\\ffmpeg\\bin\\ffmpeg.exe",
					"C:\\Program Files\\ffmpeg\\bin\\ffmpeg.exe"
				];
				try
				{
					var home:String = File.userDirectory.nativePath;
					absPaths.unshift(home + "\\AppData\\Local\\Microsoft\\WinGet\\Links\\ffmpeg.exe");
				}
				catch (hErr:*) {}
				for (var ai:int = 0; ai < absPaths.length; ai++)
				{
					try
					{
						var af:File = new File(String(absPaths[ai]));
						if (af && af.exists && !af.isDirectory) return af;
					}
					catch (ae:*) {}
				}
			}
			catch (outerErr:*) {}
			return null;
		}

		private static function transcodeToPngAndDecode(name:String, file:File, onDone:Function):void
		{
			var key:String = normalizeKey(name);
			var ffmpeg:File = findFfmpegExecutable();
			if (!NativeProcess.isSupported || !ffmpeg)
			{
				delete s_loading[key];
				PaletteDeep.note("[TextureMask] unsupported format (e.g. WebP) and ffmpeg not found: " + name);
				if (onDone != null) onDone(false);
				flushWaiters(key, false);
				return;
			}
			try
			{
				var tmpPng:File = ensureTexturesFolder().resolvePath("_conv_" + String(new Date().time) + "_" + Math.floor(Math.random() * 10000) + ".png");
				var info:NativeProcessStartupInfo = new NativeProcessStartupInfo();
				info.executable = ffmpeg;
				var args:Vector.<String> = new Vector.<String>();
				args.push("-y", "-i", file.nativePath, "-frames:v", "1", "-update", "1", tmpPng.nativePath);
				info.arguments = args;
				var proc:NativeProcess = new NativeProcess();
				proc.addEventListener(NativeProcessExitEvent.EXIT, function(ev:NativeProcessExitEvent):void
				{
					if (ev.exitCode == 0 && tmpPng.exists)
					{
						try
						{
							var convertedBytes:ByteArray = new ByteArray();
							var fs2:FileStream = new FileStream();
							fs2.open(tmpPng, FileMode.READ);
							fs2.readBytes(convertedBytes);
							fs2.close();
							// Overwrite cached copy inside textures/ with real PNG so future boots are instant
							try
							{
								var texDirPath:String = ensureTexturesFolder().nativePath.toLowerCase();
								if (file.nativePath.toLowerCase().indexOf(texDirPath) == 0)
								{
									tmpPng.copyTo(file, true);
								}
							}
							catch (ovErr:*) {}
							try { tmpPng.deleteFile(); } catch (delErr:*) {}
							PaletteDeep.note("[TextureMask] converted non-PNG (WebP) -> PNG: " + name);
							decodeImageBytes(name, convertedBytes, onDone);
							return;
						}
						catch (rdErr:*)
						{
						}
					}
					try { if (tmpPng.exists) tmpPng.deleteFile(); } catch (dErr2:*) {}
					delete s_loading[key];
					PaletteDeep.note("[TextureMask] ffmpeg convert failed exit=" + ev.exitCode + " file=" + name);
					if (onDone != null) onDone(false);
					flushWaiters(key, false);
				});
				proc.start(info);
			}
			catch (pErr:*)
			{
				delete s_loading[key];
				PaletteDeep.note("[TextureMask] ffmpeg start err " + name + ": " + pErr);
				if (onDone != null) onDone(false);
				flushWaiters(key, false);
			}
		}

		private static function decodeImageBytes(name:String, bytes:ByteArray, onDone:Function):void
		{
			var key:String = normalizeKey(name);
			var loader:Loader = new Loader();
			loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(e:Event):void
			{
				var ok:Boolean = false;
				try
				{
					var bmp:Bitmap = loader.content as Bitmap;
					if (bmp && bmp.bitmapData)
					{
						registerTexture(name, bmp.bitmapData);
						ok = true;
						PaletteDeep.note("[TextureMask] loaded " + name + " (" + bmp.bitmapData.width + "x" + bmp.bitmapData.height + ")");
					}
				}
				catch (decErr:*)
				{
					trace("[TextureMask] decode err " + name + ": " + decErr);
				}
				delete s_loading[key];
				if (onDone != null)
				{
					onDone(ok);
				}
				flushWaiters(key, ok);
			});
			loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function(e:IOErrorEvent):void
			{
				delete s_loading[key];
				trace("[TextureMask] IO error " + name + ": " + e.text);
				if (onDone != null)
				{
					onDone(false);
				}
				flushWaiters(key, false);
			});
			loader.loadBytes(bytes);
		}

		private static function loadTextureFile(name:String, file:File, onDone:Function):void
		{
			var key:String = normalizeKey(name);
			if (s_textures[key] || s_loading[key])
			{
				return;
			}
			s_loading[key] = true;
			try
			{
				var bytes:ByteArray = new ByteArray();
				var fs:FileStream = new FileStream();
				fs.open(file, FileMode.READ);
				fs.readBytes(bytes);
				fs.close();

				if (!isNativeFlashImage(bytes))
				{
					transcodeToPngAndDecode(name, file, onDone);
					return;
				}
				decodeImageBytes(name, bytes, onDone);
			}
			catch (err:*)
			{
				delete s_loading[key];
				trace("[TextureMask] read err " + name + ": " + err);
				flushWaiters(key, false);
			}
		}

		private static function flushWaiters(key:String, ok:Boolean):void
		{
			var arr:Array = s_waiters[key] as Array;
			delete s_waiters[key];
			if (!arr)
			{
				return;
			}
			var i:int = 0;
			while (i < arr.length)
			{
				try
				{
					(arr[i] as Function)(ok);
				}
				catch (cbErr:*)
				{
				}
				i++;
			}
		}

		private static function clampTextureSize(src:BitmapData):BitmapData
		{
			if (src.width <= MAX_TEX_DIM && src.height <= MAX_TEX_DIM)
			{
				return src.clone();
			}
			var scale:Number = Math.min(Number(MAX_TEX_DIM) / Number(src.width), Number(MAX_TEX_DIM) / Number(src.height));
			var nw:int = Math.max(1, int(Math.round(src.width * scale)));
			var nh:int = Math.max(1, int(Math.round(src.height * scale)));
			var dst:BitmapData = new BitmapData(nw, nh, true, 0);
			var m:Matrix = new Matrix();
			m.scale(Number(nw) / Number(src.width), Number(nh) / Number(src.height));
			dst.draw(src, m, null, null, null, true);
			return dst;
		}

		private static function normalizeKey(name:String):String
		{
			return String(name || "").replace(/\\/g, "/").toLowerCase();
		}

		public static function hasMasks(paletteData:Object):Boolean
		{
			if (!paletteData || !(paletteData.textureMasks is Array))
			{
				return false;
			}
			var arr:Array = paletteData.textureMasks as Array;
			var i:int = 0;
			while (i < arr.length)
			{
				if (arr[i] && arr[i].enabled !== false && arr[i].image)
				{
					return true;
				}
				i++;
			}
			return false;
		}

		public static function wantsHd(paletteData:Object):Boolean
		{
			if (!hasMasks(paletteData))
			{
				return false;
			}
			var arr:Array = paletteData.textureMasks as Array;
			var i:int = 0;
			while (i < arr.length)
			{
				if (arr[i] && String(arr[i].detail || "pixel").toLowerCase() == "hd")
				{
					return true;
				}
				i++;
			}
			return false;
		}

		public static function hasChowder(paletteData:Object):Boolean
		{
			if (!hasMasks(paletteData))
			{
				return false;
			}
			var arr:Array = paletteData.textureMasks as Array;
			var i:int = 0;
			while (i < arr.length)
			{
				if (arr[i] && arr[i].enabled !== false && String(arr[i].motion || "sprite").toLowerCase() == "chowder")
				{
					return true;
				}
				i++;
			}
			return false;
		}

		public static function computeHdFactor(w:int, h:int, paletteData:Object):int
		{
			if (!wantsHd(paletteData))
			{
				return 1;
			}
			var maxDim:int = w > h ? w : h;
			if (maxDim <= 0)
			{
				return 1;
			}
			// 3x for typical pixel sprites (<=170px), 2x for larger portraits, 1x if already huge
			if (maxDim * 3 <= HD_MAX_OUT_DIM)
			{
				return 3;
			}
			if (maxDim * 2 <= HD_MAX_OUT_DIM)
			{
				return 2;
			}
			return 1;
		}

		public static function cloneMasks(masks:Array):Array
		{
			if (!masks || masks.length == 0)
			{
				return null;
			}
			var out:Array = [];
			var i:int = 0;
			while (i < masks.length)
			{
				var m:Object = masks[i];
				if (m && m.image)
				{
					var copy:Object = {
						"image": String(m.image),
						"colors": (m.colors is Array) ? (m.colors as Array).concat() : [],
						"enabled": (m.enabled !== false),
						"mode": String(m.mode || "shaded"),
						"detail": String(m.detail || "pixel"),
						"motion": String(m.motion || "sprite"),
						"fit": String(m.fit || "cover"),
						"border": String(m.border || "none")
					};
					if (m.hasOwnProperty("scale") && !isNaN(Number(m.scale)))
					{
						copy.scale = Number(m.scale);
					}
					if (m.hasOwnProperty("cropBiasX") && !isNaN(Number(m.cropBiasX)))
					{
						copy.cropBiasX = Number(m.cropBiasX);
					}
					if (m.hasOwnProperty("cropBiasY") && !isNaN(Number(m.cropBiasY)))
					{
						copy.cropBiasY = Number(m.cropBiasY);
					}
					if (m.hasOwnProperty("inset") && !isNaN(Number(m.inset)))
					{
						copy.inset = Number(m.inset);
					}
					out.push(copy);
				}
				i++;
			}
			return out.length > 0 ? out : null;
		}

		public static function maskSignature(paletteData:Object):String
		{
			if (!hasMasks(paletteData))
			{
				return "";
			}
			var arr:Array = paletteData.textureMasks as Array;
			var parts:Array = [String(s_texVersion)];
			var i:int = 0;
			while (i < arr.length)
			{
				var m:Object = arr[i];
				if (m)
				{
					var cols:Array = m.colors as Array;
					parts.push(
						String(m.image || "") + "|" +
						(m.enabled === false ? "0" : "1") + "|" +
						String(m.mode || "shaded") + "|" +
						String(m.detail || "pixel") + "|" +
						String(m.motion || "sprite") + "|" +
						String(m.fit || "cover") + "|" +
						String(m.border || "none") + "|" +
						String(m.scale || 1) + "|" +
						String(m.hasOwnProperty("cropBiasX") ? m.cropBiasX : 0.5) + "|" +
						String(m.hasOwnProperty("cropBiasY") ? m.cropBiasY : 0.5) + "|" +
						(cols ? String(cols.length) : "0")
					);
				}
				i++;
			}
			return parts.join(";");
		}

		private static function coerceRgb24(val:*):uint
		{
			if (val is Number || val is uint || val is int)
			{
				return uint(val) & 0xFFFFFF;
			}
			var s:String = String(val || "").replace(/^\s+|\s+$/g, "");
			if (s.indexOf("#") == 0)
			{
				s = "0x" + s.substr(1);
			}
			var n:Number = Number(s);
			if (isNaN(n))
			{
				return 0;
			}
			return uint(n) & 0xFFFFFF;
		}

		/** Mirror-wrap coordinate `v` into `[0, dim)` so Chowder scrolling has zero hard seams. */
		private static function mirrorWrap(v:int, dim:int):int
		{
			if (dim <= 1)
			{
				return 0;
			}
			var period:int = dim * 2;
			var m:int = v % period;
			if (m < 0)
			{
				m += period;
			}
			if (m >= dim)
			{
				return period - 1 - m;
			}
			return m;
		}

		/**
		 * Applies all `paletteData.textureMasks` to `targetBd` (1x in-place).
		 * For HD (2x/3x) output, use `buildHdMaskedBitmapData` or `applyToBitmapNode`.
		 */
		/** Lazily builds a 2x2 mirror-tiled BitmapData (max 256x256 per tile) for fast C++ Chowder scrolling. */
		private static function getMirrorBitmapData(texEntry:Object):BitmapData
		{
			if (!texEntry || !texEntry.bd) return null;
			if (texEntry.mirrorBd && PaletteDeep.isUsableBitmapData(texEntry.mirrorBd as BitmapData))
			{
				return texEntry.mirrorBd as BitmapData;
			}
			var raw:BitmapData = texEntry.bd as BitmapData;
			var src:BitmapData = raw;
			var disposeSrc:Boolean = false;
			if (raw.width > 256 || raw.height > 256)
			{
				var s:Number = Math.min(256.0 / raw.width, 256.0 / raw.height);
				var nw:int = Math.max(1, int(Math.round(raw.width * s)));
				var nh:int = Math.max(1, int(Math.round(raw.height * s)));
				src = new BitmapData(nw, nh, false, 0);
				var ms:Matrix = new Matrix();
				ms.scale(Number(nw) / raw.width, Number(nh) / raw.height);
				src.draw(raw, ms, null, null, null, true);
				disposeSrc = true;
			}
			var w:int = src.width;
			var h:int = src.height;
			var mbd:BitmapData = new BitmapData(w * 2, h * 2, false, 0);
			mbd.copyPixels(src, src.rect, s_zeroPt);
			var mX:Matrix = new Matrix(-1, 0, 0, 1, w * 2, 0);
			mbd.draw(src, mX);
			var mY:Matrix = new Matrix(1, 0, 0, -1, 0, h * 2);
			mbd.draw(src, mY);
			var mXY:Matrix = new Matrix(-1, 0, 0, -1, w * 2, h * 2);
			mbd.draw(src, mXY);
			if (disposeSrc)
			{
				src.dispose();
			}
			texEntry.mirrorBd = mbd;
			texEntry.mirrorTileMax = w > h ? w : h;
			return mbd;
		}

		/**
		 * Zero-AS3-loop C++ fast path for Chowder mode:
		 * Pre-bakes color-group alpha cutout + grayscale shade layer ONCE per sprite,
		 * then each frame does native C++ beginBitmapFill + BlendMode.MULTIPLY + copyPixels (<0.1ms!).
		 */
		private static function renderChowderFast(srcBd:BitmapData, baseFlatBd:BitmapData, dstBd:BitmapData, factor:int, paletteData:Object, sig:String, screenOffsetX:Number, screenOffsetY:Number, allowSwapped:Boolean = false):Boolean
		{
			var cacheKey:String = sig + "|f=" + factor + (allowSwapped ? "|sw" : "");
			var entry:Object = s_chowderCache[srcBd];
			if (!entry || entry.key !== cacheKey)
			{
				// Bake cutout masks ONCE for this sprite frame
				var sw:int = srcBd.width;
				var sh:int = srcBd.height;
				var dw:int = sw * factor;
				var dh:int = sh * factor;
				var baseBd:BitmapData = new BitmapData(dw, dh, true, 0);
				if (factor == 1)
				{
					baseBd.copyPixels(baseFlatBd, baseFlatBd.rect, s_zeroPt);
				}
				else
				{
					var mb:Matrix = new Matrix();
					mb.scale(factor, factor);
					baseBd.draw(baseFlatBd, mb, null, null, null, false);
				}

				var srcVec:Vector.<uint> = srcBd.getVector(srcBd.rect);
				var masks:Array = paletteData.textureMasks as Array;
				var bakedMasks:Array = [];
				var mi:int = 0;
				while (mi < masks.length)
				{
					var mask:Object = masks[mi];
					mi++;
					if (!mask || mask.enabled === false || !mask.image || !(mask.colors is Array) || (mask.colors as Array).length == 0) continue;
					var cols:Array = mask.colors as Array;
					var lumByRgb:Object = {};
					var minL:Number = 999.0;
					var maxL:Number = -1.0;
					for (var ci:int = 0; ci < cols.length; ci++)
					{
						var rgb24:uint = coerceRgb24(cols[ci]);
						var lum:Number = 0.299 * ((rgb24 >> 16) & 0xFF) + 0.587 * ((rgb24 >> 8) & 0xFF) + 0.114 * (rgb24 & 0xFF);
						lumByRgb[rgb24] = lum;
						if (lum < minL) minL = lum;
						if (lum > maxL) maxL = lum;
					}
					var shaded:Boolean = (String(mask.mode || "shaded").toLowerCase() != "flat");
					var span:Number = maxL - minL;
					var shadeByteByRgb:Object = {};
					for (var rk:* in lumByRgb)
					{
						if (!shaded || span < 8.0) shadeByteByRgb[rk] = 255;
						else
						{
							var norm:Number = (Number(lumByRgb[rk]) - minL) / span;
							var sb:int = int(Math.round((0.42 + 0.58 * norm) * 255));
							shadeByteByRgb[rk] = sb < 0 ? 0 : (sb > 255 ? 255 : sb);
						}
					}
					if (allowSwapped && (paletteData.colors is Array) && (paletteData.replacements is Array))
					{
						var cSrcArr:Array = paletteData.colors as Array;
						var cRepArr:Array = paletteData.replacements as Array;
						var cLen:int = cSrcArr.length < cRepArr.length ? cSrcArr.length : cRepArr.length;
						for (var cpi:int = 0; cpi < cLen; cpi++)
						{
							var cSrcRgb:uint = coerceRgb24(cSrcArr[cpi]);
							var cRepRgb:uint = coerceRgb24(cRepArr[cpi]);
							if (shadeByteByRgb[cSrcRgb] !== undefined && shadeByteByRgb[cRepRgb] === undefined)
							{
								shadeByteByRgb[cRepRgb] = shadeByteByRgb[cSrcRgb];
							}
						}
					}

					var alpha1x:BitmapData = new BitmapData(sw, sh, true, 0);
					var alphaVec:Vector.<uint> = new Vector.<uint>(sw * sh, true);
					var shade1x:BitmapData = shaded ? new BitmapData(sw, sh, true, 0xFFFFFFFF) : null;
					var shadeVec:Vector.<uint> = shaded ? new Vector.<uint>(sw * sh, true) : null;
					var anyHit:Boolean = false;
					for (var pi:int = 0; pi < srcVec.length; pi++)
					{
						var sp:uint = srcVec[pi];
						var sA:uint = (sp >>> 24) & 0xFF;
						if (sA >= 10)
						{
							var sv:* = shadeByteByRgb[sp & 0xFFFFFF];
							if (sv !== undefined)
							{
								alphaVec[pi] = (sA << 24) | 0xFFFFFF;
								if (shaded)
								{
									var gByte:uint = uint(sv);
									shadeVec[pi] = 0xFF000000 | (gByte << 16) | (gByte << 8) | gByte;
								}
								anyHit = true;
							}
							else if (shaded)
							{
								shadeVec[pi] = 0xFFFFFFFF;
							}
						}
						else if (shaded)
						{
							shadeVec[pi] = 0xFFFFFFFF;
						}
					}
					if (!anyHit)
					{
						alpha1x.dispose();
						if (shade1x) shade1x.dispose();
						continue;
					}
					alpha1x.setVector(alpha1x.rect, alphaVec);
					var alphaOut:BitmapData = alpha1x;
					if (factor > 1)
					{
						alphaOut = new BitmapData(dw, dh, true, 0);
						var ma:Matrix = new Matrix();
						ma.scale(factor, factor);
						alphaOut.draw(alpha1x, ma, null, null, null, false);
						alpha1x.dispose();
					}
					var shadeOut:BitmapData = null;
					if (shaded)
					{
						shade1x.setVector(shade1x.rect, shadeVec);
						if (factor > 1)
						{
							shadeOut = new BitmapData(dw, dh, true, 0xFFFFFFFF);
							var ms:Matrix = new Matrix();
							ms.scale(factor, factor);
							shadeOut.draw(shade1x, ms, null, null, null, false);
							shade1x.dispose();
						}
						else
						{
							shadeOut = shade1x;
						}
					}
					bakedMasks.push({
						"image": String(mask.image),
						"shaded": shaded,
						"scale": (mask.hasOwnProperty("scale") && Number(mask.scale) > 0.05) ? Number(mask.scale) : 1.0,
						"alphaBd": alphaOut,
						"shadeBd": shadeOut
					});
				}
				entry = {
					"key": cacheKey,
					"baseBd": baseBd,
					"scratchBd": new BitmapData(dw, dh, true, 0),
					"masks": bakedMasks
				};
				s_chowderCache[srcBd] = entry;
			}

			var bMasks:Array = entry.masks as Array;
			if (!bMasks || bMasks.length == 0) return false;

			var outBase:BitmapData = entry.baseBd as BitmapData;
			var scratch:BitmapData = entry.scratchBd as BitmapData;
			dstBd.lock();
			dstBd.copyPixels(outBase, outBase.rect, s_zeroPt);

			var paintedAny:Boolean = false;
			for (var bi:int = 0; bi < bMasks.length; bi++)
			{
				var bm:Object = bMasks[bi];
				var texEntry:Object = getTextureEntry(String(bm.image));
				if (!texEntry)
				{
					ensureLoaded(String(bm.image));
					continue;
				}
				var mirrorBd:BitmapData = getMirrorBitmapData(texEntry);
				if (!mirrorBd) continue;

				var texMax:Number = Number(texEntry.mirrorTileMax || (int(texEntry.w) > int(texEntry.h) ? int(texEntry.w) : int(texEntry.h)));
				var chowderBaseStep:Number = Math.max(1.0, texMax / 140.0);
				// Matrix maps mirrorBd pixels -> dstBd pixels: scale = (factor * scaleVal) / chowderBaseStep
				var drawScale:Number = (Number(factor) * Number(bm.scale)) / chowderBaseStep;
				s_chowderMat.identity();
				s_chowderMat.scale(drawScale, drawScale);
				s_chowderMat.translate(-screenOffsetX * Number(factor), -screenOffsetY * Number(factor));

				var g:Graphics = s_chowderShape.graphics;
				g.clear();
				g.beginBitmapFill(mirrorBd, s_chowderMat, true, false);
				g.drawRect(0, 0, dstBd.width, dstBd.height);
				g.endFill();

				scratch.fillRect(scratch.rect, 0);
				scratch.draw(s_chowderShape);
				if (bm.shaded && bm.shadeBd)
				{
					scratch.draw(bm.shadeBd as BitmapData, null, null, BlendMode.MULTIPLY);
				}
				dstBd.copyPixels(scratch, scratch.rect, s_zeroPt, bm.alphaBd as BitmapData, s_zeroPt, true);
				paintedAny = true;
			}
			var chBorderArgb:uint = resolveBorderArgb(paletteData);
			if (chBorderArgb != 0 && paintedAny)
			{
				if (!entry.borderBd || entry.borderArgb != chBorderArgb)
				{
					entry.borderBd = buildBorderOverlay(srcBd, factor, chBorderArgb);
					entry.borderArgb = chBorderArgb;
				}
				if (entry.borderBd)
				{
					dstBd.copyPixels(entry.borderBd as BitmapData, (entry.borderBd as BitmapData).rect, s_zeroPt, null, null, true);
				}
			}
			dstBd.unlock();
			return paintedAny;
		}

		private static function resolveBorderArgb(paletteData:Object):uint
		{
			if (!paletteData || !(paletteData.textureMasks is Array)) return 0;
			var arr:Array = paletteData.textureMasks as Array;
			var i:int = 0;
			while (i < arr.length)
			{
				var m:Object = arr[i];
				if (m && m.enabled !== false)
				{
					var b:String = String(m.border || "none").replace(/^\s+|\s+$/g, "").toLowerCase();
					if (b == "" || b == "none" || b == "off") { i++; continue; }
					if (b == "black") return 0xFF000000;
					if (b == "white") return 0xFFFFFFFF;
					if (b.indexOf("#") == 0 || b.indexOf("0x") == 0)
					{
						return 0xFF000000 | coerceRgb24(b);
					}
				}
				i++;
			}
			return 0;
		}

		/** Builds a 1px outer silhouette border overlay for Chowder C++ compositing. */
		private static function buildBorderOverlay(srcBd:BitmapData, factor:int, borderArgb:uint):BitmapData
		{
			var sw:int = srcBd.width;
			var sh:int = srcBd.height;
			var srcVec:Vector.<uint> = srcBd.getVector(srcBd.rect);
			var b1x:BitmapData = new BitmapData(sw, sh, true, 0);
			var bVec:Vector.<uint> = new Vector.<uint>(sw * sh, true);
			var y:int = 0;
			while (y < sh)
			{
				var rowOff:int = y * sw;
				var x:int = 0;
				while (x < sw)
				{
					var idx:int = rowOff + x;
					if (((srcVec[idx] >>> 24) & 0xFF) >= 10)
					{
						var isEdge:Boolean = (x == 0 || y == 0 || x == sw - 1 || y == sh - 1)
							|| (((srcVec[idx - 1] >>> 24) & 0xFF) < 10)
							|| (((srcVec[idx + 1] >>> 24) & 0xFF) < 10)
							|| (((srcVec[idx - sw] >>> 24) & 0xFF) < 10)
							|| (((srcVec[idx + sw] >>> 24) & 0xFF) < 10);
						if (isEdge)
						{
							bVec[idx] = borderArgb;
						}
					}
					x++;
				}
				y++;
			}
			b1x.setVector(b1x.rect, bVec);
			if (factor <= 1) return b1x;
			var out:BitmapData = new BitmapData(sw * factor, sh * factor, true, 0);
			var m:Matrix = new Matrix();
			m.scale(factor, factor);
			out.draw(b1x, m, null, null, null, false);
			b1x.dispose();
			return out;
		}

		public static function applyToBitmapData(targetBd:BitmapData, paletteData:Object, pristineBd:BitmapData = null, screenOffsetX:Number = 0, screenOffsetY:Number = 0, allowSwapped:Boolean = false):Boolean
		{
			if (!targetBd || !hasMasks(paletteData) || !PaletteDeep.isUsableBitmapData(targetBd))
			{
				return false;
			}
			var srcBd:BitmapData = (pristineBd && PaletteDeep.isUsableBitmapData(pristineBd) && pristineBd.width == targetBd.width && pristineBd.height == targetBd.height)
				? pristineBd
				: targetBd;
			if (hasChowder(paletteData))
			{
				return renderChowderFast(srcBd, targetBd, targetBd, 1, paletteData, maskSignature(paletteData), screenOffsetX, screenOffsetY, allowSwapped);
			}
			return renderMasksOnto(srcBd, targetBd, 1, paletteData, screenOffsetX, screenOffsetY, allowSwapped);
		}

		/**
		 * Produces a new `factor`-times upscaled BitmapData where untouched pixels (outlines/eyes)
		 * stay crisp nearest-neighbor pixel art and masked color-group pixels are sampled at full
		 * upscaled HD resolution from the source PNG/JPG.
		 */
		public static function buildHdMaskedBitmapData(pristineBd:BitmapData, flatSwappedBd:BitmapData, paletteData:Object, factor:int, screenOffsetX:Number = 0, screenOffsetY:Number = 0):BitmapData
		{
			if (!pristineBd || !flatSwappedBd || !PaletteDeep.isUsableBitmapData(pristineBd))
			{
				return null;
			}
			if (factor < 1) factor = 1;
			var outW:int = pristineBd.width * factor;
			var outH:int = pristineBd.height * factor;
			var outBd:BitmapData = new BitmapData(outW, outH, true, 0);
			if (factor == 1)
			{
				outBd.copyPixels(flatSwappedBd, flatSwappedBd.rect, s_zeroPt);
			}
			else
			{
				var m:Matrix = new Matrix();
				m.scale(factor, factor);
				outBd.draw(flatSwappedBd, m, null, null, null, false);
			}
			renderMasksOnto(pristineBd, outBd, factor, paletteData, screenOffsetX, screenOffsetY);
			return outBd;
		}

		private static function renderMasksOnto(srcBd:BitmapData, dstBd:BitmapData, factor:int, paletteData:Object, screenOffsetX:Number, screenOffsetY:Number, allowSwapped:Boolean = false):Boolean
		{
			var masks:Array = paletteData.textureMasks as Array;
			var bbox:Rectangle = srcBd.getColorBoundsRect(0xFF000000, 0x00000000, false);
			if (!bbox || bbox.width <= 0 || bbox.height <= 0)
			{
				return false;
			}

			var sw:int = srcBd.width;
			var dw:int = dstBd.width;
			var dstVec:Vector.<uint> = dstBd.getVector(dstBd.rect);
			var srcVec:Vector.<uint> = (srcBd === dstBd) ? dstVec : srcBd.getVector(srcBd.rect);
			var modified:Boolean = false;

			var bx:int = int(bbox.x);
			var by:int = int(bbox.y);
			var bw:int = int(bbox.width);
			var bh:int = int(bbox.height);
			var bxEnd:int = bx + bw;
			var byEnd:int = by + bh;
			var dbw:int = bw * factor;
			var dbh:int = bh * factor;

			var mi:int = 0;
			while (mi < masks.length)
			{
				var mask:Object = masks[mi];
				mi++;
				if (!mask || mask.enabled === false || !mask.image || !(mask.colors is Array) || (mask.colors as Array).length == 0)
				{
					continue;
				}
				var texEntry:Object = getTextureEntry(String(mask.image));
				if (!texEntry)
				{
					ensureLoaded(String(mask.image));
					continue;
				}
				var texVec:Vector.<uint> = texEntry.vec as Vector.<uint>;
				var texW:int = int(texEntry.w);
				var texH:int = int(texEntry.h);
				if (!texVec || texW <= 0 || texH <= 0)
				{
					continue;
				}

				var cols:Array = mask.colors as Array;
				var lumByRgb:Object = {};
				var minL:Number = 999.0;
				var maxL:Number = -1.0;
				var ci:int = 0;
				while (ci < cols.length)
				{
					var rgb24:uint = coerceRgb24(cols[ci]);
					var cr:int = (rgb24 >> 16) & 0xFF;
					var cg:int = (rgb24 >> 8) & 0xFF;
					var cb:int = rgb24 & 0xFF;
					var lum:Number = 0.299 * cr + 0.587 * cg + 0.114 * cb;
					lumByRgb[rgb24] = lum;
					if (lum < minL) minL = lum;
					if (lum > maxL) maxL = lum;
					ci++;
				}

				var shaded:Boolean = (String(mask.mode || "shaded").toLowerCase() != "flat");
				var shadeByRgb:Object = {};
				var span:Number = maxL - minL;
				for (var rgbKey:* in lumByRgb)
				{
					if (!shaded || span < 8.0)
					{
						shadeByRgb[rgbKey] = 1.0;
					}
					else
					{
						var norm:Number = (Number(lumByRgb[rgbKey]) - minL) / span;
						shadeByRgb[rgbKey] = 0.42 + 0.68 * norm;
					}
				}
				if (allowSwapped && (paletteData.colors is Array) && (paletteData.replacements is Array))
				{
					var pSrcArr:Array = paletteData.colors as Array;
					var pRepArr:Array = paletteData.replacements as Array;
					var pLen:int = pSrcArr.length < pRepArr.length ? pSrcArr.length : pRepArr.length;
					for (var ppi:int = 0; ppi < pLen; ppi++)
					{
						var pSrcRgb:uint = coerceRgb24(pSrcArr[ppi]);
						var pRepRgb:uint = coerceRgb24(pRepArr[ppi]);
						if (shadeByRgb[pSrcRgb] !== undefined && shadeByRgb[pRepRgb] === undefined)
						{
							shadeByRgb[pRepRgb] = shadeByRgb[pSrcRgb];
						}
					}
				}

				var isChowder:Boolean = (String(mask.motion || "sprite").toLowerCase() == "chowder");
				var fit:String = String(mask.fit || "cover").toLowerCase();
				var scaleVal:Number = (mask.hasOwnProperty("scale") && Number(mask.scale) > 0.05) ? Number(mask.scale) : 1.0;
				var insetFrac:Number = (mask.hasOwnProperty("inset") && Number(mask.inset) > 0 && Number(mask.inset) < 0.4) ? Number(mask.inset) : 0.0;
				var cropBiasX:Number = (mask.hasOwnProperty("cropBiasX") && !isNaN(Number(mask.cropBiasX))) ? Number(mask.cropBiasX) : 0.5;
				var cropBiasY:Number = (mask.hasOwnProperty("cropBiasY") && !isNaN(Number(mask.cropBiasY))) ? Number(mask.cropBiasY) : 0.5;

				var subX:Number = texW * insetFrac;
				var subY:Number = texH * insetFrac;
				var subW:Number = Math.max(1.0, texW * (1.0 - 2.0 * insetFrac));
				var subH:Number = Math.max(1.0, texH * (1.0 - 2.0 * insetFrac));

				var coverScale:Number = Math.max(Number(dbw) / subW, Number(dbh) / subH) * scaleVal;
				var visTexW:Number = Number(dbw) / coverScale;
				var visTexH:Number = Number(dbh) / coverScale;
				var panX:Number = (cropBiasX - 0.5) * subW;
				var panY:Number = (cropBiasY - 0.5) * subH;
				var startTexX:Number = subX + (subW - visTexW) * 0.5 + panX;
				var startTexY:Number = subY + (subH - visTexH) * 0.5 + panY;
				var useWrap:Boolean = (scaleVal < 1.0) || Math.abs(cropBiasX - 0.5) > 0.001 || Math.abs(cropBiasY - 0.5) > 0.001;
				var invFactor:Number = 1.0 / Number(factor);
				// Normalize Chowder so 1.0x zoom spans ~140 screen px per texture (readable Chowder scale instead of 512px)
				var chowderBaseStep:Number = Math.max(1.0, Number(texW > texH ? texW : texH) / 140.0);
				var chowderStep:Number = chowderBaseStep / scaleVal;

				var y:int = by;
				while (y < byEnd)
				{
					var srcRowOff:int = y * sw;
					var x:int = bx;
					while (x < bxEnd)
					{
						var sPix:uint = srcVec[srcRowOff + x];
						var sA:uint = (sPix >>> 24) & 0xFF;
						if (sA >= 10)
						{
							var sRgb:uint = sPix & 0xFFFFFF;
							var factorVal:* = shadeByRgb[sRgb];
							if (factorVal !== undefined)
							{
								var f:Number = shaded ? Number(factorVal) : 1.0;
								var sy:int = 0;
								while (sy < factor)
								{
									var dy:int = y * factor + sy;
									var dstRowOff:int = dy * dw;
									var ty:int;
									if (isChowder)
									{
										ty = mirrorWrap(int(Math.floor((screenOffsetY + Number(dy) * invFactor) * chowderStep)), texH);
									}
									else if (fit == "tile")
									{
										ty = int(Math.floor(Number((y - by) * factor + sy) / (scaleVal * factor))) % texH;
										if (ty < 0) ty += texH;
									}
									else
									{
										var rawTy:int = int(Math.floor(startTexY + (Number((y - by) * factor + sy) + 0.5) / coverScale));
										ty = useWrap ? mirrorWrap(rawTy, texH) : (rawTy < 0 ? 0 : (rawTy >= texH ? texH - 1 : rawTy));
									}
									var texRowOff:int = ty * texW;

									var sx:int = 0;
									while (sx < factor)
									{
										var dx:int = x * factor + sx;
										var tx:int;
										if (isChowder)
										{
											tx = mirrorWrap(int(Math.floor((screenOffsetX + Number(dx) * invFactor) * chowderStep)), texW);
										}
										else if (fit == "tile")
										{
											tx = int(Math.floor(Number((x - bx) * factor + sx) / (scaleVal * factor))) % texW;
											if (tx < 0) tx += texW;
										}
										else
										{
											var rawTx:int = int(Math.floor(startTexX + (Number((x - bx) * factor + sx) + 0.5) / coverScale));
											tx = useWrap ? mirrorWrap(rawTx, texW) : (rawTx < 0 ? 0 : (rawTx >= texW ? texW - 1 : rawTx));
										}
										var tPix:uint = texVec[texRowOff + tx];
										var tr:int = (tPix >> 16) & 0xFF;
										var tg:int = (tPix >> 8) & 0xFF;
										var tb:int = tPix & 0xFF;
										if (shaded)
										{
											tr = int(tr * f);
											tg = int(tg * f);
											tb = int(tb * f);
											if (tr > 255) tr = 255;
											if (tg > 255) tg = 255;
											if (tb > 255) tb = 255;
										}
										dstVec[dstRowOff + dx] = (sA << 24) | (uint(tr) << 16) | (uint(tg) << 8) | uint(tb);
										sx++;
									}
									sy++;
								}
								modified = true;
							}
						}
						x++;
					}
					y++;
				}
			}

			if (modified)
			{
				var borderArgb:uint = resolveBorderArgb(paletteData);
				if (borderArgb != 0)
				{
					var sh:int = srcBd.height;
					var ey:int = by;
					while (ey < byEnd)
					{
						var eRowOff:int = ey * sw;
						var ex:int = bx;
						while (ex < bxEnd)
						{
							var eIdx:int = eRowOff + ex;
							if (((srcVec[eIdx] >>> 24) & 0xFF) >= 10)
							{
								var onEdge:Boolean = (ex == 0 || ey == 0 || ex == sw - 1 || ey == sh - 1)
									|| (((srcVec[eIdx - 1] >>> 24) & 0xFF) < 10)
									|| (((srcVec[eIdx + 1] >>> 24) & 0xFF) < 10)
									|| (((srcVec[eIdx - sw] >>> 24) & 0xFF) < 10)
									|| (((srcVec[eIdx + sw] >>> 24) & 0xFF) < 10);
								if (onEdge)
								{
									var bsy:int = 0;
									while (bsy < factor)
									{
										var bRow:int = (ey * factor + bsy) * dw;
										var bsx:int = 0;
										while (bsx < factor)
										{
											dstVec[bRow + ex * factor + bsx] = borderArgb;
											bsx++;
										}
										bsy++;
									}
								}
							}
							ex++;
						}
						ey++;
					}
				}
				dstBd.setVector(dstBd.rect, dstVec);
			}
			return modified;
		}

		/**
		 * Walks a DisplayObject tree and applies `paletteData.textureMasks` to every Bitmap and
		 * Shape GraphicsBitmapFill.
		 * `allowHdOverlay`: only true for static 1-frame portraits (CSS / Costume Grid).
		 * In-game animated fighters/projectiles pass `false` so timeline animations NEVER break!
		 */
		public static function applyToTree(root:DisplayObject, paletteData:Object, depth:int = 16, cachedPaletteDict:Dictionary = null, allowHdOverlay:Boolean = true):int
		{
			if (!root || depth < 0)
			{
				return 0;
			}
			var active:Boolean = hasMasks(paletteData);
			var sig:String = active ? maskSignature(paletteData) : "";
			if (active && hasChowder(paletteData))
			{
				attachLiveLoop(root, paletteData, sig, false);
			}
			else
			{
				detachLiveLoop(root);
			}
			return walkTree(root, paletteData, active, sig, depth, cachedPaletteDict, allowHdOverlay, true);
		}

		/** Attaches a lightweight EXIT_FRAME watcher for multi-frame projectiles/effects/FS clips. */
		public static function attachProjectileWatcher(root:DisplayObject, paletteData:Object):void
		{
			if (!root || !hasMasks(paletteData))
			{
				return;
			}
			var sig:String = maskSignature(paletteData);
			walkTree(root, paletteData, true, sig, 12, null, false, true);
			attachLiveLoop(root, paletteData, sig, false, true);
		}

		private static function attachLiveLoop(root:DisplayObject, paletteData:Object, sig:String, allowHd:Boolean, isProjectile:Boolean = false):void
		{
			s_liveRoots[root] = { "pal": paletteData, "sig": sig, "allowHd": allowHd, "isProj": isProjectile, "tick": 0 };
			if (s_liveListeners[root])
			{
				return;
			}
			var onFrame:Function = function(e:Event):void
			{
				var info:Object = s_liveRoots[root];
				if (!info || !info.pal || !root.stage)
				{
					return;
				}
				info.tick = int(info.tick) + 1;
				// Throttle Chowder updates to 30Hz; never call slow readGraphicsData() on stance EXIT_FRAME!
				// For projectiles/effects/FS clips (isProj=true), scan Shape leaves so frame 2+ GraphicsBitmapFills get masked.
				if (!info.isProj && hasChowder(info.pal) && (int(info.tick) & 1) == 1)
				{
					return;
				}
				walkTree(root, info.pal, true, String(info.sig), 12, null, Boolean(info.allowHd), Boolean(info.isProj));
			};
			var onRemoved:Function = function(e:Event):void
			{
				detachLiveLoop(root);
			};
			s_liveListeners[root] = { "ef": onFrame, "rm": onRemoved };
			root.addEventListener(Event.EXIT_FRAME, onFrame, false, 0, true);
			root.addEventListener(Event.REMOVED_FROM_STAGE, onRemoved, false, 0, true);
		}

		private static function detachLiveLoop(root:DisplayObject):void
		{
			delete s_liveRoots[root];
			var rec:Object = s_liveListeners[root];
			if (rec)
			{
				try
				{
					root.removeEventListener(Event.EXIT_FRAME, rec.ef);
					root.removeEventListener(Event.REMOVED_FROM_STAGE, rec.rm);
				}
				catch (err:*)
				{
				}
				delete s_liveListeners[root];
			}
		}

		private static function walkTree(node:DisplayObject, paletteData:Object, active:Boolean, sig:String, depth:int, cachedDict:Dictionary, allowHdOverlay:Boolean, scanGraphics:Boolean, lastEngineDict:Dictionary = null):int
		{
			if (!node || depth < 0)
			{
				return 0;
			}
			var count:int = 0;
			if (node is MovieClip)
			{
				var mc:MovieClip = node as MovieClip;
				try
				{
					if (mc["__cachedPalette"] is Dictionary)
					{
						cachedDict = mc["__cachedPalette"] as Dictionary;
					}
					if (mc["__lastPal"] is Dictionary)
					{
						lastEngineDict = mc["__lastPal"] as Dictionary;
					}
				}
				catch (cdErr:*)
				{
				}
			}
			if (node is Bitmap)
			{
				var bmp:Bitmap = node as Bitmap;
				if (bmp.name == OVERLAY_NAME || bmp.name == "_unchangedOutline")
				{
					return 0;
				}
				if (bmp.bitmapData && PaletteDeep.isUsableBitmapData(bmp.bitmapData))
				{
					if (processBitmapNode(bmp, paletteData, active, sig, cachedDict, allowHdOverlay, lastEngineDict))
					{
						count++;
					}
				}
				return count;
			}
			if (node is Shape)
			{
				if (scanGraphics)
				{
					count += processGraphics((node as Shape).graphics, node, paletteData, active, sig, cachedDict, lastEngineDict);
				}
				return count;
			}
			var container:DisplayObjectContainer = node as DisplayObjectContainer;
			if (!container)
			{
				return count;
			}
			// Only scan Shape leaves for GraphicsBitmapFill (skipping readGraphicsData on MovieClip/Sprite containers avoids severe frame spikes!)
			// Prune any orphaned HD overlays (only when overlays could exist)
			if (allowHdOverlay || !active)
			{
				var pi:int = container.numChildren - 1;
				while (pi >= 0)
				{
					var childObj:DisplayObject = container.getChildAt(pi);
					if (childObj is Bitmap && childObj.name == OVERLAY_NAME)
					{
						var srcBmp:Bitmap = s_overlaySrcBmp[childObj] as Bitmap;
						if (!active || !wantsHd(paletteData) || !allowHdOverlay || !srcBmp || srcBmp.parent != container)
						{
							container.removeChildAt(pi);
							delete s_overlaySrcBmp[childObj];
							if (srcBmp && s_bmpOverlay[srcBmp] === childObj)
							{
								delete s_bmpOverlay[srcBmp];
							}
						}
					}
					pi--;
				}
			}
			var i:int = 0;
			while (i < container.numChildren)
			{
				count += walkTree(container.getChildAt(i), paletteData, active, sig, depth - 1, cachedDict, allowHdOverlay, scanGraphics, lastEngineDict);
				i++;
			}
			return count;
		}

		private static function getScreenPos(node:DisplayObject):Point
		{
			try
			{
				if (node && node.stage)
				{
					return node.localToGlobal(s_zeroPt);
				}
			}
			catch (err:*)
			{
			}
			return new Point(node ? node.x : 0, node ? node.y : 0);
		}

		private static function removeOverlayFor(bmp:Bitmap):void
		{
			var ov:Bitmap = s_bmpOverlay[bmp] as Bitmap;
			if (ov)
			{
				if (ov.parent)
				{
					try { ov.parent.removeChild(ov); } catch (rmErr:*) {}
				}
				delete s_bmpOverlay[bmp];
			}
		}

		private static function processBitmapNode(bmp:Bitmap, paletteData:Object, active:Boolean, sig:String, cachedDict:Dictionary, allowHdOverlay:Boolean, lastEngineDict:Dictionary = null):Boolean
		{
			var bd:BitmapData = bmp.bitmapData;
			if (!active)
			{
				removeOverlayFor(bmp);
				return processBitmapData(bd, paletteData, false, "", cachedDict, 0, 0, lastEngineDict);
			}

			var isChowder:Boolean = hasChowder(paletteData);
			var gPt:Point = isChowder ? getScreenPos(bmp) : s_zeroPt;
			// Quantize Chowder to 2px steps for smooth 30Hz updates with minimal redraws
			var offX:int = isChowder ? (int(Math.round(gPt.x * 0.5)) * 2) : 0;
			var offY:int = isChowder ? (int(Math.round(gPt.y * 0.5)) * 2) : 0;
			var posKey:String = isChowder ? (offX + "," + offY) : "";

			// Only allow HD overlays on static 1-frame containers (NEVER inside multi-frame timeline MovieClips!)
			var parentIsStatic:Boolean = Boolean(bmp.parent && (!(bmp.parent is MovieClip) || (bmp.parent as MovieClip).totalFrames <= 1));
			var hdFactor:int = (allowHdOverlay && parentIsStatic && !isChowder) ? computeHdFactor(bd.width, bd.height, paletteData) : 1;
			if (hdFactor > 1 && bmp.parent)
			{
				// Timeline-safe HD: NEVER touch bmp.scaleX/scaleY/visible!
				// Instead, clear bmp's 1x pixels to transparent (keeping pristine saved) and place an
				// AS3-owned HD overlay Bitmap right above bmp that mirrors bmp's live timeline transform.
				var pristineHd:BitmapData = (cachedDict && cachedDict[bd] is BitmapData) ? (cachedDict[bd] as BitmapData) : (s_pristine[bd] as BitmapData);
				if (!pristineHd)
				{
					try
					{
						pristineHd = bd.clone();
						s_pristine[bd] = pristineHd;
					}
					catch (clErr:*)
					{
						return false;
					}
				}

				var cached:Object = s_hdCache[bd];
				var hdBd:BitmapData = null;
				var changed:Boolean = false;
				if (cached && cached.sig === sig && (!isChowder || cached.posKey === posKey) && cached.bd && PaletteDeep.isUsableBitmapData(cached.bd as BitmapData))
				{
					hdBd = cached.bd as BitmapData;
				}
				else
				{
					// Build flat-swapped 1x source from pristine + flat colors (so outlines/other groups stay accurate)
					var flat1x:BitmapData = pristineHd.clone();
					if (paletteData.colors is Array && (paletteData.colors as Array).length > 0)
					{
						PaletteDeep.replacePaletteHelper(flat1x, { "colors": paletteData.colors, "replacements": paletteData.replacements }, false, pristineHd);
					}
					if (cached && cached.bd && PaletteDeep.isUsableBitmapData(cached.bd as BitmapData) && (cached.bd as BitmapData).width == pristineHd.width * hdFactor && (cached.bd as BitmapData).height == pristineHd.height * hdFactor)
					{
						hdBd = cached.bd as BitmapData;
						if (isChowder)
						{
							renderChowderFast(pristineHd, flat1x, hdBd, hdFactor, paletteData, sig, offX, offY);
						}
						else
						{
							var mReuse:Matrix = new Matrix();
							mReuse.scale(hdFactor, hdFactor);
							hdBd.fillRect(hdBd.rect, 0);
							hdBd.draw(flat1x, mReuse, null, null, null, false);
							renderMasksOnto(pristineHd, hdBd, hdFactor, paletteData, offX, offY);
						}
					}
					else
					{
						if (isChowder)
						{
							hdBd = new BitmapData(pristineHd.width * hdFactor, pristineHd.height * hdFactor, true, 0);
							renderChowderFast(pristineHd, flat1x, hdBd, hdFactor, paletteData, sig, offX, offY);
						}
						else
						{
							hdBd = buildHdMaskedBitmapData(pristineHd, flat1x, paletteData, hdFactor, offX, offY);
						}
						if (cached && cached.bd)
						{
							try { (cached.bd as BitmapData).dispose(); } catch (dErr:*) {}
						}
					}
					flat1x.dispose();
					if (!hdBd)
					{
						return false;
					}
					s_hdCache[bd] = { "sig": sig, "posKey": posKey, "bd": hdBd, "factor": hdFactor };
					changed = true;
				}

				// Clear underlying 1x timeline BitmapData to transparent (does NOT detach timeline!)
				if (s_lastPal[bd] !== paletteData || s_lastSig[bd] !== ("HD:" + sig))
				{
					bd.fillRect(bd.rect, 0);
					s_lastPal[bd] = paletteData;
					s_lastSig[bd] = "HD:" + sig;
				}

				var ov:Bitmap = s_bmpOverlay[bmp] as Bitmap;
				if (!ov)
				{
					ov = new Bitmap(hdBd);
					ov.name = OVERLAY_NAME;
					s_overlaySrcBmp[ov] = bmp;
					s_bmpOverlay[bmp] = ov;
				}
				else if (ov.bitmapData !== hdBd)
				{
					ov.bitmapData = hdBd;
				}
				ov.smoothing = bmp.smoothing;
				ov.x = bmp.x;
				ov.y = bmp.y;
				ov.scaleX = bmp.scaleX / Number(hdFactor);
				ov.scaleY = bmp.scaleY / Number(hdFactor);
				ov.rotation = bmp.rotation;
				ov.alpha = bmp.alpha;
				ov.visible = bmp.visible;

				var parentDoc:DisplayObjectContainer = bmp.parent;
				if (ov.parent != parentDoc)
				{
					var bmpIdx:int = parentDoc.getChildIndex(bmp);
					parentDoc.addChildAt(ov, bmpIdx + 1);
				}
				return changed;
			}

			// Native 1x pixel mode: remove any HD overlay first & restore if previously cleared by HD
			removeOverlayFor(bmp);
			if (s_lastSig[bd] && String(s_lastSig[bd]).indexOf("HD:") == 0)
			{
				var pr1:BitmapData = (cachedDict && cachedDict[bd] is BitmapData) ? (cachedDict[bd] as BitmapData) : (s_pristine[bd] as BitmapData);
				if (pr1 && PaletteDeep.isUsableBitmapData(pr1))
				{
					bd.copyPixels(pr1, pr1.rect, s_zeroPt);
				}
				delete s_lastPal[bd];
				delete s_lastSig[bd];
			}
			return processBitmapData(bd, paletteData, true, sig, cachedDict, offX, offY, lastEngineDict);
		}

		private static function allMaskTexturesLoaded(paletteData:Object):Boolean
		{
			if (!paletteData || !(paletteData.textureMasks is Array)) return true;
			var arr:Array = paletteData.textureMasks as Array;
			for (var i:int = 0; i < arr.length; i++)
			{
				var m:Object = arr[i];
				if (m && m.enabled !== false && m.image && !getTextureEntry(String(m.image)))
				{
					return false;
				}
			}
			return true;
		}

		private static function processGraphics(g:Graphics, node:DisplayObject, paletteData:Object, active:Boolean, sig:String, cachedDict:Dictionary, lastEngineDict:Dictionary = null):int
		{
			if (!g || !node)
			{
				return 0;
			}
			var count:int = 0;
			try
			{
				var cachedBds:* = s_shapeBds[node];
				if (cachedBds === false)
				{
					return 0;
				}
				var bds:Array = cachedBds as Array;
				if (!bds)
				{
					var data:Vector.<IGraphicsData> = g.readGraphicsData(false);
					if (!data || data.length == 0)
					{
						s_shapeBds[node] = false;
						return 0;
					}
					bds = [];
					var di:int = 0;
					while (di < data.length)
					{
						var bf:GraphicsBitmapFill = data[di] as GraphicsBitmapFill;
						if (bf && bf.bitmapData && PaletteDeep.isUsableBitmapData(bf.bitmapData))
						{
							bds.push(bf.bitmapData);
						}
						di++;
					}
					if (bds.length == 0)
					{
						s_shapeBds[node] = false;
						return 0;
					}
					s_shapeBds[node] = bds;
				}
				var isChowder:Boolean = active && hasChowder(paletteData);
				var gPt:Point = isChowder ? getScreenPos(node) : s_zeroPt;
				var offX:int = isChowder ? int(Math.round(gPt.x)) : 0;
				var offY:int = isChowder ? int(Math.round(gPt.y)) : 0;
				var i:int = 0;
				while (i < bds.length)
				{
					var bdItem:BitmapData = bds[i] as BitmapData;
					if (bdItem && PaletteDeep.isUsableBitmapData(bdItem))
					{
						if (processBitmapData(bdItem, paletteData, active, sig, cachedDict, offX, offY, lastEngineDict))
						{
							count++;
						}
					}
					i++;
				}
				// Note: Do NOT call g.clear() / g.drawGraphicsData(data) on timeline Shapes/MovieClips!
				// Mutating bf.bitmapData in-place via setVector updates the fill automatically,
				// whereas calling g.clear() marks the timeline graphics as AS3-owned and freezes animations.
			}
			catch (err:*)
			{
				lastError = String(err);
				PaletteDeep.note("[TextureMask] processGraphics err: " + err);
			}
			return count;
		}

		private static function processBitmapData(bd:BitmapData, paletteData:Object, active:Boolean, sig:String, cachedDict:Dictionary, offX:int, offY:int, lastEngineDict:Dictionary = null):Boolean
		{
			var pristine:BitmapData = null;
			var hasEngineCache:Boolean = false;
			if (cachedDict && cachedDict[bd] is BitmapData)
			{
				pristine = cachedDict[bd] as BitmapData;
				hasEngineCache = true;
			}
			if (!pristine)
			{
				pristine = s_pristine[bd] as BitmapData;
			}

			if (!active)
			{
				if (s_lastPal[bd])
				{
					if (!s_lastMiss[bd] && pristine && PaletteDeep.isUsableBitmapData(pristine))
					{
						try
						{
							bd.lock();
							bd.fillRect(bd.rect, 0);
							bd.draw(pristine);
							bd.unlock();
						}
						catch (restErr:*)
						{
						}
					}
					delete s_lastPal[bd];
					delete s_lastSig[bd];
					delete s_lastChowderPos[bd];
					delete s_lastEnginePal[bd];
					delete s_lastMiss[bd];
				}
				return false;
			}

			var isChowder:Boolean = hasChowder(paletteData);
			var posKey:String = isChowder ? (offX + "," + offY) : "";
			var curEnginePal:* = lastEngineDict ? lastEngineDict[bd] : undefined;
			if (s_lastPal[bd] === paletteData && s_lastSig[bd] === sig && s_lastEnginePal[bd] === curEnginePal && (s_lastMiss[bd] || !isChowder || s_lastChowderPos[bd] === posKey))
			{
				return false;
			}

			if (!pristine)
			{
				try
				{
					pristine = bd.clone();
					s_pristine[bd] = pristine;
				}
				catch (cloneErr:*)
				{
					pristine = null;
				}
			}

			// If the engine painted with cacheOriginal=false (e.g. finalsmash_cutin, FSCutscene holders),
			// allow matching the swapped replacement RGBs as well as the original base RGBs.
			var allowSwapped:Boolean = !hasEngineCache;
			var applied:Boolean = applyToBitmapData(bd, paletteData, pristine, offX, offY, allowSwapped);
			if (applied)
			{
				s_lastPal[bd] = paletteData;
				s_lastSig[bd] = sig;
				s_lastChowderPos[bd] = posKey;
				s_lastEnginePal[bd] = curEnginePal;
				delete s_lastMiss[bd];
			}
			else if (allMaskTexturesLoaded(paletteData))
			{
				// Cache non-matching effect bitmaps (beams, sparks, auras) so they are never re-scanned at 60fps!
				s_lastPal[bd] = paletteData;
				s_lastSig[bd] = sig;
				s_lastChowderPos[bd] = posKey;
				s_lastEnginePal[bd] = curEnginePal;
				s_lastMiss[bd] = true;
			}
			return applied;
		}

		public static function getCharacterPalette(character:*):Object
		{
			if (!character) return null;
			return s_charPalettes[character];
		}

		public static function getCharacterPalettePA(character:*):Object
		{
			if (!character) return null;
			return s_charPalettesPA[character] || s_charPalettes[character];
		}

		/** Convenience hook for AFTER_STANCE_PAINT: paints stance, KO overlays, reflection, and HUD head. */
		public static function applyToCharacter(character:*, paletteSwap:Object, paletteSwapPA:Object):void
		{
			if (!character)
			{
				return;
			}
			var hasBody:Boolean = hasMasks(paletteSwap);
			var hasPA:Boolean = hasMasks(paletteSwapPA);
			var hadBody:Boolean = Boolean(s_charPalettes[character]);
			var hadPA:Boolean = Boolean(s_charPalettesPA[character]);
			if (!hasBody && !hasPA && !hadBody && !hadPA)
			{
				return;
			}
			if (hasBody)
			{
				s_charPalettes[character] = paletteSwap;
			}
			else
			{
				delete s_charPalettes[character];
			}
			if (hasPA)
			{
				s_charPalettesPA[character] = paletteSwapPA;
			}
			else
			{
				delete s_charPalettesPA[character];
			}
			var rootMc:DisplayObject = null;
			try
			{
				if (character.MC)
				{
					rootMc = character.MC as DisplayObject;
				}
			}
			catch (mcErr:*)
			{
			}
			if (!rootMc)
			{
				try
				{
					var sprite:* = character.m_sprite;
					rootMc = sprite as DisplayObject;
				}
				catch (stErr:*)
				{
				}
			}
			if (rootMc)
			{
				// Never use HD overlays on animated character stance (keeps Flash timeline 100% intact!)
				// Walk MC root so both stance and any sibling Final Smash clips get masked.
				applyToTree(rootMc, paletteSwap, 16, null, false);
			}
			if (hasBody)
			{
				try
				{
					var starMc:DisplayObject = character.StarKOMC as DisplayObject;
					if (starMc && starMc.parent)
					{
						attachProjectileWatcher(starMc, paletteSwap);
					}
				}
				catch (starErr:*)
				{
				}
				try
				{
					var screenHolder:DisplayObjectContainer = character.ScreenKOHolder as DisplayObjectContainer;
					if (screenHolder && screenHolder.numChildren > 0 && screenHolder.stage)
					{
						attachProjectileWatcher(screenHolder, paletteSwap);
					}
				}
				catch (scrErr:*)
				{
				}
			}
			if (hasPA || hasBody)
			{
				try
				{
					var box:* = character.HealthBox;
					if (box)
					{
						var head:DisplayObject = box.charHead as DisplayObject;
						if (head)
						{
							applyToTree(head, hasPA ? paletteSwapPA : paletteSwap, 10, null, false);
						}
						var stockPal:Object = hasBody ? paletteSwap : paletteSwapPA;
						var boxDoc:DisplayObjectContainer = box as DisplayObjectContainer;
						if (boxDoc)
						{
							var singleStock:DisplayObject = boxDoc.getChildByName("stockiconsingle");
							if (singleStock)
							{
								applyToTree(singleStock, stockPal, 8, null, false);
							}
							var si:int = 0;
							while (si < 10)
							{
								var sIcon:DisplayObject = boxDoc.getChildByName("stockicon" + si);
								if (sIcon)
								{
									applyToTree(sIcon, stockPal, 8, null, false);
								}
								si++;
							}
						}
					}
				}
				catch (hudErr:*)
				{
				}
			}
		}
	}
}
