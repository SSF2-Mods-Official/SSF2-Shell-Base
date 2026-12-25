package com.mcleodgaming.ssf2.util
{
	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.media.Sound;
	import flash.utils.getTimer;
	import flash.utils.setTimeout;
	import com.mcleodgaming.ssf2.*;
	import com.mcleodgaming.ssf2.controllers.MenuController;
	import ssf2mm.shared.EngineRefs;

	/**
	 * First CSS pick after roster-scale index register: arm PA (charselect.png)
	 * and announcer (pack mp3 or narrator_expansion) under the roster id.
	 * Does not warm every pack on CSS open (that Not Responded).
	 */
	public class ExpansionPickReady
	{
		private static var s_done:Object = {};
		private static var s_paArmed:Object = {};
		private static var s_probeListening:Boolean = false;
		private static var s_probeDeadline:int = 0;
		private static var s_probeConsumed:Boolean = false;
		private static var s_probeTick:int = 0;

		private static function matchRunning():Boolean
		{
			try
			{
				return Boolean(EngineRefs.ssf2("controllers.GameController")["stageData"]);
			}
			catch (e:*)
			{
			};
			return false;
		}

		public static function resetSession():void
		{
			s_done = {};
			s_paArmed = {};
			s_probeListening = false;
			s_probeDeadline = 0;
			s_probeConsumed = false;
		}

		/** Watch expansions/state/pick-probe.json for ~30s after CSS open (live verify). */
		public static function armProbeWatch():void
		{
			var root:*;
			s_probeDeadline = getTimer() + 30000;
			if (s_probeListening)
			{
				return;
			};
			root = null;
			try
			{
				root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
			}
			catch (rootErr:*)
			{
			};
			if (!root)
			{
				setTimeout(armProbeWatch, 50);
				return;
			};
			s_probeListening = true;
			root.addEventListener(Event.ENTER_FRAME, onProbeFrame, false, 0, true);
		}

		private static function onProbeFrame(e:Event):void
		{
			var root:*;
			s_probeTick++;
			if (s_probeTick % 30 != 0 && getTimer() <= s_probeDeadline)
			{
				return;
			};
			if (getTimer() > s_probeDeadline || matchRunning())
			{
				root = e ? e.currentTarget : null;
				if (root)
				{
					try
					{
						root.removeEventListener(Event.ENTER_FRAME, onProbeFrame);
					}
					catch (rmErr:*)
					{
					};
				};
				s_probeListening = false;
				return;
			};
			tryConsumeProbe();
		}

		/**
		 * Live Bangmaster probe: write { "id":"len" } to expansions/state/pick-probe.json.
		 * Arms PA + announcer, resolves _charselect, writes pick-probe.result.txt (OK/FAIL).
		 */
		public static function tryConsumeProbe():void
		{
			var file:File;
			var stream:FileStream;
			var raw:String;
			var parsed:Object;
			var id:String;
			var ready:Object;
			var mc:MovieClip;
			var sound:Sound;
			var paOk:Boolean;
			var annOk:Boolean;
			var lines:Array;
			if (s_probeConsumed)
			{
				return;
			};
			try
			{
				file = File.applicationDirectory.resolvePath("expansions/state/pick-probe.json");
				file = new File(file.nativePath);
				if (!file.exists)
				{
					return;
				};
			}
			catch (missErr:*)
			{
				return;
			};
			id = "";
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				raw = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				parsed = JSON.parse(raw);
				id = parsed && parsed.id ? String(parsed.id) : "";
			}
			catch (readErr:*)
			{
				s_probeConsumed = true;
				writeProbeResult(["FAIL read " + readErr]);
				return;
			};
			s_probeConsumed = true;
			try
			{
				file.deleteFile();
			}
			catch (delErr:*)
			{
			};
			if (!id)
			{
				writeProbeResult(["FAIL empty id"]);
				return;
			};
			ready = ensureOnPick(id, "probe");
			/* Act like a CSS chip pick: park roster id on port 1 and changePic. */
			try
			{
				paintProbePort(id);
			}
			catch (paintErr:*)
			{
				logLine("probe paint err " + paintErr);
			};
			ExpansionFolderUi.whenSlotReady(id, "charselect", function ():void
			{
				var paOk2:Boolean;
				var annOk2:Boolean;
				var hudOk2:Boolean;
				var costumeOk2:Boolean;
				var sound2:Sound;
				var surface:String;
				var costumeSurface:String;
				var lines2:Array;
				var menu2:*;
				var meta:Object;
				var hudName:String;
				var hudSeries:String;
				paOk2 = false;
				hudOk2 = false;
				costumeOk2 = false;
				surface = "missing";
				costumeSurface = "missing";
				hudName = "";
				hudSeries = "";
				try
				{
					menu2 = MenuController.CurrentCharacterSelectMenu;
					if (menu2)
					{
						hudOk2 = ExpansionCssPaPaint.paintHud(menu2, 1, id, "probe-ready");
						paOk2 = ExpansionCssPaPaint.paintPort(menu2, 1, id, "probe-ready");
						surface = paOk2 ? "folder" : "paint-fail";
						/* Switch path: set costume>0 then re-park + apply (not Mario / not natural). */
						try
						{
							if (menu2.GameObj && menu2.GameObj.PlayerSettings
								&& menu2.GameObj.PlayerSettings.length > 0)
							{
								menu2.GameObj.PlayerSettings[0].costume = 6;
							};
						}
						catch (cosSetErr:*)
						{
						};
						costumeOk2 = ExpansionCssPaPaint.paintPort(menu2, 1, id, "costume");
						costumeSurface = costumeOk2 ? "folder" : "paint-fail";
						if (!ExpansionPickReadyRules.costumePaOk(true, costumeSurface))
						{
							costumeOk2 = false;
						};
						if (!ExpansionPickReadyRules.costumeApplyOk(
							true, costumeSurface, ExpansionCssPaPaint.lastCostumeId,
							ExpansionCssPaPaint.lastCostumeApplied))
						{
							costumeOk2 = false;
						};
					};
				}
				catch (paint2:*)
				{
					surface = "paint-err";
				};
				if (!paOk2 && ExpansionFolderUi.getBdPublic(id, "charselect"))
				{
					/* BD exists but port paint failed — still not a Mario pass. */
					surface = "cache-only";
				};
				try
				{
					meta = ExpansionCssPaPaint.resolveHudMeta(id);
					if (meta)
					{
						hudName = meta.name ? String(meta.name) : "";
						hudSeries = meta.series ? String(meta.series) : "";
					};
				}
				catch (metaErr:*)
				{
				};
				if (!hudOk2)
				{
					hudOk2 = ExpansionPickReadyRules.hudNameOk(hudName)
						&& ExpansionPickReadyRules.hudSeriesOk(hudSeries);
				};
				sound2 = ExpansionAudioResources.tryGetExpansionAnnouncerSound("taunt_" + id);
				if (!sound2)
				{
					sound2 = ExpansionAudioResources.tryGetExpansionAnnouncerSound("narrator_" + id);
				};
				annOk2 = Boolean(sound2) || Boolean(ready && ready.announcerReady);
				/* Fail on Mario/default: folder PA + HUD name/series + costume folder. */
				lines2 = [
					"pick_probe id=" + id
						+ " pa=" + (paOk2 ? 1 : 0)
						+ " announcer=" + (annOk2 ? 1 : 0)
						+ " hud=" + (hudOk2 ? 1 : 0)
						+ " name=" + hudName
						+ " series=" + hudSeries
						+ " costume=" + (costumeOk2 ? 1 : 0)
						+ " surface=" + surface
						+ " via=probe-ready",
					(paOk2 && annOk2 && hudOk2 && costumeOk2 && surface == "folder") ? "OK" : "FAIL"
				];
				writeProbeResult(lines2);
				logLine("probe id=" + id + " pa=" + (paOk2 ? 1 : 0)
					+ " announcer=" + (annOk2 ? 1 : 0)
					+ " hud=" + (hudOk2 ? 1 : 0)
					+ " costume=" + (costumeOk2 ? 1 : 0)
					+ " surface=" + surface + " via=ready");
			});
		}

		private static function paintProbePort(rosterId:String):void
		{
			var menu:*;
			var settings:*;
			menu = null;
			try
			{
				menu = MenuController.CurrentCharacterSelectMenu;
			}
			catch (curErr:*)
			{
			};
			if (!menu || !menu.GameObj || !menu.GameObj.PlayerSettings || menu.GameObj.PlayerSettings.length < 1)
			{
				logLine("probe no menu for paint");
				return;
			};
			settings = menu.GameObj.PlayerSettings[0];
			if (!settings)
			{
				return;
			};
			settings.character = rosterId;
			try
			{
				settings.expansion = -1;
			}
			catch (exErr:*)
			{
			};
			try
			{
				menu.changePic(1, rosterId, -1);
			}
			catch (cpErr:*)
			{
			};
			ExpansionCssPaPaint.paintHud(menu, 1, rosterId, "probe");
			ExpansionCssPaPaint.paintPort(menu, 1, rosterId, "probe");
			logLine("probe changePic id=" + rosterId);
		}

		private static function writeProbeResult(lines:Array):void
		{
			var out:File;
			var stream:FileStream;
			try
			{
				out = File.applicationDirectory.resolvePath("expansions/state/pick-probe.result.txt");
				out = new File(out.nativePath);
				stream = new FileStream();
				stream.open(out, FileMode.WRITE);
				stream.writeUTFBytes(lines.join("\n") + "\n");
				stream.close();
			}
			catch (wErr:*)
			{
				logLine("probe write err " + wErr);
			};
		}

		/**
		 * @return Object with paReady, announcerReady, via, skipped (stock/no-folder)
		 */
		public static function ensureOnPick(rosterId:String, via:String = "pick"):Object
		{
			var folderPath:String;
			var folder:File;
			var folderKey:String;
			var paReady:Boolean;
			var announcerReady:Boolean;
			var sound:Sound;
			var out:Object;
			var t0:int;
			var hasFolder:Boolean;
			if (ExpansionPickReadyRules.isStockOrJunkId(rosterId))
			{
				return { paReady:false, announcerReady:false, via:via, skipped:true };
			};
			t0 = getTimer();
			folderPath = "";
			try
			{
				folderPath = RealExpansionsMod.packFolderPath(rosterId);
			}
			catch (packErr:*)
			{
			};
			if (!folderPath)
			{
				try
				{
					folderPath = ExpansionRosterIndex.folderNativePath(rosterId);
				}
				catch (idxErr:*)
				{
				};
			};
			folder = null;
			if (folderPath)
			{
				try
				{
					folder = new File(folderPath);
					if (!folder.exists)
					{
						folder = null;
					};
				}
				catch (fileErr:*)
				{
					folder = null;
				};
			};
			hasFolder = Boolean(folder);
			if (!ExpansionPickReadyRules.shouldArmPick(rosterId, hasFolder))
			{
				return { paReady:false, announcerReady:false, via:via, skipped:true };
			};
			folderKey = sanitizeFolderKey(folder.name);

			/* Announcer: pack mp3 under folder key, else narrator_expansion; always alias to roster id. */
			try
			{
				ExpansionAudioResources.tryLoadExpansionAnnouncerFromFolder(folderKey, folder);
				ExpansionAudioResources.ensurePackAnnouncer(rosterId);
				if (folderKey != rosterId)
				{
					ExpansionAudioResources.aliasAnnouncer(folderKey, rosterId, folder);
					ExpansionAudioResources.aliasAnnouncer(rosterId, folderKey, folder);
				};
			}
			catch (annErr:*)
			{
			};
			sound = ExpansionAudioResources.tryGetExpansionAnnouncerSound("taunt_" + rosterId);
			if (!sound)
			{
				sound = ExpansionAudioResources.tryGetExpansionAnnouncerSound("narrator_" + rosterId);
			};
			if (!sound)
			{
				sound = ExpansionAudioResources.ensureFallbackAnnouncer();
			};
			announcerReady = Boolean(sound);

			/* Cheap stats so changePic getStats(rosterId) works (light index skipped writeStats). */
			try
			{
				ensurePickStats(rosterId, folder);
			}
			catch (stErr:*)
			{
			};

			/* PA: kick charselect once; COMPLETE / waiter → one refresh (never per mario resolve). */
			paReady = false;
			try
			{
				if (ExpansionFolderUi.getBdPublic(rosterId, "charselect"))
				{
					paReady = true;
				}
				else
				{
					ExpansionFolderUi.ensureBd(rosterId, "charselect");
					ExpansionFolderUi.ensureBd(rosterId, "stock");
					paReady = Boolean(ExpansionFolderUi.getBdPublic(rosterId, "charselect"));
				};
				if (ExpansionPickReadyRules.shouldArmPaWaiter(Boolean(s_paArmed[rosterId]), paReady))
				{
					s_paArmed[rosterId] = true;
					if (!paReady)
					{
						ExpansionFolderUi.whenSlotReady(rosterId, "charselect", function ():void
						{
							try
							{
								ExpansionPortraitResources.refreshCssPortraitIfSelected(rosterId);
							}
							catch (refErr:*)
							{
							};
						});
					}
					else
					{
						ExpansionPortraitResources.refreshCssPortraitIfSelected(rosterId);
					};
				};
			}
			catch (paErr:*)
			{
			};

			out = {
				paReady:paReady,
				announcerReady:announcerReady,
				via:via,
				skipped:false,
				ms:(getTimer() - t0)
			};
			if (!s_done[rosterId] || !paReady || !announcerReady)
			{
				s_done[rosterId] = true;
				if (!paReady || !announcerReady || out.ms > 15)
				{
					logLine("id=" + rosterId + " pa=" + (paReady ? 1 : 0)
						+ " announcer=" + (announcerReady ? 1 : 0)
						+ " key=" + folderKey + " ms=" + out.ms + " via=" + via);
				};
			};
			return out;
		}

		private static function ensurePickStats(rosterId:String, folder:File):void
		{
			var name:String;
			var entry:Object;
			var series:String;
			var fromIndex:Boolean;
			var fromInfo:Boolean;
			var existing:*;
			var needWrite:Boolean;
			var info:Object;
			var png:File;
			var svg:File;
			if (!rosterId)
			{
				return;
			};
			existing = null;
			try
			{
				existing = Stats.getStats(rosterId, -1);
			}
			catch (hasErr:*)
			{
				existing = null;
			};
			name = rosterId;
			series = null;
			fromIndex = false;
			fromInfo = false;
			entry = null;
			info = null;
			/* info.json first — displayName + seriesIcon for HUD (Black Len → streetfighter_symbol). */
			if (folder)
			{
				try
				{
					info = ExpansionCssSidecars.readExpansionCssCache("expansions/" + folder.name + "/x.ssf");
				}
				catch (cacheErr:*)
				{
					info = null;
				};
				if (!info)
				{
					info = readPackInfoJson(folder);
				};
				if (info)
				{
					if (info.name)
					{
						name = String(info.name);
						fromInfo = true;
					}
					else if (info.displayName)
					{
						name = String(info.displayName);
						fromInfo = true;
					};
					if (info.seriesIcon)
					{
						series = String(info.seriesIcon);
						fromInfo = true;
					};
				};
				try
				{
					png = folder.resolvePath("assets/series_icon.png");
					if (!png.exists)
					{
						png = folder.resolvePath("series_icon.png");
					};
					if (png.exists)
					{
						ExpansionCssSidecars.loadRosterSeriesIconPng(rosterId, png);
					}
					else
					{
						svg = folder.resolvePath("assets/series_icon.svg");
						if (!svg.exists)
						{
							svg = folder.resolvePath("series_icon.svg");
						};
						if (svg.exists)
						{
							ExpansionCssSidecars.loadRosterSeriesIconSvg(rosterId, svg);
						};
					};
				}
				catch (iconLoadErr:*)
				{
				};
			};
			try
			{
				entry = ExpansionRosterIndex.getEntry(rosterId);
				if (entry)
				{
					if (!fromInfo && entry.DisplayName)
					{
						name = String(entry.DisplayName);
						fromIndex = true;
					}
					else if (!fromInfo && entry.displayName)
					{
						name = String(entry.displayName);
						fromIndex = true;
					};
					if (!series && entry.seriesIcon)
					{
						series = String(entry.seriesIcon);
					}
					else if (!series && entry.SeriesIcon)
					{
						series = String(entry.SeriesIcon);
					};
				};
			}
			catch (idxErr:*)
			{
			};
			if (folder && !fromInfo && !fromIndex)
			{
				name = folder.name;
			};
			needWrite = !existing;
			if (existing)
			{
				try
				{
					if (!existing.DisplayName || !ExpansionPickReadyRules.hudNameOk(String(existing.DisplayName)))
					{
						needWrite = true;
					};
					if (!existing.SeriesIcon || !ExpansionPickReadyRules.hudSeriesOk(String(existing.SeriesIcon)))
					{
						needWrite = true;
					};
					if (series && String(existing.SeriesIcon || "") != series)
					{
						needWrite = true;
					};
					if (name && String(existing.DisplayName || "") != name)
					{
						needWrite = true;
					};
				}
				catch (cmpErr:*)
				{
					needWrite = true;
				};
			};
			if (!needWrite)
			{
				return;
			};
			Stats.writeStats({"cData": {
				"statsName":rosterId,
				"displayName":name,
				"seriesIcon":series
			}});
			logLine("stats id=" + rosterId + " name=" + name
				+ " series=" + (series ? series : "null")
				+ " via=" + (fromInfo ? "info" : (fromIndex ? "index" : "folder")));
		}

		private static function readPackInfoJson(folder:File):Object
		{
			var meta:File;
			var stream:FileStream;
			var text:String;
			var parsed:Object;
			if (!folder)
			{
				return null;
			};
			try
			{
				meta = folder.resolvePath("info.json");
				if (!meta.exists)
				{
					meta = folder.resolvePath("css_meta.json");
				};
				if (!meta.exists)
				{
					return null;
				};
				stream = new FileStream();
				stream.open(meta, FileMode.READ);
				text = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				parsed = JSON.parse(text) as Object;
				return parsed;
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function sanitizeFolderKey(name:String):String
		{
			if (!name)
			{
				return "";
			};
			return name.replace(/[^a-zA-Z0-9_]/g, "_");
		}

		private static function logLine(msg:String):void
		{
			try
			{
				EngineRefs.gameLog("[pick_ready] " + msg);
			}
			catch (e:*)
			{
				try
				{
					GameLog.write("[pick_ready] " + msg);
				}
				catch (g:*)
				{
				};
			};
		}
	}
}
