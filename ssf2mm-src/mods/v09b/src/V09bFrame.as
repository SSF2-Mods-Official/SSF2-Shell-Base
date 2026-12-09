package
{
	import flash.utils.ByteArray;
	import flash.utils.CompressionAlgorithm;
	import flash.utils.Endian;

	import ssf2mm.shared.EngineRefs;

	/**
	 * A 0.9b stage assigns cameraParameters in a frame script.
	 * That script starts with Security.allowDomain, which throws Error #3207
	 * in AIR, so the assignment never runs. This reads the assignment from
	 * the stage file instead.
	 */
	public class V09bFrame
	{
		public static function read(mc:Object):Boolean
		{
			var raw:ByteArray;
			var copy:ByteArray;
			if (!mc || !mc.loaderInfo)
			{
				return false;
			};
			raw = mc.loaderInfo.bytes;
			if (!raw || raw.length < 8)
			{
				return false;
			};
			copy = new ByteArray();
			copy.writeBytes(raw);
			return readBytes(mc, copy);
		}

		public static function readBytes(mc:Object, swf:ByteArray):Boolean
		{
			var blocks:Array;
			var i:int;
			if (!mc || !swf)
			{
				return false;
			};
			try
			{
				blocks = abcBlocks(swf);
				i = 0;
				while (i < blocks.length)
				{
					if (applyAbc(mc, blocks[i] as ByteArray))
					{
						return true;
					};
					i++;
				};
			}
			catch (err:*)
			{
				try
				{
					EngineRefs.gameLog("[v09b] frame read err=" + err);
				}
				catch (logErr:*)
				{
				};
				return false;
			};
			return false;
		}

		private static function applyAbc(mc:Object, abc:ByteArray):Boolean
		{
			var strings:Array;
			var doubles:Array;
			var ints:Array;
			var uints:Array;
			var names:Array;
			var bodies:Array;
			var i:int;
			if (!abc || abc.length < 4)
			{
				return false;
			};
			abc.endian = Endian.LITTLE_ENDIAN;
			abc.position = 0;
			abc.readUnsignedShort();
			abc.readUnsignedShort();
			ints = intPool(abc);
			uints = uintPool(abc);
			doubles = doublePool(abc);
			strings = stringPool(abc);
			skipNamespaces(abc);
			skipNsSets(abc);
			names = multinames(abc, strings);
			skipMethods(abc);
			skipMetadata(abc);
			skipInstances(abc);
			skipScripts(abc);
			bodies = methodBodies(abc);
			i = 0;
			while (i < bodies.length)
			{
				if (run(mc, bodies[i] as ByteArray, names, strings, doubles, ints, uints))
				{
					return true;
				};
				i++;
			};
			return false;
		}

		private static function s24(b:ByteArray):int
		{
			var n:int;
			n = b.readUnsignedByte() | (b.readUnsignedByte() << 8) | (b.readUnsignedByte() << 16);
			if ((n & 0x800000) != 0)
			{
				n = int(uint(n) | 0xFF000000);
			};
			return n;
		}

		/**
		 * Walk a frame method. Jump offsets are ignored so every switch case
		 * runs; that reaches cameraParameters after randomSort and collects
		 * each songName for the jukebox titles.
		 */
		private static function run(mc:Object, code:ByteArray, names:Array, strings:Array, doubles:Array, ints:Array, uints:Array):Boolean
		{
			var stack:Array;
			var op:int;
			var idx:int;
			var argc:int;
			var value:*;
			var key:*;
			var name:String;
			var pending:Object;
			var n:int;
			var built:Object;
			var arr:Array;
			var titles:Object;
			var musicIds:Array;
			var songNames:Array;
			stack = [];
			pending = {};
			songNames = [];
			code.endian = Endian.LITTLE_ENDIAN;
			code.position = 0;
			while (code.bytesAvailable > 0)
			{
				op = code.readUnsignedByte();
				if (op == 0xD0)
				{
					stack.push(mc);
				}
				else if (op == 0xD1 || op == 0xD2 || op == 0xD3)
				{
					stack.push(null);
				}
				else if (op == 0xD4 || op == 0xD5 || op == 0xD6 || op == 0xD7)
				{
					safePop(stack);
				}
				else if (op == 0x62)
				{
					u30(code);
					stack.push(null);
				}
				else if (op == 0x63)
				{
					u30(code);
					safePop(stack);
				}
				else if (op == 0x30 || op == 0x29)
				{
					safePop(stack);
				}
				else if (op == 0x2B)
				{
					value = safePop(stack);
					key = safePop(stack);
					stack.push(value);
					stack.push(key);
				}
				else if (op == 0x1D || op == 0x47 || op == 0x02 || op == 0x09)
				{
				}
				else if (op == 0x08)
				{
					/* kill local */
					u30(code);
				}
				else if (op == 0x0C || op == 0x0D || op == 0x0E || op == 0x0F)
				{
					/* ifnlt / ifnge / ifngt / ifnle */
					safePop(stack);
					safePop(stack);
					s24(code);
				}
				else if (op == 0x48)
				{
					safePop(stack);
					return false;
				}
				else if (op == 0xEF)
				{
					code.readUnsignedByte();
					u30(code);
					code.readUnsignedByte();
					u30(code);
				}
				else if (op == 0xF0 || op == 0xF1)
				{
					u30(code);
				}
				else if (op == 0x10)
				{
					s24(code);
				}
				else if (op == 0x11 || op == 0x12)
				{
					safePop(stack);
					s24(code);
				}
				else if (op >= 0x13 && op <= 0x1A)
				{
					safePop(stack);
					safePop(stack);
					s24(code);
				}
				else if (op == 0x1B)
				{
					safePop(stack);
					s24(code);
					n = u30(code);
					while (n >= 0)
					{
						s24(code);
						n--;
					};
				}
				else if (op == 0x20 || op == 0x21)
				{
					stack.push(null);
				}
				else if (op == 0x26)
				{
					stack.push(true);
				}
				else if (op == 0x27)
				{
					stack.push(false);
				}
				else if (op == 0x24)
				{
					n = code.readUnsignedByte();
					stack.push(n >= 128 ? n - 256 : n);
				}
				else if (op == 0x25)
				{
					n = u30(code);
					stack.push(n >= 32768 ? n - 65536 : n);
				}
				else if (op == 0x2C)
				{
					idx = u30(code);
					stack.push(idx < strings.length ? strings[idx] : "");
				}
				else if (op == 0x2D)
				{
					idx = u30(code);
					stack.push(idx < ints.length ? ints[idx] : 0);
				}
				else if (op == 0x2E)
				{
					idx = u30(code);
					stack.push(idx < uints.length ? uints[idx] : 0);
				}
				else if (op == 0x2F)
				{
					idx = u30(code);
					stack.push(idx < doubles.length ? doubles[idx] : 0);
				}
				else if (op == 0x2A)
				{
					value = safePop(stack);
					stack.push(value);
					stack.push(value);
				}
				else if (op == 0x56)
				{
					argc = u30(code);
					arr = [];
					n = argc;
					while (n > 0)
					{
						arr.unshift(safePop(stack));
						n--;
					};
					stack.push(arr);
					if (stringArray(arr))
					{
						pending.musicList = arr;
					};
				}
				else if (op == 0x5D || op == 0x5E || op == 0x60)
				{
					u30(code);
					stack.push(null);
				}
				else if (op == 0x66)
				{
					idx = u30(code);
					if (runtimeName(int(multinameAt(names, idx).kind)))
					{
						safePop(stack);
					};
					safePop(stack);
					stack.push(null);
				}
				else if (op == 0x80 || op == 0x86 || op == 0x87)
				{
					u30(code);
				}
				else if (op == 0x82 || op == 0x85 || op == 0x70 || op == 0x73 || op == 0x74 || op == 0x75 || op == 0x76)
				{
				}
				else if (op == 0x91 || op == 0x93 || op == 0x96 || op == 0x97 || op == 0x90)
				{
					safePop(stack);
					stack.push(null);
				}
				else if (op == 0x94 || op == 0xC2)
				{
					u30(code);
				}
				else if (op == 0x95)
				{
					safePop(stack);
					stack.push(null);
				}
				else if (op == 0xAE || op == 0xAF || op == 0xA0 || op == 0xA1 || op == 0xA2 || op == 0xA3 || op == 0xA4 || op == 0xA5
					|| op == 0xA8 || op == 0xA9 || op == 0xAA || op == 0xAB || op == 0xAC || op == 0xAD
					|| op == 0xB0 || op == 0xB1 || op == 0xB2 || op == 0xB3 || op == 0xB4 || op == 0xB6 || op == 0xB7)
				{
					safePop(stack);
					safePop(stack);
					stack.push(null);
				}
				else if (op == 0xC0 || op == 0xC1 || op == 0xC3 || op == 0xC4)
				{
					safePop(stack);
					stack.push(null);
				}
				else if (op == 0x64)
				{
					stack.push(null);
				}
				else if (op == 0x65)
				{
					code.readUnsignedByte();
					stack.push(null);
				}
				else if (op == 0x6C)
				{
					u30(code);
					safePop(stack);
					stack.push(null);
				}
				else if (op == 0x6D)
				{
					u30(code);
					safePop(stack);
					safePop(stack);
				}
				else if (op == 0x32)
				{
					u30(code);
					u30(code);
					stack.push(false);
				}
				else if (op == 0x1C)
				{
					safePop(stack);
				}
				else if (op == 0x28)
				{
					stack.push(Number.NaN);
				}
				else if (op == 0x50)
				{
					u30(code);
					argc = u30(code);
					n = argc + 1;
					while (n > 0)
					{
						safePop(stack);
						n--;
					};
				}
				else if (op == 0x58)
				{
					u30(code);
					safePop(stack);
					stack.push(null);
				}
				else if (op == 0x4F || op == 0x46 || op == 0x4E || op == 0x45 || op == 0x4A)
				{
					idx = u30(code);
					argc = u30(code);
					arr = [];
					n = argc;
					while (n > 0)
					{
						arr.unshift(safePop(stack));
						n--;
					};
					if (runtimeName(int(multinameAt(names, idx).kind)))
					{
						safePop(stack);
					};
					safePop(stack);
					name = String(multinameAt(names, idx).name);
					if (op == 0x4A && name == "Array" && stringArray(arr))
					{
						pending.musicList = arr;
						stack.push(arr);
					}
					else if (op == 0x46 || op == 0x45 || op == 0x4A)
					{
						stack.push(null);
					};
				}
				else if (op == 0x41 || op == 0x42)
				{
					argc = u30(code);
					n = argc + 1;
					while (n > 0)
					{
						safePop(stack);
						n--;
					};
					stack.push(null);
				}
				else if (op == 0x49)
				{
					argc = u30(code);
					n = argc + 1;
					while (n > 0)
					{
						safePop(stack);
						n--;
					};
				}
				else if (op == 0x55)
				{
					argc = u30(code);
					built = {};
					n = argc;
					while (n > 0)
					{
						value = safePop(stack);
						key = safePop(stack);
						built[String(key)] = value;
						n--;
					};
					stack.push(built);
				}
				else if (op == 0x61 || op == 0x68)
				{
					idx = u30(code);
					value = safePop(stack);
					if (runtimeName(int(multinameAt(names, idx).kind)))
					{
						safePop(stack);
					};
					safePop(stack);
					name = String(multinameAt(names, idx).name);
					if (name == "stageMusic" || name == "loopLoc" || name == "cameraParameters" || name == "songName")
					{
						pending[name] = value;
						if (mc.v09b_frame_settled && name != "cameraParameters")
						{
							mc[name] = value;
						};
					};
					if (name == "songName" && value is String && String(value).length > 0)
					{
						songNames.push(String(value));
						mc.songName = String(value);
					};
					if (name == "cameraParameters" && value)
					{
						mc.cameraParameters = value;
						mc.v09b_frame_settled = true;
						if ("stageMusic" in pending)
						{
							mc.stageMusic = pending.stageMusic;
						};
						if ("loopLoc" in pending)
						{
							mc.loopLoc = pending.loopLoc;
						};
						if ("songName" in pending && pending.songName is String)
						{
							mc.songName = String(pending.songName);
						};
						musicIds = pending.musicList as Array;
						if (musicIds && songNames.length > 0)
						{
							titles = {};
							n = 0;
							while (n < musicIds.length && n < songNames.length)
							{
								titles[String(musicIds[n])] = String(songNames[n]);
								n++;
							};
							mc.v09b_song_titles = titles;
						};
					};
				}
				else
				{
					try
					{
						EngineRefs.gameLog("[v09b] frame op=0x" + op.toString(16) + " pos=" + code.position);
					}
					catch (logErr:*)
					{
					};
					return Boolean(mc.v09b_frame_settled);
				};
			};
			return Boolean(mc.v09b_frame_settled);
		}

		private static function safePop(stack:Array):*
		{
			if (!stack || stack.length < 1)
			{
				return null;
			};
			return stack.pop();
		}

		private static function stringArray(arr:Array):Boolean
		{
			var i:int;
			if (!arr || arr.length < 1)
			{
				return false;
			};
			i = 0;
			while (i < arr.length)
			{
				if (!(arr[i] is String) || String(arr[i]).length < 1)
				{
					return false;
				};
				i++;
			};
			return true;
		}

		private static function abcBlocks(swf:ByteArray):Array
		{
			var body:ByteArray;
			var sig:String;
			var header:int;
			var tag:int;
			var size:int;
			var start:int;
			var abcLen:int;
			var abc:ByteArray;
			var out:Array;
			out = [];
			swf.endian = Endian.LITTLE_ENDIAN;
			swf.position = 0;
			sig = swf.readUTFBytes(3);
			swf.readUnsignedByte();
			swf.readUnsignedInt();
			body = new ByteArray();
			if (sig == "CWS")
			{
				body.writeBytes(swf, 8);
				body.position = 0;
				body.uncompress(CompressionAlgorithm.ZLIB);
			}
			else if (sig == "ZWS")
			{
				body.writeBytes(swf, 8);
				body.position = 0;
				body.uncompress(CompressionAlgorithm.LZMA);
			}
			else
			{
				body.writeBytes(swf, 8);
			};
			body.endian = Endian.LITTLE_ENDIAN;
			body.position = 0;
			skipRect(body);
			body.readUnsignedShort();
			body.readUnsignedShort();
			while (body.bytesAvailable >= 2)
			{
				header = body.readUnsignedShort();
				tag = header >> 6;
				size = header & 0x3F;
				if (size == 0x3F)
				{
					size = body.readUnsignedInt();
				};
				if (tag == 0)
				{
					break;
				};
				start = body.position;
				if (tag == 82 && size > 5)
				{
					body.readUnsignedInt();
					while (body.bytesAvailable > 0 && body.readUnsignedByte() != 0)
					{
					};
					abcLen = size - (body.position - start);
					if (abcLen > 0)
					{
						abc = new ByteArray();
						abc.writeBytes(body, body.position, abcLen);
						out.push(abc);
					};
				}
				else if (tag == 72 && size > 0)
				{
					abc = new ByteArray();
					abc.writeBytes(body, body.position, size);
					out.push(abc);
				};
				body.position = start + size;
			};
			return out;
		}

		private static function skipRect(body:ByteArray):void
		{
			var nbits:int;
			var total:int;
			var nbytes:int;
			nbits = body.readUnsignedByte() >> 3;
			total = 5 + nbits * 4;
			nbytes = (total + 7) >> 3;
			body.position += nbytes - 1;
		}

		private static function u30(b:ByteArray):int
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
			while ((byte & 0x80) != 0);
			return result;
		}

		/** AVM2 integer pool entries are variable-length s32, not fixed 4-byte ints. */
		private static function s32(b:ByteArray):int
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
			while ((byte & 0x80) != 0 && shift < 35);
			if (shift < 32 && (byte & 0x40) != 0)
			{
				result |= uint(0xFFFFFFFF << shift);
			};
			return int(result);
		}

		private static function intPool(b:ByteArray):Array
		{
			var count:int;
			var out:Array;
			var i:int;
			count = u30(b);
			out = [0];
			i = 1;
			while (i < count)
			{
				out.push(s32(b));
				i++;
			};
			return out;
		}

		private static function uintPool(b:ByteArray):Array
		{
			var count:int;
			var out:Array;
			var i:int;
			count = u30(b);
			out = [0];
			i = 1;
			while (i < count)
			{
				out.push(u30(b));
				i++;
			};
			return out;
		}

		private static function doublePool(b:ByteArray):Array
		{
			var count:int;
			var out:Array;
			var i:int;
			count = u30(b);
			out = [0];
			i = 1;
			while (i < count)
			{
				out.push(b.readDouble());
				i++;
			};
			return out;
		}

		private static function stringPool(b:ByteArray):Array
		{
			var count:int;
			var out:Array;
			var i:int;
			var n:int;
			count = u30(b);
			out = [""];
			i = 1;
			while (i < count)
			{
				n = u30(b);
				out.push(b.readUTFBytes(n));
				i++;
			};
			return out;
		}

		private static function skipNamespaces(b:ByteArray):void
		{
			var count:int;
			var i:int;
			count = u30(b);
			i = 1;
			while (i < count)
			{
				b.readUnsignedByte();
				u30(b);
				i++;
			};
		}

		private static function skipNsSets(b:ByteArray):void
		{
			var count:int;
			var i:int;
			var n:int;
			var j:int;
			count = u30(b);
			i = 1;
			while (i < count)
			{
				n = u30(b);
				j = 0;
				while (j < n)
				{
					u30(b);
					j++;
				};
				i++;
			};
		}

		private static function multinames(b:ByteArray, strings:Array):Array
		{
			var count:int;
			var out:Array;
			var i:int;
			var kind:int;
			var nameIdx:int;
			var params:int;
			var label:String;
			count = u30(b);
			out = [{name: "", kind: 0}];
			i = 1;
			while (i < count)
			{
				kind = b.readUnsignedByte();
				nameIdx = 0;
				if (kind == 0x07 || kind == 0x0D)
				{
					u30(b);
					nameIdx = u30(b);
				}
				else if (kind == 0x0F || kind == 0x10)
				{
					nameIdx = u30(b);
				}
				else if (kind == 0x11 || kind == 0x12)
				{
				}
				else if (kind == 0x09 || kind == 0x0E)
				{
					nameIdx = u30(b);
					u30(b);
				}
				else if (kind == 0x1B || kind == 0x1C)
				{
					u30(b);
				}
				else if (kind == 0x1D)
				{
					u30(b);
					params = u30(b);
					while (params > 0)
					{
						u30(b);
						params--;
					};
				};
				label = nameIdx > 0 && nameIdx < strings.length ? strings[nameIdx] : "";
				out.push({name: label, kind: kind});
				i++;
			};
			return out;
		}

		/** RTQName / MultinameL need a runtime name on the stack. */
		private static function runtimeName(kind:int):Boolean
		{
			return (kind == 0x11 || kind == 0x12 || kind == 0x1B || kind == 0x1C);
		}

		private static function multinameAt(names:Array, idx:int):Object
		{
			var entry:*;
			if (idx < 0 || idx >= names.length)
			{
				return ({name: "", kind: 0});
			};
			entry = names[idx];
			if (entry is String)
			{
				return ({name: String(entry), kind: 0});
			};
			if (entry && ("name" in entry))
			{
				return (entry);
			};
			return ({name: "", kind: 0});
		}

		private static function skipMethods(b:ByteArray):void
		{
			var count:int;
			var i:int;
			var params:int;
			var flags:int;
			var opt:int;
			var j:int;
			count = u30(b);
			i = 0;
			while (i < count)
			{
				params = u30(b);
				u30(b);
				j = 0;
				while (j < params)
				{
					u30(b);
					j++;
				};
				u30(b);
				flags = b.readUnsignedByte();
				if ((flags & 0x08) != 0)
				{
					opt = u30(b);
					j = 0;
					while (j < opt)
					{
						u30(b);
						b.readUnsignedByte();
						j++;
					};
				};
				if ((flags & 0x80) != 0)
				{
					j = 0;
					while (j < params)
					{
						u30(b);
						j++;
					};
				};
				i++;
			};
		}

		private static function skipMetadata(b:ByteArray):void
		{
			var count:int;
			var i:int;
			var n:int;
			var j:int;
			count = u30(b);
			i = 0;
			while (i < count)
			{
				u30(b);
				n = u30(b);
				j = 0;
				while (j < n)
				{
					u30(b);
					u30(b);
					j++;
				};
				i++;
			};
		}

		private static function skipTraits(b:ByteArray):void
		{
			var count:int;
			var i:int;
			var kindByte:int;
			var kind:int;
			var meta:int;
			var vindex:int;
			count = u30(b);
			i = 0;
			while (i < count)
			{
				u30(b);
				kindByte = b.readUnsignedByte();
				kind = kindByte & 0x0F;
				if (kind == 0 || kind == 6)
				{
					u30(b);
					u30(b);
					vindex = u30(b);
					if (vindex != 0)
					{
						b.readUnsignedByte();
					};
				}
				else if (kind == 1 || kind == 2 || kind == 3)
				{
					u30(b);
					u30(b);
				}
				else if (kind == 4 || kind == 5)
				{
					u30(b);
					u30(b);
				};
				if ((kindByte & 0x40) != 0)
				{
					meta = u30(b);
					while (meta > 0)
					{
						u30(b);
						meta--;
					};
				};
				i++;
			};
		}

		private static function skipInstances(b:ByteArray):void
		{
			var count:int;
			var i:int;
			var flags:int;
			var n:int;
			count = u30(b);
			i = 0;
			while (i < count)
			{
				u30(b);
				u30(b);
				flags = b.readUnsignedByte();
				if ((flags & 0x08) != 0)
				{
					u30(b);
				};
				n = u30(b);
				while (n > 0)
				{
					u30(b);
					n--;
				};
				u30(b);
				skipTraits(b);
				i++;
			};
			i = 0;
			while (i < count)
			{
				u30(b);
				skipTraits(b);
				i++;
			};
		}

		private static function skipScripts(b:ByteArray):void
		{
			var count:int;
			var i:int;
			count = u30(b);
			i = 0;
			while (i < count)
			{
				u30(b);
				skipTraits(b);
				i++;
			};
		}

		private static function methodBodies(b:ByteArray):Array
		{
			var count:int;
			var i:int;
			var codeLen:int;
			var code:ByteArray;
			var exc:int;
			var out:Array;
			count = u30(b);
			out = [];
			i = 0;
			while (i < count)
			{
				u30(b);
				u30(b);
				u30(b);
				u30(b);
				u30(b);
				codeLen = u30(b);
				code = new ByteArray();
				code.writeBytes(b, b.position, codeLen);
				b.position += codeLen;
				exc = u30(b);
				while (exc > 0)
				{
					u30(b);
					u30(b);
					u30(b);
					u30(b);
					u30(b);
					exc--;
				};
				skipTraits(b);
				out.push(code);
				i++;
			};
			return out;
		}
	}
}
