package
{
	import flash.display.Bitmap;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.ByteArray;
	import flash.utils.getQualifiedClassName;
	import com.mcleodgaming.ssf2.engine.Stats;
	import com.mcleodgaming.ssf2.modhost.ModHost;
	import com.mcleodgaming.ssf2.modhost.ModHooks;
	import com.mcleodgaming.ssf2.util.ExpansionCharacterPacks;
	import com.mcleodgaming.ssf2.util.ExpansionCreatorCredits;
	import com.mcleodgaming.ssf2.util.ExpansionAudioResources;
	import com.mcleodgaming.ssf2.util.ExpansionCostumeResources;
	import com.mcleodgaming.ssf2.util.ExpansionFolderUi;
	import com.mcleodgaming.ssf2.util.ExpansionMappingsOverlay;
	import com.mcleodgaming.ssf2.util.ExpansionCssPaPaint;
	import com.mcleodgaming.ssf2.util.ExpansionPickReady;
	import com.mcleodgaming.ssf2.util.ExpansionPickReadyRules;
	import com.mcleodgaming.ssf2.util.ExpansionPortraitLayout;
	import com.mcleodgaming.ssf2.util.ExpansionPortraitResources;
	import com.mcleodgaming.ssf2.util.ExpansionRosterIndex;
	import com.mcleodgaming.ssf2.util.ExpansionSelectFromHead;
	import com.mcleodgaming.ssf2.util.ExpansionSidecarPump;
	import com.mcleodgaming.ssf2.util.ExpansionSoftExtract;
	import com.mcleodgaming.ssf2.util.ExpansionStagePreviewCapture;
	import com.mcleodgaming.ssf2.util.ExpansionTrophyStand;
	import com.mcleodgaming.ssf2.util.ExpansionWinStamp;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Real Expansions — register packs from expansions/character/<id>/<id>.swf.
	 * assets.swf is the icon pack and is optional.
	 * Roster membership is owned by the CSS editor save. This mod does not append slots.
	 * Engine doors: loadRealExpansionUi, getLibraryMC, instantiateFromResource,
	 * addExtraResource, registerMappedCharacter, acceptCharacterGuid.
	 */
	public class RealExpansionsMod extends Sprite
	{
		private static const SUFFIXES:Array = [
			"allstar_congrats",
			"classic_trophy",
			"charselect",
			"allstar",
			"congrats",
			"classic",
			"select",
			"event",
			"cssp",
			"icon",
			"stock"
		];

		/** Trace UI linkage HIT/MISS for every pack clip lookup. */
		private static const UI_DEBUG:Boolean = false;

		private static var s_packIds:Object = {};
		private static var s_seriesIcon:Object = {};
		private static var s_uiIds:Array = [];
		private static var s_packFolders:Object = {};

		/** One vanilla-library skip line per roster id (live: tails must not take Silver). */
		private static var s_vanillaLibLogged:Object = {};
		private static var s_v09bCache:Object = {};

		private var m_host:*;

		public function RealExpansionsMod()
		{
			super();
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			try
			{
				ExpansionRosterIndex.resetSession();
				ExpansionPickReady.resetSession();
				ExpansionFolderUi.tryLoadSelectAtlas();
				ExpansionAudioResources.reloadAudioPacks();
			}
			catch (idxResetErr:*)
			{
			};
			if (host)
			{
				try
				{
					host.addEventListener("audio_packs.reload", onAudioPacksReload);
				}
				catch (apHookErr:*)
				{
				};
				ExpansionCreatorCredits.attach(host);
				try
				{
					host.patch("acceptCharacterGuid", onAcceptCharacterGuid);
					host.patch("getLibraryMC", function (mcName:String):MovieClip
					{
						return (resolveLibraryMC(mcName));
					});
					host.patch("loadRealExpansionUi", function (onDone:Function):void
					{
						loadRealExpansionUi(onDone);
					});
					host.patch("expansions.trophyStandPose", ExpansionTrophyStand.pose);
					/* Costume-grid cold open: note pack folder + kick charselect/stock decode. */
					host.patch("expansion.ensureCostumeGridArt", function (id:String):void
					{
						var rid:String = String(id || "");
						if (!rid || ExpansionPickReadyRules.isStockOrJunkId(rid))
						{
							return;
						};
						try
						{
							ExpansionCostumeResources.ensureLoadedForPack(rid);
						}
						catch (costumeErr:*)
						{
						};
						try
						{
							ExpansionPickReady.ensureOnPick(rid, "costume-grid");
						}
						catch (pickErr:*)
						{
						};
						try
						{
							ExpansionFolderUi.ensureBd(rid, "charselect");
							ExpansionFolderUi.ensureBd(rid, "stock");
							ExpansionFolderUi.tryFolderAssetMC(rid, "charselect");
							ExpansionFolderUi.tryFolderAssetMC(rid, "stock");
						}
						catch (folderErr:*)
						{
						};
					});
					host.patch("expansion.isV09b", isV09bId);
					host.patch("expansion.betaRosterIds", getBetaRosterIds);
					host.patch("expansion.packFolderPath", getPackFolderNativePath);
					host.patch("expansion.reloadPackCostumes", reloadPackCostumes);
					host.patch("expansion.whenRosterReady", whenRosterReady);
					host.patch("expansion.getSeriesIconMC", getSeriesIconMC);
					host.patch("expansion.whenCharselectReady", function (id:String, onReady:Function):void
					{
						var rid:String = String(id || "");
						if (!rid || onReady == null)
						{
							return;
						};
						try
						{
							ExpansionFolderUi.whenSlotReady(rid, "charselect", onReady);
						}
						catch (readyErr:*)
						{
						};
					});
					host.addHook("RESOURCE_LOADED", onClassicResourceLoaded);
					host.addHook("MENU_SHOW", onCssMenuShowWarm);
					host.addHook("CSS_LOAD_BAKE", onCssLoadBakeWarm);
					host.addHook("CHIP_SELECT", onChipSelectPickReady);
					host.addHook("CSS_SELECT_CHARACTER", onCssSelectCharacterPa);
					host.addHook("CSS_CHANGE_COSTUME_INDEX", onCssChangeCostumePa);
					host.patch("css.loadFinish", function (onProgress:Function, onDone:Function):Boolean
					{
						return onCssLoadFinish(onProgress, onDone);
					});
				}
				catch (patchErr:*)
				{
					trace("[real_expansions] patch failed: " + patchErr);
				};
				// classic_mode often loads in the boot queue before this mod hooks RESOURCE_LOADED.
				ensureClassicDataMerged(host);
			};
			try
			{
				// Soft extract only — Play never bakes CSS from fighter/donor art.
				if (ExpansionSoftExtract.active)
				{
					ExpansionSelectFromHead.preloadDonor();
				};
			}
			catch (donorErr:*)
			{
			};
			try
			{
				ExpansionMappingsOverlay.apply(host);
			}
			catch (mapOvErr:*)
			{
				trace("[real_expansions] mappings overlay failed: " + mapOvErr);
			};
			try
			{
				ExpansionSoftExtract.load();
			}
			catch (softErr:*)
			{
			};
			// Soft extract still needs folder register during the quiet bake boot.
			// Play: defer autoRegister + disk sync until first MENU_SHOW (Disclaimer).
			if (ExpansionSoftExtract.active)
			{
				autoRegisterPacks();
				try
				{
					ExpansionMappingsOverlay.syncFromDiskScan(host);
				}
				catch (mapSyncErr:*)
				{
					trace("[real_expansions] mappings sync failed: " + mapSyncErr);
				};
			}
			else
			{
				try
				{
					EngineRefs.gameLog("[real_expansions] boot defer register via=play-stamp-only");
				}
				catch (logDef:*)
				{
					trace("[real_expansions] boot defer register via=play-stamp-only");
				};
			};
			try
			{
				// Soft extract captures stages after CSS hydrate so the quiet boot can exit cleanly.
				// Win stamp + trophy bake run from hydrate onDone (need charselect / loaded SWF).
				if (!ExpansionSoftExtract.active)
				{
					ExpansionStagePreviewCapture.start(host);
				};
			}
			catch (prevErr:*)
			{
				trace("[real_expansions] stage preview capture failed: " + prevErr);
			};
			trace("[real_expansions] boot — drag-and-drop roster slots packs=" + s_uiIds.length);
		}

		private function onAudioPacksReload(e:* = null):void
		{
			ExpansionAudioResources.reloadAudioPacks();
		}

		public function onBootEnd():void
		{
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("RESOURCE_LOADED", onClassicResourceLoaded);
					m_host["removeHook"]("MENU_SHOW", onCssMenuShowWarm);
					m_host["removeHook"]("CSS_LOAD_BAKE", onCssLoadBakeWarm);
					m_host["removeEventListener"]("audio_packs.reload", onAudioPacksReload);
				}
				catch (unhookErr:*)
				{
				};
			};
			m_host = null;
			// Keep s_packFolders / s_packIds — hydrate and select_from_head need them after boot.
			s_seriesIcon = {};
			s_uiIds = [];
			s_dumpedUi = {};
			trace("[real_expansions] onBootEnd");
		}

		/**
		 * Hold preloader ~99 until select.png warm + CSS_LOAD_BAKE.
		 * Soft extract skips roster warm — job stamps / stage shots only.
		 * Returns true so Main.initGame re-enters after onDone.
		 */
		private function onCssLoadFinish(onProgress:Function, onDone:Function):Boolean
		{
			try
			{
				if (ExpansionSoftExtract.active)
				{
					try
					{
						ExpansionPortraitResources.setDeferCssSelectFill(false);
					}
					catch (deferSoftErr:*)
					{
					};
					try
					{
						EngineRefs.gameLog("[soft_extract] css.loadFinish via=fast");
					}
					catch (logErr:*)
					{
						trace("[soft_extract] css.loadFinish via=fast");
					};
					if (onProgress != null)
					{
						try { onProgress(1); } catch (pErr:*) {}
					};
					if (onDone != null)
					{
						onDone();
					};
					return true;
				};
				/* Play: stamp-only — bake fit/menus without awaiting CharMCHash / PNG warm. */
				try
				{
					ExpansionPortraitResources.setDeferCssSelectFill(false);
				}
				catch (deferPlayErr:*)
				{
				};
				/* Do not css.prepareLoadRoster here — applySaved of ~160 saved ids Not Responds
				 * before Disclaimer. CSS MENU_SHOW / load-bake-deferred apply restores the page. */
				try
				{
					EngineRefs.gameLog("[real_expansions] css.loadFinish via=stamp-only");
				}
				catch (logStampErr:*)
				{
					trace("[real_expansions] css.loadFinish via=stamp-only");
				};
				if (onProgress != null)
				{
					try { onProgress(1); } catch (pPlayErr:*) {}
				};
				/* Play: skip CSS_LOAD_BAKE entirely — vsMenu/trainingMenu getters construct CSS. */
				/* Do not css.awaitLoadBake — that held Disclaimer while hash stayed short of 163. */
				if (onDone != null)
				{
					onDone();
				};
			}
			catch (finishErr:*)
			{
				try
				{
					ExpansionPortraitResources.setDeferCssSelectFill(false);
				}
				catch (deferErr:*)
				{
				};
				if (onDone != null)
				{
					onDone();
				};
			};
			return true;
		}

		/** Load bar sibling: Play stamp-only — warm on CSS MENU_SHOW, not here. */
		private function onCssLoadBakeWarm(ctx:Object):void
		{
		}

		/** CSS open: warm select PNGs. Classic entry: start info.json merge pump. */
		private function onCssMenuShowWarm(ctx:Object):void
		{
			var menu:*;
			var q:String;
			try
			{
				menu = ctx ? ctx["menu"] : null;
				if (!menu)
				{
					return;
				};
				q = "";
				try
				{
					q = getQualifiedClassName(menu);
				}
				catch (nameErr:*)
				{
				};
				/* Disclaimer/Title/home: release sidecar pump; start roster-index apply early
				 * so CSS open does not race an empty map. */
				if (q.indexOf("Disclaimer") >= 0 || q.indexOf("Intro") >= 0 || q.indexOf("TitleMenu") >= 0
					|| q.indexOf("MainMenu") >= 0 || q.indexOf("GroupMenu") >= 0)
				{
					ExpansionSidecarPump.releaseAfterMenu();
					if (!ExpansionSoftExtract.active && ExpansionRosterIndex.enabled()
						&& !ExpansionRosterIndex.applied() && countFolderPacks() < 1)
					{
						try
						{
							var RMEarly:Class = (EngineRefs.ssf2("util.ResourceManager") as Class);
							var mapsEarly:Object = RMEarly["getResourceByID"]("mappings").getProp("metadata");
							ExpansionRosterIndex.applyRegister(m_host, mapsEarly);
						}
						catch (earlyIdxErr:*)
						{
						};
					};
					return;
				};
				/* CSS / Classic / mode menus: prefer roster-index (no folder walk). */
				if (!ExpansionSoftExtract.active && countFolderPacks() < 1)
				{
					if (ExpansionRosterIndex.enabled())
					{
						try
						{
							var RMIdx:Class = (EngineRefs.ssf2("util.ResourceManager") as Class);
							var mapsIdx:Object = RMIdx["getResourceByID"]("mappings").getProp("metadata");
							ExpansionRosterIndex.applyRegister(m_host, mapsIdx);
						}
						catch (idxRegErr:*)
						{
							EngineRefs.gameLog("[roster_index] apply err " + idxRegErr);
						};
					}
					else
					{
						autoRegisterPacks();
						try
						{
							ExpansionMappingsOverlay.syncFromDiskScan(m_host);
						}
						catch (syncShowErr:*)
						{
						};
					};
				};
				ExpansionSidecarPump.releaseAfterMenu();
				if (q.indexOf("ClassicMode") >= 0 || q.indexOf("Allstar") >= 0 || q.indexOf("AllStar") >= 0)
				{
					try
					{
						ExpansionCharacterPacks.startClassicMergePump();
					}
					catch (classicPumpErr:*)
					{
					};
				};
				if (q.indexOf("CustomAPIMenu") >= 0)
				{
					watchClassicCongrats(menu);
				};
				if (q.indexOf("CharacterSelect") < 0 && q.indexOf("VSMenu") < 0 && q.indexOf("TrainingMenu") < 0
					&& q.indexOf("ClassicMode") < 0 && q.indexOf("Allstar") < 0 && q.indexOf("AllStar") < 0
					&& q.indexOf("EventMatch") < 0 && q.indexOf("OnlineCharacter") < 0)
				{
					return;
				};
				/* Page-first stamp warm under 8ms slices (sync FileStream blocked CSS). */
				ExpansionFolderUi.warmCssRosterBudgeted();
				/* PA refresh after charselect decode — note this menu (never trainingMenu getter). */
				try
				{
					ExpansionPortraitResources.noteLiveCssMenu(menu);
					if (menu.GameObj && menu.GameObj.PlayerSettings)
					{
						var ps:Array = menu.GameObj.PlayerSettings as Array;
						var pi:int = 0;
						while (ps && pi < ps.length)
						{
							var pset:* = ps[pi];
							var pchar:String = pset && pset.character ? String(pset.character) : "";
							if (pchar && pchar != "random" && !ExpansionPickReadyRules.isStockOrJunkId(pchar))
							{
								ExpansionPickReady.ensureOnPick(pchar, "menu-show");
								ExpansionFolderUi.tryFolderAssetMC(pchar, "charselect");
								ExpansionPortraitResources.refreshCssPortraitIfSelected(pchar);
							};
							pi++;
						};
					};
				}
				catch (noteMenuErr:*)
				{
				};
				/* Live pick verify: poll pick-probe.json while Versus CSS is open. */
				try
				{
					ExpansionPickReady.armProbeWatch();
				}
				catch (probeArmErr:*)
				{
				};
			}
			catch (warmShowErr:*)
			{
				EngineRefs.gameLog("[real_expansions] warmShowErr=" + warmShowErr);
			};
		}

		/** Watch ClassicModeMenuCongratulations so expansion packs show assets/classic.png in snapshotFrame. */
		private function watchClassicCongrats(menu:*):void
		{
			var cont:DisplayObjectContainer;
			var mc:MovieClip = null;
			var i:int;
			var child:DisplayObject;
			var cn:String;
			try
			{
				cont = menu && ("Container" in menu) ? menu["Container"] as DisplayObjectContainer : null;
				if (!cont)
				{
					return;
				};
				i = 0;
				while (i < cont.numChildren)
				{
					child = cont.getChildAt(i);
					cn = getQualifiedClassName(child);
					if (cn && (cn.indexOf("menu_classic_congratulations") >= 0 || cn.indexOf("menu_allstar_congratulations") >= 0))
					{
						mc = child as MovieClip;
						break;
					};
					i++;
				};
				if (!mc)
				{
					return;
				};
				var onFrame:Function = null;
				onFrame = function(ev:Event):void
				{
					var sf:MovieClip;
					var hasBmp:Boolean = false;
					var k:int;
					var cid:String = "";
					var modeInst:*;
					try
					{
						if (!mc.stage)
						{
							cont.removeEventListener(Event.ENTER_FRAME, onFrame);
							return;
						};
						sf = ("snapshotFrame" in mc) ? mc["snapshotFrame"] as MovieClip : null;
						if (!sf)
						{
							return;
						};
						cont.removeEventListener(Event.ENTER_FRAME, onFrame);
						k = 0;
						while (k < sf.numChildren)
						{
							if (sf.getChildAt(k) is Bitmap)
							{
								hasBmp = true;
								break;
							};
							k++;
						};
						if (hasBmp)
						{
							return;
						};
						if (("charName" in mc) && mc["charName"])
						{
							cid = String(mc["charName"]);
						}
						else if (("modeInstance" in mc) && mc["modeInstance"])
						{
							modeInst = mc["modeInstance"];
							try
							{
								cid = String(modeInst.getCurrentMatch().getGameSettings().playerSettings[0].character);
							}
							catch (modeErr:*)
							{
								cid = "";
							};
						};
						if (cid)
						{
							var isAllStar:Boolean = (getQualifiedClassName(mc).indexOf("menu_allstar_congratulations") >= 0);
							ExpansionFolderUi.loadClassicCongratsPng(cid, sf, isAllStar);
						};
					}
					catch (frameErr:*)
					{
						cont.removeEventListener(Event.ENTER_FRAME, onFrame);
					};
				};
				cont.addEventListener(Event.ENTER_FRAME, onFrame, false, 0, true);
			}
			catch (err:*)
			{
			};
		}

		/** classic_mode loads on Classic entry — merge info.json classicMode then. */
		private function onClassicResourceLoaded(ctx:Object):void
		{
			var id:String;
			try
			{
				id = ctx ? String(ctx.id || ctx.resourceId || "") : "";
				if (id == "classic_mode")
				{
					ExpansionCharacterPacks.applyClassicJsonPacks();
				}
				else if (id.indexOf("ui_tpl_") == 0)
				{
					ExpansionPortraitResources.refreshCssPortraitIfSelected(id.substr(7));
				};
			}
			catch (err:*)
			{
			};
		}

		/** Preload classic_mode so XP series rows exist before the first Classic ready-confirm. */
		internal static function ensureClassicDataMerged(host:*):void
		{
			try
			{
				if (host && host.ensureResourcesLoaded)
				{
					host.ensureResourcesLoaded(["classic_mode"], function ():void
					{
						try
						{
							ExpansionCharacterPacks.applyClassicJsonPacks();
						}
						catch (err:*)
						{
						};
					}, function ():void
					{
					});
				}
				else
				{
					ExpansionCharacterPacks.applyClassicJsonPacks();
				};
			}
			catch (err2:*)
			{
			};
		}

		private function autoRegisterPacks():void
		{
			var mappings:Object;
			var root:File;
			var listing:Array;
			var i:int;
			var folder:File;
			var id:String;
			var folderId:String;
			var fighter:File;
			var rel:String;
			var hasUi:Boolean;
			var RM:Class;
			var uiId:String;
			try
			{
				RM = (EngineRefs.ssf2("util.ResourceManager") as Class);
				mappings = RM["getResourceByID"]("mappings").getProp("metadata");
			}
			catch (mapErr:*)
			{
				trace("[real_expansions] mappings unavailable: " + mapErr);
				return;
			};
			if (((!(mappings)) || (!(mappings.character))))
			{
				return;
			};
			try
			{
				root = File.applicationDirectory.resolvePath("expansions/character");
				if (((!(root)) || (!(root.exists)) || (!(root.isDirectory))))
				{
					return;
				};
				listing = root.getDirectoryListing();
				i = 0;
				while (i < listing.length)
				{
					folder = (listing[i] as File);
					if (((folder) && (folder.isDirectory) && (folder.name.charAt(0) != "_")))
					{
						try
						{
							var MH:Class = (EngineRefs.ssf2("modhost.ModHost") as Class);
							if (((MH) && (MH["folderInfoEnabled"]) && (!(MH["folderInfoEnabled"](folder.nativePath)))))
							{
								i++;
								continue;
							};
						}
						catch (enErr:*)
						{
						};
						// Alts (info.json alts=parent) are Jump overlays — never CSS chips.
						try
						{
							var altInfo:Object = readPackInfo(folder);
							if (((altInfo) && (!(altInfo.alts == null)) && (String(altInfo.alts).length > 0) && String(altInfo.altKind || "").toLowerCase() != "echo"))
							{
								bootLog("skip alts-only folder=" + folder.name);
								i++;
								continue;
							};
						}
						catch (altErr:*)
						{
						};
							folderId = folder.name.replace(/[^a-zA-Z0-9_]/g, "_");
						id = folderId;
						if (id)
						{
							hasUi = folder.resolvePath("assets").exists
								|| folder.resolvePath("assets.swf").exists;
							fighter = resolveFighterFile(folder, id);
							id = resolvePackId(folder, id, fighter);
							fighter = resolveFighterFile(folder, id);
							// Classic metal-match / announcer token — Metal Sonic must not use id metal.
							if (id && String(id).toLowerCase() == "metal")
							{
								bootLog("skip reserved id=metal folder=" + folder.name);
								i++;
								continue;
							};
							/*
							 * Never let a pack claim a vanilla roster id (tails/mario/…).
							 * Live: folder Tails + info.json id=silver also aliased folderId=Tails
							 * and made vanilla tails_charselect resolve Silver art.
							 */
							if (id && ExpansionPickReadyRules.isVanillaRosterId(id))
							{
								bootLog("skip vanilla-colliding pack id=" + id + " folder=" + folder.name);
								i++;
								continue;
							};
							if ((!hasUi) && (!fighter))
							{
								i++;
								continue;
							};
							// Always remember the real folder path (spaces/& vs sanitized id).
							if (fighter || hasUi)
							{
								/* First pack wins duplicate info.json ids (Silver before Tails→silver). */
								if (!s_packFolders[id])
								{
									s_packFolders[id] = folder.nativePath;
								}
								else if (String(s_packFolders[id]) != folder.nativePath)
								{
									bootLog("skip duplicate pack id=" + id + " folder=" + folder.name
										+ " keep=" + s_packFolders[id]);
								};
								/* Never alias folder name onto a vanilla id (Tails → tails). */
								if (folderId && folderId != id
									&& !ExpansionPickReadyRules.isVanillaRosterId(folderId))
								{
									if (!s_packFolders[folderId])
									{
										s_packFolders[folderId] = folder.nativePath;
									};
								};
							};
							if (hasUi)
							{
								uiId = ("ui_tpl_" + id);
								// Folder PNGs are the UI source. Only register SWF when no assets/ folder.
								if (m_host && folder.resolvePath("assets.swf").exists
									&& (!folder.resolvePath("assets").exists))
								{
									m_host.addExtraResource(uiId, (("expansions/character/" + folder.name) + "/assets.swf"));
									if (s_uiIds.indexOf(uiId) < 0)
									{
										s_uiIds.push(uiId);
									};
								};
								s_packIds[id] = uiId;
							};
							noteSeriesIconFromFolder(folder, id);
							if (fighter)
							{
								rel = (("expansions/character/" + folder.name) + "/" + fighter.name);
								ensureCharacterEntry(mappings, id, rel);
								var isEchoPack:Boolean = Boolean(altInfo && altInfo.altKind && String(altInfo.altKind).toLowerCase() == "echo");
								// Folder casing alias so CSS saves that used Shadow still resolve while SWF id is shadow.
								// Never alias onto vanilla tails/mario/… (stock mappings stay stock), and never alias echoes
								// (echoes are stacked under their parent via CharacterAlts, never separate CSS slots).
								if (!isEchoPack && folderId && folderId != id
									&& !ExpansionPickReadyRules.isVanillaRosterId(folderId))
								{
									ensureCharacterEntry(mappings, folderId, rel);
								};
								if (((mappings.character[id]) && (mappings.character[id].seriesIcon)))
								{
									s_seriesIcon[id] = String(mappings.character[id].seriesIcon);
								};
								trace("[real_expansions] auto-register " + id + " -> " + rel);
							};
						};
					};
					i++;
				};
			}
			catch (scanErr:*)
			{
				trace("[real_expansions] scan failed: " + scanErr);
			};
		}

		private static function bootLog(msg:String):void
		{
			var line:String;
			var MH:Class;
			line = ("[boot] " + msg);
			try
			{
				MH = (EngineRefs.ssf2("modhost.ModHost") as Class);
				if (((MH) && (MH["appendGameLog"])))
				{
					MH["appendGameLog"](line);
					return;
				};
			}
			catch (hostErr:*)
			{
			};
			trace(line);
		}

		/** Also the loadRealExpansionUi patch; ExpansionResources calls it directly. */
		public static function loadRealExpansionUi(onDone:Function):void
		{
			var host:Class;
			// Do not preload every pack's PNGs here — with ~1000 folders that stalls CSS.
			// ExpansionFolderUi loads select/stock on demand via tryFolderAssetMC / ensureBd.
			bootLog("real_expansions ui swf=" + s_uiIds.length + " folders=" + countFolderPacks() + " preload=0");
			if (s_uiIds.length == 0)
			{
				bootLog("real_expansions ui loaded (folder only)");
				// Play: no roster warm here — CSS MENU_SHOW warms stamps. Soft extract may warm.
				if (ExpansionSoftExtract.active)
				{
					try
					{
						ExpansionFolderUi.warmCssRoster();
					}
					catch (warm0Err:*)
					{
					};
				};
				if (onDone != null)
				{
					onDone();
				};
				return;
			};
			try
			{
				host = (EngineRefs.ssf2("modhost.ModHost") as Class);
				host["ensureResourcesLoaded"](s_uiIds, function ():void
				{
					bootLog("real_expansions ui loaded");
					if (ExpansionSoftExtract.active)
					{
						try
						{
							ExpansionFolderUi.warmCssRoster();
						}
						catch (warmErr:*)
						{
						};
					};
					if (onDone != null)
					{
						onDone();
					};
				}, function ():void
				{
					bootLog("real_expansions ui failed");
					if (onDone != null)
					{
						onDone();
					};
				});
			}
			catch (loadErr:*)
			{
				trace("[real_expansions] loadRealExpansionUi: " + loadErr);
				if (onDone != null)
				{
					onDone();
				};
			};
		}

		private static function countFolderPacks():int
		{
			var n:int = 0;
			var id:String;
			for (id in s_packFolders)
			{
				n++;
			};
			return n;
		}

		private static function packUiId(id:String):String
		{
			var uiId:*;
			if (!id)
			{
				return (null);
			};
			uiId = s_packIds[id];
			if (((uiId == null) || (uiId == undefined) || (uiId === "")))
			{
				return (null);
			};
			return (String(uiId));
		}

		/** Native path for pack folder (handles `Mordecai & Rigby` vs id `Mordecai___Rigby`). */
		public static function packFolderPath(packId:String):String
		{
			var path:*;
			if (!packId)
			{
				return (null);
			};
			path = s_packFolders[packId];
			if (((path == null) || (path == undefined) || (path === "")))
			{
				return (null);
			};
			return (String(path));
		}

		/** Index path: remember folder without scanning disk. */
		public static function notePackFolder(id:String, nativePath:String):void
		{
			if (!id || !nativePath)
			{
				return;
			};
			/* Never park vanilla tails/mario/… under a pack folder. */
			if (ExpansionPickReadyRules.isVanillaRosterId(id))
			{
				return;
			};
			/* First wins — duplicate roster-index Id=silver (Silver + Tails folders) must not steal. */
			var keptPath:String = ExpansionPickReadyRules.firstPackPath(
				s_packFolders[id] ? String(s_packFolders[id]) : "", nativePath);
			if (s_packFolders[id] && keptPath != nativePath)
			{
				return;
			};
			s_packFolders[id] = keptPath;
		}

		/**
		 * Index path: register mappings entry without FileStream info.json.
		 * Fighter path may be empty (CSS paint uses stamps only).
		 * Does NOT call ModHost.registerMappedCharacter (that sync-reads fighter css cache).
		 */
		public static function registerFromIndex(host:*, mappings:Object, id:String, displayName:String, fighterRel:String):void
		{
			var entry:Object;
			var name:String;
			var rel:String;
			if (!mappings || !mappings.character || !id)
			{
				return;
			};
			name = displayName && displayName.length > 0 ? displayName : id;
			rel = fighterRel && fighterRel.length > 0 ? fighterRel : "";
			if (mappings.character[id])
			{
				entry = mappings.character[id];
				if (entry)
				{
					if (!entry["name"] || String(entry["name"]) == id)
					{
						entry["name"] = name;
					};
					if (rel)
					{
						entry["file"] = rel;
						entry["file_pub"] = rel;
					};
					entry["expansion"] = true;
				};
			}
			else
			{
				entry = {
					"file":rel,
					"file_pub":rel,
					"expansion":true,
					"name":name
				};
				mappings.character[id] = entry;
			};
			if (entry)
			{
				entry["skipCssCache"] = true;
				registerMappedLight(id, entry);
			};
		}

		/**
		 * Same as ModHost.registerMappedCharacter but never opens the fighter SWF
		 * for css-cache — displayName comes from the roster index.
		 */
		private static function registerMappedLight(id:String, entry:Object):void
		{
			var RM:Class;
			var ResCls:Class;
			var res:*;
			var file:String;
			var filePub:String;
			var type:*;
			if (!id || !entry)
			{
				return;
			};
			file = String(entry["file"] || "");
			if (!file)
			{
				return;
			};
			try
			{
				RM = EngineRefs.ssf2("util.ResourceManager") as Class;
				ResCls = EngineRefs.ssf2("util.Resource") as Class;
				if (!RM || !ResCls)
				{
					return;
				};
				if (RM["getResourceByID"](id))
				{
					return;
				};
				filePub = String(entry["file_pub"] || file);
				/* Stats/displayName on pick — skip writeStats during index pump (was ×N UI cost). */
				type = ResCls["CHARACTER_EXPANSION"];
				res = new ResCls(id, file, filePub, "", type);
				res["SoftFail"] = true;
				RM["addResource"](res);
				if (RM["manifestJSONData"])
				{
					if (!RM["manifestJSONData"]["character"])
					{
						RM["manifestJSONData"]["character"] = {};
					};
					RM["manifestJSONData"]["character"][id] = entry;
				};
				/* Cheap: shared narrator_expansion under roster id so first taunt_<id> is not silent.
				 * Pack announcer.mp3 + charselect PA arm on CHIP_SELECT / _charselect resolve. */
				try
				{
					ExpansionAudioResources.ensurePackAnnouncer(id);
				}
				catch (annRegErr:*)
				{
				};
			}
			catch (lightErr:*)
			{
				EngineRefs.gameLog("[roster_index] map fail id=" + id + " err=" + lightErr);
			};
		}

		private function onChipSelectPickReady(ctx:Object):void
		{
			var chip:*;
			var id:String;
			try
			{
				chip = ctx ? ctx["chip"] : null;
				id = "";
				if (chip)
				{
					try
					{
						id = String(chip["m_lastHit"] || chip["lastHit"] || "");
					}
					catch (hitErr:*)
					{
						id = "";
					};
				};
				if (!id && ctx && ctx["character"])
				{
					id = String(ctx["character"]);
				};
				if (id)
				{
					ExpansionPickReady.ensureOnPick(id, "chip-select");
				};
			}
			catch (pickErr:*)
			{
			};
		}

		/** After setPlayer/changePic — replace Mario fallback with folder charselect when ready. */
		private function onCssSelectCharacterPa(ctx:Object):void
		{
			var id:String;
			var port:int;
			var menu:*;
			try
			{
				if (!ctx)
				{
					return;
				};
				id = String(ctx["character"] || "");
				port = int(ctx["port"] || 0);
				menu = ctx["menu"];
				if (!id || port < 1)
				{
					return;
				};
				if (ExpansionPickReadyRules.isStockOrJunkId(id) || !packFolderPath(id))
				{
					return;
				};
				ExpansionPickReady.ensureOnPick(id, "css-select");
				ExpansionPortraitResources.noteLiveCssMenu(menu);
				ExpansionCssPaPaint.paintHud(menu, port, id, "css-select");
				if (ExpansionCssPaPaint.paintPort(menu, port, id, "css-select"))
				{
					return;
				};
				ExpansionFolderUi.whenSlotReady(id, "charselect", function ():void
				{
					try
					{
						ExpansionCssPaPaint.paintHud(menu, port, id, "css-select-ready");
						ExpansionCssPaPaint.paintPort(menu, port, id, "css-select-ready");
					}
					catch (paintReadyErr:*)
					{
					};
				});
			}
			catch (selErr:*)
			{
			};
		}

		/**
		 * Costume cycle / palette pick calls changePic without CSS_SELECT_CHARACTER —
		 * re-park folder PA so mapped expansions never keep Mario after a costume step.
		 */
		private function onCssChangeCostumePa(ctx:Object):void
		{
			var id:String;
			var port:int;
			var menu:*;
			var settings:*;
			try
			{
				if (!ctx)
				{
					return;
				};
				port = int(ctx["port"] || 0);
				menu = ctx["menu"];
				if (!menu || port < 1)
				{
					return;
				};
				id = "";
				try
				{
					settings = menu.GameObj.PlayerSettings[port - 1];
					if (settings)
					{
						id = String(settings.character || "");
					};
				}
				catch (setErr:*)
				{
					id = "";
				};
				if (!id || ExpansionPickReadyRules.isStockOrJunkId(id) || !packFolderPath(id))
				{
					return;
				};
				ExpansionPortraitResources.noteLiveCssMenu(menu);
				if (!ExpansionCssPaPaint.paintPort(menu, port, id, "costume"))
				{
					ExpansionFolderUi.whenSlotReady(id, "charselect", function ():void
					{
						try
						{
							ExpansionCssPaPaint.paintPort(menu, port, id, "costume-ready");
						}
						catch (paintReadyErr:*)
						{
						};
					});
				};
				ExpansionCssPaPaint.paintHud(menu, port, id, "costume");
			}
			catch (costErr:*)
			{
			};
		}

		/** Sanitized pack ids discovered under expansions/character/. */
		public static function listPackIds():Array
		{
			var out:Array;
			var id:String;
			out = [];
			for (id in s_packFolders)
			{
				out.push(id);
			};
			return (out);
		}

		/** Also the getLibraryMC patch; ExpansionResources calls it directly. */
		public static function resolveLibraryMC(mcName:String):MovieClip
		{
			var i:int;
			var suffix:String;
			var id:String;
			var uiId:String;
			var tagged:String;
			var mc:MovieClip;
			if (!mcName)
			{
				return (null);
			};
			i = 0;
			while (i < SUFFIXES.length)
			{
				suffix = String(SUFFIXES[i]);
				tagged = ("_" + suffix);
				if (((mcName.length > tagged.length) && (mcName.substring((mcName.length - tagged.length)) == tagged)))
				{
					id = mcName.substring(0, (mcName.length - tagged.length));
					/* Vanilla tails_charselect etc. — never serve expansion/Silver folder art. */
					if (ExpansionPickReadyRules.isVanillaRosterId(id)
						|| ExpansionPickReadyRules.isStockOrJunkId(id))
					{
						if (id == "tails" && !s_vanillaLibLogged[id])
						{
							s_vanillaLibLogged[id] = true;
							bootLog("vanilla library skip id=" + id + " mc=" + mcName);
						};
						return (null);
					};
					uiId = packUiId(id);
					/* Expansion packs only — stock mario/null _charselect must not arm pick-ready (froze CSS). */
					if (suffix == "charselect" || suffix == "cssp" || suffix == "classic" || suffix == "allstar")
					{
						try
						{
							if (!ExpansionPickReadyRules.isStockOrJunkId(id) && packFolderPath(id))
							{
								ExpansionPickReady.ensureOnPick(id, "lib-" + suffix);
							};
						}
						catch (pickLibErr:*)
						{
						};
					};
					/* Roster-scale first: O(1) index — never sync-read info.json/select.png
					 * via ExpansionSelectFromHead.hasStamp (that Not Responds on CSS open). */
					if ((suffix == "select" || suffix == "event") && ExpansionRosterIndex.enabled())
					{
						if (ExpansionRosterIndex.hasStamp(id))
						{
							try
							{
								mc = ExpansionFolderUi.tryFolderAssetMC(id, suffix);
								if (mc)
								{
									return (mc);
								};
							}
							catch (idxPngErr:*)
							{
								EngineRefs.gameLog("[real_expansions] resolve err id=" + id + " err=" + idxPngErr);
							};
						};
						return (null);
					};
					// Stamped select.png already has PA + baked name — folder PNG only (no assets.swf).
					if ((suffix == "select" || suffix == "event") && ExpansionSelectFromHead.hasStamp(id))
					{
						try
						{
							mc = ExpansionFolderUi.tryFolderAssetMC(id, suffix);
							if (mc)
							{
								return (mc);
							};
						}
						catch (stampPngErr:*)
						{
						};
						return (null);
					};
					// select/event: assets.swf (DefineText + stock size) before folder PNG.
					if (uiId && (suffix == "select" || suffix == "event"))
					{
						mc = instantiatePackClip(uiId, suffix, id, mcName);
						if (mc)
						{
							return (mc);
						};
					};
					try
					{
						mc = ExpansionFolderUi.tryFolderAssetMC(id, suffix);
						if (mc)
						{
							return (finishClassicPortrait(mc, id, suffix));
						};
					}
					catch (folderErr:*)
					{
					};
					// Wait for charselect.png decode — do not fall through to assets.swf.
					if (suffix == "charselect" && ExpansionFolderUi.folderHasCharselectPng(id))
					{
						return (null);
					};
					/* Classic map / All-Star PA share charselect — wait, never chip or assets.swf. */
					if ((suffix == "classic" || suffix == "classic_trophy" || suffix == "congrats"
						|| suffix == "allstar" || suffix == "allstar_congrats" || suffix == "cssp")
						&& ExpansionFolderUi.folderHasCharselectPng(id))
					{
						return (null);
					};
					// Wait for stock.png / select_src stock temp — do not stick on lives text.
					if (suffix == "stock" && (ExpansionFolderUi.folderHasStockPng(id) || ExpansionFolderUi.folderHasSelectSrcPng(id)))
					{
						return (null);
					};
					if (uiId)
					{
						mc = instantiatePackClip(uiId, suffix, id, mcName);
						if (mc)
						{
							if (suffix == "charselect")
							{
								ExpansionPortraitResources.placeCssPa(mc, id);
							};
							return (finishClassicPortrait(mc, id, suffix));
						};
						if (suffix == "stock")
						{
							mc = tryFolderStockPng(id);
							if (mc)
							{
								return (mc);
							};
						};
					};
					if (shouldUiDebug(mcName, id))
					{
						trace(("[real_expansions] getLibraryMC MISS " + mcName + " uiId=" + uiId));
						if (uiId)
						{
							dumpUiDefinitions(uiId, mcName);
						};
					};
					return (null);
				};
				i++;
			};
			for (id in s_seriesIcon)
			{
				if (String(s_seriesIcon[id]) == mcName)
				{
					uiId = packUiId(id);
					if (uiId)
					{
						mc = instantiatePackClip(uiId, "icon", id, mcName);
						if (mc)
						{
							return (mc);
						};
					};
					if (shouldUiDebug(mcName, id))
					{
						trace(("[real_expansions] seriesIcon MISS " + mcName + " pack=" + id + " uiId=" + uiId));
					};
				};
			};
			return (null);
		}


		/**
		 * classic / classic_trophy: wrap + apply portraits.* on inner PA so updateCharPA
		 * can park the root at placeholder without wiping the save.
		 */
		private static function finishClassicPortrait(mc:MovieClip, packId:String, suffix:String):MovieClip
		{
			var view:String;
			if (!mc)
			{
				return (null);
			};
			if (suffix != "classic" && suffix != "classic_trophy")
			{
				return (mc);
			};
			mc = ExpansionPortraitResources.wrapClassicPortraitMC(mc, packId);
			view = ExpansionPortraitLayout.viewForSuffix("_" + suffix);
			if (!view)
			{
				view = ExpansionPortraitLayout.VIEW_MAP;
			};
			ExpansionPortraitResources.applyClassicLayout(mc, packId, view);
			return (mc);
		}

		private static function tryFolderStockPng(packId:String):MovieClip
		{
			var RM:Class;
			try
			{
				RM = (EngineRefs.ssf2("util.ResourceManager") as Class);
				return ((RM["tryRealExpansionFolderStockMC"](packId) as MovieClip));
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private static var s_dumpedUi:Object = {};

		private static function dumpUiDefinitions(uiId:String, reqName:String):void
		{
			var host:Class;
			if (s_dumpedUi[uiId])
			{
				return;
			};
			s_dumpedUi[uiId] = true;
			try
			{
				host = (EngineRefs.ssf2("modhost.ModHost") as Class);
				host["traceResourceDefinitions"](uiId, reqName);
			}
			catch (err:*)
			{
			};
		}

		private static function instantiatePackClip(uiId:String, suffix:String, packId:String, reqName:String):MovieClip
		{
			var names:Array;
			var ni:int;
			var mc:MovieClip;
			var host:Class;
			names = [suffix, (packId + "_" + suffix), reqName, (suffix.charAt(0).toUpperCase() + suffix.substring(1))];
			try
			{
				host = (EngineRefs.ssf2("modhost.ModHost") as Class);
			}
			catch (hostErr:*)
			{
				return (null);
			};
			ni = 0;
			while (ni < names.length)
			{
				mc = (host["instantiateFromResource"](uiId, String(names[ni])) as MovieClip);
				if (mc)
				{
					if (shouldUiDebug(reqName, packId))
					{
						trace(("[real_expansions] getLibraryMC HIT " + reqName + " -> " + uiId + "." + names[ni]));
					};
					return (mc);
				};
				ni++;
			};
			return (null);
		}

		private static function shouldUiDebug(mcName:String, packId:String):Boolean
		{
			return (UI_DEBUG && Boolean(mcName || packId));
		}

		private function noteSeriesIconFromFolder(folder:File, id:String):void
		{
			var parsed:Object;
			if (((!(folder)) || (!(id))))
			{
				return;
			};
			try
			{
				parsed = readPackInfo(folder);
				if (((parsed) && (parsed.seriesIcon)))
				{
					s_seriesIcon[id] = String(parsed.seriesIcon);
				};
			}
			catch (err:*)
			{
			};
		}

		/** Prefer info.json; legacy css_meta.json only when info is missing. */
		private function readPackInfo(folder:File):Object
		{
			var metaFile:File;
			var stream:FileStream;
			var text:String;
			var parsed:Object;
			if (!folder)
			{
				return null;
			};
			try
			{
				metaFile = folder.resolvePath("info.json");
				if (!(metaFile && metaFile.exists))
				{
					metaFile = folder.resolvePath("css_meta.json");
				};
				if (!(metaFile && metaFile.exists))
				{
					return null;
				};
				stream = new FileStream();
				stream.open(metaFile, FileMode.READ);
				text = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				return (JSON.parse(text) as Object);
			}
			catch (err:*)
			{
			};
			return null;
		}

		/**
		 * Pack id must match the fighter SWF register("id"). Prefer info.json id, then the
		 * on-disk .swf basename casing, then the folder name.
		 */
		private function resolvePackId(folder:File, folderId:String, fighter:File):String
		{
			var parsed:Object;
			var metaId:String;
			var listing:Array;
			var i:int;
			var file:File;
			var lower:String;
			var want:String;
			var base:String;
			if (!folderId)
			{
				return (folderId);
			};
			try
			{
				parsed = readPackInfo(folder);
				if (parsed && parsed.id)
				{
					metaId = String(parsed.id).replace(/[^a-zA-Z0-9_]/g, "_");
					if (metaId)
					{
						return (metaId);
					};
				};
			}
			catch (metaErr:*)
			{
			};
			want = (folderId + ".swf").toLowerCase();
			try
			{
				listing = folder.getDirectoryListing();
				i = 0;
				while (i < listing.length)
				{
					file = (listing[i] as File);
					if (file && (!file.isDirectory))
					{
						lower = file.name.toLowerCase();
						if (lower == want || lower == (folderId + ".ssf").toLowerCase())
						{
							base = file.name.substring(0, file.name.lastIndexOf("."));
							if (base)
							{
								return (base.replace(/[^a-zA-Z0-9_]/g, "_"));
							};
						};
					};
					i++;
				};
			}
			catch (listErr:*)
			{
			};
			if (fighter && fighter.name)
			{
				base = fighter.name.substring(0, fighter.name.lastIndexOf("."));
				if (base && base.toLowerCase() == folderId.toLowerCase())
				{
					return (base.replace(/[^a-zA-Z0-9_]/g, "_"));
				};
			};
			return (folderId);
		}

		private function resolveFighterFile(folder:File, id:String):File
		{
			var listing:Array;
			var i:int;
			var file:File;
			var lower:String;
			var preferred:File;
			var wantSwf:String;
			var wantSsf:String;
			wantSwf = (id + ".swf").toLowerCase();
			wantSsf = (id + ".ssf").toLowerCase();
			try
			{
				listing = folder.getDirectoryListing();
				i = 0;
				while (i < listing.length)
				{
					file = (listing[i] as File);
					if (file && (!file.isDirectory))
					{
						lower = file.name.toLowerCase();
						if (lower == wantSsf || lower == wantSwf)
						{
							return (file);
						};
					};
					i++;
				};
			}
			catch (listErr:*)
			{
			};
			preferred = folder.resolvePath(id + ".ssf");
			if (preferred.exists)
			{
				return (preferred);
			};
			preferred = folder.resolvePath(id + ".swf");
			if (preferred.exists)
			{
				return (preferred);
			};
			listing = folder.getDirectoryListing();
			i = 0;
			while (i < listing.length)
			{
				file = (listing[i] as File);
				if (((file) && (!(file.isDirectory))))
				{
					lower = file.name.toLowerCase();
					if (((!(lower == "assets.swf")) && (!(lower == "character_template.swf")) && ((lower.lastIndexOf(".ssf") == (file.name.length - 4)) || (lower.lastIndexOf(".swf") == (file.name.length - 4)))))
					{
						return (file);
					};
				};
				i++;
			};
			return (null);
		}

		private function ensureCharacterEntry(mappings:Object, id:String, relFile:String):void
		{
			var entry:Object;
			var info:Object;
			var folderPath:String;
			var name:String;
			name = id;
			folderPath = s_packFolders[id] ? String(s_packFolders[id]) : null;
			if (folderPath)
			{
				info = readPackInfo(new File(folderPath));
				if (info && info["name"])
				{
					name = String(info["name"]);
				};
			};
			if (mappings.character[id])
			{
				entry = mappings.character[id];
				if (entry)
				{
					if (!entry["name"] || String(entry["name"]) == id)
					{
						entry["name"] = name;
					};
					if (relFile)
					{
						entry["file"] = relFile;
						entry["file_pub"] = relFile;
					};
					entry["expansion"] = true;
				};
			}
			else
			{
				entry = {
					"file":relFile,
					"file_pub":relFile,
					"expansion":true,
					"name":name
				};
				mappings.character[id] = entry;
			};
			// Always register — a stale live row without ModHost registration left Toon_Link unknown.
			if (m_host && entry)
			{
				try
				{
					m_host.registerMappedCharacter(id, entry);
				}
				catch (regErr:*)
				{
					bootLog("register fail id=" + id + " err=" + regErr);
				};
			};
		}


		private function onAcceptCharacterGuid(resource:*, mapped:*):Boolean
		{
			var file:String;
			var guid:String;
			var chars:Array;
			var cData:Object;
			var mappings:Object;
			var entry:Object;
			var RM:Class;
			if (((!(resource)) || (!(mapped))))
			{
				return (false);
			};
			try
			{
				file = String(((mapped.FileName) || ("")));
				if (file.indexOf("expansions/") != 0)
				{
					return (false);
				};
				if (String(resource.getProp("id")) != String(mapped.ID))
				{
					return (false);
				};
				guid = String(((resource.getProp("guid")) || ("")));
				if (!guid)
				{
					return (false);
				};
				if ("updatePassKey" in mapped)
				{
					mapped.updatePassKey(guid);
				};
				chars = (resource.getProp("characters") as Array);
				if (((chars) && (chars.length > 0) && (chars[0]) && (chars[0].cData)))
				{
					cData = chars[0].cData;
				};
				try
				{
					RM = (EngineRefs.ssf2("util.ResourceManager") as Class);
					mappings = RM["getResourceByID"]("mappings").getProp("metadata");
					if (((mappings) && (mappings.character)))
					{
						entry = mappings.character[mapped.ID];
						if (entry)
						{
							entry.guid = guid;
							if (((cData) && (cData.displayName)))
							{
								try
								{
									entry.name = decodeURIComponent(String(cData.displayName).replace(/\+/g, " "));
								}
								catch (dnErr:*)
								{
									entry.name = String(cData.displayName);
								};
								try
								{
									Stats.writeStats({"cData": {
										"statsName": mapped.ID,
										"displayName": entry.name
									}});
								}
								catch (stErr:*)
								{
								};
								try
								{
									ExpansionSelectFromHead.ensureDisplayName(resource);
								}
								catch (dnSyncErr:*)
								{
								};
							};
							if (((cData) && (cData.seriesIcon)))
							{
								entry.seriesIcon = cData.seriesIcon;
								s_seriesIcon[mapped.ID] = String(cData.seriesIcon);
							};
						};
					};
				}
				catch (mapErr:*)
				{
				};
				trace("[real_expansions] synced guid for " + mapped.ID);
				return (true);
			}
			catch (err:*)
			{
				trace("[real_expansions] acceptCharacterGuid: " + err);
			};
			return (false);
		}

		private static function isV09bId(id:String):Boolean
		{
			var rid:String;
			var st:*;
			var RM:Class;
			var res:*;
			var mc:*;
			var entry:Object;
			var rel:String;
			var f:File;
			var fs:FileStream;
			var raw:ByteArray;
			var body:ByteArray;
			var result:Boolean;
			if (!id)
			{
				return false;
			};
			rid = String(id);
			if (rid in s_v09bCache)
			{
				return Boolean(s_v09bCache[rid]);
			};
			try
			{
				if (ExpansionPickReadyRules.isVanillaRosterId(rid))
				{
					s_v09bCache[rid] = false;
					return false;
				};
			}
			catch (vanV9bErr:*)
			{
			};
			try
			{
				st = Stats.getStats(rid);
				if (st && ("V9B" in st) && Boolean(st.V9B))
				{
					s_v09bCache[rid] = true;
					return true;
				};
			}
			catch (stErr:*)
			{
			};
			try
			{
				entry = ExpansionRosterIndex.getEntry(rid);
				if (entry && ("IsV9b" in entry))
				{
					result = Boolean(entry.IsV9b);
					s_v09bCache[rid] = result;
					return result;
				};
			}
			catch (entryErr:*)
			{
			};
			try
			{
				RM = EngineRefs.ssf2("util.ResourceManager") as Class;
				res = RM ? RM["getResourceByID"](rid) : null;
				mc = res ? res["MC"] : null;
				if (mc)
				{
					result = ("getChar1" in mc);
					s_v09bCache[rid] = result;
					return result;
				};
			}
			catch (mcErr:*)
			{
			};
			result = false;
			try
			{
				f = null;
				entry = ExpansionRosterIndex.getEntry(rid);
				if (entry && entry.FighterRelative)
				{
					rel = String(entry.FighterRelative);
					f = File.applicationDirectory.resolvePath(rel);
				}
				else if (res && res["File"])
				{
					rel = String(res["File"]);
					f = new File(rel);
					if (!f.exists)
					{
						f = File.applicationDirectory.resolvePath(rel);
					};
				};
				if (f && f.exists)
				{
					raw = new ByteArray();
					fs = new FileStream();
					fs.open(f, FileMode.READ);
					fs.readBytes(raw);
					fs.close();
					if (raw.length >= 8 && raw[0] == 0x43 && raw[1] == 0x57 && raw[2] == 0x53)
					{
						body = new ByteArray();
						body.writeBytes(raw, 8, raw.length - 8);
						body.uncompress();
						result = byteArrayContainsAscii(body, "getChar1");
					}
					else if (raw.length >= 2 && raw[0] == 0x78 && (raw[1] == 0x9C || raw[1] == 0x01 || raw[1] == 0xDA))
					{
						raw.uncompress();
						result = byteArrayContainsAscii(raw, "getChar1");
					}
					else
					{
						result = byteArrayContainsAscii(raw, "getChar1");
					};
				};
			}
			catch (fileErr:*)
			{
				result = false;
			};
			s_v09bCache[rid] = result;
			return result;
		}

		private static function getBetaRosterIds():Array
		{
			var ids:Array;
			var out:Array;
			var i:int;
			var id:String;
			out = [];
			try
			{
				ids = ExpansionRosterIndex.orderedIds();
				if (ids)
				{
					i = 0;
					while (i < ids.length)
					{
						id = String(ids[i] || "");
						if (id && !ExpansionPickReadyRules.isVanillaRosterId(id) && !isV09bId(id))
						{
							var entry:Object = ExpansionRosterIndex.getEntry(id);
							if (entry && Boolean(entry.HighColor))
							{
								i++;
								continue;
							};
							out.push(id);
						};
						i++;
					};
				};
			}
			catch (err:*)
			{
			};
			return out;
		}

		private static function getPackFolderNativePath(id:String):String
		{
			var p:String;
			if (!id)
			{
				return "";
			};
			try
			{
				p = packFolderPath(id);
				if (p)
				{
					return p;
				};
			}
			catch (e1:*)
			{
			};
			try
			{
				p = ExpansionRosterIndex.folderNativePath(id);
				if (p)
				{
					return p;
				};
			}
			catch (e2:*)
			{
			};
			return "";
		}

		private static function reloadPackCostumes(id:String):void
		{
			if (!id)
			{
				return;
			};
			try
			{
				ExpansionCostumeResources.ensureLoadedForPack(id);
				ExpansionCostumeResources.clearMergedCostumeCache(id);
			}
			catch (err:*)
			{
			};
		}

		private function whenRosterReady(onDone:Function):void
		{
			var RM:Class;
			var maps:Object;
			if (onDone == null)
			{
				return;
			};
			try
			{
				if (ExpansionSoftExtract.active || !ExpansionRosterIndex.enabled() || ExpansionRosterIndex.applied())
				{
					onDone();
					return;
				};
				RM = EngineRefs.ssf2("util.ResourceManager") as Class;
				maps = RM ? RM["getResourceByID"]("mappings").getProp("metadata") : null;
				if (!maps)
				{
					onDone();
					return;
				};
				ExpansionRosterIndex.applyRegister(m_host, maps, function (ok:Boolean):void
				{
					onDone();
				});
				return;
			}
			catch (err:*)
			{
			};
			onDone();
		}

		private static function getSeriesIconMC(statsName:String):MovieClip
		{
			var RM:Class;
			var map:Object;
			var blit:Object;
			var bd:*;
			var bmp:Bitmap;
			var mc:MovieClip;
			var sc:Number;
			if (!statsName)
			{
				return null;
			};
			try
			{
				if (ExpansionPickReadyRules.isVanillaRosterId(statsName))
				{
					return null;
				};
			}
			catch (vanErr:*)
			{
			};
			try
			{
				RM = EngineRefs.ssf2("util.ResourceManager") as Class;
				map = RM ? RM["m_rosterSeriesIconBlit"] : null;
				blit = map ? map[statsName] : null;
				if (!blit || !blit.bd)
				{
					try
					{
						ExpansionPickReady.ensureOnPick(statsName, "palette-series");
					}
					catch (pickErr:*)
					{
					};
					map = RM ? RM["m_rosterSeriesIconBlit"] : null;
					blit = map ? map[statsName] : null;
				};
				if (blit && blit.bd)
				{
					bd = blit.bd;
					sc = Number(blit.scale);
					if (!(sc > 0))
					{
						sc = 0.25;
					};
					bmp = new Bitmap(bd, "auto", true);
					bmp.scaleX = sc;
					bmp.scaleY = sc;
					bmp.x = -Math.round(bd.width * sc * 0.5);
					bmp.y = -Math.round(bd.height * sc * 0.5);
					mc = new MovieClip();
					mc.addChild(bmp);
					return mc;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function byteArrayContainsAscii(ba:ByteArray, needle:String):Boolean
		{
			var nlen:int;
			var limit:int;
			var c0:int;
			var i:int;
			var j:int;
			var ok:Boolean;
			if (!ba || !needle || needle.length == 0)
			{
				return false;
			};
			nlen = needle.length;
			limit = ba.length - nlen;
			if (limit < 0)
			{
				return false;
			};
			c0 = needle.charCodeAt(0);
			i = 0;
			while (i <= limit)
			{
				if (ba[i] == c0)
				{
					ok = true;
					j = 1;
					while (j < nlen)
					{
						if (ba[i + j] != needle.charCodeAt(j))
						{
							ok = false;
							break;
						};
						j++;
					};
					if (ok)
					{
						return true;
					};
				};
				i++;
			};
			return false;
		}
	}
}
