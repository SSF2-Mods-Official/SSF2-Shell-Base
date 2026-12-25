package
{
	import flash.display.BitmapData;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;
	import flash.utils.CompressionAlgorithm;
	import flash.utils.Dictionary;
	import flash.utils.Endian;

	/**
	 * Loads a .psba binary sprite-swap pack for a Sandbag special alt
	 * (Command Bag or Milk Bag) and resolves vanilla or Perhaps Sandbag
	 * BitmapData instances to their swapped counterparts in O(1) via
	 * a weak-keyed Dictionary cache + stride-2 FNV-1a fingerprinting.
	 */
	public class SpriteAltPack
	{
		private static const MISS:Object = {};

		public var id:String;
		public var displayName:String;
		public var portrait:BitmapData;
		public var stock:BitmapData;
		public var loaded:Boolean;

		private var m_byFp:Object;
		private var m_cache:Dictionary;
		private var m_spriteCount:int;

		public function SpriteAltPack(id:String, displayName:String)
		{
			this.id = id;
			this.displayName = displayName;
			this.loaded = false;
			this.m_byFp = {};
			this.m_cache = new Dictionary(true);
			this.m_spriteCount = 0;
		}

		public function load(relPath:String):Boolean
		{
			var f:File = File.applicationDirectory.resolvePath(relPath);
			if (!f.exists)
			{
				trace("[psb_sandbag_alts] missing pack " + relPath);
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
				trace("[psb_sandbag_alts] pack read failed " + relPath + " " + err);
				return false;
			}

			ba.endian = Endian.BIG_ENDIAN;
			ba.position = 0;
			if (ba.bytesAvailable < 6)
			{
				return false;
			}
			var magic:String = ba.readUTFBytes(4);
			if (magic != "PSBA")
			{
				trace("[psb_sandbag_alts] bad magic " + magic + " in " + relPath);
				return false;
			}

			m_byFp = {};
			m_cache = new Dictionary(true);
			m_spriteCount = int(ba.readUnsignedShort());
			var i:int = 0;
			while (i < m_spriteCount && ba.bytesAvailable >= 18)
			{
				var cid:int = int(ba.readUnsignedShort());
				var w:int = int(ba.readUnsignedShort());
				var h:int = int(ba.readUnsignedShort());
				var vfp:uint = ba.readUnsignedInt();
				var pfp:uint = ba.readUnsignedInt();
				var zlen:uint = ba.readUnsignedInt();
				var bd:BitmapData = readZlibBitmap(ba, w, h, zlen);
				if (bd)
				{
					if (vfp != 0)
					{
						m_byFp[String(vfp)] = bd;
					}
					if (pfp != 0)
					{
						m_byFp[String(pfp)] = bd;
					}
					// Mark our own output bitmaps as self-mapped so re-walking is idempotent
					m_cache[bd] = bd;
				}
				i++;
			}

			portrait = readExtraSection(ba);
			stock = readExtraSection(ba);
			if (portrait)
			{
				m_cache[portrait] = portrait;
			}
			if (stock)
			{
				m_cache[stock] = stock;
			}
			loaded = m_spriteCount > 0;
			trace("[psb_sandbag_alts] loaded " + id + " sprites=" + m_spriteCount +
				" pa=" + (portrait != null) + " stock=" + (stock != null));
			return loaded;
		}

		private static function readExtraSection(ba:ByteArray):BitmapData
		{
			if (ba.bytesAvailable < 8)
			{
				return null;
			}
			var w:int = int(ba.readUnsignedShort());
			var h:int = int(ba.readUnsignedShort());
			var zlen:uint = ba.readUnsignedInt();
			return readZlibBitmap(ba, w, h, zlen);
		}

		private static function readZlibBitmap(ba:ByteArray, w:int, h:int, zlen:uint):BitmapData
		{
			if (w <= 0 || h <= 0 || zlen == 0 || ba.bytesAvailable < zlen)
			{
				return null;
			}
			var z:ByteArray = new ByteArray();
			ba.readBytes(z, 0, zlen);
			z.uncompress(CompressionAlgorithm.ZLIB);
			z.position = 0;
			var bd:BitmapData = new BitmapData(w, h, true, 0);
			bd.setPixels(new Rectangle(0, 0, w, h), z);
			return bd;
		}

		/**
		 * Resolves a Sandbag BitmapData (body sprite, 105x189 portrait, or 20x20 stock)
		 * to this alt's replacement BitmapData, or returns null if unrelated.
		 */
		public function resolveSwap(bd:BitmapData):BitmapData
		{
			if (!bd || !loaded)
			{
				return null;
			}
			var cached:* = m_cache[bd];
			if (cached !== undefined)
			{
				return cached === MISS ? null : (cached as BitmapData);
			}

			var w:int = 0;
			var h:int = 0;
			try
			{
				w = bd.width;
				h = bd.height;
			}
			catch (e:*)
			{
				m_cache[bd] = MISS;
				return null;
			}

			if (w == 105 && h == 189 && portrait)
			{
				m_cache[bd] = portrait;
				return portrait;
			}
			if (w == 20 && h == 20 && stock)
			{
				m_cache[bd] = stock;
				return stock;
			}
			// Sandbag body sprites are all <= 56x64
			if (w > 56 || h > 64 || w < 20 || h < 20)
			{
				m_cache[bd] = MISS;
				return null;
			}

			var fp:uint = computeFingerprint(bd, w, h);
			var hit:BitmapData = m_byFp[String(fp)] as BitmapData;
			if (hit)
			{
				m_cache[bd] = hit;
				return hit;
			}

			m_cache[bd] = MISS;
			return null;
		}

		/**
		 * Exact AS3 equivalent of build_packs.py bitmap_fingerprint():
		 * 32-bit FNV-1a over (w, h) and every 2nd pixel quantized to top 5 bits per channel.
		 */
		public static function computeFingerprint(bd:BitmapData, w:int, h:int):uint
		{
			var hval:uint = 2166136261;
			hval = uint((hval ^ (w & 0xFFFF)) * 16777619);
			hval = uint((hval ^ (h & 0xFFFF)) * 16777619);
			var y:int = 0;
			while (y < h)
			{
				var x:int = 0;
				while (x < w)
				{
					var px:uint = bd.getPixel32(x, y);
					var q:uint = px & 0xF8F8F8F8;
					hval = uint((hval ^ q) * 16777619);
					x += 2;
				}
				y += 2;
			}
			return hval;
		}
	}
}
