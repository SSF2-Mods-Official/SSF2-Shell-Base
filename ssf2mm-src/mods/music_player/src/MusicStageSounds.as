package
{
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.ByteArray;
	import flash.utils.Endian;

	/**
	 * Sound class names exported by an expansion stage SWF.
	 * The jukebox lists those names when the stage has no beta music array.
	 */
	public class MusicStageSounds
	{
		private static var s_names:Object = {};

		public static function classNames(file:File, stageId:String):Array
		{
			var key:String;
			var raw:ByteArray;
			var stream:FileStream;
			var found:Array;
			if (!file || !file.exists)
			{
				return ([]);
			};
			key = file.nativePath + ":" + file.modificationDate.time + ":" + file.size + ":" + stageId;
			if (s_names[key] is Array)
			{
				return ((s_names[key] as Array).concat());
			};
			raw = new ByteArray();
			stream = new FileStream();
			try
			{
				stream.open(file, FileMode.READ);
				stream.readBytes(raw);
			}
			catch (err:*)
			{
				found = [];
				s_names[key] = found;
				return ([]);
			}
			finally
			{
				try
				{
					stream.close();
				}
				catch (closeErr:*)
				{
				};
			};
			found = prefer(readNames(raw));
			s_names[key] = found;
			return (found.concat());
		}

		/** Leaf of a class name, with underscores shown as spaces. */
		public static function titleFor(className:String):String
		{
			return (leafName(className).split("_").join(" "));
		}

		/** Export / linkage leaf: MainTimeline_roadtohero → roadtohero. */
		public static function leafName(className:String):String
		{
			var leaf:String;
			var dot:int;
			var cut:int;
			leaf = className ? String(className) : "";
			cut = leaf.lastIndexOf("::");
			if (cut >= 0)
			{
				leaf = leaf.substring(cut + 2);
			};
			dot = leaf.lastIndexOf(".");
			if (dot >= 0)
			{
				leaf = leaf.substring(dot + 1);
			};
			if (leaf.indexOf("MainTimeline_") == 0)
			{
				leaf = leaf.substring(13);
			};
			return (leaf);
		}

		/**
		 * Frame-script songName values keyed by stageMusic id (chaosshrine2 →
		 * "Kingdom Hearts - Road to a Hero"). Empty when the file has none.
		 */
		public static function frameSongTitles(file:File):Object
		{
			var key:String;
			var raw:ByteArray;
			var stream:FileStream;
			var map:Object;
			if (!file || !file.exists)
			{
				return ({});
			};
			key = "titles:" + file.nativePath + ":" + file.modificationDate.time + ":" + file.size;
			if (s_names[key] is Object && !(s_names[key] is Array))
			{
				return (copyMap(s_names[key] as Object));
			};
			raw = new ByteArray();
			stream = new FileStream();
			try
			{
				stream.open(file, FileMode.READ);
				stream.readBytes(raw);
			}
			catch (err:*)
			{
				s_names[key] = {};
				return ({});
			}
			finally
			{
				try
				{
					stream.close();
				}
				catch (closeErr:*)
				{
				};
			};
			map = titlesFromSwf(raw);
			s_names[key] = map;
			return (copyMap(map));
		}

		private static function copyMap(src:Object):Object
		{
			var out:Object;
			var k:String;
			out = {};
			if (!src)
			{
				return (out);
			};
			for (k in src)
			{
				out[k] = src[k];
			};
			return (out);
		}

		/** Keep stage music. A file whose names match none of these keeps every sound. */
		private static function prefer(names:Array):Array
		{
			var kept:Array;
			var i:int;
			var name:String;
			kept = [];
			i = 0;
			while (names && i < names.length)
			{
				name = String(names[i]);
				i++;
				if (isMusicName(name))
				{
					kept.push(name);
				};
			};
			if (kept.length > 0)
			{
				return (kept);
			};
			return (names ? names.concat() : []);
		}

		private static function isMusicName(name:String):Boolean
		{
			var low:String;
			low = name ? name.toLowerCase() : "";
			return (low.indexOf("maintimeline_") >= 0
				|| low.indexOf("bgm") >= 0
				|| low.indexOf("music") >= 0
				|| low.indexOf("medley") >= 0
				|| low.indexOf("theme") >= 0
				|| low.indexOf("song") >= 0);
		}

		/**
		 * Pair export leaves with frame-script songName strings from the ABC
		 * string pool (same order as the music array / switch cases).
		 */
		private static function titlesFromSwf(raw:ByteArray):Object
		{
			var names:Array;
			var leaves:Array;
			var titles:Array;
			var out:Object;
			var i:int;
			var leaf:String;
			names = prefer(readNames(raw));
			leaves = [];
			i = 0;
			while (names && i < names.length)
			{
				leaf = leafName(String(names[i]));
				i++;
				if (leaf)
				{
					leaves.push(leaf);
				};
			};
			titles = displayTitlesFromAbc(raw);
			out = {};
			if (leaves.length < 1 || titles.length < 1)
			{
				return (out);
			};
			i = 0;
			while (i < leaves.length && i < titles.length)
			{
				out[String(leaves[i])] = String(titles[i]);
				i++;
			};
			return (out);
		}

		/** ABC string-pool entries that look like "Game - Song Title". */
		private static function displayTitlesFromAbc(raw:ByteArray):Array
		{
			var body:ByteArray;
			var pool:Array;
			var out:Array;
			var i:int;
			var s:String;
			body = swfBody(raw);
			if (!body)
			{
				return ([]);
			};
			pool = firstAbcStrings(body);
			out = [];
			i = 0;
			while (pool && i < pool.length)
			{
				s = String(pool[i]);
				i++;
				if (s && s.indexOf(" - ") >= 0 && s.length > 8)
				{
					out.push(s);
				};
			};
			return (out);
		}

		private static function swfBody(raw:ByteArray):ByteArray
		{
			var body:ByteArray;
			var sig:String;
			if (!raw || raw.length < 8)
			{
				return (null);
			};
			raw.position = 0;
			sig = raw.readUTFBytes(3);
			if (sig == "CWS")
			{
				body = new ByteArray();
				body.writeBytes(raw, 8);
				body.position = 0;
				try
				{
					body.uncompress();
				}
				catch (zipErr:*)
				{
					return (null);
				};
				return (body);
			};
			if (sig == "FWS")
			{
				body = new ByteArray();
				body.writeBytes(raw, 8);
				return (body);
			};
			return (null);
		}

		private static function firstAbcStrings(body:ByteArray):Array
		{
			var bit:int;
			var nbits:int;
			var pos:int;
			var codeAndLen:int;
			var code:int;
			var len:int;
			var start:int;
			var abc:ByteArray;
			var p:int;
			if (!body)
			{
				return ([]);
			};
			body.endian = Endian.LITTLE_ENDIAN;
			bit = 0;
			nbits = readBits(body, bit, 5);
			bit += 5 + nbits * 4;
			pos = ((bit + 7) >> 3) + 4;
			while (pos + 2 <= body.length)
			{
				body.position = pos;
				codeAndLen = body.readUnsignedShort();
				pos = body.position;
				code = codeAndLen >> 6;
				len = codeAndLen & 0x3F;
				if (len == 0x3F)
				{
					if (pos + 4 > body.length)
					{
						break;
					};
					body.position = pos;
					len = body.readUnsignedInt();
					pos = body.position;
				};
				if (code == 0)
				{
					break;
				};
				start = pos;
				if ((code == 72 || code == 82) && len > 4)
				{
					abc = new ByteArray();
					abc.writeBytes(body, start, len);
					abc.endian = Endian.LITTLE_ENDIAN;
					abc.position = 0;
					if (code == 82)
					{
						abc.readUnsignedInt();
						while (abc.bytesAvailable > 0 && abc.readUnsignedByte() != 0)
						{
						};
					};
					p = abc.position;
					return (abcStringPool(abc, p));
				};
				pos = start + len;
			};
			return ([]);
		}

		private static function abcStringPool(abc:ByteArray, pos:int):Array
		{
			var out:Array;
			var count:int;
			var i:int;
			var n:int;
			var shift:int;
			var byte:int;
			var result:int;
			out = [];
			if (!abc || pos + 4 > abc.length)
			{
				return (out);
			};
			abc.position = pos;
			abc.readUnsignedShort();
			abc.readUnsignedShort();
			// int pool
			count = readU30(abc);
			i = 1;
			while (i < count)
			{
				readS32(abc);
				i++;
			};
			// uint pool
			count = readU30(abc);
			i = 1;
			while (i < count)
			{
				readU30(abc);
				i++;
			};
			// double pool
			count = readU30(abc);
			i = 1;
			while (i < count)
			{
				abc.readDouble();
				i++;
			};
			count = readU30(abc);
			i = 1;
			while (i < count && abc.bytesAvailable > 0)
			{
				n = readU30(abc);
				if (n < 0 || n > abc.bytesAvailable)
				{
					break;
				};
				out.push(n > 0 ? abc.readUTFBytes(n) : "");
				i++;
			};
			return (out);
		}

		private static function readU30(b:ByteArray):int
		{
			var result:int;
			var shift:int;
			var byte:int;
			result = 0;
			shift = 0;
			do
			{
				byte = b.readUnsignedByte();
				result |= (byte & 0x7F) << shift;
				shift += 7;
			}
			while ((byte & 0x80) != 0 && shift < 35 && b.bytesAvailable > 0);
			return (result);
		}

		private static function readS32(b:ByteArray):int
		{
			var result:uint;
			var shift:int;
			var byte:uint;
			result = 0;
			shift = 0;
			do
			{
				byte = b.readUnsignedByte();
				result |= uint(byte & 0x7F) << shift;
				shift += 7;
			}
			while ((byte & 0x80) != 0 && shift < 35 && b.bytesAvailable > 0);
			if (shift < 32 && (byte & 0x40) != 0)
			{
				result |= uint(0xFFFFFFFF << shift);
			};
			return (int(result));
		}

		private static function readNames(raw:ByteArray):Array
		{
			var body:ByteArray;
			var sig:String;
			var bit:int;
			var nbits:int;
			var pos:int;
			var sounds:Object;
			var symbols:Array;
			var out:Array;
			var codeAndLen:int;
			var code:int;
			var len:int;
			var start:int;
			var count:int;
			var p:int;
			var n:int;
			var cid:int;
			var end:int;
			var pair:Object;
			if (!raw || raw.length < 8)
			{
				return ([]);
			};
			sig = raw.readUTFBytes(3);
			if (sig == "CWS")
			{
				body = new ByteArray();
				body.writeBytes(raw, 8);
				body.position = 0;
				try
				{
					body.uncompress();
				}
				catch (zipErr:*)
				{
					return ([]);
				};
			}
			else if (sig == "FWS")
			{
				body = new ByteArray();
				body.writeBytes(raw, 8);
			}
			else
			{
				return ([]);
			};
			body.endian = Endian.LITTLE_ENDIAN;
			bit = 0;
			nbits = readBits(body, bit, 5);
			bit += 5;
			bit += nbits * 4;
			pos = (bit + 7) >> 3;
			if (pos + 4 > body.length)
			{
				return ([]);
			};
			pos += 4;
			sounds = {};
			symbols = [];
			while (pos + 2 <= body.length)
			{
				body.position = pos;
				codeAndLen = body.readUnsignedShort();
				pos = body.position;
				code = codeAndLen >> 6;
				len = codeAndLen & 0x3F;
				if (len == 0x3F)
				{
					if (pos + 4 > body.length)
					{
						break;
					};
					body.position = pos;
					len = body.readUnsignedInt();
					pos = body.position;
				};
				if (code == 0)
				{
					break;
				};
				start = pos;
				if (code == 14 && len >= 2)
				{
					body.position = pos;
					sounds[body.readUnsignedShort()] = true;
				}
				else if (code == 76 && len >= 2)
				{
					body.position = pos;
					count = body.readUnsignedShort();
					p = body.position;
					n = 0;
					while (n < count && p + 2 <= start + len)
					{
						body.position = p;
						cid = body.readUnsignedShort();
						p = body.position;
						end = p;
						while (end < start + len && body[end] != 0)
						{
							end++;
						};
						body.position = p;
						symbols.push({
							"id": cid,
							"name": end > p ? body.readUTFBytes(end - p) : ""
						});
						p = end + 1;
						n++;
					};
				};
				if (len < 0)
				{
					break;
				};
				pos = start + len;
			};
			out = [];
			n = 0;
			while (n < symbols.length)
			{
				pair = symbols[n];
				n++;
				if (pair && pair.name && sounds[pair.id])
				{
					out.push(String(pair.name));
				};
			};
			return (out);
		}

		private static function readBits(raw:ByteArray, bit:int, n:int):int
		{
			var value:int;
			var i:int;
			var index:int;
			value = 0;
			i = 0;
			while (i < n)
			{
				index = (bit + i) >> 3;
				if (index >= raw.length)
				{
					break;
				};
				value = (value << 1) | ((raw[index] >> (7 - ((bit + i) & 7))) & 1);
				i++;
			};
			return (value);
		}
	}
}
