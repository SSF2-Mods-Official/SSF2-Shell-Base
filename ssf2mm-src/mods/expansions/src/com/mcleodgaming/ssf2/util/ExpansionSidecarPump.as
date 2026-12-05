package com.mcleodgaming.ssf2.util
{
   import com.mcleodgaming.ssf2.modhost.*;
   import flash.events.Event;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;
   import flash.utils.getTimer;
   import flash.utils.setTimeout;
   import ssf2mm.shared.EngineRefs;

   /**
    * Caps sync expansion sidecar FileStream work to one job per ENTER_FRAME so boot
    * never leaves the AIR window Not Responding while loading costumes / announcer / icons.
    */
   public class ExpansionSidecarPump
   {
      /** Hard cap: one FileStream-heavy job per frame. Budget alone still lets a long job hang the UI. */
      private static const MAX_PER_FRAME:int = 1;

      private static var s_queue:Array = [];
      private static var s_pendingByStats:Object = {};
      private static var s_listening:Boolean = false;
      private static var s_armPending:Boolean = false;
      /** False until Disclaimer/Title so first FileStream cannot Not Respond the boot paint. */
      private static var s_menuReleased:Boolean = false;
      private static var s_startedAt:int = 0;
      private static var s_done:int = 0;
      private static var s_appendDirty:Boolean = false;

      public static function enqueueBind(statsName:String, resourceId:String, stockFile:File, paFile:File, costumesFile:File, settingsFile:File, announcerFile:File) : void
      {
         var job:Object = null;
         if(!statsName)
         {
            return;
         }
         job = s_pendingByStats[statsName] as Object;
         if(!job)
         {
            job = {
               "kind":"bind",
               "statsName":statsName,
               "resourceId":resourceId,
               "stockFile":stockFile,
               "paFile":paFile,
               "costumesFile":costumesFile,
               "settingsFile":settingsFile,
               "announcerFile":announcerFile
            };
            s_pendingByStats[statsName] = job;
            s_queue.push(job);
         }
         else
         {
            if(Boolean(stockFile))
            {
               job.stockFile = stockFile;
            }
            if(Boolean(paFile))
            {
               job.paFile = paFile;
            }
            if(Boolean(costumesFile))
            {
               job.costumesFile = costumesFile;
            }
            if(Boolean(settingsFile))
            {
               job.settingsFile = settingsFile;
            }
            if(Boolean(announcerFile))
            {
               job.announcerFile = announcerFile;
            }
            if(Boolean(resourceId))
            {
               job.resourceId = resourceId;
            }
         }
         if(s_menuReleased)
         {
            arm();
         }
      }

      /** Disk folder from loadRealExpansionCostumesSidecars — no FileStream on the caller. */
      public static function enqueueFolder(folder:File) : void
      {
         if(!folder || !folder.exists || !folder.isDirectory)
         {
            return;
         }
         s_queue.push({
            "kind":"folder",
            "folder":folder
         });
         if(s_menuReleased)
         {
            arm();
         }
      }

      public static function enqueueSeriesIcon(statsName:String, file:File, folder:File = null) : void
      {
         if(!statsName || !file)
         {
            return;
         }
         s_queue.push({
            "kind":"icon",
            "statsName":statsName,
            "iconFile":file,
            "folder":folder
         });
         if(s_menuReleased)
         {
            arm();
         }
      }

      /** Call from first MENU_SHOW (Disclaimer/Title) so boot paint stays Responding. */
      public static function releaseAfterMenu() : void
      {
         if(s_menuReleased)
         {
            return;
         }
         s_menuReleased = true;
         try
         {
            GameLog.write("[sidecar_pump] release after menu n=" + s_queue.length);
         }
         catch(logErr:*)
         {
         }
         // Classic merge starts on Classic/All-Star MENU_SHOW only (not Disclaimer).
         if(s_queue.length > 0)
         {
            arm();
         }
      }

      /** CSS / select needs costumes now — load this one pack sync. */
      public static function ensureExpansionCostumesLoaded(statsName:String) : Boolean
      {
         var job:Object = null;
         var file:File = null;
         var resId:String = null;
         if(!statsName)
         {
            return false;
         }
         if(Boolean(ResourceManager.m_expansionCostumeData[statsName]))
         {
            return true;
         }
         job = s_pendingByStats[statsName] as Object;
         if(Boolean(job) && Boolean(job.costumesFile))
         {
            file = job.costumesFile as File;
         }
         if(!file)
         {
            resId = ResourceManager.m_expansionStatsToResourceId[statsName] != null
               ? String(ResourceManager.m_expansionStatsToResourceId[statsName])
               : statsName;
            file = ResourceManager.m_pendingExpansionCostumesFile[resId] as File;
            if(!file)
            {
               file = ResourceManager.m_pendingExpansionCostumesFile[statsName] as File;
            }
         }
         if(!file || !file.exists)
         {
            try
            {
               ExpansionCostumeResources.ensureLoadedForPack(statsName);
            }
            catch(ensErr:*)
            {
            }
            return Boolean(ResourceManager.m_expansionCostumeData[statsName]);
         }
         try
         {
            GameLog.write("[sidecar_pump] ensure id=" + statsName);
         }
         catch(logErr:*)
         {
         }
         ExpansionCostumeResources.loadExpansionCostumesJson(statsName,file);
         if(Boolean(job))
         {
            job.costumesFile = null;
         }
         s_appendDirty = true;
         flushAppendIfDirty();
         return Boolean(ResourceManager.m_expansionCostumeData[statsName]);
      }

      public static function pendingCount() : int
      {
         return s_queue.length;
      }

      private static function arm() : void
      {
         var root:* = undefined;
         if(s_listening || s_armPending)
         {
            return;
         }
         root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
         if(!root)
         {
            // Never drain on the caller — that recreated the boot freeze when Root lagged.
            s_armPending = true;
            setTimeout(function():void
            {
               s_armPending = false;
               arm();
            },16);
            return;
         }
         if(s_startedAt == 0)
         {
            s_startedAt = getTimer();
            try
            {
               GameLog.write("[sidecar_pump] start n=" + s_queue.length);
            }
            catch(logErr:*)
            {
            }
         }
         root.addEventListener(Event.ENTER_FRAME, onFrame, false, 0, true);
         s_listening = true;
      }

      private static function disarm() : void
      {
         var root:* = undefined;
         if(!s_listening)
         {
            return;
         }
         root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
         if(root)
         {
            root.removeEventListener(Event.ENTER_FRAME, onFrame);
         }
         s_listening = false;
      }

      private static function onFrame(e:Event) : void
      {
         if(!s_startedAt)
         {
            s_startedAt = getTimer();
            try
            {
               GameLog.write("[sidecar_pump] start n=" + s_queue.length);
            }
            catch(logErr:*)
            {
            }
         }
         drainFrame();
         if(s_queue.length == 0)
         {
            finishIfIdle();
         }
      }

      private static function drainFrame() : void
      {
         var t0:int = getTimer();
         var did:int = 0;
         var job:Object = null;
         while(s_queue.length > 0 && did < MAX_PER_FRAME)
         {
            job = s_queue.shift() as Object;
            if(!job)
            {
               continue;
            }
            runJob(job);
            did++;
            s_done++;
         }
         if(did > 0)
         {
            try
            {
               GameLog.write("[sidecar_pump] tick did=" + did + " left=" + s_queue.length + " ms=" + (getTimer() - s_startedAt) + " frameMs=" + (getTimer() - t0));
            }
            catch(logErr:*)
            {
            }
         }
         if(s_appendDirty && (s_queue.length == 0 || (s_done % 8) == 0))
         {
            flushAppendIfDirty();
         }
      }

      private static function runJob(job:Object) : void
      {
         var statsName:String = null;
         var folder:File = null;
         if(job.kind == "folder")
         {
            runFolderJob(job.folder as File);
            return;
         }
         if(job.kind == "icon")
         {
            statsName = String(job.statsName || "");
            folder = job.folder as File;
            try
            {
               if(Boolean(folder))
               {
                  ExpansionCssSidecars.applyCssMetaToStats(statsName,folder);
               }
               ExpansionCssSidecars.loadRosterSeriesIconSvg(statsName, job.iconFile as File);
               decodeSeriesIconIfNeeded(statsName);
               GameLog.write("[sidecar_pump] icon id=" + statsName);
            }
            catch(iconErr:*)
            {
            }
            return;
         }
         statsName = String(job.statsName || "");
         if(Boolean(job.stockFile))
         {
            ExpansionCharacterPacks.loadExpansionPng(statsName, job.stockFile as File, false);
         }
         if(Boolean(job.paFile))
         {
            ExpansionCharacterPacks.loadExpansionPng(statsName, job.paFile as File, true);
         }
         if(Boolean(job.costumesFile))
         {
            ExpansionCostumeResources.loadExpansionCostumesJson(statsName, job.costumesFile as File);
            s_appendDirty = true;
         }
         if(Boolean(job.settingsFile))
         {
            ExpansionCharacterPacks.loadExpansionSettingsJson(statsName, job.settingsFile as File);
         }
         if(Boolean(job.announcerFile))
         {
            ExpansionAudioResources.loadExpansionAnnouncer(statsName, job.announcerFile as File);
            folder = (job.announcerFile as File) ? (job.announcerFile as File).parent : null;
            ExpansionAudioResources.aliasAnnouncer(statsName, String(job.resourceId || ""), folder);
         }
         if(Boolean(s_pendingByStats[statsName]) && s_pendingByStats[statsName] == job)
         {
            delete s_pendingByStats[statsName];
         }
      }

      private static function runFolderJob(folder:File) : void
      {
         var folderName:String = null;
         var packId:String = null;
         var costumesFile:File = null;
         var announcerFile:File = null;
         var infoFile:File = null;
         var infoStream:FileStream = null;
         var infoObj:Object = null;
         if(!folder || !folder.exists || !folder.isDirectory)
         {
            return;
         }
         folderName = folder.name.replace(/[^a-zA-Z0-9_]/g,"_");
         packId = folderName;
         try
         {
            infoFile = folder.resolvePath("info.json");
            if(infoFile.exists)
            {
               infoStream = new FileStream();
               infoStream.open(infoFile,FileMode.READ);
               infoObj = JSON.parse(infoStream.readUTFBytes(infoStream.bytesAvailable));
               infoStream.close();
               if(infoObj && infoObj.id)
               {
                  packId = String(infoObj.id).replace(/[^a-zA-Z0-9_]/g,"_");
               }
            }
         }
         catch(infoErr:*)
         {
            packId = folderName;
         }
         if(!packId)
         {
            packId = folderName;
         }
         costumesFile = folder.resolvePath("costumes.json");
         if(!costumesFile.exists)
         {
            costumesFile = folder.resolvePath("costumes.as");
         }
         if(costumesFile.exists)
         {
            ExpansionCostumeResources.loadExpansionCostumesJson(packId,costumesFile);
            if(folderName && folderName != packId)
            {
               ExpansionCostumeResources.loadExpansionCostumesJson(folderName,costumesFile);
            }
            s_appendDirty = true;
         }
         ExpansionLibraryResources.noteOldAssetsFile(folderName,folder.resolvePath("css_meta.json"));
         announcerFile = folder.resolvePath("announcer.mp3");
         if(announcerFile.exists)
         {
            ExpansionAudioResources.loadExpansionAnnouncer(folderName,announcerFile);
         }
         else
         {
            ExpansionAudioResources.ensurePackAnnouncer(folderName);
         }
         if(packId != folderName)
         {
            ExpansionAudioResources.aliasAnnouncer(folderName,packId,folder);
         }
      }

      private static function decodeSeriesIconIfNeeded(statsName:String) : void
      {
         var text:String = null;
         if(!statsName)
         {
            return;
         }
         if(Boolean(ResourceManager.m_rosterSeriesIconBlit[statsName]))
         {
            return;
         }
         text = String(ResourceManager.m_rosterSeriesIconSvg[statsName] || "");
         if(!text || !ExpansionPortraitResources.vectorIcon("hasEmbeddedImage",text))
         {
            return;
         }
         ExpansionPortraitResources.vectorIcon("decodeFirstImage",text,function(blit:Object):void
         {
            if(Boolean(blit))
            {
               ResourceManager.m_rosterSeriesIconBlit[statsName] = blit;
            }
         });
      }

      private static function flushAppendIfDirty() : void
      {
         if(!s_appendDirty)
         {
            return;
         }
         s_appendDirty = false;
         try
         {
            ExpansionCostumeResources.appendExpansionCostumes();
         }
         catch(appendErr:*)
         {
         }
      }

      private static function finishIfIdle() : void
      {
         var wall:int = 0;
         disarm();
         flushAppendIfDirty();
         wall = s_startedAt > 0 ? (getTimer() - s_startedAt) : 0;
         try
         {
            GameLog.write("[sidecar_pump] done n=" + s_done + " ms=" + wall);
         }
         catch(logErr:*)
         {
         }
         s_startedAt = 0;
         s_done = 0;
      }
   }
}
