package com.mcleodgaming.ssf2.util
{
   import flash.filesystem.*;
   import flash.utils.getDefinitionByName;
   import flash.utils.setTimeout;
   
   public class GameLog
   {
      
      private static var m_absPath:String = "";
      
      private static var m_defaultRel:String = "expansions/state/game.log";
      
      private static var m_buf:Array = [];
      
      private static var m_timerArmed:Boolean = false;
      
      private static var m_exitArmed:Boolean = false;
      
      private static var m_enabledLoaded:Boolean = false;
      
      private static var m_enabled:Boolean = true;
      
      private static const CONFIG_REL:String = "expansions/user/gamelog.json";
      
      private static const FLUSH_MS:int = 250;
      
      private static const FLUSH_BATCH_LIMIT:int = 64;
      
      public function GameLog()
      {
         super();
      }
      
      public static function isEnabled() : Boolean
      {
         if(!m_enabledLoaded)
         {
            m_enabledLoaded = true;
            loadConfig();
         }
         return m_enabled;
      }
      
      public static function setEnabled(param1:Boolean) : void
      {
         m_enabledLoaded = true;
         if(m_enabled && !param1)
         {
            flush();
         }
         m_enabled = param1;
         saveConfig();
      }
      
      private static function loadConfig() : void
      {
         var _loc1_:File = null;
         var _loc2_:FileStream = null;
         var _loc3_:Object = null;
         try
         {
            _loc1_ = File.applicationDirectory.resolvePath(CONFIG_REL);
            if(!_loc1_.exists)
            {
               return;
            }
            _loc2_ = new FileStream();
            _loc2_.open(_loc1_,FileMode.READ);
            _loc3_ = JSON.parse(_loc2_.readUTFBytes(_loc2_.bytesAvailable));
            _loc2_.close();
            if(_loc3_ && _loc3_.hasOwnProperty("enabled"))
            {
               m_enabled = Boolean(_loc3_.enabled);
            }
         }
         catch(err:*)
         {
         }
      }
      
      private static function saveConfig() : void
      {
         var _loc1_:File = null;
         var _loc2_:FileStream = null;
         try
         {
            _loc1_ = File.applicationDirectory.resolvePath(CONFIG_REL);
            if(Boolean(_loc1_.parent) && !_loc1_.parent.exists)
            {
               _loc1_.parent.createDirectory();
            }
            _loc2_ = new FileStream();
            _loc2_.open(_loc1_,FileMode.WRITE);
            _loc2_.writeUTFBytes(JSON.stringify({"enabled":m_enabled}));
            _loc2_.close();
         }
         catch(err:*)
         {
         }
      }
      
      public static function setPath(param1:String) : void
      {
         flush();
         m_absPath = param1 ? param1 : "";
      }
      
      public static function write(param1:String, ... rest) : void
      {
         if(!isEnabled())
         {
            return;
         }
         var _loc3_:String = param1 == null ? "" : String(param1);
         var _loc4_:int = 0;
         while(_loc4_ < rest.length)
         {
            _loc3_ += " " + rest[_loc4_];
            _loc4_++;
         }
         append(_loc3_);
      }
      
      public static function append(param1:String) : void
      {
         if(!isEnabled())
         {
            return;
         }
         var _loc2_:String = param1 == null ? "" : String(param1);
         m_buf.push(_loc2_);
         if(!m_exitArmed)
         {
            m_exitArmed = true;
            try
            {
               var naCls:* = getDefinitionByName("flash.desktop.NativeApplication");
               if(naCls && naCls.nativeApplication)
               {
                  naCls.nativeApplication.addEventListener("exiting",onAppExiting,false,0,true);
               }
            }
            catch(naErr:*)
            {
            }
         }
         if(m_buf.length >= FLUSH_BATCH_LIMIT || _loc2_.indexOf("UNCAUGHT") >= 0 || _loc2_.indexOf("*****ERROR*****") >= 0 || _loc2_.indexOf("FATAL") >= 0)
         {
            flush();
            return;
         }
         if(!m_timerArmed)
         {
            m_timerArmed = true;
            setTimeout(onFlushTimer,FLUSH_MS);
         }
      }
      
      private static function onFlushTimer() : void
      {
         m_timerArmed = false;
         flush();
      }
      
      private static function onAppExiting(param1:*) : void
      {
         flush();
      }
      
      public static function flush() : void
      {
         var _loc1_:String = null;
         var _loc2_:File = null;
         var _loc3_:FileStream = null;
         if(m_buf.length == 0)
         {
            return;
         }
         _loc1_ = m_buf.join("\n") + "\n";
         m_buf.length = 0;
         try
         {
            if(Boolean(m_absPath) && m_absPath.length > 0)
            {
               _loc2_ = new File(m_absPath);
            }
            else
            {
               _loc2_ = File.applicationDirectory.resolvePath(m_defaultRel);
            }
            if(Boolean(_loc2_.parent) && !_loc2_.parent.exists)
            {
               _loc2_.parent.createDirectory();
            }
            _loc3_ = new FileStream();
            _loc3_.open(_loc2_,FileMode.APPEND);
            _loc3_.writeUTFBytes(_loc1_);
            _loc3_.close();
         }
         catch(err:*)
         {
         }
      }
   }
}
