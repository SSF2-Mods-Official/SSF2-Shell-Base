package
{
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	/**
	 * Loads the 11 Perhaps Sandbag costumes + Haitam's Google Chrome alt from costumes.json,
	 * and converts any vanilla-format Sandbag costume (Default, vanilla alts, Color Vault,
	 * Palette Maker, or team metal) to the 76/52-color Perhaps Sandbag base so they render
	 * pixel-identically on the color-separated 1.4.0.1 Sandbag sprites.
	 */
	public class PerhapsCostumeConverter
	{
		public static const COSTUMES_REL:String = "data/ssf2mm/perhaps_sandbag/costumes.json";

		// 76 base colors of Perhaps Sandbag sprites
		private static const BASE_BODY:Array = [
			0xFFF0F0FF, 0xFFE3E1EE, 0xFFCDCCD5, 0xFFABA9B5, 0xFF8D8B94, 0xFF605E69, 0xFF2D2E33,
			0xFFFFFFFF, 0xFF0A0A0B,
			0xFFFFCCC5, 0xFFFFAFA4, 0xFFFF9182, 0xFFA04134,
			0xFF2B2B2D,
			0xFF99C5FF, 0xFF4D99FC, 0xFF2266C0, 0xFF10468C, 0xFF072B59, 0xFF031630, 0xFF000915,
			0xFFA659F9, 0xFF8740D2, 0xFF592293, 0xFF3D136A, 0xFF260A44, 0xFF0B0215,
			0xFFFDC34F, 0xFFF0A320, 0xFFD7731C, 0xFF9A4012, 0xFF612709, 0xFF2A1104,
			0xFFEF75FF, 0xFFE739FE, 0xFFBD1AD2, 0xFF840E93, 0xFF5E0969, 0xFF2D0432, 0xFF19021C,
			0xFF8DCA12, 0xFF6CA005, 0xFF446404, 0xFF314904, 0xFF131C03,
			0xFFBAC7FF, 0xFF0C184D, 0xFF040B2A,
			0xFFFFF4DC, 0xFFFCD178, 0xFFF4AD09, 0xFFD67E0A, 0xFFA76307,
			0xFFBFC9BD, 0xFF869684, 0xFF4C634B, 0xFF31402F, 0xFF1B2B19, 0xFF0B110B,
			0xFFF52466, 0xFFC8144D, 0xFF9B0E3B, 0xFF6A0A29, 0xFF560620, 0xFF320312,
			0xFF1F5DF9, 0xFF1242BD, 0xFF0B2D84, 0xFF08215E, 0xFF021134, 0xFF010817,
			0xFFDFFFF3, 0xFF8AFCD0, 0xFF19E194, 0xFF10A46B, 0xFF056641
		];

		// Corresponding vanilla 1.4.0.1 RGB for each of the 76 BASE_BODY entries
		private static const VANILLA_BODY_FOR_BASE:Array = [
			// [0..6] Main body
			0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
			// [7..8] Right eye
			0xFFFFFFFF, 0xFF0A0A0B,
			// [9..12] Blush
			0xFFFFCCC5, 0xFFFFAFA4, 0xFFFF9182, 0xFF7A2F25,
			// [13] Right eye dark shade
			0xFF313339,
			// [14..20] Top seam -> vanilla body ramp
			0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF43424A, 0xFF19191C,
			// [21..26] Top strap -> vanilla body ramp
			0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
			// [27..32] Top cap -> vanilla body ramp
			0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
			// [33..39] Bottom seam -> vanilla body ramp
			0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
			// [40..44] Bottom base -> vanilla body ramp
			0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
			// [45..47] Left eye -> vanilla eye ramp
			0xFFFFFFFF, 0xFF313339, 0xFF0A0A0B,
			// [48..52] FS Right eye
			0xFFFFFFFF, 0xFFFCD178, 0xFFF4AD09, 0xFFD67E0A, 0xFFA76307,
			// [53..58] Bandage wpatch0
			0xFFF1F1F1, 0xFFD3D3D3, 0xFFA6A6A6, 0xFF737373, 0xFF484848, 0xFF1F1F1F,
			// [59..70] Bat (keep identity on vanilla costumes)
			0xFFF52466, 0xFFC8144D, 0xFF9B0E3B, 0xFF6A0A29, 0xFF560620, 0xFF320312,
			0xFF1F5DF9, 0xFF1242BD, 0xFF0B2D84, 0xFF08215E, 0xFF021134, 0xFF010817,
			// [71..75] FS Left eye
			0xFFFFFFFF, 0xFFFCD178, 0xFFF4AD09, 0xFFD67E0A, 0xFFA76307
		];

		// 52 base colors of Perhaps Sandbag PA / CSS portrait
		private static const BASE_PA:Array = [
			0xFFF0F0FF, 0xFFE3E1EE, 0xFFCDCCD5, 0xFFABA9B5, 0xFF8D8B94, 0xFF605E69, 0xFF2D2E33,
			0xFFFFFFFF, 0xFFD3D3D3, 0xFF9F9F9F, 0xFF636363, 0xFF2B2B2F, 0xFF0A0A0B, 0xFF2B2B2D,
			0xFF99C5FF, 0xFF4D99FC, 0xFF2266C0, 0xFF10468C, 0xFF072B59, 0xFF031630, 0xFF000915,
			0xFFA659F9, 0xFF8740D2, 0xFF592293, 0xFF3D136A, 0xFF260A44, 0xFF0B0215,
			0xFFFDC34F, 0xFFF0A320, 0xFFD7731C, 0xFF9A4012, 0xFF612709, 0xFF2A1104,
			0xFFEF75FF, 0xFFE739FE, 0xFF840E93, 0xFF5E0969, 0xFF2D0432, 0xFF19021C,
			0xFFC5FB5A, 0xFF8DCA12, 0xFF6CA005, 0xFF446404, 0xFF314904, 0xFF131C03,
			0xFFBAC7FF, 0xFF788BE1, 0xFF3B55C6, 0xFF1A2C7E, 0xFF0C184D, 0xFF06113E, 0xFF040B2A
		];

		// Corresponding vanilla 1.4.0.1 PA RGB for each of the 52 BASE_PA entries
		private static const VANILLA_PA_FOR_BASE:Array = [
			// [0..6] Main body
			0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
			// [7..13] Right eye
			0xFFFFFFFF, 0xFFCDCDCF, 0xFF949498, 0xFF5F5F64, 0xFF29292B, 0xFF0A0A0B, 0xFF313339,
			// [14..20] Top seam -> vanilla body ramp
			0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF43424A, 0xFF19191C,
			// [21..26] Top strap -> vanilla body ramp
			0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
			// [27..32] Top cap -> vanilla body ramp
			0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
			// [33..38] Bottom seam -> vanilla body ramp
			0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
			// [39..44] Bottom base -> vanilla body ramp
			0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
			// [45..51] Left eye -> vanilla PA eye ramp
			0xFFFFFFFF, 0xFFCDCDCF, 0xFF949498, 0xFF5F5F64, 0xFF313339, 0xFF29292B, 0xFF0A0A0B
		];

		private var m_nativeCostumes:Array;

		public function PerhapsCostumeConverter()
		{
			m_nativeCostumes = [];
		}

		public function loadNativeCostumes():Boolean
		{
			m_nativeCostumes = [];
			var f:File = File.applicationDirectory.resolvePath(COSTUMES_REL);
			if (!f.exists)
			{
				trace("[perhaps_sandbag] missing " + COSTUMES_REL);
				return false;
			}
			try
			{
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.READ);
				var raw:String = fs.readUTFBytes(fs.bytesAvailable);
				fs.close();
				var parsed:* = JSON.parse(raw);
				if (parsed is Array)
				{
					m_nativeCostumes = parsed as Array;
					trace("[perhaps_sandbag] loaded native costumes=" + m_nativeCostumes.length);
					return true;
				}
			}
			catch (err:*)
			{
				trace("[perhaps_sandbag] costumes.json parse failed " + err);
			}
			return false;
		}

		public function get nativeCostumes():Array
		{
			return m_nativeCostumes;
		}

		/**
		 * Returns true if the costume already targets the 76/52-color Perhaps Sandbag base.
		 */
		public static function isAlreadyPerhaps(costume:Object):Boolean
		{
			if (!costume)
			{
				return false;
			}
			if (costume.perhapsNative === true || costume._perhapsConverted === true)
			{
				return true;
			}
			var ps:Object = costume.paletteSwap;
			if (ps && ps.colors is Array && (ps.colors as Array).length >= 40)
			{
				// Check if it contains the signature top-cap orange 0xFFFDC34F or top-seam blue 0xFF99C5FF
				var arr:Array = ps.colors as Array;
				var i:int = 0;
				while (i < arr.length)
				{
					var c:uint = uint(arr[i]) & 0xFFFFFF;
					if (c == 0xFDC34F || c == 0x99C5FF || c == 0xEF75FF)
					{
						return true;
					}
					i++;
				}
			}
			return false;
		}

		/**
		 * Clones a vanilla or Color Vault Sandbag costume and converts its paletteSwap &
		 * paletteSwapPA to target the Perhaps Sandbag 76/52-color base sprites while
		 * preserving its exact visual appearance.
		 */
		public static function convertCostume(src:Object):Object
		{
			if (!src || isAlreadyPerhaps(src))
			{
				return src;
			}
			var out:Object = {};
			var k:String;
			for (k in src)
			{
				out[k] = src[k];
			}
			out._perhapsConverted = true;

			var bodyMap:Object = buildSwapMap(src.paletteSwap);
			var paMap:Object = buildSwapMap(src.paletteSwapPA);
			// If PA swap is missing/empty, fall back to body swap map (matches engine behavior)
			var hasPa:Boolean = hasAnyKey(paMap);

			out.paletteSwap = {
				"colors": BASE_BODY.concat(),
				"replacements": mapArray(VANILLA_BODY_FOR_BASE, bodyMap)
			};
			if (src.paletteSwap && src.paletteSwap.textureMasks is Array)
			{
				out.paletteSwap.textureMasks = (src.paletteSwap.textureMasks as Array).concat();
			}
			out.paletteSwapPA = {
				"colors": BASE_PA.concat(),
				"replacements": mapArray(VANILLA_PA_FOR_BASE, hasPa ? paMap : bodyMap, bodyMap)
			};
			if (src.paletteSwapPA && src.paletteSwapPA.textureMasks is Array)
			{
				out.paletteSwapPA.textureMasks = (src.paletteSwapPA.textureMasks as Array).concat();
			}
			return out;
		}

		// Pre-1.4.0.1 Sandbag base RGB -> 1.4.0.1 vanilla Sandbag base RGB aliases
		// (Fixes old Color Vault Sandbag costumes that broke when 1.4.0.1 resprited Sandbag)
		private static const LEGACY_TO_1401:Array = [
			[0xE3E1EE, 0xD6D4E2],
			[0xCDCCD5, 0xB9B8C3],
			[0xABA9B5, 0x9795A0],
			[0x8D8B94, 0x6E6C74],
			[0x605E69, 0x43424A],
			[0x2D2E33, 0x19191C],
			[0x2B2B2D, 0x313339],
			[0x313339, 0x5F6370],
			[0x2B2B2D, 0x5F6370],
			[0xD3D3D3, 0xCDCDCF],
			[0x9F9F9F, 0x949498],
			[0x636363, 0x5F5F64],
			[0x2B2B2F, 0x29292B],
			[0xA04134, 0x7A2F25]
		];

		/**
		 * Fixes pre-1.4.0.1 Sandbag costumes (such as older Color Vault entries) so they
		 * also match 1.4.0.1 vanilla Sandbag's base RGBs even when Perhaps Sandbag is OFF.
		 */
		public static function normalizeForVanilla1401(src:Object):Object
		{
			if (!src || isAlreadyPerhaps(src))
			{
				return src;
			}
			var ps:Object = src.paletteSwap;
			var pa:Object = src.paletteSwapPA;
			var psFix:Object = addLegacyAliasesToBlock(ps);
			var paFix:Object = addLegacyAliasesToBlock(pa);
			if (psFix === ps && paFix === pa)
			{
				return src;
			}
			var out:Object = {};
			var k:String;
			for (k in src)
			{
				out[k] = src[k];
			}
			if (psFix)
			{
				out.paletteSwap = psFix;
			}
			if (paFix)
			{
				out.paletteSwapPA = paFix;
			}
			return out;
		}

		private static function addLegacyAliasesToBlock(block:Object):Object
		{
			if (!block || !(block.colors is Array) || !(block.replacements is Array))
			{
				return block;
			}
			var cols:Array = block.colors as Array;
			var repls:Array = block.replacements as Array;
			var n:int = cols.length < repls.length ? cols.length : repls.length;
			if (n == 0)
			{
				return block;
			}
			var byRgb:Object = {};
			var i:int = 0;
			while (i < n)
			{
				byRgb[uint(cols[i]) & 0xFFFFFF] = 0xFF000000 | (uint(repls[i]) & 0xFFFFFF);
				i++;
			}
			var addCols:Array = [];
			var addRepls:Array = [];
			var j:int = 0;
			while (j < LEGACY_TO_1401.length)
			{
				var pair:Array = LEGACY_TO_1401[j] as Array;
				var oldKey:uint = uint(pair[0]);
				var newKey:uint = uint(pair[1]);
				if (byRgb.hasOwnProperty(oldKey) && !byRgb.hasOwnProperty(newKey))
				{
					var rv:uint = uint(byRgb[oldKey]);
					byRgb[newKey] = rv;
					addCols.push(0xFF000000 | newKey);
					addRepls.push(rv);
				}
				j++;
			}
			if (addCols.length == 0)
			{
				return block;
			}
			return {
				"colors": cols.concat(addCols),
				"replacements": repls.concat(addRepls)
			};
		}

		private static function buildSwapMap(block:Object):Object
		{
			var map:Object = {};
			if (!block || !(block.colors is Array) || !(block.replacements is Array))
			{
				return map;
			}
			var cols:Array = block.colors as Array;
			var repls:Array = block.replacements as Array;
			var n:int = cols.length < repls.length ? cols.length : repls.length;
			var i:int = 0;
			while (i < n)
			{
				var ck:uint = uint(cols[i]) & 0xFFFFFF;
				var rv:uint = 0xFF000000 | (uint(repls[i]) & 0xFFFFFF);
				map[ck] = rv;
				i++;
			}
			// Alias any pre-1.4.0.1 Sandbag base grays to their 1.4.0.1 equivalents so old
			// Color Vault costumes convert cleanly onto the Perhaps Sandbag base too.
			var j:int = 0;
			while (j < LEGACY_TO_1401.length)
			{
				var pair:Array = LEGACY_TO_1401[j] as Array;
				var oldKey:uint = uint(pair[0]);
				var newKey:uint = uint(pair[1]);
				if (map.hasOwnProperty(oldKey) && !map.hasOwnProperty(newKey))
				{
					map[newKey] = map[oldKey];
				}
				j++;
			}
			return map;
		}

		private static function hasAnyKey(obj:Object):Boolean
		{
			var k:String;
			for (k in obj)
			{
				return true;
			}
			return false;
		}

		private static function mapArray(vanillaRef:Array, primaryMap:Object, fallbackMap:Object = null):Array
		{
			var out:Array = [];
			var i:int = 0;
			var n:int = vanillaRef.length;
			while (i < n)
			{
				var vCol:uint = uint(vanillaRef[i]);
				var key:uint = vCol & 0xFFFFFF;
				if (primaryMap && primaryMap.hasOwnProperty(key))
				{
					out.push(uint(primaryMap[key]));
				}
				else if (fallbackMap && fallbackMap.hasOwnProperty(key))
				{
					out.push(uint(fallbackMap[key]));
				}
				else
				{
					out.push(vCol);
				}
				i++;
			}
			return out;
		}
	}
}
