package com.sbxmod.paletteMaker
{
	import com.adobe.images.PNGEncoder;
	import com.mcleodgaming.ssf2.util.TextureMaskRuntime;
	import flash.desktop.Clipboard;
	import flash.desktop.ClipboardFormats;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.Loader;
	import flash.events.Event;
	import flash.events.FileListEvent;
	import flash.events.IOErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.net.FileFilter;
	import flash.net.FileReference;
	import flash.system.LoaderContext;
	import flash.utils.ByteArray;
	import flash.utils.Endian;

	import ssf2mm.shared.JsonFile;

	/**
	 * Color sheet PNG I/O (pixel-perfect).
	 *
	 * Layout top → bottom:
	 *   [ portrait LEFT | unique sprites packed in rows to the RIGHT ]
	 *   [ last row: 1×1 applied costume colors, left → right ]
	 *
	 * No MAGIC / reserved colors. Any PNG with a bottom palette row can be read.
	 * Sheet width = max(artWidth, paletteCount). Art is cropped before the palette row.
	 */
	public class ColorSheetIO
	{
		private static const MAX_RASTER_SIDE:int = 1024;

		private static var s_fileRef:FileReference;
		private static var s_onImport:Function;
		private static var s_loader:Loader;
		/** Multi-PNG import: onComplete(Array of { name:String, bitmapData:BitmapData }). */
		private static var s_onImportMulti:Function;
		private static var s_browseFile:File;
		private static var s_multiQueue:Array;
		private static var s_multiIndex:int;
		private static var s_multiResults:Array;
		private static var s_multiCurrentBytes:ByteArray;

		/** Dedupe by RGB (first wins). Keeps full ARGB of the first occurrence. */
		public static function dedupeRgb(colors:Array):Array
		{
			var out:Array = [];
			var seen:Object = {};
			var i:int;
			var c:uint;
			var key:String;
			if (!colors)
			{
				return out;
			};
			i = 0;
			while (i < colors.length)
			{
				c = uint(colors[i]);
				key = String(c & 0x00FFFFFF);
				if (!seen[key])
				{
					seen[key] = true;
					if (((c >> 24) & 0xFF) == 0)
					{
						c = 0xFF000000 | (c & 0x00FFFFFF);
					};
					out.push(c);
				};
				i++;
			};
			return out;
		}

		/** Align replacements to RGB-deduped bases (first replacement wins per RGB). */
		public static function alignAppliedColors(bases:Array, replacements:Array):Array
		{
			var cleanBases:Array = dedupeRgb(bases);
			if (!bases || !replacements || bases.length != replacements.length)
			{
				return cleanBases.concat();
			};
			return alignReplacementsAfterDedupe(bases, replacements, cleanBases);
		}

		/** Crop transparent padding from a bitmap (returns clone; may be 1×1). */
		public static function cropOpaque(bd:BitmapData):BitmapData
		{
			var bounds:Rectangle;
			var out:BitmapData;
			if (!bd)
			{
				return new BitmapData(1, 1, true, 0);
			};
			bounds = bd.getColorBoundsRect(0xFF000000, 0x00000000, false);
			if (bounds.width < 1 || bounds.height < 1)
			{
				return new BitmapData(1, 1, true, 0);
			};
			out = new BitmapData(int(bounds.width), int(bounds.height), true, 0x00000000);
			out.copyPixels(bd, bounds, new Point(0, 0));
			return out;
		}

		/**
		 * Build sheet: cropped art + one bottom row of applied colors (1×1 each).
		 * @param appliedColors colors currently on the costume (replacements), stable order.
		 */
		public static function buildSheet(artBd:BitmapData, appliedColors:Array):BitmapData
		{
			var n:int;
			var i:int;
			var art:BitmapData;
			var artW:int;
			var artH:int;
			var sheetW:int;
			var sheetH:int;
			var out:BitmapData;
			var c:uint;
			var colors:Array;
			colors = [];
			i = 0;
			while (appliedColors && i < appliedColors.length)
			{
				c = uint(appliedColors[i]);
				if (((c >> 24) & 0xFF) == 0 && (c & 0x00FFFFFF) != 0)
				{
					c = 0xFF000000 | (c & 0x00FFFFFF);
				};
				colors.push(c);
				i++;
			};
			n = colors.length;
			if (n <= 0)
			{
				return null;
			};
			art = artBd ? cropOpaque(artBd) : new BitmapData(1, 1, true, 0);
			artW = art.width;
			artH = art.height;
			sheetW = Math.max(artW, n);
			sheetH = artH + 1;
			out = new BitmapData(sheetW, sheetH, true, 0x00000000);
			out.copyPixels(art, art.rect, new Point(0, 0));
			if (art != artBd)
			{
				art.dispose();
			};
			i = 0;
			while (i < n)
			{
				out.setPixel32(i, artH, uint(colors[i]));
				i++;
			};
			return out;
		}

		private static function alignReplacementsAfterDedupe(bases:Array, replacements:Array, cleanBases:Array):Array
		{
			var map:Object = {};
			var i:int;
			var out:Array = [];
			var c:uint;
			i = 0;
			while (i < bases.length && i < replacements.length)
			{
				c = uint(bases[i]);
				if (!map.hasOwnProperty(String(c & 0x00FFFFFF)))
				{
					map[String(c & 0x00FFFFFF)] = uint(replacements[i]);
				};
				i++;
			};
			i = 0;
			while (i < cleanBases.length)
			{
				c = uint(cleanBases[i]);
				out.push(map.hasOwnProperty(String(c & 0x00FFFFFF))
					? uint(map[String(c & 0x00FFFFFF)])
					: c);
				i++;
			};
			return out;
		}

		/**
		 * Read bottom palette row: opaque pixels left → right until first fully transparent.
		 * Returns { colors:Array } or null.
		 */
		public static function readPaletteStrip(bd:BitmapData):Object
		{
			var i:int;
			var y:int;
			var c:uint;
			var colors:Array;
			if (!bd || bd.height < 2 || bd.width < 1)
			{
				return null;
			};
			y = bd.height - 1;
			colors = [];
			i = 0;
			while (i < bd.width)
			{
				c = uint(bd.getPixel32(i, y));
				if (((c >> 24) & 0xFF) == 0)
				{
					break;
				};
				colors.push(c);
				i++;
			};
			if (colors.length == 0)
			{
				return null;
			};
			return { "colors": colors };
		}

		/**
		 * Portrait on the left; remaining parts packed in rows to the right.
		 * parts[0] = portrait (optional), parts[1..] = unique sprites.
		 * Keeps every unique the UI already selected (incl. large transform forms
		 * like Giga Bowser) — do not size-filter uniques here.
		 */
		public static function composePortraitUniqueLayout(parts:Array, gap:int = 4):BitmapData
		{
			var slices:Array;
			var portrait:BitmapData = null;
			var uniques:Array = [];
			var i:int;
			var slice:BitmapData;
			var packW:int;
			var packed:BitmapData;
			var out:BitmapData;
			var uniqueX:int;
			var sheetW:int;
			var sheetH:int;
			slices = rasterizeParts(parts);
			if (slices.length == 0)
			{
				return new BitmapData(1, 1, true, 0);
			};
			portrait = slices[0] as BitmapData;
			i = 1;
			while (i < slices.length)
			{
				slice = slices[i] as BitmapData;
				if (slice)
				{
					uniques.push(slice);
				};
				i++;
			};
			if (uniques.length == 0)
			{
				return portrait ? cropOpaque(portrait) : new BitmapData(1, 1, true, 0);
			};
			packW = Math.max(280, portrait ? portrait.width : 280);
			packed = packRows(uniques, packW, gap);
			if (!portrait)
			{
				return packed;
			};
			uniqueX = portrait.width + gap;
			sheetW = uniqueX + packed.width;
			sheetH = Math.max(portrait.height, packed.height);
			out = new BitmapData(sheetW, sheetH, true, 0x00000000);
			out.copyPixels(portrait, portrait.rect, new Point(0, 0));
			out.copyPixels(packed, packed.rect, new Point(uniqueX, 0));
			portrait.dispose();
			packed.dispose();
			return cropOpaque(out);
		}

		private static function rasterizeParts(parts:Array):Array
		{
			var i:int;
			var disp:DisplayObject;
			var bounds:Rectangle;
			var slices:Array = [];
			var cropped:BitmapData;
			var m:Matrix;
			var tmp:BitmapData;
			var tw:int;
			var th:int;
			var scale:Number;
			if (!parts)
			{
				return slices;
			};
			i = 0;
			while (i < parts.length)
			{
				disp = parts[i] as DisplayObject;
				if (!disp)
				{
					i++;
					continue;
				};
				bounds = disp.getBounds(disp);
				if (bounds.width < 1 || bounds.height < 1)
				{
					i++;
					continue;
				};
				tw = Math.ceil(bounds.width);
				th = Math.ceil(bounds.height);
				scale = 1;
				if (tw > MAX_RASTER_SIDE || th > MAX_RASTER_SIDE)
				{
					scale = Math.min(Number(MAX_RASTER_SIDE) / tw, Number(MAX_RASTER_SIDE) / th);
					tw = Math.max(1, Math.ceil(tw * scale));
					th = Math.max(1, Math.ceil(th * scale));
				};
				tmp = new BitmapData(tw, th, true, 0x00000000);
				m = new Matrix();
				m.translate(-bounds.x, -bounds.y);
				if (scale != 1)
				{
					m.scale(scale, scale);
				};
				tmp.draw(disp, m, null, null, null, false);
				cropped = cropOpaque(tmp);
				tmp.dispose();
				if (cropped.width > 1 || cropped.height > 1
					|| ((cropped.getPixel32(0, 0) >> 24) & 0xFF) != 0)
				{
					slices.push(cropped);
				}
				else
				{
					cropped.dispose();
				};
				i++;
			};
			return slices;
		}

		/** Pack bitmaps left→right, wrapping at maxRowW. Disposes input slices. */
		private static function packRows(slices:Array, maxRowW:int, gap:int):BitmapData
		{
			var i:int;
			var slice:BitmapData;
			var rows:Array = [];
			var row:Array = [];
			var rowW:int = 0;
			var need:int;
			var totalW:int = 1;
			var totalH:int = 0;
			var out:BitmapData;
			var x:int;
			var y:int;
			var rh:int;
			var r:int;
			var j:int;
			if (!slices || slices.length == 0)
			{
				return new BitmapData(1, 1, true, 0);
			};
			if (maxRowW < 1)
			{
				maxRowW = 1;
			};
			i = 0;
			while (i < slices.length)
			{
				slice = slices[i] as BitmapData;
				need = (row.length == 0) ? slice.width : (slice.width + gap);
				if (row.length > 0 && (rowW + need) > maxRowW)
				{
					rows.push(row);
					row = [slice];
					rowW = slice.width;
				}
				else
				{
					row.push(slice);
					rowW += need;
				};
				i++;
			};
			if (row.length > 0)
			{
				rows.push(row);
			};
			r = 0;
			while (r < rows.length)
			{
				row = rows[r] as Array;
				rowW = 0;
				rh = 0;
				j = 0;
				while (j < row.length)
				{
					slice = row[j] as BitmapData;
					rowW += slice.width + (j > 0 ? gap : 0);
					if (slice.height > rh)
					{
						rh = slice.height;
					};
					j++;
				};
				if (rowW > totalW)
				{
					totalW = rowW;
				};
				totalH += rh + (r < rows.length - 1 ? gap : 0);
				r++;
			};
			out = new BitmapData(totalW, Math.max(1, totalH), true, 0x00000000);
			y = 0;
			r = 0;
			while (r < rows.length)
			{
				row = rows[r] as Array;
				x = 0;
				rh = 0;
				j = 0;
				while (j < row.length)
				{
					slice = row[j] as BitmapData;
					if (slice.height > rh)
					{
						rh = slice.height;
					};
					j++;
				};
				j = 0;
				while (j < row.length)
				{
					slice = row[j] as BitmapData;
					out.copyPixels(slice, slice.rect, new Point(x, y));
					x += slice.width + gap;
					slice.dispose();
					j++;
				};
				y += rh + (r < rows.length - 1 ? gap : 0);
				r++;
			};
			return cropOpaque(out);
		}

		public static function exportPng(bd:BitmapData, defaultName:String):void
		{
			var bytes:ByteArray;
			if (!bd)
			{
				return;
			};
			bytes = PNGEncoder.encode(bd);
			clearFileRef();
			s_fileRef = new FileReference();
			s_fileRef.save(bytes, defaultName ? defaultName : "colorsheet.png");
		}

		/** Write PNG bytes directly to a File (batch regenerate). */
		public static function writePngFile(bd:BitmapData, file:File):Boolean
		{
			if (!bd || !file)
			{
				return false;
			};
			try
			{
				return JsonFile.writeBytes(file, PNGEncoder.encode(bd));
			}
			catch (err:Error)
			{
			};
			return false;
		}

		/**
		 * Browse for one or more PNGs (AIR multi-select).
		 * onComplete(items:Array) where each item is { name:String, bitmapData:BitmapData }.
		 * name is the file's name (with extension). Cancel / empty → callback not called.
		 */
		public static function importPngs(onComplete:Function):void
		{
			clearMultiImport();
			s_onImportMulti = onComplete;
			s_browseFile = new File();
			s_browseFile.addEventListener(FileListEvent.SELECT_MULTIPLE, onImportMultiSelected);
			s_browseFile.addEventListener(Event.CANCEL, onImportMultiCancel);
			try
			{
				Ssf2.MultiplayerManager.notify("Select color sheet PNG(s)…");
			}
			catch (ignore:Error)
			{
			};
			try
			{
				var upCls:* = Ssf2.cls("com.masterwex.ane.upscaler.Upscaler");
				if (upCls && upCls.isActive()) upCls.stop();
			}
			catch (ignoreUp:*) {}
			try
			{
				var st:* = (Ssf2.Main && Ssf2.Main.Root) ? Ssf2.Main.Root.stage : null;
				if (st && st.displayState != "normal") st.displayState = "normal";
			}
			catch (ignoreFs:*) {}
			try
			{
				s_browseFile.browseForOpenMultiple("Select Color Sheet PNGs", [new FileFilter("Color Sheet PNG", "*.png")]);
			}
			catch (err:Error)
			{
				failMultiImport(err.message);
			};
		}

		/** Filename without path or extension (e.g. "Fire Mario.png" → "Fire Mario"). */
		public static function basenameNoExtension(filename:String):String
		{
			var name:String;
			var slash:int;
			var dot:int;
			if (!filename)
			{
				return "";
			};
			name = filename;
			slash = Math.max(name.lastIndexOf("/"), name.lastIndexOf("\\"));
			if (slash >= 0)
			{
				name = name.substring(slash + 1);
			};
			dot = name.lastIndexOf(".");
			if (dot > 0)
			{
				name = name.substring(0, dot);
			};
			name = name.replace(new RegExp("^\\s+|\\s+$", "g"), "");
			return name;
		}

		private static function onImportSelected(e:Event):void
		{
			s_fileRef.removeEventListener(Event.SELECT, onImportSelected);
			s_fileRef.addEventListener(Event.COMPLETE, onImportLoaded);
			s_fileRef.load();
		}

		private static function onImportLoaded(e:Event):void
		{
			var bytes:ByteArray;
			var ctx:LoaderContext;
			s_fileRef.removeEventListener(Event.COMPLETE, onImportLoaded);
			bytes = s_fileRef.data;
			if (!bytes || bytes.length == 0)
			{
				failImport("Empty file");
				return;
			};
			s_loader = new Loader();
			s_loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onImportDecoded);
			s_loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, onImportIoError);
			ctx = new LoaderContext();
			ctx.checkPolicyFile = false;
			s_loader.loadBytes(bytes, ctx);
		}

		private static function onImportDecoded(e:Event):void
		{
			var bmp:Bitmap;
			var bd:BitmapData;
			var cb:Function;
			try
			{
				s_loader.contentLoaderInfo.removeEventListener(Event.COMPLETE, onImportDecoded);
				bmp = s_loader.content as Bitmap;
				if (!bmp || !bmp.bitmapData)
				{
					failImport("Not a bitmap");
					return;
				};
				bd = bmp.bitmapData.clone();
				cb = s_onImport;
				s_onImport = null;
				if (cb != null)
				{
					cb(bd);
				};
			}
			catch (err:Error)
			{
				failImport(err.message);
			};
			s_loader = null;
		}

		private static function onImportCancel(e:Event):void
		{
			clearFileRef();
			s_onImport = null;
		}

		private static function onImportIoError(e:Event):void
		{
			failImport("IO error");
		}

		private static function onImportMultiSelected(e:FileListEvent):void
		{
			var files:Array;
			cleanupBrowseFile();
			files = e.files as Array;
			if (!files || files.length == 0)
			{
				try
				{
					Ssf2.MultiplayerManager.notify("No color sheets selected");
				}
				catch (ignore:Error)
				{
				};
				s_onImportMulti = null;
				return;
			};
			s_multiQueue = files.concat();
			s_multiIndex = 0;
			s_multiResults = [];
			decodeNextMultiFile();
		}

		private static function onImportMultiCancel(e:Event):void
		{
			clearMultiImport();
		}

		private static function decodeNextMultiFile():void
		{
			var file:File;
			var stream:FileStream;
			var bytes:ByteArray;
			var ctx:LoaderContext;
			if (!s_multiQueue || s_multiIndex >= s_multiQueue.length)
			{
				finishMultiImport();
				return;
			};
			file = s_multiQueue[s_multiIndex] as File;
			if (!file)
			{
				s_multiIndex++;
				decodeNextMultiFile();
				return;
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes);
				stream.close();
			}
			catch (err:Error)
			{
				failMultiImport("Read failed: " + file.name);
				return;
			};
			if (!bytes || bytes.length == 0)
			{
				failMultiImport("Empty file: " + file.name);
				return;
			};
			s_multiCurrentBytes = bytes;
			s_loader = new Loader();
			s_loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onMultiDecoded);
			s_loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, onMultiDecodeIoError);
			ctx = new LoaderContext();
			ctx.checkPolicyFile = false;
			s_loader.loadBytes(bytes, ctx);
		}

		private static function onMultiDecoded(e:Event):void
		{
			var bmp:Bitmap;
			var bd:BitmapData;
			var file:File;
			var name:String;
			try
			{
				if (s_loader)
				{
					s_loader.contentLoaderInfo.removeEventListener(Event.COMPLETE, onMultiDecoded);
					s_loader.contentLoaderInfo.removeEventListener(IOErrorEvent.IO_ERROR, onMultiDecodeIoError);
				};
				bmp = s_loader.content as Bitmap;
				file = s_multiQueue[s_multiIndex] as File;
				name = file ? file.name : ("sheet_" + s_multiIndex);
				if (!bmp || !bmp.bitmapData)
				{
					failMultiImport("Not a bitmap: " + name);
					return;
				};
				bd = bmp.bitmapData.clone();
				s_multiResults.push({ "name": name, "bitmapData": bd, "rawBytes": s_multiCurrentBytes });
				s_multiCurrentBytes = null;
			}
			catch (err:Error)
			{
				failMultiImport(err.message);
				return;
			};
			s_loader = null;
			s_multiIndex++;
			decodeNextMultiFile();
		}

		private static function onMultiDecodeIoError(e:Event):void
		{
			var file:File = (s_multiQueue && s_multiIndex < s_multiQueue.length)
				? (s_multiQueue[s_multiIndex] as File) : null;
			failMultiImport("Decode failed" + (file ? (": " + file.name) : ""));
		}

		private static function finishMultiImport():void
		{
			var cb:Function = s_onImportMulti;
			var results:Array = s_multiResults;
			s_onImportMulti = null;
			s_multiQueue = null;
			s_multiResults = null;
			s_multiIndex = 0;
			s_loader = null;
			if (cb != null && results && results.length > 0)
			{
				cb(results);
			};
		}

		private static function failImport(msg:String):void
		{
			try
			{
				Ssf2.MultiplayerManager.notify("Color sheet import failed: " + msg);
			}
			catch (ignore:Error)
			{
			};
			s_onImport = null;
			clearFileRef();
		}

		private static function failMultiImport(msg:String):void
		{
			var item:Object;
			try
			{
				Ssf2.MultiplayerManager.notify("Color sheet import failed: " + msg);
			}
			catch (ignore:Error)
			{
			};
			if (s_multiResults)
			{
				for each (item in s_multiResults)
				{
					if (item && item.bitmapData is BitmapData)
					{
						try
						{
							(item.bitmapData as BitmapData).dispose();
						}
						catch (ignore2:Error)
						{
						};
					};
				};
			};
			clearMultiImport();
		}

		private static function clearFileRef():void
		{
			if (s_fileRef)
			{
				try
				{
					s_fileRef.removeEventListener(Event.SELECT, onImportSelected);
					s_fileRef.removeEventListener(Event.CANCEL, onImportCancel);
					s_fileRef.removeEventListener(IOErrorEvent.IO_ERROR, onImportIoError);
					s_fileRef.removeEventListener(Event.COMPLETE, onImportLoaded);
				}
				catch (ignore:Error)
				{
				};
			};
			s_fileRef = null;
		}

		private static function cleanupBrowseFile():void
		{
			if (s_browseFile)
			{
				try
				{
					s_browseFile.removeEventListener(FileListEvent.SELECT_MULTIPLE, onImportMultiSelected);
					s_browseFile.removeEventListener(Event.CANCEL, onImportMultiCancel);
				}
				catch (ignore:Error)
				{
				};
			};
			s_browseFile = null;
		}

		private static function clearMultiImport():void
		{
			cleanupBrowseFile();
			if (s_loader)
			{
				try
				{
					s_loader.contentLoaderInfo.removeEventListener(Event.COMPLETE, onMultiDecoded);
					s_loader.contentLoaderInfo.removeEventListener(IOErrorEvent.IO_ERROR, onMultiDecodeIoError);
				}
				catch (ignore:Error)
				{
				};
			};
			s_loader = null;
			s_onImportMulti = null;
			s_multiQueue = null;
			s_multiResults = null;
			s_multiIndex = 0;
		}

		// =========================================================
		// PNG tEXt CHUNK EMBEDDING (SSF2Costume) + CLIPBOARD + BATCH
		// =========================================================

		private static var s_crcTable:Array = null;

		private static function crc32Bytes(buf:ByteArray, offset:int, len:int):uint
		{
			if (!s_crcTable)
			{
				s_crcTable = [];
				for (var n:int = 0; n < 256; n++)
				{
					var c:uint = uint(n);
					for (var k:int = 0; k < 8; k++)
					{
						c = ((c & 1) != 0) ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
					};
					s_crcTable[n] = c;
				};
			};
			var crc:uint = 0xFFFFFFFF;
			for (var i:int = 0; i < len; i++)
			{
				var b:uint = buf[offset + i];
				crc = uint(s_crcTable[(crc ^ b) & 0xFF]) ^ (crc >>> 8);
			};
			return (crc ^ 0xFFFFFFFF) >>> 0;
		}

		private static const B64_CHARS:String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

		public static function base64Encode(data:ByteArray):String
		{
			if (!data || data.length == 0) return "";
			var out:Array = [];
			var len:int = data.length;
			var i:int = 0;
			while (i < len)
			{
				var b0:int = data[i++] & 0xFF;
				var has1:Boolean = i < len;
				var b1:int = has1 ? (data[i++] & 0xFF) : 0;
				var has2:Boolean = i < len;
				var b2:int = has2 ? (data[i++] & 0xFF) : 0;
				var triple:int = (b0 << 16) | (b1 << 8) | b2;
				out.push(
					B64_CHARS.charAt((triple >> 18) & 0x3F),
					B64_CHARS.charAt((triple >> 12) & 0x3F),
					has1 ? B64_CHARS.charAt((triple >> 6) & 0x3F) : "=",
					has2 ? B64_CHARS.charAt(triple & 0x3F) : "="
				);
			};
			return out.join("");
		}

		public static function base64Decode(str:String):ByteArray
		{
			var out:ByteArray = new ByteArray();
			if (!str || str.length == 0) return out;
			var lut:Array = [];
			for (var li:int = 0; li < 128; li++) lut[li] = -1;
			for (var ci:int = 0; ci < B64_CHARS.length; ci++) lut[B64_CHARS.charCodeAt(ci)] = ci;
			var buf:int = 0;
			var bits:int = 0;
			for (var i:int = 0; i < str.length; i++)
			{
				var code:int = str.charCodeAt(i);
				if (code == 61) break; // '='
				if (code >= 128) continue;
				var val:int = int(lut[code]);
				if (val < 0) continue;
				buf = (buf << 6) | val;
				bits += 6;
				if (bits >= 8)
				{
					bits -= 8;
					out.writeByte((buf >> bits) & 0xFF);
				};
			};
			out.position = 0;
			return out;
		}

		/**
		 * Appends a visual 56px Mask Thumbnail strip right above the bottom 1px palette row
		 * so anyone viewing the Color Sheet PNG immediately sees every mask image used.
		 */
		public static function appendMaskStrip(sheetBd:BitmapData, masks:Array):BitmapData
		{
			if (!sheetBd || !masks || masks.length == 0) return sheetBd;
			var thumbs:Array = [];
			var seen:Object = {};
			for (var i:int = 0; i < masks.length; i++)
			{
				var m:Object = masks[i];
				if (!m || m.enabled === false || !m.image) continue;
				var key:String = String(m.image).toLowerCase();
				if (seen[key]) continue;
				var entry:Object = TextureMaskRuntime.getTextureEntry(String(m.image));
				if (entry && entry.bd)
				{
					seen[key] = true;
					thumbs.push(entry.bd as BitmapData);
				};
			};
			if (thumbs.length == 0) return sheetBd;

			var tileSz:int = 56;
			var gap:int = 4;
			var stripW:int = thumbs.length * tileSz + (thumbs.length - 1) * gap;
			var artH:int = Math.max(1, sheetBd.height - 1);
			var newW:int = Math.max(sheetBd.width, stripW);
			var newH:int = artH + gap + tileSz + 1;
			var out:BitmapData = new BitmapData(newW, newH, true, 0x00000000);
			// Copy art above bottom palette row
			out.copyPixels(sheetBd, new Rectangle(0, 0, sheetBd.width, artH), new Point(0, 0));
			// Draw mask thumbnails in the strip above the bottom 1px palette row
			var stripY:int = artH + gap;
			for (var ti:int = 0; ti < thumbs.length; ti++)
			{
				var tbd:BitmapData = thumbs[ti] as BitmapData;
				var tx:int = ti * (tileSz + gap);
				// Subtle dark frame + 1px border
				out.fillRect(new Rectangle(tx, stripY, tileSz, tileSz), 0xFF141820);
				var scale:Number = Math.min(Number(tileSz - 2) / tbd.width, Number(tileSz - 2) / tbd.height);
				var drawW:int = Math.max(1, int(Math.round(tbd.width * scale)));
				var drawH:int = Math.max(1, int(Math.round(tbd.height * scale)));
				var mat:Matrix = new Matrix();
				mat.scale(Number(drawW) / tbd.width, Number(drawH) / tbd.height);
				mat.translate(tx + Math.round((tileSz - drawW) * 0.5), stripY + Math.round((tileSz - drawH) * 0.5));
				out.draw(tbd, mat, null, null, new Rectangle(tx + 1, stripY + 1, tileSz - 2, tileSz - 2), true);
			};
			// Copy original bottom 1px palette row to very last row
			out.copyPixels(sheetBd, new Rectangle(0, sheetBd.height - 1, sheetBd.width, 1), new Point(0, newH - 1));
			return out;
		}

		/** Encodes all mask textures (downsampled to <=160px PNG) as a compact JSON map { filename: base64 }. */
		public static function encodeMaskTexturesJson(masks:Array, maxDim:int = 160):String
		{
			if (!masks || masks.length == 0) return null;
			var map:Object = {};
			var count:int = 0;
			for (var i:int = 0; i < masks.length; i++)
			{
				var m:Object = masks[i];
				if (!m || !m.image) continue;
				var fname:String = String(m.image);
				if (map.hasOwnProperty(fname)) continue;
				var entry:Object = TextureMaskRuntime.getTextureEntry(fname);
				if (!entry || !entry.bd) continue;
				var src:BitmapData = entry.bd as BitmapData;
				var scaled:BitmapData = src;
				var disposeScaled:Boolean = false;
				if (src.width > maxDim || src.height > maxDim)
				{
					var s:Number = Math.min(Number(maxDim) / src.width, Number(maxDim) / src.height);
					var nw:int = Math.max(1, int(Math.round(src.width * s)));
					var nh:int = Math.max(1, int(Math.round(src.height * s)));
					scaled = new BitmapData(nw, nh, true, 0);
					var mat:Matrix = new Matrix();
					mat.scale(Number(nw) / src.width, Number(nh) / src.height);
					scaled.draw(src, mat, null, null, null, true);
					disposeScaled = true;
				};
				var pngBytes:ByteArray = PNGEncoder.encode(scaled);
				if (disposeScaled) scaled.dispose();
				if (pngBytes && pngBytes.length > 0)
				{
					map[fname] = base64Encode(pngBytes);
					count++;
				};
			};
			return count > 0 ? JSON.stringify(map) : null;
		}

		/** Reads all uncompressed PNG tEXt chunks from raw PNG bytes into { keyword: text }. */
		public static function readPngTextChunks(bytes:ByteArray):Object
		{
			var out:Object = {};
			if (!bytes || bytes.length < 24) return out;
			bytes.endian = Endian.BIG_ENDIAN;
			bytes.position = 8; // skip 8-byte PNG signature
			while (bytes.bytesAvailable >= 12)
			{
				var len:uint = bytes.readUnsignedInt();
				var type:String = bytes.readUTFBytes(4);
				if (bytes.bytesAvailable < len + 4) break;
				if (type == "tEXt" && len > 1)
				{
					var startPos:uint = bytes.position;
					var zeroPos:int = -1;
					for (var k:int = 0; k < len; k++)
					{
						if (bytes[startPos + k] == 0)
						{
							zeroPos = k;
							break;
						};
					};
					if (zeroPos > 0)
					{
						var kw:String = bytes.readUTFBytes(zeroPos);
						bytes.position = startPos + zeroPos + 1;
						var val:String = bytes.readUTFBytes(len - zeroPos - 1);
						out[kw] = val;
					};
					bytes.position = startPos + len + 4; // skip CRC
				}
				else
				{
					bytes.position += len + 4;
				};
				if (type == "IEND") break;
			};
			bytes.position = 0;
			return out;
		}

		/**
		 * Extracts embedded `SSF2Costume` + `SSF2Masks` tEXt chunks from an imported Color Sheet PNG,
		 * saves any bundled mask PNGs to `Documents/SSF2 Custom Colors/textures/`, and returns
		 * the restored `textureMasks` array (or null if none).
		 */
		public static function extractEmbeddedMasksFromPng(rawBytes:ByteArray):Array
		{
			if (!rawBytes || rawBytes.length < 24) return null;
			var chunks:Object = readPngTextChunks(rawBytes);
			var masksArr:Array = null;
			if (chunks["SSF2Costume"])
			{
				try
				{
					var parsed:Object = JSON.parse(String(chunks["SSF2Costume"]));
					if (parsed && parsed.paletteSwap && parsed.paletteSwap.textureMasks is Array)
					{
						masksArr = TextureMaskRuntime.cloneMasks(parsed.paletteSwap.textureMasks as Array);
					};
				}
				catch (pErr:*)
				{
				};
			};
			if (chunks["SSF2Masks"])
			{
				try
				{
					var texMap:Object = JSON.parse(String(chunks["SSF2Masks"]));
					var texDir:File = TextureMaskRuntime.ensureTexturesFolder();
					for (var rawName:String in texMap)
					{
						var safeName:String = String(rawName).replace(/[^A-Za-z0-9._-]/g, "_");
						if (!safeName || safeName.length == 0) continue;
						var b64:String = String(texMap[rawName] || "");
						if (b64.length < 16) continue;
						var imgBytes:ByteArray = base64Decode(b64);
						if (!imgBytes || imgBytes.length < 16) continue;
						var dstFile:File = texDir.resolvePath(safeName);
						if (!dstFile.exists)
						{
							var fs:FileStream = new FileStream();
							fs.open(dstFile, FileMode.WRITE);
							fs.writeBytes(imgBytes, 0, imgBytes.length);
							fs.close();
						};
						TextureMaskRuntime.ensureLoaded(safeName);
					};
				}
				catch (mErr:*)
				{
				};
			};
			return (masksArr && masksArr.length > 0) ? masksArr : null;
		}

		/** Encode BitmapData as PNG with one or more tEXt chunks right before IEND. */
		public static function encodePngWithChunks(bd:BitmapData, chunks:Object):ByteArray
		{
			var raw:ByteArray = PNGEncoder.encode(bd);
			if (!raw || raw.length < 24 || !chunks) return raw;

			var iendPos:int = raw.length - 12;
			var out:ByteArray = new ByteArray();
			out.endian = Endian.BIG_ENDIAN;
			out.writeBytes(raw, 0, iendPos);

			for (var kw:String in chunks)
			{
				var text:String = chunks[kw] ? String(chunks[kw]) : "";
				if (!kw || text.length == 0) continue;
				var chunkData:ByteArray = new ByteArray();
				chunkData.writeUTFBytes(kw);
				chunkData.writeByte(0);
				chunkData.writeUTFBytes(text);

				var typeAndData:ByteArray = new ByteArray();
				typeAndData.writeUTFBytes("tEXt");
				typeAndData.writeBytes(chunkData, 0, chunkData.length);
				var crc:uint = crc32Bytes(typeAndData, 0, typeAndData.length);

				out.writeUnsignedInt(uint(chunkData.length));
				out.writeBytes(typeAndData, 0, typeAndData.length);
				out.writeUnsignedInt(crc);
			};

			out.writeBytes(raw, iendPos, 12);
			out.position = 0;
			return out;
		}

		/** Encode BitmapData as PNG with a standard uncompressed tEXt chunk (keyword\0text) right before IEND. */
		public static function encodePngWithText(bd:BitmapData, keyword:String, text:String):ByteArray
		{
			if (!keyword || !text) return PNGEncoder.encode(bd);
			var map:Object = {};
			map[keyword] = text;
			return encodePngWithChunks(bd, map);
		}

		/** Save dialog for a PNG with embedded SSF2Costume (+ optional SSF2Masks) tEXt chunks. */
		public static function exportPngWithCode(bd:BitmapData, defaultName:String, jsonCode:String, masksJson:String = null):void
		{
			if (!bd) return;
			var chunks:Object = { "SSF2Costume": jsonCode };
			if (masksJson && masksJson.length > 0) chunks["SSF2Masks"] = masksJson;
			var bytes:ByteArray = encodePngWithChunks(bd, chunks);
			if (!bytes) return;
			try
			{
				var fr:FileReference = new FileReference();
				s_fileRef = fr;
				fr.save(bytes, defaultName && defaultName.length > 0 ? defaultName : "colorsheet.png");
			}
			catch (err:Error)
			{
				Ssf2.gameLog("[ColorSheetIO] exportPngWithCode err: " + err);
			};
		}

		/** Write PNG with embedded SSF2Costume (+ optional SSF2Masks) tEXt chunks directly to a File. */
		public static function writePngWithCodeToFile(bd:BitmapData, targetFile:File, jsonCode:String, masksJson:String = null):Boolean
		{
			if (!bd || !targetFile) return false;
			try
			{
				var chunks:Object = { "SSF2Costume": jsonCode };
				if (masksJson && masksJson.length > 0) chunks["SSF2Masks"] = masksJson;
				var bytes:ByteArray = encodePngWithChunks(bd, chunks);
				if (!bytes) return false;
				var fs:FileStream = new FileStream();
				fs.open(targetFile, FileMode.WRITE);
				fs.writeBytes(bytes, 0, bytes.length);
				fs.close();
				return true;
			}
			catch (err:Error)
			{
				Ssf2.gameLog("[ColorSheetIO] writePngWithCodeToFile err: " + err);
			};
			return false;
		}

		/**
		 * Copy PNG file (with embedded SSF2Costume + optional SSF2Masks tEXt chunks) to system clipboard
		 * as FILE_LIST_FORMAT so pasting into Discord uploads the actual PNG file with embedded code & masks preserved!
		 */
		public static function copyPngWithCodeToClipboard(bd:BitmapData, fileName:String, jsonCode:String, masksJson:String = null):Boolean
		{
			if (!bd) return false;
			try
			{
				var safeName:String = (fileName && fileName.length > 0) ? fileName : "colorsheet.png";
				var dir:File = File.documentsDirectory.resolvePath("SSF2 Custom Colors/_clipboard_export");
				if (!dir.exists) dir.createDirectory();
				var outFile:File = dir.resolvePath(safeName);
				if (!writePngWithCodeToFile(bd, outFile, jsonCode, masksJson)) return false;
				Clipboard.generalClipboard.clear();
				Clipboard.generalClipboard.setData(ClipboardFormats.FILE_LIST_FORMAT, [outFile], false);
				return true;
			}
			catch (err:Error)
			{
				Ssf2.gameLog("[ColorSheetIO] copyPngWithCodeToClipboard err: " + err);
			};
			return false;
		}
	}
}
