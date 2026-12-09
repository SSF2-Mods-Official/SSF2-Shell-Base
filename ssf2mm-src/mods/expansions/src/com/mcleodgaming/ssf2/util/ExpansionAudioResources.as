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
         }
         else if(soundName.indexOf("taunt_") == 0)
         {
            key = soundName.substring(6);
         }
         else
         {
            return null;
         }
         sound = soundForAnnouncerKey(key);
         m_announcerPlayLogged[soundName] = true;
         return sound;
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
