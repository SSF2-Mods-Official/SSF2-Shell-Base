package com.sbxmod.paletteMaker
{
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.net.SharedObject;
	import flash.utils.Dictionary;

	/**
	 * Curated Simple Mode definitions, persistent Simple/Advanced toggle,
	 * creator profile, UI theme presets, custom user groups, and palette math.
	 */
	public class SimplePaletteData
	{
		private static var s_modeLoaded:Boolean = false;
		private static var s_isSimpleMode:Boolean = false;
		private static var s_profileLoaded:Boolean = false;
		private static var s_creatorName:String = "";
		private static var s_creatorPrompted:Boolean = false;
		private static var s_themeId:String = "auto";
		private static var s_customThemeColor:uint = 0x3BA644;
		private static var s_showHiddenColorSprites:Boolean = false;
		private static var s_hideExtraSprites:Boolean = false;
		private static var s_devMode:Boolean = false;
		private static var s_lastCharacter:String = "mario";
		private static var s_artBgMode:String = "semi";

		/** Art preview background modes selectable in Settings. */
		public static const ART_BG_MODES:Array = [
			{ id: "semi",          label: "Semi-Transparent (Default)" },
			{ id: "none",          label: "Transparent (Stage BG)" },
			{ id: "checker",       label: "Dark Checkerboard" },
			{ id: "checker_light", label: "Light Checkerboard" },
			{ id: "dark",          label: "Solid Dark" },
			{ id: "light",         label: "Solid Light" },
			{ id: "chroma",        label: "Chroma Green" }
		];

		[Embed(source="simple_vanilla_groups.json", mimeType="application/octet-stream")]
		private static var VanillaGroupsAsset:Class;
		private static var s_vanillaGroupsCache:Object = null;

		[Embed(source="simple_vanilla_sprites.json", mimeType="application/octet-stream")]
		private static var VanillaSpritesAsset:Class;
		private static var s_vanillaSpritesCache:Object = null;

		[Embed(source="simple_vanilla_fx.json", mimeType="application/octet-stream")]
		private static var VanillaFxAsset:Class;
		private static var s_vanillaFxCache:Object = null;

		private static var s_expansionIndexLoaded:Boolean = false;
		private static var s_expansionList:Array = [];
		private static var s_expansionById:Object = {};
		private static var s_expansionColorGroupsCache:Object = {};

		/** All 47 vanilla fighters with real recolors & hand-curated body-part color groups. */
		public static const SUPPORTED_CHARACTERS:Array = [
			"mario", "luigi", "peach", "bowser", "gigabowser", "yoshi", "wario", "waluigi",
			"link", "zelda", "sheik", "ganondorf",
			"gameandwatch",
			"pikachu", "jigglypuff", "pichu", "lucario",
			"kirby", "dedede", "metaknight", "bandanadee",
			"falco", "krystal",
			"samus", "zamus",
			"captainfalcon", "ness", "pit", "isaac", "chibirobo",
			"sonic", "tails", "megaman", "ryu", "pacman", "lloyd", "simon", "bomberman", "blackmage", "sora", "rayman",
			"goku", "luffy", "naruto", "ichigo", "sandbag"
		];

		/** Snapshot preserved across a Training Mode TEST session so Quit returns right back to Custom Colors. */
		public static var pendingTestResume:Object = null;

		/** Save per-character Temp draft in SharedObject (never written to <char>.json so it never appears in costume lists). */
		public static function saveTempDraft(statsName:String, draft:Object):void
		{
			if (!statsName || !draft) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return;
				if (!so.data.simpleTempDrafts)
				{
					so.data.simpleTempDrafts = {};
				};
				so.data.simpleTempDrafts[statsName.toLowerCase()] = draft;
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		/** Load per-character Temp draft from SharedObject, or null if none exists yet. */
		public static function loadTempDraft(statsName:String):Object
		{
			if (!statsName) return null;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data && so.data.simpleTempDrafts)
				{
					return so.data.simpleTempDrafts[statsName.toLowerCase()];
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		/** Selectable UI themes in the Profile popup. */
		public static const THEMES:Array = [
			{ id: "vault",    name: "Vault Green",  swatch: 0x3BA644, dark: 0x0C3A10, barTop: 0x165E1C, barBot: 0x0A2E0E, box: 0x1B6622, boxHover: 0x2E8F36, boxSel: 0x3BA644, accent: 0x7AD67E, border: 0x56B85C },
			{ id: "cobalt",   name: "Smash Blue",   swatch: 0x2563EB, dark: 0x0D1E42, barTop: 0x183878, barBot: 0x0A1633, box: 0x1B3B7A, boxHover: 0x2956AD, boxSel: 0x336CE0, accent: 0x7CC4FF, border: 0x4D8BFF },
			{ id: "crimson",  name: "Crimson Red",  swatch: 0xDC2626, dark: 0x3F0D0D, barTop: 0x781818, barBot: 0x2E0909, box: 0x7A1B1B, boxHover: 0xA82828, boxSel: 0xCC3333, accent: 0xFF8A8A, border: 0xE85555 },
			{ id: "royal",    name: "Royal Purple", swatch: 0x9333EA, dark: 0x2A0F45, barTop: 0x531E85, barBot: 0x1E0B33, box: 0x56208A, boxHover: 0x7830BD, boxSel: 0x9342E0, accent: 0xD2A0FF, border: 0xAE6BFF },
			{ id: "gold",     name: "Star Gold",    swatch: 0xEAB308, dark: 0x3D2D06, barTop: 0x75570E, barBot: 0x2E2104, box: 0x7A5A10, boxHover: 0xA87C18, boxSel: 0xCC991E, accent: 0xFFE678, border: 0xF0C238 },
			{ id: "cyan",     name: "Cyber Cyan",   swatch: 0x06B6D4, dark: 0x08333D, barTop: 0x0F6073, barBot: 0x06252D, box: 0x12667A, boxHover: 0x1B8FA8, boxSel: 0x22B2CF, accent: 0x80F0FF, border: 0x45D4EB },
			{ id: "rose",     name: "Peach Pink",   swatch: 0xEC4899, dark: 0x420E28, barTop: 0x7D1B4D, barBot: 0x300A1D, box: 0x821F52, boxHover: 0xB32E73, boxSel: 0xDB3E90, accent: 0xFFA3D1, border: 0xF26CB0 },
			{ id: "obsidian", name: "Obsidian",     swatch: 0x64748B, dark: 0x11151C, barTop: 0x252D3B, barBot: 0x0C0F14, box: 0x262E3D, boxHover: 0x3B475E, boxSel: 0x4E5D7A, accent: 0xCBD5E1, border: 0x7B8CA6 }
		];

		public static function get isSimpleMode():Boolean
		{
			return true;
		}

		public static function set isSimpleMode(val:Boolean):void
		{
			s_modeLoaded = true;
			s_isSimpleMode = true;
		}

		private static function ensureProfileLoaded():void
		{
			if (s_profileLoaded) return;
			s_profileLoaded = true;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data)
				{
					if (so.data.hasOwnProperty("simpleCreatorName"))
					{
						s_creatorName = String(so.data.simpleCreatorName || "");
					};
					if (so.data.hasOwnProperty("simpleCreatorPrompted"))
					{
						s_creatorPrompted = so.data.simpleCreatorPrompted == true;
					};
					if (so.data.hasOwnProperty("simpleThemeId") && so.data.simpleThemeId)
					{
						s_themeId = String(so.data.simpleThemeId);
					};
					if (so.data.hasOwnProperty("simpleCustomThemeColor"))
					{
						s_customThemeColor = uint(so.data.simpleCustomThemeColor) & 0x00FFFFFF;
					};
					if (so.data.hasOwnProperty("simpleShowHiddenSprites"))
					{
						s_showHiddenColorSprites = so.data.simpleShowHiddenSprites == true;
					};
					if (so.data.hasOwnProperty("simpleHideExtraSprites"))
					{
						s_hideExtraSprites = so.data.simpleHideExtraSprites == true;
					};
					if (so.data.hasOwnProperty("simpleDevMode"))
					{
						s_devMode = so.data.simpleDevMode == true;
					};
					if (so.data.hasOwnProperty("simpleLastChar") && so.data.simpleLastChar is String && isSupported(String(so.data.simpleLastChar)))
					{
						s_lastCharacter = String(so.data.simpleLastChar).toLowerCase();
					};
					if (so.data.hasOwnProperty("simpleArtBgMode") && so.data.simpleArtBgMode && so.data.simpleArtBgV2 == true)
					{
						s_artBgMode = String(so.data.simpleArtBgMode);
					};
				};
			}
			catch (err:*)
			{
			};
		}

		public static function get creatorName():String
		{
			ensureProfileLoaded();
			return s_creatorName;
		}

		public static function set creatorName(val:String):void
		{
			ensureProfileLoaded();
			s_creatorName = val ? PaletteMakerUtils.trimString(val) : "";
			s_creatorPrompted = true;
			saveProfileToSo();
		}

		public static function get needsFirstTimeCreatorPrompt():Boolean
		{
			ensureProfileLoaded();
			return (!s_creatorPrompted && (!s_creatorName || s_creatorName.length == 0));
		}

		public static function markCreatorPrompted():void
		{
			ensureProfileLoaded();
			s_creatorPrompted = true;
			saveProfileToSo();
		}

		public static function get uiThemeId():String
		{
			ensureProfileLoaded();
			return s_themeId;
		}

		public static function set uiThemeId(val:String):void
		{
			ensureProfileLoaded();
			s_themeId = val ? val : "vault";
			saveProfileToSo();
		}

		public static function get customThemeColor():uint
		{
			ensureProfileLoaded();
			return s_customThemeColor;
		}

		public static function set customThemeColor(val:uint):void
		{
			ensureProfileLoaded();
			s_customThemeColor = val & 0x00FFFFFF;
			s_themeId = "custom";
			saveProfileToSo();
		}

		public static function buildCustomTheme(rgb:uint):Object
		{
			var r:int = (rgb >> 16) & 0xFF;
			var g:int = (rgb >> 8) & 0xFF;
			var b:int = rgb & 0xFF;
			var hsv:Object = rgbToHsv(r, g, b);
			var h:Number = hsv.h;
			var s:Number = hsv.s;
			var v:Number = Math.max(25, hsv.v);

			var mk:Function = function(satScale:Number, valTarget:Number):uint
			{
				var c:Object = hsvToRgb(h, Math.min(100, s * satScale), Math.max(6, Math.min(100, valTarget)));
				return ((c.r & 0xFF) << 16) | ((c.g & 0xFF) << 8) | (c.b & 0xFF);
			};

			return {
				id: "custom",
				name: "Custom (" + toRgbHex(r, g, b) + ")",
				swatch: rgb & 0x00FFFFFF,
				dark: mk(1.0, Math.min(28, v * 0.34)),
				barTop: mk(0.95, Math.min(48, v * 0.56)),
				barBot: mk(1.0, Math.min(20, v * 0.25)),
				box: mk(0.92, Math.min(52, v * 0.62)),
				boxHover: mk(0.95, Math.min(68, v * 0.80)),
				boxSel: mk(0.95, Math.min(78, v * 0.92)),
				accent: mk(0.55, Math.min(98, Math.max(76, v * 1.15))),
				border: mk(0.75, Math.min(88, Math.max(62, v * 0.98)))
			};
		}

		/** Signature accent color per fighter when UI theme is set to Match Fighter ("auto"). */
		public static const CHARACTER_ACCENTS:Object = {
			"mario":         0xE52521,
			"luigi":         0x2FB540,
			"peach":         0xEC6CA8,
			"bowser":        0xD97706,
			"gigabowser":    0x991B1B,
			"yoshi":         0x45C43E,
			"wario":         0xD4A017,
			"waluigi":       0x7E22CE,
			"link":          0x2F9E44,
			"zelda":         0xA855F7,
			"sheik":         0x4361EE,
			"ganondorf":     0x7F1D1D,
			"gameandwatch":  0x64748B,
			"pikachu":       0xEAB308,
			"jigglypuff":    0xF472B6,
			"pichu":         0xFACC15,
			"lucario":       0x2563EB,
			"kirby":         0xEC4899,
			"dedede":        0xDC2626,
			"metaknight":    0x4F46E5,
			"bandanadee":    0xF97316,
			"falco":         0x2563EB,
			"krystal":       0x06B6D4,
			"samus":         0xEA580C,
			"zamus":         0x0EA5E9,
			"captainfalcon": 0x1D4ED8,
			"ness":          0xDC2626,
			"pit":           0x0284C7,
			"isaac":         0xD97706,
			"chibirobo":     0x06B6D4,
			"sonic":         0x1D4ED8,
			"tails":         0xF59E0B,
			"megaman":       0x0284C7,
			"ryu":           0xB91C1C,
			"pacman":        0xEAB308,
			"lloyd":         0xDC2626,
			"simon":         0x9A3412,
			"bomberman":     0x3B82F6,
			"blackmage":     0x2563EB,
			"sora":          0xDC2626,
			"rayman":        0x9333EA,
			"goku":          0xF97316,
			"luffy":         0xDC2626,
			"naruto":        0xF97316,
			"ichigo":        0xEA580C,
			"sandbag":       0x64748B
		};

		public static function getAccentColorForCharacter(statsName:String):uint
		{
			var key:String = statsName ? statsName.toLowerCase() : "";
			if (CHARACTER_ACCENTS.hasOwnProperty(key))
			{
				return uint(CHARACTER_ACCENTS[key]);
			};
			return 0x3BA644;
		}

		public static function getCurrentTheme(statsName:String = ""):Object
		{
			ensureProfileLoaded();
			if (s_themeId == "auto")
			{
				var t:Object = buildCustomTheme(getAccentColorForCharacter(statsName));
				t.id = "auto";
				t.name = "Match Fighter";
				return t;
			};
			if (s_themeId == "custom")
			{
				return buildCustomTheme(s_customThemeColor);
			};
			for (var i:int = 0; i < THEMES.length; i++)
			{
				if (THEMES[i].id == s_themeId)
				{
					return THEMES[i];
				};
			};
			return THEMES[0];
		}

		public static function get showHiddenColorSprites():Boolean
		{
			ensureProfileLoaded();
			return s_showHiddenColorSprites;
		}

		public static function set showHiddenColorSprites(val:Boolean):void
		{
			ensureProfileLoaded();
			s_showHiddenColorSprites = val;
			saveProfileToSo();
		}

		public static function get devMode():Boolean
		{
			ensureProfileLoaded();
			return s_devMode;
		}

		public static function set devMode(val:Boolean):void
		{
			ensureProfileLoaded();
			s_devMode = val;
			saveProfileToSo();
		}

		public static function get hideExtraSprites():Boolean
		{
			ensureProfileLoaded();
			return s_hideExtraSprites;
		}

		public static function set hideExtraSprites(val:Boolean):void
		{
			ensureProfileLoaded();
			s_hideExtraSprites = val;
			saveProfileToSo();
		}

		public static function get lastCharacter():String
		{
			ensureProfileLoaded();
			return isSupported(s_lastCharacter) ? s_lastCharacter : "mario";
		}

		public static function set lastCharacter(val:String):void
		{
			ensureProfileLoaded();
			if (val && isSupported(val))
			{
				s_lastCharacter = val.toLowerCase();
				saveProfileToSo();
			};
		}

		public static function get artBgMode():String
		{
			ensureProfileLoaded();
			return s_artBgMode;
		}

		public static function set artBgMode(val:String):void
		{
			ensureProfileLoaded();
			s_artBgMode = val ? val : "none";
			saveProfileToSo();
		}

		public static function getArtBgLabel(id:String):String
		{
			for (var i:int = 0; i < ART_BG_MODES.length; i++)
			{
				if (ART_BG_MODES[i].id == id) return String(ART_BG_MODES[i].label);
			};
			return String(ART_BG_MODES[0].label);
		}

		/** Per-character stage (defaults to StudioHomeStages.homeStageFor). */
		public static function getStageForCharacter(statsName:String):String
		{
			var key:String = statsName ? statsName.toLowerCase() : "";
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data && so.data.simpleCharStudio && so.data.simpleCharStudio[key])
				{
					var saved:String = String(so.data.simpleCharStudio[key].stage || "");
					if (saved.length > 0) return saved;
				};
			}
			catch (err:*)
			{
			};
			var home:String = StudioHomeStages.homeStageFor(key);
			return (home && home.length > 0) ? home : "restarea";
		}

		public static function setStageForCharacter(statsName:String, stageId:String):void
		{
			var key:String = statsName ? statsName.toLowerCase() : "";
			if (!key) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return;
				if (!so.data.simpleCharStudio) so.data.simpleCharStudio = {};
				var rec:Object = so.data.simpleCharStudio[key] || {};
				rec.stage = stageId ? stageId : "";
				// Changing stage resets custom song override so the new stage's default music plays
				rec.song = "";
				so.data.simpleCharStudio[key] = rec;
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		/** Per-character custom song override (empty = use stage default music). */
		public static function getSongForCharacter(statsName:String):String
		{
			var key:String = statsName ? statsName.toLowerCase() : "";
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data && so.data.simpleCharStudio && so.data.simpleCharStudio[key])
				{
					var saved:String = String(so.data.simpleCharStudio[key].song || "");
					if (saved.length > 0) return saved;
				};
			}
			catch (err:*)
			{
			};
			return "";
		}

		public static function setSongForCharacter(statsName:String, songId:String):void
		{
			var key:String = statsName ? statsName.toLowerCase() : "";
			if (!key) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return;
				if (!so.data.simpleCharStudio) so.data.simpleCharStudio = {};
				var rec:Object = so.data.simpleCharStudio[key] || {};
				rec.song = songId ? songId : "";
				so.data.simpleCharStudio[key] = rec;
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		private static function saveProfileToSo():void
		{
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data)
				{
					so.data.simpleCreatorName = s_creatorName;
					so.data.simpleCreatorPrompted = s_creatorPrompted;
					so.data.simpleThemeId = s_themeId;
					so.data.simpleCustomThemeColor = s_customThemeColor;
					so.data.simpleShowHiddenSprites = s_showHiddenColorSprites;
					so.data.simpleHideExtraSprites = s_hideExtraSprites;
					so.data.simpleDevMode = s_devMode;
					so.data.simpleLastChar = s_lastCharacter;
					so.data.simpleArtBgMode = s_artBgMode;
					so.data.simpleArtBgV2 = true;
					so.flush();
				};
			}
			catch (err:*)
			{
			};
		}

		private static function ensureExpansionIndexLoaded():void
		{
			if (s_expansionIndexLoaded) return;
			s_expansionIndexLoaded = true;
			s_expansionList = [];
			s_expansionById = {};
			try
			{
				var appRoot:File = new File(File.applicationDirectory.nativePath);
				var idxFile:File = appRoot.resolvePath("expansions/state/roster-index.json");
				if (!idxFile || !idxFile.exists) return;
				var fs:FileStream = new FileStream();
				fs.open(idxFile, FileMode.READ);
				var raw:String = fs.readUTFBytes(fs.bytesAvailable);
				fs.close();
				var parsed:Object = JSON.parse(raw);
				var entries:Array = (parsed && parsed.Entries is Array) ? (parsed.Entries as Array) : null;
				if (!entries) return;
				var vanillaSet:Object = {};
				for (var vi:int = 0; vi < SUPPORTED_CHARACTERS.length; vi++)
				{
					vanillaSet[String(SUPPORTED_CHARACTERS[vi]).toLowerCase()] = true;
				};
				var seen:Object = {};
				for (var i:int = 0; i < entries.length; i++)
				{
					var e:Object = entries[i];
					if (!e || !e.Id || e.IsV9b === true) continue;
					var id:String = String(e.Id);
					var low:String = id.toLowerCase();
					if (vanillaSet[low] || seen[low]) continue;
					seen[low] = true;
					var rec:Object = {
						id: id,
						displayName: (e.DisplayName && String(e.DisplayName).length > 0) ? String(e.DisplayName) : id,
						folderRel: e.FolderRelative ? String(e.FolderRelative) : "",
						isEcho: Boolean(e.IsEcho)
					};
					s_expansionList.push(rec);
					s_expansionById[low] = rec;
				};
			}
			catch (err:*)
			{
			};
		}

		public static function getAllCharacters():Array
		{
			ensureExpansionIndexLoaded();
			var out:Array = SUPPORTED_CHARACTERS.concat();
			for (var i:int = 0; i < s_expansionList.length; i++)
			{
				out.push(String(s_expansionList[i].id));
			};
			return out;
		}

		public static function getExpansionEntry(statsName:String):Object
		{
			if (!statsName) return null;
			ensureExpansionIndexLoaded();
			return s_expansionById[statsName.toLowerCase()] || null;
		}

		public static function isExpansionCharacter(statsName:String):Boolean
		{
			return getExpansionEntry(statsName) != null;
		}

		public static function canonicalStatsName(statsName:String):String
		{
			if (!statsName || statsName.length == 0) return "mario";
			var low:String = statsName.toLowerCase();
			if (SUPPORTED_CHARACTERS.indexOf(low) != -1) return low;
			var exp:Object = getExpansionEntry(statsName);
			if (exp && exp.id) return String(exp.id);
			return statsName;
		}

		public static function getExpansionDisplayName(statsName:String):String
		{
			var exp:Object = getExpansionEntry(statsName);
			return (exp && exp.displayName) ? String(exp.displayName) : "";
		}

		public static function getExpansionFolder(statsName:String):File
		{
			var exp:Object = getExpansionEntry(statsName);
			if (!exp || !exp.folderRel) return null;
			try
			{
				var appRoot:File = new File(File.applicationDirectory.nativePath);
				var f:File = appRoot.resolvePath(String(exp.folderRel));
				if (f && f.exists && f.isDirectory) return f;
			}
			catch (err:*)
			{
			};
			return null;
		}

		public static function getExpansionColorGroupsFile(statsName:String):File
		{
			var folder:File = getExpansionFolder(statsName);
			return folder ? folder.resolvePath("color_groups.json") : null;
		}

		public static function invalidateExpansionColorGroups(statsName:String):void
		{
			if (!statsName) return;
			delete s_expansionColorGroupsCache[statsName.toLowerCase()];
		}

		public static function loadExpansionColorGroups(statsName:String):Object
		{
			if (!statsName) return null;
			var low:String = statsName.toLowerCase();
			if (s_expansionColorGroupsCache.hasOwnProperty(low))
			{
				return s_expansionColorGroupsCache[low];
			};
			var result:Object = null;
			try
			{
				var f:File = getExpansionColorGroupsFile(statsName);
				if (f && f.exists && !f.isDirectory)
				{
					var fs:FileStream = new FileStream();
					fs.open(f, FileMode.READ);
					var raw:String = fs.readUTFBytes(fs.bytesAvailable);
					fs.close();
					var parsed:* = JSON.parse(raw);
					if (parsed is Array)
					{
						result = { groups: parsed as Array, sprites: null, fx: null };
					}
					else if (parsed is Object)
					{
						result = {
							groups: (parsed.groups is Array) ? (parsed.groups as Array) : null,
							sprites: (parsed.sprites is Array) ? (parsed.sprites as Array) : null,
							fx: (parsed.fx is Array) ? (parsed.fx as Array) : null
						};
					};
				};
			}
			catch (err:*)
			{
				result = null;
			};
			s_expansionColorGroupsCache[low] = result;
			return result;
		}

		/** Writes curated color_groups.json straight into the expansion character's folder. Returns nativePath or null. */
		public static function saveExpansionColorGroups(statsName:String, groups:Array, sprites:Array = null, fx:Array = null):String
		{
			var f:File = getExpansionColorGroupsFile(statsName);
			if (!f || !groups) return null;
			try
			{
				var outGroups:Array = [];
				for (var i:int = 0; i < groups.length; i++)
				{
					var g:Object = groups[i];
					if (!g || g.isFxGroup || g.isAttackFx || !(g.members is Array) || (g.members as Array).length == 0) continue;
					var mems:Array = [];
					for (var j:int = 0; j < g.members.length; j++)
					{
						mems.push(uint(g.members[j]) & 0x00FFFFFF);
					};
					var bp:uint = (g.origBasePrim !== undefined) ? (uint(g.origBasePrim) & 0x00FFFFFF) : (uint(g.basePrim) & 0x00FFFFFF);
					if (mems.indexOf(bp) < 0) bp = uint(mems[0]);
					var rec:Object = {
						id: String(g.id || ("group_" + i)),
						name: String(g.name || ("Group " + (i + 1))),
						basePrim: bp,
						defTarget: bp,
						members: mems
					};
					if (g.hiddenOnly == true) rec.hiddenOnly = true;
					if (g.sameDefault == true) rec.sameDefault = true;
					outGroups.push(rec);
				};
				var payload:Object = {
					version: 1,
					groups: outGroups
				};
				if (sprites && sprites.length > 0) payload.sprites = sprites;
				if (fx && fx.length > 0) payload.fx = fx;
				var jsonText:String = JSON.stringify(payload, null, 2);
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.WRITE);
				fs.writeUTFBytes(jsonText);
				fs.close();
				invalidateExpansionColorGroups(statsName);
				return f.nativePath;
			}
			catch (err:*)
			{
			};
			return null;
		}

		public static function getExpansionScannedSprites(statsName:String):Array
		{
			if (!statsName) return null;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data && so.data.simpleExpansionSprites)
				{
					var arr:Array = so.data.simpleExpansionSprites[statsName.toLowerCase()] as Array;
					if (arr && arr.length > 0) return arr;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		public static function saveExpansionScannedSprites(statsName:String, specs:Array):void
		{
			if (!statsName || !specs || specs.length == 0) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return;
				if (!so.data.simpleExpansionSprites) so.data.simpleExpansionSprites = {};
				so.data.simpleExpansionSprites[statsName.toLowerCase()] = specs;
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		public static function clearExpansionScannedSprites(statsName:String):void
		{
			if (!statsName) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data && so.data.simpleExpansionSprites)
				{
					delete so.data.simpleExpansionSprites[statsName.toLowerCase()];
					so.flush();
				};
			}
			catch (err:*)
			{
			};
		}

		public static function isSupported(statsName:String):Boolean
		{
			if (!statsName)
			{
				return false;
			};
			if (SUPPORTED_CHARACTERS.indexOf(statsName.toLowerCase()) != -1) return true;
			return isExpansionCharacter(statsName);
		}

		public static function getCuratedSpritesForCharacter(statsName:String):Array
		{
			if (!statsName) return null;
			if (!s_vanillaSpritesCache)
			{
				try
				{
					var bytes:* = new VanillaSpritesAsset();
					var txt:String = bytes.readUTFBytes(bytes.length);
					s_vanillaSpritesCache = JSON.parse(txt);
				}
				catch (err:*)
				{
					s_vanillaSpritesCache = {};
				};
			};
			var low:String = statsName.toLowerCase();
			if (s_vanillaSpritesCache && s_vanillaSpritesCache[low] is Array)
			{
				return s_vanillaSpritesCache[low] as Array;
			};
			var expData:Object = loadExpansionColorGroups(statsName);
			if (expData && expData.sprites is Array && (expData.sprites as Array).length > 0)
			{
				return expData.sprites as Array;
			};
			var cachedExp:Array = getExpansionScannedSprites(statsName);
			if (cachedExp && cachedExp.length > 0)
			{
				return cachedExp;
			};
			return null;
		}

		public static function getCuratedFxGroupsForCharacter(statsName:String):Array
		{
			if (!statsName) return null;
			if (!s_vanillaFxCache)
			{
				try
				{
					var bytes:* = new VanillaFxAsset();
					var txt:String = bytes.readUTFBytes(bytes.length);
					s_vanillaFxCache = JSON.parse(txt);
				}
				catch (err:*)
				{
					s_vanillaFxCache = {};
				};
			};
			var low:String = statsName.toLowerCase();
			if (s_vanillaFxCache && s_vanillaFxCache[low] is Array)
			{
				return s_vanillaFxCache[low] as Array;
			};
			var expData:Object = loadExpansionColorGroups(statsName);
			if (expData && expData.fx is Array && (expData.fx as Array).length > 0)
			{
				return expData.fx as Array;
			};
			return null;
		}

		private static function getVanillaGroupsMap():Object
		{
			if (s_vanillaGroupsCache) return s_vanillaGroupsCache;
			try
			{
				var bytes:* = new VanillaGroupsAsset();
				var txt:String = bytes.readUTFBytes(bytes.length);
				s_vanillaGroupsCache = JSON.parse(txt);
			}
			catch (err:*)
			{
				s_vanillaGroupsCache = {};
			};
			return s_vanillaGroupsCache;
		}

		private static function isPerhapsSandbagActive():Boolean
		{
			try
			{
				if (Ssf2.ModHost && Ssf2.ModHost["hasPatch"] is Function && Ssf2.ModHost["hasPatch"]("perhaps_sandbag.isEnabled"))
				{
					return Boolean(Ssf2.ModHost["applyPatch"]("perhaps_sandbag.isEnabled", [], null));
				};
				if (Ssf2.ModHost && Ssf2.ModHost["hasPatch"] is Function && Ssf2.ModHost["hasPatch"]("perhaps_sandbag.overrideLibraryMC"))
				{
					return true;
				};
			}
			catch (e:*)
			{
			};
			return false;
		}

		private static function getPerhapsSandbagGroups():Array
		{
			return [
				{ id: "body", name: "Bag Body", basePrim: 0xF0F0FF, defTarget: 0xF0F0FF,
				  members: [0xF0F0FF, 0xE3E1EE, 0xCDCCD5, 0xABA9B5, 0x8D8B94, 0x605E69, 0x2D2E33] },
				{ id: "top_cap", name: "Top Cap", basePrim: 0xFDC34F, defTarget: 0xFDC34F,
				  members: [0xFDC34F, 0xF0A320, 0xD7731C, 0x9A4012, 0x612709, 0x2A1104] },
				{ id: "top_seam", name: "Top Seam", basePrim: 0x4D99FC, defTarget: 0x4D99FC,
				  members: [0x99C5FF, 0x4D99FC, 0x2266C0, 0x10468C, 0x072B59, 0x031630, 0x000915] },
				{ id: "top_strap", name: "Top Strap", basePrim: 0xA659F9, defTarget: 0xA659F9,
				  members: [0xA659F9, 0x8740D2, 0x592293, 0x3D136A, 0x260A44, 0x0B0215] },
				{ id: "bottom_seam", name: "Bottom Seam", basePrim: 0xE739FE, defTarget: 0xE739FE,
				  members: [0xEF75FF, 0xE739FE, 0xBD1AD2, 0x840E93, 0x5E0969, 0x2D0432, 0x19021C] },
				{ id: "bottom_base", name: "Bottom Base", basePrim: 0x8DCA12, defTarget: 0x8DCA12,
				  members: [0xC5FB5A, 0x8DCA12, 0x6CA005, 0x446404, 0x314904, 0x131C03] },
				{ id: "left_eye", name: "Left Eye", basePrim: 0x040B2A, defTarget: 0x040B2A,
				  members: [0x040B2A, 0x06113E, 0x0C184D, 0x1A2C7E] },
				{ id: "left_eye_shine", name: "Left Eye Highlight", basePrim: 0xBAC7FF, defTarget: 0xBAC7FF,
				  members: [0xBAC7FF, 0x788BE1, 0x3B55C6] },
				{ id: "right_eye", name: "Right Eye", basePrim: 0x0A0A0B, defTarget: 0x0A0A0B,
				  members: [0x0A0A0B, 0x2B2B2D, 0x2B2B2F, 0x636363] },
				{ id: "right_eye_shine", name: "Right Eye Highlight", basePrim: 0xFFFFFF, defTarget: 0xFFFFFF,
				  members: [0xFFFFFF, 0xD3D3D3, 0x9F9F9F] },
				{ id: "blush", name: "Blush", basePrim: 0xFF9182, defTarget: 0xFF9182,
				  members: [0xFFCCC5, 0xFFAFA4, 0xFF9182, 0xA04134] },
				{ id: "bandage", name: "Bandage", basePrim: 0xBFC9BD, defTarget: 0xBFC9BD,
				  members: [0xBFC9BD, 0x869684, 0x4C634B, 0x31402F, 0x1B2B19, 0x0B110B] },
				{ id: "fs_left_eye", name: "FS Left Eye", basePrim: 0x19E194, defTarget: 0x19E194,
				  members: [0xDFFFF3, 0x8AFCD0, 0x19E194, 0x10A46B, 0x056641] },
				{ id: "fs_right_eye", name: "FS Right Eye", basePrim: 0xF4AD09, defTarget: 0xF4AD09,
				  members: [0xFFF4DC, 0xFCD178, 0xF4AD09, 0xD67E0A, 0xA76307] }
			];
		}

		/**
		 * Returns curated + user-created custom groups for any supported character.
		 */
		public static function getGroupsForCharacter(statsName:String):Array
		{
			if (!statsName) return [];
			var low:String = statsName.toLowerCase();
			var src:Array = null;
			if (low == "sandbag" && isPerhapsSandbagActive())
			{
				src = getPerhapsSandbagGroups();
			}
			else
			{
				var map:Object = getVanillaGroupsMap();
				if (map && map[low] is Array)
				{
					src = map[low] as Array;
				}
				else
				{
					var expCfg:Object = loadExpansionColorGroups(statsName);
					if (expCfg && expCfg.groups is Array && (expCfg.groups as Array).length > 0)
					{
						src = expCfg.groups as Array;
					}
					else if (low == "perhaps_sandbag")
					{
						src = getPerhapsSandbagGroups();
					}
					else
					{
						src = [];
					};
				};
			};
			var list:Array = [];
			for (var k:int = 0; k < src.length; k++)
			{
				var sg:Object = src[k];
				if (!sg || !(sg.members is Array) || (sg.members as Array).length == 0) continue;
				var memCopy:Array = [];
				for (var m:int = 0; m < sg.members.length; m++)
				{
					memCopy.push(uint(sg.members[m]) & 0x00FFFFFF);
				};
				var gName:String = String(sg.name);
				var gPrim:uint = uint(sg.basePrim) & 0x00FFFFFF;
				var edited:Object = editedGroup(low, String(sg.id));
				if (edited)
				{
					if (edited.name) gName = String(edited.name);
					if (edited.members is Array && (edited.members as Array).length > 0)
					{
						memCopy = (edited.members as Array).concat();
						gPrim = uint(memCopy[0]) & 0x00FFFFFF;
					};
				};
				list.push({
					id: String(sg.id),
					name: gName,
					basePrim: gPrim,
					defTarget: uint(sg.defTarget) & 0x00FFFFFF,
					members: memCopy,
					hiddenOnly: (sg.hiddenOnly == true),
					sameDefault: (sg.sameDefault == true)
				});
			};
			// Append any user-created custom groups from SharedObject
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data && so.data.simpleCustomGroups && so.data.simpleCustomGroups[statsName.toLowerCase()] is Array)
				{
					var custom:Array = so.data.simpleCustomGroups[statsName.toLowerCase()] as Array;
					for (var i:int = 0; i < custom.length; i++)
					{
						var cg:Object = custom[i];
						if (cg && cg.name && cg.members is Array && cg.members.length > 0)
						{
							list.push({
								id: String(cg.id || ("custom_" + i)),
								name: String(cg.name),
								basePrim: uint(cg.basePrim),
								defTarget: uint(cg.defTarget),
								members: (cg.members as Array).concat(),
								custom: true
							});
						};
					};
				};
			}
			catch (err:*)
			{
			};
			return list;
		}

		public static function saveCustomGroup(statsName:String, groupObj:Object):void
		{
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return;
				if (!so.data.simpleCustomGroups)
				{
					so.data.simpleCustomGroups = {};
				};
				var key:String = statsName.toLowerCase();
				if (!(so.data.simpleCustomGroups[key] is Array))
				{
					so.data.simpleCustomGroups[key] = [];
				};
				(so.data.simpleCustomGroups[key] as Array).push({
					id: groupObj.id,
					name: groupObj.name,
					basePrim: uint(groupObj.basePrim),
					defTarget: uint(groupObj.defTarget),
					members: (groupObj.members as Array).concat()
				});
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		public static function editedGroup(statsName:String, groupId:String):Object
		{
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data || !so.data.simpleEditedGroups) return null;
				var bag:Object = so.data.simpleEditedGroups[statsName.toLowerCase()];
				if (!bag) return null;
				return bag[groupId];
			}
			catch (err:*)
			{
			};
			return null;
		}

		public static function saveEditedGroup(statsName:String, groupId:String, newName:String, newMembers:Array = null):void
		{
			if (!statsName || !groupId) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return;
				if (!so.data.simpleEditedGroups) so.data.simpleEditedGroups = {};
				var key:String = statsName.toLowerCase();
				if (!so.data.simpleEditedGroups[key]) so.data.simpleEditedGroups[key] = {};
				var prev:Object = so.data.simpleEditedGroups[key][groupId] || {};
				if (newName && newName.length > 0) prev.name = newName;
				if (newMembers && newMembers.length > 0) prev.members = newMembers.concat();
				so.data.simpleEditedGroups[key][groupId] = prev;
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		public static function updateCustomGroup(statsName:String, groupId:String, newName:String, newMembers:Array = null):void
		{
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data || !so.data.simpleCustomGroups) return;
				var arr:Array = so.data.simpleCustomGroups[statsName.toLowerCase()] as Array;
				if (!arr) return;
				for (var i:int = 0; i < arr.length; i++)
				{
					if (arr[i] && String(arr[i].id) == groupId)
					{
						if (newName && newName.length > 0) arr[i].name = newName;
						if (newMembers && newMembers.length > 0)
						{
							arr[i].members = newMembers.concat();
							arr[i].basePrim = uint(newMembers[0]) & 0x00FFFFFF;
						};
						so.flush();
						return;
					};
				};
			}
			catch (err:*)
			{
			};
		}

		public static function deleteCustomGroup(statsName:String, groupId:String):void
		{
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data || !so.data.simpleCustomGroups) return;
				var arr:Array = so.data.simpleCustomGroups[statsName.toLowerCase()] as Array;
				if (!arr) return;
				for (var i:int = arr.length - 1; i >= 0; i--)
				{
					if (arr[i] && String(arr[i].id) == groupId)
					{
						arr.splice(i, 1);
					};
				};
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		public static function getHiddenGroupIds(statsName:String):Object
		{
			var out:Object = {};
			if (!statsName) return out;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (so && so.data && so.data.simpleHiddenGroups && so.data.simpleHiddenGroups[statsName.toLowerCase()])
				{
					var src:Object = so.data.simpleHiddenGroups[statsName.toLowerCase()];
					for (var k:String in src)
					{
						if (src[k]) out[k] = true;
					};
				};
			}
			catch (err:*)
			{
			};
			return out;
		}

		public static function setGroupHidden(statsName:String, groupId:String, hidden:Boolean):void
		{
			if (!statsName || !groupId) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return;
				if (!so.data.simpleHiddenGroups) so.data.simpleHiddenGroups = {};
				var key:String = statsName.toLowerCase();
				if (!so.data.simpleHiddenGroups[key]) so.data.simpleHiddenGroups[key] = {};
				if (hidden)
				{
					so.data.simpleHiddenGroups[key][groupId] = true;
				}
				else
				{
					delete so.data.simpleHiddenGroups[key][groupId];
				};
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		public static function unhideAllGroups(statsName:String):void
		{
			if (!statsName) return;
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data || !so.data.simpleHiddenGroups) return;
				so.data.simpleHiddenGroups[statsName.toLowerCase()] = {};
				so.flush();
			}
			catch (err:*)
			{
			};
		}

		/**
		 * Export Simple Mode custom groups & hidden-group state (plus full character group lists)
		 * to Documents/SSF2 Custom Colors/simple_color_groups.json. Returns native path or null.
		 */
		public static function exportSimpleColorGroupsToFile(statsName:String):String
		{
			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				var customMap:Object = (so && so.data && so.data.simpleCustomGroups) ? Ssf2.Utils.cloneObject(so.data.simpleCustomGroups) : {};
				var hiddenMap:Object = (so && so.data && so.data.simpleHiddenGroups) ? Ssf2.Utils.cloneObject(so.data.simpleHiddenGroups) : {};

				// Also include standard ssf2_color_groups "characters" map for interoperability
				var characters:Object = {};
				var groups:Array = getGroupsForCharacter(statsName);
				var charArr:Array = [];
				for (var i:int = 0; i < groups.length; i++)
				{
					var g:Object = groups[i];
					var hexMembers:Array = [];
					var mems:Array = g.members as Array;
					for (var j:int = 0; j < mems.length; j++)
					{
						hexMembers.push(toArgbHex(0xFF000000 | (uint(mems[j]) & 0x00FFFFFF)));
					};
					charArr.push({
						"groupName": String(g.name),
						"primaryColor": uint(0xFF000000 | (uint(g.basePrim) & 0x00FFFFFF)),
						"memberColors": hexMembers,
						"enabled": true,
						"locked": false,
						"autoGenerated": false,
						"userModified": true,
						"formName": "",
						"matchAllMode": false,
						"custom": g.custom == true
					});
				};
				characters[statsName.toLowerCase()] = charArr;

				var payload:Object = {
					"format": "ssf2_simple_color_groups",
					"version": 1,
					"simpleCustomGroups": customMap,
					"simpleHiddenGroups": hiddenMap,
					"characters": characters
				};

				var folder:File = PaletteMakerUtils.COSTUME_FOLDER;
				if (!folder.exists) folder.createDirectory();
				var outFile:File = folder.resolvePath("simple_color_groups.json");
				var fs:FileStream = new FileStream();
				fs.open(outFile, FileMode.WRITE);
				fs.writeUTFBytes(PaletteMakerUtils.stringifyPretty(payload));
				fs.close();
				return outFile.nativePath;
			}
			catch (err:*)
			{
				trace("[SimplePaletteData] export groups fail: " + err);
				return null;
			};
			return null;
		}

		/**
		 * Import either simple_color_groups.json OR standard Palette Maker color_groups.json.
		 * Returns { ok:Boolean, importedCount:int, error:String }.
		 */
		public static function importSimpleColorGroupsFromFile(file:File, statsName:String):Object
		{
			if (!file || !file.exists) return { ok: false, error: "File not found" };
			var parsed:* = null;
			try
			{
				var fs:FileStream = new FileStream();
				fs.open(file, FileMode.READ);
				var raw:String = fs.readUTFBytes(fs.bytesAvailable);
				fs.close();
				parsed = JSON.parse(raw);
			}
			catch (parseErr:*)
			{
				return { ok: false, error: "Invalid JSON file" };
			};
			if (!parsed || !(parsed is Object))
			{
				return { ok: false, error: "Unrecognized color groups format" };
			};

			try
			{
				var so:SharedObject = SharedObject.getLocal("ssf2_palette_maker_settings");
				if (!so || !so.data) return { ok: false, error: "SharedObject unavailable" };
				var imported:int = 0;
				var key:String = statsName.toLowerCase();

				// Case 1: simple_color_groups.json native format
				if (parsed.simpleCustomGroups is Object)
				{
					so.data.simpleCustomGroups = Ssf2.Utils.cloneObject(parsed.simpleCustomGroups);
					if (parsed.simpleCustomGroups[key] is Array)
					{
						imported = (parsed.simpleCustomGroups[key] as Array).length;
					};
					if (parsed.simpleHiddenGroups is Object)
					{
						so.data.simpleHiddenGroups = Ssf2.Utils.cloneObject(parsed.simpleHiddenGroups);
					};
					so.flush();
					return { ok: true, importedCount: imported, error: null };
				};

				// Case 2: Standard color_groups.json (characters[statsName])
				var chars:Object = (parsed.characters is Object) ? parsed.characters : parsed;
				if (chars && chars[key] is Array)
				{
					var srcArr:Array = chars[key] as Array;
					if (!so.data.simpleCustomGroups) so.data.simpleCustomGroups = {};
					var newCustom:Array = [];
					for (var i:int = 0; i < srcArr.length; i++)
					{
						var entry:Object = srcArr[i];
						if (!entry || !(entry.memberColors is Array) || entry.memberColors.length == 0) continue;
						var mems:Array = [];
						for (var m:int = 0; m < entry.memberColors.length; m++)
						{
							mems.push(uint(entry.memberColors[m]) & 0x00FFFFFF);
						};
						var prim:uint = entry.hasOwnProperty("primaryColor") ? (uint(entry.primaryColor) & 0x00FFFFFF) : uint(mems[0]);
						newCustom.push({
							id: "imp_" + i + "_" + new Date().time,
							name: entry.groupName ? String(entry.groupName) : ("Imported " + (i + 1)),
							basePrim: prim,
							defTarget: prim,
							members: mems
						});
						imported++;
					};
					so.data.simpleCustomGroups[key] = newCustom;
					so.flush();
					return { ok: true, importedCount: imported, error: null };
				};
				return { ok: false, error: "No groups found for " + statsName };
			}
			catch (err:*)
			{
				return { ok: false, error: "Import failed: " + err };
			};
			return { ok: false, error: "Import failed" };
		}

		/** Extract exact baseRgb -> replacementArgb map from a loaded costume so it displays 100% faithfully. */
		public static function extractExactSwatchMap(costumeData:Object):Dictionary
		{
			var map:Dictionary = new Dictionary();
			var sources:Array = [];
			if (costumeData)
			{
				if (costumeData.paletteSwap) sources.push(costumeData.paletteSwap);
				if (costumeData.paletteSwapPA) sources.push(costumeData.paletteSwapPA);
			};
			for (var s:int = 0; s < sources.length; s++)
			{
				var sw:Object = sources[s];
				if (sw && sw.colors is Array && sw.replacements is Array)
				{
					var len:int = Math.min(sw.colors.length, sw.replacements.length);
					for (var i:int = 0; i < len; i++)
					{
						var kRgb:uint = uint(sw.colors[i]) & 0x00FFFFFF;
						if (map[kRgb] === undefined)
						{
							var rep:uint = uint(sw.replacements[i]);
							if (((rep >>> 24) & 0xFF) == 0 && (rep & 0x00FFFFFF) != 0)
							{
								rep = 0xFF000000 | (rep & 0x00FFFFFF);
							};
							map[kRgb] = rep;
						};
					};
				};
			};
			return map;
		}

		/** Flat deduplicated ordered list of all base RGB colors for Palette Mode. */
		public static function getAllPaletteColors(groups:Array):Array
		{
			var out:Array = [];
			var seen:Dictionary = new Dictionary();
			for (var i:int = 0; i < groups.length; i++)
			{
				var members:Array = groups[i].members as Array;
				for (var j:int = 0; j < members.length; j++)
				{
					var rgb:uint = uint(members[j]) & 0x00FFFFFF;
					if (!seen[rgb])
					{
						seen[rgb] = true;
						out.push(rgb);
					};
				};
			};
			return out;
		}

		/** Exact pixel-tight crop boxes on color sheets/no recolor/mario.png (412x167). */
		public static function getMarioCrops():Object
		{
			return {
				pa: { x: 0, y: 0, w: 136, h: 164 },
				uniques: [
					{ label: "CAPE",   x: 221, y: 0, w: 26, h: 44 },
					{ label: "TUMBLE", x: 251, y: 0, w: 39, h: 34 },
					{ label: "ICON",   x: 294, y: 0, w: 29, h: 27 },
					{ label: "PIPE",   x: 166, y: 0, w: 51, h: 30 },
					{ label: "LUMA",   x: 140, y: 0, w: 22, h: 23 },
					{ label: "FLIP",   x: 382, y: 0, w: 30, h: 34 }
				],
				hiddenUniques: [
					{ label: "PIPE TOP", x: 327, y: 0, w: 51, h: 8 }
				]
			};
		}

		public static function rgbToHsv(r:int, g:int, b:int):Object
		{
			var rf:Number = r / 255.0;
			var gf:Number = g / 255.0;
			var bf:Number = b / 255.0;
			var max:Number = Math.max(rf, Math.max(gf, bf));
			var min:Number = Math.min(rf, Math.min(gf, bf));
			var d:Number = max - min;
			var h:Number = 0;
			if (d != 0)
			{
				if (max == rf)
				{
					h = ((gf - bf) / d) % 6;
				}
				else if (max == gf)
				{
					h = (bf - rf) / d + 2;
				}
				else
				{
					h = (rf - gf) / d + 4;
				};
				h *= 60;
				if (h < 0)
				{
					h += 360;
				};
			};
			var s:Number = (max == 0) ? 0 : (d / max) * 100.0;
			var v:Number = max * 100.0;
			return { h: Math.round(h), s: Math.round(s), v: Math.round(v) };
		}

		public static function hsvToRgb(h:Number, s:Number, v:Number):Object
		{
			var sf:Number = Math.max(0, Math.min(100, s)) / 100.0;
			var vf:Number = Math.max(0, Math.min(100, v)) / 100.0;
			var hf:Number = ((h % 360) + 360) % 360;
			var c:Number = vf * sf;
			var x:Number = c * (1 - Math.abs(((hf / 60.0) % 2) - 1));
			var m:Number = vf - c;
			var r:Number = 0;
			var g:Number = 0;
			var b:Number = 0;
			if (hf < 60) { r = c; g = x; }
			else if (hf < 120) { r = x; g = c; }
			else if (hf < 180) { g = c; b = x; }
			else if (hf < 240) { g = x; b = c; }
			else if (hf < 300) { r = x; b = c; }
			else { r = c; b = x; };
			return {
				r: Math.max(0, Math.min(255, Math.round((r + m) * 255))),
				g: Math.max(0, Math.min(255, Math.round((g + m) * 255))),
				b: Math.max(0, Math.min(255, Math.round((b + m) * 255)))
			};
		}

		public static function transformRampColor(memberRgb:uint, basePrimRgb:uint, targetR:int, targetG:int, targetB:int):uint
		{
			// Exact match to primary always receives the exact target RGB (never clamped!)
			if ((memberRgb & 0x00FFFFFF) == (basePrimRgb & 0x00FFFFFF))
			{
				return ((targetR & 0xFF) << 16) | ((targetG & 0xFF) << 8) | (targetB & 0xFF);
			};
			var mr:int = (memberRgb >> 16) & 0xFF;
			var mg:int = (memberRgb >> 8) & 0xFF;
			var mb:int = memberRgb & 0xFF;
			var pr:int = (basePrimRgb >> 16) & 0xFF;
			var pg:int = (basePrimRgb >> 8) & 0xFF;
			var pb:int = basePrimRgb & 0xFF;

			var mHsv:Object = rgbToHsv(mr, mg, mb);
			var pHsv:Object = rgbToHsv(pr, pg, pb);
			var tHsv:Object = rgbToHsv(targetR, targetG, targetB);

			var vRatio:Number = (pHsv.v > 4) ? (mHsv.v / pHsv.v) : 1.0;
			var sRatio:Number = (pHsv.s > 8) ? (mHsv.s / pHsv.s) : 1.0;

			var outV:Number = Math.max(0, Math.min(100, tHsv.v * vRatio));
			// Only keep dark outlines dark when the group's primary itself is bright (never clamp dark primaries/swatches)
			if (pHsv.v >= 35 && mHsv.v < 20 && tHsv.v > 65)
			{
				outV = Math.min(outV, mHsv.v * 1.45);
			};
			var sScale:Number = Math.min(1.25, Math.max(0.55, sRatio));
			var outS:Number = Math.max(0, Math.min(100, tHsv.s * sScale));
			var outRgb:Object = hsvToRgb(tHsv.h, outS, outV);
			return ((outRgb.r & 0xFF) << 16) | ((outRgb.g & 0xFF) << 8) | (outRgb.b & 0xFF);
		}

		/**
		 * Build RGB->ARGB Dictionary LUT from group states + optional per-swatch Palette Mode overrides.
		 * Groups are applied in ascending editOrder so the most recently edited group always wins on shared colors.
		 */
		public static function buildColorLut(groups:Array, states:Array, flashGroupIdx:int = -1, swatchOverrides:Dictionary = null, flashRgbSet:Dictionary = null):Dictionary
		{
			var lut:Dictionary = new Dictionary();
			var order:Array = [];
			var i:int;
			for (i = 0; i < groups.length; i++)
			{
				order.push(i);
			};
			order.sort(function(a:int, b:int):int
			{
				var ea:int = (states[a] && states[a].hasOwnProperty("editOrder")) ? int(states[a].editOrder) : 0;
				var eb:int = (states[b] && states[b].hasOwnProperty("editOrder")) ? int(states[b].editOrder) : 0;
				if (ea != eb) return (ea < eb) ? -1 : 1;
				return (a < b) ? -1 : 1;
			});

			var k:int;
			var j:int;
			var g:Object;
			var st:Object;
			var alpha255:uint;
			var members:Array;
			var mRgb:uint;
			var outRgb:uint;
			for (k = 0; k < order.length; k++)
			{
				i = int(order[k]);
				g = groups[i];
				st = states[i];
				alpha255 = uint(Math.max(0, Math.min(255, Math.round((st.a / 100.0) * 255))));
				members = g.members as Array;
				for (j = 0; j < members.length; j++)
				{
					mRgb = uint(members[j]) & 0x00FFFFFF;
					if (swatchOverrides && swatchOverrides[mRgb] !== undefined)
					{
						lut[mRgb] = uint(swatchOverrides[mRgb]);
					}
					else
					{
						outRgb = transformRampColor(mRgb, uint(g.basePrim), st.r, st.g, st.b);
						lut[mRgb] = (alpha255 << 24) | outRgb;
					};
				};
			};
			if (flashGroupIdx >= 0 && flashGroupIdx < groups.length && groups[flashGroupIdx] && groups[flashGroupIdx].members is Array)
			{
				var flashMems:Array = groups[flashGroupIdx].members as Array;
				for (j = 0; j < flashMems.length; j++)
				{
					lut[uint(flashMems[j]) & 0x00FFFFFF] = 0xFFFF00FF;
				};
			};
			if (flashRgbSet != null)
			{
				for (var fk:* in flashRgbSet)
				{
					if (flashRgbSet[fk])
					{
						lut[uint(fk) & 0x00FFFFFF] = 0xFFFF00FF;
					};
				};
			};
			return lut;
		}

		public static function toArgbHex(argb:uint):String
		{
			var s:String = argb.toString(16).toUpperCase();
			while (s.length < 8)
			{
				s = "0" + s;
			};
			return "0x" + s;
		}

		public static function toRgbHex(r:int, g:int, b:int):String
		{
			var v:uint = ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF);
			var s:String = v.toString(16).toUpperCase();
			while (s.length < 6)
			{
				s = "0" + s;
			};
			return "#" + s;
		}

		public static function buildPaletteDataFromGroups(statsName:String, groups:Array, states:Array, baseTemplate:Object = null, swatchOverrides:Dictionary = null):Object
		{
			var lut:Dictionary = buildColorLut(groups, states, -1, swatchOverrides, null);
			var out:Object = baseTemplate ? Ssf2.Utils.cloneObject(baseTemplate) : {
				"character": statsName,
				"ssf2Version": "1.4.0.1",
				"redMultiplier": 1, "greenMultiplier": 1, "blueMultiplier": 1, "alphaMultiplier": 1,
				"redOffset": 0, "greenOffset": 0, "blueOffset": 0, "alphaOffset": 0,
				"hue": 0, "saturation": 0, "brightness": 0, "contrast": 0,
				"fxHue": 0, "fxSaturation": 0, "fxBrightness": 0, "fxContrast": 0,
				"fxGroups": [],
				"paletteSwap": { "colors": [], "replacements": [] },
				"paletteSwapPA": { "colors": [], "replacements": [] },
				"paletteSwapFX": { "colors": [], "replacements": [] }
			};

			var allCols:Array = [];
			var allReps:Array = [];
			var seen:Dictionary = new Dictionary();
			var i:int;
			var j:int;
			var mRgb:uint;
			var repArgb:uint;

			for (i = 0; i < groups.length; i++)
			{
				var members:Array = groups[i].members as Array;
				for (j = 0; j < members.length; j++)
				{
					mRgb = uint(members[j]) & 0x00FFFFFF;
					if (!seen[mRgb])
					{
						seen[mRgb] = true;
						repArgb = uint(lut[mRgb]);
						allCols.push(toArgbHex(0xFF000000 | mRgb));
						allReps.push(toArgbHex(repArgb));
					};
				};
			};

			out.paletteSwap = applyLutToSwap(out.paletteSwap, lut, allCols, allReps);
			out.paletteSwapPA = applyLutToSwap(out.paletteSwapPA, lut, allCols, allReps);
			out.character = statsName;
			return out;
		}

		private static function applyLutToSwap(swap:Object, lut:Dictionary, fallbackCols:Array, fallbackReps:Array):Object
		{
			if (!swap || !(swap.colors is Array) || swap.colors.length == 0)
			{
				return { "colors": fallbackCols.concat(), "replacements": fallbackReps.concat() };
			};
			var cols:Array = [];
			var reps:Array = [];
			var seen:Dictionary = new Dictionary();
			var i:int;
			var cUint:uint;
			var rgb:uint;
			for (i = 0; i < swap.colors.length; i++)
			{
				cUint = uint(swap.colors[i]);
				rgb = cUint & 0x00FFFFFF;
				seen[rgb] = true;
				cols.push(toArgbHex(0xFF000000 | rgb));
				if (lut[rgb] !== undefined)
				{
					reps.push(toArgbHex(uint(lut[rgb])));
				}
				else if (swap.replacements is Array && i < swap.replacements.length)
				{
					reps.push(toArgbHex(uint(swap.replacements[i])));
				}
				else
				{
					reps.push(toArgbHex(0xFF000000 | rgb));
				};
			};
			for (i = 0; i < fallbackCols.length; i++)
			{
				rgb = uint(fallbackCols[i]) & 0x00FFFFFF;
				if (!seen[rgb])
				{
					seen[rgb] = true;
					cols.push(fallbackCols[i]);
					reps.push(fallbackReps[i]);
				};
			};
			return { "colors": cols, "replacements": reps };
		}

		public static function extractStatesFromCostume(groups:Array, costumeData:Object):Array
		{
			var map:Dictionary = new Dictionary();
			var sources:Array = [];
			if (costumeData)
			{
				if (costumeData.paletteSwap) sources.push(costumeData.paletteSwap);
				if (costumeData.paletteSwapPA) sources.push(costumeData.paletteSwapPA);
			};
			var s:int;
			var i:int;
			for (s = 0; s < sources.length; s++)
			{
				var sw:Object = sources[s];
				if (sw && sw.colors is Array && sw.replacements is Array)
				{
					var len:int = Math.min(sw.colors.length, sw.replacements.length);
					for (i = 0; i < len; i++)
					{
						var kRgb:uint = uint(sw.colors[i]) & 0x00FFFFFF;
						if (map[kRgb] === undefined)
						{
							map[kRgb] = uint(sw.replacements[i]);
						};
					};
				};
			};

			var states:Array = [];
			for (i = 0; i < groups.length; i++)
			{
				var g:Object = groups[i];
				var primRgb:uint = uint(g.basePrim) & 0x00FFFFFF;
				var found:* = map[primRgb];
				if (found === undefined)
				{
					var members:Array = g.members as Array;
					for (var m:int = 0; m < members.length; m++)
					{
						var mKey:uint = uint(members[m]) & 0x00FFFFFF;
						if (map[mKey] !== undefined)
						{
							found = map[mKey];
							break;
						};
					};
				};
				if (found !== undefined)
				{
					var argb:uint = uint(found);
					var aByte:int = (argb >> 24) & 0xFF;
					var aPct:int = Math.round((aByte / 255.0) * 100);
					states.push({
						r: (argb >> 16) & 0xFF,
						g: (argb >> 8) & 0xFF,
						b: argb & 0xFF,
						a: aPct
					});
				}
				else
				{
					var defRgb:uint = uint(g.defTarget);
					states.push({
						r: (defRgb >> 16) & 0xFF,
						g: (defRgb >> 8) & 0xFF,
						b: defRgb & 0xFF,
						a: 100
					});
				};
			};
			return states;
		}

		/** Format a costume payload into clean, human-readable SSF2 palette JSON. */
		public static function formatCostumeJson(payload:Object, infoText:String, authorName:String):String
		{
			var fmtArr:Function = function(arr:Array):String
			{
				if (!arr || arr.length == 0) return "[]";
				var parts:Array = [];
				for (var i:int = 0; i < arr.length; i++)
				{
					parts.push('"' + toArgbHex(uint(arr[i])) + '"');
				};
				return "[" + parts.join(", ") + "]";
			};
			var fmtBlock:Function = function(blk:Object):String
			{
				var cols:Array = (blk && blk.colors is Array) ? (blk.colors as Array) : [];
				var repls:Array = (blk && blk.replacements is Array) ? (blk.replacements as Array) : [];
				return "{\n"
					+ '  "colors": ' + fmtArr(cols) + ",\n"
					+ '  "replacements": ' + fmtArr(repls) + "\n"
					+ " }";
			};

			var cleanInfo:String = infoText ? PaletteMakerUtils.trimString(infoText) : "Custom Costume";
			var cleanAuthor:String = authorName ? PaletteMakerUtils.trimString(authorName) : "";
			if (cleanAuthor.length > 0 && cleanInfo.toLowerCase().indexOf(" by " + cleanAuthor.toLowerCase()) < 0)
			{
				cleanInfo = cleanInfo + " by " + cleanAuthor;
			};

			var lines:Array = [];
			lines.push(' "info": ' + JSON.stringify(cleanInfo));
			if (payload && payload.paletteSwapPA)
			{
				lines.push(' "paletteSwapPA": ' + fmtBlock(payload.paletteSwapPA));
			};
			if (payload && payload.paletteSwap)
			{
				lines.push(' "paletteSwap": ' + fmtBlock(payload.paletteSwap));
			};
			if (cleanAuthor.length > 0)
			{
				lines.push(' "author": ' + JSON.stringify(cleanAuthor));
			};
			return "{\n" + lines.join(",\n") + "\n}";
		}
	}
}
