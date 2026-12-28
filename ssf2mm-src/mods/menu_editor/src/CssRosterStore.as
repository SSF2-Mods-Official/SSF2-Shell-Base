package
{
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.ByteArray;
	import flash.utils.getTimer;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Character Select roster persistence and sync: saved rows and page book (css_editor_rows,
	 * css_editor_pages), stock defaults, id sanitizing, Random, and seen-expansion placement.
	 */
	public class CssRosterStore
	{
		private static const SAVE_KEY:String = "css_editor_rows";
		private static const SAVE_KEY_OLD:String = "css_editor.rows";
		private static const SAVE_PAGES:String = "css_editor_pages";
		private static const SAVE_SEEN:String = "css_editor_seen_expansions";
		private static const SAVE_CUSTOM:String = "css_editor_custom";
		[Embed(source="../og_character_select.json", mimeType="application/octet-stream")]
		private static const OgScreenBytes:Class;

		private var mod:CssEditorMod;
		private var m_defaultIcon:Object;

		public function CssRosterStore(owner:CssEditorMod)
		{
			mod = owner;
		}

		internal function onRestore():void
		{
			var mappings:Object;
			if (!mod.m_defaults)
			{
				captureDefaults();
			};
			if (!mod.m_defaults)
			{
				return;
			};
			mod.m_pages = null;
			mod.m_page = 0;
			mod.m_hasCustomLayout = false;
			try
			{
				if (mod.m_host)
				{
					mod.m_host.setSaveData(SAVE_CUSTOM, false);
				};
			}
			catch (custErr:*)
			{
			};
			applyRows(GridRows.cloneRows(mod.m_defaults), false);
			mod.m_paging.hidePageClips();
			clearSaved();
			mappings = EditorEngine.mappings();
			markInstalledExpansionsSeen(mappings);
			if (mappings && mappings.character_select_screen)
			{
				if (mod.m_defaultPos)
				{
					mappings.character_select_screen.position.x = Number(mod.m_defaultPos.x);
					mappings.character_select_screen.position.y = Number(mod.m_defaultPos.y);
				};
				if (m_defaultIcon)
				{
					mappings.character_select_screen.icon_size.width = Number(m_defaultIcon.width);
					mappings.character_select_screen.icon_size.height = Number(m_defaultIcon.height);
				};
			};
			mod.m_removeIds = {};
			mod.m_mode = CssEditorMod.MODE_SORT;
			mod.m_addUi.closeAddPopup();
			try
			{
				if (mod.m_host)
				{
					mod.m_host.notify("Character Select restored to the original roster.");
				};
			}
			catch (err:*)
			{
			};
		}

		internal function captureDefaults():void
		{
			var disk:Object;
			var screen:Object;
			var og:Object;
			og = loadOgScreen();
			disk = og ? og : EditorEngine.appJson("data/misc/mappings.json");
			if (og)
			{
				screen = og;
			}
			else if (disk && disk.character_select_screen)
			{
				screen = disk.character_select_screen;
			}
			else
			{
				return;
			};
			mod.m_defaults = GridRows.cloneRows(screen.rows as Array);
			if (screen.position)
			{
				mod.m_defaultPos = {
					"x": Number(screen.position.x),
					"y": Number(screen.position.y)
				};
			};
			if (screen.icon_size)
			{
				m_defaultIcon = {
					"width": Number(screen.icon_size.width || 42),
					"height": Number(screen.icon_size.height || 42)
				};
			};
		}

		internal function applySaved():void
		{
			var mappings:Object;
			var saved:Array;
			var liveCount:int;
			var placed:int;
			var t0:int;
			var tBook:int;
			var tFinish:int;
			try
			{
				if (!mod.m_host)
				{
					return;
				};
				try
				{
					mod.m_hasCustomLayout = mod.m_host.getSaveData(SAVE_CUSTOM) === true;
				}
				catch (custLoadErr:*)
				{
				};
				t0 = getTimer();
				mappings = EditorEngine.mappings();
				if (!mappings || !mappings.character_select_screen)
				{
					return;
				};
				liveCount = GridRows.flatten(mappings.character_select_screen.rows as Array).length;
				if (mod.m_rosterLive && mod.m_pages && mod.m_pages.length > 0
					&& mod.m_page >= 0 && mod.m_page < mod.m_pages.length
					&& liveCount == GridRows.flatten(mod.m_pages[mod.m_page] as Array).length)
				{
					mod.cssLog("applySaved branch=skip liveIds=" + liveCount + " page=" + mod.m_page);
					return;
				};
				/* Reuse in-memory pages — re-parsing SAVE_PAGES every CSS show cost ~100ms. */
				if ((mod.m_pages && mod.m_pages.length > 0) || loadPageBook())
				{
					tBook = getTimer() - t0;
					if (mod.m_page < 0 || mod.m_page >= mod.m_pages.length)
					{
						mod.m_page = 0;
					};
					saved = GridRows.cloneRows(mod.m_pages[mod.m_page] as Array);
					placed = finishSavedRoster(saved, mappings, true);
					tFinish = getTimer() - t0;
					/* Re-read rows after apply — pre-apply liveCount stays stock-sized. */
					liveCount = GridRows.flatten(mappings.character_select_screen.rows as Array).length;
					mod.m_rosterLive = GridRows.flatten(saved).length <= liveCount;
					mod.cssLog("applySaved branch=pages savedIds=" + GridRows.flatten(saved).length
						+ " liveIds=" + liveCount + " placed=" + placed
						+ " bookMs=" + tBook + " finishMs=" + tFinish);
					return;
				};
				saved = EditorSave.loadRows(mod.m_host, SAVE_KEY, SAVE_KEY_OLD);
				if (saved && GridRows.flatten(saved).length > 0)
				{
					placed = finishSavedRoster(saved, mappings, false);
					mod.cssLog("applySaved branch=rows savedIds=" + GridRows.flatten(saved).length + " liveIds=" + liveCount + " placed=" + placed);
					return;
				};
				if (saveKeyPresent())
				{
					mod.cssLog("applySaved branch=unreadable liveIds=" + liveCount);
					return;
				};
				saved = GridRows.cloneRows(mappings.character_select_screen.rows as Array);
				var prunedNoSave:Boolean = pruneRemovedCharacters(saved, mappings, false);
				applyPendingQueue(saved, false);
				placed = placeUnseenExpansions(saved, mappings);
				if (prunedNoSave || placed > 0)
				{
					applyRows(saved, true);
				};
				mod.cssLog("applySaved branch=nosave liveIds=" + liveCount + " placed=" + placed);
			}
			catch (stepErr:*)
			{
				mod.cssLog("fail step=applySaved err=" + stepErr);
			};
		}

		private function pruneRemovedCharacters(saved:Array, mappings:Object, fromBook:Boolean):Boolean
		{
			var charsObj:Object = mappings ? (mappings.character || mappings.characters) : null;
			if (!charsObj || !saved)
			{
				return (false);
			};
			var valid:Object = {};
			var validCount:int = 0;
			var k:String;
			for (k in charsObj)
			{
				if (isEchoAltId(k))
				{
					continue;
				};
				valid[k] = true;
				validCount++;
			};
			if (validCount == 0)
			{
				return (false);
			};
			valid["random"] = true;
			var pruned:Boolean = false;
			var r:int = saved.length - 1;
			while (r >= 0)
			{
				var row:Array = saved[r] as Array;
				if (row)
				{
					var c:int = row.length - 1;
					while (c >= 0)
					{
						var cid:String = String(row[c] || "");
						if (cid && !valid[cid])
						{
							row.splice(c, 1);
							pruned = true;
						};
						c--;
					};
					if (row.length == 0)
					{
						saved.splice(r, 1);
						pruned = true;
					};
				};
				r--;
			};
			if (fromBook && mod.m_pages)
			{
				var pi:int = 0;
				while (pi < mod.m_pages.length)
				{
					var page:Array = mod.m_pages[pi] as Array;
					if (page && pi != mod.m_page)
					{
						var pr:int = page.length - 1;
						while (pr >= 0)
						{
							var prow:Array = page[pr] as Array;
							if (prow)
							{
								var pc:int = prow.length - 1;
								while (pc >= 0)
								{
									var pcid:String = String(prow[pc] || "");
									if (pcid && !valid[pcid])
									{
										prow.splice(pc, 1);
										pruned = true;
									};
									pc--;
								};
								if (prow.length == 0)
								{
									page.splice(pr, 1);
									pruned = true;
								};
							};
							pr--;
						};
					};
					pi++;
				};
			};
			return (pruned);
		}

		private function finishSavedRoster(saved:Array, mappings:Object, fromBook:Boolean):int
		{
			var placed:int;
			var pendingChanged:Boolean;
			var pruned:Boolean;
			pruned = pruneRemovedCharacters(saved, mappings, fromBook);
			seedSeenIfUnset(saved, mappings);
			pendingChanged = applyPendingQueue(saved, fromBook);
			placed = placeUnseenExpansions(saved, mappings);
			if (pruned || placed > 0 || pendingChanged)
			{
				if (fromBook && mod.m_pages && mod.m_page >= 0 && mod.m_page < mod.m_pages.length)
				{
					mod.m_pages[mod.m_page] = GridRows.cloneRows(saved);
				};
				applyRows(saved, true);
			}
			else
			{
				applyRows(saved, false);
			};
			return (placed);
		}

		private function saveKeyPresent():Boolean
		{
			return (EditorSave.has(mod.m_host, SAVE_PAGES) || EditorSave.has(mod.m_host, SAVE_KEY, SAVE_KEY_OLD));
		}

		private function writeRows(rows:Array):void
		{
			var how:int;
			try
			{
				how = EditorSave.setJson(mod.m_host, SAVE_KEY, GridRows.cloneRows(rows));
				if (how == 0)
				{
					mod.cssLog("writeRows failed " + EditorSave.lastError);
					return;
				};
				mod.cssLog("writeRows ids=" + GridRows.flatten(rows).length + (how == 2 ? " raw" : ""));
			}
			catch (stepErr:*)
			{
				mod.cssLog("fail step=writeRows err=" + stepErr);
			};
		}

		private function clearSaved():void
		{
			mod.m_pages = null;
			mod.m_page = 0;
			EditorSave.clearKeys(mod.m_host, [SAVE_KEY, SAVE_KEY_OLD, SAVE_PAGES]);
		}

		private function loadPageBook():Boolean
		{
			var book:Object;
			var pages:*;
			var i:int;
			var line:Array;
			var fixture:Array;
			/* Live scale fixture: expansions/state/roster-scale-pages.json overrides saveExt. */
			try
			{
				fixture = RosterScaleSave.fixturePages();
				if (fixture && fixture.length > 0)
				{
					mod.m_pages = [];
					i = 0;
					while (i < fixture.length && i < CssEditorMod.MAX_PAGES)
					{
						line = GridRows.toRows(fixture[i]);
						mod.m_pages.push(line ? line : [[]]);
						i++;
					};
					mod.m_page = 0;
					mod.cssLog("applySaved fixture pages=" + mod.m_pages.length + " via=roster-scale");
					return (true);
				};
			}
			catch (fixErr:*)
			{
			};
			book = EditorSave.getJson(mod.m_host, SAVE_PAGES);
			if (!book)
			{
				return (false);
			};
			pages = GridRows.asList(book.pages);
			if (!pages || pages.length < 1)
			{
				return (false);
			};
			mod.m_pages = [];
			i = 0;
			while (i < pages.length && i < CssEditorMod.MAX_PAGES)
			{
				line = GridRows.toRows(pages[i]);
				mod.m_pages.push(line ? line : [[]]);
				i++;
			};
			mod.m_page = 0;
			scrubCrossPageDupes();
			return (true);
		}

		private function scrubCrossPageDupes():void
		{
			var dropped:int;
			if (!mod.m_pages || mod.m_pages.length < 2)
			{
				return;
			};
			dropped = GridRows.keepOwnPages(mod.m_pages, [CssEditorMod.PAGE_PREV, CssEditorMod.PAGE_NEXT]);
			if (dropped > 0)
			{
				mod.cssLog("scrub cross-page dropped=" + dropped);
				writePages();
			};
		}

		private function writePages():void
		{
			var book:Object;
			try
			{
				if (!mod.m_host)
				{
					return;
				};
				try
				{
					mod.m_hasCustomLayout = mod.m_host.getSaveData(SAVE_CUSTOM) === true;
				}
				catch (custLoadErr:*)
				{
				};
				if (!mod.m_pages || mod.m_pages.length < 1)
				{
					mod.m_pages = [[]];
					mod.m_page = 0;
				};
				GridRows.keepOwnPages(mod.m_pages, [CssEditorMod.PAGE_PREV, CssEditorMod.PAGE_NEXT]);
				book = {"page": 0, "pages": mod.m_pages};
				mod.cssLog("writePages pages=" + mod.m_pages.length + " page=" + mod.m_page + " ids=" + pageIdCount(mod.m_page) + " own=" + ownCounts());
				EditorSave.setJson(mod.m_host, SAVE_PAGES, book);
			}
			catch (stepErr:*)
			{
				mod.cssLog("fail step=writePages err=" + stepErr);
			};
		}

		internal function markCustomLayout():void
		{
			mod.m_hasCustomLayout = true;
			try
			{
				if (mod.m_host)
				{
					mod.m_host.setSaveData(SAVE_CUSTOM, true);
				};
			}
			catch (err:*)
			{
			};
		}

		internal function applyRows(rows:Array, persist:Boolean):void
		{
			var mappings:Object;
			var cleaned:Array;
			var rawCount:int;
			var cleanCount:int;
			try
			{
				if (!rows)
				{
					return;
				};
				mappings = EditorEngine.mappings();
				if (!mappings || !mappings.character_select_screen)
				{
					return;
				};
				cleaned = sanitizeCssRows(rows, mappings);
				rawCount = GridRows.flatten(rows).length;
				cleanCount = GridRows.flatten(cleaned).length;
				/* Never auto-prune saved expansion characters while play-stamp-only still waits
				 * for ExpansionRosterIndex to pump them into mappings.character. */
				if (cleanCount < rawCount && cleanCount >= 40
					&& (!RosterScaleSave.enabled() || hasMappedExpansion(mappings)))
				{
					if (mod.m_pages && mod.m_page >= 0 && mod.m_page < mod.m_pages.length)
					{
						mod.m_pages[mod.m_page] = GridRows.cloneRows(cleaned);
					};
					pruneStaleSeen(mappings);
					mod.cssLog("prune saved=" + rawCount + " live=" + cleanCount);
					persist = true;
				};
				if (mod.m_paging.pageCount() > 1)
				{
					cleaned = mod.m_paging.ensureNavOn(cleaned);
				};
				mappings.character_select_screen.rows = cleaned;
				syncRandom(mappings, cleaned);
				mod.m_layout.hideLeftoverIcons(cleaned);
				mod.m_paging.rememberPage(cleaned);
				mod.m_rosterLive = true;
				if (persist && mod.m_host)
				{
					writeRows(cleaned);
					writePages();
				};
			}
			catch (stepErr:*)
			{
				mod.cssLog("fail step=applyRows err=" + stepErr);
			};
		}

		private function sanitizeCssRows(rows:Array, mappings:Object):Array
		{
			var out:Array;
			var r:int;
			var c:int;
			var line:Array;
			var next:Array;
			var id:String;
			var seen:Object;
			out = [];
			seen = {};
			r = 0;
			while (r < rows.length)
			{
				line = rows[r] as Array;
				next = [];
				if (line)
				{
					c = 0;
					while (c < line.length)
					{
						id = String(line[c]);
						if (id && !seen[id] && isAllowedCssId(id, mappings))
						{
							if (mod.m_paging.claimedByEarlierPage(id))
							{
								mod.cssLog("drop cross-page id=" + id);
							}
							else
							{
								next.push(id);
								seen[id] = true;
							};
						};
						c++;
					};
				};
				out.push(next);
				r++;
			};
			if (out.length <= 0)
			{
				out.push([]);
			};
			return (out);
		}

		private function isAllowedCssId(id:String, mappings:Object):Boolean
		{
			if (id == "random")
			{
				return (true);
			};
			if (mod.m_paging.isPageNav(id))
			{
				return (mod.m_paging.pageCount() > 1);
			};
			if (id == "cxp" || id == "xp")
			{
				return (false);
			};
			if (isJunkId(id, mappings))
			{
				return (false);
			};
			if (mappings.character && mappings.character[id])
			{
				return (true);
			};
			if (RosterScaleSave.enabled() && RosterScaleSave.hasId(id))
			{
				return (true);
			};
			return (false);
		}

		private function seedSeenIfUnset(saved:Array, mappings:Object):Boolean
		{
			var seen:Object;
			var ids:Array;
			var i:int;
			var id:String;
			seen = EditorSave.loadIdSet(mod.m_host, SAVE_SEEN);
			if (seen["*"])
			{
				return (false);
			};
			/* Only mark expansions already present on the saved CSS grid as seen, so newly
			 * installed characters (like v09b or ported fighters) still auto-place! */
			seen["*"] = true;
			ids = expansionIds(mappings);
			i = 0;
			while (i < ids.length)
			{
				id = String(ids[i]);
				if (id && (GridRows.inRows(saved, id) || inAnyBookPage(id)))
				{
					seen[id] = true;
				};
				i++;
			};
			EditorSave.writeIdSet(mod.m_host, SAVE_SEEN, seen);
			return (true);
		}

		private function inAnyBookPage(id:String):Boolean
		{
			var p:int;
			if (!id || !mod.m_pages)
			{
				return (false);
			};
			p = 0;
			while (p < mod.m_pages.length)
			{
				if (GridRows.inRows(mod.m_pages[p] as Array, id))
				{
					return (true);
				};
				p++;
			};
			return (false);
		}

		private function applyPendingQueue(saved:Array, fromBook:Boolean):Boolean
		{
			var file:File;
			var stream:FileStream;
			var raw:String;
			var data:Object;
			var changed:Boolean;
			var seen:Object;
			var oldId:String;
			var newId:String;
			var p:int;
			var addList:Array;
			var i:int;
			var id:String;
			changed = false;
			try
			{
				file = File.applicationDirectory.resolvePath("expansions/state/css-pending.json");
				if (!file || !file.exists)
				{
					return (false);
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				raw = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				try { file.deleteFile(); } catch (delErr:*) {};
				data = JSON.parse(raw);
				if (!data)
				{
					return (false);
				};
				seen = EditorSave.loadIdSet(mod.m_host, SAVE_SEEN);
				if (data.rename)
				{
					for (oldId in data.rename)
					{
						newId = String(data.rename[oldId] || "");
						if (!oldId || !newId || oldId == newId)
						{
							continue;
						};
						if (replaceIdInRows(saved, oldId, newId))
						{
							changed = true;
						};
						if (fromBook && mod.m_pages)
						{
							p = 0;
							while (p < mod.m_pages.length)
							{
								if (replaceIdInRows(mod.m_pages[p] as Array, oldId, newId))
								{
									changed = true;
								};
								p++;
							};
						};
						if (seen[oldId])
						{
							delete seen[oldId];
							seen[newId] = true;
						};
					};
				};
				addList = data.add as Array;
				if (addList)
				{
					i = 0;
					while (i < addList.length)
					{
						id = String(addList[i] || "");
						if (id && !GridRows.inRows(saved, id) && !inAnyBookPage(id))
						{
							delete seen[id];
						};
						i++;
					};
				};
				EditorSave.writeIdSet(mod.m_host, SAVE_SEEN, seen);
			}
			catch (err:*)
			{
				mod.cssLog("fail step=applyPendingQueue err=" + err);
			};
			return (changed);
		}

		private function replaceIdInRows(rows:Array, oldId:String, newId:String):Boolean
		{
			var r:int;
			var c:int;
			var line:Array;
			var hit:Boolean;
			if (!rows)
			{
				return (false);
			};
			hit = false;
			r = 0;
			while (r < rows.length)
			{
				line = rows[r] as Array;
				if (line)
				{
					c = 0;
					while (c < line.length)
					{
						if (String(line[c]) == oldId)
						{
							line[c] = newId;
							hit = true;
						};
						c++;
					};
				};
				r++;
			};
			return (hit);
		}

		private function pruneStaleSeen(mappings:Object):void
		{
			var seen:Object;
			var key:String;
			var changed:Boolean;
			if (!mappings || !mod.m_host)
			{
				return;
			};
			seen = EditorSave.loadIdSet(mod.m_host, SAVE_SEEN);
			changed = false;
			for (key in seen)
			{
				if (key == "*" || !key)
				{
					continue;
				};
				if (!isAllowedCssId(key, mappings))
				{
					delete seen[key];
					changed = true;
				};
			};
			if (changed)
			{
				EditorSave.writeIdSet(mod.m_host, SAVE_SEEN, seen);
			};
		}

		private function markInstalledExpansionsSeen(mappings:Object):void
		{
			var seen:Object;
			var ids:Array;
			var i:int;
			if (!mappings)
			{
				return;
			};
			seen = EditorSave.loadIdSet(mod.m_host, SAVE_SEEN);
			seen["*"] = true;
			ids = expansionIds(mappings);
			i = 0;
			while (i < ids.length)
			{
				seen[String(ids[i])] = true;
				i++;
			};
			EditorSave.writeIdSet(mod.m_host, SAVE_SEEN, seen);
		}

		private function placeUnseenExpansions(rows:Array, mappings:Object):int
		{
			var seen:Object;
			var ids:Array;
			var i:int;
			var id:String;
			var placed:int;
			if (!rows || !mappings)
			{
				return (0);
			};
			seen = EditorSave.loadIdSet(mod.m_host, SAVE_SEEN);
			ids = expansionIds(mappings);
			placed = 0;
			i = 0;
			while (i < ids.length)
			{
				id = String(ids[i]);
				if (id && !seen[id] && !GridRows.inRows(rows, id) && !inAnyBookPage(id) && isAllowedCssId(id, mappings) && !GridRows.isPinned(id))
				{
					GridRows.insertBeforePinned(rows, id);
					seen[id] = true;
					placed++;
				};
				i++;
			};
			if (placed > 0)
			{
				seen["*"] = true;
				EditorSave.writeIdSet(mod.m_host, SAVE_SEEN, seen);
			};
			return (placed);
		}

		private function hasMappedExpansion(mappings:Object):Boolean
		{
			var id:String;
			if (!mappings || !mappings.character)
			{
				return (false);
			};
			for (id in mappings.character)
			{
				if (isExpansionChar(id, mappings))
				{
					return (true);
				};
			};
			return (false);
		}

		private function expansionIds(mappings:Object):Array
		{
			var ids:Array;
			var id:String;
			var idxIds:Array;
			var i:int;
			ids = [];
			if (mappings && mappings.character)
			{
				for (id in mappings.character)
				{
					if (isExpansionChar(id, mappings) && ids.indexOf(id) < 0)
					{
						ids.push(id);
					};
				};
			};
			if (RosterScaleSave.enabled())
			{
				idxIds = RosterScaleSave.orderedIds();
				i = 0;
				while (idxIds && i < idxIds.length)
				{
					id = String(idxIds[i]);
					if (id && !isJunkId(id, mappings) && ids.indexOf(id) < 0)
					{
						ids.push(id);
					};
					i++;
				};
			};
			return (ids);
		}

		private function isExpansionChar(id:String, mappings:Object):Boolean
		{
			var entry:Object;
			var file:String;
			entry = mappings.character ? mappings.character[id] : null;
			if (!entry)
			{
				return (false);
			};
			file = String(entry.file || entry.file_pub || "");
			return (file.indexOf("expansions/") >= 0);
		}

		internal function collectIds(mappings:Object):Array
		{
			var ids:Array;
			var id:String;
			ids = [];
			if (mappings.character)
			{
				for (id in mappings.character)
				{
					if (ids.indexOf(id) < 0 && isAllowedCssId(id, mappings))
					{
						ids.push(id);
					};
				};
			};
			GridRows.appendMissing(ids, GridRows.flatten(mappings.character_select_screen.rows as Array), []);
			if (ids.indexOf("random") < 0)
			{
				ids.push("random");
			};
			return (ids);
		}

		private function syncRandom(mappings:Object, rows:Array):void
		{
			var list:Array;
			var ids:Array;
			var i:int;
			var id:String;
			var exclude:Array;
			ids = GridRows.flatten(rows);
			list = [];
			exclude = (mappings.exclude_character_from_random as Array) || [];
			i = 0;
			while (i < ids.length)
			{
				id = String(ids[i]);
				if (!GridRows.isPinned(id) && mappings.character && mappings.character[id] && exclude.indexOf(id) < 0)
				{
					list.push(id);
				};
				i++;
			};
			if (!mappings.random_characters)
			{
				mappings.random_characters = {};
			};
			mappings.random_characters.characters = list;
		}

		internal function isCssExpansionId(id:String):Boolean
		{
			return (id == "cxp" || id == "xp");
		}

		private function isEchoAltId(id:String):Boolean
		{
			if (!id)
			{
				return (false);
			};
			if (RosterScaleSave.isEchoId(id))
			{
				return (true);
			};
			try
			{
				var CA:Class = EngineRefs.ssf2("util.CharacterAlts") as Class;
				if (CA && CA["isEchoCharacter"] is Function && Boolean(CA["isEchoCharacter"](id)))
				{
					return (true);
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function isJunkId(id:String, mappings:Object = null):Boolean
		{
			if (!id)
			{
				return (true);
			};
			if (isEchoAltId(id))
			{
				return (true);
			};
			if (id == "obama" || id == "masterhand" || id == "masterhan")
			{
				if ((mappings && isExpansionChar(id, mappings)) || (RosterScaleSave.enabled() && RosterScaleSave.hasId(id)))
				{
					return (false);
				};
				return (true);
			};
			if (id.length >= 6 && id.substr(0, 5) == "empty")
			{
				return (true);
			};
			return (false);
		}

		private function pageIdCount(index:int):int
		{
			if (!mod.m_pages || index < 0 || index >= mod.m_pages.length)
			{
				return (0);
			};
			return (GridRows.flatten(mod.m_pages[index] as Array).length);
		}

		private function ownCounts():String
		{
			var parts:Array;
			var i:int;
			parts = [];
			i = 0;
			while (mod.m_pages && i < mod.m_pages.length)
			{
				parts.push(String(pageIdCount(i)));
				i++;
			};
			return (parts.join(","));
		}

		private function loadOgScreen():Object
		{
			var bytes:ByteArray;
			var data:Object;
			try
			{
				bytes = new OgScreenBytes() as ByteArray;
				data = JSON.parse(bytes.readUTFBytes(bytes.length));
			}
			catch (err:*)
			{
				data = null;
			};
			return (data && data.rows ? data : null);
		}
	}
}
