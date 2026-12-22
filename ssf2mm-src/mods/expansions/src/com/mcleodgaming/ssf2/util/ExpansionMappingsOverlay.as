package com.mcleodgaming.ssf2.util
{
	import flash.filesystem.File;
	import ssf2mm.shared.EngineRefs;
	import ssf2mm.shared.JsonFile;

	/**
	 * FMC-style plaintext overlay: data/misc/mappings.json merges onto stock mappings.swf
	 * metadata. Pack install writes the JSON only; boot scan write-back keeps names/files/guids.
	 */
	public class ExpansionMappingsOverlay
	{
		public static const REL:String = "data/misc/mappings.json";
		private static const SECTIONS:Array = ["character", "character_9b", "stage", "music"];

		private static var s_applied:Boolean;

		/** Merge JSON onto live mappings; register missing music Resources. Idempotent per boot. */
		public static function apply(host:* = null):void
		{
			var disk:Object;
			var live:Object;
			var chars:int;
			var stages:int;
			var songs:int;
			var n:int;
			if (s_applied)
			{
				return;
			};
			disk = readDisk();
			if (!disk)
			{
				logLine("apply skip=missing");
				s_applied = true;
				return;
			};
			live = liveMappings();
			if (!live)
			{
				logLine("apply skip=no-live");
				return;
			};
			chars = mergeSection(live, disk, "character");
			chars += mergeSection(live, disk, "character_9b");
			stages = mergeSection(live, disk, "stage");
			songs = mergeSection(live, disk, "music");
			// Do not mass-addResource every music row from a full mappings export — that
			// bloated the pool and OOM'd stage preview (Error #1000). PassKey fix only.
			n = retargetExistingMusicPassKeys(disk.music);
			registerCharactersFromSection(live.character, host);
			registerMissingPackMusic(disk.music);
			s_applied = true;
			logLine("apply chars=" + chars + " stages=" + stages + " songs=" + songs + " passKeys=" + n);
		}

		/**
		 * After folder scan: upsert expansion character/stage rows (and known music) into JSON.
		 * Does not dump the full stock metadata — only keys already on disk plus scan deltas.
		 */
		public static function syncFromDiskScan(host:* = null):void
		{
			var live:Object;
			var disk:Object;
			var dirty:Boolean;
			var chars:int;
			var stages:int;
			var songs:int;
			live = liveMappings();
			if (!live)
			{
				return;
			};
			disk = readDisk();
			if (!disk)
			{
				disk = {};
			};
			chars = syncCharacterFolders(live, disk);
			stages = syncStageFolders(live, disk);
			// Music rows come from the manager JSON (PlaceSong). Do not dump stock bgm_* from live.
			songs = 0;
			dirty = chars > 0 || stages > 0;
			if (dirty)
			{
				dirty = writeDisk(disk);
			};
			// Folder scan may add live rows after apply(); register so ModHost knows Toon_Link etc.
			try
			{
				registerCharactersFromSection(live.character, host);
			}
			catch (regErr:*)
			{
			};
			logLine("sync chars=" + chars + " stages=" + stages + " songs=" + songs + " wrote=" + (dirty ? "1" : "0"));
		}

		/** Upsert one live+disk entry (pack install path from AS is rare; manager writes JSON). */
		public static function upsert(section:String, id:String, fields:Object):void
		{
			var live:Object;
			var disk:Object;
			var entry:Object;
			if (!section || !id || !fields)
			{
				return;
			};
			live = liveMappings();
			disk = readDisk();
			if (!disk)
			{
				disk = {};
			};
			if (live)
			{
				if (!live[section])
				{
					live[section] = {};
				};
				entry = live[section][id];
				if (!entry)
				{
					entry = {};
					live[section][id] = entry;
				};
				copyFields(entry, fields);
			};
			if (!disk[section])
			{
				disk[section] = {};
			};
			entry = disk[section][id];
			if (!entry)
			{
				entry = {};
				disk[section][id] = entry;
			};
			copyFields(entry, fields);
			writeDisk(disk);
		}

		private static function mergeSection(live:Object, disk:Object, section:String):int
		{
			var src:Object;
			var dst:Object;
			var id:String;
			var n:int;
			src = disk[section];
			if (!src)
			{
				return 0;
			};
			if (!live[section])
			{
				live[section] = {};
			};
			dst = live[section];
			n = 0;
			for (id in src)
			{
				if (!src[id])
				{
					continue;
				};
				if (section == "stage" && isDisabledStageExpansionEntry(src[id]))
				{
					if (dst[id])
					{
						delete dst[id];
					};
					continue;
				};
				if (!dst[id])
				{
					dst[id] = {};
				};
				copyFields(dst[id], src[id]);
				n++;
			};
			return n;
		}

		private static function isDisabledStageExpansionEntry(entry:Object):Boolean
		{
			var filePath:String;
			var parts:Array;
			var folder:String;
			var infoFile:File;
			var text:String;
			var parsed:Object;
			var raw:*;
			if (!entry || !entry["file"])
			{
				return false;
			};
			filePath = String(entry["file"]).replace(/\\/g, "/");
			if (filePath.toLowerCase().indexOf("expansions/stages/") != 0)
			{
				return false;
			};
			parts = filePath.split("/");
			if (parts.length < 3 || !parts[2])
			{
				return false;
			};
			folder = String(parts[2]);
			try
			{
				infoFile = File.applicationDirectory.resolvePath("expansions/stages/" + folder + "/info.json");
				if (!infoFile.exists)
				{
					return false;
				};
				text = JsonFile.readText(infoFile);
				if (!text)
				{
					return false;
				};
				parsed = JSON.parse(text);
				if (parsed && parsed.enabled != null)
				{
					raw = parsed.enabled;
					return raw === false || String(raw).toLowerCase() == "false" || String(raw) == "0" || String(raw).toLowerCase() == "off";
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		private static function copyFields(dst:Object, src:Object):void
		{
			var key:String;
			if (!dst || !src)
			{
				return;
			};
			for (key in src)
			{
				dst[key] = src[key];
			};
		}

		/** Stock / already-pooled tracks: fix PassKey from JSON guid only. */
		private static function retargetExistingMusicPassKeys(music:Object):int
		{
			var id:String;
			var entry:Object;
			var n:int;
			var RM:Class;
			var existing:*;
			var guid:String;
			if (!music)
			{
				return 0;
			};
			try
			{
				RM = EngineRefs.ssf2("util.ResourceManager") as Class;
			}
			catch (clsErr:*)
			{
				return 0;
			};
			if (!RM)
			{
				return 0;
			};
			n = 0;
			for (id in music)
			{
				entry = music[id];
				if (!entry || entry["guid"] == null)
				{
					continue;
				};
				guid = String(entry["guid"]);
				if (!guid)
				{
					continue;
				};
				try
				{
					existing = RM["getResourceByID"](id);
				}
				catch (getErr:*)
				{
					existing = null;
				};
				if (!existing)
				{
					continue;
				};
				try
				{
					if (("updatePassKey" in existing) && String(existing["PassKey"] || "") != guid)
					{
						existing["updatePassKey"](guid);
						n++;
					};
				}
				catch (pkErr:*)
				{
				};
			};
			return n;
		}

		/**
		 * Pack songs on disk that are not in the stock manifest: one Resource each.
		 * Skips ids already pooled or listed in manifestJSONData.music (stock).
		 */
		private static function registerMissingPackMusic(music:Object):int
		{
			var id:String;
			var entry:Object;
			var n:int;
			var RM:Class;
			var ResCls:Class;
			var existing:*;
			var res:*;
			var file:String;
			var filePub:String;
			var guid:String;
			var musicType:int;
			var manifestMusic:Object;
			var soundFile:File;
			if (!music)
			{
				return 0;
			};
			try
			{
				RM = EngineRefs.ssf2("util.ResourceManager") as Class;
				ResCls = EngineRefs.ssf2("util.Resource") as Class;
			}
			catch (clsErr:*)
			{
				return 0;
			};
			if (!RM || !ResCls)
			{
				return 0;
			};
			musicType = int(ResCls["MUSIC"]);
			manifestMusic = null;
			try
			{
				if (RM["manifestJSONData"])
				{
					manifestMusic = RM["manifestJSONData"]["music"];
				};
			}
			catch (manErr:*)
			{
			};
			n = 0;
			for (id in music)
			{
				entry = music[id];
				if (!entry)
				{
					continue;
				};
				if (manifestMusic && manifestMusic[id])
				{
					continue;
				};
				try
				{
					existing = RM["getResourceByID"](id);
				}
				catch (getErr:*)
				{
					existing = null;
				};
				if (existing)
				{
					continue;
				};
				file = String(entry["file"] || (id + ".swf"));
				if (!file)
				{
					continue;
				};
				// Only register when the SWF is actually under data/sound.
				try
				{
					soundFile = File.applicationDirectory.resolvePath("data/sound/" + file.replace(/^.*[\\\/]/, ""));
					if (!soundFile.exists)
					{
						soundFile = File.applicationDirectory.resolvePath("data/sound/" + id + ".swf");
					};
					if (!soundFile.exists)
					{
						continue;
					};
				}
				catch (fileErr:*)
				{
					continue;
				};
				filePub = String(entry["file_pub"] || file);
				guid = entry["guid"] != null ? String(entry["guid"]) : "";
				try
				{
					res = new ResCls(id, file, filePub, guid, musicType);
					res["SoftFail"] = true;
					RM["addResource"](res);
					if (RM["manifestJSONData"])
					{
						if (!RM["manifestJSONData"]["music"])
						{
							RM["manifestJSONData"]["music"] = {};
						};
						RM["manifestJSONData"]["music"][id] = entry;
					};
					n++;
				}
				catch (addErr:*)
				{
					logLine("music fail id=" + id + " err=" + addErr);
				};
			};
			if (n > 0)
			{
				logLine("musicRes=" + n);
			};
			return n;
		}

		private static function registerCharactersFromSection(chars:Object, host:*):void
		{
			var id:String;
			var entry:Object;
			var file:String;
			if (!chars || !host)
			{
				return;
			};
			for (id in chars)
			{
				entry = chars[id];
				if (!entry)
				{
					continue;
				};
				file = String(entry["file"] || "");
				if (file.indexOf("expansions/") != 0)
				{
					continue;
				};
				try
				{
					if (host["registerMappedCharacter"])
					{
						host["registerMappedCharacter"](id, entry);
					};
				}
				catch (regErr:*)
				{
				};
			};
		}

		private static function syncCharacterFolders(live:Object, disk:Object):int
		{
			var root:File;
			var listing:Array;
			var i:int;
			var folder:File;
			var info:Object;
			var id:String;
			var name:String;
			var fighter:File;
			var rel:String;
			var n:int;
			var entry:Object;
			try
			{
				root = File.applicationDirectory.resolvePath("expansions/character");
				if (!root.exists || !root.isDirectory)
				{
					return 0;
				};
				listing = root.getDirectoryListing();
			}
			catch (listErr:*)
			{
				return 0;
			};
			if (!disk["character"])
			{
				disk["character"] = {};
			};
			if (!live["character"])
			{
				live["character"] = {};
			};
			n = 0;
			i = 0;
			while (i < listing.length)
			{
				folder = listing[i] as File;
				i++;
				if (!folder || !folder.isDirectory || folder.name.charAt(0) == "_")
				{
					continue;
				};
				info = readInfo(folder);
				if (info && info["alts"] != null && String(info["alts"]).length > 0 && String(info["altKind"] || "").toLowerCase() != "echo")
				{
					continue;
				};
				id = info && info["id"] ? String(info["id"]) : folder.name.replace(/[^a-zA-Z0-9_]/g, "_");
				if (!id || id.toLowerCase() == "metal")
				{
					continue;
				};
				name = info && info["name"] ? String(info["name"]) : id;
				fighter = firstSwf(folder);
				if (!fighter)
				{
					continue;
				};
				rel = "expansions/character/" + folder.name + "/" + fighter.name;
				entry = live["character"][id];
				if (!entry)
				{
					entry = {
						"file": rel,
						"file_pub": rel,
						"expansion": true,
						"name": name
					};
					live["character"][id] = entry;
				}
				else
				{
					if (!entry["name"] && name)
					{
						entry["name"] = name;
					};
					if (!entry["file"])
					{
						entry["file"] = rel;
						entry["file_pub"] = rel;
					};
				};
				if (noteDiskDelta(disk["character"], id, entry, name, rel))
				{
					n++;
				};
			};
			return n;
		}

		private static function syncStageFolders(live:Object, disk:Object):int
		{
			var root:File;
			var listing:Array;
			var i:int;
			var folder:File;
			var info:Object;
			var id:String;
			var name:String;
			var swf:File;
			var rel:String;
			var n:int;
			var entry:Object;
			try
			{
				root = File.applicationDirectory.resolvePath("expansions/stages");
				if (!root.exists || !root.isDirectory)
				{
					return 0;
				};
				listing = root.getDirectoryListing();
			}
			catch (listErr:*)
			{
				return 0;
			};
			if (!disk["stage"])
			{
				disk["stage"] = {};
			};
			if (!live["stage"])
			{
				live["stage"] = {};
			};
			n = restoreStockStageFiles(live, disk);
			i = 0;
			while (i < listing.length)
			{
				folder = listing[i] as File;
				i++;
				if (!folder || !folder.isDirectory || folder.name.charAt(0) == "_")
				{
					continue;
				};
				info = readInfo(folder);
				id = info && info["id"] ? String(info["id"]) : folder.name.replace(/[^a-zA-Z0-9_]/g, "_");
				// Discovery already parked this pack off the vanilla id. Do not write the pack path back onto it.
				if (stockStageSwfExists(id))
				{
					logLine("stock skip id=" + id + " folder=" + folder.name);
					continue;
				}
				if (!id || id == "xpstage" || id == "random" || id == "sxp")
				{
					continue;
				};
				if (info && info["enabled"] === false)
				{
					continue;
				};
				name = info && info["name"] ? String(info["name"]) : id;
				swf = firstSwf(folder);
				if (!swf)
				{
					continue;
				};
				rel = "expansions/stages/" + folder.name + "/" + swf.name;
				entry = live["stage"][id];
				if (!entry)
				{
					entry = {
						"name": name,
						"file": rel,
						"file_pub": rel
					};
					live["stage"][id] = entry;
				}
				else
				{
					if (name && name != id)
					{
						entry["name"] = name;
					}
					else if (!entry["name"])
					{
						entry["name"] = name;
					};
					if (!entry["file"])
					{
						entry["file"] = rel;
						entry["file_pub"] = rel;
					};
				};
				if (noteDiskDelta(disk["stage"], id, entry, name, rel))
				{
					n++;
				};
			};
			return n;
		}

		/** data/stage/<id>.swf is vanilla. A pack path saved on that row is put back. */
		private static function stockStageSwfExists(id:String):Boolean
		{
			var stock:File;
			if (!id)
			{
				return false;
			};
			try
			{
				stock = File.applicationDirectory.resolvePath("data/stage/" + id + ".swf");
				return Boolean(stock && stock.exists);
			}
			catch (stockErr:*)
			{
			};
			return false;
		}

		private static function restoreStockStageFiles(live:Object, disk:Object):int
		{
			var id:String;
			var row:Object;
			var file:String;
			var n:int;
			n = 0;
			if (!disk || !disk["stage"])
			{
				return 0;
			};
			for (id in disk["stage"])
			{
				if (!stockStageSwfExists(id))
				{
					continue;
				};
				row = disk["stage"][id];
				file = row ? String(row["file"] || "").replace(/\\/g, "/") : "";
				if (file.indexOf("expansions/stages/") != 0)
				{
					continue;
				};
				row["file"] = id + ".swf";
				if (live && live["stage"] && live["stage"][id])
				{
					live["stage"][id]["file"] = id + ".swf";
				};
				logLine("stock restore id=" + id + " file=" + id + ".swf");
				n++;
			};
			return n;
		}

		private static function noteDiskDelta(bucket:Object, id:String, liveEntry:Object, name:String, rel:String):Boolean
		{
			var cur:Object;
			var changed:Boolean;
			if (!bucket || !id || !liveEntry)
			{
				return false;
			};
			cur = bucket[id];
			changed = false;
			if (!cur)
			{
				cur = {};
				bucket[id] = cur;
				changed = true;
			};
			if (name && String(cur["name"] || "") != name)
			{
				cur["name"] = name;
				changed = true;
			};
			if (rel && String(cur["file"] || "") != rel)
			{
				cur["file"] = rel;
				cur["file_pub"] = rel;
				changed = true;
			};
			if (liveEntry["guid"] != null && String(cur["guid"] || "") != String(liveEntry["guid"]))
			{
				cur["guid"] = liveEntry["guid"];
				changed = true;
			};
			if (liveEntry["expansion"] && !cur["expansion"])
			{
				cur["expansion"] = true;
				changed = true;
			};
			return changed;
		}

		private static function firstSwf(folder:File):File
		{
			var listing:Array;
			var i:int;
			var file:File;
			var lower:String;
			try
			{
				listing = folder.getDirectoryListing();
			}
			catch (err:*)
			{
				return null;
			};
			i = 0;
			while (i < listing.length)
			{
				file = listing[i] as File;
				i++;
				if (!file || file.isDirectory)
				{
					continue;
				};
				lower = file.name.toLowerCase();
				if (lower == "assets.swf" || lower == "character_template.swf")
				{
					continue;
				};
				if (lower.lastIndexOf(".swf") == lower.length - 4 || lower.lastIndexOf(".ssf") == lower.length - 4)
				{
					return file;
				};
			};
			return null;
		}

		private static function readInfo(folder:File):Object
		{
			try
			{
				return JsonFile.read(folder.resolvePath("info.json"));
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function liveMappings():Object
		{
			var RM:Class;
			try
			{
				RM = EngineRefs.ssf2("util.ResourceManager") as Class;
				return RM["getResourceByID"]("mappings").getProp("metadata");
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function readDisk():Object
		{
			try
			{
				return JsonFile.read(File.applicationDirectory.resolvePath(REL));
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function writeDisk(data:Object):Boolean
		{
			try
			{
				return JsonFile.write(File.applicationDirectory.resolvePath(REL), data, true);
			}
			catch (err:*)
			{
			};
			return false;
		}

		private static function logLine(msg:String):void
		{
			var line:String;
			var MH:Class;
			line = "[mappings_overlay] " + msg;
			try
			{
				MH = EngineRefs.ssf2("modhost.ModHost") as Class;
				if (MH && MH["appendGameLog"])
				{
					MH["appendGameLog"](line);
					return;
				};
			}
			catch (err:*)
			{
			};
			try
			{
				EngineRefs.gameLog(line);
			}
			catch (gErr:*)
			{
				trace(line);
			};
		}
	}
}
