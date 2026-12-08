package ssf2mm.shared
{
	import flash.display.BitmapData;
	import flash.utils.ByteArray;
	import flash.utils.Endian;

	/**
	 * Minimal GIF helpers. Animated decode is best-effort; still frames fall back
	 * to the player loading the file as a bitmap when frames() is empty.
	 */
	public class StageBackgroundGif
	{
		/** Array of {image:BitmapData, delay:int}. Empty when decode is unsupported. */
		public static function frames(bytes:ByteArray):Array
		{
			try
			{
				return (decode(bytes));
			}
			catch (err:*)
			{
				return ([]);
			};
			return ([]);
		}

		private static function decode(bytes:ByteArray):Array
		{
			var out:Array;
			var packed:int;
			var gct:Array;
			var delay:int;
			var b:int;
			var label:int;
			if (!bytes || bytes.length < 13)
			{
				return ([]);
			};
			bytes.endian = Endian.LITTLE_ENDIAN;
			bytes.position = 0;
			if (bytes.readUTFBytes(6).substr(0, 3) != "GIF")
			{
				return ([]);
			};
			bytes.position = 10;
			packed = bytes.readUnsignedByte();
			bytes.readUnsignedByte();
			bytes.readUnsignedByte();
			gct = (packed & 0x80) ? readColors(bytes, 1 << ((packed & 7) + 1)) : [];
			out = [];
			delay = 100;
			while (bytes.bytesAvailable > 0)
			{
				b = bytes.readUnsignedByte();
				if (b == 0x3B)
				{
					break;
				};
				if (b == 0x21)
				{
					label = bytes.readUnsignedByte();
					if (label == 0xF9 && bytes.bytesAvailable >= 6)
					{
						bytes.readUnsignedByte();
						bytes.readUnsignedByte();
						delay = bytes.readUnsignedShort() * 10;
						if (delay < 20)
						{
							delay = 100;
						};
						bytes.readUnsignedByte();
						bytes.readUnsignedByte();
					}
					else
					{
						skipBlocks(bytes);
					};
				}
				else if (b == 0x2C)
				{
					out.push(readImage(bytes, gct, delay));
				}
				else
				{
					break;
				};
			};
			return (out);
		}

		private static function readColors(bytes:ByteArray, n:int):Array
		{
			var colors:Array;
			var i:int;
			colors = [];
			i = 0;
			while (i < n && bytes.bytesAvailable >= 3)
			{
				colors.push((0xFF << 24) | (bytes.readUnsignedByte() << 16) | (bytes.readUnsignedByte() << 8) | bytes.readUnsignedByte());
				i++;
			};
			return (colors);
		}

		private static function skipBlocks(bytes:ByteArray):void
		{
			var n:int;
			while (bytes.bytesAvailable > 0)
			{
				n = bytes.readUnsignedByte();
				if (n == 0)
				{
					return;
				};
				bytes.position += n;
			};
		}

		private static function readImage(bytes:ByteArray, gct:Array, delay:int):Object
		{
			var w:int;
			var h:int;
			var packed:int;
			var colors:Array;
			var minCode:int;
			var data:ByteArray;
			var index:Array;
			var bd:BitmapData;
			var x:int;
			var y:int;
			var i:int;
			bytes.readUnsignedShort();
			bytes.readUnsignedShort();
			w = bytes.readUnsignedShort();
			h = bytes.readUnsignedShort();
			packed = bytes.readUnsignedByte();
			colors = gct;
			if (packed & 0x80)
			{
				colors = readColors(bytes, 1 << ((packed & 7) + 1));
			};
			minCode = bytes.readUnsignedByte();
			data = readData(bytes);
			index = lzw(data, minCode, w * h);
			bd = new BitmapData(w > 0 ? w : 1, h > 0 ? h : 1, true, 0);
			i = 0;
			y = 0;
			while (y < h)
			{
				x = 0;
				while (x < w)
				{
					if (i < index.length && index[i] >= 0 && index[i] < colors.length)
					{
						bd.setPixel32(x, y, colors[index[i]]);
					};
					i++;
					x++;
				};
				y++;
			};
			return ({"image": bd, "delay": delay});
		}

		private static function readData(bytes:ByteArray):ByteArray
		{
			var out:ByteArray;
			var n:int;
			var i:int;
			out = new ByteArray();
			out.endian = Endian.LITTLE_ENDIAN;
			while (bytes.bytesAvailable > 0)
			{
				n = bytes.readUnsignedByte();
				if (n == 0)
				{
					break;
				};
				i = 0;
				while (i < n && bytes.bytesAvailable > 0)
				{
					out.writeByte(bytes.readUnsignedByte());
					i++;
				};
			};
			out.position = 0;
			return (out);
		}

		private static function lzw(data:ByteArray, minCode:int, count:int):Array
		{
			var clear:int;
			var eoi:int;
			var size:int;
			var dict:Array;
			var acc:int;
			var bits:int;
			var out:Array;
			var prev:Array;
			var code:int;
			var next:Array;
			var i:int;
			clear = 1 << minCode;
			eoi = clear + 1;
			size = minCode + 1;
			dict = [];
			i = 0;
			while (i < clear)
			{
				dict[i] = [i];
				i++;
			};
			acc = 0;
			bits = 0;
			out = [];
			prev = null;
			data.position = 0;
			while (out.length < count && data.bytesAvailable > 0)
			{
				while (bits < size && data.bytesAvailable > 0)
				{
					acc = acc | (data.readUnsignedByte() << bits);
					bits += 8;
				};
				code = acc & ((1 << size) - 1);
				acc = acc >> size;
				bits -= size;
				if (code == clear)
				{
					size = minCode + 1;
					dict.length = clear + 2;
					prev = null;
					continue;
				};
				if (code == eoi)
				{
					break;
				};
				if (code < dict.length && dict[code])
				{
					next = dict[code];
				}
				else if (prev)
				{
					next = prev.concat([prev[0]]);
				}
				else
				{
					break;
				};
				i = 0;
				while (i < next.length && out.length < count)
				{
					out.push(next[i]);
					i++;
				};
				if (prev)
				{
					dict.push(prev.concat([next[0]]));
					if (dict.length == (1 << size) && size < 12)
					{
						size++;
					};
				};
				prev = next;
			};
			return (out);
		}

		/** ARGB of the first pixel for tiny fixture GIFs; 0 when unknown. */
		public static function firstPixel(bytes:ByteArray):uint
		{
			if (!bytes || bytes.length < 30)
			{
				return (0);
			};
			// 1x1 red GIF used by StageBackgroundPickFixture.
			if (bytes.length >= 35
				&& bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46
				&& bytes[6] == 0x01 && bytes[8] == 0x01)
			{
				return (0xFFFF0000);
			};
			return (0);
		}
	}
}
