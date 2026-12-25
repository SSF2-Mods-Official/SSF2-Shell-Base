package com.mcleodgaming.ssf2.util
{
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.getTimer;
	import flash.utils.setTimeout;
	import com.mcleodgaming.ssf2.*;
	import ssf2mm.shared.EngineRefs;

	/**
	 * O(1) roster index from expansions/state/roster-index.json (MM bake).
	 * When present and kill-switch absent, Play/CSS register from the index —
	 * no expansions/character directory listing on CSS open.
	 * Kill-switch: expansions/state/roster-scale.off
	 */
	public class ExpansionRosterIndex
	{
		public static const INDEX_REL:String = "expansions/state/roster-index.json";
		public static const KILL_REL:String = "expansions/state/roster-scale.off";
		public static const PAGES_REL:String = "expansions/state/roster-scale-pages.json";
		public static const BUDGET_MS:int = 8;

		private static var s_loaded:Boolean;
		private static var s_enabled:Boolean;
		private static var s_entries:Array; /* {Id, DisplayName, FolderRelative, SelectChipRelative, …} */
		private static var s_byId:Object;
		private static var s_applied:Boolean;
		private static var s_applyI:int;
		private static var s_host:*;
		private static var s_mappings:Object;
		private static var s_pumping:Boolean;
		private static var s_onApplied:Function;
		private static var s_fixturePages:Array;

		public static function resetSession():void
		{
			s_loaded = false;
			s_enabled = false;
			s_entries = null;
			s_byId = null;
			s_applied = false;
			s_applyI = 0;
			s_host = null;
			s_mappings = null;
			s_pumping = false;
			s_onApplied = null;
			s_fixturePages = null;
		}

		/** True when index file exists and kill-switch is absent. Default ON. */
		public static function enabled():Boolean
		{
			ensureLoaded();
			return s_enabled;
		}

		public static function count():int
		{
			ensureLoaded();
			return s_entries ? s_entries.length : 0;
		}

		public static function applied():Boolean
		{
			return s_applied;
		}

		public static function getEntry(id:String):Object
		{
			ensureLoaded();
			if (!s_byId || !id)
			{
				return null;
			};
			return s_byId[id];
		}

		public static function orderedIds():Array
		{
			var out:Array;
			var i:int;
			var e:Object;
			ensureLoaded();
			out = [];
			if (!s_entries)
			{
				return out;
			};
			i = 0;
			while (i < s_entries.length)
			{
				e = s_entries[i];
				if (e && e.Id)
				{
					out.push(String(e.Id));
				};
				i++;
			};
			return out;
		}

		/** Optional fixture CSS page book from roster-scale-pages.json (does not touch saveExt). */
		public static function fixturePages():Array
		{
			ensureLoaded();
			return s_fixturePages;
		}

		public static function hasStamp(id:String):Boolean
		{
			return selectChipRel(id).length > 0;
		}

		public static function selectChipRel(id:String):String
		{
			var e:Object;
			var rel:String;
			var f:File;
			e = getEntry(id);
			if (!e)
			{
				return "";
			};
			if (e.SelectChipRelative && String(e.SelectChipRelative).length > 0)
			{
				return String(e.SelectChipRelative);
			};
			if (e.FolderRelative && String(e.FolderRelative).length > 0)
			{
				rel = String(e.FolderRelative) + "/assets/select.png";
				try
				{
					f = File.applicationDirectory.resolvePath(rel);
					if (f && f.exists)
					{
						e.SelectChipRelative = rel;
						e.StampPresent = true;
						return rel;
					};
				}
				catch (chipErr:*)
				{
				};
			};
			return "";
		}

		public static function folderNativePath(id:String):String
		{
			return entryFolderNativePath(getEntry(id));
		}

		/** Resolve FolderRelative on a specific index row (not s_byId last-wins). */
		public static function entryFolderNativePath(e:Object):String
		{
			var rel:String;
			var f:File;
			if (!e || !e.FolderRelative)
			{
				return "";
			};
			rel = String(e.FolderRelative);
			try
			{
				f = File.applicationDirectory.resolvePath(rel);
				if (f && f.exists)
				{
					return f.nativePath;
				};
			}
			catch (pathErr:*)
			{
			};
			return "";
		}

		/**
		 * Register all index entries into mappings + ModHost without directory listing.
		 * Chunks under BUDGET_MS when stage is available; otherwise does a sync pass
		 * (real ~75 packs stay under budget; N=1000 uses the pump).
		 */
		public static function applyRegister(host:*, mappings:Object, onDone:Function = null):void
		{
			ensureLoaded();
			if (!s_enabled || !s_entries || s_entries.length < 1)
			{
				if (onDone != null)
				{
					onDone(false);
				};
				return;
			};
			if (s_applied)
			{
				if (onDone != null)
				{
					onDone(true);
				};
				return;
			};
			s_host = host;
			s_mappings = mappings;
			s_onApplied = onDone;
			s_applyI = 0;
			/* Always budgeted — sync register×N on Title/CSS Not Responds at 75+. */
			startPump();
		}

		private static function ensureLoaded():void
		{
			var kill:File;
			var file:File;
			var stream:FileStream;
			var raw:String;
			var data:Object;
			var pagesFile:File;
			if (s_loaded)
			{
				return;
			};
			s_loaded = true;
			s_enabled = false;
			s_entries = [];
			s_byId = {};
			try
			{
				kill = File.applicationDirectory.resolvePath(KILL_REL);
				if (kill && kill.exists)
				{
					logLine("disabled via=kill-switch");
					return;
				};
			}
			catch (killErr:*)
			{
			};
			try
			{
				file = File.applicationDirectory.resolvePath(INDEX_REL);
				if (!file || !file.exists)
				{
					logLine("miss path=" + INDEX_REL);
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				raw = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				data = JSON.parse(raw);
				if (data && (data.Entries is Array))
				{
					s_entries = data.Entries as Array;
				}
				else if (data && (data.entries is Array))
				{
					s_entries = data.entries as Array;
				}
				indexEntries();
				s_enabled = s_entries && s_entries.length > 0;
				logLine("load n=" + (s_entries ? s_entries.length : 0)
					+ " on=" + (s_enabled ? 1 : 0));
			}
			catch (loadErr:*)
			{
				logLine("load err " + loadErr);
				s_enabled = false;
				s_entries = [];
			}
			try
			{
				pagesFile = File.applicationDirectory.resolvePath(PAGES_REL);
				if (pagesFile && pagesFile.exists)
				{
					stream = new FileStream();
					stream.open(pagesFile, FileMode.READ);
					raw = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					data = JSON.parse(raw);
					if (data && (data.pages is Array))
					{
						s_fixturePages = data.pages as Array;
					}
					else if (data is Array)
					{
						s_fixturePages = data as Array;
					}
					if (s_fixturePages)
					{
						GameLog.write("[roster_index] fixture pages=" + s_fixturePages.length);
					}
				}
			}
			catch (pagesErr:*)
			{
			}
		}

		private static function indexEntries():void
		{
			var i:int;
			var e:Object;
			var id:String;
			s_byId = {};
			if (!s_entries)
			{
				return;
			};
			i = 0;
			while (i < s_entries.length)
			{
				e = s_entries[i];
				if (e)
				{
					id = String(e.Id || e.id || "");
					if (id)
					{
						e.Id = id;
						/* First wins — duplicate Id=silver must keep Silver folder, not Tails. */
						if (!s_byId[id])
						{
							s_byId[id] = e;
						};
					};
				};
				i++;
			};
		}

		private static function pumpRoot():*
		{
			try
			{
				return EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			}
			catch (rootErr:*)
			{
			};
			return null;
		}

		private static function startPump():void
		{
			var root:*;
			if (s_pumping)
			{
				return;
			};
			s_pumping = true;
			root = pumpRoot();
			if (root)
			{
				root.addEventListener(Event.ENTER_FRAME, onPumpFrame, false, 0, true);
				logLine("pump start n=" + s_entries.length + " budget=" + BUDGET_MS);
				return;
			};
			setTimeout(function ():void
			{
				var r:*;
				r = pumpRoot();
				if (r)
				{
					r.addEventListener(Event.ENTER_FRAME, onPumpFrame, false, 0, true);
					logLine("pump start n=" + s_entries.length + " budget=" + BUDGET_MS);
					return;
				};
				applySliceSync(999999);
				finishApplied();
			}, 16);
		}

		private static function onPumpFrame(e:Event):void
		{
			var root:*;
			if (!s_pumping)
			{
				return;
			};
			applySliceSync(BUDGET_MS);
			if (s_applyI >= s_entries.length)
			{
				root = pumpRoot();
				if (root)
				{
					try
					{
						root.removeEventListener(Event.ENTER_FRAME, onPumpFrame);
					}
					catch (rmErr:*)
					{
					};
				};
				finishApplied();
			};
		}

		private static function applySliceSync(budgetMs:int, maxCount:int = -1):void
		{
			var t0:int;
			var e:Object;
			var id:String;
			var folder:String;
			var fighter:String;
			var name:String;
			var did:int;
			t0 = getTimer();
			did = 0;
			while (s_applyI < s_entries.length)
			{
				if (maxCount >= 0 && did >= maxCount)
				{
					break;
				};
				e = s_entries[s_applyI];
				s_applyI++;
				if (!e)
				{
					continue;
				};
				id = String(e.Id || "");
				if (!id)
				{
					continue;
				};
				/* Never register a vanilla roster id from the index. */
				if (ExpansionPickReadyRules.isVanillaRosterId(id))
				{
					continue;
				};
				/* Use THIS row's FolderRelative — duplicate Id=silver must not
				 * resolve via s_byId last-wins (Tails folder stole Silver). */
				folder = entryFolderNativePath(e);
				if (!e.StampPresent && folder && isAltOrDisabledFolder(folder))
				{
					continue;
				};
				if (folder)
				{
					RealExpansionsMod.notePackFolder(id, folder);
				};
				name = String(e.DisplayName || e.displayName || id);
				fighter = String(e.FighterRelative || e.fighterRelative || "");
				RealExpansionsMod.registerFromIndex(s_host, s_mappings, id, name, fighter);
				did++;
				if (budgetMs < 999999 && (getTimer() - t0) >= budgetMs)
				{
					break;
				};
			};
		}

		/** Synchronously register a single character from roster-index.json if not yet pumped into ResourceManager.pool. */
		public static function ensureRegistered(id:String):Boolean
		{
			var e:Object;
			var folder:String;
			var name:String;
			var fighter:String;
			var RM:Class;
			var maps:Object;
			if (!id)
			{
				return false;
			};
			ensureLoaded();
			if (!s_enabled || !s_byId)
			{
				return false;
			};
			e = s_byId[id];
			if (!e)
			{
				return false;
			};
			if (ExpansionPickReadyRules.isVanillaRosterId(id))
			{
				return false;
			};
			try
			{
				RM = (EngineRefs.ssf2("util.ResourceManager") as Class);
				if (!RM)
				{
					return false;
				};
				if (RM["poolHash"] && RM["poolHash"][id])
				{
					return true;
				};
				maps = s_mappings ? s_mappings : RM["getResourceByID"]("mappings").getProp("metadata");
				folder = entryFolderNativePath(e);
				if (!e.StampPresent && folder && isAltOrDisabledFolder(folder))
				{
					return false;
				};
				if (folder)
				{
					RealExpansionsMod.notePackFolder(id, folder);
				};
				name = String(e.DisplayName || e.displayName || id);
				fighter = String(e.FighterRelative || e.fighterRelative || "");
				RealExpansionsMod.registerFromIndex(s_host, maps, id, name, fighter);
				logLine("ensure id=" + id);
				return true;
			}
			catch (err:*)
			{
				logLine("ensure err id=" + id + " err=" + err);
			};
			return false;
		}

		/** Guard against stale v1 roster-index.json that indexed alts or disabled folders. */
		private static function isAltOrDisabledFolder(folderPath:String):Boolean
		{
			var info:File;
			var stream:FileStream;
			var raw:String;
			var parsed:Object;
			try
			{
				info = new File(folderPath).resolvePath("info.json");
				if (!info || !info.exists)
				{
					return false;
				};
				stream = new FileStream();
				stream.open(info, FileMode.READ);
				raw = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				parsed = JSON.parse(raw);
				if (!parsed)
				{
					return false;
				};
				if (parsed.enabled === false)
				{
					return true;
				};
				if (parsed.alts != null && String(parsed.alts).length > 0 && String(parsed.altKind || "").toLowerCase() != "echo")
				{
					return true;
				};
			}
			catch (infoErr:*)
			{
			};
			return false;
		}

		private static function finishApplied():void
		{
			var cb:Function;
			s_applied = true;
			s_pumping = false;
			logLine("applied n=" + (s_entries ? s_entries.length : 0) + " via=pump");
			cb = s_onApplied;
			s_onApplied = null;
			if (cb != null)
			{
				cb(true);
			};
		}

		private static function logLine(msg:String):void
		{
			try
			{
				EngineRefs.gameLog("[roster_index] " + msg);
			}
			catch (logErr:*)
			{
				try
				{
					GameLog.write("[roster_index] " + msg);
				}
				catch (glErr:*)
				{
				};
			};
		}
	}
}
