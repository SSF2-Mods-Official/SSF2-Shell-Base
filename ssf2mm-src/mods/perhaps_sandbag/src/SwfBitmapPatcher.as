package
{
	import flash.display.BitmapData;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;
	import flash.utils.CompressionAlgorithm;
	import flash.utils.Endian;

	/**
	 * Reads data/ssf2mm/perhaps_sandbag/bitmaps_tags.bin (PSBM format) and synchronously
	 * patches vanilla 1.4.0.1 data/character/sandbag.swf (or .ssf) by replacing the 37
	 * DefineBitsLossless2 tags by character ID into data/ssf2mm/perhaps_sandbag/sandbag_patched.swf.
	 */
	public class SwfBitmapPatcher
	{
		public static const PACK_REL:String = "data/ssf2mm/perhaps_sandbag/bitmaps_tags.bin";
		public static const PATCHED_REL:String = "data/ssf2mm/perhaps_sandbag/sandbag_patched.swf";

		public var paBitmapData:BitmapData;
		public var stockBitmapData:BitmapData;
		private var m_tagMap:Object;
		private var m_tagCount:int;

		public function SwfBitmapPatcher()
		{
			m_tagMap = {};
			m_tagCount = 0;
		}

		public function loadPack():Boolean
		{
			var f:File = File.applicationDirectory.resolvePath(PACK_REL);
			if (!f.exists)
			{
				trace("[perhaps_sandbag] missing pack " + PACK_REL);
				return false;
			}
			var fs:FileStream = new FileStream();
			var ba:ByteArray = new ByteArray();
			try
			{
				fs.open(f, FileMode.READ);
				fs.readBytes(ba);
				fs.close();
			}
			catch (err:*)
			{
				trace("[perhaps_sandbag] pack read failed " + err);
				return false;
			}

			ba.endian = Endian.BIG_ENDIAN;
			ba.position = 0;
			if (ba.bytesAvailable < 6)
			{
				return false;
			}
			var magic:String = ba.readUTFBytes(4);
			if (magic != "PSBM")
			{
				trace("[perhaps_sandbag] bad pack magic " + magic);
				return false;
			}

			m_tagMap = {};
			m_tagCount = int(ba.readUnsignedShort());
			var i:int = 0;
			while (i < m_tagCount && ba.bytesAvailable >= 6)
			{
				var cid:int = int(ba.readUnsignedShort());
				var plen:uint = ba.readUnsignedInt();
				var pl:ByteArray = new ByteArray();
				if (plen > 0)
				{
					ba.readBytes(pl, 0, plen);
				}
				m_tagMap[cid] = pl;
				i++;
			}

			paBitmapData = readBitmapSection(ba);
			stockBitmapData = readBitmapSection(ba);
			return m_tagCount > 0;
		}

		private function readBitmapSection(ba:ByteArray):BitmapData
		{
			if (ba.bytesAvailable < 8)
			{
				return null;
			}
			var w:int = int(ba.readUnsignedShort());
			var h:int = int(ba.readUnsignedShort());
			var zlen:uint = ba.readUnsignedInt();
			if (w <= 0 || h <= 0 || zlen == 0 || ba.bytesAvailable < zlen)
			{
				return null;
			}
			var zbytes:ByteArray = new ByteArray();
			ba.readBytes(zbytes, 0, zlen);
			zbytes.uncompress(CompressionAlgorithm.ZLIB);
			zbytes.position = 0;
			// Un-premultiply ARGB for BitmapData.setPixels (Flash BitmapData expects straight ARGB)
			var argb:ByteArray = unpremultiplyArgb(zbytes);
			argb.position = 0;
			var bd:BitmapData = new BitmapData(w, h, true, 0);
			bd.setPixels(new Rectangle(0, 0, w, h), argb);
			return bd;
		}

		private static function unpremultiplyArgb(src:ByteArray):ByteArray
		{
			var out:ByteArray = new ByteArray();
			var len:int = src.length;
			out.length = len;
			var i:int = 0;
			while (i + 3 < len)
			{
				var a:int = src[i];
				if (a == 255)
				{
					out[i] = 255;
					out[i + 1] = src[i + 1];
					out[i + 2] = src[i + 2];
					out[i + 3] = src[i + 3];
				}
				else if (a == 0)
				{
					out[i] = 0;
					out[i + 1] = 0;
					out[i + 2] = 0;
					out[i + 3] = 0;
				}
				else
				{
					out[i] = a;
					var r:int = int((src[i + 1] * 255) / a);
					var g:int = int((src[i + 2] * 255) / a);
					var b:int = int((src[i + 3] * 255) / a);
					out[i + 1] = r > 255 ? 255 : r;
					out[i + 2] = g > 255 ? 255 : g;
					out[i + 3] = b > 255 ? 255 : b;
				}
				i += 4;
			}
			return out;
		}

		/**
		 * Ensures data/ssf2mm/perhaps_sandbag/sandbag_patched.swf exists and is up to date.
		 * Returns true if the patched SWF is ready to load.
		 */
		public function ensurePatchedSandbagSwf():Boolean
		{
			var srcFile:File = findVanillaSandbagFile();
			if (!srcFile || !srcFile.exists)
			{
				trace("[perhaps_sandbag] vanilla sandbag.swf/.ssf not found");
				return false;
			}
			var packFile:File = File.applicationDirectory.resolvePath(PACK_REL);
			var outFile:File = writableAppFile(PATCHED_REL);
			if (outFile.exists && outFile.size > 100000)
			{
				var outTime:Number = outFile.modificationDate ? outFile.modificationDate.time : 0;
				var srcTime:Number = srcFile.modificationDate ? srcFile.modificationDate.time : 0;
				var packTime:Number = (packFile.exists && packFile.modificationDate) ? packFile.modificationDate.time : 0;
				if (outTime >= srcTime && outTime >= packTime)
				{
					return true;
				}
			}

			if (m_tagCount <= 0 && !loadPack())
			{
				return false;
			}

			var raw:ByteArray = new ByteArray();
			var fs:FileStream = new FileStream();
			try
			{
				fs.open(srcFile, FileMode.READ);
				fs.readBytes(raw);
				fs.close();
			}
			catch (readErr:*)
			{
				trace("[perhaps_sandbag] read vanilla sandbag failed " + readErr);
				return false;
			}

			var swf:ByteArray = unwrapSsfIfNeeded(raw);
			var patched:ByteArray = patchSwfBitmaps(swf);
			if (!patched)
			{
				trace("[perhaps_sandbag] SWF bitmap patch failed");
				return false;
			}

			try
			{
				if (outFile.parent && !outFile.parent.exists)
				{
					outFile.parent.createDirectory();
				}
				var wfs:FileStream = new FileStream();
				wfs.open(outFile, FileMode.WRITE);
				wfs.writeBytes(patched);
				wfs.close();
				trace("[perhaps_sandbag] wrote " + PATCHED_REL + " bytes=" + patched.length);
				return true;
			}
			catch (writeErr:*)
			{
				trace("[perhaps_sandbag] write patched swf failed " + writeErr);
				return false;
			}
			return false;
		}

		private static function findVanillaSandbagFile():File
		{
			var f:File = File.applicationDirectory.resolvePath("data/character/sandbag.swf");
			if (f.exists)
			{
				return f;
			}
			f = File.applicationDirectory.resolvePath("data/character/sandbag.ssf");
			if (f.exists)
			{
				return f;
			}
			return null;
		}

		private static function writableAppFile(relPath:String):File
		{
			var f:File = File.applicationDirectory.resolvePath(relPath);
			return new File(f.nativePath);
		}

		private static function unwrapSsfIfNeeded(raw:ByteArray):ByteArray
		{
			if (raw.length >= 3)
			{
				var sig:String = String.fromCharCode(raw[0], raw[1], raw[2]);
				if (sig == "FWS" || sig == "CWS" || sig == "ZWS")
				{
					return raw;
				}
			}
			// Zlib-compressed SSF with [l][n][garbage*n][swf] header
			var copy:ByteArray = new ByteArray();
			copy.writeBytes(raw);
			copy.endian = Endian.BIG_ENDIAN;
			copy.position = 0;
			try
			{
				copy.uncompress(CompressionAlgorithm.ZLIB);
				copy.position = 0;
				var l:int = copy.readInt();
				var n:int = copy.readInt();
				if (l > 0 && n >= 0 && copy.position + n * 4 + l <= copy.length)
				{
					copy.position += n * 4;
					var out:ByteArray = new ByteArray();
					out.writeBytes(copy, copy.position, l);
					return out;
				}
				return copy;
			}
			catch (e:*)
			{
				return raw;
			}
			return raw;
		}

		private function patchSwfBitmaps(swf:ByteArray):ByteArray
		{
			if (!swf || swf.length < 12)
			{
				return null;
			}
			var sig:String = String.fromCharCode(swf[0], swf[1], swf[2]);
			if (sig != "FWS" && sig != "CWS")
			{
				return null;
			}
			var full:ByteArray = new ByteArray();
			full.endian = Endian.LITTLE_ENDIAN;
			full.writeBytes(swf, 0, 8);
			var body:ByteArray = new ByteArray();
			body.writeBytes(swf, 8, swf.length - 8);
			if (sig == "CWS")
			{
				body.uncompress(CompressionAlgorithm.ZLIB);
			}
			full.writeBytes(body, 0, body.length);
			body = null;

			if (full.length < 16)
			{
				return null;
			}
			var nbits:int = int(full[8] >> 3);
			var rectBytes:int = int((5 + 4 * nbits + 7) / 8);
			var tagStartPos:int = 8 + rectBytes + 4;

			var out:ByteArray = new ByteArray();
			out.endian = Endian.LITTLE_ENDIAN;
			out.writeBytes(full, 0, tagStartPos);

			var pos:int = tagStartPos;
			var replaced:int = 0;
			while (pos + 2 <= full.length)
			{
				var tStart:int = pos;
				full.position = pos;
				var tc:int = int(full.readUnsignedShort());
				pos += 2;
				var tagType:int = tc >> 6;
				var tagLen:int = tc & 63;
				if (tagLen == 63)
				{
					if (pos + 4 > full.length)
					{
						break;
					}
					tagLen = int(full.readUnsignedInt());
					pos += 4;
				}
				var pStart:int = pos;
				if (pStart + tagLen > full.length)
				{
					break;
				}
				var tEnd:int = pStart + tagLen;

				var didReplace:Boolean = false;
				if ((tagType == 36 || tagType == 20) && tagLen >= 2)
				{
					full.position = pStart;
					var cid:int = int(full.readUnsignedShort());
					var repl:ByteArray = m_tagMap[cid] as ByteArray;
					if (repl != null)
					{
						// Write DefineBitsLossless2 (tag 36) with long header
						out.writeShort((36 << 6) | 63);
						out.writeUnsignedInt(repl.length);
						out.writeBytes(repl, 0, repl.length);
						replaced++;
						didReplace = true;
					}
				}
				if (!didReplace)
				{
					out.writeBytes(full, tStart, tEnd - tStart);
				}
				pos = tEnd;
			}

			// Finalize FWS header
			out[0] = 70; // 'F'
			out[1] = 87; // 'W'
			out[2] = 83; // 'S'
			out.position = 4;
			out.writeUnsignedInt(out.length);
			out.position = 0;
			trace("[perhaps_sandbag] patched bitmaps=" + replaced + "/" + m_tagCount);
			return out;
		}
	}
}
