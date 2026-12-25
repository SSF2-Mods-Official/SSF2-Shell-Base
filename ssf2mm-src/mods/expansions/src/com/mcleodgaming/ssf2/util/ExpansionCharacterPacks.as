package com.mcleodgaming.ssf2.util
{
   import com.mcleodgaming.ssf2.*;
   import com.mcleodgaming.ssf2.api.*;
   import com.mcleodgaming.ssf2.controllers.*;
   import com.mcleodgaming.ssf2.engine.*;
   import com.mcleodgaming.ssf2.modhost.*;
   import flash.display.*;
   import flash.events.*;
   import flash.filesystem.*;
   import flash.geom.Point;
   import flash.media.*;
   import flash.system.*;
   import flash.utils.ByteArray;
   import flash.utils.setTimeout;
   import ssf2mm.shared.EngineRefs;

   public class ExpansionCharacterPacks
   {
      public static function discoverDroppedExpansions() : void
      {
         var folder:File = null;
         try
         {
            ExpansionStageResources.discoverStageExpansions();
         }
         catch(stageErr:*)
         {
            ExpansionResourceLog.rmLog("[ResourceManager] Stage expansion discovery threw: " + stageErr);
         }
         try
         {
            folder = File.applicationDirectory.resolvePath("expansions/character");
            if(!folder.exists)
            {
               try
               {
                  folder.createDirectory();
                  ExpansionResourceLog.rmLog("[ResourceManager] Created expansions folder: " + folder.nativePath);
               }
               catch(createErr:Error)
               {
                  ExpansionResourceLog.rmLog("[ResourceManager] Could not create expansions folder: " + createErr.message);
               }
               if(!folder.exists)
               {
                  return;
               }
            }
            if(!folder.isDirectory)
            {
               return;
            }
            discoverExpansionEntries(folder,"expansions");
         }
         catch(err:Error)
         {
            ExpansionResourceLog.rmLog("[ResourceManager] Expansion discovery failed: " + err.message);
         }
      }

      public static function discoverExpansionEntries(folder:File, relativeDir:String) : void
      {
         var listing:Array = null;
         var file:File = null;
         var name:String = null;
         var i:int = 0;
         var stockFile:File = null;
         var paFile:File = null;
         var costumesFile:File = null;
         var settingsFile:File = null;
         var announcerFile:File = null;
         var subRel:String = null;
         var isRealExpansionFolder:Boolean = false;
         if(!folder || !folder.exists || !folder.isDirectory)
         {
            return;
         }
         listing = folder.getDirectoryListing();
         listing.sort(compareExpansionListingFiles);
         stockFile = folder.resolvePath("assets/stock.png");
         if(!stockFile.exists)
         {
            stockFile = folder.resolvePath("stock.png");
         }
         if(!stockFile.exists)
         {
            /* stock temp — never plated select.png */
            stockFile = folder.resolvePath("assets/select_src.png");
         }
         paFile = folder.resolvePath("PA.png");
         if(!paFile.exists)
         {
            paFile = folder.resolvePath("pa.png");
         }
         costumesFile = folder.resolvePath("costumes.json");
         if(!costumesFile.exists)
         {
            costumesFile = folder.resolvePath("costumes.as");
         }
         settingsFile = folder.resolvePath("settings.json");
         announcerFile = folder.resolvePath("announcer.mp3");
         isRealExpansionFolder = relativeDir != "expansions" && folderHasFighter(folder);
         i = 0;
         while(i < listing.length)
         {
            file = listing[i] as File;
            if(Boolean(file))
            {
               name = file.name;
               if(file.isDirectory)
               {
                  if(name.charAt(0) == "_" || !ModHost.folderInfoEnabled(file.nativePath))
                  {
                  }
                  else if(relativeDir == "expansions")
                  {
                     subRel = relativeDir + "/" + name;
                     discoverExpansionEntries(file,subRel);
                  }
               }
               else if(!isRealExpansionFolder && Boolean(isExpansionPackFileName(name)))
               {
                  registerDiscoveredExpansion(relativeDir,name,stockFile.exists ? stockFile : null,paFile.exists ? paFile : null,costumesFile.exists ? costumesFile : null,settingsFile.exists ? settingsFile : null,announcerFile.exists ? announcerFile : null);
               }
            }
            i++;
         }
      }

      /** A character folder owns its fighter file. Loose discovery must not load that file as xp_*. */
      public static function folderHasFighter(folder:File) : Boolean
      {
         var listing:Array = null;
         var file:File = null;
         var i:int = 0;
         if(!folder || !folder.exists)
         {
            return false;
         }
         if(folder.resolvePath("assets.swf").exists)
         {
            return true;
         }
         listing = folder.getDirectoryListing();
         while(i < listing.length)
         {
            file = listing[i] as File;
            if(Boolean(file) && !file.isDirectory && isExpansionPackFileName(file.name))
            {
               return true;
            }
            i++;
         }
         return false;
      }

      public static function isExpansionPackFileName(name:String) : Boolean
      {
         var lower:String = null;
         if(!name || name.length < 5)
         {
            return false;
         }
         lower = name.toLowerCase();
         if(lower == "assets.swf" || lower == "character_template.swf")
         {
            return false;
         }
         return lower.lastIndexOf(".ssf") == name.length - 4 || lower.lastIndexOf(".swf") == name.length - 4;
      }

      public static function registerDiscoveredExpansion(relativeDir:String, fileName:String, stockPng:File, paPng:File, costumesJson:File = null, settingsJson:File = null, announcerMp3:File = null) : void
      {
         var dot:int = 0;
         var base:String = null;
         var id:String = null;
         var relFile:String = null;
         var tmpResource:Resource = null;
         var folderKey:String = null;
         dot = fileName.lastIndexOf(".");
         base = dot > 0 ? fileName.substring(0,dot) : fileName;
         folderKey = relativeDir.replace(/\\/g,"/");
         if(folderKey != "expansions")
         {
            id = "xp_" + folderKey.substring("expansions/".length);
            id = id.replace(/[^a-zA-Z0-9_]/g,"_");
            if(Boolean(ResourceManager.poolHash[id]))
            {
               id = id + "_" + base.replace(/[^a-zA-Z0-9_]/g,"_");
            }
         }
         else
         {
            id = "xp_" + base;
         }
         if(Boolean(ResourceManager.poolHash[id]))
         {
            GameLog.write("[ResourceManager] Skipping expansion (id already in pool): " + id);
            return;
         }
         relFile = folderKey + "/" + fileName;
         tmpResource = new Resource(id,relFile,fileName,"",Resource.CHARACTER_EXPANSION);
         tmpResource.SoftFail = true;
         ResourceManager.addResource(tmpResource);
         if(Boolean(stockPng))
         {
            ResourceManager.m_pendingExpansionStockFile[id] = stockPng;
         }
         if(Boolean(paPng))
         {
            ResourceManager.m_pendingExpansionPAFile[id] = paPng;
         }
         if(Boolean(costumesJson))
         {
            ResourceManager.m_pendingExpansionCostumesFile[id] = costumesJson;
         }
         if(Boolean(settingsJson))
         {
            ResourceManager.m_pendingExpansionSettingsFile[id] = settingsJson;
         }
         if(Boolean(announcerMp3))
         {
            ResourceManager.m_pendingExpansionAnnouncerFile[id] = announcerMp3;
         }
         GameLog.write("[ResourceManager] Discovered expansion: " + id + " (" + relFile + ")");
      }

      public static function compareExpansionListingFiles(a:*, b:*) : int
      {
         var na:String = null;
         var nb:String = null;
         na = a is File ? String((a as File).name).toLowerCase() : "";
         nb = b is File ? String((b as File).name).toLowerCase() : "";
         if(na < nb)
         {
            return -1;
         }
         if(na > nb)
         {
            return 1;
         }
         return 0;
      }

      public static function sortExpansionDataSlots() : void
      {
         var arr:Array = null;
         var i:int = 0;
         var sorted:Vector.<Vector.<Object>> = null;
         if(!ResourceManager.m_expansionData || ResourceManager.m_expansionData.length < 2)
         {
            return;
         }
         arr = [];
         i = 0;
         while(i < ResourceManager.m_expansionData.length)
         {
            arr.push(ResourceManager.m_expansionData[i]);
            i++;
         }
         arr.sort(compareExpansionDataSlots);
         sorted = new Vector.<Vector.<Object>>();
         i = 0;
         while(i < arr.length)
         {
            sorted.push(arr[i] as Vector.<Object>);
            i++;
         }
         ResourceManager.m_expansionData = sorted;
      }

      public static function getExpansionSlotSortKey(slot:Vector.<Object>) : String
      {
         var obj:Object = null;
         var statsName:String = null;
         var resourceId:String = null;
         if(!slot || slot.length <= 0)
         {
            return "";
         }
         obj = slot[0];
         if(Boolean(obj) && Boolean(obj.cData) && Boolean(obj.cData.statsName))
         {
            statsName = String(obj.cData.statsName);
            resourceId = ResourceManager.m_expansionStatsToResourceId[statsName] != null ? String(ResourceManager.m_expansionStatsToResourceId[statsName]) : statsName;
            return resourceId.toLowerCase();
         }
         return "";
      }

      public static function compareExpansionDataSlots(a:*, b:*) : int
      {
         var ka:String = getExpansionSlotSortKey(a as Vector.<Object>);
         var kb:String = getExpansionSlotSortKey(b as Vector.<Object>);
         if(ka < kb)
         {
            return -1;
         }
         if(ka > kb)
         {
            return 1;
         }
         return 0;
      }

      public static function isExpansionStatsName(statsName:String) : Boolean
      {
         return Boolean(statsName) && ResourceManager.m_expansionStatsToResourceId[statsName] != null;
      }

      public static function getResourceIdForCharacter(statsName:String) : String
      {
         if(Boolean(statsName) && Boolean(ResourceManager.poolHash[statsName]))
         {
            return statsName;
         }
         if(Boolean(statsName) && Boolean(ResourceManager.m_expansionStatsToResourceId[statsName]))
         {
            return String(ResourceManager.m_expansionStatsToResourceId[statsName]);
         }
         return statsName;
      }

      public static function sanitizeExpansionUiLinkages(cData:Object) : void
      {
         var statsName:String = null;
         var linkage:String = null;
         if(!cData)
         {
            return;
         }
         statsName = cData.statsName != null ? String(cData.statsName) : null;
         linkage = cData.linkage_id != null ? String(cData.linkage_id) : null;
         if(Boolean(!cData.seriesIcon) || Boolean(statsName && cData.seriesIcon == statsName) || Boolean(linkage) && Boolean(cData.seriesIcon == linkage))
         {
            cData.seriesIcon = "smash_symbol";
         }
         if(Boolean(!cData.thumbnail) || Boolean(statsName && cData.thumbnail == statsName) || Boolean(linkage) && Boolean(cData.thumbnail == linkage))
         {
            cData.thumbnail = Boolean(statsName) ? statsName + "_stock" : "smash_symbol";
         }
      }

      public static function bindExpansionStatsToResource(resource:Resource, expansionChars:Array) : void
      {
         var j:int = 0;
         var statsName:String = null;
         var stockFile:File = null;
         var paFile:File = null;
         var costumesFile:File = null;
         var settingsFile:File = null;
         var announcerFile:File = null;
         var aliasFolder:File = null;
         if(!resource || !expansionChars)
         {
            return;
         }
         stockFile = Boolean(ResourceManager.m_pendingExpansionStockFile[resource.ID]) ? ResourceManager.m_pendingExpansionStockFile[resource.ID] as File : null;
         paFile = Boolean(ResourceManager.m_pendingExpansionPAFile[resource.ID]) ? ResourceManager.m_pendingExpansionPAFile[resource.ID] as File : null;
         costumesFile = Boolean(ResourceManager.m_pendingExpansionCostumesFile[resource.ID]) ? ResourceManager.m_pendingExpansionCostumesFile[resource.ID] as File : null;
         settingsFile = Boolean(ResourceManager.m_pendingExpansionSettingsFile[resource.ID]) ? ResourceManager.m_pendingExpansionSettingsFile[resource.ID] as File : null;
         announcerFile = Boolean(ResourceManager.m_pendingExpansionAnnouncerFile[resource.ID]) ? ResourceManager.m_pendingExpansionAnnouncerFile[resource.ID] as File : null;
         aliasFolder = announcerFile ? announcerFile.parent : (stockFile ? stockFile.parent : (paFile ? paFile.parent : null));
         j = 0;
         while(j < expansionChars.length)
         {
            statsName = Boolean(expansionChars[j]) && Boolean(expansionChars[j]["cData"]) ? expansionChars[j]["cData"]["statsName"] : null;
            if(Boolean(statsName))
            {
               sanitizeExpansionUiLinkages(expansionChars[j]["cData"]);
               ResourceManager.m_expansionStatsToResourceId[statsName] = resource.ID;
               // Play-ready: shared narrator fallback + roster alias stay sync.
               // Pack announcer.mp3 / costumes.json / PNG FileStreams go on the frame pump.
               ExpansionAudioResources.ensurePackAnnouncer(statsName);
               ExpansionAudioResources.aliasAnnouncer(statsName,String(resource.ID),aliasFolder);
               ExpansionSidecarPump.enqueueBind(statsName,String(resource.ID),stockFile,paFile,costumesFile,settingsFile,announcerFile);
            }
            j++;
         }
      }

      public static function loadExpansionSettingsJson(statsName:String, file:File) : void
      {
         var stream:FileStream = null;
         var text:String = null;
         var raw:* = undefined;
         var nudge:* = undefined;
         if(!statsName || !file || !file.exists)
         {
            return;
         }
         try
         {
            stream = new FileStream();
            stream.open(file,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
         }
         catch(readErr:Error)
         {
            GameLog.write("[ResourceManager] settings.json read failed for " + statsName + ": " + readErr.message);
            return;
         }
         try
         {
            raw = JSON.parse(text);
         }
         catch(parseErr:Error)
         {
            GameLog.write("[ResourceManager] settings.json parse failed for " + statsName + ": " + parseErr.message);
            return;
         }
         if(!raw || !(raw is Object))
         {
            return;
         }
         nudge = raw["CSS_PA_Y_NUDGE"];
         if(nudge != null && nudge != undefined && !isNaN(Number(nudge)))
         {
            ResourceManager.m_expansionCssPaYNudge[statsName] = Number(nudge);
            GameLog.write("[ResourceManager] settings.json CSS_PA_Y_NUDGE=" + Number(nudge) + " for " + statsName);
         }
         nudge = raw["CLASSIC_PA_Y_NUDGE"];
         if(nudge != null && nudge != undefined && !isNaN(Number(nudge)))
         {
            ResourceManager.m_expansionClassicPaYNudge[statsName] = Number(nudge);
            GameLog.write("[ResourceManager] settings.json CLASSIC_PA_Y_NUDGE=" + Number(nudge) + " for " + statsName);
         }
      }

      public static function loadExpansionPng(statsName:String, file:File, isPA:Boolean) : void
      {
         var label:String = null;
         label = null;
         label = null;
         label = null;
         var stream:FileStream = null;
         var bytes:ByteArray = null;
         var loader:Loader = null;
         var ctx:LoaderContext = null;
         label = null;
         label = isPA ? "PA.png" : "stock.png";
         if(!statsName || !file || !file.exists)
         {
            return;
         }
         try
         {
            stream = new FileStream();
            stream.open(file,FileMode.READ);
            bytes = new ByteArray();
            stream.readBytes(bytes);
            stream.close();
            loader = new Loader();
            loader.contentLoaderInfo.addEventListener(Event.COMPLETE,function(e:Event):void
            {
               var content:* = undefined;
               var bd:BitmapData = null;
               try
               {
                  content = e.target.content;
                  if(content is Bitmap)
                  {
                     bd = (content as Bitmap).bitmapData;
                  }
                  else if(Boolean(content) && content is DisplayObject)
                  {
                     bd = new BitmapData(Math.max(1,content.width),Math.max(1,content.height),true,0);
                     bd.draw(content as DisplayObject);
                  }
                  if(Boolean(bd))
                  {
                     if(!isPA)
                     {
                        var stockAlpha:BitmapData = new BitmapData(bd.width,bd.height,true,0);
                        stockAlpha.copyPixels(bd,bd.rect,new Point(0,0),null,null,true);
                        bd = stockAlpha;
                     }
                     if(isPA)
                     {
                        ResourceManager.m_expansionPABitmapData[statsName] = bd;
                     }
                     else
                     {
                        ResourceManager.m_expansionStockBitmapData[statsName] = bd;
                     }
                     GameLog.write("[ResourceManager] Loaded expansion " + label + " for " + statsName);
                  }
               }
               catch(decodeErr:Error)
               {
                  GameLog.write("[ResourceManager] " + label + " decode failed for " + statsName + ": " + decodeErr.message);
               }
            });
            loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR,function(e:IOErrorEvent):void
            {
               GameLog.write("[ResourceManager] " + label + " load error for " + statsName);
            });
            ctx = new LoaderContext();
            ctx.checkPolicyFile = false;
            loader.loadBytes(bytes,ctx);
         }
         catch(err:Error)
         {
            GameLog.write("[ResourceManager] " + label + " read failed for " + statsName + ": " + err.message);
         }
      }

      public static function loadPendingExpansions(onDone:Function = null) : void
      {
         var i:int = 0;
         var res:Resource = null;
         var ids:Array = null;
         ids = [];
         for(i = 0; i < ResourceManager.pool.length; i++)
         {
            res = ResourceManager.pool[i];
            if(!(!res || res.Type != Resource.CHARACTER_EXPANSION))
            {
               if(!res.Loaded && !ResourceManager.queueHash[res.ID])
               {
                  ids.push(res.ID);
               }
            }
         }
         if(ids.length == 0)
         {
            try
            {
               Stats.syncExpansionsFromResources();
            }
            catch(syncErr:*)
            {
               ExpansionResourceLog.step("loadPendingExpansions syncExpansionsFromResources",syncErr);
            }
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         ResourceManager.queueResources(ids);
         ResourceManager.load({
            "oncomplete":function():void
            {
               try
               {
                  Stats.syncExpansionsFromResources();
               }
               catch(syncErr2:*)
               {
                  ExpansionResourceLog.step("loadPendingExpansions syncExpansionsFromResources",syncErr2);
               }
               if(onDone != null)
               {
                  onDone();
               }
            },
            "onerror":function():void
            {
               try
               {
                  Stats.syncExpansionsFromResources();
               }
               catch(syncErr3:*)
               {
                  ExpansionResourceLog.step("loadPendingExpansions syncExpansionsFromResources",syncErr3);
               }
               if(onDone != null)
               {
                  onDone();
               }
            }
         });
      }

      private static var s_classicMergeListing:Array = null;
      private static var s_classicMergeIdx:int = 0;
      private static var s_classicMergeDomain:ApplicationDomain = null;
      private static var s_classicMergeSeries:Object = null;
      private static var s_classicMergeTeammate:Object = null;
      private static var s_classicMergeSeriesChar:Object = null;
      private static var s_classicMergeStages:Object = null;
      private static var s_classicMergeListening:Boolean = false;
      private static var s_classicMergeArmed:Boolean = false;
      private static var s_classicMergeQuiet:Boolean = false;

      /**
       * Arm classic merge without walking expansion folders (Play stamp-only).
       * Folder listing + FileStreams start in startClassicMergePump on Classic entry.
       */
      public static function applyClassicJsonPacks() : void
      {
         var classicRes:Resource = null;
         var domain:ApplicationDomain = null;
         var ClassicModeDataClass:Class = null;
         var seriesList:Object = null;
         var teammateList:Object = null;
         var seriesCharList:Object = null;
         var stagesList:Object = null;
         ExpansionResourceLog.rmLog("[xp_classic] apply enter merged=" + (ResourceManager.m_classicDataMerged ? 1 : 0)
            + " pumping=" + (s_classicMergeListening ? 1 : 0) + " armed=" + (s_classicMergeArmed ? 1 : 0));
         if(ResourceManager.m_classicDataMerged || s_classicMergeListening || s_classicMergeArmed)
         {
            return;
         }
         classicRes = ResourceManager.getResourceByID("classic_mode");
         if(!classicRes || !classicRes.Loaded || !classicRes.MC || !classicRes.MC.loaderInfo)
         {
            ExpansionResourceLog.rmLog("[xp_classic] skip via=not-loaded");
            return;
         }
         domain = classicRes.MC.loaderInfo.applicationDomain;
         if(!domain || !domain.hasDefinition("ClassicModeData"))
         {
            ExpansionResourceLog.rmLog("[xp_classic] skip via=no-ClassicModeData");
            return;
         }
         ClassicModeDataClass = domain.getDefinition("ClassicModeData") as Class;
         seriesList = ClassicModeDataClass.seriesList;
         teammateList = ClassicModeDataClass.teammateList;
         seriesCharList = ClassicModeDataClass.seriesCharList;
         stagesList = ClassicModeDataClass.stagesList;
         if(!seriesList || !teammateList || !stagesList)
         {
            return;
         }
         try
         {
            loadClassicUniversesInto(stagesList);
         }
         catch(uniErr:Error)
         {
            ExpansionResourceLog.step("applyClassicJsonPacks universes",uniErr);
         }
         s_classicMergeListing = null;
         s_classicMergeIdx = 0;
         s_classicMergeDomain = domain;
         s_classicMergeSeries = seriesList;
         s_classicMergeTeammate = teammateList;
         s_classicMergeSeriesChar = seriesCharList;
         s_classicMergeStages = stagesList;
         s_classicMergeArmed = true;
         s_classicMergeQuiet = true;
         ExpansionResourceLog.rmLog("[xp_classic] pump armed n=0 via=defer-classic");
      }

      /** Classic / All-Star menu — list folders then one-folder-per-frame merges. */
      public static function startClassicMergePump() : void
      {
         var root:* = undefined;
         var charRoot:File = null;
         var listing:Array = null;
         if(ResourceManager.m_classicDataMerged || s_classicMergeListening)
         {
            return;
         }
         if(!s_classicMergeArmed)
         {
            applyClassicJsonPacks();
         }
         if(!s_classicMergeArmed || ResourceManager.m_classicDataMerged)
         {
            return;
         }
         if(!s_classicMergeListing)
         {
            try
            {
               listing = [];
               charRoot = File.applicationDirectory.resolvePath("expansions/character");
               if(Boolean(charRoot) && Boolean(charRoot.exists) && Boolean(charRoot.isDirectory))
               {
                  listing = charRoot.getDirectoryListing();
                  listing.sort(compareExpansionListingFiles);
               }
               s_classicMergeListing = listing;
               s_classicMergeIdx = 0;
            }
            catch(scanErr:*)
            {
               s_classicMergeListing = [];
               s_classicMergeIdx = 0;
            }
         }
         root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
         if(!root)
         {
            setTimeout(startClassicMergePump,16);
            return;
         }
         ExpansionResourceLog.rmLog("[xp_classic] pump start n=" + (s_classicMergeListing ? s_classicMergeListing.length : 0));
         root.addEventListener(Event.ENTER_FRAME, onClassicMergeFrame, false, 0, true);
         s_classicMergeListening = true;
      }

      private static function onClassicMergeFrame(e:Event) : void
      {
         var folder:File = null;
         var root:* = undefined;
         if(!s_classicMergeListing || s_classicMergeIdx >= s_classicMergeListing.length)
         {
            try
            {
               if(Boolean(s_classicMergeListing) && Boolean(s_classicMergeStages))
               {
                  fillMissingClassicDefaults(s_classicMergeListing,s_classicMergeSeries,s_classicMergeTeammate,s_classicMergeStages);
                  ensureClassicMapPaDefaults(s_classicMergeListing);
                  mergeStageClassicUniverses(s_classicMergeStages);
               }
            }
            catch(finErr:*)
            {
               ExpansionResourceLog.step("applyClassicJsonPacks finish",finErr);
            }
            ResourceManager.m_classicDataMerged = true;
            try
            {
               probeLiveClassicPools(s_classicMergeDomain,s_classicMergeStages,s_classicMergeTeammate,s_classicMergeSeries);
            }
            catch(probeErr:*)
            {
            }
            root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
            if(root)
            {
               root.removeEventListener(Event.ENTER_FRAME, onClassicMergeFrame);
            }
            s_classicMergeListening = false;
            ExpansionResourceLog.rmLog("[xp_classic] pump done n=" + (s_classicMergeListing ? s_classicMergeListing.length : 0));
            s_classicMergeListing = null;
            return;
         }
         folder = s_classicMergeListing[s_classicMergeIdx] as File;
         s_classicMergeIdx++;
         try
         {
            mergeClassicInfoFolder(folder,s_classicMergeSeries,s_classicMergeTeammate,s_classicMergeSeriesChar,s_classicMergeStages);
         }
         catch(mergeErr:*)
         {
         }
      }

      /** Sample getNextStage / getRandomTeammate for known custom-universe packs. */
      private static function probeLiveClassicPools(domain:ApplicationDomain, stagesList:Object, teammateList:Object, seriesList:Object) : void
      {
         var ClassicModeClass:Class = null;
         var ids:Array = ["Sanji","Deku","ladydimitrescu"];
         var i:int = 0;
         var id:String = null;
         var series:String = null;
         var stage:String = null;
         var partner:String = null;
         var pool:String = null;
         if(!domain || !domain.hasDefinition("ClassicMode"))
         {
            return;
         }
         try
         {
            ClassicModeClass = domain.getDefinition("ClassicMode") as Class;
         }
         catch(err:*)
         {
            return;
         }
         if(!ClassicModeClass)
         {
            return;
         }
         i = 0;
         while(i < ids.length)
         {
            id = String(ids[i]);
            i++;
            try
            {
               series = seriesList && seriesList[id] != null ? String(seriesList[id]) : "";
               pool = series && stagesList && stagesList[series] != null ? String(stagesList[series]) : "";
               stage = ClassicModeClass["getNextStage"] != null ? String(ClassicModeClass["getNextStage"](id,[])) : "";
               partner = ClassicModeClass["getRandomTeammate"] != null ? String(ClassicModeClass["getRandomTeammate"](id,[])) : "";
               ExpansionResourceLog.rmLog("[xp_classic] probe id=" + id + " series=" + series
                  + " pool=" + pool + " stage=" + stage + " partner=" + partner
                  + " teammates=" + (teammateList && teammateList[id] != null ? String(teammateList[id]) : ""));
            }
            catch(probeErr:*)
            {
               ExpansionResourceLog.rmLog("[xp_classic] probe fail id=" + id + " err=" + probeErr);
            }
         }
      }

      /** Vanilla ClassicModeData.stagesList keys only (not named customs). */
      private static const STOCK_UNIVERSE:Object = {
         "smash":1,"zelda":1,"kirby":1,"sonic":1,"mario":1,"kingdomhearts":1,
         "bleach":1,"naruto":1,"megaman":1,"streetfighter":1,"starfox":1,
         "talesof":1,"earthbound":1,"donkeykong":1,"wario":1,"yoshi":1,
         "dragonball":1,"finalfantasy":1,"kidicarus":1,"pokemon":1,"metroid":1,
         "misc":1,"fzero":1,"fireemblem":1,"bomberman":1,"castlevania":1,
         "chibirobo":1,"pacman":1,"goldensun":1,"gameandwatch":1,"onepiece":1,
         "rayman":1
      };

      public static function isStockClassicUniverse(slug:String) : Boolean
      {
         return Boolean(slug) && STOCK_UNIVERSE[slug] == 1;
      }

      /** Shared named universes: expansions/classic_universes.json (writable nativePath). */
      public static function classicUniversesFile() : File
      {
         var app:File = File.applicationDirectory.resolvePath("expansions/classic_universes.json");
         try
         {
            return new File(app.nativePath);
         }
         catch(err:*)
         {
         }
         var writable:File = ExpansionCssSidecars.writableFile(app);
         return writable ? writable : app;
      }

      /** slug -> { name, stages:Array } */
      public static function readClassicUniverseRegistry() : Object
      {
         var file:File = classicUniversesFile();
         var stream:FileStream = null;
         var text:String = null;
         var raw:Object = null;
         var out:Object = {};
         var k:String = null;
         var entry:Object = null;
         var stages:* = null;
         if(!file || !file.exists)
         {
            return out;
         }
         try
         {
            stream = new FileStream();
            stream.open(file,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            raw = JSON.parse(text) as Object;
         }
         catch(err:*)
         {
            return out;
         }
         if(!raw)
         {
            return out;
         }
         for(k in raw)
         {
            if(!k || isStockClassicUniverse(k))
            {
               continue;
            }
            entry = raw[k] as Object;
            if(!entry)
            {
               continue;
            }
            stages = entry["stages"];
            out[k] = {
               "name": entry["name"] != null ? String(entry["name"]) : k,
               "stages": classicModeListToCsv(stages) != null ? classicModeListToCsv(stages).split(",") : []
            };
         }
         return out;
      }

      private static var s_lastClassicUniversesJson:String = null;

      public static function writeClassicUniverseRegistry(reg:Object) : Boolean
      {
         var file:File = classicUniversesFile();
         var stream:FileStream = null;
         var disk:Object = {};
         var k:String = null;
         var entry:Object = null;
         var stages:Array = null;
         var parent:File = null;
         var payload:String = null;
         if(!reg)
         {
            reg = {};
         }
         for(k in reg)
         {
            if(isStockClassicUniverse(k))
            {
               continue;
            }
            entry = reg[k] as Object;
            if(!entry)
            {
               continue;
            }
            stages = entry["stages"] is Array ? entry["stages"] as Array : [];
            disk[k] = {
               "name": entry["name"] != null ? String(entry["name"]) : k,
               "stages": stages
            };
         }
         payload = JSON.stringify(disk);
         if(s_lastClassicUniversesJson == null && file && file.exists)
         {
            try
            {
               stream = new FileStream();
               stream.open(file,FileMode.READ);
               s_lastClassicUniversesJson = stream.readUTFBytes(stream.bytesAvailable);
               stream.close();
            }
            catch(readErr:*)
            {
               s_lastClassicUniversesJson = null;
            }
         }
         if(s_lastClassicUniversesJson === payload && file && file.exists)
         {
            return true;
         }
         try
         {
            parent = file.parent;
            if(Boolean(parent) && !parent.exists)
            {
               parent.createDirectory();
            }
            stream = new FileStream();
            stream.open(file,FileMode.WRITE);
            stream.writeUTFBytes(payload);
            stream.close();
            s_lastClassicUniversesJson = payload;
            ExpansionResourceLog.rmLog("[xp_classic] universes write ok=1 n=" + countKeys(disk)
               + " path=" + (file ? file.nativePath : "?"));
            return true;
         }
         catch(err:*)
         {
            ExpansionResourceLog.rmLog("[xp_classic] universes write fail: " + err
               + " path=" + (file ? file.nativePath : "?"));
         }
         return false;
      }

      private static function countKeys(obj:Object) : int
      {
         var n:int = 0;
         var k:String = null;
         if(!obj)
         {
            return 0;
         }
         for(k in obj)
         {
            n++;
         }
         return n;
      }

      public static function slugifyUniverseName(displayName:String) : String
      {
         var s:String = String(displayName || "").toLowerCase().replace(/[^a-z0-9]+/g,"_");
         s = s.replace(/^_+|_+$/g,"");
         if(!s || s.length == 0)
         {
            s = "universe";
         }
         return s;
      }

      public static function uniqueUniverseSlug(displayName:String, reg:Object = null) : String
      {
         var base:String = slugifyUniverseName(displayName);
         var slug:String = base;
         var n:int = 2;
         if(!reg)
         {
            reg = readClassicUniverseRegistry();
         }
         while(reg[slug])
         {
            slug = base + "_" + n;
            n++;
         }
         return slug;
      }

      /** Create/update a named universe; returns slug. */
      public static function upsertClassicUniverse(slug:String, displayName:String, stagesCsv:String) : String
      {
         var reg:Object = readClassicUniverseRegistry();
         var stages:Array = [];
         var csv:String = stagesCsv != null ? String(stagesCsv) : "";
         var name:String = null;
         var existing:Object = null;
         if(!slug || slug.length == 0)
         {
            slug = uniqueUniverseSlug(displayName,reg);
         }
         if(isStockClassicUniverse(slug))
         {
            return slug;
         }
         if(csv.length > 0)
         {
            stages = csv.split(",");
         }
         existing = reg[slug] as Object;
         name = displayName && displayName.length > 0 ? displayName : slug;
         /* Keep a human name when recover passes the slug again. */
         if(Boolean(existing) && existing["name"] != null && String(existing["name"]).length > 0
            && (!displayName || displayName == slug))
         {
            name = String(existing["name"]);
         }
         reg[slug] = {"name":name, "stages":stages};
         writeClassicUniverseRegistry(reg);
         return slug;
      }

      /** Drop a named custom universe from the registry (stock keys ignored). */
      public static function deleteClassicUniverse(slug:String) : Boolean
      {
         var reg:Object = null;
         if(!slug || isStockClassicUniverse(slug))
         {
            return false;
         }
         reg = readClassicUniverseRegistry();
         if(!reg || !reg[slug])
         {
            return false;
         }
         delete reg[slug];
         return writeClassicUniverseRegistry(reg);
      }

      private static function loadClassicUniversesInto(stagesList:Object) : void
      {
         var reg:Object = readClassicUniverseRegistry();
         var k:String = null;
         var entry:Object = null;
         var stages:Array = null;
         var n:int = 0;
         for(k in reg)
         {
            entry = reg[k] as Object;
            if(!entry)
            {
               continue;
            }
            stages = entry["stages"] as Array;
            if(stages && stages.length > 0)
            {
               stagesList[k] = stages.join(",");
            }
            else if(!stagesList[k])
            {
               stagesList[k] = "";
            }
            n++;
         }
         ExpansionResourceLog.rmLog("[xp_classic] universes n=" + n + " via=universes");
      }

      private static function mergeStageClassicUniverses(stagesList:Object) : void
      {
         var root:File = null;
         var listing:Array = null;
         var i:int = 0;
         var folder:File = null;
         var infoFile:File = null;
         var stream:FileStream = null;
         var text:String = null;
         var raw:Object = null;
         var key:String = null;
         var stageId:String = null;
         var csv:String = null;
         var parts:Array = null;
         var reg:Object = null;
         var regDirty:Boolean = false;
         var entry:Object = null;
         try
         {
            root = File.applicationDirectory.resolvePath("expansions/stages");
            if(!root || !root.exists || !root.isDirectory)
            {
               return;
            }
            listing = root.getDirectoryListing();
            reg = readClassicUniverseRegistry();
            i = 0;
            while(i < listing.length)
            {
               folder = listing[i] as File;
               i++;
               if(!folder || !folder.isDirectory)
               {
                  continue;
               }
               infoFile = folder.resolvePath("info.json");
               if(!infoFile.exists)
               {
                  continue;
               }
               try
               {
                  stream = new FileStream();
                  stream.open(infoFile,FileMode.READ);
                  text = stream.readUTFBytes(stream.bytesAvailable);
                  stream.close();
                  raw = JSON.parse(text) as Object;
               }
               catch(parseErr:*)
               {
                  raw = null;
               }
               if(!raw || raw["classicUniverse"] == null)
               {
                  continue;
               }
               key = String(raw["classicUniverse"]).replace(/^\s+|\s+$/g,"");
               if(!key)
               {
                  continue;
               }
               stageId = raw["id"] != null ? String(raw["id"]) : folder.name.replace(/[^a-zA-Z0-9_]/g,"_");
               if(!stageId)
               {
                  continue;
               }
               csv = stagesList[key] != null ? String(stagesList[key]) : "";
               parts = csv.length > 0 ? csv.split(",") : [];
               if(parts.indexOf(stageId) < 0)
               {
                  parts.push(stageId);
                  stagesList[key] = parts.join(",");
                  ExpansionResourceLog.rmLog("[xp_classic] stage=" + stageId + " universe=" + key + " via=stage-universe");
               }
               if(reg[key])
               {
                  entry = reg[key] as Object;
                  if(entry && entry["stages"] is Array && (entry["stages"] as Array).indexOf(stageId) < 0)
                  {
                     (entry["stages"] as Array).push(stageId);
                     regDirty = true;
                  }
               }
            }
            if(regDirty)
            {
               writeClassicUniverseRegistry(reg);
            }
         }
         catch(err:*)
         {
            ExpansionResourceLog.step("mergeStageClassicUniverses",err as Error);
         }
      }

      public static function isNamedClassicUniverse(slug:String) : Boolean
      {
         var reg:Object = null;
         if(!slug)
         {
            return false;
         }
         reg = readClassicUniverseRegistry();
         return reg[slug] != null;
      }

      /** Sorted vanilla character ids already in seriesList (no xp / expansion folders). */
      private static function vanillaCharacterIds(seriesList:Object) : Array
      {
         var keys:Array = [];
         var k:String = null;
         for(k in seriesList)
         {
            if(Boolean(k) && k != "xp" && !isExpansionStatsName(k))
            {
               keys.push(k);
            }
         }
         keys.sort();
         return keys;
      }

      /** Unique vanilla stage ids from stagesList values. */
      private static function vanillaStageIds(stagesList:Object) : Array
      {
         var out:Array = [];
         var seen:Object = {};
         var k:String = null;
         var parts:Array = null;
         var i:int = 0;
         var id:String = null;
         for(k in stagesList)
         {
            if(!stagesList[k])
            {
               continue;
            }
            parts = String(stagesList[k]).split(",");
            i = 0;
            while(i < parts.length)
            {
               id = String(parts[i]).replace(/^\s+|\s+$/g,"");
               i++;
               if(id.length > 0 && !seen[id])
               {
                  seen[id] = true;
                  out.push(id);
               }
            }
         }
         out.sort();
         return out;
      }

      private static function hashNameSeed(s:String) : uint
      {
         var h:uint = 2166136261;
         var i:int = 0;
         if(!s)
         {
            return 1;
         }
         i = 0;
         while(i < s.length)
         {
            h = (h ^ s.charCodeAt(i)) * 16777619;
            i++;
         }
         return h == 0 ? 1 : h;
      }

      /** Hash-picked partners per expansion (small pool). */
      private static const DEFAULT_PARTNER_POOL_LEN:int = 2;

      /** Sorted vanilla universe keys from stagesList (skip empty / expansion ids). */
      private static function vanillaUniverseKeys(stagesList:Object) : Array
      {
         var keys:Array = [];
         var k:String = null;
         for(k in stagesList)
         {
            if(Boolean(k) && k != "xp" && !isExpansionStatsName(k) && Boolean(stagesList[k]) && String(stagesList[k]).length > 0)
            {
               keys.push(k);
            }
         }
         keys.sort();
         return keys;
      }

      /**
       * Hash-stable: 2 partners + point at one vanilla universe (no custom pack-id series).
       */
      private static function buildNameClassicRoute(displayName:String, folderId:String, seriesList:Object, teammateList:Object, stagesList:Object) : Object
      {
         var chars:Array = vanillaCharacterIds(seriesList);
         var universes:Array = vanillaUniverseKeys(stagesList);
         var needle:String = String(displayName || folderId || "").toLowerCase().replace(/[^a-z0-9]/g,"");
         var i:int = 0;
         var id:String = null;
         var teammates:String = null;
         var stageCsv:String = null;
         var seed:uint = 0;
         var pick:Array = null;
         var n:int = 0;
         var idx:int = 0;
         var seedKey:String = needle.length > 0 ? needle : folderId;
         var templateUniverse:String = null;
         if(chars.length == 0)
         {
            chars = ["mario","kirby","link","pikachu","sonic","fox"];
         }
         if(universes.length == 0)
         {
            universes = ["misc","mario","zelda"];
         }
         seed = hashNameSeed(seedKey);
         n = DEFAULT_PARTNER_POOL_LEN;
         if(n > chars.length)
         {
            n = chars.length;
         }
         pick = [];
         i = 0;
         while(i < n)
         {
            idx = int((seed + i * 2654435761) % chars.length);
            id = String(chars[idx]);
            if(pick.indexOf(id) < 0)
            {
               pick.push(id);
            }
            else
            {
               pick.push(String(chars[(idx + 1 + i) % chars.length]));
            }
            i++;
         }
         teammates = pick.join(",");
         seed = hashNameSeed(seedKey + ":universe");
         idx = int(seed % universes.length);
         templateUniverse = String(universes[idx]);
         if(Boolean(stagesList[templateUniverse]))
         {
            stageCsv = String(stagesList[templateUniverse]);
         }
         else
         {
            stageCsv = "battlefield,smashville";
         }
         return {teammates:teammates, stages:stageCsv, series:templateUniverse, template:templateUniverse};
      }

      private static function readPackDisplayName(folder:File, statsName:String) : String
      {
         var infoFile:File = null;
         var stream:FileStream = null;
         var text:String = null;
         var raw:Object = null;
         var name:String = null;
         if(!folder)
         {
            return statsName;
         }
         infoFile = folder.resolvePath("info.json");
         if(!infoFile.exists)
         {
            return statsName;
         }
         try
         {
            stream = new FileStream();
            stream.open(infoFile,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            raw = JSON.parse(text) as Object;
            if(Boolean(raw) && raw["name"] != null)
            {
               name = String(raw["name"]).replace(/^\s+|\s+$/g,"");
            }
         }
         catch(err:*)
         {
            name = null;
         }
         return name && name.length > 0 ? name : statsName;
      }

      /** info.json classicMode for one expansions/character folder. */
      private static function mergeClassicInfoFolder(folder:File, seriesList:Object, teammateList:Object, seriesCharList:Object, stagesList:Object) : void
      {
         var infoFile:File = null;
         var stream:FileStream = null;
         var text:String = null;
         var raw:Object = null;
         var classic:Object = null;
         var statsName:String = null;
         var series:String = null;
         var teammates:String = null;
         var stages:String = null;
         var existingSeriesChars:String = null;
         var stageCount:int = 0;
         var displayName:String = null;
         var route:Object = null;
         if(!(Boolean(folder) && Boolean(folder.isDirectory)))
         {
            return;
         }
         statsName = folder.name.replace(/[^a-zA-Z0-9_]/g,"_");
         if(!statsName)
         {
            return;
         }
         infoFile = folder.resolvePath("info.json");
         if(!infoFile.exists)
         {
            return;
         }
         try
         {
            stream = new FileStream();
            stream.open(infoFile,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            raw = JSON.parse(text) as Object;
         }
         catch(parseErr:Error)
         {
            raw = null;
         }
         if(!raw)
         {
            return;
         }
         classic = raw["classicMode"] as Object;
         if(!classic)
         {
            return;
         }
         series = classic["series"] != null ? String(classic["series"]) : null;
         teammates = classicModeListToCsv(classic["teammates"]);
         stages = classicModeListToCsv(classic["stages"]);
         /* Non-stock series + stages = custom universe — restore pool + registry. */
         if(Boolean(series) && !isStockClassicUniverse(series) && Boolean(stages) && stages.length > 0)
         {
            stagesList[series] = stages;
            upsertClassicUniverse(series, series, stages);
         }
         else if(Boolean(series) && Boolean(stagesList[series]))
         {
            if((!stages || stages.length == 0))
            {
               stages = String(stagesList[series]);
            }
            else if((isNamedClassicUniverse(series) || !isStockClassicUniverse(series)) && Boolean(stages) && stages.length > 0)
            {
               stagesList[series] = stages;
            }
         }
         else if((series == statsName || isExpansionStatsName(series)) && Boolean(stages) && stages.length > 0)
         {
            series = statsName;
            stagesList[statsName] = stages;
         }
         else if(!series || series.length == 0 || series == statsName || isExpansionStatsName(series) || !stagesList[series])
         {
            displayName = raw["name"] != null ? String(raw["name"]) : statsName;
            route = buildNameClassicRoute(displayName,statsName,seriesList,teammateList,stagesList);
            series = String(route.series);
            if(!stages || stages.length == 0)
            {
               stages = String(route.stages);
            }
         }
         if(!teammates || teammates.length == 0)
         {
            displayName = raw["name"] != null ? String(raw["name"]) : statsName;
            if(!route)
            {
               route = buildNameClassicRoute(displayName,statsName,seriesList,teammateList,stagesList);
            }
            teammates = String(route.teammates);
         }
         if((!stages || stages.length == 0) && Boolean(series) && Boolean(stagesList[series]))
         {
            stages = String(stagesList[series]);
         }
         seriesList[statsName] = series;
         teammateList[statsName] = teammates;
         /* CSS and getNextStage use info.json id (kidnaruto), not the folder key (Kid_Naruto). */
         if(raw["id"] != null && String(raw["id"]).length > 0 && String(raw["id"]) != statsName)
         {
            seriesList[String(raw["id"])] = series;
            teammateList[String(raw["id"])] = teammates;
         }
         if(series == statsName && Boolean(stages) && stages.length > 0)
         {
            stagesList[statsName] = stages;
         };
         stageCount = stages && stages.length > 0 ? stages.split(",").length : 0;
         if(Boolean(classic["addToSeriesCharacters"]) && Boolean(seriesCharList))
         {
            existingSeriesChars = seriesCharList[series] != null ? String(seriesCharList[series]) : "";
            if(existingSeriesChars.indexOf(statsName) < 0)
            {
               seriesCharList[series] = existingSeriesChars.length > 0 ? existingSeriesChars + "," + statsName : statsName;
            }
         }
         if(!s_classicMergeQuiet)
         {
            ExpansionResourceLog.rmLog("[xp_classic] id=" + statsName + " series=" + series
               + " teammates=" + teammates + " stages=" + (stages != null ? stages : "")
               + " nT=" + teammates.split(",").length + " nS=" + stageCount + " via=info");
         }
      }

      private static function classicModeListToCsv(value:*) : String
      {
         var arr:Array = null;
         var i:int = 0;
         var parts:Array = null;
         var s:String = null;
         if(value == null)
         {
            return null;
         }
         if(value is Array)
         {
            arr = value as Array;
            parts = [];
            i = 0;
            while(i < arr.length)
            {
               s = String(arr[i]).replace(/^\s+|\s+$/g,"");
               if(s.length > 0)
               {
                  parts.push(s);
               }
               i++;
            }
            return parts.length > 0 ? parts.join(",") : null;
         }
         s = String(value).replace(/^\s+|\s+$/g,"");
         return s.length > 0 ? s : null;
      }

      /** Expansion folders with no classicMode get a name-based vanilla cast route (and write info.json). */
      private static function fillMissingClassicDefaults(listing:Array, seriesList:Object, teammateList:Object, stagesList:Object) : void
      {
         var i:int = 0;
         var folder:File = null;
         var statsName:String = null;
         var displayName:String = null;
         var route:Object = null;
         var teammates:String = null;
         var stages:String = null;
         var stageCount:int = 0;
         var wrote:Boolean = false;
         if(!listing)
         {
            return;
         }
         i = 0;
         while(i < listing.length)
         {
            folder = listing[i] as File;
            if(Boolean(folder) && Boolean(folder.isDirectory))
            {
               statsName = folder.name.replace(/[^a-zA-Z0-9_]/g,"_");
               if(Boolean(statsName) && seriesList[statsName] == null)
               {
                  displayName = readPackDisplayName(folder,statsName);
                  route = buildNameClassicRoute(displayName,statsName,seriesList,teammateList,stagesList);
                  teammates = String(route.teammates);
                  stages = String(route.stages);
                  seriesList[statsName] = String(route.series);
                  teammateList[statsName] = teammates;
                  stageCount = stages && stages.length > 0 ? stages.split(",").length : 0;
                  wrote = writeClassicModeInfo(folder,statsName,String(route.series),teammates,stages);
                  ExpansionResourceLog.rmLog("[xp_classic] id=" + statsName + " series=" + route.series + " teammates=" + teammates.split(",").length + " stages=" + stageCount + " via=" + (wrote ? "name-write" : "name"));
               }
               else if(Boolean(statsName))
               {
                  /* classicMode present but empty partners/stages — fill pools on disk. */
                  fillEmptyClassicStagesOnDisk(folder,statsName,seriesList,teammateList,stagesList);
               }
            }
            i++;
         }
      }

      /** Persist classicMode: vanilla series + partners (+ stages mirror for JUMP). */
      private static function writeClassicModeInfo(folder:File, statsName:String, series:String, teammates:String, stages:String) : Boolean
      {
         var infoFile:File = null;
         var stream:FileStream = null;
         var text:String = null;
         var raw:Object = null;
         var writable:File = null;
         if(!folder || !statsName)
         {
            return false;
         }
         infoFile = folder.resolvePath("info.json");
         if(!infoFile.exists)
         {
            return false;
         }
         try
         {
            stream = new FileStream();
            stream.open(infoFile,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            raw = JSON.parse(text) as Object;
         }
         catch(readErr:*)
         {
            return false;
         }
         if(!raw)
         {
            raw = {"id":statsName,"name":statsName};
         }
         if(raw["classicMode"] is Object)
         {
            return false;
         }
         raw["classicMode"] = {
            "series":series && series.length > 0 ? series : "misc",
            "teammates":teammates ? teammates.split(",") : [],
            "stages":stages ? stages.split(",") : []
         };
         try
         {
            writable = ExpansionCssSidecars.writableFile(infoFile);
            if(!writable)
            {
               writable = infoFile;
            }
            stream = new FileStream();
            stream.open(writable,FileMode.WRITE);
            stream.writeUTFBytes(JSON.stringify(raw));
            stream.close();
            return true;
         }
         catch(writeErr:*)
         {
            ExpansionResourceLog.rmLog("[xp_classic] write fail id=" + statsName + " err=" + writeErr);
         }
         return false;
      }

      private static function fillEmptyClassicStagesOnDisk(folder:File, statsName:String, seriesList:Object, teammateList:Object, stagesList:Object) : void
      {
         var infoFile:File = null;
         var stream:FileStream = null;
         var text:String = null;
         var raw:Object = null;
         var classic:Object = null;
         var stagesCsv:String = null;
         var teammatesCsv:String = null;
         var route:Object = null;
         var displayName:String = null;
         var writable:File = null;
         var changed:Boolean = false;
         var seriesKey:String = null;
         var tmCount:int = 0;
         var stCount:int = 0;
         infoFile = folder.resolvePath("info.json");
         if(!infoFile.exists)
         {
            return;
         }
         try
         {
            stream = new FileStream();
            stream.open(infoFile,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            raw = JSON.parse(text) as Object;
         }
         catch(err:*)
         {
            return;
         }
         if(!raw)
         {
            return;
         }
         classic = raw["classicMode"] as Object;
         if(!classic)
         {
            return;
         }
         stagesCsv = classicModeListToCsv(classic["stages"]);
         teammatesCsv = classicModeListToCsv(classic["teammates"]);
         tmCount = teammatesCsv && teammatesCsv.length > 0 ? teammatesCsv.split(",").length : 0;
         stCount = stagesCsv && stagesCsv.length > 0 ? stagesCsv.split(",").length : 0;
         if(tmCount > 0 && stCount > 0)
         {
            return;
         }
         displayName = raw["name"] != null ? String(raw["name"]) : statsName;
         route = buildNameClassicRoute(displayName,statsName,seriesList,teammateList,stagesList);
         seriesKey = String(route.series);
         if(!classic["series"] || String(classic["series"]) == statsName || isExpansionStatsName(String(classic["series"])))
         {
            classic["series"] = seriesKey;
            seriesList[statsName] = seriesKey;
            changed = true;
         }
         if(tmCount == 0)
         {
            teammatesCsv = String(route.teammates);
            classic["teammates"] = teammatesCsv.split(",");
            teammateList[statsName] = teammatesCsv;
            changed = true;
         }
         if(stCount == 0)
         {
            stagesCsv = String(route.stages);
            classic["stages"] = stagesCsv.split(",");
            changed = true;
         }
         if(!changed)
         {
            return;
         }
         raw["classicMode"] = classic;
         try
         {
            writable = ExpansionCssSidecars.writableFile(infoFile);
            if(!writable)
            {
               writable = infoFile;
            }
            stream = new FileStream();
            stream.open(writable,FileMode.WRITE);
            stream.writeUTFBytes(JSON.stringify(raw));
            stream.close();
            ExpansionResourceLog.rmLog("[xp_classic] id=" + statsName + " teammates=" + classic["teammates"].length + " stages=" + classic["stages"].length + " via=info-fill-pools");
         }
         catch(writeErr:*)
         {
         }
      }

      /** Write portraits.classicMap y=-138 scale=1 when missing. */
      private static function ensureClassicMapPaDefaults(listing:Array) : void
      {
         var i:int = 0;
         var folder:File = null;
         var statsName:String = null;
         var infoFile:File = null;
         var stream:FileStream = null;
         var text:String = null;
         var raw:Object = null;
         var portraits:Object = null;
         var row:Object = null;
         var writable:File = null;
         if(!listing)
         {
            return;
         }
         i = 0;
         while(i < listing.length)
         {
            folder = listing[i] as File;
            i++;
            if(!(Boolean(folder) && Boolean(folder.isDirectory)))
            {
               continue;
            }
            statsName = folder.name.replace(/[^a-zA-Z0-9_]/g,"_");
            if(!statsName || statsName.indexOf("_ui_") == 0)
            {
               continue;
            }
            infoFile = folder.resolvePath("info.json");
            if(!infoFile.exists)
            {
               continue;
            }
            try
            {
               stream = new FileStream();
               stream.open(infoFile,FileMode.READ);
               text = stream.readUTFBytes(stream.bytesAvailable);
               stream.close();
               raw = JSON.parse(text) as Object;
            }
            catch(err:*)
            {
               continue;
            }
            if(!raw)
            {
               continue;
            }
            portraits = (raw["portraits"] is Object) ? (raw["portraits"] as Object) : {};
            row = portraits["classicMap"] as Object;
            if(Boolean(row) && row["y"] != null && row["scale"] != null)
            {
               continue;
            }
            portraits["classicMap"] = {
               "x":row && row["x"] != null ? Number(row["x"]) : ExpansionPortraitLayout.DEFAULT_MAP_X,
               "y":row && row["y"] != null ? Number(row["y"]) : ExpansionPortraitLayout.DEFAULT_MAP_Y,
               "scale":row && row["scale"] != null && Number(row["scale"]) > 0 ? Number(row["scale"]) : ExpansionPortraitLayout.DEFAULT_MAP_SCALE
            };
            raw["portraits"] = portraits;
            try
            {
               writable = ExpansionCssSidecars.writableFile(infoFile);
               if(!writable)
               {
                  writable = infoFile;
               }
               stream = new FileStream();
               stream.open(writable,FileMode.WRITE);
               stream.writeUTFBytes(JSON.stringify(raw));
               stream.close();
               ExpansionResourceLog.rmLog("[xp_classic] id=" + statsName + " via=map-pa-default");
            }
            catch(writeErr:*)
            {
            }
         }
      }

      public static function queuePlayerCharacterResource(setting:Object, randIndex:int = -1) : void
      {
         var statsName:String = null;
         var resId:String = null;
         if(!setting || setting.exist === false || setting.character == null)
         {
            return;
         }
         if(setting.character == "xp")
         {
            if(Boolean(isNaN(setting.expansion)) || setting.expansion < 0)
            {
               setting.expansion = 0;
            }
            setActiveXpExpansion(setting.expansion);
            statsName = Stats.resolveExpansionStatsName(setting.expansion);
            if(!statsName)
            {
               GameLog.write("[ResourceManager] Could not resolve expansion stats for slot " + setting.expansion);
               return;
            }
            resId = getResourceIdForCharacter(statsName);
            if(Boolean(resId))
            {
               ResourceManager.queueResources([resId]);
            }
            return;
         }
         if(setting.character == "random")
         {
            if(Boolean(randIndex >= 0 && Main.RandCharList) && Boolean(randIndex < Main.RandCharList.length) && Boolean(Main.RandCharList[randIndex]))
            {
               ResourceManager.queueResources([Main.RandCharList[randIndex].StatsName]);
            }
            return;
         }
         ExpansionRosterIndex.ensureRegistered(String(setting.character));
         resId = getResourceIdForCharacter(String(setting.character));
         ResourceManager.queueResources([Boolean(resId) ? resId : setting.character]);
      }

      public static function registerLoadedResource(res:Resource) : void
      {
         if(!res || !res.Loaded || !res.ID)
         {
            return;
         }
         if(!ResourceManager.resourcesHash[res.ID])
         {
            ResourceManager.resourcesHash[res.ID] = res;
            ResourceManager.resources.push(res);
            ResourceManager.cacheLibrary(res);
            ModHost.runHook(ModHooks.RESOURCE_LOADED,{
               "id":res.ID,
               "resource":res
            });
         }
         // Same door as ResourceManager.handleLoaded: CSS ensure must run
         // validateResource so Stats.writeStats lands before match. Stock CHARACTER
         // too — unloadResource calls Stats.clearStats, and a second CSS reload
         // via ensureResourcesLoaded never hit handleLoaded.
         if(!ResourceManager.validateResource(res))
         {
            GameLog.write("[ResourceManager] registerLoaded validate fail id=" + res.ID + " type=" + res.Type);
         }
         else if(res.Type == Resource.CHARACTER || res.Type == Resource.CHARACTER_EXPANSION)
         {
            GameLog.write("[ResourceManager] registerLoaded validate ok id=" + res.ID + " type=" + res.Type);
         }
      }

      public static function checkMissingEmptyFrameOnes() : void
      {
         var i:int = 0;
         while(Boolean(MenuController.debugConsole) && Boolean(!Main.preloader) && i < ResourceManager.resources.length)
         {
            if(ResourceManager.resources[i].numChildren > 0)
            {
               MenuController.debugConsole.alert("Warning! Loaded resource " + ResourceManager.resources[i].ID + " contains contents on the timeline on frame 1. Must always insert a blank frame first at the root of an SSF2 resource SWF to prevent MovieClip content from potentially playing in the background and causing desyncs!");
            }
            i++;
         }
      }

      public static function setActiveXpExpansion(expansionID:Number) : void
      {
         if(!isNaN(expansionID) && expansionID >= 0)
         {
            ResourceManager.m_activeXpExpansion = int(expansionID);
         }
      }

      public static function get ActiveXpExpansion() : int
      {
         return ResourceManager.m_activeXpExpansion;
      }

      public static function expansionHasTargetTest(statsName:String) : Boolean
      {
         var stageId:String = null;
         var res:Resource = null;
         var mappings_original:Object = null;
         if(!statsName)
         {
            return false;
         }
         stageId = "targettest_" + statsName;
         res = ResourceManager.getResourceByID(stageId);
         if(!res)
         {
            return false;
         }
         try
         {
            mappings_original = ResourceManager.getResourceByID("mappings").getProp("metadata_original");
         }
         catch(e:Error)
         {
            mappings_original = null;
         }
         if(!mappings_original || !mappings_original.stage || !mappings_original.stage[stageId])
         {
            return false;
         }
         if(Boolean(res.EncryptedFileName))
         {
            return true;
         }
         if(Boolean(res.FileName))
         {
            return true;
         }
         return false;
      }

      public static function anyExpansionHasTargetTest() : Boolean
      {
         var i:int = 0;
         var statsName:String = null;
         i = 0;
         while(i < ResourceManager.m_expansionData.length)
         {
            statsName = Stats.resolveExpansionStatsName(i);
            if(Boolean(statsName) && expansionHasTargetTest(statsName))
            {
               return true;
            }
            i++;
         }
         return false;
      }

      public static function getNextExpansionWithTargetTest(idNumber:Number) : Number
      {
         var start:int = 0;
         var next:Number = NaN;
         var guard:int = 0;
         if(ResourceManager.m_expansionData.length <= 0)
         {
            return 0;
         }
         start = int(idNumber);
         next = idNumber;
         guard = 0;
         while(guard < ResourceManager.m_expansionData.length)
         {
            next = ResourceManager.getNextExpansionCharacter(next);
            if(expansionHasTargetTest(Stats.resolveExpansionStatsName(next)))
            {
               return next;
            }
            guard++;
         }
         return start;
      }

      public static function getPrevExpansionWithTargetTest(idNumber:Number) : Number
      {
         var start:int = 0;
         var prev:Number = NaN;
         var guard:int = 0;
         if(ResourceManager.m_expansionData.length <= 0)
         {
            return 0;
         }
         start = int(idNumber);
         prev = idNumber;
         guard = 0;
         while(guard < ResourceManager.m_expansionData.length)
         {
            prev = ResourceManager.getPrevExpansionCharacter(prev);
            if(expansionHasTargetTest(Stats.resolveExpansionStatsName(prev)))
            {
               return prev;
            }
            guard++;
         }
         return start;
      }

      public static function getFirstExpansionWithTargetTest() : Number
      {
         var i:int = 0;
         i = 0;
         while(i < ResourceManager.m_expansionData.length)
         {
            if(expansionHasTargetTest(Stats.resolveExpansionStatsName(i)))
            {
               return i;
            }
            i++;
         }
         return 0;
      }
   }
}
