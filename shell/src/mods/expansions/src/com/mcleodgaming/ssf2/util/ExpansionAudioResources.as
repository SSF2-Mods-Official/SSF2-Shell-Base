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
      public static const FALLBACK_REL:String = "data/ssf2mm/expansions/narrator_expansion.mp3";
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
         if(Boolean(sound) && !m_announcerPlayLogged[soundName])
         {
            m_announcerPlayLogged[soundName] = true;
            GameLog.write("[announcer] play name=" + soundName + " key=" + key);
         }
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
         var fallback:Sound = null;
         if(!statsName || !id || id == statsName)
         {
            return;
         }
         sound = ResourceManager.m_expansionAnnouncerSound[statsName] as Sound;
         fallback = ResourceManager.m_expansionAnnouncerSound[FALLBACK_STATS] as Sound;
         if(!sound || sound == fallback)
         {
            return;
         }
         ResourceManager.m_expansionAnnouncerSound[id] = sound;
         GameLog.write("[announcer] alias id=" + id + " key=" + statsName);
      }

      private static function readPackId(folder:File) : String
      {
         var info:File = null;
         var stream:FileStream = null;
         var parsed:Object = null;
         if(!folder)
         {
            return "";
         }
         try
         {
            info = folder.resolvePath("info.json");
            if(!info.exists)
            {
               return "";
            }
            stream = new FileStream();
            stream.open(info,FileMode.READ);
            parsed = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
            stream.close();
            return parsed && parsed.id ? String(parsed.id) : "";
         }
         catch(err:Error)
         {
            return "";
         }
      }

      private static function soundForAnnouncerKey(key:String) : Sound
      {
         var statsName:String = null;
         var sound:Sound = null;
         var pack:Sound = null;
         var fallback:Sound = null;
         if(!key)
         {
            return null;
         }
         fallback = ResourceManager.m_expansionAnnouncerSound[FALLBACK_STATS] as Sound;
         sound = ResourceManager.m_expansionAnnouncerSound[key] as Sound;
         if(Boolean(sound) && sound != fallback)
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
            if(Boolean(pack) && pack != fallback)
            {
               ResourceManager.m_expansionAnnouncerSound[key] = pack;
               return pack;
            }
         }
         return sound;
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
         GameLog.write("[ResourceManager] announcer fallback id=" + statsName + " via=narrator_expansion");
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
         if(!statsName || !file || !file.exists)
         {
            return;
         }
         if(Boolean(ResourceManager.m_expansionAnnouncerSound[statsName]))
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
            bytes.position = 0;
            sound = new Sound();
            sound.loadCompressedDataFromByteArray(bytes,bytes.length);
            ResourceManager.m_expansionAnnouncerSound[statsName] = sound;
            if(statsName != FALLBACK_STATS)
            {
               GameLog.write("[ResourceManager] Loaded expansion announcer.mp3 for " + statsName);
            }
         }
         catch(err:Error)
         {
            GameLog.write("[ResourceManager] announcer.mp3 load failed for " + statsName + ": " + err.message);
         }
      }
   }
}
