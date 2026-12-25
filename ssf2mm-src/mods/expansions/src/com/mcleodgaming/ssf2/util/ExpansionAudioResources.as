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
   import flash.media.*;
   import flash.system.*;
   import flash.utils.ByteArray;
   import ssf2mm.shared.EngineRefs;

   public class ExpansionAudioResources
   {
      /** Shared fallback key — Chip CSS plays this when no pack announcer id. */
      public static const FALLBACK_SOUND_ID:String = "narrator_expansion";
      public static const FALLBACK_REL:String = "data/ssf2mm/templates/narrator_expansion.mp3";
      private static const FALLBACK_STATS:String = "__expansion_fallback__";
      private static var m_announcerPlayLogged:Object = {};
      private static var m_announcerPackName:String = "";
      private static var m_sfxPackName:String = "";
      private static var m_announcerDomains:Array = [];
      private static var m_sfxDomains:Array = [];
      private static var m_announcerMp3s:Object = {};
      private static var m_sfxMp3s:Object = {};
      private static var m_packLoaders:Array = [];
      private static var m_reloadSeq:int = 0;

      public static function getExpansionAnnouncerId(statsName:String) : String
      {
         if(Boolean(statsName) && Boolean(ResourceManager.m_expansionAnnouncerSound[statsName]))
         {
            return "narrator_" + statsName;
         }
         if(Boolean(statsName) && Boolean(ensureFallbackAnnouncer()))
         {
            return FALLBACK_SOUND_ID;
         }
         return null;
      }

      public static function tryGetExpansionAnnouncerSound(soundName:String) : Sound
      {
         var key:String = null;
         var sound:Sound = null;
         if(!soundName)
         {
            return null;
         }
         if(soundName == FALLBACK_SOUND_ID)
         {
            return ensureFallbackAnnouncer();
         }
         if(soundName.indexOf("narrator_") == 0)
         {
            key = soundName.substring(9);
            sound = soundForAnnouncerKey(key);
            if(Boolean(sound))
            {
               m_announcerPlayLogged[soundName] = true;
               return sound;
            }
            return tryGetFromPack(soundName, m_announcerMp3s, m_announcerDomains);
         }
         if(soundName.indexOf("taunt_") == 0)
         {
            key = soundName.substring(6);
            sound = soundForAnnouncerKey(key);
            m_announcerPlayLogged[soundName] = true;
            return sound;
         }
         if(isAnnouncerSoundName(soundName))
         {
            return tryGetFromPack(soundName, m_announcerMp3s, m_announcerDomains);
         }
         if(isSfxEligibleSoundName(soundName))
         {
            return tryGetFromPack(soundName, m_sfxMp3s, m_sfxDomains);
         }
         return null;
      }

      private static function isAnnouncerSoundName(soundName:String) : Boolean
      {
         return soundName.indexOf("narrator_") == 0
            || soundName == "ssf2_congratulations"
            || soundName == "ssf2_game_over"
            || soundName == "ssf2_wow_incredible";
      }

      private static function isSfxEligibleSoundName(soundName:String) : Boolean
      {
         if(!soundName)
         {
            return false;
         }
         if(isAnnouncerSoundName(soundName))
         {
            return false;
         }
         if(soundName.indexOf("taunt_") == 0 || soundName.indexOf("bgm_") == 0 || soundName.indexOf("Main_") == 0)
         {
            return false;
         }
         return true;
      }

      private static function tryGetFromPack(soundName:String, mp3s:Object, domains:Array) : Sound
      {
         var low:String = soundName.toLowerCase();
         if(mp3s && mp3s[low] is Sound)
         {
            return mp3s[low] as Sound;
         }
         if(domains)
         {
            for(var i:int = 0; i < domains.length; i++)
            {
               var dom:ApplicationDomain = domains[i] as ApplicationDomain;
               if(dom && dom.hasDefinition(soundName))
               {
                  try
                  {
                     var cls:Class = dom.getDefinition(soundName) as Class;
                     if(cls)
                     {
                        return new cls() as Sound;
                     }
                  }
                  catch(err:*)
                  {
                  }
               }
            }
         }
         return null;
      }

      public static function reloadAudioPacks() : void
      {
         var i:int;
         m_reloadSeq++;
         var seq:int = m_reloadSeq;
         var pending:Object = {"count": 0};
         for(i = 0; i < m_packLoaders.length; i++)
         {
            try
            {
               var oldLoader:Loader = m_packLoaders[i] as Loader;
               if(oldLoader)
               {
                  oldLoader.unloadAndStop(false);
               }
            }
            catch(unloadErr:*)
            {
            }
         }
         m_packLoaders = [];
         m_announcerDomains = [];
         m_sfxDomains = [];
         m_announcerMp3s = {};
         m_sfxMp3s = {};
         m_announcerPackName = "";
         m_sfxPackName = "";

         try
         {
            var f:File = File.applicationDirectory.resolvePath("expansions/state/boot.json");
            if(f && f.exists)
            {
               var s:FileStream = new FileStream();
               s.open(f, FileMode.READ);
               var raw:String = s.readUTFBytes(s.bytesAvailable);
               s.close();
               var obj:Object = JSON.parse(raw) || {};
               var ann:String = obj.announcerPack ? String(obj.announcerPack) : "";
               var sfx:String = obj.sfxPack ? String(obj.sfxPack) : "";
               if(ann && ann.toLowerCase() != "default")
               {
                  m_announcerPackName = ann;
               }
               if(sfx && sfx.toLowerCase() != "default")
               {
                  m_sfxPackName = sfx;
               }
            }
         }
         catch(bootErr:*)
         {
         }

         if(m_announcerPackName)
         {
            loadAudioPackFolder("expansions/announcer/" + m_announcerPackName, m_announcerDomains, m_announcerMp3s, seq, pending);
         }
         if(m_sfxPackName)
         {
            loadAudioPackFolder("expansions/sfx/" + m_sfxPackName, m_sfxDomains, m_sfxMp3s, seq, pending);
         }
         GameLog.write("[audio_packs] loaded announcer=" + (m_announcerPackName || "default") + " sfx=" + (m_sfxPackName || "default"));
         if(pending.count <= 0)
         {
            try
            {
               ModHost.emit("audio_packs.ready");
            }
            catch(readyErr:*)
            {
            }
         }
      }

      private static function loadAudioPackFolder(relDir:String, domainsOut:Array, mp3sOut:Object, seq:int, pending:Object) : void
      {
         try
         {
            var dir:File = File.applicationDirectory.resolvePath(relDir);
            if(!dir || !dir.exists || !dir.isDirectory)
            {
               return;
            }
            var entries:Array = dir.getDirectoryListing();
            for(var i:int = 0; i < entries.length; i++)
            {
               var file:File = entries[i] as File;
               if(!file || file.isDirectory)
               {
                  continue;
               }
               var name:String = file.name;
               var dot:int = name.lastIndexOf(".");
               if(dot <= 0)
               {
                  continue;
               }
               var stem:String = name.substring(0, dot);
               var ext:String = name.substring(dot + 1).toLowerCase();
               if(ext == "mp3")
               {
                  try
                  {
                     var ms:FileStream = new FileStream();
                     ms.open(file, FileMode.READ);
                     var mbytes:ByteArray = new ByteArray();
                     ms.readBytes(mbytes);
                     ms.close();
                     if(mbytes.length >= 4)
                     {
                        mbytes.position = 0;
                        var snd:Sound = new Sound();
                        snd.loadCompressedDataFromByteArray(mbytes, mbytes.length);
                        if(snd.length > 0)
                        {
                           mp3sOut[stem.toLowerCase()] = snd;
                        }
                     }
                  }
                  catch(mp3Err:*)
                  {
                  }
               }
               else if(ext == "swf" || ext == "ssf")
               {
                  try
                  {
                     var ss:FileStream = new FileStream();
                     ss.open(file, FileMode.READ);
                     var sbytes:ByteArray = new ByteArray();
                     ss.readBytes(sbytes);
                     ss.close();
                     if(sbytes.length >= 8)
                     {
                        // Unwrap zlib-compressed .ssf container to plain SWF bytes if needed
                        if(!(sbytes[0] == 0x46 && sbytes[1] == 0x57 && sbytes[2] == 0x53)
                           && !(sbytes[0] == 0x43 && sbytes[1] == 0x57 && sbytes[2] == 0x53)
                           && !(sbytes[0] == 0x5A && sbytes[1] == 0x57 && sbytes[2] == 0x53))
                        {
                           try { sbytes.uncompress(); } catch(uncErr:*) {}
                        }
                        sbytes.position = 0;
                        var loader:Loader = new Loader();
                        m_packLoaders.push(loader);
                        pending.count = pending.count + 1;
                        (function(ldr:Loader, outArr:Array):void
                        {
                           var finishOne:Function = function(ok:Boolean):void
                           {
                              if(seq != m_reloadSeq)
                              {
                                 return;
                              }
                              if(ok)
                              {
                                 try
                                 {
                                    if(ldr.contentLoaderInfo && ldr.contentLoaderInfo.applicationDomain)
                                    {
                                       outArr.push(ldr.contentLoaderInfo.applicationDomain);
                                    }
                                 }
                                 catch(domErr:*)
                                 {
                                 }
                              }
                              pending.count = pending.count - 1;
                              if(pending.count <= 0)
                              {
                                 try
                                 {
                                    ModHost.emit("audio_packs.ready");
                                 }
                                 catch(readyErr:*)
                                 {
                                 }
                              }
                           };
                           ldr.contentLoaderInfo.addEventListener(Event.COMPLETE, function(ev:Event):void
                           {
                              finishOne(true);
                           });
                           ldr.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function(ev:IOErrorEvent):void
                           {
                              finishOne(false);
                           });
                        })(loader, domainsOut);
                        var ctx:LoaderContext = new LoaderContext(false, new ApplicationDomain(null));
                        try
                        {
                           ctx["allowCodeImport"] = true;
                        }
                        catch(acErr:*)
                        {
                        }
                        loader.loadBytes(sbytes, ctx);
                     }
                  }
                  catch(swfErr:*)
                  {
                  }
               }
            }
         }
         catch(dirErr:*)
         {
         }
      }

      /** CSS asks for taunt_<roster id>. The mp3 is stored under the SWF stats name. */
      public static function aliasAnnouncer(statsName:String, resourceId:String, folder:File = null) : void
      {
         rememberAnnouncerId(statsName,resourceId);
         if(Boolean(folder))
         {
            rememberAnnouncerId(statsName,readPackId(folder));
         }
      }

      private static function rememberAnnouncerId(statsName:String, id:String) : void
      {
         var sound:Sound = null;
         var existing:Sound = null;
         var fallback:Sound = null;
         if(!statsName || !id || id == statsName)
         {
            return;
         }
         sound = ResourceManager.m_expansionAnnouncerSound[statsName] as Sound;
         if(!sound || ResourceManager.m_expansionAnnouncerSound[id] === sound)
         {
            return;
         }
         existing = ResourceManager.m_expansionAnnouncerSound[id] as Sound;
         fallback = ResourceManager.m_expansionAnnouncerSound[FALLBACK_STATS] as Sound;
         if(Boolean(existing) && existing !== fallback && sound === fallback)
         {
            return;
         }
         // Copy pack clip and shared narrator_expansion fallback onto the roster id CSS asks for.
         ResourceManager.m_expansionAnnouncerSound[id] = sound;
      }

      private static function readPackId(folder:File) : String
      {
         return ExpansionCssSidecars.readPackIdCached(folder);
      }

      private static function soundForAnnouncerKey(key:String) : Sound
      {
         var statsName:String = null;
         var sound:Sound = null;
         var pack:Sound = null;
         if(!key)
         {
            return null;
         }
         sound = ResourceManager.m_expansionAnnouncerSound[key] as Sound;
         if(Boolean(sound))
         {
            return sound;
         }
         for(statsName in ResourceManager.m_expansionStatsToResourceId)
         {
            if(String(ResourceManager.m_expansionStatsToResourceId[statsName]) != key)
            {
               continue;
            }
            pack = ResourceManager.m_expansionAnnouncerSound[statsName] as Sound;
            if(Boolean(pack))
            {
               ResourceManager.m_expansionAnnouncerSound[key] = pack;
               return pack;
            }
         }
         return null;
      }

      public static function tryLoadExpansionAnnouncerFromFolder(statsName:String, folder:File) : void
      {
         var announcerFile:File = null;
         if(!statsName || !folder || !folder.exists)
         {
            return;
         }
         announcerFile = folder.resolvePath("announcer.mp3");
         if(announcerFile.exists)
         {
            loadExpansionAnnouncer(statsName,announcerFile);
            return;
         }
         ensurePackAnnouncer(statsName);
      }

      /**
       * Pack has no announcer.mp3 — register the shared narrator_expansion clip under this statsName
       * so Classic / results `narrator_<id>` resolve.
       */
      public static function ensurePackAnnouncer(statsName:String) : void
      {
         var sound:Sound = null;
         if(!statsName)
         {
            return;
         }
         if(Boolean(ResourceManager.m_expansionAnnouncerSound[statsName]))
         {
            return;
         }
         sound = ensureFallbackAnnouncer();
         if(!sound)
         {
            return;
         }
         ResourceManager.m_expansionAnnouncerSound[statsName] = sound;
      }

      public static function ensureFallbackAnnouncer() : Sound
      {
         var file:File = null;
         var existing:Sound = null;
         existing = ResourceManager.m_expansionAnnouncerSound[FALLBACK_STATS] as Sound;
         if(Boolean(existing))
         {
            return existing;
         }
         try
         {
            file = File.applicationDirectory.resolvePath(FALLBACK_REL);
            if(!file.exists)
            {
               GameLog.write("[ResourceManager] narrator_expansion fallback missing");
               return null;
            }
            loadExpansionAnnouncer(FALLBACK_STATS,file);
            existing = ResourceManager.m_expansionAnnouncerSound[FALLBACK_STATS] as Sound;
            if(Boolean(existing))
            {
               GameLog.write("[ResourceManager] Loaded narrator_expansion fallback");
            }
            return existing;
         }
         catch(err:Error)
         {
            GameLog.write("[ResourceManager] narrator_expansion fallback fail " + err.message);
            return null;
         }
      }

      public static function loadExpansionAnnouncer(statsName:String, file:File) : void
      {
         var stream:FileStream = null;
         var bytes:ByteArray = null;
         var sound:Sound = null;
         var existing:Sound = null;
         var fallback:Sound = null;
         var aliasedId:String = null;
         if(!statsName || !file || !file.exists)
         {
            return;
         }
         existing = ResourceManager.m_expansionAnnouncerSound[statsName] as Sound;
         fallback = ResourceManager.m_expansionAnnouncerSound[FALLBACK_STATS] as Sound;
         if(Boolean(existing) && (statsName == FALLBACK_STATS || existing !== fallback))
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
            if(bytes.length < 4)
            {
               GameLog.write("[ResourceManager] announcer.mp3 too short for " + statsName);
               return;
            }
            bytes.position = 0;
            sound = new Sound();
            sound.loadCompressedDataFromByteArray(bytes,bytes.length);
            if(sound.length <= 0)
            {
               GameLog.write("[ResourceManager] announcer.mp3 decoded empty for " + statsName);
               return;
            }
            ResourceManager.m_expansionAnnouncerSound[statsName] = sound;
            if(statsName != FALLBACK_STATS)
            {
               aliasedId = String(ResourceManager.m_expansionStatsToResourceId[statsName] || "");
               if(aliasedId.length > 0 && aliasedId != statsName)
               {
                  ResourceManager.m_expansionAnnouncerSound[aliasedId] = sound;
               }
               GameLog.write("[ResourceManager] Loaded expansion announcer.mp3 for " + statsName + " len=" + Math.round(sound.length) + "ms");
            }
         }
         catch(err:Error)
         {
            GameLog.write("[ResourceManager] announcer.mp3 load failed for " + statsName + ": " + err.message);
         }
      }
   }
}
